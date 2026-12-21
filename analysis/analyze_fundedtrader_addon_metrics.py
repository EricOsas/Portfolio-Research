"""Detail metrics for the FTM 70% vs 90% add-on report.

Dumps the failure split, timing and break-even for the chosen 7-strategy book
at the $25 per-sleeve target, plus a Shield-aware PASS-to-FUNDED comparison
and the 90%-without-eval-Shield counterfactual.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import analyze_the5ers_sizing as T5
import analyze_fundedtrader_addon as A
import analyze_fundedtrader_addon_details as D
import build_live_and_prop_reports as engine

OUT = A.OUT
BOOK_NAME = D.BOOK_NAME
TARGET = D.TARGET


def main():
    trades, grid, smin = D.build()
    lots, risk = A.loads(trades, A.BOOKS[BOOK_NAME], TARGET)
    feat = A.day_features(grid, smin, lots)
    arr = feat.set_index("date").reindex(grid.day_dates).fillna(0.0)
    M = arr[["realized", "worst_equity", "worst_float"]].values
    idx = T5.sample_joint(M, grid.day_dates, A.SEED + 5001)
    rz, we, wf = idx[:, :, 0], idx[:, :, 1], idx[:, :, 2]

    stats = {}
    for tag, split, shield_eval in (("70", 0.70, False), ("90", 0.90, True),
                                    ("90_no_eval_shield", 0.90, False)):
        stats[tag] = A.simulate(rz, we, wf, split, shield_eval)
        print(tag, json.dumps({k: round(v, 4) if isinstance(v, float) else v
                               for k, v in stats[tag].items()}), flush=True)

    be = 1.0 - stats["70"]["expected_payout_12m"] / stats["90_no_eval_shield"]["expected_payout_12m"]
    print("break_even_eval_shield_hardfail", round(be, 4), flush=True)
    stats["break_even"] = {
        "eval_shield_hard_fail_probability_break_even": round(be, 4),
        "observed_eval_shield_hard_fail_90": round(stats["90"]["eval_fail_shield"], 4),
        "observed_eval_pass_70": round(stats["70"]["eval_pass_rate"], 4),
        "observed_eval_pass_90": round(stats["90"]["eval_pass_rate"], 4),
    }

    # what the 70% book's own Shield stats look like on funded
    days_total = len(feat)
    breach_days = int((feat["worst_float"] <= -A.SHIELD).sum())
    stats["shield_history"] = {
        "window_days": days_total,
        "breach_days_net": breach_days,
        "breach_days_neg": int((feat["worst_negfloat"] <= -A.SHIELD).sum()),
        "share_days_with_breach": round(breach_days / days_total, 4),
        "breach_minutes_net": int(feat["breach_minutes_net"].sum()),
        "near_limit_minutes": int(feat["near_limit_minutes"].sum()),
        "worst_float_usd": round(float(feat["worst_float"].min()), 2),
        "worst_negfloat_usd": round(float(feat["worst_negfloat"].min()), 2),
        "median_worst_float_usd": round(float(feat["worst_float"].median()), 2),
        "p05_worst_float_usd": round(float(feat["worst_float"].quantile(0.05)), 2),
    }
    (OUT / "addon_detail_metrics.json").write_text(json.dumps(stats, indent=1), encoding="utf-8")
    print("wrote", OUT / "addon_detail_metrics.json", flush=True)


if __name__ == "__main__":
    main()
