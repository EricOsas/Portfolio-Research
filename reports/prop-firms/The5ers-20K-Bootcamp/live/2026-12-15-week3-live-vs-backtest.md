# Week 3 live review (partial) — The5ers Bootcamp Step 1 (B-5K, 26899008)

Date: 2026-12-15. Evidence: `Documents\Portfolio\Trades\MT5\Five Percent\acc 1\week3-evidence-20261215`
(captured 2026-12-15 15:20:36 local, UTC+1) — main + research terminal journals
and EA journals for 2026.12.14–12.15, `book_audit.csv`, `gvariables.dat`, chart
profiles, parsed chart inputs, and the deployed `.ex5` hashes. Tester replay
used the isolated `/portable` MT5 copy under
`AppData\Local\Temp\opencode\mt5-wk2-portable`.

Judged **per trade** (entry minute, direction, size, exit, P&L sign), not on
aggregates. Weekly procedure: `C:\Users\Administrator\Documents\Portfolio\Deplotments\Trades\WEEKLY-LIVE-PARITY-SOP.md`.

## Status

| item | state |
|---|---|
| Live capture | complete for 12.14 and 12.15 to 15:20 local (main restarted 15:07 local; research 15:05 local); 12.15 post-cutoff OpenDrive trade read from VPS journals on 12.16; 12.16–12.18 complete, final capture 2026-12-19 06:04 local (07:04 server) after Friday NY close (`week3-evidence-20261219`) |
| Tester replay | 12.14–12.15 replayed 2026-12-16; 12.16–12.17 and 12.17–12.18 replayed 2026-12-19 in the isolated `/portable` copy |
| Balance | 5171.13 at 2026-12-19 06:04 local, 0 positions, 12 pending XAUUSD (X9 ladder); 12.15 capture was 5020.47 |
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

## Week 3 closeout (2026-12-16 to 2026-12-18)

Captured 2026-12-19 06:04 local (07:04 server, after the Friday NY close) into
`Documents\Portfolio\Trades\MT5\Five Percent\acc 1\week3-evidence-20261219`
(47 logs/charts/trades files + parsed inputs + replay reports). The earlier
partial capture `week3-evidence-20261218` (cut-off 2026-12-18 19:35 local =
20:35 server, main 12.18 logs not yet flushed) is retained and labelled partial.

Main terminal restarts during the window (from `main/Logs/20261218.log`):
21:28:57 local experts removed / terminal exit; 21:40:41 restarted; 21:44:15
`terminal stopped due to system shutdown`; 22:42:29 restarted. All experts
reloaded after each restart.

### Live result 12.16–12.18 (main 26899008)

| Sleeve | Symbol | Trips | Gross* |
|---|---|---:|---:|
| Gold X9 | XAUUSD | 3 | +7.90 |
| GotobiFix EURJPY | EURJPY | 2 | -3.32 |
| GotobiFix USDJPY | USDJPY | 2 | -5.60 |
| Tokyo Coil | USDJPY | 1 | -6.15 |
| Open Drive | NAS100 | 3 | +54.77 |
| Flash ORB | NAS100 | 3 | +17.31 |
| Overnight Bias ORB | NAS100 | 3 | +76.62 |
| **Total** | | **17** | **+141.53** |

Per-day gross: 12.16 `-6.66` (6 trips), 12.17 `+114.35` (6 trips),
12.18 `+33.84` (7 trips). Trade rows with tickets/deals:
`week3-roundtrips-20261216-18.json` in the capture directory.

Balance anchor: `book_audit.csv` at 12.19 06:04 local shows balance 5171.13,
equity 5171.13, 0 positions, 12 pending XAUUSD X9 ladder orders. At 12.18
19:35 local balance was 5134.98 with the OBR position (`653015474`) open
(+26.35 floating); that position closed 21:41:08 local at 27803.97 for
+36.15 → 5134.98 + 36.15 = 5171.13.

Daily notes:
- **12.16:** X9 3 tiny 0.01 closes (10:22:23, 14:14:40, 14:45:03 local);
  OpenDrive 0.19 short-lived long -27.65; Flash ORB buy 20:00 → sell 21:05
  local; OBR buy 20:30 → sell 21:30.
- **12.17:** TokyoCoil buy 0.06 08:06:32 → SL 10:21:57 local (matches tester
  stop); OpenDrive +82.40; Flash +6.00; OBR +32.10; GotobiFix opened both
  longs at 19:00 local (`tokyo=20261218`). X9 and TokyoCoil 12.18 skip
  (`TC_ENTRY_SKIP coil filter`).
- **12.18:** GotobiFix closed 12.17 longs 01:55 local (`fix_0955`), opened
  both shorts, flattened 02:30 local (`flat_1030`); OpenDrive buy 15:35:03 →
  sell 15:56:30 local (+0.02); Flash buy 16:30:03 → sell 16:49:27 (+6.59);
  OBR buy 16:30:01 → sell 21:41:08 (+36.15, see below). No X9 fills and no
  TokyoCoil entry on 12.18.

