# Week 3 live review (partial) — The5ers Bootcamp Step 1 (B-5K, 26899008)

Date: 2026-12-15. Evidence: `Documents\Portfolio\Trades\MT5\Five Percent\acc 1\week3-evidence-20261215`
(captured 2026-12-15 15:20:36 local, UTC+1) — main + research terminal journals
and EA journals for 2026.12.14–12.15, `book_audit.csv`, `gvariables.dat`, chart
profiles, parsed chart inputs, and the deployed `.ex5` hashes. Tester replay
used the isolated `/portable` MT5 copy under
`AppData\Local\Temp\opencode\mt5-wk2-portable`.

Judged **per trade** (entry minute, direction, size, exit, P&L sign), not on
aggregates. Weekly procedure: `C:\Users\Administrator\Documents\Strategies\WEEKLY-LIVE-PARITY-SOP.md`.

## Status

| item | state |
|---|---|
| Live capture | complete for 12.14 and 12.15 to 15:20 local (main restarted 15:07 local; research 15:05 local); 12.15 post-cutoff OpenDrive trade read from VPS journals on 12.16 |
| Tester replay | 12.14 and 12.15 replayed on 2026-12-16 (history synced through 12.15). 12.16 replay pending after 12.17 |
| Balance | 5020.47 at capture (`book_audit.csv`); week-2 report left 4979.57 at 12.11 18:20 server |
| Holdout | `2024-01-01..2026-08-31` untouched; no rules changed |

## Live result (main account 26899008)

| Sleeve | Symbol | Magic | Live round trips | Gross* |
|---|---|---:|---:|---:|
| Gold X9 | XAUUSD | 760101 family | 0 | 0.00 |
| GotobiFix EURJPY | EURJPY | 760102 | 2 | +9.21 |
| GotobiFix USDJPY | USDJPY | 760103 | 2 | +12.32 |
| Flash ORB | NAS100 | 760104 | 0 | 0.00 |
| Tokyo Coil | USDJPY | 760105 | 2 | +13.22 |
| Open Drive | NAS100 | 760106 | 1 | +8.37 |
| Overnight Bias ORB | NAS100 | 760107 | 0 | 0.00 |
| **Total** | | | **7** | **+43.12** |

\*Gross reconstructed from executed prices and volume using the same contract
conventions as the week-2 report (NAS100 $1/point/lot, XAUUSD $100/point/lot,
JPY pairs 100 000 units/lot converted at exit price). Spread, commission and
swap excluded. Trade-by-trade rows: `week3-roundtrips.json` in the capture
directory.

## Per-sleeve evidence

### Tokyo Coil — 2 closed, +13.22
- 12.14: buy 0.05 @161.511 (06:43:52 local) → sell 0.05 @161.796 (18:00:00
  local, time exit), gross +8.81.
- 12.15: buy 0.06 @161.909 (07:32:46 local) → sell 0.06 @162.028 (14:25:00
  local, `reason=NEWS_FLATTEN`, NY 08:25), gross +4.41.
- Both sessions placed BUY and SELL stops at 05:00 local; the BUY filled and
  the SELL stop was cancelled. No `10015` rejection in these two sessions.

### Open Drive — 1 closed, +8.37
- 12.14: buy 0.19 @26493.44 (15:35:00 local) → sell 0.19 @26537.48 (16:48:06
  local, trail/SL), gross +8.37.

### GotobiFix — 4 closed, +21.53
- 12.14 19:00 local: USDJPY long 0.07 @161.733, EURJPY long 0.07 @173.764.
- 12.15 01:55 local: both longs closed (USDJPY @161.947, EURJPY @173.943) and
  both shorts opened (USDJPY @161.941, EURJPY @173.933).
- 12.15 02:30 local: both shorts closed (USDJPY @161.870, EURJPY @173.883).
- Gross: USDJPY +9.25 and +3.07; EURJPY +7.20 and +2.01.

