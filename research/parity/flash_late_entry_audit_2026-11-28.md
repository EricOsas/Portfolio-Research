# FlashTriggerORB — late-entry defect + fill-delay audit

Date: 2026-11-28  |  Account: Exness-MT5Real21 161809005 (cent)  |  Symbol: USTECc, M15
Scope: read of `7. FlashTriggerORB\StrategyEngine.mqh` + `ExecutionRuntime.mqh`, then one surgical fix and tester verification.

## 1. Verdict on the 2026-11-25 21:30 entry: it is a defect, confirmed in code

Before the fix the signal test was only `close > targetHigh` on the last completed M15 bar, with these guards:

| guard | line (pre-fix) | what it actually blocks |
|---|---|---|
| `b[0].time < targetCandle+900` | 1168 | bars *before* the range closes |
| `b[0].time <= lastSignal` | 1170 | re-testing the *same* bar |
| `todayUTC == flashLastEntryUTCDate` | 1179 | a *second* entry, and only after a fill |

There was no maximum bar age and no "first close beyond" state. Therefore any close above the
range high at any time before 23:59 UTC was a valid entry, priced at market, with the stop still
pinned to the 14:30–14:45 range low. The trade geometry is rewritten by how late the bar is:

`TP = sigClose + 3 x (sigClose - rangeLow)`, so both the stop distance and the TP distance scale
with lateness while the level itself stays fixed.

### Live vs tester, same day, same level

| | tester 2026-11-25 | live 2026-11-25 |
|---|---|---|
| entry time | 15:00:00 | 21:30:00 (6.5 h late) |
| entry price | 25422.26 | 26057.51 (+635.25) |
| range high | 25398.38 | 25398.38 (same data) |
| stop | 25019.64 | 25019.64 (identical) |
| stop distance | 402.62 | 1037.87 (2.58x) |
| take profit | 26626.64 | 29164.64 (2.58x) |
| lots | 0.36 | 0.38 (risk-sized, so $ risk ~flat) |
| result | +0.13 USD | +18.48 USC |

The live order's comment `FLASH#1795642200468` decodes to 2026-11-25 21:30:00 UTC, i.e. the order was
sent on the close of the 21:15 M15 bar — a new decision, not a delayed fill of the 15:00 one.

### Why the tester never shows it

The tester always starts at 00:00, so it evaluates every M15 bar from the range forward and always
takes the first break. The live EA only evaluates while it is attached and connected, so the entry
time becomes a function of uptime. A restart, a recompile, a chart reload, or a terminal that was
off during the 15:00 close all convert into an entry hours later at a stretched stop.

### Second path to the same defect

`flashLastEntryUTCDate` was set only after a *successful* `Open()`. Any pre-send refusal
(`FlashRuntimeEntryAllowed`: margin, stale tick, terminal trade flag, unverified close intent) left the
date unfixed, so the EA retried on the *next* close above the level — and the next, all day — each
time further from the range. `FlashMaxAttempts = 1` never applied because `entries` is only
incremented on a fill or a broker reject.

## 2. Fill-delay / stall inventory

| # | mechanism | effect | verdict |
|---|---|---|---|
| A | entry evaluated only inside `OnTick`, deduped to one pass per M1 bar (`m == lastMinute`) | fill can trail the bar close by the length of the tick gap; no timer path exists for entries | by design; harmless on a liquid index, but entries are tick-driven, not clock-driven |
| B | `CopyRates(sourceTF,1,2) != 2` returns silently | no entry, no log, until the M15 series is loaded | minor |
| C | `SetRange` requires exactly 15 gap-free M1 minutes; on failure it returned `false` with no output | a single missing M1 minute silently cost the whole day | **fixed — now logs `FLASH RANGE_WAIT`** |
| D | `M1HistoryAvailable(target-3600)` re-gates the day after the range was already validated | on a short-history terminal, a permanent `DATA_WAIT` loop | left as-is (already logged) |
| E | any non-DONE retcode: `entries++`, `runtimeBlocked = true`, persisted in the journal | one requote / price-change / timeout ends the trading day, and survives restarts | left as-is; fail-closed, but a transient retcode should arguably be retried |
| F | `RecoveryCloseReconcile` must verify the close intent before any new entry | if the position vanished with **no** OUT deal at/after the intent timestamp (broker SL fired first), verification can never succeed and entries stay blocked until the global variable is cleared | **open — narrow but permanent** |
| G | journal write failure → `runtimeBlocked` | new entries blocked until the day key changes | correct (fail-closed) |
| H | attach mid-session after the break | used to enter hours late | **fixed — see 3** |

