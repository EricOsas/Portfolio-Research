"""The reusable strategy engine: one import surface for research, validation and parity.

    from engine import clock, money, costs, bars, ledger, parity, mt5, nt8

Everything is platform-neutral except `mt5` and `nt8`, which only move files and launch
processes. A strategy module implements pure functions over bars/clock/config; the EAs and
the C# strategies are ports of those functions, not separate sources of truth.
"""

from . import bars, clock, costs, ledger, money, nt8, parity

__all__ = ["bars", "clock", "costs", "ledger", "money", "nt8", "parity", "mt5"]
__version__ = "1.0"


def mt5():
    """Import the MT5 runner lazily: it shells out and must not load during pure research."""
    from . import mt5 as _mt5

    return _mt5


def self_check() -> dict:
    """Cheap invariants that must hold on any machine, used by tests and CI."""
    iana = clock.check_against_iana(range(2007, 2036))
    c = clock.Clock.single(clock.RULE_US, 120)
    import datetime as dt

    probe = dt.datetime(2026, 7, 1, 12, tzinfo=clock.UTC)
    round_trip = c.to_utc(c.to_server(probe))[0] == probe
    cents = money.cash_per_unit_from_market(
        "USD", "USC", {"EURUSD": {"profit_currency": "USD", "tick_value": 1.0, "tick_size": 0.00001, "contract_size": 100000}}
    )
    return {
        "iana_bad_hours": iana["bad"],
        "iana_hours": iana["hours"],
        "round_trip": round_trip,
        "usd_on_cent_account": cents,
    }
