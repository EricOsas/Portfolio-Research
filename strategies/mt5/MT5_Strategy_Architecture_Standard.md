# MetaTrader 5 Strategy Architecture Standard

Author: Osamwonyi Eric (@You_FoundEric)  
Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)

## CFD data audit — 2026-11-20

USTEC is ICMarkets OTC index CFD, not CME NQ. CopyRates M1 bars are broker-server OPEN stamps;
OHLC is bid-based, `volume` originates from tick_volume (quote/tick count), not exchange contract volume.
Two exports agreeing on OHLCV is same-broker consistency, not independent exchange validation.
Original histories stay separate from normalized research CSVs. Broker symbol tick/point value, spread,
fees, trade-hours/holidays and account currency need verified dated metadata; no futures fee transplant.

Corrected USTEC UTC-only dataset: **3,118,141 rows**, SHA-256
`1e088d0f7e155b0a0679b085414cde3e615642e8e90d73eab40ced7c752be86f`;
true UTC **2018-01-01T22:00:00Z..2026-11-11T21:58:00Z**.
`ts_ny`, OHLCV, contract and exact sample retained byte-for-byte (non-UTC payload hash in README).
Strict America/New_York localization found zero DST ambiguous/nonexistent timestamps.
Dated Sunday reopens: 2018-03-04 18:00 NY→23:00Z; 2018-03-11 18:00 NY→22:00Z.
Broker wall=UTC+2 winter / UTC+3 summer, not fixed seven-hour UTC subtraction.
200,000 external FVG_Duo export bars freshly matched OHLCV+NY exactly.
Legacy NY=server-7h remains sample-specific; source agreement/reopen checks are not independent
broker historical timezone metadata. No broker clock guesses or strategy/sample changes.

Shared `to_canonical(source_tz="server")` now subtracts7h to obtain NY WALL time,
then strict NY→UTC; no second NY shift, no ambiguous=True/nonexistent-drop behavior.
`build_data.build_ustec` delegates UTC-only full-sample correction instead of truncating to m1_server tail.
The builder preserved/hash-verified predecessor before staged atomic replacement; journal records result.

**External relocation reconciled:** repaired file resides `CFD data/OHLCV/USTEC/`;
index/builder now reference actual hash-verified canonical and adjacent clock audit. Indexed loading works.
Old local RAW pointer removed; available Common/FVG_Duo and Venom2018/2019 external export hashes registered.
User confirms intentional removal of old originals; no restoration required and no data-use blocker.
Old RAW pointer absent; historical audits/hash proofs remain, fresh old-byte comparison unavailable.
No undo/recreation/deletion by data task. Full rows/clock/OHLCV/payload hash and export spot checks pass.
See README for hashes/commands.
Session-end table in FVG EA remains feed-derived last-printed-bar schedule, not universal exchange calendar;
no-tick gaps cannot guarantee live fill at historical close. Native tester exit evidence separate.

## 1. Self-contained structure

Keep `<Strategy>.mq5`, local signal/indicator core, execution runtime, optional chart visuals, presets, docs and tests under one strategy root. Relative quoted includes only for custom code. Native platform APIs remain permitted; no sibling strategy, global custom include, external DLL or hidden Python dependency. Files are split by responsibility only where needed, not mandatory boilerplate.

Core computes rules from supplied bars/config/clock; market access belongs in adapter. Existing FVG Duo `StrategyEngine.mqh` contains CopyRates, inputs and visuals, so it is not a fully platform-free model to copy unchanged. Shell owns OnInit, OnTick, OnTradeTransaction and deinitialization. Request submission is not fill confirmation; confirm retcodes and actual transactions, including partial fills and rejection.

Scope positions/deals/orders by symbol, magic and owned lifecycle identifiers. Hedging accounts require exact tickets. Netting accounts combine exposure per symbol: foreign exposure blocks strategy entry unless separately approved allocation policy exists; magic alone does not isolate net position. No account-wide flatten. Reconnect/restart must reconcile owned orders/exposure before new entries.

Account-mode checks in live `OnInit`/runtime init must wait up to 60 s (`240 x Sleep(250)`) for `TERMINAL_CONNECTED` and non-zero `ACCOUNT_LOGIN` before refusing: `ACCOUNT_MARGIN_MODE` reads 0 (netting) until the terminal authorizes, and an immediate `INIT_FAILED` makes MT5 strip the EA from the chart. Genuine netting accounts still refuse after the wait; entry-time guards do not use the wait.

## 2. Branding and style references

Relative to `MQL5\Experts\4. Index Book\9. FVG_Duo`:

- `FVG_Duo.mq5:4-8`: author, copyright and link.
- `ChartVisuals.mqh:17`: Consolas label helper.
- `StrategyEngine.mqh:98-183`: clock implementation reference with limitations below.
- `ExecutionRuntime.mqh:276`: equity-based risk budget reference, not complete sizing proof.

