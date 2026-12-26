# The clock engine — what I found, what it is now

This is the design record for `CLK_CORE.mqh` / `CLK_ADAPTER.mqh`, the two standard blocks every EA
carries. It answers three questions: **what the book did before**, **what the standard model is**,
and **what makes it idempotent without anyone configuring it**.

Standard files: `EA_Standards/CLK_CORE.mqh` (pure model, `CLK_CORE_VERSION`), `CLK_ADAPTER.mqh`
(terminal binding, `CLK_ADAPTER_VERSION`), `CLOCK_STANDARD.md` (the contract).
Adapter 1.13 removes the external broker registry; recorded live proofs are automatic terminal data.

---

## 1. The problem

Four different clocks meet inside one EA:

| Clock | Where it comes from | What it is good for |
|---|---|---|
| PC clock | `TimeLocal()`, `TimeGMT()` live | nothing on a trading decision |
| Server clock | `TimeCurrent()` / `TimeTradeServer()` | stamps on ticks, bars, positions, deals |
| UTC | derived | durations, news timestamps, DST rules |
| New York | derived | the session the strategies actually trade |

The traps, all of them real in this book:

1. **The server offset is a property of the broker, not a constant.** Two brokers can be 2 h and 3 h
   apart at the same instant, and one broker can move by an hour in March.
2. **DST is decided twice.** The server has its own DST rule (often EU, often US, sometimes none);
   New York has its own. In the two weeks a year when US and EU DST disagree, "09:30 New York" moves
   by an hour on the server.
3. **The tester has no trustworthy UTC.** `TimeGMT()` in the Strategy Tester is modelled from the
   server time, so using it as the source of truth silently folds the bug into the backtest.
4. **The PC clock is not evidence.** It can be wrong by minutes or hours, and a live VPS is a
   different machine from the one that ran the backtest.
5. **A broker can change its clock inside one sample.** Then no single (rule, base) pair describes the
   history, and a model that insists on one pair will mis-date half the sample.

## 2. As I found it: one clock per EA

Every EA had written its own. The inventory at the start of this work:

| EA | Its own clock |
|---|---|
| `1. X9` | `NthSundayOfMonthUTC` + `NYUTCOffsetSec` (own US DST table), `TimeGMT()` for "now" |
| `2. RBE` | `NYUTCOffsetSec`, `NYHMtoServer`, `NYLocalToServer`, `RBENYDay`, `RBENewsNY`, `ServerToNY`, `TesterWeekAnchorOffsetSec` |
| `3. TokyoCoil` | `TcNYToServer`, `TcNYToUTC`, `TcServerToNY`, `TcClockRefresh`, `TC_*` fixed-date tables |
| `4. Index Book` (6 EAs) | `XxxExpectedBrokerUTC` (hard-coded 3/2), `XxxWeekendOffset`, `XxxWeekAnchorOffset`, `XxxServerNYOffsetSec`, `XxxClockRefresh`, `XxxClockUTC` |
| `9. FVG_Duo` | fixed-date window "Mar 8 … Nov 6" |
| `10. VWAPPullback` | `VWPServerNYOffsetSec` |
| `11. TuesdayTurnaround` | `TTExpectedBrokerUTC`, `TTServerNYOffsetSec`, `TTNewYork` |

Eleven dialects of the same idea, and each one failed differently:

* **Hard-coded broker.** "Server = New York + 7, US DST" was baked into the arithmetic. It happened to
  be true for the tester broker (verified: the tester resolves `US-DST +120m`), and it is false for
  most brokers in the world.
* **Hand-rolled DST tables**, one copy per EA. `FVG_Duo` used `Mar 8 … Nov 6`, which is wrong for every
  year where the transition is not on those dates: **4253 wrong hours over 2007–2035, worst year 157
  hours** (measured, `tests/mql5/ClkConformance.mq5`).
