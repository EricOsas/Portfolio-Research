# Week 1 prop-model audit — The5ers Bootcamp Step 1 (B-5K)

Date: 2026-12-06. Evidence: `Week1.xlsx` (account 26899008, 2026.11.30–12.04),
`Portfolio-Research` @ downloaded 2026-12-06 (`%TEMP%\opencode\prepo`), Phase-1
set pack, MT5 exports in `trades/mt5/`. All dollar figures recomputed from the
repo's own exports at the lots actually traded.

## 1. Verdict in one line

The model is internally sound and the live book was inside its risk envelope,
but **the live account traded two different books in one week** (the 4-sleeve
plan lots for two days, then the 7-sleeve Phase-1 set lots), and **the shipped
OpenDrive preset has no money cap and no daily guard**, so its worst trade can
be 7x the "$14.80" the set file advertises.

## 2. What the model actually recommends

`reports/strategy_suitability.md:47` — The5ers Bootcamp recommended book:
7 sleeves. That file quotes **0.30 %/sleeve** = $15/$30/$45 on Steps 1–3; the
shipped pack is now **0.15 %/sleeve** = $7.50/$15/$22.50 (see §7).
Result: **76.4 % reach funded, 23.6 % evaluation breach, 75.9 % first payout,
median 68 trading days, ~5 payouts/yr.**

`reports/strategy_suitability.md:72-74` — the flat alternative:
4 sleeves (Gold X9 Low + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive) at
**$46.83 (0.94 %)** → **89.6 % reach funded, 5.9 % breach, 174 days.**

Both are in the repo. The set files ship the seven-sleeve book at 0.15 %
(97.0 % reach funded, 109-day median); 0.30 % is the retired pack.

### Cadence frontier (`reports/…/cadence_plan.csv`, seven-sleeve book)

| eval %/sleeve | reach funded | eval breach | payout | median days |
|---|---:|---:|---:|---:|
| 0.15 % | 97.0 % | 3.0 % | 96.1 % | 109 |
| 0.20 % | 91.8 % | **8.2 %** | 91.1 % | 91 |
| 0.25 % | 85.4 % | 14.6 % | 84.7 % | 78 |
| **0.30 %** | 76.4 % | **23.6 %** | 75.9 % | 68 |
| 0.35 % | 68.9 % | 31.1 % | 68.5 % | 61 |
| 0.50 % | 54.1 % | 45.9 % | 53.9 % | 49 |

`0.30 %` buys 23 days against `0.20 %` and pays 15.4 points of breach
probability for them. Going the other way, `0.15 %` costs ~41 days against
`0.30 %` and buys back 20.6 points of breach. The account is now run at 0.15 %.

## 3. X9 (Low) — 9 strategies, 5 sleeves, risk dial

- `Gold_X9_v6_3.mq5:20-27` — `TradeFrequency`: Extremely_Low=1-3, **Low=1-5**,
  Moderate=1-7, High=1-8, Very_High=1-9. Set file uses `TradeFrequency=1` = Low,
  `DDTierDivisor=4.0`, 5 concurrent sub-strategies.
- `reports/strategy_suitability.md:56-64` — Low: 1R $9.90 at 0.01 lot, 1.05
  trades/day, **worst validation day −12.5R**. The repo already prices that
  tail; Low is the standard preset for exactly that reason.
- Export check: 1,871 entries split 1:213, 2:149, 3:196, 4:409, 5:904;
  **peak 15 simultaneous positions**; worst day at 0.01 lot **−$127.51 = 12.9R**.
