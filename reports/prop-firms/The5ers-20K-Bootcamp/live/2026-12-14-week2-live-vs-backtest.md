# Week 2 live review — The5ers Bootcamp Step 1 (B-5K, 26899008)

Date: 2026-12-14 (week-2 tester replay added 2026-12-15). Evidence: main-account
terminal journal (`Logs`) and EA journal (`MQL5\Logs`) for 2026.12.07–12.11 and
12.14, `book_audit.csv`, the terminal `bases\gvariables.dat` state file, chart
profiles, the OBR/Gotobi/Tokyo EA sources and binaries present on the VPS, and
an isolated MT5 `/portable` Strategy Tester replay of 2026.12.07–12.11. Captured
2026-12-14 19:11 server time from `10CE948A1DFC9A8C27E56E827008EBD4`.

Raw capture (durable copy): `Documents\Portfolio\Trades\MT5\Five Percent\acc 1\week2-evidence-20261214`.

Judged **per trade** (entry time, direction, size), not on aggregates.
Weekly procedure: `C:\Users\Administrator\Documents\Strategies\WEEKLY-LIVE-PARITY-SOP.md` (v1.0).

## Status

| item | state |
|---|---|
| Live capture | complete for 12.07–12.10; 12.11 captured to **18:19 server (16:19 UTC)**, before the NY afternoon close (23:00 server) |
| Tester replay | produced 2026-12-15 in isolated `/portable` MT5 copy (Model 0, every tick); reports `wk2_*.htm` — see "Tester replay" below |
| Balance anchor | 12.05 close **4993.32** → 12.11 18:20 server **4979.57** (−13.75) |
| Holdout | `2024-01-01..2026-08-31` untouched; no rules changed |

## Result (live, reconstructed)

| Sleeve | Symbol | Magic | Live round trips | Gross* |
|---|---|---:|---:|---:|
| Gold X9 Low | XAUUSD | 760101 family | 4 | +27.36 |
| GotobiFix EURJPY | EURJPY | 760102 | 2 | +9.19 |
| GotobiFix USDJPY | USDJPY | 760103 | 2 | +2.53 |
| Flash ORB | NAS100 | 760104 | 3 | −6.59 |
| Open Drive | NAS100 | 760106 | 5 | −21.78 |
| Tokyo Coil | USDJPY | 760105 | 2 | −1.84 |
| Overnight Bias ORB | NAS100 | 760107 | 3 | −19.03 |
| **Total** | | | **21** | **−10.16** |

\*Gross is reconstructed from executed prices and volume using the symbol
contract values (NAS100 $1/point/lot, XAUUSD $100/point/lot, JPY pairs
100 000 units/lot converted at 161.5). Spread, commission and swap are
excluded. The account moved −13.75 over the same closed trades, so costs and
swap account for roughly −3.6. Treat the gross column as a shape check, not a
statement substitute.

Trade-by-trade rows are in `week2-roundtrips.json` in the capture directory.

Notes on attribution: every NAS100 size maps to exactly one sleeve on this
account (0.19 Open Drive, 0.12 OBR, 0.11 Flash), and the EA journals name the
same tickets. Tokyo sizes change with risk (0.05, 0.06); Gotobi is 0.07 on both
JPY pairs. X9 trades are all 0.01 XAUUSD.

## Per-sleeve evidence

### Gold X9 — 4 closed, +27.36
12.09 16:08 buy 3805.51 → 16:12 3812.98 (+7.47); 12.09 21:44 two buys
3829.56 → 21:45 3834.64 (+5.08) and 22:05 3834.32 (+4.76);
12.10 18:28 sell 3715.76 → 20:04 3705.71 (+10.05).
Two X9 slots fired in the same second on 12.09; the two closes are
individually ticketed and cannot be matched to a slot from the journal alone.
Slot-level attribution therefore stops at "X9 family".