* **PC clock as truth.** Live code took UTC from `TimeGMT()`; a wrong VPS clock moved the session.
* **Tester fallbacks.** Constants chosen to make the backtest look right, with no evidence behind them.
* **No fold, no gap.** Around a DST change a wall-clock stamp maps to two UTC instants or to none, and
  the old arithmetic silently picked one.
* **No mid-sample change.** Nothing could express "this broker was +2 and became +3 in June 2021".

Every one of those is a place where the same EA gives a different answer on a different machine, in a
different year, or after a restart. That is the opposite of idempotent.

## 3. The model that is now standard

```
server wall time  =  UTC  +  baseMinutes*60  +  dst(rule, utc)

baseMinutes  broker minus UTC in STANDARD time, multiple of 15, in [-720, +840]
rule         NONE (fixed offset) | US (server follows US DST) | EU (server follows EU DST)
             US: 2nd Sun Mar 07:00 UTC  ->  1st Sun Nov 06:00 UTC
             EU: last Sun Mar 01:00 UTC ->  last Sun Oct 01:00 UTC
```

Three decisions make this small enough to trust:

1. **UTC is the only internal domain.** A server stamp is converted once, at the boundary (tick, bar,
   position, deal); everything inside compares and schedules in UTC; anything that must be written
   back to the terminal (chart objects, order expirations) is converted on the way out. There is no
   second time base to keep in sync.
2. **The model is pure.** `ClkServerToUtc`, `ClkUtcToServer`, `ClkNyUtcOffset` and friends read no
   terminal state, no files, no "now". The same arguments always give the same answer, in the tester,
   live, at any call time, after any restart. All mutable state lives in the adapter, and none of it
   changes the answer for a given input.
3. **A history can be a dated schedule.** `ClkSchedRange`, `ClkSegIndex`, `ClkUtcToServerSeg`,
   `ClkServerToUtcSeg`, `ClkSetSegments`, `ClkTrySchedule` carry an ordered list of (rule, base)
   segments, each in force from a UTC instant. A one-segment schedule is exactly the single model, so
   nothing is special-cased; a broker that changed its clock mid-sample is described instead of
   silently mis-dated.

The two conversions that are not one-to-one are resolved explicitly rather than rounded away:

* **FOLD** (clocks fall back; a wall time occurs twice): the caller supplies a lower bound on the true
  instant (the previously resolved UTC, or the PC clock as a *bound*). The smallest candidate at or
  after that bound wins.
* **GAP** (clocks jump forward; a wall time never occurs): the stamp is read with the pre-transition
  offset and flagged `CLK_CONV_GAP`. Real server stamps never land in a gap; synthetic ones are
  labelled instead of guessed.

## 4. How it resolves with nothing to configure

There are **no clock inputs**. Not in the tester, not on a chart. The adapter climbs this ladder and
takes the first rung that answers, always labelling the source in `ClkText()`:

| Rung | Source | When it answers |
|---|---|---|
| 1 | `COMPILED` | the EA's source defines `CLK_FORCE_RULE`/`CLK_FORCE_BASE_MINUTES`: a dated code decision |
| 2 | `LEARNED` | a standard EA already ran live/demo on this server and wrote `clock_profile_<hash>.txt` |
| 3 | `LIVE` | live/demo: the rule is proven from the weekly history of the traded symbol, the base from `TimeTradeServer() − TimeGMT()` with the PC clock used only as a sanity bound |
| 4 | `ANCHORED` | tester: base from the weekly close constant (Friday 17:00 NY), accepted only if the weekly open agrees under a 17:00 or 18:00 NY open |
| 5 | `SEGMENTED` | tester: the sample is split into dated segments because a single constant cannot fit it |
| 6 | `—` | nothing fits: no entries, one explicit log line, and in the tester the EA removes itself instead of trading on a guess |

The evidence is the EA's own data, which every EA already has:

* The **weekly gap** in the traded series. A CFD/index feed that opens Sunday 17:00–18:00 NY and closes
  Friday 16:45–17:00 NY puts a fixed, weekly, DST-sensitive stamp on every week of history.