Each file keeps author/copyright; EA properties use `Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)` and `https://x.com/You_FoundEric`. Chart title, preset and journal carry actual strategy/version. Match chosen reference layout; color direction/state clearly, include readable labels and optional dashboard. Prefix chart objects by instance; never delete foreign objects. Redraw only changed owned labels; visuals cannot affect signal/execution behavior.

## 3. Explicit historical clock contract

MT5 rates are normally open-stamped broker wall-clock bars, not inherently UTC. Historical offsets need broker-specific dated metadata or independently validated schedule. Live server/GMT observation is diagnostic for current offset, not proof of historical offset; Strategy Tester time functions do not reliably recover real broker UTC offset.

Convert historical broker wall time to UTC using date-specific broker schedule, then UTC to America/New_York with exact US DST transitions. For 2007 onward: DST starts second Sunday March at 07:00 UTC and ends first Sunday November at 06:00 UTC. Earlier years require historical rules. Validate quarter-/half-hour offsets where relevant. Unknown or ambiguous clock disables new signals and logs cause; keep protective order/recovery management active.

FVG Duo sample inferred server = NY + 7h from weekly reopening; that is sample-specific, not universal. Weekend-gap anchoring assumes known Sunday 18:00 NY reopening and complete bars: holidays, outages, delayed reopening and non-futures markets break assumption. `VBExpectedBrokerUTC` approximate date rules are not suitable reusable DST code. Do not publish automatic broker-idempotence claim without dated tests.

Declare symbol calendar, early closes, holiday/no-tick behavior and exact flatten event. A timer can support live risk controls, but cannot guarantee historical tester fills when no tick/quote exists. Broker-specific last-printed-bar tables must not become universal exchange schedules.

## 4. Tick grid, size and execution

Model tick and `SYMBOL_TRADE_TICK_SIZE` are distinct. Reject missing/invalid instrument metadata; never return unsnapped raw price as success. Normalize by trade tick and digits; directional stop/target snapping must preserve intended geometry. Validate SL/TP direction, stops level, freeze level and current Bid/Ask. Document any broker restriction that changes model geometry; do not silently widen stop after sizing.

Use `OrderCalcProfit` with supported valid reference volume to determine cash stop loss in account currency; validate calculation and returned loss. Include declared fees/spread/slippage in net-risk budget. Floor volume to `SYMBOL_VOLUME_STEP`, cap at max, check min and margin with `OrderCalcMargin`/OrderCheck. Below minimum means skip, never round up. Fixed lots also require finite, positive, supported grid volume and exposure guard. Handle unavailable margin/metadata as failure, not permission to trade.

Select filling mode supported by symbol/execution mode. Check request result/retcode, track fills through OnTradeTransaction, attach/verify protection, reconcile retries idempotently. Log rejected protection and follow explicit fail-safe policy. Short stop usually triggers on Ask for OTC products; bid-only OHLC cannot reproduce that without spread/tick data. Exchange products have different semantics; declare actual model.

## 5. Costs and journals

For tested futures: Tradeify Select round-trip fees ES/NQ $5.76, MES/MNQ $1.82, GC $6.20; 1 tick normal / 2 ticks stressed slippage per declared fill event. MGC fee and CFD broker costs require verified input. Do not apply futures fee/tick-value tables to CFD symbols. Keep rule parity zero-friction evidence separate from cost parity.

Journals identify signal/position/fill, UTC timestamps plus declared broker/NY clock, model price, actual fills, quantity, stop/target modifications, exit reason, fees and gross/net PnL. Precision follows instrument, not fixed two decimals. Local metadata records input/data hashes, sample, parameters, calendars and execution assumptions. Missing/partial trades remain visible.

## 6. Live execution and recovery evidence

CTrade bool confirms neither fill nor flatness. Confirm retcodes and reconcile exact position identifiers/tickets, order/deal history and remaining volume before committing entry/close state. DONE_PARTIAL and PLACED remain in flight until settlement. Persist exact close intent before send; timeout, missing acknowledgement or corrupt checkpoint must not authorize duplicate close. Do not delete pending evidence to force recovery. Check broker SL/TP readback after modifications before persisting merge, trail or break-even success. Preserve accepted tightened broker stops on restart; reconstruct only demonstrably missing owned protection. Signal-clock/data/feed failure blocks new entries without skipping owned-position reconciliation/protection.

Preserve documented RBE live fixes: explicitly initialize newly resized close-request structs before loading; gate same-side entry on current owned inventory/history; mark transaction history/counts dirty before HistoryDealSelect can fail; distinguish pending orders armed before first touch from forbidden new orders after touch. Tester-only elapsed-time close fallbacks must never become live retry policy. Known stale same-week news releases may support an approved tightening-only protection path; stale feed must not become falsely fresh or authorize new entries/flattening. Exact identity and mixed-netting ownership require evidence, not POSITION_MAGIC alone. Verify reconnect/restart around acknowledgement, partial closes, rejected/frozen modification, transaction/history lag, same-side duplicates and no-tick timer management in native demo; fixtures/compile logs prove narrower gates only.

Historical source-review context: `README.md#historical-review-context`; timestamp-ordered queue: `LIVE_REVIEW_QUEUE.json`. Review remains partial; documented incidents are not fresh live replay certification.

