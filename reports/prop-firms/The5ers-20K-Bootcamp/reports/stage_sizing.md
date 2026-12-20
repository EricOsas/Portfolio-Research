# The5ers $20k Bootcamp — stage sizing with real lot floors

The main prop engine sizes a book in continuous dollars. Real EAs size in
whole lots, and 0.01 lot is the smallest position the broker allows, so each
sleeve has a dollar risk floor. On a $5k step the floor, not the percentage,
decides the risk. This report models `risk_i = max(pct x balance, 0.01-lot 1R_i)`
per sleeve, with the evaluation book through Steps 1-3 and the funded book
after funding (the real switch, not a product of two independent runs). A payout
requires at least USD 300 gross (USD 150 net at the 50% split).

## 0.01-lot 1R per sleeve (mean losing trade at 0.01 lot, from the export)

| Sleeve | Instrument | 1R at 0.01 lot |
|---|---|---:|
| Gold X9 (Low) | XAUUSD | $9.90 |
| GotobiFix EURJPY | EURJPY | $1.04 |
| GotobiFix USDJPY | USDJPY | $1.03 |
| Open Drive | USTEC | $0.38 |
| Flash ORB | USTEC | $0.65 |
| Tokyo Coil | USDJPY | $1.67 |
| Overnight Bias ORB | USTEC | $0.61 |

Gold X9 is the binding floor: 0.01 lot is already $9.90 of mean risk, which is 0.20% of a $5k step by itself. The FX and index sleeves cost $0.38-$1.67 at the same minimum, so they cannot be scaled down to match a percentage either: the book is gold-heavy at minimum size.

## Scenarios

| Scenario | Stage 1 risk | Step 2 | Step 3 | Funded | Reach funded | Eval breach | First payout | Funded breach | Median payout days | Expected first payout |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A. Physical minimum, no scaling | 0.24% | 0.12% | 0.08% | 0.07% | 28.3% | 0.3% | 9.3% | 0.0% | 229 | $18 |
| B. 0.05%/sleeve, scaled | 0.34% | 0.25% | 0.21% | 0.20% | 74.7% | 0.2% | 49.6% | 0.0% | 215 | $98 |
| C. 0.125%/sleeve, scaled | 0.57% | 0.50% | 0.50% | 0.50% | 96.7% | 1.8% | 94.5% | 0.5% | 144 | $262 |
| D. 0.25%/sleeve, scaled | 1.00% | 1.00% | 1.00% | 1.00% | 81.3% | 18.7% | 78.9% | 25.7% | 80 | $332 |
| E. 0.5%/sleeve, scaled | 2.00% | 2.00% | 2.00% | 2.00% | 51.4% | 48.6% | 46.0% | 84.0% | 41 | $354 |
| F. Min eval, funded without X9 at 0.125%/sleeve | 0.34% | 0.25% | 0.21% | 0.50% | 74.7% | 0.2% | 54.3% | 0.2% | 211 | $124 |
| G. Min eval, funded without X9 at 0.25%/sleeve | 0.34% | 0.25% | 0.21% | 1.00% | 74.7% | 0.2% | 59.9% | 6.6% | 206 | $190 |

Realized risk is the average of (sum of sleeve dollar risk / start-of-day balance)
over that stage's trading days, so it shows the minimum-lot distortion directly.
"Reach funded" is the probability of passing all three steps; "first payout" includes
the funded stage; "funded breach" is conditional on reaching the funded account.

## Two-sleeve pairs

Pairs are the only books where the minimum-lot split is visible: the cheap sleeve
cannot be scaled down to match the expensive one, so the split is not 50/50.