* `ClkWeekOpens` / `ClkWeekCloses` extract those stamps; `ClkSeriesHits` scores each candidate
  (rule, base) against them; `ClkInferRule` needs a winner with a margin (`hits*100 <
  observations*85` → still provisional) before it commits.
* `ClkBaseFromCloseAnchor` turns "the weekly close is 17:00 NY" into a base, and
  `ClkBaseFromAnchor` does the same from the open; they must agree, otherwise the anchor is refused.
* `ClkTrySchedule` groups the evidence into dated segments and only accepts it when every segment has
  at least `CLK_SEG_MIN_WEEKS` weeks of support.

What that buys, in the words the EA actually behaves in:

* **Same bar, same answer.** A decision for a stamp does not depend on when it is asked, on a restart,
  on how much history is cached, or on whether the EA is in the tester.
* **The PC clock cannot move a session.** Live uses the server↔UTC pair as the source; the PC clock
  only bounds an ambiguity (fold) and is sanity-checked against the server offset.
* **US and EU DST both hold.** The rule is part of the model. A broker on EU DST and a strategy on New
  York time now disagree by an hour for two weeks a year *in the model*, instead of by accident.
* **A broker that changes its clock is described.** Dated segments, not a single wrong constant.
* **Nothing to set.** The operator's only job is to attach the EA.

## 5. What I verified (and how)

All of it in the MetaTrader tester, because it is the only executable proof on this machine.

| Proof | Result |
|---|---|
| `tests/mql5/ClkConformance.mq5` vs `tests/clock_oracle/ny_transitions.json` (60 NY transitions, 2006–2036, generated from `zoneinfo`) | **0 failures**, every transition exact |
| Round-trip: server → UTC → server over 173 280 stamps | `checks=173280 bad=0` |
| Rule inference from weekly evidence, 8 synthetic brokers | 8/8 correct |
| Dated schedule over a sample with a mid-year offset change | `segments=2 covered_weeks=104`, boundary `2024.01.07 22:00`, `hours=25560 bad=0` |
| The old fixed-date method, same oracle | `wrong_hours_2007_2035=4253 worst_year=2010 worst_hours=157` |
| Fold ambiguity | fixed by passing the lower-bound UTC hint `(datetime)((long)utc-1800)` |
| Python engine parity with IANA (`Python/engine/clock.py`) | 254 208 hours, `bad=0` |
| `tools/clk_verify.py` on every migrated EA | blocks byte-identical, no legacy clock left, no clock input exposed |

## 6. Limits, stated plainly

* **2007 onward.** Earlier years need historical DST rules; the model refuses rather than guesses.
* **Needs a weekly gap.** A 24/7 feed (crypto, some CFDs) cannot prove the clock itself. A qualifying
  live same-server proof or open-chart reference is needed; the tester never probes foreign symbols.
* **The tester's absolute base is an assumption** (weekly close at 17:00 NY), labelled `ANCHORED`. The
  *changes* between segments are measured; the absolute base is one documented assumption, and a
  profile outranks it.
* **A live run is what pins a new broker.** That is the design: the machine learns the broker once and
  every EA on it inherits the profile.

## 7. Migration status (end of the 2026-11-21 session)

`clk_verify.py` and `news_verify.py` were run on every EA folder. "Parity" is the deal ledger of the
same tester run before and after the migration (USTEC M1 unless noted, 2024.01.02-2024.12.31,
`Model=1`, deposit 25 000).