Bar-close monitoring itself is correct: only completed bars (`CopyRates(...,1,...)`), never the forming
bar, one evaluation per bar via `lastSignal`, and the M1-high trail only reads completed M1 bars.

## 3. Change applied (3 hunks, StrategyEngine.mqh)

1. `FlashFirstBreakBar(through)` (new, ~line 917): returns the **first** completed M15 bar that closed
   above the range high, searched from the bar after the range. It is history-based, so it also
   survives a restart and an attach after the break.
2. Entry gate (~line 1203): `if(firstBreak != b[0].time) return;` — only that bar can trade. A later
   close is the same breakout seen late. When the EA would have chased with nothing traded yet it
   prints one `FLASH LATE_BREAK_IGNORED ...` line per day.
3. `SetRange` (~line 884): one `FLASH RANGE_WAIT <time>: M1 bars=n expected=15` line per day if the
   range window cannot be built.

Consequence to note: if the first-break bar's fill is refused, that UTC date is now skipped instead
of chased — which is what `FlashMaxAttempts = 1` already claimed, and what the tester does.

## 4. Verification

| check | result |
|---|---|
| MetaEditor build | 0 errors, 0 warnings |
| full week 2026.11.23–28, post-fix (2 runs) | deal table **identical** to the pre-fix baseline (13 rows, net -8.72, final 17.26) |
| full week, final build | identical again, and no `LATE_BREAK_IGNORED` noise on traded days |
| week with `EnableTrading=false` | 0 trades, and the gate identified the true first break each day: 11-24 14:45, 11-25 14:45, 11-27 16:30 |
| installed build | live `.mqh`/`.ex5` byte-identical to the tested copies |

Artifacts: `terminal/parity/flash_after_fix.htm`, `flash_final_check.htm`, `flash_gatecheck.htm` in the
disposable tester workspace; logs `Tester/logs/20261128.log`.

## 5. Follow-up fixes (same session, after review)

**Range resilience.** A single missing M1 minute in the 14:30–14:45 window used to cost the whole
day. `SetRange` now falls back to the 14:30 M15 bar, which covers exactly the same 15 minutes, and
only refuses the day when neither source is available. The fallback logs
`FLASH_RANGE_SOURCE`; `FLASH RANGE_WAIT` now means the range is genuinely unavailable.

**Close-intent deadlock (all seven EAs that carry the block).** `RecoveryCloseReconcile` required an
exit deal at or after the intent timestamp. If the broker closed the position first (stop hit just
before the EA's close request), no such deal could ever appear, so the intent stayed pending for
good and new entries were blocked until the global variable was cleared by hand. The fix retires the
intent when the position is absent and its history is loaded but holds no exit at/after the intent:
the exit happened before the request, so there is nothing left to close.
Patched copies: VaultBreak, OvernightBiasRangeBreakout, NQPrecisionBot, OpeningShockContinuation,
SigmaBreakout, FlashTriggerORB, VWAPPullback. Tester-inert (`RecoveryCloseReconcile` returns true
immediately under `MQL_TESTER`).

Not changed, by design: a non-DONE entry retcode still ends the UTC date. That is the
`FlashMaxAttempts = 1` policy (one attempt per day), not an accident of the latch.

## 6. Input labels

Input groups and comments were rewritten across every EA except X9: the `=====` padding and blank
spacer groups are gone, comments are one line each, describe the parameter rather than the
implementation history, and the dozens of unlabelled research inputs on NQPrecisionBot and
TuesdayTurnaround now have labels. No declaration, default or name was changed; all 18 entry points
compile with 0 errors and 0 warnings.

