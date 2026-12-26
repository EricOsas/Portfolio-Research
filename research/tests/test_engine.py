"""Engine tests. Run: python -m pytest Python/tests -q   (or: python Python/tests/test_engine.py)"""

from __future__ import annotations

import datetime as dt
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from engine import clock, costs, ledger, money, parity  # noqa: E402

UTC = dt.timezone.utc


def test_dst_rule_matches_iana():
    result = clock.check_against_iana(range(2007, 2036))
    assert result["bad"] == 0, result


def test_transition_instants():
    # 2026: DST starts 2026-03-08 07:00Z and ends 2026-11-01 06:00Z (IANA).
    assert clock.ny_offset(dt.datetime(2026, 3, 8, 6, 59, tzinfo=UTC)) == -5 * 3600
    assert clock.ny_offset(dt.datetime(2026, 3, 8, 7, 0, tzinfo=UTC)) == -4 * 3600
    assert clock.ny_offset(dt.datetime(2026, 11, 1, 5, 59, tzinfo=UTC)) == -4 * 3600
    assert clock.ny_offset(dt.datetime(2026, 11, 1, 6, 0, tzinfo=UTC)) == -5 * 3600


def test_eu_rule_last_sunday():
    # EU DST 2026: last Sunday March (29) 01:00Z .. last Sunday October (25) 01:00Z
    assert clock.eu_delta(dt.datetime(2026, 3, 29, 0, 59, tzinfo=UTC)) == 0
    assert clock.eu_delta(dt.datetime(2026, 3, 29, 1, 0, tzinfo=UTC)) == 3600
    assert clock.eu_delta(dt.datetime(2026, 10, 25, 0, 59, tzinfo=UTC)) == 3600
    assert clock.eu_delta(dt.datetime(2026, 10, 25, 1, 0, tzinfo=UTC)) == 0


def test_fold_and_gap_are_flagged_not_raised():
    c = clock.Clock.single(clock.RULE_US, 120)
    # server fold: the +2h server (UTC+3 in DST) jumps back at 06:00Z, so 08:30 happens twice
    wall = dt.datetime(2026, 11, 1, 8, 30)
    first, conv_first = c.to_utc(wall)
    later, conv_later = c.to_utc(wall, lower_bound_utc=first + dt.timedelta(minutes=1))
    assert conv_first == clock.CONV_FOLD_FIRST
    assert conv_later == clock.CONV_FOLD_BOUND
    assert (later - first).total_seconds() == 3600
    # NY gap: 02:30 New York on 2026-03-08 does not exist
    _, conv = clock.Clock.single(clock.RULE_US, 0).ny_to_utc(dt.datetime(2026, 3, 8, 2, 30))
    assert conv == clock.CONV_GAP


def test_schedule_split():
    c = clock.Clock.parse("2024-01-07T22:00Z/EU,180|EU,120")
    before = dt.datetime(2024, 1, 7, 21, 0, tzinfo=UTC)
    after = dt.datetime(2024, 1, 7, 23, 0, tzinfo=UTC)
    assert c.segment_at(before).base_min == 120
    assert c.segment_at(after).base_min == 180
    exact = dt.datetime(2024, 6, 1, 12, 0, tzinfo=UTC)
    assert c.to_utc(c.to_server(exact))[0] == exact


def test_weekly_evidence_resolves_rule_and_base():
    # Synthetic broker: US rule, +2h standard. The feed opens Sunday 18:00 NY and the week's last
    # bar starts Friday 16:45 NY, so the server stamps are exactly what the terminal would print.
    broker = clock.Clock.single(clock.RULE_US, 120)
    opens, closes = [], []
    sunday = dt.date(2019, 1, 6)
    for w in range(60):
        day = sunday + dt.timedelta(weeks=w)
        open_utc, _ = broker.ny_to_utc(dt.datetime(day.year, day.month, day.day, 18, 0))
        friday = day + dt.timedelta(days=5)
        close_utc, _ = broker.ny_to_utc(dt.datetime(friday.year, friday.month, friday.day, 16, 45))
        opens.append(broker.to_server(open_utc))
        closes.append(broker.to_server(close_utc))
    proved = clock.infer_clock(opens, closes, open_ny_hour=18)
    assert proved.describe() == broker.describe(), proved.describe()