| Pair | 0.01-lot risk (sleeve 1 / 2) | Total | % of $5k step | Split (1 / 2) | Reach funded | Eval breach | Payout | Funded breach | Balanced risk | Balanced payout | Balanced breach |
|---|---|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|
| Gold X9 (Low) + Overnight Bias ORB | $9.90 / $0.61 | $10.51 | 0.21% | 94% / 6% | 23.5% | 0.2% | 7.0% | 0.0% | $19.80 | 25.9% | 0.0% |
| GotobiFix EURJPY + Overnight Bias ORB | $1.04 / $0.61 | $1.65 | 0.03% | 63% / 37% | 0.0% | 0.0% | 0.0% | 0.0% | $2.08 | 0.0% | 0.0% |
| GotobiFix USDJPY + Overnight Bias ORB | $1.03 / $0.61 | $1.64 | 0.03% | 63% / 37% | 0.0% | 0.0% | 0.0% | 0.0% | $2.05 | 0.0% | 0.0% |
| Flash ORB + Overnight Bias ORB | $0.65 / $0.61 | $1.26 | 0.03% | 52% / 48% | 0.0% | 0.0% | 0.0% | 0.0% | $1.31 | 0.0% | 0.0% |
| Gold ORB (RBE) + Gold X9 (Low) | $8.23 / $9.90 | $18.13 | 0.36% | 45% / 55% | 84.6% | 1.9% | 65.7% | 0.0% | $19.80 | 73.3% | 0.0% |
| GotobiFix EURJPY + Tokyo Coil | $1.04 / $1.67 | $2.71 | 0.05% | 38% / 62% | 0.0% | 0.0% | 0.0% | 0.0% | $3.33 | 0.0% | 0.0% |

"Balanced" sizes both sleeves to the larger one's 0.01-lot risk (a placeable
whole-lot size for the cheap sleeve), so the book is no longer gold-dominated but
the total risk roughly doubles. The minimum-lot column is the gold-dominated
reality; the USD 25 equal-split model (12.50 per sleeve) is not placeable on Gold
X9 or Gold ORB (RBE), which need more than that for one 0.01 lot.

## Reading it

- Scenarios B-E all start from the same stage-1 floor, so stage 1 is nearly
  identical; the percentage only starts to bite on Steps 2-3 and funded.
- Scaling the funded book with the balance is what breaks it: at 0.125%/sleeve
  the funded book with Gold X9 breaches the 4% floor in more than half of paths.
- The fix in the percentage sweep was to drop Gold X9 from the funded book
  (F-G): at 0.125-0.25%/sleeve of a moving balance the gold book scales into
  breach. At the deployed fixed-dollar funded lots the opposite holds - see
  the funded-book section above.

## Books sized to a target risk, in whole 0.01 lots

0.01 lot is not a strategy choice, it is the broker floor. This table sizes each
book to a target risk instead, rounds down to 0.01 lots, and never goes below the
floor, so gold still overshoots its share.

| Book | Target | Lots | Actual risk | % of $5k | % of $20k | Reach funded | Eval breach | Payout | Funded breach | Median days |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Phase book (4 sleeves) | $25 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.06, GotobiFix USDJPY 0.06, Open Drive 0.16 | $28.37 | 0.57% | 0.14% | 77.5% | 0.6% | 51.2% | 0.0% | 215 |
| Phase book (4 sleeves) | $50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, GotobiFix USDJPY 0.12, Open Drive 0.32 | $46.85 | 0.94% | 0.23% | 88.9% | 5.9% | 78.8% | 0.0% | 179 |
| Phase book (4 sleeves) | $100 | Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, GotobiFix USDJPY 0.24, Open Drive 0.65 | $94.07 | 1.88% | 0.47% | 76.8% | 23.2% | 75.6% | 7.7% | 96 |
| Phase book (X9 + OBR pair) | $25 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.20 | $22.13 | 0.44% | 0.11% | 63.8% | 0.3% | 34.0% | 0.0% | 221 |
| Phase book (X9 + OBR pair) | $50 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.40 | $44.26 | 0.89% | 0.22% | 93.8% | 5.2% | 91.1% | 0.1% | 144 |
| Phase book (X9 + OBR pair) | $100 | Gold X9 (Low) 0.05, Overnight Bias ORB 0.81 | $99.02 | 1.98% | 0.50% | 74.2% | 25.8% | 72.9% | 16.2% | 71 |
| Funded book (no gold) | $25 | Flash ORB 0.09, GotobiFix EURJPY 0.06, Tokyo Coil 0.03, Overnight Bias ORB 0.10 | $23.24 | 0.46% | 0.12% | 0.0% | 0.0% | 0.0% | 0.0% | nan |
| Funded book (no gold) | $50 | Flash ORB 0.19, GotobiFix EURJPY 0.12, Tokyo Coil 0.07, Overnight Bias ORB 0.20 | $48.81 | 0.98% | 0.24% | 37.0% | 1.6% | 12.1% | 0.0% | 230 |
| Funded book (no gold) | $100 | Flash ORB 0.38, GotobiFix EURJPY 0.24, Tokyo Coil 0.14, Overnight Bias ORB 0.40 | $97.62 | 1.95% | 0.49% | 84.6% | 12.2% | 78.7% | 0.4% | 162 |
| Low-risk book (Flash + OBR) | $25 | Flash ORB 0.19, Overnight Bias ORB 0.20 | $24.65 | 0.49% | 0.12% | 0.1% | 1.4% | 0.0% | 0.0% | nan |
| Low-risk book (Flash + OBR) | $50 | Flash ORB 0.38, Overnight Bias ORB 0.40 | $49.29 | 0.99% | 0.25% | 34.9% | 11.2% | 15.8% | 0.0% | 219 |
| Low-risk book (Flash + OBR) | $100 | Flash ORB 0.76, Overnight Bias ORB 0.81 | $99.19 | 1.98% | 0.50% | 62.9% | 34.6% | 57.4% | 7.7% | 148 |