## 7. Verification gates

Compile via installed MetaEditor and read compile log. Successful process exit alone is not compile proof. For deterministic core fixture, run supplied MQL5 replay script on same canonical CSV used by Python/C#. This checks transport/model logic, not EA execution.

Then run actual EA in Strategy Tester with explicit symbol, feed, timeframe, dates, presets and modeling mode. Export tester bars and compare against canonical input before trade comparison. Save tester logs, ledger and manifest; inspect every deviation. Demo forward/restart tests follow. Compilation, core replay, tester execution and live readiness are separate claims.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 2. MT5 FVG Duo

Root: `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\MQL5\Experts\4. Index Book\9. FVG_Duo`.

- **Preserve — restart merge identity:** `ExecutionRuntime.mqh:239–261,365–374` persists MERGED by position identifier because broker comment can remain FVG_TREND. This avoids losing merged status across restart. Original signal entry is preserved only in memory; restart falls back to broker entry price.
- **Gap — accepted is not filled:** `ExecutionRuntime.mqh:432–479` trusts CTrade bool, ResultOrder/ResultPrice and a position scan without checking a fill retcode/transaction. ResultOrder is not universally the current position ticket.
- **Gap — close is not flat:** `ExecutionRuntime.mqh:495–513` journals and clears ownership on PositionClose bool without checking retcode, remaining volume or terminal order/deal evidence. Partial/placed/rejected responses must not retire exposure.
- **Gap — modification confirmation:** `ExecutionRuntime.mqh:532–545` persists MERGED and journals success on PositionModify bool alone. Require retcode and exact-ticket broker SL/TP readback before state commitment.
- **Gap — size/geometry:** `ExecutionRuntime.mqh:267–303,418–429` clamps volume upward to minimum and widens broker stops/targets after sizing. Recompute risk under an approved geometry policy or skip; original model risk is not actual broker risk.
- **Gap — account isolation:** `ExecutionRuntime.mqh:343–376,399–402` uses symbol/magic and first matching position; no mixed-netting history allocation check or multi-position handling.
- **Gap — management cadence/clock failure:** `StrategyEngine.mqh:635–646,655–667` reconciles only at a new M1 bar and returns before reconciliation if NYTime fails. Preserve broker stops, but reconciliation/protection management must not depend on a valid signal clock.
- **Gap — invented reason:** `ExecutionRuntime.mqh:323,385–388` maps non-TP broker exits to STOP and invents STOP/price=0 when exit history is unavailable. Unknown evidence must remain pending/unknown, not become a stop-out that changes future signals.

Verdict: useful merge persistence and model/visual reference; not a universal execution-safety template.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 3. MT5 RBE

Root: same MT5 Experts root, `2. RBE`.

- **Documented live fix — uninitialized close state:** `README.md:81–83`; `ExecutionRuntime.mqh:620–629` explicitly initializes identifier/order/volume/sentTime after ArrayResize before loading. Observed garbage volume/order falsely looked like an in-flight close and disabled trailing. Preserve initialization; never infer new array elements are zeroed.
- **Documented live fix — duplicate same-side entries:** `README.md:83`; `ExecutionRuntime.mqh:425–435` adds existing owned-side inventory guard; `StrategyEngine.mqh:4247–4254` marks counts dirty before HistoryDealSelect can fail at DEAL_ADD. Preserve inventory/history gating before fresh orders.
- **Documented supplied-log fix — duplicate closes:** `validation\NEWS_LIFECYCLE_FIX_2026-10-14.md:15–17`; `ExecutionRuntime.mqh:611–670` treats DONE/DONE_PARTIAL/PLACED as pending and waits for order/volume settlement. Accepted request never establishes flatness.
- **Preserve — write-ahead intent:** `ExecutionRuntime.mqh:534–559,640–663` writes validated 32-byte versioned record via temporary file/flush/move before PositionClose; absent acknowledgement retains pending intent. Corrupt record retains protection and blocks that close. Do not delete checkpoints to force recovery.
- **Preserve — live/tester distinction:** `ExecutionRuntime.mqh:632–655`; `README.md:63–79` tester-only retry/fallback does not authorize a live retry on missing acknowledgement. Do not generalize tester workaround into live execution policy.
- **Preserve — broker protection:** `ExecutionRuntime.mqh:799–842` keeps existing SL authoritative; reconstructs missing stop rather than overwriting an accepted tightened stop.
- **Preserve — pending trigger lineage:** `validation\PENDING_TRIGGER_FIX_2026-10-15.md:3–11`; helpers `ExecutionRuntime.mqh:507–528` distinguish pending armed before touch from forbidden fresh placement after consumed touch; broker recenter needs retcode and SL/TP readback.
- **Preserve — degraded news feed:** `validation\NEWS_LIFECYCLE_FIX_2026-10-14.md:13–17` stale known same-week events may support tightening-only protection; stale feed blocks entries and does not authorize flattening or become freshly timestamped on refresh failure.
- **Runtime gate still open:** current README explicitly says version 1.18 not compiled there. Prior version build/fixture evidence does not certify current version or VPS outage/restart behavior. No new compile/runtime test here.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 8. MT5 SigmaBreakout