### Gold X9, Flash ORB, Overnight Bias ORB — 0 closed
No fills on the main account in the capture window. Main OBR chart now has
`WriteTradeLog=true`; no OBR/Flash trade occurred on 12.14–12.15 to date.

## Tokyo Coil: research account still long vs main flat

The research terminal (`26899211`, `D0E8209F…`) is still long USDJPY
(`647200790`, buy 0.11 @161.909, filled 12.15 07:32:46 local). The main account
did **not** miss the trade: it took `647200786` (buy 0.06 @161.909, same
second) and closed it at 14:25:00 local on `NEWS_FLATTEN`.

The difference is chart configuration, not execution:

| input | main `chart05.chr` | research `chart05.chr` |
|---|---|---|
| `News_Flatten_Before` | `true` | `false` |
| `RiskPct` | `0.0` | `0.25` |
| `RiskMoney` | `6.67` | `0.0` |
| `MagicC1` | `760105` | `26093001` |

Research therefore holds through the 08:25 NY news window by design and should
exit on its own time deadline. After the 15:05 local restart its journal logged
`TC_RECOVERY_WAIT owned position original risk unavailable; existing
protection/deadlines remain managed`, then `TC_RECOVERY_READY owned history
verified; normal entry checks resumed`.

## Tester replay (12.14 and 12.15)

### Method

| item | value |
|---|---|
| Terminal | isolated `/portable` MT5 copy (`Temp\opencode\mt5-wk3-portable`); live local terminal untouched |
| Period | `FromDate 2026.12.14`, `ToDate 2026.12.17`; history synced through 2026.12.15 (last completed day), so the run covers 12.14 and 12.15 |
| Model | `Model=0` (every tick generating) |
| Expert inputs | exact week-3 main-chart `.chr` inputs from `week3-evidence-20261215/main/charts` (`parsed-chart-inputs.json`) |
| Binaries | deployed VPS hashes verified identical to portable copies: X9 `B3480BC8…`, OpenDrive `FAC5DE8B…`, OBR `C7247454…`, Flash `D7BCE625…`, Tokyo `FA97D564…`, GotobiFix `5EFA55B3…` |
| Deposit / leverage | 5020.47 request (tester shows 5020.00) / leverage 100 in ini |
| Reports | portable root `wk3_x9.htm`, `wk3_od.htm`, `wk3_obr.htm`, `wk3_flash.htm`, `wk3_tokyo.htm`, `wk3_gotobiE.htm`, `wk3_gotobiU.htm` |

History notes: XAUUSD and EURJPY M1 history had to be downloaded/copied
(local research terminal `XAUUSD 2025/2026.hcc` copied into the portable
`Bases` tree); USDJPY and NAS100 synced from the broker. The tester has no
news calendar (`NewsGuardIsTester()` in `ExecutionRuntime.mqh`), so
`NEWS_FLATTEN` exits are inert in replay.

Time mapping: tester report timestamps are broker server time (UTC+2); live
journal timestamps are VPS local time (UTC+1). Live + 1 h = server.

### Result (12.14)

| Sleeve | Live trips 12.14 | Tester trips 12.14 | Entry minute + direction | Lots | Exit | Live gross | Tester profit* | Diff class |
|---|---:|---:|---|---|---|---:|---:|---|
| Gold X9 | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| Open Drive | 1 | 1 | 1/1 (16:35:00 server) | 0.19 both | 17:48:06 live vs 17:48:40 tester (34 s) | +8.37 | +8.12 | generated-tick price |
| Tokyo Coil | 1 | 1 | 1/1 (07:43:52 live vs 07:43:29 tester server) | 0.05 live vs 0.04 tester | 19:00:00 both | +8.81 | +5.64 | tester spread model (lot drift) |
| GotobiFix EURJPY | 1 | 1 | 1/1 (20:00:00 server) | 0.07 both | 12.15 02:55 server both | +7.20 | +7.91 | generated-tick price |
| GotobiFix USDJPY | 1 | 1 | 1/1 (20:00:00 server) | 0.07 both | 12.15 02:55 server both | +9.25 | +6.57 | generated-tick price |
| Flash ORB | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| Overnight Bias ORB | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| **Total** | **4** | **4** | **4/4** | **3/4 exact** | **4/4 matched** | **+33.63** | **+28.24** | |