def test_weekly_evidence_detects_a_rule_change():
    old = clock.Clock.single(clock.RULE_US, 120)
    new = clock.Clock.single(clock.RULE_NONE, 180)
    opens, closes = [], []
    for w in range(52):
        day = dt.date(2022, 1, 2) + dt.timedelta(weeks=w)
        src = old
        open_utc, _ = src.ny_to_utc(dt.datetime(day.year, day.month, day.day, 18, 0))
        friday = day + dt.timedelta(days=5)
        close_utc, _ = src.ny_to_utc(dt.datetime(friday.year, friday.month, friday.day, 16, 45))
        opens.append(src.to_server(open_utc))
        closes.append(src.to_server(close_utc))
    for w in range(52):
        day = dt.date(2024, 1, 7) + dt.timedelta(weeks=w)
        src = new
        open_utc, _ = src.ny_to_utc(dt.datetime(day.year, day.month, day.day, 18, 0))
        friday = day + dt.timedelta(days=5)
        close_utc, _ = src.ny_to_utc(dt.datetime(friday.year, friday.month, friday.day, 16, 45))
        opens.append(src.to_server(open_utc))
        closes.append(src.to_server(close_utc))
    proved = clock.infer_clock(opens, closes, open_ny_hour=18)
    assert len(proved.segments) == 2, proved.describe()
    assert proved.segments[-1].rule == clock.RULE_NONE and proved.segments[-1].base_min == 180


def test_money_is_denomination_agnostic():
    table = {
        "EURUSD": {"profit_currency": "USD", "tick_value": 1.0, "tick_size": 0.00001, "contract_size": 100000},
    }
    assert money.cash_per_unit_from_market("USD", "USD", table) == 1.0
    assert money.cash_per_unit_from_market("ACCOUNT", "EUR", table) == 1.0
    # A cent account reports the same symbol in cents: 100 account units per USD.
    cent = {"EURUSD": dict(table["EURUSD"], tick_value=100.0)}
    assert money.cash_per_unit_from_market("USD", "USC", cent) == 100.0
    # Any other cent variant behaves the same way without a name table.
    assert money.cash_per_unit_from_market("USD", "EURC", cent) == 100.0
    # EUR per USD on a EUR account.
    eur = {"EURUSD": dict(table["EURUSD"], tick_value=0.92)}
    assert round(money.cash_per_unit_from_market("USD", "EUR", eur), 4) == 0.92
    try:
        money.cash_per_unit_from_market("CHF", "USD", table)
    except money.UnitUnknown:
        pass
    else:
        raise AssertionError("an unvaluable unit must raise, not default to 1.0")


def test_risk_volume_never_rounds_up():
    lots, note = money.risk_volume(budget=1.0, per_lot=250.0, min_lot=0.01, max_lot=100.0, step=0.01)
    assert lots == 0.0 and note == "RISK_BELOW_MIN_LOT"
    lots, note = money.risk_volume(budget=1.0, per_lot=250.0, min_lot=0.01, max_lot=100.0, step=0.01, allow_min_lot=True)
    assert lots == 0.01 and note == "MIN_LOT_OVERRIDE"
    lots, note = money.risk_volume(budget=100.0, per_lot=250.0, min_lot=0.01, max_lot=100.0, step=0.01)
    assert lots == 0.4 and note is None
    lots, note = money.risk_volume(budget=1000.0, per_lot=300.0, min_lot=0.01, max_lot=100.0, step=0.1)
    assert note is None and lots == 3.3
    assert lots * 300.0 <= 1000.0