- So the manifest column `risk_usd = 9.90` is **1R per trade, not a sleeve cap**.
  `set-files/README.md` says so explicitly ("Treat the dollar column as the
  expected 1R, not a guaranteed stop loss"), but the generated `.set` headers
  read "this sleeve USD 9.90", which invites the wrong reading.

## 4. Set-file defects found

| File | Input | Problem |
|---|---|---|
| `06. Open Drive.set` | `RiskMoney=0.0`, `DailyLossLimitPct=0.0` | no money-risk sizing and no daily guard; only `FixedLots=0.39` caps size. `ExecutionRuntime.mqh:1704` only uses `RiskMoney` when > 0, `:1629` only locks the day when `DailyLossLimitPct` > 0. |
| `04. Flash ORB.set` | `UseFixedSize=true` + `RiskMoney=14.38` | `RiskMoney` is dead under fixed size. Harmless but misleading. |
| all Phase-1..3 | header "Target book risk USD 105" | **fixed 2026-12-06** in `analysis/build_set_files.py`: it now prints the realised book 1R next to the target and says `= 1R per trade, not a max loss`. At the shipped 0.15 % the values are USD 52.78 / 96.03 / 151.49 / 116.86 against targets of 52.50 / 105 / 157.50 / 120; Gold is floored at $9.90. |
| `Funded/*.set` | 0.45/0.28/0.17/0.49 = $116.86 | **retracted**: the $97.68 (0.38/0.24/0.14/0.40) table is the Moneta 2-Step funded book, not The5ers. The5ers funded is 0.15 % of $20,000 = $30/sleeve, and the sets, manifest and README all agree on $116.86. |

## 5. Live week 1 vs the model

25 closed positions: **15 winners / 10 losers**, gross +$301.96 / −$299.55,
PF **1.008**, commission −$5.60, swap −$3.49, **net −$6.68** (balance
$4,993.32). Max closed-balance drawdown **$131.47 = 2.63 %** of $5,000 against
the 5 % / $250 static step floor. No breach. (An earlier draft of this section
quoted −$1.32 / PF 0.978 from a gross-only extraction; the statement balance
reconciles to −$6.68.)

Closed P&L by day: 11.30 +$34.82, 12.01 +$28.54, 12.02 −$32.44, 12.03 +$75.92,
12.04 −$113.52. Worst day −$113.52 = 2.27 % of the step, and note that the
evaluation has **no daily loss limit** — $250 is the static max loss for the
whole step, not a daily allowance.

### Sizing by day (deals, not positions)

| sleeve | plan | Phase-1 set | 11.30–12.02 live | 12.03–12.04 live |
|---|---:|---:|---:|---:|
| Gold X9 Low | 0.01 | 0.01 | 0.01 | 0.01 |
| GotobiFix EURJPY | 0.12 | 0.14 | **0.12** | **0.14** |
| GotobiFix USDJPY | 0.12 | 0.14 | **0.12** | **0.14** |
| Open Drive | 0.32 | 0.39 | 0.32 (11.30) / **0.39 (12.01+)** | 0.39 |
| Flash ORB | (funded 0.38) | 0.22 | 0.22 | 0.22 |
| Tokyo Coil | (funded 0.14) | 0.08 | 0.12 | 0.12 |
| Overnight Bias ORB | (funded 0.40) | 0.24 | no trade | no trade |

Book 1R: **$74.57 (1.49 %)** before the switch, **$81.36 (1.63 %)** after;
Phase-1 full pack $96.03 (1.92 %); model plan $46.83 (0.94 %).
Live thus ran at ~0.21 %/sleeve — the frontier's 8–11 % breach band, i.e.
**safer than the shipped 0.30 % pack**, not worse.

Tokyo at 0.12 is *correct*: TokyoCoil is risk-sized (`RiskMoney=13.34`), and the
live stop was 16.7 pips → −$12.54 realised.

### X9 live instance is genuinely Low

Comments `The5ers-Phase-1-14` / `-15` = `TradeComment` prefix `The5ers-Phase-1-1`
plus the appended strategy number (`Gold_X9_v6_3.mq5:160`). Six gold entries in
five sessions = 1.2/day against Low's 1.05/day. Strategies 1–3 simply had no
setup that week. Consistent.

### The −$107.17 OpenDrive trade is inside the tail, not a bug

Entry 27242.61, SL 26968.09 = **274.5 pts × 0.39 lots = $107.06**. That is
7.2× the $14.80 spec 1R, and **1.04×** the export's worst single trade at 0.39
lots (−$103.33). The sleeve's stop is structural, not risk-normalised, so the
loss is expected tail behaviour — which is precisely why the missing
`RiskMoney` / `DailyLossLimitPct` guard matters.

### Week-1 draw is ordinary

Live 6-sleeve book (week-1 lots): mean +$13.70/day, p1 −$113.3, worst −$203.9.
P(5-day ≤ 0) = **29.1 %**. The week is a normal down-week, not a malfunction.

### Harness validation

My reconstruction of the repo's MC (5-day blocks, later 40 % of the pooled
calendar, 5,000 paths, 252 days) reproduces it: 7-sleeve scaled → breach 23.1 % /
funded 77.0 % (repo 23.6 / 76.4); 4-sleeve fixed-dollar → breach 7.4 % /
funded 87.1 % (repo 5.9 / 89.6). Numbers below are therefore comparable.