### GotobiFix — 4 closed, +11.72
12.09 19:00 both pairs bought; 12.10 01:55 both reversed (the close and the
opposite re-entry are separate orders); 12.10 02:30 both closed.
USDJPY: −4.52 then +7.05. EURJPY: +1.32 then +7.16.
This is a two-leg reversal, not a doubled position: `close #644810826` and
`close #644811218` are printed on the reversal requests, and the second sell of
each pair carries a fresh order number.

### Flash ORB — 3 closed, −6.59
12.08 21:15 buy 26709.93 → 12.09 02:20 26512.22 (−21.75);
12.09 16:00 buy 26837.77 → 16:12 26894.16 (+6.20);
12.11 16:30 buy 26154.84 → 16:33 26236.30 (+8.96).
The 12.11 entry is **Flash**, not OBR: Flash's own journal reports
`FLASH_COMMISSION_SOURCE broker completedPosition=646286330`, and 0.11 is the
Flash fixed size.

### Open Drive — 5 closed, −21.78
12.07 sell −18.20; 12.08 buy +12.72; 12.09 buy +0.73; 12.10 buy +2.26;
12.11 buy −19.29. Trail exits at 11–56 minutes, consistent with the week-1
behaviour; no rejected modify appears in the captured journal.

### Tokyo Coil — 2 closed, −1.84
| day | outcome |
|---|---|
| 12.07 | `TC_ENTRY_SKIP coil filter relative=1.550321` — no order, by design |
| 12.08 | BUY stop rejected `10015 [invalid price]`; SELL stop `#643529583` placed then cancelled without fill |
| 12.09 | both legs placed; BUY `#644311135` filled 05:31, timed exit 18:00, +4.10 |
| 12.10 | `TC_ENTRY_SKIP coil filter relative=1.661670` — no order, by design |
| 12.11 | both legs placed; BUY `#645888829` filled 05:13, stopped 07:17, −5.94 |
| 12.14 | (outside week) both legs placed; BUY filled 06:43, timed exit 18:00, +8.81 |

12.08 is still the only `10015` session in week 2. No `TC_PENDING_REQUOTE` line
appears in the captured journals, so nothing here proves the 12.07 requote
branch ran; ordinary fills are not evidence for it.

### Overnight Bias ORB — 3 closed, −19.03 on the main account
12.07 19:00 sell 26349.73 → 21:30 26418.94 (−8.31);
12.09 16:15 buy 26894.77 → 20:06 26601.75 (−35.16);
12.10 18:30 sell 26257.29 → 21:30 26053.64 (+24.44).

## Friday 12.11: why OBR traded on the backup terminal only

Facts, all from captured files:

1. **Two different terminals, two accounts.** Backup install
   `D0E8209F77C8CF37AD8BF550E51FF075` moved from Moneta demo `803945` to
   FivePercent research `26899211` on 12.10 09:10 server. Its 12.11 OBR order
   `#646286292` / deal `#454922535` (0.12 NAS100, 26159.17) belongs to
   **26899211**, not to the funded account.
2. **Main's 16:30 fill is Flash.** Order `#646286330` / deal `#454922561`
   (0.11 at 26154.84) is named by Flash's journal as its own completed
   position. Main's broker journal contains **no OBR send, no rejection and no
   fill** at or after 16:30.
3. **Both OBR charts had identical inputs.** Main chart03: `RiskMoney=7.34`,
   `UseFixedSize=true`, `FixedLots=0.12`, `WriteTradeLog=false`. Backup
   chart04: `RiskMoney=10.0`, same fixed 0.12, same news inputs. Both are
   NAS100 M15. `RiskMoney` is unused when `UseFixedSize` is true.
4. **Both wrote the same bias inputs.** Main and backup both logged at
   15:30:00 server: `open=26017.5900000000 nightLow=25613.7700000000
   nightHigh=26173.8200000000 bias=1 serverAheadOfNYMinutes=420`.
