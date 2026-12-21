# Funded Trader Markets $5,000 2-Step Plus — 70% vs 90% profit-split add-on

Rules checked 2026-12-20 from the official FTM pages. Full rule set:
`reports\account_rules.json`. Model and data: `analysis\analyze_fundedtrader_addon.py`,
`analyze_fundedtrader_addon_details.py`, `analyze_fundedtrader_addon_metrics.py`.

## Verdict

Do **not** take the 90% add-on. Evaluation-phase Shield makes the account
unreachable at the book's normal risk.

| Metric (7-strategy book, USD 25.00 book target = USD 3.57/sleeve, 5,000 paths, 252 days) | 70% split | 90% add-on |
|---|---|---|
| Evaluation pass probability | **99.3%** | **35.2%** |
| Evaluation failure — daily DD | 0.0% | 0.0% |
| Evaluation failure — max DD | 0.0% | 0.0% |
| Evaluation failure — Shield (2nd hard breach) | n/a | **64.8%** |
| Expected payout, 3 months | $5.15 | $4.19 |
| Expected payout, 6 months | $109.94 | $66.93 |
| Expected payout, 12 months | **$434.14** | **$190.49** |
| Funded breach rate | 93.9% | 96.6% |
| Funded account closure rate | 0.0% | 0.0% |
| First payout conditional on funding | 98.9% | 100.0% |
| Median days to first payout | 27 | 27 |

## Break-even

The 90% add-on only becomes the better choice if the probability of an
evaluation-phase Shield hard breach is below **10.6%**. The observed
evaluation hard-breach rate at this sizing is **64.8%** — six times the
break-even level. Even the $12.50 book rung (half risk) fails 73.3%.

Counterfactual with the add-on but no evaluation Shield (`90_no_eval_shield`):
12-month payout $485.74 vs $434.14 for 70% — the 90% split alone is worth
~$51/year. The evaluation Shield is what costs the ~$244/year.

## Shield breach distribution (1009-day validation window, USD 25.00 book target)

| Item | Value |
|---|---|
| Days with ≥1 Shield breach (net-equity basis) | 22 / 1009 = 2.18% |
| Days with ≥1 breach (gross-negative-position basis) | 25 |
| Worst combined floating loss | −$172.36 |
| Worst combined floating loss, gross-negative basis | −$172.36 |
| Median worst floating loss per day | −$4.17 |
| 5th-percentile worst floating loss | −$31.97 |
| Minutes at or below −$50 | 5,266 |
| Minutes in −$45..−$50 band | 794 |
| Worst-history share with ≥1 funded breach (sim) | 99.58% |
| Worst-history share with ≥2 funded breaches (sim) | 97.62% |
| Mean funded breaches per 12-month path | 6.67 |

Attribution of the worst floating loss per breach day: Gold X9 (Low) 19 of 22
days, GotobiFix USDJPY 2, Open Drive 1. Hour (UTC) spread across 0–22 with a
cluster at 12:00–22:00 UTC. Full list: `reports\shield_breach_days.csv`.
Chart: `charts\shield_breach_days.png`.

## Funded-only payout comparison (identical Shield ladder for both splits)

Same historical path through the funded stage, no evaluation:

| Split start | 3-month | 6-month | 12-month | Breach ≥1 | Breach ≥2 | Closure |
|---|---|---|---|---|---|---|
| 70/30 | $189.28 | $352.50 | $577.56 | 99.58% | 97.62% | 0.08% |
| 90/10 | $221.38 | $396.15 | $624.86 | 99.58% | 97.62% | 0.08% |

The split ladder that applies after the first violation is identical, so 90%
stays better once funded: +$47.29, or +8.2%, over 12 months. The add-on pays
only if the evaluation can be survived, and it cannot at this trade rate.

## Section by section

### Sizing ladder (7-strategy book)

| Per-sleeve target | Book 1R | 1R % of $5k | Shield in 1R | Days breaching | Pass 70 | Pass 90 | Shield fail 90 | Payout 12m 70 | Payout 12m 90 |
|---|---|---|---|---|---|---|---|---|---|
| $10 | $17.30 | 0.346% | 2.89 | 20 | 95.78% | 24.82% | 75.18% | $249.82 | $83.89 |
| $15 | $21.39 | 0.428% | 2.34 | 21 | 97.82% | 28.86% | 71.08% | $319.75 | $117.04 |
| $20 | $23.42 | 0.468% | 2.14 | 22 | 98.70% | 29.66% | 70.28% | $350.45 | $134.96 |
| $25 | $29.17 | 0.583% | 1.71 | 22 | 99.22% | 37.22% | 62.78% | $438.43 | $198.70 |
| $30 | $33.88 | 0.678% | 1.48 | 24 | 99.62% | 34.28% | 65.72% | $476.99 | $195.72 |
| $40 | $41.66 | 0.833% | 1.20 | 32 | 89.04% | 28.52% | 67.74% | $437.84 | $161.88 |

