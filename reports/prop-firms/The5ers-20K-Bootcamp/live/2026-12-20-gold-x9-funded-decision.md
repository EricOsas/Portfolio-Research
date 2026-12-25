# Gold X9 (Low) in the The5ers $20k Bootcamp funded book — decision note

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Read-only analysis, 2026-12-20. No set file, terminal, or VPS state touched.
Same engine, calibration, validation window and seed/block bootstrap as
`analysis/analyze_the5ers_sizing.py` (eval branch = deployed seven-sleeve
book at 0.15%/sleeve, seed+91; funded branch seed+1, 5,000 paths x 252 days).
Sizing is the deployed funded rule: fixed lots (`FixedLots` / `RiskMoney`,
about USD 30 per sleeve = 0.15% of USD 20,000) from whole 0.01 lots.
Data: [`../reports/funded_gold_books.csv`](../reports/funded_gold_books.csv).

## 1. Funded-book comparison (first seed)

| Funded book | Book 1R | First payout | Funded breach | Median days | Expected first payout |
|---|---:|---:|---:|---:|---:|
| no-gold 4 (deployed) | $116.86 | 96.1% | 1.77% | 110 | $232 |
| no-gold 3 (OBR+Gotobi+Tokyo) | $87.45 | 96.2% | 0.31% | 114 | $220 |
| gold 0.03 + Flash + Gotobi + Tokyo | $116.60 | 96.7% | 2.41% | 101 | $290 |
| gold 0.01 + Flash + Gotobi + Tokyo | $96.80 | 96.7% | 0.56% | 108 | $230 |
| gold 0.03 + OBR + Gotobi + Tokyo | $117.15 | 96.9% | 0.76% | 101 | $301 |
| gold 0.01 + OBR + Gotobi + Tokyo | $97.35 | 96.9% | 0.08% | 106 | $238 |
| gold 0.02 + OBR + Gotobi + Tokyo | $107.25 | 97.0% | 0.14% | 103 | $265 |

Seed robustness (7 fresh seeds, same books):

| Funded book | First payout (range) | Funded breach (range) | Median days |
|---|---|---|---:|
| no-gold 4 (deployed) | 96.4% (96.0–96.8) | 1.87% (1.70–2.07) | 109 |
| no-gold 3 (OBR+Gotobi+Tokyo) | 96.6% (95.9–97.1) | 0.28% (0.19–0.37) | 114 |
| gold 0.03 + Flash + Gotobi + Tokyo | 96.8% (96.4–97.2) | 2.55% (2.30–2.72) | 101 |
| gold 0.03 + OBR + Gotobi + Tokyo | 97.1% (96.6–97.4) | 0.87% (0.62–1.07) | 100 |
| gold 0.01 + OBR + Gotobi + Tokyo | 97.1% (96.6–97.4) | 0.10% (0.06–0.17) | 106 |
| gold 0.02 + OBR + Gotobi + Tokyo | 97.1% (96.7–97.5) | 0.22% (0.14–0.31) | 102 |

Facts that drive the read:

- The big funded win is **dropping Flash ORB**, and Flash is the one sleeve
  that double-ups USTEC with Overnight Bias ORB. No-gold 3 already cuts funded
  breach 1.87% -> 0.28% and lifts payout 96.4% -> 96.6%, at a cost of 5 days.
- Adding Gold X9 to that book then adds **+0.5 pp payout and −3 to −8 days**
  and cuts funded breach again (0.28% -> 0.10% at 0.01 lot, 0.22% at 0.02).
- Gold at 0.03 lot (the full 0.15%-of-$20k share) keeps the payout and the
  speed but lifts funded breach to 0.76–0.87% and roughly doubles the worst
  closed day and drawdown.
- The Flash-based books (gold + Flash, gold 0.03 + Flash) are worse than the
  deployed no-gold book on breach, so gold only pays its way when Flash is
  already out.

Worst closed day / drawdown over the validation window at these lots:

| Funded book | Worst day | vs $600 pause | Worst DD | vs $800 loss |
|---|---:|---:|---:|---:|
| no-gold 4 (deployed) | −$205.89 | 34% | −$564.04 | 70% |
| no-gold 3 (OBR+Gotobi+Tokyo) | −$233.38 | 39% | −$445.53 | 56% |
| gold 0.03 + OBR + Gotobi + Tokyo | −$383.35 | 64% | −$649.52 | 81% |
| gold 0.02 + OBR + Gotobi + Tokyo | −$259.24 | 43% | −$469.14 | 59% |
| gold 0.01 + OBR + Gotobi + Tokyo | −$233.38 | 39% | −$403.66 | 50% |

## 2. Rules verified this session (primary sources, 2026-12-20)

| Rule | Verified text | Source |
|---|---|---|
| Funded max loss | 4% / $800 of the $20k Pro account | the5ers.com/bootcamp |
| Funded profit target | 5% / $1,000 per scale step | the5ers.com/bootcamp |
| Daily pause | 3%, Pro (funded) only; measured at 00:00 from the **higher of balance or equity**; hitting it closes all open trades and disables the account until next day — a pause, not a breach | /faqs/how-does-the-daily-pause-work/ (upd. 2026-11-30) |
| Loss floor | equity stop-out; allowance grows with profit (5% of $10k = floor $9,500 stays $9,500 at $10,300) | /faqs/what-is-drawdown-and-how-is-it-calculated/ (2026-07-22) |
| Leverage | **1:30 for all accounts**, margin requirements apply | /bootcamp/ + /faqs/how-does-the-bootcamp-program-work/ |
| News | allowed except bracketing | /faqs/how-does-the-bootcamp-program-work/ |
| Overnight / weekend | allowed; index weekend swaps high | same |
| Payouts | first request 14 days after Pro, then every 2 weeks; cycle resets on scale; 50/50 at $20k | same |
| Allowed practice | "repeatedly concentrating risk in a single instrument or group of correlated instruments … beyond what market-standard risk management would permit" is prohibited | /faqs/prohibited-trading-practices/ |

Rule change vs `account_rules.json` (2026-11-22): leverage was recorded as
"1:30 FX; 1:25 metals and indices". The Bootcamp page and FAQ both now say
**1:30 for all accounts**. Updated in the JSON; no gold margin penalty.

## 3. The rule the closed-trade model cannot see: the ladder vs the 3% pause