5. **State files separate the outcome.** Per-account state keys derived from
   `(login, server, mode, symbol, magic)`:
   - main `OBR.14789212025066395790.`: `day=12-11`, `entries=0`,
     `pending=0`, `blocked=0`, `signal=12-11 20:00`, `firstside=0`,
     `poslo/poshi=0`, saved 12.11 19:15 server.
   - backup `OBR.2024071445672331894.`: `entries=1`, `firstside=1`,
     `risk=276.10`, `poslo=646286292`, `trailbar=12-11 20:25`, saved 19:26.
     `276.10` is exactly `26159.17 − 25883.07`, the backup trade's own risk.
   Main therefore recorded **zero entry attempts and no pre-send reservation**
   on Friday: the skip happened before `Open()` reached `OrderSend`.
6. **The two terminals did not run the same build.** On-disk OBR binaries are
   now byte-identical (`sha256 786C0F7E…`, mtime 12.11 10:31:44) and both
   source trees match (`StrategyEngine.mqh A94DB2C8…`,
   `ExecutionRuntime.mqh F3235F99…`). But the backup loaded OBR at 09:52:40
   and the main terminal at 10:10:34, both **before** the 10:31 recompile, and
   MT5 does not reload a recompiled EA. Their init logs differ accordingly:
   backup emitted `CLK_ANCHOR_AUDIT live=+120m anchor=+120m verdict=agree` and
   `CLK_RESOLVED US-DST +120m [LIVE] weeks=87 hits=168 margin=10`; main's
   10:10 init emitted neither, and did not emit `OBR_CLOCK_READY` either. Main
   restarted into the current build only at 18:17.
7. **12.11 morning change was presentation / test-harness only.** Inspected
   `git diff 3fb4eb6^ 3fb4eb6` for the affected engines:
   `FlashTriggerORB/StrategyEngine.mqh` changed comments/encoding only;
   `FlashTriggerORB/ExecutionRuntime.mqh` only repaints the panel in the tester
   timer; `OpenDrive/StrategyEngine.mqh` only moved EMA/ATR attach to
   `ODEnsureIndicators()` (visuals); `OvernightBiasRangeBreakout/ExecutionRuntime.mqh`
   only hashes the tester fixture state key; `FVG Duo/StrategyEngine.mqh` only
   paints the dashboard on init. No order, sizing, stop or gate logic changed.
   The diff of the earlier pre-restart builds loaded on each terminal remains
   unavailable.

**Conclusion.** The Friday skip is bounded to a silent pre-send branch on the
main terminal. Given `entries=0`, `blocked=0`, no `pending`, and an advanced
`signal` field, the branch is one of: no side from the range/ADX test, an ADX
buffer copy failure, the news feed gate, or the clock gate in the older build.
With `WriteTradeLog=false` the EA discards exactly the line that would name it,
and the build that made the decision was overwritten at 10:31. **The exact gate
is not proven.** The one test that would have named it was never enabled on
this chart.

**Tester update (12.15).** The current on-disk build, replayed in an isolated
tester, takes the Friday OBR trade: 12.11 17:30 server buy 0.12 @26158.59 →
22:30 server @26242.32, +10.05. That matches the backup research terminal's
order `#646286292` (16:30 local = 17:30 server @26159.17 → 21:30 local =
22:30 server, gross +9.59). So the Friday **backup fill reproduces**; the skip
belongs to the main terminal's pre-10:31 loaded instance only. Main's exact
pre-send gate is still unproven for the reasons above (instrumentation gap),
not a current-build behaviour.

## Tester replay (week 2, produced 2026-12-15)

### Method