Root: MT5 Experts root, `4. Index Book\6. SigmaBreakout`.

- **Preserve:** `ExecutionRuntime.mqh:453–472,526–531` requires hedging, nonzero identity, exclusive Common Files lock and immutable login/server/trade-mode context. This is hedging-only evidence, not proof of safe netting allocation.
- **Preserve:** `359–431,577–609` journals entry reservation before send; missing/incomplete original-risk or position-ID evidence holds recovery; interrupted intent may bind only with matching nonce, time and broker bracket. Does not fabricate original risk from an arbitrary tightened stop.
- **Preserve:** `StrategyEngine.mqh:418–433` closes explicit owned tickets using persistent close-intent reconciliation. `ExecutionRuntime.mqh:611–628` one-second timer checks missing protection before history readiness and attempts overdue cutoff close; signal history need not be ready for missing-stop detection.
- **Gap — late partial accounting:** `StrategyEngine.mqh:700–717` commits on DONE_PARTIAL and clears pending via RuntimeFilled; `1025–1031` transaction callback ignores entry deals. Later entry slices do not update entry costs or re-run this actual-fill risk check through that callback. Broker-native bracket may protect them, but complete volume/fee/risk accounting unproven.
- **Gap — geometry confirmation:** `ExecutionRuntime.mqh:602–607` requires positive broker SL/TP but computes risk against requested stop, not verified exact broker SL. Positive protection is weaker than planned-geometry readback.
- **Gap — no-stop mode:** `StrategyEngine.mqh:690–694`, `ExecutionRuntime.mqh:605,617` allows SlPct=0 and upward minimum size clamp in that branch. Mandatory-stop/risk-budget policy cannot be claimed satisfied.
- **Gap — management confirmation:** `StrategyEngine.mqh:763–765` checks modification retcode, not exact-ticket SL/TP readback; partial-close settlement stronger than modification verification.
- **Open:** weekly-opening clock inference is implementation convention, not approved historical offset contract. Raw source-clock/DST metadata validation and close-journal restart interleavings remain gates.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 9. MT5 FlashTriggerORB

Root: MT5 Experts root, `4. Index Book\7. FlashTriggerORB`.

- **Preserve:** `ExecutionRuntime.mqh:579–620` pre-send reservation, account-context/connection/margin gates, broker-volume risk check and one-second missing-protection timer; `StrategyEngine.mqh:400–415` exact-ticket close journal.
- **Preserve:** `StrategyEngine.mqh:637–693` long-only completed-M1 HIGH trail, +70 index-price-point activation and 25 index-price-point distance, tick-grid rounding and never widening accepted stop. Do not replace with tick counts, close-based peak, or generic R trail and call model unchanged.
- **Gap:** `StrategyEngine.mqh:615–633,838–844` same DONE_PARTIAL entry-cost/risk callback gap as Sigma; entry transactions are ignored. `ExecutionRuntime.mqh:604–609` checks positive broker protection but uses requested stop for actual risk.
- **Gap:** `StrategyEngine.mqh:675–676` failed cost-covered/swap-floor calculation proceeds with raw trail; different from Sigma's explicit failure return. Under mandatory cost-covered policy, inability to calculate floor cannot silently count as cost-covered success.
- **Gap:** `StrategyEngine.mqh:688–691` commits local flashTrailStop on bool+DONE without broker SL/TP readback. Current broker SL is reread on later management call; this reduces stale-state impact, not proof of immediate confirmation.
- **Preserve model-specific cutoff:** `ExecutionRuntime.mqh:626–640` has two-day overdue carry handling and conditional cutoff; not Sigma's previous-day flatten. Generic recovery must not erase intentional carry geometry.
- **Open:** multiple same-magic positions, late entry slices, restart during trail/close acknowledgement and raw clock assumptions need native lifecycle proof.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 11. MT5 NQPrecisionBot

Root: `4. Index Book\4. NQPrecisionBot`.

- Preserve `ExecutionRuntime.mqh:748–763`: `NQBindEntryReceipt` before risk/state commitment; unidentified entry receipt blocks guessed close/modification. Preserve persisted time-contract deadline from `POSITION_TIME_MSC:756–757`; generic elapsed bar count is not equivalent.
- Gap `ExecutionRuntime.mqh:754–761`: positive SL/TP check uses requested stop for risk; require exact broker stop readback for actual budget.
- Risk `StrategyEngine.mqh:1049–1060`: entry deals only dirty visuals, then return; actual-volume/fee/risk reconciliation of later entry slices must be demonstrated beyond initial RuntimeFilled. Receipt binding is stronger than generic symbol/magic scanning; do not remove it.
- Follow-up: mutable time-contract inputs across restart, mixed-position history allocation, missing history and late slices need native tests.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 13. MT5 OpeningShockContinuation

Root: `4. Index Book\5. OpeningShockContinuation`.

