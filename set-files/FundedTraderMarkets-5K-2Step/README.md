# Funded Trader Markets $5,000 2-Step Plus â€” EA set files

Load one file per chart. The `.set` files override the sizing, magic and
enable inputs only; every other strategy input keeps its shipped default.
They also pin the news guard on (`News_Impact=1` red folder, `News_Window=10`
= 5 minutes before + 5 minutes after, position changes paused in the window,
no pre-news flatten, pendings cancelled) because every firm modelled here
bans opening and closing around high-impact releases. The terminal must allow
WebRequest to `https://nfs.faireconomy.media/` or entries stay blocked.

## Phase-1

USD 5,000 account, seven-sleeve book sized at a USD 25.00 book 1R target (USD 3.57 per sleeve; Gold X9 (Low) sits on the 0.01-lot floor at USD 9.90 1R). Same book and lots in Phase 1, Phase 2 and Funded.

Book target USD 25.00 per trade (actual USD 29.17, 117% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.01 | 9.90 | 780101 |
| 2 | GotobiFix EURJPY | EURJPY | 0.03 | 3.12 | 780102 |
| 3 | GotobiFix USDJPY | USDJPY | 0.03 | 3.08 | 780103 |
| 4 | Flash ORB | US100 | 0.05 | 3.27 | 780104 |
| 5 | Tokyo Coil | USDJPY | 0.02 | 3.33 | 780105 |
| 6 | Open Drive | US100 | 0.09 | 3.41 | 780106 |
| 7 | Overnight Bias ORB | US100 | 0.05 | 3.06 | 780107 |

## Phase-2

USD 5,000 account, seven-sleeve book sized at a USD 25.00 book 1R target (USD 3.57 per sleeve; Gold X9 (Low) sits on the 0.01-lot floor at USD 9.90 1R). Same book and lots in Phase 1, Phase 2 and Funded.

Book target USD 25.00 per trade (actual USD 29.17, 117% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.01 | 9.90 | 780201 |
| 2 | GotobiFix EURJPY | EURJPY | 0.03 | 3.12 | 780202 |
| 3 | GotobiFix USDJPY | USDJPY | 0.03 | 3.08 | 780203 |
| 4 | Flash ORB | US100 | 0.05 | 3.27 | 780204 |
| 5 | Tokyo Coil | USDJPY | 0.02 | 3.33 | 780205 |
| 6 | Open Drive | US100 | 0.09 | 3.41 | 780206 |
| 7 | Overnight Bias ORB | US100 | 0.05 | 3.06 | 780207 |

## Funded

USD 5,000 account, seven-sleeve book sized at a USD 25.00 book 1R target (USD 3.57 per sleeve; Gold X9 (Low) sits on the 0.01-lot floor at USD 9.90 1R). Same book and lots in Phase 1, Phase 2 and Funded.

Book target USD 25.00 per trade (actual USD 29.17, 117% of target).

| # | EA | Symbol | Lots | Risk USD | Magic |
|---|---|---|---:|---:|---:|
| 1 | Gold X9 Low | XAUUSD | 0.01 | 9.90 | 780301 |
| 2 | GotobiFix EURJPY | EURJPY | 0.03 | 3.12 | 780302 |
| 3 | GotobiFix USDJPY | USDJPY | 0.03 | 3.08 | 780303 |
| 4 | Flash ORB | US100 | 0.05 | 3.27 | 780304 |
| 5 | Tokyo Coil | USDJPY | 0.02 | 3.33 | 780305 |
| 6 | Open Drive | US100 | 0.09 | 3.41 | 780306 |
| 7 | Overnight Bias ORB | US100 | 0.05 | 3.06 | 780307 |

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

- Check the broker's contract size and minimum volume for each symbol.
- Confirm the chart timeframes each EA expects (see its `MODEL.md`).
- Run one day on demo to compare the risk the EA reports against the table above.

### Stage notes

- One book, three stages: Phase 1 (target 8% = USD 400), Phase 2 (target 5% = USD 250 from
  the phase-2 start) and Funded all run the same seven sleeves at the same lots. Only the
  magic range and the trade comment change with the stage.
- Book 1R at plan lots is USD 29.17 (0.583% of USD 5,000): USD 3.57 per sleeve except
  Gold X9 (Low), whose 0.01-lot floor is USD 9.90 (0.198% of the account).
- Funded Trader Markets rules (verified 2026-12-20, see
  `reports/prop-firms/FundedTraderMarkets-5K-2Step/reports/account_rules.json`): daily
  loss 4% = USD 200 from max(balance, equity) at the 17:00 ET (22:00 UTC) snapshot;
  static 10% = USD 500 floor at USD 4,500; no consistency rule; 3 profit days per
  evaluation phase and 5 per funded payout cycle (only days >= 0.5% = USD 25 count);
  on-demand payouts; 30-day inactivity breach.
- Shield Risk Protocol: combined floating loss limited to 1% = USD 50, monitored in real
  time; on breach the firm auto-closes all positions and the split steps 70/30 -> 50/50
  -> 40/60 -> 30/70 -> permanently 20/80. It is always active when funded. The 90%
  add-on extends it into evaluation and is deliberately NOT taken: the evaluation Shield
  hard-fail breached 64.8% of modelled paths at these lots.
- The same lots produced a worst historical combined floating loss of USD -172.36
  (2024-02-23..2026-11-27, 22 breach days, 19 of them Gold X9 (Low)). The Shield will
  fire on funded before the daily loss limit does; that is a split cut, not an account
  closure.
- Magic ranges: Phase-1 780101-780107, Phase-2 780201-780207, Funded 780301-780307.
  A magic outside the stage range means a stale set is still attached.
- Chart templates must be loaded before any EA attaches: Gold `EricWhite-Orange.tpl`
  (fallback `EricWhite-Blue.tpl`), index `EricWhite-Blue.tpl`, USDJPY/EURJPY
  `EricWhite-Black.tpl`.
- Index symbol on the Funded Trader Markets server is `US100` (`US Tech 100 Index CFD`),
  not the `USTEC` label used for The5ers/Moneta. `ND100m` is in the symbol list but
  serves no history (three EAs stall on `symbol is not in the Market Watch`).