Reading: the cheap books only work once they are sized up, and their limit is
time, not risk. At USD 25 total the cheap pairs pass Step 1 in 96-99% of paths but
cannot finish three steps inside 252 days; at USD 50 they complete. Gold still
cannot be sized below 0.01 lot, so any gold book overshoots its target share.

## Flat-risk comparison: fixed USD 50, then the funded switch

For reference this places the four-sleeve gold book at a flat USD 50 target
through Steps 1-3, then switches to the approved funded book (Gold X9 (Low) 0.02
+ Overnight Bias ORB 0.49 + GotobiFix EURJPY 0.28 + Tokyo Coil 0.17, fixed lots).
Both stages share one path matrix, so the switch is simulated, not multiplied.
It is the comparison case, not the deployment: holding the dollar risk flat while
each step target doubles is what stretches the evaluation to hundreds of days. The
deployed plan is the stage-scaled seven-sleeve schedule below.
| Phase lots (USD 50) | Phase risk | Funded lots (USD 100) | Funded risk | Reach funded | Eval breach | First payout | Funded breach | Median payout days | Expected first payout |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|
| Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, GotobiFix USDJPY 0.12, Open Drive 0.32 | $46.85 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $107.25 | 88.7% | 6.2% | 84.1% | 0.2% | 169 | $228 |

Conditional first payout after funding is 94.8%; median payout on successful paths is $248.


## Gold X9 in the funded book (fixed dollars, approved lots)

The funded sets place fixed lots (`FixedLots` / `RiskMoney`, about USD 30 per
sleeve = 0.15% of USD 20,000), so this table prices the funded branch in fixed
dollars from whole 0.01 lots instead of a percentage of a moving balance. Same
seed, blocks and evaluation branch (seven-sleeve, 0.15%/sleeve, seed+91) as the
deployed row above; funded paths seed+1. Data: `funded_gold_books.csv`.

| Funded book | Lots | Book 1R | First payout | Funded breach | Median days | Expected first payout |
|---|---|---:|---:|---:|---:|---:|
| no-gold 4 (previous book) | Flash ORB 0.45, GotobiFix EURJPY 0.28, Tokyo Coil 0.17, Overnight Bias ORB 0.49 | $116.86 | 96.1% | 1.77% | 110 | $232 |
| no-gold 3 (OBR+Gotobi+Tokyo) | Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $87.45 | 96.2% | 0.31% | 114 | $220 |
| gold + Flash + Gotobi + Tokyo | Gold X9 (Low) 0.03, Flash ORB 0.45, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $116.60 | 96.7% | 2.41% | 101 | $290 |
| gold 0.01 + Flash + Gotobi + Tokyo | Gold X9 (Low) 0.01, Flash ORB 0.45, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $96.80 | 96.7% | 0.56% | 108 | $230 |
| gold + OBR + Gotobi + Tokyo | Gold X9 (Low) 0.03, Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $117.15 | 96.9% | 0.76% | 101 | $301 |
| gold 0.01 + OBR + Gotobi + Tokyo | Gold X9 (Low) 0.01, Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $97.35 | 96.9% | 0.08% | 106 | $238 |
| gold 0.02 + OBR + Gotobi + Tokyo | Gold X9 (Low) 0.02, Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $107.25 | 97.0% | 0.14% | 103 | $265 |