| EA | Clock | `clk_verify` | Deals before -> after | Parity |
|---|---|---|---|---|
| `1. X9` | CORE + ADAPTER 1.3 | PASS | 3926 (post-migration run) | rule-equivalent swap, resolves `US-DST +120m` |
| `2. RBE` (XAUUSD) | CORE + ADAPTER 1.3 | PASS | 459 -> 459 | **identical** |
| `3. TokyoCoil` (USDJPY) | **legacy** (see below) | FAIL (101) | 520 -> 520 | unchanged, news feed restored |
| `4. Index Book/1. VaultBreak` | CORE + ADAPTER 1.3 | PASS | 472 -> 472 | **identical** |
| `/2. OvernightBiasRangeBreakout` | CORE + ADAPTER 1.3 | PASS | 230 -> 230 | **identical** |
| `/3. OpenDrive` | CORE + ADAPTER 1.3 | PASS | 516 -> 516 | **identical** |
| `/4. NQPrecisionBot` | CORE + ADAPTER 1.3 | PASS | 236 -> 236 | **identical** |
| `/5. OpeningShockContinuation` | CORE + ADAPTER 1.3 | PASS | 134 -> 134 | **identical** |
| `/6. SigmaBreakout` | CORE + ADAPTER 1.3 | PASS | 648 -> 648 | **identical** |
| `/7. FlashTriggerORB` | CORE + ADAPTER 1.3 | PASS | 378 -> 378 | **identical** |
| `/8. NoiseBandMomentum` | CORE + ADAPTER 1.3 | PASS | 376 -> 376 | **identical** (after its own 1.20 fixes) |
| `/9. FVG_Duo` | CORE + ADAPTER 1.3 | PASS | 378 -> 378 | **identical** |
| `/10. VWAPPullback` | CORE + ADAPTER 1.3 | PASS | 216 -> 216 | **identical** |
| `/11. TuesdayTurnaround` | CORE + ADAPTER 1.3 | PASS | 0 -> 0 | no trade in this sample; compile + verifier only |
| `5. GotobiFix` | CORE + ADAPTER 1.3 | PASS | - | compiles 0/0 + 1 known `OrderSend` warning |

Every migrated EA answers to the same clock decision: seconds the server is ahead of New York,
computed from the adapter once and used by every session, news and scheduling test.

**The one EA still on its own clock is `3. TokyoCoil`.** It carries a `TC_BROKER_CLOCK` profile
engine (broker-name switch, fixed-UTC mode, EU-DST mode, three overloads of every conversion, 172
`Tc` references across engine, runtime and visuals). A pattern-based rewrite of that surface produced
duplicate definitions; the EA was restored from the pre-session backup, re-verified (compiles 0/0,
520 deals unchanged, `news_verify` PASS after its calendar was routed back through the shared
accessor) and left alone rather than half-migrated. Its remaining step is a manual, function-by-
function port of the four `Tc*` conversions onto `ClkStampToUtc` / `ClkUtcToServerTime` /
`ClkNyToUtc` / `ClkNyUtcOffset`, with `TC_BROKER_CLOCK` deleted and the profile table replaced by the
adapter's resolution ladder. Nothing else in the book depends on it.

---

## 9. Adapter 1.4 — the anchor audit, and the four open questions answered

Adapter **1.4** adds one thing: while resolving, it compares the base implied by the weekly-close anchor
with the base the live/learned path actually settled on, and records `agree`, `DISAGREE` or `n/a` as the
ninth field of the learned profile (`ClkAnchorAudit()` reads it). `tools/clk_audit_report.py` scans those
files and exits 1 on any `DISAGREE`, so a broker whose anchor and live evidence ever disagree cannot pass
silently. A `DISAGREE` also forces the profile to be rewritten instead of trusted.

### Q1 — what picks ASSUMED17 / ASSUMED18 now that the knob is gone?

Nothing is picked by hand, and the old `ASSUMED17`/`ASSUMED18` labels are gone from `CLOCK_STANDARD.md`.
The open hour is now *derived per symbol from that symbol's own weekly gaps*: `ClkBaseFromCloseAnchor`
reads the observed weekly-open minute from the instrument itself and returns the candidate bases it
implies. Measured on this broker (probe, `_ClkProbe`):