| item | value |
|---|---|
| Terminal | isolated `/portable` MT5 copy under `AppData\Local\Temp\opencode\mt5-wk2-portable`; the live local terminal `D0E8209F77C8CF37AD8BF550E51FF075` was not touched |
| Period | `TestDate 2026.12.07` → `2026.12.12` (ToDate exclusive) |
| Model | `Model=0` (every tick based on real ticks / every-tick generating) |
| Expert inputs | exact week-2 main-chart `.chr` inputs captured in `week2-evidence-20261214/main/charts/*.chr` (`parsed-chart-inputs.json`), not the published `.set` files |
| Binaries | VPS-deployed X9 `53816ACEDFE06C2E` (243408 b) and GotobiFix `0AC1BB52FB05AC45` (155672 b) used because local copies differed; the other five local binaries matched the VPS copies |
| Deposit / leverage | request 4993.32 (tester log shows balance 4993.00) / leverage hardcoded 100 in ini (live audit says 30) |
| Symbols / timeframes | XAUUSD M1, NAS100 M1/M5/M15, USDJPY M5/M15, EURJPY M15 |
| History | NAS100 M1 history downloaded to 2026.12.04 then extended from VPS shadow-copy history |
| Reports | portable root `wk2_obr_full.htm`, `wk2_tokyo.htm`, `wk2_od.htm`, `wk2_flash.htm`, `wk2_gotobiE.htm`, `wk2_gotobiU.htm`, `wk2_x9.htm` |

Time mapping: tester report/log timestamps are broker **server time (UTC+2)**;
live journal timestamps are VPS **local time (UTC+1)**. Live + 1 h = server.
Reports are UTF-16 HTML and were parsed by deal row; the X9 FIFO auto-pairing
was corrected by hand by order/time (the parser's FIFO pass mis-paired the two
same-second X9 entries).

### Result

| Sleeve | Live trips | Tester trips | Entry minute + direction matched | Lots | Exit matched | Live gross | Tester profit* | Diff class |
|---|---:|---:|---|---|---|---:|---:|---|
| Gold X9 | 4 | 4 | 4/4 | 0.01 both | 3/4 within 19 s; 1 trail exit 11m37s early in live | +27.36 | +44.28 | generated-tick fill/trail |
| GotobiFix EURJPY | 2 | 2 | 2/2 | 0.07 both | 2/2 | +9.19 | +9.27 | generated-tick spread/price |
| GotobiFix USDJPY | 2 | 2 | 2/2 | 0.07 both | 2/2 | +2.53 | +2.35 | generated-tick spread/price |
| Flash ORB | 3 | 3 | 2/3 live trips reproduced | 0.11 both | 2/2 matched | −6.59 | +21.12 | restart/UTC-date state hazard; tester extra trade |
| Open Drive | 5 | 5 | 5/5 | 0.19 both | 5/5 within 12 s | −21.78 | −21.43 | generated-tick price |
| Tokyo Coil | 2 | 2 | 1/2 strict minute (D9 off 2m23s) | 0/2 exact (0.04/0.05 vs 0.05/0.06) | 2/2 | −1.84 | −3.02 | tester spread model (0.028 vs 0.003) |
| Overnight Bias ORB | 3 | 4 | main 3/3; tester extra Friday trade | 0.12 both | 3/3 within 3 s | −19.03 | −7.64 | main-side Friday skip; current build matches backup |
| **Total** | **21** | **22** | **19/21 (90.5%) strict** | **18/21 exact** | **20/21 matched** | **−10.16** | **+44.93** | |