Reading: at the deployed fixed-dollar funded sizing, Gold X9 earns its place.
Gold at 0.01-0.02 lot with OBR + GotobiFix EURJPY + Tokyo Coil beats the previous
no-gold book on payout, funded breach and time to payout, and the same book without
gold loses most of the breach gain. Gold at 0.03 lot (what 0.15% of USD 20,000
buys) keeps the payout and speed but raises the funded breach several-fold and
roughly doubles the worst closed day — see the live decision note for the ladder
floating-loss and daily-pause read.

**Deployed funded book (owner decision 2026-12-20):** Gold X9 (Low) 0.02 +
Overnight Bias ORB 0.49 + GotobiFix EURJPY 0.28 + Tokyo Coil 0.17 — book 1R
USD 107.25, first payout 97.0%, funded breach 0.14%, median 103 days, expected
first payout USD 265, worst closed day -USD 259 (43% of the USD 600 daily pause).

## Payout cadence: time is the price of safety

The evaluation is three 6% steps. With percentage sizing the dollar risk grows
with every stage balance, so Step 2 carries twice Step 1 and the funded account
four times, instead of one fixed ladder held for months. The table sweeps the
per-sleeve percentage and reports first-payout probability, breaches and median
time to cash (252 trading days ~ 12 months).

| Eval book | Eval %/sleeve | Reach funded | Eval breach | First payout | Funded breach | Median payout days | ~Months | Expected first payout |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Four-sleeve gold book | 0.15% | 96.0% | 3.5% | 93.7% | 1.5% | 134 | 6.2 | $227 |
| Four-sleeve gold book | 0.20% | 90.1% | 9.9% | 89.1% | 1.9% | 110 | 5.1 | $217 |
| Four-sleeve gold book | 0.25% | 81.3% | 18.7% | 80.8% | 2.3% | 93 | 4.3 | $198 |
| Four-sleeve gold book | 0.30% | 73.3% | 26.7% | 73.0% | 2.6% | 80 | 3.7 | $180 |
| Four-sleeve gold book | 0.35% | 67.5% | 32.5% | 67.3% | 2.5% | 72 | 3.3 | $165 |
| Four-sleeve gold book | 0.40% | 61.6% | 38.4% | 61.2% | 2.7% | 65 | 3.0 | $150 |
| Four-sleeve gold book | 0.50% | 51.4% | 48.6% | 51.2% | 2.5% | 56 | 2.6 | $125 |
| Four-sleeve gold book | 0.60% | 46.8% | 53.2% | 46.5% | 2.7% | 50 | 2.3 | $114 |
| Four-sleeve gold book | 0.70% | 41.2% | 58.8% | 41.0% | 2.7% | 46 | 2.1 | $100 |
| Seven-sleeve diversified book | 0.15% | 97.0% | 3.0% | 96.1% | 2.0% | 109 | 5.0 | $236 |
| Seven-sleeve diversified book | 0.20% | 91.8% | 8.2% | 91.1% | 2.4% | 91 | 4.2 | $224 |
| Seven-sleeve diversified book | 0.25% | 85.4% | 14.6% | 84.7% | 2.5% | 78 | 3.6 | $208 |
| Seven-sleeve diversified book | 0.30% | 76.4% | 23.6% | 75.9% | 3.1% | 68 | 3.1 | $186 |
| Seven-sleeve diversified book | 0.35% | 68.9% | 31.1% | 68.5% | 3.0% | 61 | 2.8 | $168 |
| Seven-sleeve diversified book | 0.40% | 63.6% | 36.4% | 63.3% | 3.1% | 56 | 2.6 | $156 |
| Seven-sleeve diversified book | 0.50% | 54.1% | 45.9% | 53.9% | 2.6% | 49 | 2.3 | $131 |
| Seven-sleeve diversified book | 0.60% | 51.6% | 48.4% | 51.3% | 3.1% | 44 | 2.0 | $124 |
| Seven-sleeve diversified book | 0.70% | 47.9% | 52.1% | 47.7% | 2.9% | 40 | 1.8 | $116 |

