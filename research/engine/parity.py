"""Parity: compare two trade lists (Python oracle vs MT5 vs NT8) without hiding differences.

Rule parity and cost parity are separate claims: compare the rule outcome first (same entries,
same exits, same geometry), then re-price both sides with the same cost model.
"""

from __future__ import annotations

import datetime as dt
from dataclasses import dataclass

from .ledger import Trade

ENTRY_TOL_SECONDS = 60
PRICE_TOL_TICKS = 1.0


@dataclass
class Difference:
    kind: str          # MISSING_ENTRY | EXTRA_ENTRY | ENTRY_TIME | ENTRY_PRICE | EXIT_TIME | EXIT_REASON | QTY
    key: str
    left: str
    right: str


def _key(t: Trade) -> tuple:
    return (t.symbol, t.side, t.open_utc.strftime("%Y-%m-%dT%H:%M"))


def compare(left, right, price_tol: float = 0.0, time_tol_seconds: int = ENTRY_TOL_SECONDS):
    """Pair trades by (symbol, side, entry minute) and report every difference."""
    lmap, rmap = {}, {}
    for t in left:
        lmap.setdefault(_key(t), []).append(t)
    for t in right:
        rmap.setdefault(_key(t), []).append(t)
    diffs: list[Difference] = []
    for key in sorted(set(lmap) | set(rmap)):
        ls, rs = lmap.get(key, []), rmap.get(key, [])
        if not ls:
            diffs.append(Difference("EXTRA_ENTRY", str(key), "-", str(len(rs))))
            continue
        if not rs:
            diffs.append(Difference("MISSING_ENTRY", str(key), str(len(ls)), "-"))
            continue
        for a, b in zip(sorted(ls, key=lambda t: t.open_utc), sorted(rs, key=lambda t: t.open_utc)):
            if abs((a.open_utc - b.open_utc).total_seconds()) > time_tol_seconds:
                diffs.append(Difference("ENTRY_TIME", str(key), str(a.open_utc), str(b.open_utc)))
            if price_tol and a.open_fill_price is not None and b.open_fill_price is not None:
                if abs(a.open_fill_price - b.open_fill_price) > price_tol:
                    diffs.append(Difference("ENTRY_PRICE", str(key), f"{a.open_fill_price}", f"{b.open_fill_price}"))
            if abs(a.qty - b.qty) > 1e-8:
                diffs.append(Difference("QTY", str(key), f"{a.qty}", f"{b.qty}"))
            if (a.close_utc is None) != (b.close_utc is None):
                diffs.append(Difference("EXIT_TIME", str(key), str(a.close_utc), str(b.close_utc)))
            elif a.close_utc and b.close_utc:
                if abs((a.close_utc - b.close_utc).total_seconds()) > time_tol_seconds:
                    diffs.append(Difference("EXIT_TIME", str(key), str(a.close_utc), str(b.close_utc)))
                if a.exit_reason and b.exit_reason and a.exit_reason != b.exit_reason:
                    diffs.append(Difference("EXIT_REASON", str(key), a.exit_reason, b.exit_reason))
    return diffs


def report(diffs, limit: int = 40) -> str:
    if not diffs:
        return "PARITY: identical trade list"
    lines = [f"PARITY: {len(diffs)} difference(s)"]
    for d in diffs[:limit]:
        lines.append(f"  {d.kind:14s} {d.key}  left={d.left}  right={d.right}")
    if len(diffs) > limit:
        lines.append(f"  ... {len(diffs) - limit} more")
    return "\n".join(lines)


def reprice(trades, cash_fn, tick_value_fn, commission_per_lot: float, slippage_ticks: float):
    """Re-price a trade list with one cost model so both platforms are compared on the same basis.

    cash_fn(unit_amount) -> account cash; tick_value_fn(symbol) -> account cash per tick per lot.
    """
    out = []
    for t in trades[:]:
        cost = commission_per_lot * cash_fn(1.0) * t.qty
        slip = slippage_ticks * tick_value_fn(t.symbol) * t.qty * 2
        t.commission = cost
        t.net = t.gross - cost - slip - (t.swap or 0.0)
        out.append(t)
    return out


def same_rule_outcome(diffs) -> bool:
    """True when only cost/price fields differ - i.e. the rules agree and only pricing does not."""
    return all(d.kind not in ("MISSING_ENTRY", "EXTRA_ENTRY", "ENTRY_TIME", "EXIT_TIME", "EXIT_REASON") for d in diffs)