Full sweep across all 5 books × 6 risk levels:
`reports\addon_comparison.csv`. Best 70% row: 7-strategy at $30 ($476.99).
Best 90% row: 7-strategy at $30 ($195.72). Best 90% payout is 59% below the
best 70% payout.

### Risk sensitivity

| Risk scale vs $25 base | Book 1R | Pass 70 | Pass 90 | Shield fail 90 | Payout 12m 70 | Payout 12m 90 |
|---|---|---|---|---|---|---|
| −50% ($12.50) | $17.68 | 95.98% | 26.66% | 73.32% | $268.99 | $99.60 |
| −25% ($18.75) | $23.42 | 98.44% | 29.80% | 70.20% | $351.49 | $134.00 |
| 0% ($25) | $29.17 | 99.26% | 35.02% | 64.98% | $435.56 | $188.12 |
| +25% ($31.25) | $33.88 | 99.70% | 33.70% | 66.30% | $483.59 | $198.77 |

No risk scale survives the evaluation Shield: passing is <36% everywhere. File:
`reports\addon_sensitivity.csv`.

Note: the headline table and the funded-only table use the detail-metrics seed;
the sensitivity rows use a separate bootstrap seed, so the same $25 rung differs
by ±0.4 pp (99.26% vs 99.22%, $188.12 vs $190.49).

### What the model assumed

- Day boundary 22:00 UTC (17:00 ET), matching the daily-loss snapshot.
- Profit days: at least 0.5% of the initial balance ($25 on $5,000) net day PnL.
- Phase 2 target $250 above the phase-2 starting balance.
- On-demand payouts: pay whenever the funded balance is above $5,000 with five
  profitable days banked; funded balance resets to $5,000 after each payout.
- Shield split reductions use the same absolute ladder from either start rate.
- Payouts and evaluation fees: account fee excluded.
- Fees, commissions and swap: as recorded in the MT5 ledger.

### Data and reconstruction

- 42,282 usable MT5 trades, 20 strategies; 8,312 trades in the 7 candidate-book
  strategies.
- MT5 export has no `mae`/`mfe`/entry-price columns (100% null), so entry price
  and per-trade MAE/MFE were reconstructed from 1-minute OHLC bars
  (`analysis\_ftm_excursions.py` → `excursions.parquet`). In-bar rate 0.494;
  per-lot median MAE/MFE: Gold X9 Low −385/+741 over 93 bars, Flash ORB
  −46.9/+66.2, Tokyo Coil −138/+187, Overnight Bias ORB −45.8/+57.4, Open
  Drive −32.1/+42.3, GotobiFix EURJPY −56.7/+97.6, GotobiFix USDJPY −54.1/+103.
- 1-minute resolution cannot see sub-minute spikes; the breach counts are a
  floor, not a ceiling.
- Validation window: 2024-02-23 → 2026-11-27, 1009 trading days, 1,452,960
  minute grid cells.

### Historical floating equity — availability

No account-level floating equity series exists in the exports. Reconstructed
from per-trade MAE/MFE against 1-minute bars. Exact trade-level data that would
replace the reconstruction: per-position entry fill timestamp and price, exit
timestamp and price, volume, and the minute-level mark-to-market of every open
position (or the broker's own account equity tick log).

## Ratings (1–10)

| Dimension | Rating | Reason |
|---|---|---|
| Rule evidence | 8 | Targets, daily/max loss, min days, split ladder and add-on all read from official FTM pages; daily-loss basis (balance vs equity) and payout minimum still need a support confirm |
| Sizing fit to daily DD | 8 | Worst day −$172.36 vs −$200 limit; no simulation daily-DD failure |
| Sizing fit to max DD | 6 | Static $500 floor; the 40K drawdown in history is −$172.36, so the buffer looks reasonable but not tested by a deep one-sided day |
| Shield survival (70% funded) | 5 | Breach expected on ~99.6% of paths; split degrades within the first years |
| Shield survival (90% eval) | 1 | 62.8–64.8% hard-fail in evaluation |
| Add-on recommendation | 2/10 for 90% | 12-month payout halves vs 70% |
| Data quality | 7 | Full day-level MT5 ledger; floating equity is reconstructed, not recorded |

## Open questions before any live action

- Confirm with FTM support whether the daily loss is measured on balance or
  equity at the 17:00 ET snapshot (modeled as snapshot − 4% of initial balance).
- Confirm the funded payout minimum and on-demand mechanics; the model pays on
  demand without a minimum.
- Confirm the Shield ladder applies from a 90% starting split exactly as the
  FAQ describes from 70%.
- No live deployment done; the account is purchased but untouched.