Empirical per-sleeve, at the lots actually traded (calendar-day basis):

| sleeve | lots | mean/day | p1 day | worst day |
|---|---:|---:|---:|---:|
| X9 Low | 0.01 | +4.12 | −64.69 | **−127.51** |
| Gotobi EURJPY | 0.12 | +2.31 | −64.84 | −100.02 |
| Gotobi USDJPY | 0.12 | +2.12 | −64.67 | −137.63 |
| Open Drive | 0.32 | +1.66 | −51.42 | −84.78 |
| Flash ORB | 0.22 | +1.14 | −42.53 | −58.51 |
| Tokyo Coil | 0.12 | +2.37 | −45.96 | −52.82 |
| Overnight Bias | 0.24 | +1.69 | −43.54 | −65.88 |

Phase-1 7-sleeve book at ×1: intended worst historical day **−$239.1 =
95.6 % of the $250 static Step-1 max loss** (evaluation has no daily limit; no
historical day breached it, but one comes within $11). ×2 / ×3 tranches land at
−$478/−$500 and −$717/−$750 — the same 96 % ratio, by construction.

## 6. Account identity

`Week1.xlsx` says **26899008**. This terminal has *never* logged 26899008; the
only FivePercentOnline-Real login in `…\logs\2026*.log` is **26899211**, and only
on 2026.12.05 (after the statement was generated at 09:08). Every 11.30–12.04
session here was ICMarketsSC-Demo 53070013. **The live trading host is a different
machine.** Any live-vs-backtest diff must be run where that terminal's data and
EA init logs are.

## 7. What to change

1. **One book, 0.15 %/sleeve — done.** The pack was regenerated on 2026-12-06
   (`T5_EVAL_PCT = 0.15`), which is 97.0 % reach funded / 3.0 % breach / 109-day
   median. The live book must run those lots exactly; the week-1 account ran the
   old 0.30 % book and the plan book, i.e. two configurations, neither of them
   this one.
2. **Open Drive keeps a fixed lot — retracted the money cap.** Adding
   `RiskMoney`/`DailyLossLimitPct` would make the live sleeve a configuration the
   frontier row was never fitted on. The −$107 day is the sleeve's structural
   stop doing its job; at the shipped 0.19 lot it is −$52.
3. **Attach the Overnight Bias sleeve.** It took no trades in week 1, so the
   shipped 7-sleeve manifest and the traded book did not match.
4. **Set-file headers — done** (2026-12-06): realised book 1R next to the target,
   `= 1R per trade, not a max loss`, and the in-sample worst day published.
5. **Reconcile 26899008 vs 26899211** before any live-vs-backtest parity run.
6. Do not touch `1. X9` (other interface owns it); the X9 findings above are
   read-only observations.

## 8. Live-vs-backtest parity (tester replay, 2026.11.30-12.04)

Method: each Phase-1 set replayed on this terminal's MT5 6380, NAS100/XAUUSD
M1 and EURJPY/USDJPY M15, `Model=0` (every tick), deposit 5000, `ExpertParameters`
= the same `.set` files the VPS loaded. Reports `T5_X9_wk.htm`, `T5_GE_wk.htm`,
`T5_GU_wk.htm`, `T5_FL_wk.htm`, `T5OD_wk.htm`, `T5_TC_wk.htm`.

Judged per trade (entry time/direction), not on aggregates.

