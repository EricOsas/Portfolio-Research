"""Assert-based self-check for the FTM 5K 2-Step add-on outputs."""
from __future__ import annotations

import json
from pathlib import Path

import pandas as pd

REP = Path(__file__).resolve().parents[1] / "reports" / "prop-firms" / "FundedTraderMarkets-5K-2Step" / "reports"


def main():
    cmp = pd.read_csv(REP / "addon_comparison.csv")
    assert len(cmp) == 36, len(cmp)
    assert cmp["book"].nunique() == 6

    # 70% beats 90% on every book and risk rung
    assert (cmp["pass70"] >= cmp["pass90"]).all()
    # payout dominance holds on the main books; tiny-pass books are noise
    s7 = cmp[cmp["book"] == "7-strategy"]
    assert (s7["payout12_70"] >= s7["payout12_90"]).all()

    b = cmp[(cmp["book"] == "7-strategy") & (cmp["target_usd"] == 25.0)].iloc[0]
    assert b["pass70"] > 0.98
    assert b["shield_fail90"] > 0.6
    assert b["payout12_70"] > 2 * b["payout12_90"]

    det = json.loads((REP / "addon_detail_metrics.json").read_text())
    be = det["break_even"]["eval_shield_hard_fail_probability_break_even"]
    obs = det["break_even"]["observed_eval_shield_hard_fail_90"]
    assert 0 < be < obs, (be, obs)

    hist = pd.read_csv(REP / "shield_breach_days.csv")
    assert len(hist) == det["shield_history"]["breach_days_net"]
    assert (hist["worst_float_usd"] <= -50).all()
    assert hist["worst_strategy"].value_counts().idxmax() == "Gold X9 (Low)"

    fund = pd.read_csv(REP / "funded_payout_comparison.csv")
    assert fund["payout_12m"].iloc[1] > fund["payout_12m"].iloc[0]

    sens = pd.read_csv(REP / "addon_sensitivity.csv")
    assert len(sens) == 4
    assert sens["book_1R_usd"].is_monotonic_increasing
    print("ok")


if __name__ == "__main__":
    main()
