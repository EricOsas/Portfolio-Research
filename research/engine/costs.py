"""Costs: fees, slippage and spread models in *account currency*.

Every model states its unit. A futures fee table is only valid for that futures market;
do not transplant it onto an index CFD or a cent account.
"""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Costs:
    """Round-turn cost per 1.0 lot, in the unit named by `unit`."""

    commission_rt: float = 0.0          # declared round-turn commission per lot
    unit: str = "ACCOUNT"               # ACCOUNT | USD | EUR | ...
    slippage_ticks: float = 1.0          # applied per fill event
    stress_slippage_ticks: float = 2.0   # used for risk reservation

    def to_account(self, cash_per_unit: float, lots: float) -> float:
        return self.commission_rt * lots * cash_per_unit

    def slippage_cost(self, tick_value: float, lots: float, stress: bool = False) -> float:
        ticks = self.stress_slippage_ticks if stress else self.slippage_ticks
        return abs(ticks) * tick_value * lots

    def net(self, gross: float, cash_per_unit: float, lots: float, tick_value: float, stress: bool = False) -> float:
        return gross - self.to_account(cash_per_unit, lots) - self.slippage_cost(tick_value, lots, stress)


# Verified market tables. Keep them next to the market they belong to.
FUTURES_FEES_RT = {"ES": 5.76, "NQ": 5.76, "MES": 1.82, "MNQ": 1.82, "GC": 6.20}


def futures_fee(symbol_root: str) -> float | None:
    return FUTURES_FEES_RT.get(symbol_root.upper())


def spread_cost(spread_points: float, point_value: float, lots: float) -> float:
    return abs(spread_points) * point_value * lots