- Preserve `ExecutionRuntime.mqh:580–608`: pre-send journal and actual-fill budget check, including `EnforceFixedSizeRiskCap`. Do not erase this explicit fixed-size policy while centralizing.
- Gap `597–606`: requested-stop risk plus positive SL/TP is weaker than verified broker geometry.
- Gap `StrategyEngine.mqh:828–834`: entry deal transactions are not reconciled through this callback; later partial-entry cost/risk accounting needs proof.
- Gap `StrategyEngine.mqh:720–722`: modification bool+DONE without exact-ticket readback. Preserve old stop until confirmed; do not commit desired stop as accepted.
- Preserve `ExecutionRuntime.mqh:610` onward: one-second owned protection/close-recovery maintenance. Internal `VB` naming does not prove code matches VaultBreak model; model-specific signal geometry needs separate parity.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 14. MT5 OvernightBiasRangeBreakout

Root: `4. Index Book\2. OvernightBiasRangeBreakout`.

- Preserve `ExecutionRuntime.mqh:567–595`: write-ahead entry reservation, current broker volume and budget checking; close journal/timer at `597` onward.
- Gap `588–593`: actual risk still uses requested stop, not verified exact broker stop.
- Gap `StrategyEngine.mqh:932–938`: entry transactions return without this callback's late-slice fee/risk reconciliation.
- Gap `StrategyEngine.mqh:725–726,743–745`: trail/retry-BE modification confirmation stops at bool+DONE; exact SL/TP readback required.
- Preserve same-side retry eligibility, cost/swap-aware BE and overnight range/session identity; not generic breakout replacement.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 16. MT5 NoiseBandMomentum

Root: `4. Index Book\8. NoiseBandMomentum`.

- Preserve below-minimum risk skip `NoiseBandMomentum.mq5:265–271`.
- Gap `193,201`: unchecked PositionClose; no native close-intent settlement at these call sites.
- Gap `220`: unchecked PositionModify. Gap `277–284`: bool-only entry success commits requested-price trail state, not actual broker fill.
- Risk: stops rounded to digits `275`, not trade tick size; `_Digits` grid is not universally valid price grid. No transaction/timer entry points found in entry source; broker stops remain essential while ticks/history unavailable.
- Follow-up: initialize trail state from verified owned broker entry on restart; avoid resetting favorable excursion without approved policy.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 17. MT5 Gold X9 Part 1

Root: `1. X9\Part 1`.

- Gap `Gold_X9_Part1.mq5:713–715`: bool-only OrderOpen success; `ResultOrder()` narrowed from ulong to int. Large ticket identities can truncate; use ulong end-to-end.
- Risk `699`: hard-coded ORDER_FILLING_RETURN may be incompatible with execution mode. Verify symbol filling contract, pending-order type and expiration support.
- Preserve explicit lot-step validation `669` rather than silently forcing minimum size.
- No OnTradeTransaction/OnTimer entry points found; pending-order/actual-fill/restart and rejected-protection ownership require explicit reconciliation tests. Do not claim EX5 matches current source without build/hash evidence.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 18. MT5 Gold X9 Part 2

Root: `1. X9\Part 2`.

- Gap `Gold_X9_Part2.mq5:970–980,1019,1106,1138,1164`: requested SL/TP and modification state used around unchecked PositionModify. Broker rejection must not advance confirmed state.
- Gap `1030,1078,1179`: unchecked PositionClose. Request is not confirmed flat; preserve ticket/remaining-volume evidence through partial settlement.
- Follow-up: entry-ticket widths/filling contract, partial closures, terminal history and restart state. Part 1 findings are not automatically assumed present in Part 2 without separate citations.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 20. MT5 OpenDrive

Root: `4. Index Book\3. OpenDrive`.

- Preserve `ExecutionRuntime.mqh:314–343`: zero-initialized native request/result, exact position ticket, durable close intent before send, ambiguous TIMEOUT/CONNECTION do not authorize blind resend, accepted/partial/placed reconciled through ODReconcile.
- Gap/risk `946`: fixed-size upward minimum clamp differs from budget-safe skip. Preserve only as explicitly approved fixed-size policy, not reusable risk rule.
- Follow-up: `ODReconcile:200` onward, persisted send-before-ack history matching, modification broker readback and ownership lineage under netting. Initial trace does not prove all close crash windows or daily recovery.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 23. MT5 TuesdayTurnaround

Root: `4. Index Book\11. TuesdayTurnaround`.

- Preserve `ExecutionRuntime.mqh:173–230`: exact position metadata and complete owned exit-history accounting before reset; ambiguous owned position blocks management.
- Preserve native embedded transport `StrategyEngine.mqh:65–97`: persists send evidence and retains ambiguous responses. Do not bypass embedded transport with ordinary CTrade and lose restriction/intent semantics.
- Gap `ExecutionRuntime.mqh:154–155`: bool+DONE commits ttStop without exact broker SL/TP readback.
- Risk `139–146`: EXIT_SENT is correctly not FLAT; repeated TTCloseOwned calls depend on transport's pending fence and history, not bool. Crash/partial settlement needs native evidence.
- Gap/risk `StrategyEngine.mqh:4087`: timer only calls TTManage after clock refresh; broker protection/reconciliation must remain possible when signal clock unavailable. Inspect TTManage dependencies before patch.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 24. MT5 TokyoCoil

