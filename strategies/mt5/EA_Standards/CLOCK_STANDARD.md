# CLOCK STANDARD v1.6 - broker clock for every EA (read fully before touching any EA's time logic)

v1.6 / core 1.3 / adapter 1.14 adds the 24/5 CFD close shape to the ANCHORED rung: a weekly
close at Friday 16:00 NY with a weekly open at Sunday 18:00 NY (last M15 bar 15:45) is accepted
only when both constants agree on one base. It resolves European index CFDs (DE40 and peers) on
feeds that trade roughly 01:00-23:00 server and therefore cannot fit the FX-week close anchor.
The result stays labelled ANCHORED and a learned live profile outranks it.

v1.5 / adapter 1.13 removes the external broker registry. Only automatically recorded live proofs
and terminal evidence remain; there is no operator-maintained clock CSV dependency.

v1.4 removes the five clock inputs. **The clock configures itself.** There is no `ClockMode`, no
`ManualDstRule`, no `ManualBaseMinutes`, no `TesterClockAnchor`, no `ClockEvidenceSymbol` in any EA:
nothing for an operator to set in the tester, on a chart, or in a `.set` file. Idempotence is the
whole point - the same bar must produce the same UTC on any machine, in any year, under any broker
DST rule, and after any restart, without a human deciding what time it is. The resolution ladder
still exists internally, and one live/demo run records a broker proof, but that
is DATA the terminal learns, not a toggle. An integrator who must pin a clock in an EA's source uses
`#define CLK_FORCE_RULE` / `#define CLK_FORCE_BASE_MINUTES` - a dated code decision, reviewed like code.
`tools/clk_verify.py` now fails an EA that exposes any clock input.

v1.2 added the **dated schedule** (`SEGMENTED`): a broker that changed its UTC base mid-sample is
modelled as a list of dated segments instead of being forced into one (rule, base). It also adds
the open-hour anchor and the stale-learned-profile refusal, and replaces the C++ mock evidence with
an MQL5 conformance suite that runs in the Strategy Tester (`tests/mql5/`). The two code blocks are
`CLK-CORE 1.3` / `CLK-ADAPTER 1.14`; older adapter copies need re-splicing for the current policy.

You are an agent working on MT5 EAs. This document is the **only** allowed way an EA converts between broker server time,
UTC, and any named zone (New York, Tokyo, ...). It replaces every per-EA clock engine. Follow it exactly. Do not improvise a
clock, do not "adapt" the standard blocks, do not copy time logic from any other EA.

Companion files (same folder as this document; if any is missing, STOP and tell the user, do not recreate them):

| File | Role |
|---|---|
| `CLK_CORE.mqh` | Canonical PURE block (dates, DST, server<->UTC, New York helpers, weekly open/close evidence). Goes into the EA's `StrategyEngine.mqh` |
| `CLK_ADAPTER.mqh` | Canonical TERMINAL block (resolution ladder, live checks, files). Goes into the EA's `ExecutionRuntime.mqh` |
| `tools/clk_splice.py` | Inserts/refreshes the two blocks byte-for-byte |
| `tools/clk_verify.py` | Proves the EA carries the blocks unmodified and no legacy clock remains |
| `tools/ea_lint.py`, `EA_HYGIENE.md` | Naming hygiene (see that document; the standard blocks themselves are neutral by design) |
| `tests/` | Property tests of the blocks against IANA tzdata and a mock terminal |

## 1. Non-negotiable rules
1. **UTC is the only internal time domain.** Convert server time to UTC once, at the boundary (tick time, bar/position/deal stamps). Schedule, compare and decide in UTC. Convert back to server time only to draw chart objects or set order expirations.
2. **Never compute an offset yourself.** No `TimeGMT()-TimeCurrent()` arithmetic, no `3600*7`, no own DST table, no `TimeDaylightSavings`, no `TimeToStruct` hour shifting for zones. Only the API in section 4.
3. **The two blocks are verbatim.** Everything between `// ===== CLK-CORE 1.2 BEGIN` / `END` and `CLK-ADAPTER 1.13 BEGIN` / `END` is owned by the standard. Never edit inside, never rename inside. Change the standard only in this folder, bump its version, re-run the tests, then re-splice every EA.
4. **`Clk`/`CLK_` is the standard's reserved namespace.** The EA's own code uses the EA's own prefix, never `Clk`. No broker or EA name appears anywhere in code, comments, inputs or user-facing text. Broker proof is recorded automatically by a qualifying live run.
5. **No silent defaults.** If the clock cannot be proven, there are no entries and a precise note says why. There is no fallback offset.
6. **Fail safe on genuine conflict only.** `ClkOK()==false` means the model contradicts reality: flatten owned risk and stop entries. DST changes themselves never halt trading.