| feed | weeks | status | rule | anchor base | observed open (NY) |
|---|---|---|---|---|---|
| USDJPY (FX) | 71/71 | resolved | US | +120 | 00:00 |
| EURUSD (FX) | 71/71 | resolved | US | +120 | 00:00 |
| XAUUSD (metal) | 69/69 | resolved | US | +120 | 01:00 |
| USTEC (index) | 69/69 | resolved | US | +120 | 01:00 |
| US30 (index) | 69/69 | resolved | US | +120 | 01:00 |

So the 17:00 / 18:00 open distinction is observed, not assumed, and the resulting **base is the same
+120 in both families** — the open hour changes the weekly shape, not the clock.

### Q2 — European-hours feeds with no `ClkEvidenceSymbol`

GER40, UK100 and BTCUSD were requested from the tester on this installation and are **not served**, so the
European-hours case is *not measured* here — stated as a gap, not as a result. What the code does when a
feed does not fit New York-shaped evidence is refuse: `ClkInferRule` demands 85 % of series on one
constant with a margin (`CLK_MIN_MARGIN`) over the runner-up, and the adapter then logs `UNRESOLVED`
rather than adopting a guess. A European-hours feed therefore needs a qualifying live proof or
an explicitly reviewed `#define CLK_FORCE_RULE`/`CLK_FORCE_BASE_MINUTES` in the EA's source.

### Q3 — the tester's always-on weekly-close assumption

Audited. In the tester there is no live server-minus-UTC observation, so the adapter must anchor. It
anchors on the **instrument's own weekly close at 17:00 New York** and derives the base from it
(`ClkBaseFromCloseAnchor`). What changed in 1.4 is that the anchor is no longer trusted alone: whenever a
live or learned base exists it is cross-checked against the anchor's answer and the verdict is written to
the profile (`agree` / `DISAGREE` / `n/a`). The assumption is thus *auditable after the fact* — it is
still an assumption in the tester, and it is still not disableable from the UI, which is the price of
having no clock inputs at all.

### Q4 — "never wrongly resolved" under rolling windows and fold/gap streams

The property is now enforced in two layers rather than one:

- **Inference**: 8/8 profile-inference cases pass, including a deliberately ambiguous one that must
  *refuse*. `ClkInferRule` cannot resolve on a tie because it needs both 85 % coverage and a positive
  margin over the runner-up.
- **Conversion**: `server_roundtrip checks=173280 bad=0` over minute-by-minute stamps, plus
  `schedule_dated_timing hours=25560 bad=0` over the dated schedule. The NY fold is disambiguated by a
  lower-bound UTC hint, and a gap is reported (`ClkNyToUtc` sets its `conv` flag) rather than being
  silently pushed an hour.
- **Drift**: a learned profile older than 180 days is refused, so a stale sample cannot outvote a broker
  that has since changed its offset.

Mutation checks (deliberately corrupting one transition and re-running the suite) remain **not
implemented**; the refusal path is what stands between a bad sample and a wrong clock today.

## 10. TokyoCoil migrated — the last exception is gone

`3. TokyoCoil` no longer carries `TC_BROKER_CLOCK`, the broker-name switch or its three overloads per
conversion. The hand-rolled block was replaced in one bounded edit by shims over the standard primitives
(`ClkUtcToNy`, `ClkNyToUtc`, `ClkStampToUtc`, `ClkUtcToServerTime`), `ClkInit()` is called from
`ClockInitOnce()` and `ClkRefresh(ClkNowServer())` runs first on every tick. Its ledger is unchanged:
**520 deals, 30814.11 USD, IDENTICAL row for row** against the pre-migration baseline.

All twelve non-X9 EAs were then re-spliced to adapter 1.4 and re-run: **12/12 IDENTICAL**
(rbe 459, tokyo 520, obr 230, opendrive 516, nqp 236, sigma 648, flash 378, vwap 216, tt 0, vault 472,
openshock 134, fvg 378). X9 re-ran at 3926 deals, the same count as its 1.3 baseline.