### Tester replay 12.16–12.18

| item | value |
|---|---|
| Terminal | isolated `/portable` MT5 copy rebuilt at `Temp\opencode\mt5-wk3-portable`; live local terminal untouched |
| Binaries | VPS deployed `.ex5` SHA256 verified identical to portable copies: X9 `b3480bc8…`, OpenDrive `fac5de8b…`, OBR `c7247454…`, Flash `d7bce625…`, Tokyo `fa97d564…`, GotobiFix `5efa55b3…` |
| Inputs | exact main chart inputs from `week3-evidence-20261215/parsed-chart-inputs.json` (12.19 charts parsed into `parsed-chart-inputs.json`; only non-trading diffs: added `InpPanelTheme=0` on charts 01–04, empty `ExtraHolidays` omitted on Gotobi charts) |
| Windows | `FromDate 2026.12.16` `ToDate 2026.12.18` (12.16–12.17) and `FromDate 2026.12.17` `ToDate 2026.12.19` (12.17–12.18, used for GotobiFix because its 12.17 19:00 local legs close 12.18 02:55/03:30 server); `Model=0`; deposit 5020.47 / leverage 100 |
| Reports | `tester-reports-20261216-17/`, `tester-reports-20261217-18/` and parsed `tester-replay-20261216-17.json`, `tester-replay-20261217-18.json` |
| History | NAS100 first run timed out after 10 min; re-ran after download completed. GotobiFix E/U first attempts stalled on terminal self-update; re-ran OK. |

### Result (12.16)

| Sleeve | Live trips | Tester trips | Entry minute + direction | Lots | Exit | Live gross | Tester profit* | Diff class |
|---|---:|---:|---|---|---|---:|---:|---|
| Gold X9 | 3 | 3 | 3/3 (10:21, 14:10, 14:10 local) | 0.01 both | 2/3 (3rd live 14:45:03 vs tester 14:46:32 local) | +7.90 | +8.16 | generated-tick price; X9 #3 trailing exit 1.5 min apart |
| Open Drive | 1 | 1 | 1/1 (15:35) | 0.19 both | 1/1 (15:49:29 vs 15:49:45) | -27.65 | -27.32 | generated-tick price |
| Flash ORB | 1 | 1 | 1/1 (20:00) | 0.11 both | 0/1 (live 21:05:00 vs tester 21:29:00 local) | +4.72 | +7.08 | live exited 24 min earlier (26315.42 vs 26338.92); no EA exit log (`WriteTradeLog=false`) |
| Overnight Bias ORB | 1 | 1 | 1/1 (20:30) | 0.12 both | 1/1 (21:30:00) | +8.37 | +8.61 | generated-tick price |
| Tokyo Coil / GotobiFix | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| **Total** | **6** | **6** | **6/6** | **6/6** | **4/6** | **-6.66** | **-3.47** | |

### Result (12.17)

| Sleeve | Live trips | Tester trips | Entry minute + direction | Lots | Exit | Live gross | Tester profit* | Diff class |
|---|---:|---:|---|---|---|---:|---:|---|
| Tokyo Coil | 1 | 1 | 1/1 (08:06) | 0.06 both | 1/1 (10:21:57 vs 10:21:40 local) | -6.15 | -6.67 | generated-tick price |
| Open Drive | 1 | 1 | 1/1 (15:35) | 0.19 both | 1/1 (20:27:08 vs 20:27:16) | +82.40 | +83.13 | generated-tick price |
| Flash ORB | 1 | 1 | 1/1 (16:00) | 0.11 both | 1/1 (16:08:47 vs 16:08:39) | +6.00 | +6.04 | generated-tick price |
| Overnight Bias ORB | 1 | 1 | 1/1 (16:15) | 0.12 both | 1/1 (21:30:03 vs 21:30:00) | +32.10 | +32.31 | generated-tick price |
| GotobiFix EURJPY | 1 | 1 | 1/1 (19:00) | 0.07 both | closes 12.18 01:55 local both | 0.00 | 0.00 | open legs compared 12.18 |
| GotobiFix USDJPY | 1 | 1 | 1/1 (19:00) | 0.07 both | closes 12.18 01:55 local both | 0.00 | 0.00 | open legs compared 12.18 |
| Gold X9 | 0 | 0 | — | — | — | 0.00 | 0.00 | — |
| **Total** | **6** | **6** | **6/6** | **6/6** | **4/4 closed matched** | **+114.35** | **+114.81** | |

### Result (12.18)