Root: `3. TokyoCoil`.

- Preserve `ExecutionRuntime.mqh:171–201`: close order history/remaining-volume settlement; accepted close does not clear sleeve immediately. Embedded native transport `StrategyEngine.mqh:66–98` supplies persistent ambiguous-send fence.
- Gap `StrategyEngine.mqh:4953–4954`: missing-stop reconstruction checks bool only; need retcode and ticket-specific broker readback.
- Preserve pending lineage `4721` onward and accepted pending ID `4827–4832`; not a fresh order after consumed touch.
- Risk `ExecutionRuntime.mqh:205–215`: adopted entry and risk derive from current broker SL. Preserve accepted tightened stop, but original risk requires original entry-order/snapshot evidence; do not call a tightened broker stop original model stop.
- Follow-up: every sleeve close intent before acknowledgement, multiple positions with same magic, C3 recovery-replay order branch `StrategyEngine.mqh:4495`, daily rollover and ownership shutdown.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 26. MT5 VaultBreak

Root: `4. Index Book\1. VaultBreak`.

- Gap `StrategyEngine.mqh:678`: bool-only PositionModify sets beDone and logs STOP_CHANGE. Rejected broker update can disable later BE attempts.
- Gap `700`: M1 modification checks DONE but no exact readback.
- Preserve close journal and ticket `385`; `ExecutionRuntime.mqh:607` onward timer protection/recovery path. Tester-only foreign-ticket closure `674` is fixture scaffolding, not production ownership violation; do not delete/misclassify it.
- Follow-up: entry partial/fee/risk handling, broker geometry equality, historical clock validation and retained accepted stops across restart.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 27. MT5 VWAPPullback

Root: `4. Index Book\10. VWAPPullback`.

- Preserve `StrategyEngine.mqh:386–397`: recognizes already-exact actual-fill bracket and accepts NO_CHANGES to avoid rejecting valid redundant protection; validates model bracket first.
- Gap `394–397`: after modification, bool+DONE/NO_CHANGES is not exact broker readback. Keep existing-geometry short circuit, add verification on changed path.
- Preserve `ExecutionRuntime.mqh:195–292`: persistent close journal, exact split IDs, ambiguous acknowledgements and settlement before retry.
- Follow-up: signed rounding in `StrategyEngine.mqh:406–407`, actual-fill post-entry bracket, late slices, OnTradeTransaction `634` onward and original-risk restart lineage; do not assume other Index Book model rules apply.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 28. MT5 ICTVenom

Root: `5. ICTVenom`.

- Defect `ICTVenom.mq5:10–11,64,92,390,432,448,462`: malformed `#include-`, `int-`, `void-` and parameter tokens. Current source cannot be treated as deployable EA or evidence of installed EX5 behavior.
- Compile/source repair must precede runtime verification. Restore from verified intended source or targeted syntax correction with recorded diff; do not silently rewrite strategy. Local helper inventory retained. No compilation attempted.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 38. MT5 older X9 shared Part 1

Root: `Other Bots\X9_Source`.

- Defect `Gold X9 v6.3 - Youtube shared Part 1.mq5:628–630`: bool-only OrderOpen and narrowed `(int)trade.ResultOrder()`. Same fix class as #17, separately cited.
- Risk `614`: hard-coded ORDER_FILLING_RETURN. Preserve lot contract validation `584`; prove pending/fill identity and restart behavior before deployment.
- No transaction/timer entry points found; source is older reference, not presumed current production replacement.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 39. MT5 ORB MarketExec

Root: `Other Bots\Market Exec ORB`.

- Policy exception `ORB_MarketExec.mq5:1174–1184`: account-wide PositionClose loop; intentional control must be explicitly approved, not centralized owned cleanup.
- Gap `1170,1184`: close results unchecked. Logged/requested flatten cannot establish flatness.
- Risk `1018`: flip close path needs retcode, pending-order and remaining-volume settlement before opposite entry. OnTradeTransaction `1394` does not by itself prove this sequencing.
- Follow-up: flip helper order lineage, hedging/netting assumptions and repeated news/time close calls.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 40. MT5 ATRBandReversion

Root: `Other Bots\ATRBandReversionMT5`.

- Gap `ATRBandReversionMT5.mq5:612,620,640`: bool-only trail-close/modify/flatten paths; exact retcodes and remaining-position evidence required.
- Preserve entry transaction handling `702–721`; unlike Index Book callbacks, entry deals are processed.
- Risk `714–721`: each entry deal resets peak/trail/exitPending and computes stop off individual fill; later slices can erase favorable trail state or widen accepted stop. `719` checks bool only. Aggregate actual fills and monotonic broker protection before recenter.
- Preserve timer `701` and local core; timer presence is not proof of disconnected/clock-failure supervision.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 42. MT5 ScalpingEA