\*Tester `profit` column as printed by the report parser (gross of broker
commission, which the tester report shows as 0.00; the Flash EA log separately
printed `FLASH_TRADE_EXPORT_FAIL rows=0 net=0.00 expected=18.79` despite the
report's 3 Flash trades). Live gross is the reconstructed figure above.

### Per-sleeve parity

- **Open Drive 5/5.** Entries 12.07–12.11 at 16:35 server match all five live
  fills at 15:35 local; exits match within 12 s; directions, 0.19 size and
  P&L signs match all five. Price drift is tester-tick path, not logic.
- **Overnight Bias ORB 3/3 live + 1 tester/current-build.** Main's 12.07
  19:00 local (=20:00 server), 12.09 16:15 local (=17:15 server), 12.10 18:30
  local (=19:30 server) trades reproduce minute-for-minute and sign-for-sign
  (tester −7.87, −34.74, +24.92 vs live −8.31, −35.16, +24.44). Tester's fourth
  trade is the Friday 17:30 server buy +10.05 that the main terminal skipped
  and the backup research terminal took (+9.59 gross). The current build
  therefore matches the backup, not main's pre-10:31 instance.
- **Gold X9 4/4.** Same four signals (two entries at 22:44:30/31 server),
  same directions and 0.01 sizes. Live fills gapped away from the stop price
  (3805.51 vs stop 3799.75; 3829.56 vs 3821.39/3822.15; 3715.76 vs 3719.03)
  while tester fills at the stop price, explaining most of the +16.92 P&L
  difference. Third trade exit: live 23:05:37 server vs tester 23:17:14
  server (trail exit on generated ticks). P&L signs match all four.
- **GotobiFix 4/4 (both pairs).** Entry/reversal/close minutes match: buys
  12.09 20:00 server, reversal+close 12.10 02:55 server, final close 12.10
  03:30 server. Prices differ by the tester spread model (EURJPY 175.258 vs
  175.248 etc.), signs match all four.
- **Tokyo Coil 2/2 direction/exit/sign, 1/2 strict entry minute, 0/2 exact
  lots.** Tester armed 12.09 06:00 server with `TC_WINDOW_ARMED
  hi=160.98400 lo=160.77400 spread=0.02800`; live armed with `spread=0.00300`.
  Tester buy stop 161.013 filled 06:28:38 server (live 05:31:01 local =
  06:31:01 server @160.987), lots 0.04 vs live 0.05. 12.11 tester @161.679
  0.05 filled 06:13:28 server vs live 06:13:11 server @161.659 0.06. Both
  timed/stopped exits match (19:00:00 server; 08:18:20 vs 08:17:59 server) and
  signs match (+4.10/+2.68; −5.94/−5.70). Tester and live both show the 12.08
  `10015` rejected buy stop and fallback sell-stop behaviour.
- **Flash ORB 2/3 live trips reproduced, one tester-only early trade.**
  Tester matches live 12.09 17:00 server (+6.03 vs +6.20) and 12.11 17:30
  server (+8.62 vs +8.96) with 0.11 and matching exits/signs. Tester took a
  buy 12.08 **05:45 server** (04:45 local) that live did not take, then logged
  `FLASH LATE_BREAK_IGNORED firstCloseBeyond=2026.12.08 22:00:00
  currentBar=2026.12.08 22:15:00 targetHigh=26694.61` and missed live's 12.08
  21:15 local (=22:15 server) buy that lost −21.75.
  Root cause: `SetRange()` derives the target session from the **UTC date of
  `now`**, while the day key is CT day. Live restarted at 01:39 and 01:54
  local on 12.08 (=00:39/00:54 UTC on 12.08), after UTC midnight but still
  inside CT day 12.07, so it could no longer build the 12.07 target and took
  no overnight trade; tester never restarted (no restarts in replay), kept the
  12.07 target, took the 05:30 server M15 break at 05:45, consumed UTC date
  12.08 in `flashLastEntryUTCDate`, and then refused the 22:00 server bar (log
  mislabels it as late break). Classified as a restart/UTC-date state hazard
  in the EA (not a transport error); live's restarts were external, not EA
  failures. No Flash logic changed in `3fb4eb6` (diff is comments/encoding
  plus tester-only panel repaint).

### Parity verdict (VALIDATION-SOP Stage 7 gate)

- Entry minute + direction: **19/21 = 90.5%** strictly (below the 95% gate);
  direction 20/21, size exact 18/21, exit matched 20/21, P&L sign 20/21 for
  live trades with a tester counterpart.
- Every live trade is classified: lot drift = Tokyo (tester spread model);
  broker/generated price = X9, Gotobi, OpenDrive, OBR; state/restart hazard =
  Flash 12.08 (with a code fix candidate: key the target range to CT session
  day, not UTC date of `now`); OBR Friday main skip = pre-10:31 loaded
  instance, exact gate still unproven (backup and current build both take the
  trade).
- **Gate not passed** on strict entry-minute due to Tokyo 12.09 spread-driven
  fill drift and Flash 12.08 restart-state divergence; no live execution bug
  found in order transport/sizing/stop handling, but the Flash `SetRange`
  date key is a real code hazard to fix before next restart-prone week. Do not
  change sleeve sizing to chase these differences.

## What this does not establish

- No statement for 12.07–12.11 was available; P&L is reconstructed, not booked.
- Friday after 18:19 server is uncaptured, so a late Friday OBR attempt or exit
  cannot be excluded from the main account.
- The 12.09 two-slot X9 close cannot be matched to individual X9 strategies.
- Tokyo's `10015` root cause is still mechanism-level (stop inside broker
  distance) without the send-time Bid/Ask; the 12.08 order was rejected, not
  requoted.