## 11. European-hours indices and 24/7 crypto — measured, and adapter 1.5

Eric added DE40 / UK100 / BTCUSD to the terminal (server `ICMarketsSC-Demo`, 8293 symbols). Probe results:

| feed | weeks | own inference | own anchor base | verdict |
|---|---|---|---|---|
| DE40 | 68/68 | resolved (hits 131, margin 6) | **none** | cannot anchor: its Friday close is not 17:00 NY |
| UK100 | 63/63 | **refused** (95/126 = 75 % < 85 %) | none | early closes break a single-constant fit |
| BTCUSD | 0/0 | no evidence | none | 24/7 feed has **no weekly gap at all** |
| US30 / USTEC / XAUUSD / FX | 69–71 | resolved | +120 | fine |

So Q2's worry was right and broader than expected: three structurally different ways for a symbol to fail,
none of which a per-symbol anchor can ever fix.

**Adapter 1.5** therefore treats the *server* as the thing being proved, not the symbol:
`ClkAnchorBase()` tries the traded symbol first (byte-identical behaviour for every feed that resolves
today), then standard-hours reference series on the same server (`EURUSD`, `USDJPY`, `XAUUSD`, `USTEC`,
`US30`), then the dated schedule, then refuses. The source label becomes `ANCHORED-REF` and the log line
`CLK_REFERENCE <sym> proved the <server> clock` names the series — never silent. Still zero inputs.

**Verified**: 14 EAs spliced clean, 14/14 compile 0 errors 0 warnings, and the 12-EA parity batch is
**12/12 IDENTICAL** — the reference path cannot perturb anything that already resolves.

**Not verified yet**: inside a Strategy Tester run, cross-symbol `CopyRates` is not available on the first
call (the probe returned no history for every reference on a DE40 chart), so the reference rung depends on
the tester synchronising that history on a later retry. That is the next thing to test — a DE40 chart run
that greps `CLK_REFERENCE`, with the ladder given a retry budget instead of one shot.

## 12. One journal slot per machine (adapter 1.8)

The clock belongs to the server, so its announcement belongs to the server too. `ClkJournal()` claims a
Common\Files slot keyed by the server, the decision (`rule + base + source`) and the UTC day; the first EA
to resolve prints, every other EA on that server prints nothing for that decision. Measured:

| runs on USTEC, same decision | clock lines |
|---|---|
| SigmaBreakout (first) | **1** |
| VaultBreak (second) | **0** |
| SigmaBreakout (third) | **0** |
| after recording a *different* decision in the slot | **1** (and the slot updates) |

Journal content after four runs: `clock_journal_1635298256.txt -> US-DST +120m [LEARNED],2024.10.01`.

Deliberately outside the slot, because a refusal or a contradiction must never be hidden:
`CLK_GIVE_UP`, `CLK_PROFILE_CONFLICT`, `CLK_LEARNED_CONFLICT`, `CLK_PROFILE_OVERRIDDEN`,
`CLK_PROFILE_STALE`, `CLK_SKEW`, `CLK_MISMATCH`, `CLK_GAP`. Silence is only ever bought for a decision that
was already announced, and a change of decision always speaks again.

## 13. Adapter 1.9 - what changed after review, and what is still unproven

**Changed**

1. **Reference candidates by instrument class, not by broker name.** `ClkBuildEvidenceRefs()` walks the
   server's symbol list, keeps `SYMBOL_TRADE_CALC_MODE == SYMBOL_CALC_MODE_FOREX` (majors first, then any
   pair), caches up to six, and `ClkAnchorBase()` round-robins over them across resolution attempts. `USTEC`,
   `XAUUSD`, `US30` are gone from the code; `EURUSDm`, `EURUSD.r` and any renamed index resolve identically.
2. **Every EA announces its own clock in its own log**, once per process, outside the machine-wide journal
   slot: `CLK_EA <program> symbol=.. clock=.. source=.. server=..`. `tools/clk_verify.py` now fails an EA
   whose adapter block lacks the `CLK_EA` line (positive- and negative-tested).