Root: `Other Bots\Scalping EA`.

- Preserve `ScalpingEA.mq5:1501–1543`: exact deal entry/exit processing, observed costs and queued actual-fill recentering; broker distance/freeze and never-widen checks `758–762`.
- Gap `763–764`: bool-only modification marks confirmed trailing cost state. `828` same confirmation class; `1133` close result unchecked.
- Risk `1513–1515`: HistoryDealSelect failure returns without this callback's persistent dirty/retry marker. Polling/cost helpers may repair history; prove it rather than assume permanent loss or safety.
- Follow-up: queued position identifier versus current ticket across broker changes, partial recenter monotonicity, restart and account restrictions.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 43. MT5 WaywardEA

Root: `Other Bots\WaywardEA`.

- Preserve owned selection `WaywardEA_Trade.mqh:402` onward, cost-covered adverse-slippage salvage and actual modeled risk calculation.
- Gap `577`: unchecked salvage PositionClose. Gap `588–589`: bool-only tightening commits plan Q success; no actual broker SL confirmation at this branch.
- Gap `1153,1176,1187`: bool-only recenter/trail modification; rejected update can advance plan/anchor state depending surrounding branch.
- Gap `WaywardEA_Weekend.mqh:65`: unchecked PositionClose records hadWork, not actual flatness. Retain weekend exit intent until position/history settles.
- Follow-up: embedded cost-plan persistence, exact ticket ownership, restart time/session metadata and missing protection reaction.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 44. MT5 ORB Scalper

Root: `Other Bots\ORB Scalper`.

- Preserve ownership helpers `ORB_Scalper.mq5:289,595`, timer-driven adoption/management `2604` and transaction callback `2784`. These are substantial existing fixes, not removable duplication.
- Gap `2669,3218,3287,4335,5308,5601,6065`: bool-only close/modify branches need individual retcode/readback/settlement treatment. Async mode makes bool-only success particularly weak.
- Risk `4151–4157`: slippage-guard close temporarily synchronous then restores async; only `!closed` branch checks failure. Capture retcode/order/deal IDs before any later request overwrites CTrade result; do not clear closing based solely on request bool.
- Follow-up: vTrades partial quantities and every cleanup branch, slot generation ownership, slip-close pending evidence, no-tick timers and history lag. This large shell needs native path-specific tests; reference quality is not universal approval.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 45. MT5 CCT

Root: `Other Bots\CCT`.

- Preserve `CCT_EA_v7.mq5:4555–4563` transaction delegation; `CCT_Execution.mqh:3982` onward broker deal reconciliation. Large record/generation/visual machinery contains real ownership/recovery behavior; do not delete merely because large.
- Gap `CCT_Execution.mqh:2511–2515`: bool-only broker TP arm clears virtualTPActive and persists record. Require confirmed broker TP before removing software fallback.
- Gap `2494–2498`: virtual TP close returns success on bool without settlement evidence; repeated-close behavior must retain exact pending order/volume state.
- Defect/risk `3603–3620,3639–3651`: BE path reads broker SL but falls back to requested candidate if selection fails/SL<=0, then can mark beApplied. Missing evidence must remain unconfirmed, not fabricated accepted protection. Validate retcode and exact desired readback before committing BE flags/anchors.
- Follow-up: partial deal/research idempotence, historical-generation takeover, startup locks/account fence and all TP/BE branches. Fresh native pressure/lifecycle tests absent.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 46. MT5 FibStructureEA

Root: `Other Bots\FibStructureEA`.

- Gap `FibStructureEA.mq5:540–543`: pending entry stores ResultOrder from bool-only acceptance; require allowed retcode, valid ulong ID and broker-order confirmation.
- Gap `495,881–882`: unchecked OrderDelete followed by cancellation log; pending entry can still fill during blackout. Keep cancel intent and reconcile late fills.
- Gap `894–895`: unchecked PositionClose followed by flattened log. Request/retcode/remaining volume must settle before success wording/state.
- Risk `518`: fixed two-decimal lot normalization not valid for arbitrary broker volume step; validate volume grid and minimum/maximum, do not infer decimal precision.
- Preserve symbol/magic scoping `879–880,892–893`; netting mixed exposure needs deal-lineage approval, not magic alone. No timer/transaction callbacks found in entry/local include traversal for this EA's execution; clock/news failures and restart management remain gates.

## Unattended workflows (headless compile and backtest)

MetaTrader 5 supports both from the command line, so MT5 is the fully unattended platform.

### Compile

```powershell
$me   = "C:\Program Files\MetaTrader 5\MetaEditor64.exe"
$src  = "<...>\MQL5\Experts\<Folder>\<Name>.mq5"
$inc  = "<...>\MQL5"
$log  = "<...>\compile.log"
Start-Process $me -ArgumentList "/compile:`"$src`" /inc:`"$inc`" /log:`"$log`"" -Wait
```

Logs are UTF-16LE: `iconv -f UTF-16LE -t UTF-8 compile.log | grep "Result:"`. A clean run prints
`Result: 0 errors, 0 warnings`. The process exit code is 1 even on success — read the log, not the
exit code.