The5ers has no per-symbol floating-loss auto-close (that is Moneta's 2% rule).
Here the floating exposure hits the **3% daily pause** ($600 from 00:00
balance/equity, asset-closing, next-day resume), and the 4% equity stop-out
($19,200 floor while profits are kept).

X9 opens up to **15 same-side legs** on XAUUSD (723 trade days: median 2,
p90 5, p99 9, max 15; ≥4 legs 134 days, ≥6 45, ≥8 16, ≥10 3, ≥11 2, ≥15 1;
validation 2024-01-01+ median 2, max 15).

| X9 lots | 1R/leg | 6 legs open | 11 legs | 15 legs (max) | Margin 1:30 at 15 legs |
|---:|---:|---:|---:|---:|---:|
| 0.03 | $29.70 | $178 | $327 | $445 (74% of $600) | $5,854 = 29% of $20k |
| 0.02 | $19.80 | $119 | $218 | $297 (50% of $600) | $3,903 = 20% |
| 0.01 | $9.90 | $59 | $109 | $148 (25% of $600) | $1,951 = 10% |

Margin uses the last export price, $3,902.95 (2026-10-30). Open 1R is the mean
losing trade per leg, not a worst case: the worst closed trade at 0.01 lot is
−4.83R, and the worst validation day for X9 alone is −12.54R (at 0.03 lot,
−$372; measured −$383 for the whole gold book above).

So at 0.03 lot one ladder day can sit at 74% of the daily pause before any
other sleeve is open, and the whole-gold-book closed worst day is already 64%
of it. At 0.02 it is 50% / 43%; at 0.01 it is 25% / 39% and the $800 floor is
only ever 50% consumed. Exports carry no MAE/MFE (0 of 1,871 X9 trades), so
intraday floating beyond the closed day cannot be measured — only bounded by
the leg count. 426 of 1,871 X9 trades span midnight (swap charged; the R
multiples already include it).

## 4. Comparison with the Moneta $10k finding

| | Moneta $10k 2-Step | The5ers $20k Bootcamp |
|---|---|---|
| Funded sample | USD 100 target, gold 0.02 | $30/sleeve, gold 0.02 = $19.80 1R |
| Gold book | gold 0.02 + OBR 0.40 + Gotobi 0.24 + Tokyo 0.14 | gold 0.02 + OBR 0.49 + Gotobi 0.28 + Tokyo 0.17 |
| No-gold funded | 97.7% payout / 0.60% breach / 133 d | 96.1% / 1.77% / 110 d |
| Gold funded | 100.0% / 0.14% / 87 d | 97.0% / 0.14% / 103 d |
| Rule at risk | 2% same-symbol floating trigger ($200) | 3% daily pause ($600, soft, equity-based); 4% floor ($800) |
| Gold size that stays clean | 0.02 lot ($19.80 1R) | 0.01–0.02 lot |

Same direction on both firms: gold belongs, sized 0.01–0.02 lot, and the
funded breach drops by roughly an order of magnitude. The5ers needs gold
smaller than the 0.15% dial implies (0.03) because there is no same-symbol
cap to stop a ladder day, only the $600 pause.

## 5. Ratings (1–10)

| Dimension | Rating | Note |
|---|---:|---|
| Evidence quality | 8 | Same engine/seed as the deployed report, 7-seed robustness, primary rules re-read today. Closed-PnL only, no floating loss, no swap/commission in the sim, small absolute breach counts. |
| Gold-in-funded statistical case | 8 | Payout +0.5 pp, breach −3 to −17× the deployed book, days −4 to −7, holds on every seed. Carried by dropping Flash first, then gold at 0.01–0.02 adds the rest. |
| Gold-in-funded rule-risk case | 6 | No per-symbol floating trigger, but 15-leg ladder + 1:30 margin (20–29% at 0.02–0.03) + the "concentrated exposure" prohibited-practice clause; pause is equitable and can close ladder legs intraday. |
| Overall confidence | 7 | Recommend gold at 0.01–0.02 lot in the funded book and drop Flash ORB; do not hand gold the full 0.03 lot until a live ladder day is observed. |

## 6. Recommendation

Funded book -> **Gold X9 (Low) 0.02 + Overnight Bias ORB 0.49 + GotobiFix
EURJPY 0.28 + Tokyo Coil 0.17** (drop Flash ORB; gold at 0.02, not 0.03).
Expected first payout $265 vs $232, median 103 vs 110 days, funded breach
0.14% vs 1.77%, worst closed day −$259 (43% of the pause) vs −$206, DD −$469
(59% of the floor).

- Conservative alternative: same book with gold at 0.01 ($9.90 1R, 0.05% of
  $20k): payout 96.9%, breach 0.08%, 106 days, worst day −$233, DD −$404.
- Do not add gold to the Flash book and do not run gold at 0.03 in funded
  (breach 0.76–0.87%, worst day 64–68% of the pause, margin 29% at 15 legs).

**Applied 2026-12-20 after owner approval.** Funded `.set` files regenerated at
Gold X9 (Low) 0.02 + Overnight Bias ORB 0.49 + GotobiFix EURJPY 0.28 + Tokyo
Coil 0.17 (`analysis/analyze_the5ers_sizing.py` `FUNDED_APPROVED_BOOK` /
`FUNDED_APPROVED_LOTS` → `analysis/build_set_files.py`), published to
`set-files/The5ers-20K-Bootcamp/Funded` and copied to the VPS set folder. The
live account 26899008 is still in Phase-1 evaluation, so the attached Phase-1
charts were not touched; the funded sets load when the account reaches funded.

Question: do you approve changing the funded book to Gold X9 (Low) 0.02 +
OBR 0.49 + GotobiFix EURJPY 0.28 + Tokyo Coil 0.17 (Flash ORB out)?