3. **Bug in 1.8 fixed**: `clkIgnoreProfile` was checked by the registry rung but *not* the learned rung, so a
   stale learned profile could not be ignored at all.

**The profile writer, identified.** Every "LEARNED" resolution on this machine comes from a **live chart
EA**, not from the tester: `Profiles\Charts\Default\chart01.chr` carries
`path=Experts. Index Book\9. FVG_Duo\FVG_Duo.ex5`, and each terminal launch (which every `/config:` run
performs) starts it, printing
`CLK_ANCHOR_AUDIT live=+120m anchor=+120m verdict=agree` in the terminal log at 12:53. That is also the
second, independent confirmation of the audit: the live offset and the 17:00-NY anchor agree on
ICMarketsSC-Demo.

**Tester launches were broken by ini encoding.** Generated inis written as ASCII now make
`terminal64.exe /config:` exit `0xC46505BD` without running anything; the same content written as UTF-16LE
with a BOM runs normally (verified by three full GotobiFix runs, 2020.01.01-2026.11.01). All generated inis
in the scratch harness are UTF-16 now. A second trap: the expert path `4. Index Book. VaultBreak\...`
must be written with the escape doubled.

**Still unproven: `ANCHORED-REF` inside an EA's tester run.** DE40 cannot get there: its own weekly shape
gives no anchor (Friday close is not 17:00 NY), and in the tester the EA aborts in `OnInit` before the clock
resolves - `DE40: rates base receive error` then
`cannot load indicator 'Average True Range' (DE40) [4805]`, because `iATR(_Symbol,PERIOD_D1,..)` runs at init
and DE40's daily history is not cached in the agent (`CLK_PRIME sym=DE40 D1=120 M1=-1` once primed - M1 is
absent). The probe on the same symbol reads 68 weeks of M15 and every reference series at `base=+120`, so the
ladder's inputs are sound; the EA-level path needs the indicator handles created lazily (first tick) instead
of in `OnInit`. That is the next change, and it is a real robustness fix for any symbol whose history loads
late, not a test artefact.

## 14. GotobiFix full-period runs (2020.01.01 - 2026.11.01, M1, Model=1)

Run from the user's own parameter set (`Legs`, `Lots`, journal per pair) after the ini repair:

| pair | trades | final balance | journal |
|---|---|---|---|
| USDJPY | 952 | 41 498.11 | `gotobifix_UJ.tester.csv` |
| EURJPY | 946 | 44 351.70 | `gotobifix_EJ.tester.csv` |
| GBPJPY | 953 | 43 367.09 | `gotobifix_GJ.tester.csv` |

Exported to `Documents\Portfolio\Trades\MT5\MT5 GF {UJ,EJ,GJ} Trades.xlsx`, each with a `Trades` sheet
(the journal columns, filtered and frozen) and a `Summary` sheet (net, gross, commission, swap, PF, win rate,
pips). Balance minus the 10 000 deposit matches the `Summary` net exactly for all three.

## 15. The reference rung, proven on a live terminal (2026-11-22)

Scope, stated precisely: this proves **the ladder works** - `ClkAnchorBase()` resolved DE40, UK100 and BTCUSD
from EURUSD on live charts. It does **not** show an EA printing `CLK_EA ... source=ANCHORED-REF`, because the
probe is not an EA quoting its own clock decision. And since 1.9 the tester never touches a foreign symbol, so
on a machine with no live profile a DE40/UK100/BTCUSD **tester** run will give up rather than anchor. That is
the designed behaviour, not a gap to be closed by more probing. Measured on the user's ICMarketsSC-Demo terminal
with `_ClkProbe` attached to real charts; `ClkAnchorBase()` is the exact function `ClkResolve()` calls,
so this is the production path, not an emulation.

    CLK_REF cand=EURUSD weeks=85 status=1 hits=170 margin=10 base=120 openNY=17
    CLK_REF cand=XAUUSD weeks=83 status=1 hits=162 margin=10 base=120 openNY=18
    CLK_REF cand=USTEC weeks=84 status=1 hits=163 margin=10 base=120 openNY=18
    CLK_REF cand=US30  weeks=84 status=1 hits=163 margin=10 base=120 openNY=18
    CLK_ANCHOR sym=BTCUSD base=120 rule=1 openNY=17 reference=EURUSD
    CLK_ANCHOR sym=UK100  base=120 rule=1 openNY=17 reference=EURUSD
    CLK_ANCHOR sym=DE40   base=120 rule=1 openNY=17 reference=EURUSD

