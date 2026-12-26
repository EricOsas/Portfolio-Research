"""Money dimension: one contract for every currency and every denomination.

Rules
-----
1. MT5 reports money in the **account currency** (balance, equity, OrderCalcProfit,
   OrderCalcMargin, SYMBOL_TRADE_TICK_VALUE). Sizing from `equity * pct` is therefore
   already correct on dollars, euros, yen and on any cent account - no factor needed.
2. A factor is needed only for an input declared in a *fixed* unit (cash risk, commission).
   That factor is `account cash per 1 unit`, derived from the terminal, never from a table:
       cash_per_unit = tick_value / (tick_size * contract_size)
   for a symbol whose PROFIT currency is that unit. On a normal account of that unit the
   factor is 1.0; on its cent variant it is 100.0; on a third-currency account it is that
   currency's value of one unit.
3. Unknown factor -> refuse money-sized entries. Never assume 1.0, never assume 100.
4. Volume is floored to the broker step. A budget below one minimum lot is skipped unless
   the caller explicitly allows the minimum-lot override (then the real risk is logged).
"""

from __future__ import annotations

import math
from dataclasses import dataclass


class UnitUnknown(RuntimeError):
    """The declared money unit cannot be valued in account currency."""


@dataclass(frozen=True)
class Money:
    account_currency: str
    unit: str = "ACCOUNT"          # "ACCOUNT" = inputs already in account cash
    rate: float | None = None      # explicit account cash per 1 unit
    derived_rate: float | None = None

    @property
    def is_account_unit(self) -> bool:
        return not self.unit or self.unit.upper() == "ACCOUNT" or self.unit == self.account_currency

    @property
    def cash_per_unit(self) -> float:
        if self.is_account_unit:
            return 1.0
        if self.rate is not None and self.rate > 0:
            return float(self.rate)
        if self.derived_rate is not None and self.derived_rate > 0:
            return float(self.derived_rate)
        raise UnitUnknown(
            f"cannot value 1 {self.unit} in {self.account_currency}: "
            "pass rate=... or add a symbol with that profit currency to Market Watch"
        )

    def to_account(self, amount: float) -> float:
        return float(amount) * self.cash_per_unit

    # ---- cent / denomination awareness (display and sanity checks only) ----
    @property
    def scale(self) -> int:
        """1 on a normal account, 100 on its cent variant. Derived, never hardcoded per broker."""
        try:
            factor = self.cash_per_unit
        except UnitUnknown:
            return 1
        return 100 if 99.0 <= factor <= 100.0 and self.unit.upper() not in ("JPY",) else 1

    def label(self, amount_account: float, decimals: int = 2) -> str:
        return f"{amount_account:,.{decimals}f} {self.account_currency}"


def cash_per_unit_from_market(unit: str, account_currency: str, symbol_table: dict[str, dict]) -> float:
    """`symbol_table`: {symbol: {profit_currency, tick_value, tick_size, contract_size}}.

    Returns account cash per 1 `unit`, or raises UnitUnknown. Pure, so it is testable
    without a terminal and mirrors the MQL5 helper exactly.
    """
    if not unit or unit.upper() == "ACCOUNT" or unit == account_currency:
        return 1.0
    for sym, meta in symbol_table.items():
        if meta.get("profit_currency") != unit:
            continue
        tv, ts, con = meta.get("tick_value"), meta.get("tick_size"), meta.get("contract_size")
        if not (tv and ts and con) or tv <= 0 or ts <= 0 or con <= 0:
            continue
        return tv / (ts * con)
    raise UnitUnknown(f"no symbol with a {unit} profit currency in the table")


def risk_volume(
    budget: float,
    per_lot: float,
    min_lot: float,
    max_lot: float,
    step: float,
    allow_min_lot: bool = False,
) -> tuple[float, str | None]:
    """Broker-legal volume for a cash budget. Returns (lots, note).

    lots == 0.0 means: do not trade. The note explains why in one short tag.
    """
    for v in (budget, per_lot, min_lot, max_lot, step):
        if v is None or v != v:
            return 0.0, "NON_FINITE_INPUT"
    if budget <= 0 or per_lot <= 0 or step <= 0 or min_lot <= 0 or max_lot < min_lot:
        return 0.0, "INVALID_INSTRUMENT"
    raw = min(max_lot, budget / per_lot)
    lots = (raw // step) * step
    if lots * per_lot > budget + 1e-8:
        lots -= step
    if lots + 1e-10 < min_lot:
        if not allow_min_lot:
            return 0.0, "RISK_BELOW_MIN_LOT"
        return min_lot, "MIN_LOT_OVERRIDE"
    return round(lots, 10), None


def per_lot_risk(side: int, entry: float, stop: float, contract_profit, commission_per_lot: float = 0.0) -> float:
    """Cash risk per 1.0 lot in account currency, using the platform's own valuation.

    `contract_profit(order_type, symbol, volume, price_open, price_close)` must mimic
    OrderCalcProfit and return account cash (negative for a loss). Passing the platform
    function keeps Python and MQL5 identical.
    """
    loss = contract_profit(0 if side > 0 else 1, entry, stop)
    return max(0.0, -loss) + commission_per_lot


def stops_are_valid(side: int, entry: float, stop: float, target: float | None = None) -> bool:
    if side not in (1, -1) or not (entry > 0) or not (stop > 0):
        return False
    if side * (entry - stop) <= 0:
        return False
    if target is not None and side * (target - entry) <= 0:
        return False
    return True


def snap_to_tick(price: float, tick: float, digits: int, toward: int = 0) -> float:
    """Snap a price to the instrument's TRADE tick grid.

    toward: +1 round up, -1 round down, 0 nearest. To preserve intended geometry a stop or
    target is rounded *toward the entry* (never wider / never further away), so the caller
    passes +1 for a long stop or a short target and -1 for a long target or a short stop.
    `tick` must be SYMBOL_TRADE_TICK_SIZE, not SYMBOL_POINT.
    """
    if tick <= 0:
        raise ValueError("tick size must be positive (use SYMBOL_TRADE_TICK_SIZE)")
    steps = price / tick
    if toward > 0:
        snapped = math.ceil(steps - 1e-9)
    elif toward < 0:
        snapped = math.floor(steps + 1e-9)
    else:
        snapped = round(steps)
    return round(snapped * tick, digits)