### Backtest

Write an ini to `MQL5/Profiles/Tester/<Name>.ini` (ASCII, no BOM) and launch
`terminal64.exe /config:"<ini>"`. The terminal must not already be running: a second instance
attaches to the first and silently ignores `/config`.

```ini
[Tester]
Expert=<Folder>\<Name>.ex5
Symbol=USTEC
Period=M1
Model=1
FromDate=2019.01.01
ToDate=2026.11.01
Deposit=100000
Visual=0
ShutdownTerminal=1
Report=<absolute path>\report
ReplaceReport=1
[TesterInputs]
<InputName>=<value>
```

Evidence lands in three places: the tester agent log
(`AppData/Roaming/MetaQuotes/Tester/<instance>/Agent-*/logs/YYYYMMDD.log`), the EA's own export
(`AppData/Roaming/MetaQuotes/Terminal/Common/Files/<Family>/logs/*.csv`), and the report file. The
EA export is the reliable ledger; parse it, not the HTML.

A 2019–2026 USTEC M1 run takes about 12 seconds.

### Parity loop

```
python tests/parity/run_oracle_ustec_canonical.py --csv <canonical.csv> --warmup-start ... --out <run>
python tests/parity/mt5_report_ledger.py "<report>.xlsx" --out <ledger>.csv
python tests/parity/diff_canonical_vs_report.py --oracle <run> --mt5 <ledger> --out <diff>.csv
```

Always pass `--warmup-start`: slicing history to `--start` before the EMA/ATR warm-up silently
suppresses the first weeks of signals.


## Failure modes found in production (FVG Duo, 2026-11-20)

### 1. A hard-coded date table that starts too late fails silently

`SESSION_END_TABLE` began at `20191231`, so every 2018/2019 half-day fell through to 16:00 and six
trades exited an hour late. No error, no log line: the table simply did not contain the day.

**Rule:** never hand-type market-calendar exceptions. Derive them from the canonical M1, where the
session end is the last bar before 16:00 New York. Regenerate the whole table, then assert the count
and that no entry disagrees with the data, and record the derivation so it can be re-run.

### 2. One failed `CopyRates` removed an entire visual

The session-range box built its history with a single `CopyRates(period, bar-21d, bar-1)` and
`return`ed on failure, so on a fresh attach or thin M1 cache none of the box drew and nothing said
why. It now retries 21 / 7 / 3 days, falls back to the chart's own period, and logs the source used.

**Rule:** any history request that can fail needs a documented fallback chain and a log line naming
the source actually used. "Silently drew nothing" is the worst failure mode for a visual.

### 3. Report the oracle as an upper bound, always

MT5 net 16,827.39 against the oracle's 16,809.89, and the residual decomposes cleanly: -58.39 from
nine documented fill cases and **-1,841.10 = a uniform -1.1 points per trade of real spread**. The
oracle never pays spread, so it is a ceiling, not a target.

**Rule:** never present oracle parity as "the strategy makes X". Present three numbers (oracle,
platform, per-trade gap) and name each residual class. A constant -1 point/trade is the market, not
a bug; chasing it corrupts the port.

### 4. Tester traps that waste a cycle

- The terminal must not already be running, or the ini is ignored silently.
- `MetaEditor64 /compile:` returns exit code 1 on success; read the UTF-16LE log, not `$?`.
- The EA export CSV is the ledger. The HTML report rounds and reformats; parse the export.
- Pass `--warmup-start` to every windowed oracle run, or the first weeks of signals vanish.

### 5. Close only what you own

Same rule as NT8: a session-end sweep may act only on positions the book owns. Closing on account
evidence alone desynchronises the lifecycle and every later entry is rejected as "not flat".

### 6. An init-time hedging guard strips the EA before the terminal authorizes (2026-12-21)

On a VPS cold start Moneta authorized 10-70 s after charts loaded. OBR's `OnInit` read
`ACCOUNT_MARGIN_MODE=0` (netting), printed `OBR EA BLOCK`, returned failure, and MT5 removed the
expert from `chart02.chr` (the NAS100 sleeve vanished). The same immediate-fail pattern existed in
eight other init paths (TokyoCoil `OnInit`; VaultBreak, NQPrecisionBot, OpeningShockContinuation,
SigmaBreakout, FlashTriggerORB, VWAPPullback `*RuntimeInit`; GotobiFix `GfRuntimeInit`). RBE,
OpenDrive and TuesdayTurnaround only check margin mode at entry time and never strip the chart.

**Rule:** in live mode (not `MQL_TESTER`), wait up to 60 s (`240 x Sleep(250)`) while
`!TerminalInfoInteger(TERMINAL_CONNECTED) || AccountInfoInteger(ACCOUNT_LOGIN)==0` before any
`ACCOUNT_MARGIN_MODE` refusal. Gold_X9 already did this; genuine netting accounts still fail after
the wait, so the hedging requirement is unchanged. All nine init paths now carry the wait.
