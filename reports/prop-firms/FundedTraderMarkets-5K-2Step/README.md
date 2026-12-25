# Funded Trader Markets $5,000 2-Step Plus (MT5)

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Rules checked 2026-12-20 from the official FTM pages (FAQ 2-Step Plus chapters,
`/2-step`, `/variations?category=2-step&program=plus`). Full rule set and
model assumptions: `reports\account_rules.json`.

## Account summary

| Rule | Value |
|---|---|
| Phases | 2 |
| Phase 1 target | 8% = $400 |
| Phase 2 target | 5% = $250 (from phase-2 start) |
| Daily loss limit | 4% = $200 — snapshot at 17:00 ET (22:00 UTC), breach if equity falls below |
| Max loss (static) | 10% = $500 from the initial balance ($4,500 floor) |
| Minimum profitable days | 3 per evaluation phase, 5 per funded payout cycle; only days ≥0.5% count |
| Consistency rule | None |
| Profit split | 70/30 default; 90/10 add-on (no fee) |
| Shield Risk Protocol | 1% floating loss ($50); 1st violation 50/50 → 40/60 → 30/70 → permanently 20/80. Always on when funded; with the add-on also during evaluation (1st = soft, 2nd = hard fail) |
| Payouts | On demand |
| Max allocation | $300,000 |
| Inactivity | 30 days without a trade |
| Time limit | None |

Brief discrepancies: brief said 5% daily DD (official: 4%) and "max equity
exposure 1%" (official: the Shield floating-loss limit, not margin/exposure).

## Add-on verdict

Do not buy/activate the 90% add-on. Evaluation Shield hard-fails **64.8%** of
paths at the working book risk, falling 12-month payout from **$438** to **$199**
at the $25 book target (7-strategy book, USD 3.57 per sleeve). Above break-even failure of 10.6%. Full detail:
`reports\addon_report.md`.

| | 70% | 90% add-on |
|---|---|---|
| Eval pass | 99.2–99.3% | 35.2–37.2% |
| 12-month payout | $434–438 | $190–199 |

## Charts

- `charts\evaluation_pass_70_vs_90.png`
- `charts\payout_70_vs_90.png`
- `charts\shield_breach_days.png`
- `charts\sensitivity.png`
- `charts\funded_only_payout.png`

## Files

- `reports\account_rules.json` — verified rules, official sources, model assumptions
- `reports\addon_report.md` — full 70 vs 90 analysis
- `reports\addon_comparison.csv` — all books × risk levels, 70 vs 90
- `reports\addon_sensitivity.csv` — risk ±25% / −50%
- `reports\shield_breach_days.csv` — 22 historical breach days with attribution
- `reports\funded_payout_comparison.csv` — funded-only payout, 70 vs 90
- `reports\addon_detail_metrics.json` — failure split, break-even, timing
- `reports\book_recommendations.md` — book and risk choice

## Scripts (repo `analysis\`)

- `_ftm_excursions.py` — reconstructs per-trade entry/MAE/MFE from 1-min bars
- `analyze_fundedtrader_addon.py` — minute-grid floating PnL + 70/90 simulator
- `analyze_fundedtrader_addon_details.py` — breach attribution, sensitivity, break-even
- `analyze_fundedtrader_addon_metrics.py` — failure split, timing, break-even JSON
- `plot_fundedtrader_addon.py` — charts
- `test_fundedtrader_addon.py` — assert-based self-check

Re-run order: `_ftm_excursions.py` → `analyze_fundedtrader_addon.py` →
`analyze_fundedtrader_addon_details.py` → `analyze_fundedtrader_addon_metrics.py`
→ `plot_fundedtrader_addon.py`. Long stages (>600 s) must run in the background.

## Live deployment

- Account **386370**, server `FundedTraderMarkets-Server`, MT5 build 6416,
  **hedging** margin mode (verified 2026-12-21: `authorized on`,
  `trading has been enabled - hedging mode`).
- Stage **Phase 1** armed 2026-12-21 02:39 UTC+1: same seven sleeves and lots in
  every stage (see `set-files/FundedTraderMarkets-5K-2Step/`); magics
  780101-780107 / 780201-780207 / 780301-780307; comments
  `FundedTraderMarkets-<stage>-<n>`. Flash ORB and Overnight Bias ORB keep their
  fixed source magics (91008071 / 91008012); the manifest `magic` column for
  those two is a planning label only.
- Index symbol on this server is **`US100`** (`US Tech 100 Index CFD`); the
  `ND100m` name in the server list serves no history.
- 90% add-on **declined** (70/30 split stands).
- Plans, terminal setup, watchdog and the corrected netting false-positive
  record: `live/2026-12-20-ops-plan.md`.

## Still open

- Confirm daily-loss balance-vs-equity basis and payout minimum with FTM support.
- An FTM profile for the local `vps_automation/daily_check.py` (not in this repo) (terminal id,
  magics, USD 4,500 floor / USD 5,400 target) is not built yet.