def test_snap_to_tick_tightens():
    assert money.snap_to_tick(1.23456, 0.0001, 4, toward=+1) == 1.2346      # long stop: up
    assert money.snap_to_tick(1.23456, 0.0001, 4, toward=-1) == 1.2345      # long target: down
    assert money.snap_to_tick(1.23454, 0.0001, 4, toward=+1) == 1.2346


def test_costs_are_unit_explicit():
    c = costs.Costs(commission_rt=7.0, unit="USD", slippage_ticks=1.0, stress_slippage_ticks=2.0)
    assert c.to_account(cash_per_unit=1.0, lots=2.0) == 14.0
    assert c.to_account(cash_per_unit=100.0, lots=2.0) == 1400.0     # cent account
    assert c.slippage_cost(tick_value=1.25, lots=2.0, stress=True) == 5.0
    assert costs.futures_fee("MNQ") == 1.82
    assert costs.futures_fee("USTEC") is None                         # a CFD has no futures fee


def test_ledger_round_trip():
    t = ledger.Trade(symbol="USTEC", side=1, qty=1.0, open_utc=dt.datetime(2026, 1, 5, 14, 30, tzinfo=UTC),
                     open_fill_price=21000.0, close_utc=dt.datetime(2026, 1, 5, 15, 0, tzinfo=UTC),
                     close_fill_price=21010.0, net=12.5, commission=1.0, exit_reason="TP")
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "ledger.csv")
        ledger.write(path, [t])
        back = ledger.read(path)
    assert back[0].symbol == "USTEC" and back[0].net == 12.5 and back[0].exit_reason == "TP"
    assert ledger.summarise(back)["trades"] == 1


def test_parity_flags_rule_differences_only():
    a = ledger.Trade(symbol="X", side=1, qty=1.0, open_utc=dt.datetime(2026, 1, 5, 14, 30, tzinfo=UTC),
                     open_fill_price=100.0, close_utc=dt.datetime(2026, 1, 5, 15, 0, tzinfo=UTC), exit_reason="TP")
    b = ledger.Trade(symbol="X", side=1, qty=1.0, open_utc=dt.datetime(2026, 1, 5, 15, 30, tzinfo=UTC),
                     open_fill_price=100.0, close_utc=dt.datetime(2026, 1, 5, 16, 0, tzinfo=UTC), exit_reason="TP")
    diffs = parity.compare([a], [b])
    assert diffs and not parity.same_rule_outcome(diffs)
    assert parity.same_rule_outcome(parity.compare([a], [a]))


def test_tester_explicit_named_preset_does_not_use_implicit_last_used():
    import configparser
    from pathlib import Path
    from engine.mt5 import write_ini

    with tempfile.TemporaryDirectory() as d:
        root = Path(d)
        profiles = root / "MQL5" / "Profiles" / "Tester"
        profiles.mkdir(parents=True)
        cached = profiles / "GotobiFix.set"
        cached.write_bytes(b"Lots=1.00\r\n")
        ini = root / "parity.ini"
        write_ini(ini, expert=r"5. GotobiFix\GotobiFix.ex5", symbol="EURJPY", model=4,
                      date_from="2026.11.23", date_to="2026.11.28", inputs={"Lots": 0.32, "Legs": 0},
                      tester_profiles=profiles)
        config = configparser.ConfigParser()
        config.read(ini, encoding="ascii")
        name = config["Tester"]["ExpertParameters"]
        assert name != cached.name and "TesterInputs" not in config
        assert (profiles / name).read_text(encoding="utf-16").splitlines() == ["Legs=0", "Lots=0.32"]
        assert cached.read_bytes() == b"Lots=1.00\r\n"


if __name__ == "__main__":
    failures = 0
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            try:
                fn()
                print(f"ok   {name}")
            except Exception as exc:  # noqa: BLE001
                failures += 1
                print(f"FAIL {name}: {exc}")
    print(f"\n{'PASS' if not failures else 'FAIL'} ({failures} failure(s))")
    sys.exit(1 if failures else 0)