| Sleeve | Live trips | Tester trips | Entry/close minute + direction | Lots | Exit | Live gross | Tester profit* | Diff class |
|---|---:|---:|---|---|---|---:|---:|---|
| GotobiFix EURJPY long | 1 | 1 | close 01:55 both | 0.07 both | 1/1 | -0.89 | -1.48 | generated-tick price (173.049 tester vs 173.076 live exit) |
| GotobiFix USDJPY long | 1 | 1 | close 01:55 both | 0.07 both | 1/1 | -8.42 | -11.37 | generated-tick price (161.289 vs 161.337) |
| GotobiFix EURJPY short | 1 | 1 | 02:55 / 03:30 both | 0.07 both | 1/1 | -2.43 | -4.34 | entry 173.049 tester vs 173.090 live |
| GotobiFix USDJPY short | 1 | 1 | 02:55 / 03:30 both | 0.07 both | 1/1 | **+2.82** | **-1.04** | **P&L sign mismatch**: entry 161.289 vs 161.350, exit 161.313 vs 161.285 |
| Open Drive | 1 | 1 | 1/1 (15:35) | 0.19 both | 1/1 (15:56:30 vs 15:56:13) | +0.02 | +5.78 | entry price 27333.47 live vs 27303.50 tester (30 pts) |
| Flash ORB | 1 | 1 | 1/1 (16:30) | 0.11 both | 1/1 (16:49:27 vs 16:49:14) | +6.59 | +8.31 | entry price 27512.37 vs 27496.86 |
| Overnight Bias ORB | 1 | 1 | 1/1 (16:30) | 0.12 both | 0/1 (live 21:41:08 vs tester 21:30:00 local) | +36.15 | +34.88 | live exit delayed by terminal outage |
| Tokyo Coil / Gold X9 | 0 | 0 | — | — | — | 0.00 | 0.00 | tester also no fills (skip on 12.18) |
| **Total** | **7** | **7** | **7/7** | **7/7** | **6/7** | **+33.84** | **+30.74** | |

\*Tester `profit` column as printed by the report parser; gross of broker
commission. 12.18 rows include the two GotobiFix longs opened 12.17 19:00
local; the 17 unique 12.16–12.18 trips are counted once in the sleeve table
above.

Additional 12.18 notes:
- **OBR exit mismatch is environmental.** Live scheduled exit 21:30 local
  was missed because the main terminal was down 21:28:57–21:40:41 local (all
  experts removed, terminal restart; a further `system shutdown` stop/start
  at 21:44:15 / 22:42:29 local). On restart the OBR EA flattened the stale
  position at 21:41:08 local at 27803.97 (+36.15). Tester exited at the
  scheduled 22:30 server / 21:30 local with +34.88. Logic matches; live fill
  was delayed by the VPS restart.
- **12.18 entry price drift** (OpenDrive 30 pts, Flash 15.5 pts, OBR 5.9 pts
  vs tester): live orders filled 1–3 s after the signal minute while tester
  filled on the 16:30/16:35 server opening tick.
- **GotobiFix USDJPY short sign mismatch:** live sell 161.350 → buy 161.285
  (+6.5 pips), tester sell 161.289 → buy 161.313 (-2.4 pips). Same minute,
  direction, lots and exit minute; difference is fill price (tester generated
  ticks/spread, 6.1 pip entry gap).

### Week 3 parity verdict

- 12.16: entry minute + direction 6/6, lots 6/6, P&L sign 6/6, exits 4/6
  (X9 #3 trailing exit 1.5 min; Flash ORB live exit 24 min earlier).
- 12.17: entry minute + direction 6/6, lots 6/6, exits 4/4 closed matched
  (GotobiFix opens matched; closes matched on 12.18), P&L sign 4/4 closed.
- 12.18: entry minute + direction 7/7, lots 7/7, exits 6/7 (OBR delayed by
  terminal restart), P&L sign 6/7 (GotobiFix USDJPY short fill-price flip).
- Week 3 (12.14–12.18): live gross +196.98 across 25 trips (12.14–12.15
  +55.45 / 8 trips, 12.16–12.18 +141.53 / 17 trips); tester 12.14–12.15
  +44.58, 12.16–12.18 +142.08. No EA logic bug found; the only non-fill-price
  mismatches were a VPS terminal outage (OBR 12.18 exit), an unexplained
  earlier Flash ORB exit on 12.16, and an X9 trailing exit 1.5 min apart.

### Week 3 closeout: what this does not establish

- Booked P&L including commission/swap is not reconciled (P&L reconstructed
  from fills); no statement was available.
- Flash ORB 12.16 live exit reason is not in the EA log (`WriteTradeLog=false`);
  if it repeats on a later Flash exit, escalate to the EA log/Parity review.
- Research terminal (`26899211`) trades are not part of main parity.
- 12.19 (Saturday) is outside the trading week; weekly replay covers through
  12.18 only.
- No frozen sizing/risk/holdout parameters were changed for any diff above.