Reading it:

- **Agreement is not proof, and the earlier wording here was wrong.** EURUSD, XAUUSD, USTEC and US30 all
  report `base=120`, but every one of those figures is derived from the *same* assumption - the weekly close
  at 17:00 New York. A server offset that was one hour wrong would move all four identically. What the
  agreement establishes is that the series share one convention and that the ladder reads them consistently;
  it is not independent evidence of the offset. The only independent evidence on this machine is the live
  anchor audit (`CLK_ANCHOR_AUDIT ... verdict=agree`), and that covers one broker.
- **The three instruments that cannot anchor themselves, do anchor.** BTCUSD is 24/7 (`weeks=0/0`,
  `status=-1`); UK100 and DE40 fit their weekly shape confidently (`weeks=76/76`, `81/81`) but their session
  opens at 08:00 NY (`modeOpenNY=480`), which is not a supported close anchor. All three resolve to
  `base=120 rule=1` via EURUSD.
- **`openNY` is the feed's open hour in New York time.** The 17:00/18:00 in these lines are New York hours of
  the session open for each series; the 00:00/01:00 figures elsewhere are the Monday server time of the same
  opens. An earlier revision of this section called `openNY` a server hour; that was wrong and is withdrawn.
- **Late history is normal and handled.** `cand=USDJPY no history` appeared on all three charts at 20:04:32
  and the ladder moved to the next candidate; minutes earlier XAUUSD had read `no history` and then
  `weeks=83`. The round-robin with `clkRefPending` exists for exactly this, and a single missing series does
  not turn into a give-up.
- **Never in the tester.** `ClkAnchorBase()` returns immediately under `MQL_TESTER`: probing a foreign symbol
  there makes the agent answer `symbol EURUSD synchronization error` and the run dies with
  `unexpected end of testing`. The rung is a live mechanism by design; a tester run proves its clock from the
  traded feed, a learned live profile or a reviewed source pin. No external registry is read.

## 16. Corrections owed after review

- **`ANCHORED-REF` in an EA's own log is still unproven.** The probe demonstrated the ladder; an EA quoting
  `source=ANCHORED-REF` has not been observed. Observing it needs a live EA on a symbol whose shape cannot
  anchor, which trades - so it is a deliberate acceptance decision, not a test to run casually.
- **GotobiFix PDF reconciliation is weaker than first reported.** Matching the published net by subtracting
  $7/lot from gross is arithmetic on a mismatched cost basis: the legs are 34% and 43% high and profit factor
  is 2.19 against a published 1.64. Only a real-ticks, raw-spread run answers that question. The earlier
  "not a strategy divergence" conclusion is withdrawn.
- **TokyoCoil news gate, defined.** "Closed" means news-dependent entries are suppressed for the run (the C1
  sleeve deletes its pendings and the news-gated branches do not fire); the EA still starts, manages and exits
  open trades normally. Switching a production EA from "refuses to start" to "runs with the gate closed" is a
  behaviour change and needs parity runs with and without the fixture, plus explicit sign-off.
- **Still owed**: MQL5 ports of the property/mutation suites, a conformance case per adapter rung that fails
  when the rung is removed, a test pinning the journal slot's duplicate-line behaviour, and the capture guard
  that aborts when the agent log's `ran=` expert is not the one requested.
