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

## What `risk_usd` means

`risk_usd` is **1R per trade** — the mean losing trade of that sleeve at those
lots, measured on the repo exports — **not** a cap, not a stop and not the
maximum loss the sleeve can take in a day. The set files size positions; they do
not bound them.

Consequences, observed on live account 26899008 (2026.11.30-12.04):

- Open Drive traded 0.39 lots and lost **USD 107.17** on 2026.12.04, against a
  stated 1R of USD 14.80 (7.2x). Its structural stop is 274.5 points, and the
  preset ships `RiskMoney=0.0`, `DailyLossLimitPct=0.0`, so nothing truncates it.
- The book's 1R is the sum of the column: **USD 96.03** in Phase-1, not the
  USD 105 that 7 x USD 15 would imply. Phase-2 USD 206.29, Phase-3 USD 305.68,
  Funded USD 116.86.
- Worst historical day of the Phase-1 book at these lots is **-USD 239.1**, i.e.
  95.6 % of the USD 250 static Step-1 max loss (the evaluation has **no daily
  loss limit**, so -USD 239 in one day is legal and untruncated). The tail lives
  in the sleeves' full structural stops, not in the 1R figures.

Keep the fixed lots. The 0.39 / 0.22 / 0.14 lot book is exactly what the
Monte Carlo and the exported trade lists were fitted on. Adding `RiskMoney` or a
daily guard to a sleeve makes the live book a **different** configuration and
voids its 23.6 % breach / 68-day frontier row until it is re-simulated.

## VPS load checklist (one folder per stage)

The week-1 account ran two books because a partial load went unnoticed: the
plan lots (Gotobi 0.12, OpenDrive 0.32) on 11.30-12.02, then the Phase-1 set lots
(0.14 / 0.39) from 12.01-12.03. Load a stage as a unit and verify before
enabling trading.

1. **One stage at a time.** Load every `.set` from a single stage folder
   (`Phase-1`, `Phase-2`, `Phase-3`, `Funded`). Never mix folders on one account.
2. **Match the magic range to the stage.** 760101-760107, 760201-760207,
   760301-760307, 760401-760404. A magic outside the stage range means a stale
   set is still attached.
3. **Check the comment prefix.** Entries must read `The5ers-Phase-1-x`,
   `The5ers-Phase-2-x`, `The5ers-Phase-3-x` or `The5ers-Funded-x`. A missing or
   foreign prefix = wrong set.
4. **Read the lot in the EA panel** against the table above before enabling
   trading. Every sleeve: X9 0.01/0.03/0.04, Gotobi EUR 0.14/0.28/0.43,
   Gotobi USD 0.14/0.29/0.43, Flash 0.22/0.45/0.68, Tokyo risk-sized
   (RiskMoney 13.34/28.34/43.35), OpenDrive 0.39/0.79/1.18, OB 0.24/0.49/0.73.
   Tokyo Coil sizes by money, so its lot varies with the stop - that is expected;
   the others are fixed lots and must match exactly.
5. **Snapshot the Expert Advisor panel** (right-click > Save, or screenshot)
   after loading and keep it with the stage. That is the only record of what was
   actually attached when a trade was taken.
6. **Re-check after any restart.** Terminal restart, VPS reboot and recompile all
   re-read inputs. Compare the panel again; do not assume the previous session's
   inputs survived.
