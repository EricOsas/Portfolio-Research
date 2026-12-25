# Moneta Funded $10,000 2-Step Standard â€” EA set files

Load one file per chart. The `.set` files override the sizing, magic and
enable inputs only; every other strategy input keeps its shipped default.
They also pin the news guard on (`News_Impact=1` red folder, `News_Window=10`
= 5 minutes before + 5 minutes after, position changes paused in the window,
no pre-news flatten, pendings cancelled) because every firm modelled here
bans opening and closing around high-impact releases. The terminal must allow
WebRequest to `https://nfs.faireconomy.media/` or entries stay blocked.

## Phase-1

Book target USD 50.00 per trade (actual USD 44.26, 89% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.02 | 19.80 | 770101 |
| 2 | Overnight Bias ORB | USTEC | 0.40 | 24.46 | 770102 |

## Phase-2

Book target USD 50.00 per trade (actual USD 44.26, 89% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.02 | 19.80 | 770201 |
| 2 | Overnight Bias ORB | USTEC | 0.40 | 24.46 | 770202 |

## Funded

Book target USD 100.00 per trade (actual USD 92.58, 93% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.02 | 19.80 | 770301 |
| 2 | Overnight Bias ORB | USTEC | 0.40 | 24.46 | 770302 |
| 3 | GotobiFix EURJPY | EURJPY | 0.24 | 24.99 | 770303 |
| 4 | Tokyo Coil | USDJPY | 0.14 | 23.34 | 770304 |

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

- Phase 1 (target 5%) and Phase 2 (target 10%) run the same book and the same lots; the
  binding constraint is Phase 2, which needs twice the R in the same 8% static budget.
- The funded stage keeps Gold X9 (Low) and adds GotobiFix EURJPY + Tokyo Coil;
  Overnight Bias ORB stays. Flash ORB is dropped: it is the weakest sleeve and it
  trades USTEC, the same symbol as OBR. Owner decision 2026-12-20, evidence in
  `reports/prop-firms/Moneta-2Step-10K/live/2026-12-20-gold-x9-decision.md`.
- Funded rule risk: Moneta auto-closes at a 2% same-symbol floating loss
  (USD 200 on USD 10,000). Gold X9 (Low) ran up to 15 same-side XAUUSD legs;
  11 legs at 0.02 lots is USD 218 open risk. Watch the ladder count, and drop gold
  to 0.01 lot (USD 148 peak) if the trigger is ever hit.
- News: no new or held exposure from 5 minutes before to 5 minutes after high-impact
  releases, in evaluation and funded. The sets enable the EAs' news guard
  (`News_Impact=1`, `News_Window=10`, modifications paused, pendings cancelled).
- Incidental opposing positions from independent EAs on the same account are allowed.
  Do not run opposing exposure deliberately across accounts.
