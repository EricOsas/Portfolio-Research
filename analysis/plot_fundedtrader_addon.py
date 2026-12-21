"""Charts for the Funded Trader Markets $5K 2-Step add-on report."""
from __future__ import annotations

import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

ROOT = Path(__file__).resolve().parents[1] / "reports" / "prop-firms" / "FundedTraderMarkets-5K-2Step"
REP = ROOT / "reports"
CH = ROOT / "charts"
CH.mkdir(parents=True, exist_ok=True)


def main():
    cmp = pd.read_csv(REP / "addon_comparison.csv")
    sens = pd.read_csv(REP / "addon_sensitivity.csv")
    hist = pd.read_csv(REP / "shield_breach_days.csv")
    det = json.loads((REP / "addon_detail_metrics.json").read_text())
    fund = pd.read_csv(REP / "funded_payout_comparison.csv")

    # 1. pass probability 70 vs 90, 7-strategy ladder
    b = cmp[cmp["book"] == "7-strategy"]
    x = range(len(b))
    fig, ax = plt.subplots(figsize=(7, 4))
    ax.plot(x, b["pass70"] * 100, "o-", label="70% split (no eval Shield)")
    ax.plot(x, b["pass90"] * 100, "s-", label="90% add-on (Shield in eval)")
    ax.set_xticks(list(x), [f"${v:.0f}" for v in b["target_usd"]])
    ax.set_xlabel("per-sleeve risk target (USD)")
    ax.set_ylabel("evaluation pass %")
    ax.set_title("FTM 5K 2-Step: evaluation pass probability, 7-strategy book")
    ax.axhline(100 * (1 - det["break_even"]["eval_shield_hard_fail_probability_break_even"]),
               ls="--", c="grey", lw=1, label="break-even hard-fail ceiling")
    ax.legend(fontsize=8)
    fig.tight_layout()
    fig.savefig(CH / "evaluation_pass_70_vs_90.png", dpi=140)
    plt.close(fig)

    # 2. payouts 70 vs 90
    fig, ax = plt.subplots(figsize=(7, 4))
    ax.bar([p - 0.18 for p in x], b["payout12_70"], width=0.36, label="70% split")
    ax.bar([p + 0.18 for p in x], b["payout12_90"], width=0.36, label="90% add-on")
    ax.set_xticks(list(x), [f"${v:.0f}" for v in b["target_usd"]])
    ax.set_xlabel("per-sleeve risk target (USD)")
    ax.set_ylabel("expected payout, 12 months (USD)")
    ax.set_title("FTM 5K 2-Step: 12-month expected payout")
    ax.legend(fontsize=8)
    fig.tight_layout()
    fig.savefig(CH / "payout_70_vs_90.png", dpi=140)
    plt.close(fig)

    # 3. Shield breach days histogram (worst combined floating loss)
    fig, ax = plt.subplots(figsize=(7, 4))
    ax.hist(hist["worst_float_usd"], bins=12, color="#b03030", edgecolor="black")
    ax.axvline(-50, ls="--", c="black", lw=1, label="Shield $50")
    ax.set_xlabel("worst combined floating P&L of the day (USD)")
    ax.set_ylabel("days")
    ax.set_title(f"Shield breach days at $25/sleeve (7-strategy), {len(hist)} days of 1009")
    ax.legend(fontsize=8)
    fig.tight_layout()
    fig.savefig(CH / "shield_breach_days.png", dpi=140)
    plt.close(fig)

    # 4. sensitivity ladder
    fig, ax = plt.subplots(figsize=(7, 4))
    ax.plot(sens["risk_scale"] * 100, sens["pass70"] * 100, "o-", label="pass 70%")
    ax.plot(sens["risk_scale"] * 100, sens["pass90"] * 100, "s-", label="pass 90%")
    ax2 = ax.twinx()
    ax2.plot(sens["risk_scale"] * 100, sens["payout12_70"], "o--", c="green", label="payout 70%")
    ax2.plot(sens["risk_scale"] * 100, sens["payout12_90"], "s--", c="orange", label="payout 90%")
    ax.set_xlabel("risk scale vs base (%)")
    ax.set_ylabel("pass %")
    ax2.set_ylabel("12-month payout (USD)")
    h1, l1 = ax.get_legend_handles_labels()
    h2, l2 = ax2.get_legend_handles_labels()
    ax.legend(h1 + h2, l1 + l2, fontsize=7, loc="center left")
    ax.set_title("FTM 5K 2-Step: risk sensitivity, 7-strategy book")
    fig.tight_layout()
    fig.savefig(CH / "sensitivity.png", dpi=140)
    plt.close(fig)

    # 5. funded-only cumulative payout 70 vs 90
    fig, ax = plt.subplots(figsize=(6, 3.5))
    labels = ["3m", "6m", "12m"]
    f70 = [fund.loc[0, "payout_3m"], fund.loc[0, "payout_6m"], fund.loc[0, "payout_12m"]]
    f90 = [fund.loc[1, "payout_3m"], fund.loc[1, "payout_6m"], fund.loc[1, "payout_12m"]]
    xs = range(3)
    ax.bar([p - 0.18 for p in xs], f70, width=0.36, label="70% split")
    ax.bar([p + 0.18 for p in xs], f90, width=0.36, label="90% split")
    ax.set_xticks(list(xs), labels)
    ax.set_ylabel("cumulative payout (USD)")
    ax.set_title("Funded-only payout, identical Shield ladder")
    ax.legend(fontsize=8)
    fig.tight_layout()
    fig.savefig(CH / "funded_only_payout.png", dpi=140)
    plt.close(fig)
    print("charts written to", CH)


if __name__ == "__main__":
    main()
