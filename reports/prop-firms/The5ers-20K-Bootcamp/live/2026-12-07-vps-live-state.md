# VPS live state — 2026-12-07

First audit read from the **VPS itself** (`77.90.8.38`, HostBrr, Windows Server
10.0.17763) rather than from a statement export. SSH was enabled on 2026-12-06;
the terminal data directory is `%APPDATA%\MetaQuotes\Terminal\10CE948A…` (Five
Percent Online, login 26899008), and `MQL5\Logs` + `Logs` for 2026.11.29–12.07
were pulled and read in full.

This closes both open parity gaps from
[week 1](2026-12-06-week1-live-vs-backtest.md), and it turns up four
operational faults worse than either gap.

## 1. The account has four terminals, not one

Every authorization line in `Logs\2026120*.log` records the address of the
previous successful login. Week 1:

| date | login from | host |
|---|---|---|
| 2026.11.29 | `105.112.105.58` | owner's line |
| 2026.11.30 | `77.90.8.38` | this VPS (HostBrr) |
| 2026.12.01 | `77.42.7.234` | Hetzner (`static.234.7.42.77.clients.your-server.de`) |
| 2026.12.02 | `157.180.99.120` | Hetzner (`static.120.99.180.157.clients.your-server.de`) |
| 2026.12.04 | `157.180.99.120` | Hetzner |
| 2026.12.06 | `157.180.99.120`, `77.42.7.234`, `77.90.8.38` | all three |

MT5 allows one session per login: each new authorization kicks the previous
terminal offline. That is the mechanism behind every anomaly in the week-1
parity read:

- **Expert reload storms.** 11.30 has six `expert … loaded successfully` /
  `removed` pairs between 16:49 and 17:27, two of them while an Open Drive
  position was open.
- **Duplicate arms.** 12.03 carries three Tokyo legs: `640850412` buy 0.12
  (filled), `640850472` sell 0.12, and `640850541` sell **0.13**. Only the first
  two appear in the EA log (`TC_ENTRY_REQUEST` ×2). The 0.13 leg was placed by
  a *different terminal instance* — two risk sizings, two ATRs, one account.
- **"0 positions, 10 orders"** sync messages on days with no live book.
- `connection to FivePercentOnline-Real lost` ×4 on 12.06 between 03:57 and
  04:07, each followed by a re-authorization from a different address.

**Before anything is deployed, this must be one terminal.** Until then no
"set and forget" claim is meaningful: whichever machine logs in last owns the
book for that hour.

## 2. There are no `.set` files on the VPS

`Get-ChildItem -Recurse -Filter *.set` over the whole user profile: **0 files**
(no `Documents\Portfolio\Set-Files`, nothing in `Downloads`, nothing in
`MQL5\Profiles`). The live book is hand-typed into seven chart attach dialogs,
persisted only in `MQL5\Profiles\Charts\Default\chart0X.chr`.

Consequence: a restart re-reads those chart files, which is survivable, but
there is no artefact that can be diffed against the shipped pack, and a single
mistyped lot is invisible until a trade prints it. The deploy sheet assumes
`.set` files; the VPS has none.

## 3. What is actually armed (12.06 22:12, seven charts)

Lots are already at the **0.15 %/sleeve** values — the pack was hand-loaded on
2026.12.06 between 22:07 and 22:12. Inputs as read from the chart files:

| chart | EA | symbol | lots | magic | news | vs shipped set |
|---|---|---|---:|---|---|---|
| 01 | GotobiFix | EURJPY | 0.07 | `26111701` | on | magic **wrong**, news on |
| 02 | Gold X9 (Low) | XAUUSD | 0.01 | `760101` | on | news on |
| 03 | Open Drive | NAS100 | 0.19 | `93093001` | on | magic **wrong**, news on |
| 04 | GotobiFix | USDJPY | 0.07 | `26111701` | on | magic **wrong**, news on |
| 05 | Overnight Bias ORB | NAS100 | 0.12 | — | on | news on |
| 06 | Tokyo Coil | USDJPY | RiskMoney 6.67 | `760105` | on + flatten | news **on + flatten** |
| 07 | Flash ORB | NAS100 | 0.11 | — | on | news on |

Three faults, in order of severity:

1. **Both GotobiFix charts carry the same magic `26111701`.** EURJPY and USDJPY
   are different symbols so position adoption is per symbol and probably
   survives, but it is not the stage configuration and it collides with the
   `760102` / `760103` the backtest used.
2. **Open Drive runs `93093001`**, not `760106`.
3. **The news guard is on everywhere** (`News_Impact=1`,
   `News_Block_Modification=true`) and Tokyo also runs
   `News_Flatten_Before=true`. Every shipped `.set` pins it **off**, because
   that is the condition the sizing exports and the frontier row were fitted
   under. On is arguably safer, but it is a different strategy: a news flatten
   closes Tokyo early, and blocked modifications can leave a stop where the
   model would have trailed it.

Nothing else diverges: `StopATR=4.0`, `ActivateATR=0.25`, `TrailATR=3.0` on
Open Drive are the shipped defaults, `UseFixedLots` is on, and every lot matches
the 0.15 % column.

## 4. Gap 1 closed — Tokyo Coil 11.30 / 12.02

**11.30** the sleeve was down when it mattered:

```
17:17:45.657  TokyoCoil (USDJPY,M5)  TC_INIT_CHECK … news_impact=0 window=10 brake=1 connected=1
17:17:45.657  TokyoCoil (USDJPY,M5)  TC_INIT_FAIL invalid input: EnableC3=0 RiskMoney=13.34
                                     RiskPct=0.000 BrakeN=20 BrakeFloorR=-4.00 (need …)
17:24:58.292  TokyoCoil (USDJPY,M5)  TC_INIT_CHECK … (passes)
17:24:58.650  TokyoCoil (USDJPY,M5)  TC_STARTUP_REPLAY session=2026.11.29 state=2 broker_resume=0
```