**Recommended plan:** Seven-sleeve diversified book at 0.15%/sleeve
through Steps 1-3, then the funded book at 0.15%/sleeve (the sweep's funded branch is the previous no-gold book; the approved funded book
 is priced in the funded-book section above).
Reach funded 97.0%, evaluation breach 3.0%,
first payout 96.1% of all paths, funded breach 2.0%,
median 109 trading days (~5.0 months) to cash.

Risk per sleeve by stage (whole 0.01 lots, floored at the broker minimum):

| Stage balance | Target per sleeve | Lots placed | Actual book risk |
|---:|---:|---|---:|
| $5,000 | $7.50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.07, GotobiFix USDJPY 0.07, Flash ORB 0.11, Tokyo Coil 0.04, Open Drive 0.19, Overnight Bias ORB 0.12 | $52.77 |
| $10,000 | $15.00 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.14, GotobiFix USDJPY 0.14, Flash ORB 0.22, Tokyo Coil 0.08, Open Drive 0.39, Overnight Bias ORB 0.24 | $96.02 |
| $15,000 | $22.50 | Gold X9 (Low) 0.02, GotobiFix EURJPY 0.21, GotobiFix USDJPY 0.21, Flash ORB 0.34, Tokyo Coil 0.13, Open Drive 0.59, Overnight Bias ORB 0.36 | $151.50 |
| $20,000 | $30.00 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $107.25 |

The stage rule is mechanical: set each EA to the stage row above and change it
when the account steps up, instead of pinning one dollar risk for the whole
evaluation. Gold is still floored by 0.01 lot at every balance, so its realized
risk sits under the percentage target; the non-gold sleeves bind from Step 2 on.

Reaching a two-month first payout (~43 trading days) needs 0.70%/sleeve on the seven-sleeve diversified book: median 40 trading days, but evaluation breach 52% and only 48% of paths ever pay. The price of the two-month cadence is paid in failure probability, not in the book.

## How to place the stage schedule

Only Open Drive (`RiskPercent`) and Tokyo Coil (`RiskPct`) size off the balance
directly; the rest take fixed cash (`RiskMoney`) or fixed lots, so the stage scaling
is applied by hand: at the start of a step set each sleeve to that step's row and
leave the inputs untouched until the step closes.

| EA (file) | Input to set | What to enter |
|---|---|---|
| Gold X9 (`1. X9/Gold_X9_v6_3.mq5`) | `Lotsizing_Method` / `Manual_Lotsize` | `Manual_Lotsize` at the lots in the stage table |
| GotobiFix (`5. GotobiFix/GotobiFix.mq5`) | `Lots` per pair | the lots in the stage table |
| Flash ORB, Overnight Bias ORB, Tokyo Coil, Open Drive | `RiskMoney` with fixed-size switches off | the target per sleeve for that stage |

Gold X9's shipped `Tiered_Lotsizing` is not used: its per-trade budget at $5k is
about $1.50 per strategy, below the 0.01-lot floor, so the EA min-lots anyway and
manual lots make the schedule explicit. The only input change during the
evaluation is the step-up between stages. At the switch to the funded book the
deployed book is Gold X9 (Low) 0.02 + Overnight Bias ORB 0.49 + GotobiFix EURJPY
0.28 + Tokyo Coil 0.17 (Flash ORB out) - owner decision 2026-12-20, see the
funded-book section above.

After funding the payout cycle is every 10 trading days with a $300 gross minimum.
With this plan the median path banks 5.2 payouts over the
252-day horizon, a withdrawal roughly every two to three weeks, which is the
cadence that matters once the account is funded.


Model limits: closed-PnL only (no floating-loss breaches), no spread/slippage
beyond the export, no evaluation fees, funded scale-up ladder not modeled.
1R is a realized-loss proxy, not the initial stop.