## 2. The model
`server = UTC + baseMin*60 + dst(rule, utc)`
- `baseMin`: server-minus-UTC in standard (non-DST) time, minutes, multiple of 15, in [-720, +840].
- `rule`: `CLK_RULE_NONE` (fixed), `CLK_RULE_US` (server follows US DST), `CLK_RULE_EU` (server follows EU DST).
- US DST: 2nd Sun Mar 07:00 UTC to 1st Sun Nov 06:00 UTC. EU DST: last Sun Mar 01:00 UTC to last Sun Oct 01:00 UTC. Valid 2007 onward.
- Examples: server = NY close +7 -> (US, 120). Fixed UTC+3 server -> (NONE, 180). EET-style -> (EU, 120).

### Dated schedule (a broker that changed offset, `SEGMENTED`)
One (rule, base) cannot describe a server whose base moved (for example +120 -> +180 in 2024). A
schedule is an ordered list of segments, each `{fromUtc, rule, base}`, valid until the next:
- **Every segment is proven by the same weekly-constant test** as a single clock: inside a segment the
weekly open stamp and the weekly close stamp are each constant modulo DST. A boundary is a week
where both constants step by a multiple of 15 minutes.
- **Only the absolute base rests on an assumption** (the labelled open-hour anchor). The rule and
every change are evidence; the absolute offset is `ANCHORED`, as for one clock. There is no second, forced
open-hour assumption: the weekly OPEN constant is used only to corroborate the close anchor.
- `CLK_SEG_MAX 64` segments, `CLK_SEG_MIN_WEEKS 8` weeks per segment; a shorter sample proves nothing.
- In the tester a schedule freezes once proven. Live evidence contradicting the current segment is a
genuine conflict (`CLK_MISMATCH`), not a re-segmentation.
- Measured cost of *not* doing this: a single-base model mis-times 17 544 of 35 064 hours on a
+120->+180 broker; the dated schedule mis-times 0 of the 25 560 hours after its proven boundary.

### Folds and gaps (never a halt)
- **Fold** (clock falls back; a server wall time occurs twice): `ClkServerToUtc` takes `lowerBoundUtc`, a known lower bound of the true instant, and returns the smallest candidate >= bound. The adapter supplies the bound: tester = previous resolved UTC; live = PC clock minus 2 minutes. With no bound the first occurrence is returned. Exact whenever consecutive ticks are < 60 minutes apart (tested over every transition 2008-2033), and in live always via the PC clock.
- **Gap** (clock jumps forward; a wall time never occurs): read with the pre-transition offset, which shifts it forward; flagged `CLK_CONV_GAP` and logged `CLK_GAP`. Real server stamps never fall in a gap.
- `ClkStampToUtc` (past stamps) has no bound: a stamp inside a fold hour returns the first occurrence. Documented, deterministic.

### Resolution ladder (first hit wins; always labelled; frozen once resolved)
1. `COMPILED` - the EA's source defines `CLK_FORCE_RULE` (+ `CLK_FORCE_BASE_MINUTES`). Authoritative, and the only way to pin a clock: an explicit, reviewed code decision, never a setting.
2. tester: `LEARNED` - `clock_profile_<hash>.txt` written automatically by any standard EA running live/demo on the same server (shared by all EAs on the machine).
3. live: `LIVE` - rule proven from weekly open AND close history on M15 bars (>=40 weeks, >=85% of observations on one constant per series, winner beats runner-up by >=3 observations), base from `TimeTradeServer()-TimeGMT()` rounded to 15 minutes (rejected if the PC clock is >5 min off the grid) and cross-checked against the weekly-open anchor (catches a wrong PC timezone). Thin history -> `LIVE_PROVISIONAL`: all rules that fit the live offset are kept; the offset narrows them every pass (`CLK_NARROWED`); there is no pause.
4. tester: `ANCHORED` - the rule is proven from history, and the base is read from the weekly-CLOSE constant under one of two labelled feed shapes, accepted only when the open constant independently agrees:
   - **FX/US week**: close 17:00 NY, open 17:00 or 18:00 NY (shapes open=close and open=close+1h).
   - **24/5 CFD index**: close 16:00 NY (last M15 bar 15:45), open 18:00 NY. This is the shape of a feed that trades roughly 01:00-23:00 server and opens Sunday 18:00 NY (DE40 on IC Markets, and peers).
   Otherwise `CLK_GIVE_UP`. This is a labelled assumption (`CLK_ASSUMPTION` in the log, `ANCHORED` in panel and journal); a reviewed source pin or learned live proof outranks it. Residual: a feed whose close hour differs from the labelled shape is read as a server shifted by that difference, so the log states the close hour actually used. An incompatible feed needs a qualifying live proof; no external registry is read.
