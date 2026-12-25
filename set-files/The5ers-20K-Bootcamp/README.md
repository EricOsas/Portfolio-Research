# The5ers $20,000 Bootcamp â€” EA set files

Load one file per chart. The `.set` files override the sizing, magic and
enable inputs only; every other strategy input keeps its shipped default.
They also pin the news guard on (`News_Impact=1` red folder, `News_Window=10`
= 5 minutes before + 5 minutes after, position changes paused in the window,
no pre-news flatten, pendings cancelled) because every firm modelled here
bans opening and closing around high-impact releases. The terminal must allow
WebRequest to `https://nfs.faireconomy.media/` or entries stay blocked.

## Phase-1

USD 5,000 step balance at 0.15% per sleeve, USD 7.50 per sleeve

Book target USD 52.50 per trade (actual USD 52.77, 101% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.01 | 9.90 | 760101 |
| 2 | GotobiFix EURJPY | EURJPY | 0.07 | 7.29 | 760102 |
| 3 | GotobiFix USDJPY | USDJPY | 0.07 | 7.18 | 760103 |
| 4 | Flash ORB | USTEC | 0.11 | 7.19 | 760104 |
| 5 | Tokyo Coil | USDJPY | 0.04 | 6.67 | 760105 |
| 6 | Open Drive | USTEC | 0.19 | 7.21 | 760106 |
| 7 | Overnight Bias ORB | USTEC | 0.12 | 7.34 | 760107 |

## Phase-2

USD 10,000 step balance at 0.15% per sleeve, USD 15.00 per sleeve

Book target USD 105.00 per trade (actual USD 96.02, 91% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.01 | 9.90 | 760201 |
| 2 | GotobiFix EURJPY | EURJPY | 0.14 | 14.58 | 760202 |
| 3 | GotobiFix USDJPY | USDJPY | 0.14 | 14.36 | 760203 |
| 4 | Flash ORB | USTEC | 0.22 | 14.38 | 760204 |
| 5 | Tokyo Coil | USDJPY | 0.08 | 13.34 | 760205 |
| 6 | Open Drive | USTEC | 0.39 | 14.80 | 760206 |
| 7 | Overnight Bias ORB | USTEC | 0.24 | 14.67 | 760207 |

## Phase-3

USD 15,000 step balance at 0.15% per sleeve, USD 22.50 per sleeve

Book target USD 157.50 per trade (actual USD 151.50, 96% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.02 | 19.80 | 760301 |
| 2 | GotobiFix EURJPY | EURJPY | 0.21 | 21.86 | 760302 |
| 3 | GotobiFix USDJPY | USDJPY | 0.21 | 21.55 | 760303 |
| 4 | Flash ORB | USTEC | 0.34 | 22.22 | 760304 |
| 5 | Tokyo Coil | USDJPY | 0.13 | 21.67 | 760305 |
| 6 | Open Drive | USTEC | 0.59 | 22.38 | 760306 |
| 7 | Overnight Bias ORB | USTEC | 0.36 | 22.01 | 760307 |

## Funded

USD 20,000 funded balance at 0.15% per sleeve, USD 30.00 per sleeve (Gold X9 (Low) pinned at 0.02 lot = USD 19.80)

Book target USD 120.00 per trade (actual USD 107.25, 89% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.02 | 19.80 | 760401 |
| 2 | Overnight Bias ORB | USTEC | 0.49 | 29.96 | 760402 |
| 3 | GotobiFix EURJPY | EURJPY | 0.28 | 29.15 | 760403 |
| 4 | Tokyo Coil | USDJPY | 0.17 | 28.34 | 760404 |

## How to load a stage

0. Apply the chart template **first** - no EA goes on a chart that has none. Gold =
   `EricWhite-Orange.tpl` (fallback `EricWhite-Blue.tpl`), NAS/DE40 = `EricWhite-Blue.tpl`,
   any XXXJPY = `EricWhite-Black.tpl`, anything else = `EricWhite-Blue.tpl`. The templates
   live in `MQL5\Profiles\Templates`; copy that folder from an existing terminal when
   deploying a fresh one.
1. Open one chart per row in the table and attach that EA.
2. `Right click > Load` the matching `.set` from this folder (or drag it onto the chart).
3. Confirm the size shown in the EA panel before enabling trading.
4. Keep the listed magic numbers: they separate stages in the report exports.

Sizing is written as whole lots because the broker minimum (0.01 lot) is the binding
constraint: on XAUUSD one 0.01 lot already risks USD 9.90
at the model's 1R, so the gold sleeve always runs at that floor. Any percent or cash
input under the floor silently becomes 0.01 lot anyway.

### Before going live

- Complete the [contract spec checklist](../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md)
  for every planned execution symbol before book sizing and again before deployment.
- Confirm the chart timeframes each EA expects (see its `MODEL.md`).
- Run one day on demo to compare the risk the EA reports against the table above.

### Stage notes

- Risk is a share of the balance each step is actually traded on: 0.15% per sleeve on all three steps (USD 7.50 / 15.00 / 22.50) and 0.15% once funded (USD 30.00). Lot counts rise with the stage balance; do not carry Phase-1 lots into Phase 2.
- Gold X9 (Low) is floored by the 0.01-lot minimum, which already risks about USD 9.90 at
  Step 1. That is 0.20% of USD 5,000, above the 0.15% target, so the realised book 1R is a
  little over target in Phase 1 and lands on it from Phase 3 onward.
- The seven-sleeve evaluation book is Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY +
  Flash ORB + Tokyo Coil + Open Drive + Overnight Bias ORB. Each step needs 6% inside a
  static 5% floor, so the book is diversified rather than concentrated.
- The funded stage runs Gold X9 (Low) 0.02 + Overnight Bias ORB 0.49 + GotobiFix EURJPY
  0.28 + Tokyo Coil 0.17 (Flash ORB and Open Drive dropped). Owner decision 2026-12-20;
  evidence in `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-20-gold-x9-funded-decision.md`.
  Gold is pinned at 0.02 lot (USD 19.80 1R, 0.10% of USD 20,000) rather than the 0.15% dial:
  The5ers has no per-symbol floating-loss cap, and X9 opens up to 15 same-side XAUUSD legs
  (11 legs = USD 218 open 1R at 0.02, 15 legs = USD 297, vs the USD 600 3% daily pause).
  Modelled: 97.0% first payout, 0.14% funded breach, median 103 trading days, worst closed
  validation day -USD 259 (43% of the pause). Gold at 0.03 lot raises the funded breach to
  0.76% and the worst closed day to -USD 383 (64% of the pause), so it is not deployed.
- Modelled outcome at this setting (seven-sleeve book, cadence_plan.csv): 97.0% reach the
  funded stage, 3.0% breach during a step, 96.1% of those funded take a payout, median
  109 trading days to the first payout, ~USD 236 per payout cycle.
- The 0.30%/sleeve pack this replaces was 76.4% / 23.6% / 75.9% at a 68-day median. That is
  ~23 days faster and 1 account in 4 lost during evaluation; the owner chose the 97% dial.
- The magic numbers differ per stage so an export can attribute a pass to the stage that
  earned it.

## What `risk_usd` means

`risk_usd` is **1R per trade** â€” the mean losing trade of that sleeve at those
lots, measured on the repo exports â€” **not** a cap, not a stop and not the
maximum loss the sleeve can take in a day. The set files size positions; they do
not bound them.

Consequences, observed on live account 26899008 (2026.11.30-12.04, at the
0.30%/sleeve pack this one replaces):

- Open Drive traded 0.39 lots and lost **USD 107.17** on 2026.12.04, against a
  stated 1R of USD 14.80 (7.2x). Its structural stop is 274.5 points, and the
  preset ships `RiskMoney=0.0`, `DailyLossLimitPct=0.0`, so nothing truncates it.
- Worst in-sample day of the Phase-1 book at **these** lots is **-USD 111.2**, i.e.
  44.5 % of the USD 250 static Step-1 max loss (the evaluation has **no daily loss
  limit**, so a day like that is legal and untruncated). The same measurement on
  the retired 0.30 % pack was -USD 224.6, 89.8 % of the floor. The tail lives in
  the sleeves' full structural stops, not in the 1R figures.
- The book's 1R is the sum of the column, and it is not exactly the target because
  Gold X9 sits on the 0.01-lot floor: Phase-1 **USD 52.78** vs USD 52.50 target,
  Phase-2 USD 96.03 vs 105.00, Phase-3 USD 151.49 vs 157.50, Funded USD 107.25 vs
  120.00 (Gold X9 pinned at 0.02 lot).

Keep the fixed lots. Each stage's lot set is exactly what its cadence-frontier row
and the exported trade lists were fitted on. Adding `RiskMoney` or a daily guard to
a sleeve makes the live book a **different** configuration and voids its
97.0 % reach-funded / 3.0 % breach frontier row until it is re-simulated.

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
   trading.**
   Phase-1: Gold X9 Low 0.01, GotobiFix EURJPY 0.07, GotobiFix USDJPY 0.07, Flash ORB 0.11, Tokyo Coil 0.04, Open Drive 0.19, Overnight Bias ORB 0.12.
   Phase-2: Gold X9 Low 0.01, GotobiFix EURJPY 0.14, GotobiFix USDJPY 0.14, Flash ORB 0.22, Tokyo Coil 0.08, Open Drive 0.39, Overnight Bias ORB 0.24.
   Phase-3: Gold X9 Low 0.02, GotobiFix EURJPY 0.21, GotobiFix USDJPY 0.21, Flash ORB 0.34, Tokyo Coil 0.13, Open Drive 0.59, Overnight Bias ORB 0.36.
   Funded: Gold X9 Low 0.02, Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17.
   Tokyo Coil sizes by `RiskMoney`, so its lot moves with the stop and can differ from
   the plan lot - that is expected. The others are fixed lots and must match exactly.
5. **Snapshot the Expert Advisor panel** (right-click > Save, or screenshot)
   after loading and keep it with the stage. That is the only record of what was
   actually attached when a trade was taken.
6. **Re-check after any restart.** Terminal restart, VPS reboot and recompile all
   re-read inputs. Compare the panel again; do not assume the previous session's
   inputs survived.