That is an input validation rejection, not a signal decision: the then-build
required `0 < RiskPct <= 100` even when `RiskMoney > 0`. The current source
validates `RiskPct` **only when `RiskMoney == 0`**
(`strategies/mt5/3. TokyoCoil/StrategyEngine.mqh:4560-4568`), so the shipped set
(`RiskMoney=6.67`, `RiskPct=0.0`) initialises on the 12-06 build. Seven minutes
later the EA was re-attached and came up clean.

**The arm itself was on time.** `05:00:00` server on 12.01 is 23:00 NY on 11.30,
and the statement shows the bracket opened `2026.12.01 06:00:00` (statement
clock is server +1 h):

| order | leg | price | outcome |
|---|---|---|---|
| 639319185 | buy stop | 159.732 | filled 07:01 |
| 639319285 | sell stop | 159.556 | canceled 07:01 |

**12.02 is the real defect**, and it is not a cancel *decision*:

```
05:00:00.145  TC_ENTRY_REQUEST side=BUY  stop order=640094118 retcode=10009 detail=done
05:00:00.166  TC_ENTRY_REQUEST side=SELL stop order=640094158 retcode=10009 detail=done
05:00:00.166  TC_WINDOW_ARMED hi=160.84700 lo=160.65200 spread=0.00300
05:00:00.482  TC_PENDING_CONSUMED session=2026.12.01 reason=confirmed broker fill
```

Statement rows for both tickets: opened `2026.12.02 06:00:00`, **expiry
`2026.12.02 06:00:00`**, state `canceled`, volume 0.1. The orders were accepted
and expired on arrival — they carried an expiration equal to the placement
instant. The backtest then filled the sell stop at 160.651, the exact level
that had just been deleted.

The 12-06 rewrite is the fix for that failure: `OrderSend` is now
`ORDER_TIME_SPECIFIED` followed by a `TC_GTC_FALLBACK` retry
(`StrategyEngine.mqh:4928-4936`, `ExecutionRuntime.mqh:1387-1405`), and the
expiry is converted once at the boundary
(`StrategyEngine.mqh:3927`). So the rewrite is not speculative hardening — it
targets an observed live loss of a whole session.

**12.04** shows the code doing what it should: `TC_ENTRY_SKIP coil filter
relative=1.627409` — a declined setup, logged with its reason.

## 5. Gap 2 closed — Open Drive 11.30 was not a rejected stop

The Experts log for the whole day contains exactly one trade print:

```
15:35:00.155  OpenDrive: LONG executed @ 26985.82 | Lots: 0.32 | SL: 26809.90 (17591.3 pts)
              | Conviction: 1.47 ATR | Risk: 0.00%
16:55:00.224  OpenDrive: Chandelier trail ACTIVATED (Gain: +0.54 ATR).
```

- `SL 26809.90` = 175.9 index points = `StopATR 4.0` × ATR, the shipped default.
- Activation at 16:55 on a closed bar at +0.54 ATR is `ActivateATR 0.25`
  behaving correctly (the bar that confirms closed further than the threshold).
- **There is no failed modification anywhere.** Both the Experts log and the
  terminal journal for 11.30 contain zero `modify`, `invalid stops` or
  `10016` lines. The only trade-side terminal entries are the two expert
  removes.
- The position left at `27070.98`, which is `extreme − 3 × ATR` — i.e. the
  trailing stop was ratcheted up and then hit. It did not "keep trailing into a
  profit close"; it was stopped out at a trail that had moved +84 points.

So the live leg did exactly what the code says. The tester and the Exness
account got the same signal into a reversal the 5ers feed did not have. That is
a **tick-path difference between brokers**, not a logic divergence. It cannot be
settled with the local MetaQuotes history — it needs a replay on
FivePercentOnline data, which is now possible on this VPS.

One blocker for that replay: the scheduled task `MT5-CPUGuard`
(`C:\Users\Administrator\Desktop\MT5-CPU-Guard.ps1`, 1-minute interval) kills
`metatester64` on sight and drops `terminal64` to BelowNormal priority. A tester
run on the VPS dies within a minute until that task is disabled.

## 6. Repo vs VPS

`strategies/mt5` was hash-compared against
`MQL5\Experts` on the VPS (83 `.mq5`/`.mqh`/`.ex5`):

| | |
|---|---|
| identical | 81 of 82 shared files |
| only on VPS | `myfxbook.ex5` (third-party, harmless) |
| differs | `1. X9\Gold_X9_v6_3.{mq5,ex5}` — VPS has the 20:36 build, repo has the 22:19 rebuild |

Every other EA on the VPS is the 2026-12-06 20:47–20:53 build, byte-identical
to the repo. So a deploy is a one-file top-up plus the sets, not a rebuild.

## 7. What to do next, in order

1. **Kill the extra terminals.** Confirm nothing else holds 26899008 before the
   week opens. Any login from a Hetzner address is a stale copy fighting the
   VPS.
2. **Load the `.set` files** (`Documents\Portfolio\Set-Files\The5ers-20K-Bootcamp\
   Phase-1\`) so the book stops being hand-typed. That fixes the two wrong
   magics at the same time.
3. **Decide the news guard.** If on, regenerate the sizing exports with it on
   before quoting a frontier row; if off, the sets already pin it off.
4. **Disable `MT5-CPUGuard`** for the duration of any tester replay.
5. Only then treat the week as set and forget, and keep `SyncExperts`/the
   deploy zip as the way code reaches the box rather than a manual copy.