| Sleeve | Set | Live n | Test n | Entries matched | Exit matched | Live net* | Test net |
|---|---|---:|---:|---|---|---:|---:|
| X9 Low | T5ers-P1-X9Low | 6 | 6 | 6/6 | 5/6 | +16.63 | +53.15 |
| GotobiFix EURJPY | T5ers-P1-GotobiEUR | 4 | 4 | 4/4 | 4/4 | −28.13 | −29.42 |
| GotobiFix USDJPY | T5ers-P1-GotobiUSD | 4 | 4 | 4/4 | 4/4 | −5.47 | −6.93 |
| Flash ORB | T5ers-P1-Flash | 4 | 4 | 4/4 | 4/4 | −13.44 | −13.36 |
| Open Drive | T5ers-P1-OpenDrive | 5 | 5 | 5/5 | 4/5 | −17.44 | −80.99 |
| Tokyo Coil | T5ers-P1-Tokyo | 2 | 4 | 2/2 | 2/2 | +41.17 | +30.05 |
| **Total** | | **25** | **27** | **25/25 live explained** | **23/25** | **−6.68** | **−47.50** |

*Live net includes commission and swap. Gross is +$301.96 / −$299.55 (PF 1.008);
costs are commission −$5.60 and swap −$3.49.

Every live trade has a backtest counterpart with the same direction and the
same entry minute (Gotobi 00:05 / 02:55 / 03:30 / 20:00, OpenDrive 16:35,
Flash 19:15 / 17:00 / 19:45, X9 01:25 / 02:37 / 15:44 / 12:00 / 21:09).
Entry-time parity is **100 % of live trades**; trade-for-trade outcome parity is
**23/25 = 92 %**.

### Divergences that matter

1. **OpenDrive 2026.11.30 - real break.** Same signal, same 16:35 entry.
   Test: entry 26984.87, stopped 17:00:14 at 26893.83 -> -$35.51.
   Live: entry 26987.14, ran to the 21:45:27 trail at 27070.98 -> +$26.83.
   A 62-point outcome swing on an identical entry. Cause not yet isolated:
   candidates are trailing-stop activation on the first bars (`ActivateATR=0.25`,
   `TrailATR=3.0`) fed by different M1 tick history, or a restart/re-init on the
   VPS around 17:00. This is the only trade where live and backtest disagree in
   sign, and it is the sleeve that also produced the -$107 tail on 12.04.
2. **Tokyo Coil - 2 of 4 backtest signals never fired live.** Test opened
   11.30 07:40:39 and 12.02 06:52:18; the live account has no such deals. The
   two signals that did fire match to the second (12.01 07:01:02 vs 07:01:00,
   12.03 07:15:19 vs 07:15:58). Either the EA was attached after 11.30 07:40 and
   reloaded on 12.02, or the live session/spread filter rejected them. Needs the
   VPS Experts log for 11.30 and 12.02.
3. **X9 2026.12.03 second leg - exit only.** Both entries fired at 12:00
   (0.01 @3703.44 and 0.01 @3708.56). Test held the second to 16:09:30 at
   3742.34 (+$38.40); live took the 12:27:16 stop at 3713.12 (+$4.56). Same
   direction, different management - consistent with live broker spread/stop
   distance, but it is a 34-dollar difference on a 0.01 lot.
4. **Lot drift, not signal drift.** 11.30 Gotobi 0.12 vs set 0.14; OpenDrive
   11.30 0.32 vs set 0.39; Tokyo 0.12 (risk-sized) vs test 0.10/0.11. This is the
   mid-week set load already documented in section 5 - it changes P&L size, not the
   trades taken.

### Verdict

The EAs are **doing what their backtests do**: 25/25 live trades reproduced,
same entries, same exits in 23 cases, same P&L sign in 24 of 25. The week's
−$6.68 (gross +$2.41, commission −$5.60, swap −$3.49) is not a strategy
malfunction. Two concrete gaps remain to close before calling it parity: the
OpenDrive 11.30 management break and the two missing Tokyo signals.

### Correction to section 7 item 2

