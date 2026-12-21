"""Assert-based self-check for the set-file sizing guards.

Guards under test (analysis/build_set_files.py):
  * `spec_scale` reads the deployed contract multiplier from reports/.../symbol_specs.json
    (never a hand-typed number) and refuses a symbol with no spec;
  * `check_sleeve_risk` refuses a stage whose worst measured sleeve trades breach the
    firm's daily loss limit at the deployed lots.
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import analyze_the5ers_sizing as T5
import build_live_and_prop_reports as engine
import build_set_files as B

FIRM = "FundedTraderMarkets-5K-2Step"
FTM_BOOK = [T5.GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Flash ORB",
            "Tokyo Coil", "Open Drive", "Overnight Bias ORB"]
SYMS = {"Flash ORB": "US100", "Open Drive": "US100", "Overnight Bias ORB": "US100"}
SYMS.update({ea: "" for ea in FTM_BOOK if ea not in SYMS})


def raises(fn, *a, **k):
    try:
        fn(*a, **k)
    except SystemExit:
        return True
    return False


def main():
    specs = B.firm_specs(FIRM)
    # US100 is contract 20 against the ledger's USTEC contract 1: the multiplier is 20, not 1.
    assert B.spec_scale(specs, FIRM, "US100") == 20.0
    assert B.spec_scale(specs, FIRM, "XAUUSD") == 1.0
    # No spec for the deployed symbol: refuse rather than assume 1x.
    bad = {k: v for k, v in specs.items() if k != "US100"}
    assert raises(B.spec_scale, bad, FIRM, "US100")

    trades, _ = engine.load_platform_trades("MT5")
    trades = T5.calibrate(trades)
    scale = {ea: B.spec_scale(specs, FIRM, SYMS[ea] or B.symbol_for(trades, ea))
             for ea in FTM_BOOK}

    # The fixed 0.01-lot index book passes the ceiling.
    lots_ok = {ea: 0.01 for ea in FTM_BOOK if ea not in ("GotobiFix EURJPY", "GotobiFix USDJPY", "Tokyo Coil")}
    lots_ok.update({"GotobiFix EURJPY": 0.03, "GotobiFix USDJPY": 0.03, "Tokyo Coil": 0.02})
    B.check_sleeve_risk(FIRM, "Funded", lots_ok, scale, trades)

    # The 2026-12-21 0.09-lot book must not build: Flash ORB alone = USD 478.69 > USD 200.
    lots_bad = dict(lots_ok)
    lots_bad.update({"Flash ORB": 0.09, "Open Drive": 0.09, "Overnight Bias ORB": 0.09})
    assert raises(B.check_sleeve_risk, FIRM, "Funded", lots_bad, scale, trades)

    # A 1x scale on the same book under-reports 20x; scale comes from the spec, so it cannot happen.
    assert B.spec_scale(specs, FIRM, "US100") != 1.0
    print("test_set_file_guard OK")


if __name__ == "__main__":
    main()