5. otherwise unresolved. In the tester a deterministic failure (history inconsistent with the anchor) sets `ClkGaveUp()`; the EA must end the run with `ExpertRemove()` and one clear message instead of idling through the whole test. Merely short history is not a failure: the EA waits.

### Learned-profile staleness
A `clock_profile_<hash>.txt` older than **180 days** is refused (`LEARNED_STALE`) and the ladder
continues. A broker policy change is discovered by refusing a stale claim first, not by trading on
it and reconciling afterwards.

### Live cross-check, every pass
- Consistent with a candidate -> OK (narrow candidates if needed).
- Off by exactly +-1h within 12h of the rule's DST change (the broker switched at a different instant than the rule) -> **transition skew**: `ClkEntryOK()=false`, `ClkOK()` stays true (nothing is flattened), clears itself when the offset matches again.
- Anything else -> **genuine conflict**: `ClkOK()=false`. `LIVE`/provisional re-derive; `COMPILED` stays pinned (the code's explicit statement is wrong or the broker changed).

## 3. What "never think about it" means for the user
- Live: nothing to configure. Unknown broker resolves itself from its own history.
- Tester, known broker: nothing to configure (a prior live/demo run recorded a qualifying profile).
- Tester, a broker never seen live: the tester cannot observe the offset, so it uses the labelled
  `ANCHORED` rung. A live/demo run with trading disabled can record an independent proof; an
  incompatible feed remains unresolved. No registry line is required or consulted.

## 4. API (the only surface an EA may use)
Core (pure): `ClkUtcToServer(utc,rule,base)`, `ClkServerToUtc(server,rule,base,lowerBoundUtc,&conv)`, `ClkUtcToNy(utc)`, `ClkNyToUtc(nyWall,&conv)`, `ClkNyYmd(utc)`, `ClkNyMinute(utc)`, `ClkNyYmdToUtc(ymd,minuteOfDay,&conv)`, `ClkDaysFromCivil/ClkCivilFromDays/ClkDayOfWeek/ClkDow/ClkDaysInMonth/ClkNthWeekday/ClkUtcAt`, `ClkNyUtcOffset`, `ClkEuUtcOffset`, `ClkDstDelta`.

Schedule (v1.2, pure):

| Call | Contract |
|---|---|
| `int ClkBaseFromOpenAnchor(openWeeks[], closeWeeks[], openNyHour, baseMinutes, &dstRule)` | Derives `(rule, base)` from the open-hour anchor rather than the close; used when only the open constant is trustworthy |
| `int ClkSegIndex(datetime utc)` / `int ClkSegCount()` | Segment lookup by UTC, and how many are proven |
| `datetime ClkUtcToServerSeg(datetime utc)` / `datetime ClkServerToUtcSeg(datetime server, datetime lowerBoundUtc, int &conv)` | Segment-aware conversions; identical to the single-clock calls while inside one segment |
| `bool ClkFitRange(datetime fromUtc, datetime toUtc, int &rule, int &base)` | Fits one (rule, base) to a range; false when the range needs a boundary |
| `int ClkSchedRange(datetime fromUtc, datetime toUtc, ...)` | Recursive split (depth 3): prove a range or decompose it into dated segments |
| `int ClkScheduleFromEvidence(datetime &from[], int &rule[], int &base[])` | Full schedule from the weekly arrays |
Adapter (terminal), call these from the EA:

| Call | Contract |
|---|---|
| `int ClkInit()` | In `OnInit`, before anything uses the clock. Returns `INIT_PARAMETERS_INCORRECT` only when a source-pinned clock (`CLK_FORCE_*`) is malformed |
| `datetime ClkNowServer()` | Current server time (tester `TimeCurrent`, live `TimeTradeServer`). Always pass this, never a stale tick time, to `ClkNowUtc` |
| `void ClkRefresh(datetime nowSrv)` | First call of every tick/timer pass. Resolves, cross-checks, sets flags |
| `datetime ClkNowUtc(datetime nowSrv)` | Current UTC; 0 only while unresolved |
| `datetime ClkStampToUtc(datetime s)` | UTC of a past server stamp (position open time, bar, deal) |
| `datetime ClkUtcToServerTime(datetime utc)` | Server wall time of a UTC instant (chart objects, expirations only) |
| `bool ClkOK()` | Mapping trustworthy. False = flatten owned risk, no entries |
| `bool ClkEntryOK()` | New signals allowed (`ClkOK` and not in a skew wait) |
| `bool ClkGaveUp()` | Tester only: the clock can never resolve. The EA ends the run (see snippet) |
| `void ClkSetSegments(...)` | Installs the proven dated schedule (adapter, from the evidence path) |
| `bool ClkTrySchedule()` | Attempts the segmented fit; false keeps the single-clock result |
| `int ClkEvidence(datetime &openWeeks[], datetime &closeWeeks[])` | The weekly stamps that were used, so a caller can log or inspect what was proved |
| `string ClkText()/ClkNote()/ClkSource()`, `int ClkRule()/ClkBase()` | Panel and journal fields |

Shell inputs: **none.** The adapter reads no input. The five names that used to be inputs
(`ClockMode`, `ManualDstRule`, `ManualBaseMinutes`, `TesterClockAnchor`, `ClockEvidenceSymbol`) are
gone from every EA and must never come back; `tools/clk_verify.py` fails an EA that re-introduces one.

`StrategyEngine.mqh` carries `CLK-CORE` and must be included before any code that uses the clock; `ExecutionRuntime.mqh` carries `CLK-ADAPTER` and must come after `CLK-CORE` (the adapter calls the core). No input ordering constraints remain.

## 5. Build a NEW EA on the standard
1. Create the EA folder with the four-file layout. In `StrategyEngine.mqh` put a line `// CLK-CORE-SLOT` where the core belongs (after the header comment, before any strategy code). In `ExecutionRuntime.mqh` put `// CLK-ADAPTER-SLOT` after its `#include "StrategyEngine.mqh"`.
2. `python tools/clk_splice.py <ea_dir>` (inserts both blocks verbatim).
3. Add no inputs. In `OnInit` call `ClkInit()` (and abort on non-success). On every tick and timer pass:
```
datetime nowS   = ClkNowServer();
ClkRefresh(nowS);
datetime nowUtc = ClkNowUtc(nowS);        // 0 while unresolved
if(!ClkOK()) { /* flatten owned risk; manage nothing else; return */ }
// manage open positions with nowUtc; only look for entries if ClkEntryOK() && nowUtc>0
```
Fail fast (tester): in `OnInit` after `ClkRefresh(ClkNowServer())` return `INIT_FAILED` if `ClkGaveUp()`, and after each pass in `OnTick`/`OnTimer`:
```
if(ClkGaveUp()) { Print("<EA tag> STOPPED: broker clock unresolved: ",ClkNote()); ExpertRemove(); return; }
```
4. Express every session in UTC. New York session: `int c; datetime start=ClkNyYmdToUtc(ClkNyYmd(nowUtc),570,c);` (09:30 NY today). Fixed-zone session (e.g. Tokyo, no DST): add the constant offset in the EA's own pure code. Never add your own DST.
5. Exit deadlines: compute in UTC from the position's open time: `datetime openUtc=ClkStampToUtc((datetime)PositionGetInteger(POSITION_TIME));` then compare with `nowUtc`. Recompute every pass; never cache a server-time deadline.
6. Chart objects: `ObjectCreate(..., ClkUtcToServerTime(utcInstant), price)`.
7. Journals/panels print `ClkText()` so every record states how the clock was resolved.
8. Run section 8 verification.

## 6. Migrate an EXISTING EA to the standard (remove the old clock engine entirely)
Goal: strategy behaviour unchanged, clock engine replaced, no legacy names left. Work on a copy; keep the original until section 8 passes.
1. **Inventory every time touchpoint.** `python tools/clk_verify.py <ea_dir>` lists legacy patterns (FAIL) and suspects (SUSPECT). Also read the code for anything it cannot see: custom offset inputs, DST flags, broker-name checks, hard-coded hours that are really "NY 09:30" etc. Write the list of *intents* first ("range starts 09:30 New York", "flatten 16:45 NY", "close at 03:30 server", ...).
2. **Classify each intent** as: (a) a named-zone session -> UTC instant via `ClkNyYmdToUtc` (or a fixed-zone constant); (b) a "now" decision -> compare `nowUtc`; (c) a stamp conversion -> `ClkStampToUtc`; (d) a drawing/expiration -> `ClkUtcToServerTime`.
3. **Delete the old engine**: its functions, globals, static caches, offset/DST/auto-detect inputs, broker-name tables and weekly-anchor heuristics. Legacy patterns to hunt (extend as you meet variants): `ServerToNY`, `NYLocalToServer`, `ServerNYOffsetSec`, `NYUTCOffsetSec`, `TesterWeekAnchor*`, `*_TESTER_DEFAULT_SERVER_UTC`, `Tc*Clock/Server/NY/UTC/Broker*`, `TC_*` profile enums, `FixedBrokerUTCMinutes`, `BrokerClock`, `*Offset*Hours*`, `UseDST`, `IsDST*`, `*DstStart*`, `TimeGMT()` arithmetic, `TimeDaylightSavings()`, any `3600*N` applied to a time function.
4. **Splice the standard** (section 5 steps 1-3) and rewrite each touchpoint by its class. Keep the strategy's own decisions, ordering and thresholds untouched.
5. **Inputs**: remove the old clock inputs and add none (the standard has no inputs). Presets (`.set`): delete the removed keys; add nothing. Do not touch non-clock inputs.
6. **Hygiene**: old clock code usually drags EA/broker names with it (comments, log tags, strings). Run `ea_lint.py` and fix per `EA_HYGIENE.md`.
7. **Acceptance** (section 8). Behaviour parity: on a broker the old engine handled correctly, with the clock resolved to that broker's offset (learned live profile or live run), a Strategy Tester run over the same data and settings must produce an identical trade list (same entry and exit times, prices, volumes). Differences are allowed only where the old engine was wrong; list each with the reason.

## 7. Diagnostics (log tags)
| Tag | Meaning | Action |
|---|---|---|
| `CLK_RESOLVED` | Live proof succeeded; profile file written | none |
| `CLK_NARROWED` | Live offset removed candidate clocks | none |
| `CLK_SKEW` | Broker DST switch differs from the rule's instant; entries paused for hours at most | self-clearing; investigate recurring broker-policy discrepancies |
| `CLK_MISMATCH` | Live offset contradicts every candidate; owned risk flattened | check PC clock, broker policy and any reviewed CLK_FORCE_RULE source pin |
| `LEARNED_CONFLICT` | Learned profile disagrees with history | invalidate the learned proof and re-prove the server |
| `CLK_GAP` | A server stamp inside a nonexistent hour was read | investigate the data source; trading is not halted |
| `CLK_ASSUMPTION` | Tester resolved via the weekly open/close anchor (or an explicit OPEN17/18 assumption) | confirm with a live/demo profile when convenient |
| `CLK_GIVE_UP` | Tester cannot resolve the clock; run ended | section 3: a qualifying live proof on that server |
| note `waiting for weekly history...` | Too little history yet to prove the DST rule | none; resolves as history accrues |

## 8. Acceptance checklist (an EA is "on the standard" only when all hold)
```
python tools/clk_verify.py <ea_dir>        # RESULT: PASS (blocks identical, legacy clock gone); review every SUSPECT line
python tools/ea_lint.py   <ea_dir>         # SUMMARY: CLEAN (or each finding justified in ea_identity.txt allow=)
python tests/mql5/run_conformance.py       # FAILURES: 0 (the standard itself, not the EA)
```
- Compile in MetaEditor and read the log: zero errors; every warning explained. As of v1.2 the standard blocks are compiled and executed by MetaEditor/Strategy Tester in this environment, so a compile is a gate, not an experiment.
- Strategy Tester on a known broker: `CLK_*`/init log line shows `ClkText()` with the expected source; trade list parity per section 6.7.
- One demo run on a live chart: confirm `CLK_RESOLVED` and that `clock_profile_<hash>.txt` exists in Common\Files.
- The final report lists: files changed, legacy items removed, intents rewritten, verification outputs, parity result, remaining risks.

## 9. Known limits (state them, do not hide them)
- Tester + never-seen broker: the offset rests on the labelled close assumption (Friday 17:00 NY) unless a learned live proof or reviewed source pin exists. Feeds shaped open=close or open=close+1h are accepted; others make the EA give up.
- Evidence uses M15 bars (about 83 weeks looked back). Rule inference needs history that follows the global FX week (FX pairs, metals, US-hours indices). Other symbols fail the quality gates and fall back to provisional (live) or give up (tester). A qualifying live run can record a same-server proof; no external clock CSV is consulted.
- Fold stamps older than the current tick resolve to the first occurrence; in tester, consecutive ticks >60 min apart across a fold hour can mis-resolve (live is unaffected).
- Provisional clocks resolve past stamps with the primary candidate (differences only matter across a DST change that happened while still provisional).
- DST rules are 2007+ US/EU only. A broker with any other rule fails the cross-check loudly (`CLK_MISMATCH`), it does not silently mis-time.

## 10. Verification evidence for v1.2 (`tests/mql5/`, run by `python tests/mql5/run_conformance.py`)
Executable, in the Strategy Tester on this machine. The harness embeds its own IANA transition table,
so it needs no network and no files at runtime. Latest run: `FAILURES: 0`.

- **IANA transitions**: all 60 New York transitions 2006-10-29 .. 2035-11-04 exact. The oracle is
  generated from Python `zoneinfo` into `tests/clock_oracle/ny_transitions.json`.
- **Server round-trip**: 173 280 hourly checks (8 bases x 2 rules x 1983 days) `bad=0`; fold hours
  resolve with the lower bound and re-convert exactly.
- **Inference**: 8/8 synthetic brokers (US/EU/fixed, -300..+330 incl. half-hour, open 17 or 18 NY)
  resolved to the correct rule and base.
- **Legacy heuristic audit**: the "Mar 8 .. Nov 6" approximation is wrong for **4 253 hours** over
  2007-2035 (worst 2010: 157 h). This is why per-EA clock engines are deprecated.
- **Dated schedule**: 2 segments, 104 weeks covered, boundary proven at `2024.01.07 22:00`, timing
  `bad=0` over 25 560 hours; a single base over the same data mis-times 17 544 of 35 064 hours.
- **Reference EA**: GotobiFix spliced to 1.2, `clk_verify.py` PASS (blocks byte-identical), compiles
  with `Result: 0 errors` plus one known warning.
- **Python twin** (`Python/engine/clock.py`): same rules, agrees with IANA over 254 208 hours
  (`bad=0`); `infer_clock` proves the rule and a mid-sample change from weekly stamps alone.

### Historical: v1.1 evidence (C++ mock, never compiled by MetaEditor)
Kept for the record only; superseded by the runs above and not re-asserted here.
- DST functions vs IANA tzdata: every hour 2007-2035, 0 mismatches.
- Fold/gap: all 832 transitions 2008-2033 across 8 bases x 2 rules, 300k minute-by-minute ticks, 0 mis-resolved; 24,960 gap minutes all flagged and shifted +1h; fixed rule exact; New York helpers 911,712 instants, 0 bad.
- Inference on 8 synthetic brokers (US/EU/fixed, -300..+330 incl. half-hour, open 17 or 18 NY, holiday late opens), 8,160 rolling windows: 0 wrongly resolved; every 52-week window (the realistic tester start) resolved; weekly-close anchor exact in all 6,418 resolved windows, including a +330 server; live derivation idempotent over 1,632 derivations; refusal and residual cases of the anchor demonstrated and documented.
- Adapter: 27 scenario groups (ladder, registry, learned file, anchored/assumed/off/short-history tester cases, provisional narrowing, skew, genuine conflict, PC-timezone guard, fold/gap in tester and live, both rules); deliberate mutations of fold, skew, gap, anchor-consistency, anchor geometry and anchor-OFF logic are all caught.
- Reference EA (GotobiFix): 28 execution scenarios incl. tester/live parity and fail-fast.
- All of the above run against a C++ mock of the MT5 API and synthetic feeds, never real broker data and never MetaEditor. The first real tester run on a known broker is part of acceptance: its log must show the expected `ClkText()`.

## 11. Prompt to give an agent for a migration
> Read `CLOCK_STANDARD.md` and `EA_HYGIENE.md` fully. Migrate the EA in `<path>` to the Clock Standard exactly as section 6 describes: delete its old clock engine, splice the standard blocks with `tools/clk_splice.py`, rewrite every time touchpoint by intent, update inputs and presets, then clean all foreign EA/broker names per `EA_HYGIENE.md`. Do not change strategy logic. Work on a copy. Finish with the section 8 checklist and report the results, including anything you could not verify.

## One clock journal slot per machine

Seven EAs on one terminal must not print seven copies of the same clock decision, so the clock has exactly
one journal slot. Resolution is announced by the **first** EA that reaches it and by no other:

- The slot is a Common\Files entry keyed by the server **and** the decision itself (rule + base + source)
  and the UTC day: `clock_journal_<hash>.txt`, one line, `US-DST +120m [LEARNED],2024.10.01`.
- Another EA on the same server, same decision, same day: **silent**. Nothing is printed, nothing is
  repeated — the decision is already in the journal.
- A **different** decision (a broker that changed its clock, a different source, a new day): speaks again.
  Silence is never able to hide a change.
- **Failures are never silenced.** `CLK_GIVE_UP`, `CLK_LEARNED_CONFLICT`, `CLK_PROFILE_STALE`,
  `CLK_SKEW`, `CLK_MISMATCH` and `CLK_GAP` bypass the slot
  and print from every EA that sees them. Silence is only ever bought for a decision already announced.

What the journal therefore contains: one line per server per decision per day, plus every genuine problem.
EA-specific start-up lines (`NBM_INIT`, `TC_INIT_CHECK`, …) are the EA's own voice and are not affected.

## Every EA states its own clock

The machine-wide journal slot keeps the log quiet, so each EA also prints **one** line of its own on first
resolution, outside the slot:

    CLK_EA <program> symbol=<symbol> clock=<rule base source> source=<rung> server=<server> adapter=<version>

`tools/clk_verify.py` fails any EA whose copy of the adapter lacks that line, so an EA's own log can always
answer "which clock did this run use?" without depending on another EA having spoken first.

Live references are drawn only from **already-open charts**, not either symbol catalogue or the visible
Market Watch list. The chart's own history is checked first. Known 24/7 crypto feeds are excluded, and
being open is only eligibility: history must still pass the rule and live/open-anchor checks. No
reference is selected or claimed by the adapter. Closing a reference chart invalidates its eligibility
before the next history request. Up to six distinct open-chart fallback symbols are checked.

## Verification suites

Two executable suites live in `tests/mql5/`. Both run in the Strategy Tester on any symbol, need no network and
no Python at run time, and refuse to start while a MetaTrader instance is running (two instances race on
`config\accounts.dat`).

| suite | runner | what it proves |
|---|---|---|
| `ClkConformance.mq5` | `run_conformance.py` | the DST oracle: every New York transition 2006-2036, server/UTC round trips, dated-schedule timing |
| `ClkProperty.mq5` | `run_property.py` | the claims that used to be prose only: `roundtrip` (identity for every rule/base pair across a DST edge), `fold_prefix` (a longer history never contradicts a confident shorter one), `mutation_wrong_rule` / `mutation_wrong_base` / `mutation_transition` (a corrupted stream is never confirmed as the truth), `journal_slot` (one decision speaks once per server per UTC day; a repeat is silent) |

`run_property.py` also builds a second variant with `CLK_TEST_IGNORE_PROFILE` and requires the resolved source to
**change**. That is the load-bearing test for the profile rung: delete the rung and both variants answer the
same way, so the run fails. The other rungs (COMPILED, LEARNED, LIVE, ANCHORED, SEGMENTED, refuse) have no such
switch yet, so their coverage remains indirect - stated here rather than implied.

Every capture harness must also abort when the agent log's `test Experts\<path> ... thread finished` line does
not name the expert the ini asked for. A doubled-backslash `Expert=` path does not resolve, and MetaTrader then
silently reruns the previously configured expert: on 2026-11-22 a "VaultBreak" run executed Gold X9 on USTEC and
produced 9417 deals.

### Journal slot contract (measured, not assumed)

`ClkJournalClaim(decision)` keeps exactly **one line per server per UTC day**: the last decision announced.
A repeat of the same decision returns false and leaves the file untouched; a different decision overwrites the
line and returns true. Verified by `CASE journal_slot` in `ClkProperty.mq5`, which plants three claims
(A, A, B) and requires `claims=1/0/1` with exactly one line ending in `B`.

### Suite status, 2026-11-23

`run_property.py` -> `TOTAL FAILURES: 0`, both variants:

    CASE roundtrip              PASS checks=239568 bad=0
    CASE fold_prefix            PASS n=40 st=1 rule=1 base=120
    CASE mutation_wrong_rule    PASS st=1 rule=2 base=120
    CASE mutation_wrong_base    PASS st=1 rule=1 base=-999999
    CASE mutation_uniform_shift PASS st=1 rule=1 base=-999999
    CASE mutation_edges_robust  PASS st=1 rule=1 base=120
    CASE journal_slot           PASS claims=1/0/1 lines=1 last=PROP-B,2024.01.02
    sources {'DEFAULT': 'LEARNED', 'IGNORE_PROFILE': 'ANCHORED'}
    RUNG CASE PASS: the profile rung is load-bearing

Three of those cases failed on first run and all three were **test defects**, not engine defects: the roundtrip
case demanded identity inside a fall-back overlap where two UTC instants share one wall clock; the mutation
case shifted only the transition weeks, leaving 118 of 120 weeks clean, so the engine was right to stay
confident; and the journal case asserted two lines when the contract keeps one.

## Live reference and shared-proof policy (adapter 1.12)

After the existing COMPILED handling, own-series LIVE evidence retains priority. If the
own history cannot prove the rule, the live adapter first checks a verified same-server profile,
then the open-chart reference candidates. The tester remains own-symbol-only; its learned
profile and anchor handling are unchanged.

- **SHARED-LIVE:** the existing `clock_profile_<server hash>.txt` holds a proof from another instance.
  Live reuse requires an exact server match, source LIVE or LIVE-REF, canonical numeric fields,
  timestamp not in the future and at most 24 h old, valid rule/base/grid, complete open/close week
  counts, the standard 85 % hit and 3-observation margin thresholds, and agreement with the current
  measured server-minus-UTC offset. Provisional results, consumer snapshots and malformed/old
  profiles are not proof. Readers never refresh the proof's timestamp.
- **LIVE-REF:** an open-chart series passes the same inference and live/open-17-or-18-NY guard
  as own-series LIVE. Its base is measured live, not guessed from an index's trading schedule.
  Only newly proven history is published for another instance or a later tester run.
- A shared live profile appends completed-close count as field 10 to the existing nine fields:
  `server,rule,base,source,utc,openWeeks,hits,margin,anchorAudit,closeWeeks`.
  Legacy nine-field profiles remain tester-readable, but are not accepted for live sharing.
  No operator edits or extra inputs are required; a qualifying live run writes the new record.
- With no qualifying proof, retain LIVE_PROVISIONAL and its measured current offset. Several
  provisional instances do not collectively establish a DST rule.
- The optional 12 h negative memo uses version/server/time/exact sorted loaded-candidate identity.
  A changed candidate set invalidates it; expiry permits failed series to be rechecked. Old,
  catalogue-wide timestamp-only memos are ignored. Missing/unwritable cache never supplies a clock.
- Successful reference release/cleanup, per-symbol non-proof and exhaustion bookkeeping are silent.
  Keep CLK_EA, genuine clock/execution failures and a concise unproven-clock note. A provisional
  instance that later receives proof announces CLK_CONFIRMED through the existing journal slot.
  Legacy clock-owned selections can be cleaned up, but never removed from an open chart; failed
  cleanup retains its claim and reports CLK_REF_CLEANUP_FAILED.

`python tests/test_live_refs.py` executes extracted policy functions with isolated terminal
boundaries. It is code-path evidence, not native broker/VPS acceptance. `--mutation` can inject
provisional/server/visibility/priority/expiry defects in memory; each must fail the suite.
MetaEditor compilation and VPS startup/restart logs remain separate verification gates.

### Why the selected-symbol fallback was removed in 1.12

`SymbolsTotal(true)` / `SymbolName(i,true)` enumerate SYMBOL_SELECT, not just SYMBOL_VISIBLE.
MetaTrader may internally select invisible cross-rates for margin/profit conversion. They do not
represent symbols the user loaded or chose to display. Adapter 1.11 incorrectly admitted them as
references; its fixture model also lacked a separate visibility flag.

Adapter 1.12 does not enumerate Market Watch for clock evidence at all. Only actual open chart
symbols can become references, and that membership is checked again before CopyTime. Merely
selected symbols, visible Watch-only symbols, and closed-but-still-selected symbols are rejected.
The same-server proof reader, profile format, tester math and tester resolution ladder are unchanged.
The terminal can still maintain its own internal conversion symbols; the clock does not probe them.

Reference: https://www.mql5.com/en/book/automation/symbols/symbols_state