Do **not** add `RiskMoney`/`DailyLossLimitPct` to `06. Open Drive.set` if the
goal is parity. The 0.39 fixed lot is exactly what the validated exports and
the Monte Carlo were fitted on; switching the live sleeve to money-risk sizing
makes the live book a different strategy from the one whose 23.6 % breach rate
was measured. If a money cap is wanted, it is a **new** configuration and needs
its own re-simulation and its own frontier row.

## 9. Log bundle check (supplied 2026-12-06)

`Documents/Portfolio/Trades/MT5/Five Percent/acc 1/Logs` (16 files,
2026.11.17-12.06) contains **no FivePercent session**. Every authorization is
`Exness-MT5Real21` (161809005) or `MonetaFunded-Live` (803945); `FivePercent`,
`The5ers`, `Phase-1`, `26899008` and `26899211` occur zero times, so the bundle
cannot close either §8 gap for the live account.

What it does settle, together with the `Orders` block of `Week1.xlsx`:

- **Tokyo 11.30**: no `TokyoCoil C1` order exists before 12.01 06:00, so the
  sleeve was not armed when the backtest entered at 07:40:39.
- **Tokyo 12.02**: both legs were armed at 06:00:00 (buy stop 160.851, sell stop
  160.651) and canceled at 06:00:00, the same second. The backtest then filled
  the sell stop at 06:52:18 at 160.651 - the exact level that had been deleted.
  An EA-side cancel or rejected placement, not a missing signal.
- **Open Drive 11.30**: on Exness the same sleeve entered 15:35:00 (5ers server
  is +1 h), trailed the stop 26819.98 -> 26911.71 at 15:50 and was stopped at
  16:00:11. The 5ers tester did the same at 17:00:14 (stop 26893.83). Two
  independent runs agree, so the 5ers live leg - which trailed up to 27071 and
  closed +$26.83 - is the outlier, and the missing evidence is the live
  stop-modify return for 16:35-21:45.
- The bundle also documents the mixed book's mechanism: experts removed and
  reloaded six times on 11.30 (16:49-17:27), and on 12.02 three logins inside
  25 minutes with `automated trading is disabled because the account has been
  changed` (10:54:22) and `initializing of OpenDrive (USTec,M5) failed with
  code 1` (10:57:36).

Full write-up, with the parity table:
`reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-06-week1-live-vs-backtest.md`.

## 10. VPS logs read directly (2026-12-07)

SSH was enabled on the VPS on 2026-12-06, so the 5ers terminal's own logs
(`26899008`, terminal `10CE948A…`) were read for 2026.11.29-12.07. That closes
both §8 gaps and finds four operational faults:

- **Tokyo 11.30** was `TC_INIT_FAIL ... RiskPct=0.000` at 17:17:45 — the old
  build validated `RiskPct` even when `RiskMoney > 0`. The current source only
  does so when `RiskMoney == 0`, so the shipped set passes.
- **Tokyo 12.02** — both legs were accepted `retcode=10009` at 05:00:00 and the
  journal shows the EA cancelling both itself at 05:00:00.168 / .213 and never
  re-placing. The statement's expiration column, equal to the placement time, is
  an order expiration, not the cancellation. Mechanism known; which branch the
  then-live build took is not proven. 12.03 is the same path: the EA cancelled
  its own 0.12 sell stop and re-placed 0.13 (volume replacement, unlogged).
- **Open Drive 11.30** — `Chandelier trail ACTIVATED` at +0.54 ATR, zero failed
  modifications in either log, exit at a ratcheted `extreme − 3 ATR`. The 5ers
  tick path did not reverse; the tester's did. Not a logic divergence.
- **Several terminals on one login at once** (owner's line, HostBrr VPS, two
  Hetzner boxes) — MT5 does not evict the older session, so they can trade in
  parallel. The book *is* deployed from `.set` files
  (`MQL5\Experts\Set-Files`, 79 files); the generated sets omitted
  `Magic`/`MagicNumber` for GotobiFix and Open Drive, so those charts kept stale
  values (`26111701` twice, `93093001`). Generator fixed 2026-12-07.

Details and the remaining deploy checklist:
`reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-07-vps-live-state.md`.