- The tester replay used VPS-deployed binaries for X9 and GotobiFix (local
  copies differed), `.chr` inputs rather than published `.set` files, leverage
  100 vs live 30, and a tester synthetic-tick spread model that differs from
  live (Tokyo spread 0.028 vs 0.003; X9 fills at stop price vs live gaps).
  The replay did not model live EA restarts, which is why the Flash 12.08
  state/restart divergence appears.
- The Flash EA export failed in the tester (`FLASH_TRADE_EXPORT_FAIL rows=0`),
  so Flash tester P&L comes from the HTML report, not the EA export.
- `SetRange()` UTC-date targeting hazard was identified in this report; fixed
  later in `ac65bfa` (see "Post-week-2 fixes and deployment" below).

## Post-week-2 fixes and deployment (2026-12-15)

- **OBR fix** (`ac65bfa`): resolve the ADX `CopyBuffer` before consuming
  `lastSignal`; log `OBR_SIGNAL_WAIT` on failure; invalidate handles/state in
  `OnDeinit` (`runtimeHistoryReady=false`, `runtimeInitialSource=0`,
  `gtPane/atrHandle/adxHandle/ledger/runtimeLockFile` reset). Prevents silent
  bar consumption and reuse of released handles across reload.
- **Flash fix** (`ac65bfa`): `SetRange()` derives the target date from the CT
  session day (`day`), not the UTC date of `now`; entry gate renamed to
  `flashLastEntryDay` and compared against `day`. One trade per CT session day
  now survives a restart after UTC midnight.
- Both files compiled locally with MetaEditor: `OvernightBiasRangeBreakout.ex5`
  273926 b, `FlashTriggerORB.ex5` 252328 b, 0 errors / 0 warnings. Committed and
  pushed as `ac65bfa` on `main`.
- Isolated week-2 replay on the fixed binaries:
  - OBR 4 trips, including Fri 12.11 17:30 server buy 0.12 @26158.59 → 22:30
    server @26242.32 +10.05 (matches backup and prior tester).
  - Flash 4 trips: 12.08 05:45 +6.47; 12.08 22:15 → 12.09 03:20 −21.64;
    12.09 17:00 +6.03; 12.11 17:30 +8.62. The 12.08 22:15 trade is now taken
    by the no-restart tester as expected under the CT-day fix.
- **VPS deployment (2026-12-15)**: all 82 `.ex5/.mq5/.mqh` files from the repo
  mirror deployed to both VPS terminals (`10CE948A…` main `26899008` and
  `D0E8209F…` research `26899211`). SHA256 verified on both terminals, zero
  mismatches. Old Experts and Default chart profiles backed up at
  `C:\ProgramData\mt5-deploy-backup-20261215`.
- Terminals restarted: research 15:05 UTC, main 15:07 UTC. All seven sleeves
  and `BookAudit` loaded; no init/journal failures. Main account at restart:
  0 positions, 11 pending orders, balance/equity 5020.47.
- `WriteTradeLog=true` set on main OBR chart (`chart03.chr`); verified in the
  week-3 capture (`MAIN_OBR_WRITETRADELOG|WriteTradeLog=true`).
- Week-3 partial capture and replay: see
  `2026-12-15-week3-live-vs-backtest.md`.
