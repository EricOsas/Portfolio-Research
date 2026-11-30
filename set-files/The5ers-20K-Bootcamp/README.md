# The5ers $20,000 Bootcamp — EA set files

Load one file per chart. The `.set` files override the sizing, magic and
enable inputs only; every other strategy input keeps its shipped default.
They also pin the news guard off (`News_Impact=0`, `News_Flatten_Before=false`)
because that is the condition the sizing exports were produced under; re-enable
it deliberately in the terminal once the calendar source is confirmed.

## Phase-1

USD 5,000 step balance at 0.30% per sleeve, USD 15.00 per sleeve

Book target USD 105 per trade (actual USD 96.02, 91% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.01 | 9.90 | 760101 |
| 2 | GotobiFix EURJPY | EURJPY | 0.14 | 14.58 | 760102 |
| 3 | GotobiFix USDJPY | USDJPY | 0.14 | 14.36 | 760103 |
| 4 | Flash ORB | USTEC | 0.22 | 14.38 | 760104 |
| 5 | Tokyo Coil | USDJPY | 0.08 | 13.34 | 760105 |
| 6 | Open Drive | USTEC | 0.39 | 14.80 | 760106 |
| 7 | Overnight Bias ORB | USTEC | 0.24 | 14.67 | 760107 |

## Phase-2

USD 10,000 step balance at 0.30% per sleeve, USD 30.00 per sleeve

Book target USD 210 per trade (actual USD 206.29, 98% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.03 | 29.70 | 760201 |
| 2 | GotobiFix EURJPY | EURJPY | 0.28 | 29.15 | 760202 |
| 3 | GotobiFix USDJPY | USDJPY | 0.29 | 29.76 | 760203 |
| 4 | Flash ORB | USTEC | 0.45 | 29.41 | 760204 |
| 5 | Tokyo Coil | USDJPY | 0.17 | 28.34 | 760205 |
| 6 | Open Drive | USTEC | 0.79 | 29.97 | 760206 |
| 7 | Overnight Bias ORB | USTEC | 0.49 | 29.96 | 760207 |

## Phase-3

USD 15,000 step balance at 0.30% per sleeve, USD 45.00 per sleeve

Book target USD 315 per trade (actual USD 305.67, 97% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.04 | 39.60 | 760301 |
| 2 | GotobiFix EURJPY | EURJPY | 0.43 | 44.77 | 760302 |
| 3 | GotobiFix USDJPY | USDJPY | 0.43 | 44.12 | 760303 |
| 4 | Flash ORB | USTEC | 0.68 | 44.44 | 760304 |
| 5 | Tokyo Coil | USDJPY | 0.26 | 43.35 | 760305 |
| 6 | Open Drive | USTEC | 1.18 | 44.77 | 760306 |
| 7 | Overnight Bias ORB | USTEC | 0.73 | 44.63 | 760307 |

## Funded

USD 20,000 funded balance at 0.15% per sleeve, USD 30.00 per sleeve

Book target USD 120 per trade (actual USD 116.86, 97% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Flash ORB | USTEC | 0.45 | 29.41 | 760401 |
| 2 | GotobiFix EURJPY | EURJPY | 0.28 | 29.15 | 760402 |
| 3 | Tokyo Coil | USDJPY | 0.17 | 28.34 | 760403 |
| 4 | Overnight Bias ORB | USTEC | 0.49 | 29.96 | 760404 |

## How to load a stage

1. Open one chart per row in the table and attach that EA.
2. `Right click > Load` the matching `.set` from this folder (or drag it onto the chart).
3. Confirm the size shown in the EA panel before enabling trading.
4. Keep the listed magic numbers: they separate stages in the report exports.

Sizing is written as whole lots because the broker minimum (0.01 lot) is the binding
constraint: on XAUUSD one 0.01 lot already risks USD 9.90
at the model's 1R, so the gold sleeve always runs at that floor. Any percent or cash
input under the floor silently becomes 0.01 lot anyway.

### Before going live

- Check the broker's contract size and minimum volume for each symbol.
- Confirm the chart timeframes each EA expects (see its `MODEL.md`).
- Run one day on demo to compare the risk the EA reports against the table above.

### Stage notes

- The risk is a share of the balance each step is actually traded on: 0.30% per sleeve in
  Phase 1-3 (USD 15 / 30 / 45), 0.15% per sleeve once funded (USD 30). Lot counts therefore
  rise with the stage balance; do not carry Phase 1 lots into Phase 2.
- The seven-sleeve evaluation book is Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY +
  Flash ORB + Tokyo Coil + Open Drive + Overnight Bias ORB. Each step needs 6% inside a
  static 5% floor, so the book is diversified rather than concentrated.
- The funded stage drops Gold X9 and Open Drive and runs Flash ORB + GotobiFix EURJPY +
  Tokyo Coil + Overnight Bias ORB at 0.15%. Keeping gold in the funded book produced the
  ~41% funded breach in the earlier model.
- Modelled outcome at 0.30%/sleeve: 76% reach the funded stage, 24% breach during a step,
  76% of those funded take a payout, median first payout about 68 trading days, ~USD 186
  per payout cycle. At 0.15%/sleeve the odds rise to 96% but the median wait is 109 days.
- The magic numbers differ per stage so an export can attribute a pass to the stage that
  earned it.