\*Tester `profit` column as printed by the report parser; gross of broker
commission.

### Result (12.15)

Live 12.15 trips: GotobiFix USDJPY short, GotobiFix EURJPY short, Tokyo Coil
news-flatten, OpenDrive short (15:35 local, after the capture cut-off; read
from VPS journals on 12.16). Gold X9, Flash ORB and OBR had no live fills.

| Sleeve | Live trips 12.15 | Tester trips 12.15 | Entry minute + direction | Lots | Exit | Live gross | Tester profit* | Diff class |
|---|---:|---:|---|---|---|---:|---:|---|
| Gold X9 | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| Open Drive | 1 | 1 | 1/1 (16:35:00 server) | 0.19 both | 18:24:07 live vs 18:24:27 tester (20 s) | +12.33 | +11.26 | generated-tick price |
| Tokyo Coil | 1 | 1 | 1/1 (08:32:46 live vs 08:32:38 tester server) | 0.06 live vs 0.05 tester | live 15:25:00 server `NEWS_FLATTEN`; tester 19:00:00 time exit | +4.41 | +0.06 | tester calendar inert (`NewsGuardIsTester`) + spread model |
| GotobiFix EURJPY | 1 | 1 | 1/1 (02:55:00 server) | 0.07 both | 02:55:00 / 03:30:00 server both | +2.01 | +2.77 | generated-tick price |
| GotobiFix USDJPY | 1 | 1 | 1/1 (02:55:00 server) | 0.07 both | 02:55:00 / 03:30:00 server both | +3.07 | +2.25 | generated-tick price |
| Flash ORB | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| Overnight Bias ORB | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| **Total** | **4** | **4** | **4/4** | **3/4 exact** | **3/4 matched** | **+21.82** | **+16.34** | |

Live OpenDrive 12.15 detail (VPS `term_20261215.log`): deal `#456062453` sell
0.19 NAS100 @26174.66 at 15:35:00 local (16:35:00 server), closed deal
`#456170062` buy 0.19 @26109.74 at 17:24:07 local (18:24:07 server); gross
+12.33. Tester: sell 0.19 @26168.91 16:35:00 server, buy 18:24:27 @26109.67.

### Parity verdict

- 12.14 live trips (re-run with 12.15 history): entry minute + direction
  **4/4**, P&L sign **4/4**, lots **3/4 exact** (Tokyo tester spread model),
  exits **4/4 matched** (GotobiFix exits now reproduce at 12.15 02:55 server).
- 12.15 live trips: entry minute + direction **4/4**, P&L sign **4/4**, lots
  **3/4 exact** (Tokyo tester spread model 0.05 vs live 0.06), exits **3/4
  matched** (Tokyo Coil differs only because the tester has no news calendar,
  so `NEWS_FLATTEN` is inert and the tester exits at the 19:00 time deadline).
- No execution bug found in the 12.14–12.15 replay. The Tokyo research-account
  difference is configuration (`News_Flatten_Before=false`), not a missed
  main-account trade.

## What this does not establish

- 12.16 live trades are not yet compared against a tester replay (server day
  incomplete at 2026-12-16 18:55 local; replay after 12.17).
- Tokyo Coil `NEWS_FLATTEN` exits cannot be reproduced in the MT5 tester
  (calendar is inert in tester mode); compare live news-flatten exits to the
  EA journal, not to tester exit time.
- Research-account Tokyo Coil position `647200790` final exit was verified on
  2026-12-16: closed 12.15 18:00:00 local (19:00 server) `reason=time` deal
  `#456186387` sell 0.11 @161.930, gross ≈ +1.43; main `647200786` closed
  14:25:00 local `NEWS_FLATTEN` @162.028, +4.41.
- No statement was available; P&L is reconstructed, not booked.
