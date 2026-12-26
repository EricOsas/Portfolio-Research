# NinjaTrader 8 Strategy Architecture Standard

Author: Osamwonyi Eric (@You_FoundEric)  
Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)

## CME / NinjaTrader data audit — 2026-11-20

Use primary NT8 minute history, raw/unadjusted prices (`Merge non-adjusted`), per-contract provenance,
actual configured platform timezone and authoritative instrument roll calendar. "EST" here must mean
DST-aware America/New_York/Eastern Standard Time zone, not constant UTC-5. Keep UTC identity and offset/fold.
NT8 minute bars are normally CLOSE stamped: subtract 60s exactly once before canonical OPEN time.
Exchange volume is contract volume; not comparable to CFD tick-volume counts. NQ tick=0.25 points,
point value=$20/contract; MNQ=$2/point. Dataset contract identity and declared fee schedule remain separate.

Corrected NQ canonical: **5,054,891 rows**, SHA-256
`81f5341084dff13a782e20544ff4401c1f9c813bacaf174598253ce0c98e2dac`,
UTC **2012-01-03T11:00:00Z..2026-10-30T20:59:00Z**, NY **06:00 Jan3 2012..16:59 Oct30 2026**.
Reusable indexed `CME Data/OHLC/NQ/NQ_1m_continuous.csv`; no nearest-delivery, price adjustment,
synthetic bars or missing-source fallback. Intended Jan1 start not fully available; raw source gaps
in July2013/Jan2014 and 625 absent local-file dates (26 weekdays) disclosed in README/manifest.
NOT complete market history. 106,044 observed gaps include closures/no-trade intervals.

Native roll schedule parsed with installed `MasterInstrument.FromBytes` from read-only SQLite NQ UserData:
94 explicit ContractMonth/INCOMING Date pairs, not scanning date bytes or generating third-Friday dates.
Incoming `NQ 06-24` activates 2024-03-11; `NQ 09-24` 2024-06-17; `NQ 12-26` 2026-09-14.
Strict [Date,next incoming Date) Eastern-midnight membership verified over entire canonical.
Native Config.xml records Eastern Standard Time / MergeNonBackAdjusted.
Raw NCD fields are LOCAL Eastern: decoder output `utc_us` is UTC, but input clock is NOT UTC.
Losslessly decode raw local numbers, strictly localize Eastern→UTC (zero fold/gap failures),
subtract60s ONCE. Filename dates identify local bar-OPEN date; final close can be next-day00:00.
Actual winter/summer Sunday source OPEN18:00 NY becomes UTC23:00 /22:00.
Earlier input-zone `tz="UTC"` build (`b5d3aee0...`) explicitly rejected; now audit predecessor only.

4,793 selected files validated, zero decode/empty errors, 883 individually listed exclusions outside
sample/native windows; 60 canonical contract blocks (exact list in index).
Full UTC-NY/hash/schema/order/duplicate/OHLC/volume/tick/minute checks pass;
6 redecoded raw files/7,122 OHLCV bars exact, including roll exceptions and final native source file.
Previously cited corrupt `20240120.Last.ncd` now decodes **6 rows**, all included; vendor decoder already
supported open-code3 before this task and was NOT edited. Old absent merged source no longer used.
`build_nq_continuous.py`, native builder and general NQ entry all delegate same verified native source path.
Generic `stitch` retains legacy nearest-delivery behavior for older GC/6J imports, explicitly NOT native
roll certification; local imports now reject ambiguous/nonexistent stamps instead of guessing/dropping.

Corrupt predecessor and old USTEC predecessor were preserved/hash-verified before atomic publication,
but another actor subsequently removed audit originals/RAW and moved USTEC. Index/builder references
now reconciled to actual verified `CFD data/OHLCV/USTEC/`; indexed loading verified.
User confirms intentional removal of old originals: no restoration required or data-use blocker.
Historical audit hashes/journal remain; fresh old-byte comparison unavailable. No deletion/restoration by data task.

GC and 6J byte counts/hashes match index (README), but raw timezone, minute stamp convention,
roll mapping, missing-bar/duplicate inventory and exchange-volume integrity were not independently validated.
6J is CME futures even if older copies appear under `CFD data`; folder label does not classify instrument.

Owner-selected trades report: `C:/Users/Administrator/Documents/Trades/NT8/FVGDuo NinjaTrader Trades.csv`.
Header and first seven trades freshly inspected only: Backtest, NQ DEC26 label, local entry/exit times,
strategy FVG_Duo_NT8, and $4.36 commission shown in initial rows. Report lacks timezone/merge/model metadata.
09:52 entries and 16:02 exits need source stamp/fill investigation, NOT automatic -2-minute correction.
No whole-report ledger diff or performance result computed; MT5 must close its remaining gates first.

## 1. Local packaging and ownership

Keep `<Strategy>Core.cs`, `<Strategy>NT8.cs`, local helpers, docs, presets and tests inside one strategy root. Core uses platform-free C# compatible with NT8's actual installed compiler/runtime; standalone .NET 8 testing does not establish NT8 API compatibility. Shell handles platform bars, executions, account access and charts. Use installed NinjaTrader/SharpDX assemblies, not third-party dependencies or sibling strategy files. Verify project registration or NinjaScript import actually includes every local source.

Model actions express intent. Submitting an entry/exit does not mean it filled. Keep pending orders, actual fills, owned quantity and model state distinct; reconcile through execution callbacks. Repeated callbacks must not duplicate orders. Never clear owned exposure merely because a close action was emitted.

Before editing orders or recovery, load `nt8-unmanaged-order-safety`. Scope every event and order to instance-owned identifiers. No account-wide cancel/flatten. Do not adopt foreign positions. Unmanaged implementations track all generations of stops/targets, partial fills, OCO groups and cancellation acknowledgments; protect residual exposure and prohibit orphan exits after trade finalization. Test restart, rejection, delayed cancellation, reconnect and partial fills.

Set `StartBehavior = StartBehavior.ImmediatelySubmit` in `State.SetDefaults`, consistent with existing strategies. This setting is not permission to adopt account exposure or replay historical entries against foreign positions. Validate startup reconciliation before live use.

## 2. Verified source references

Paths relative to `NinjaTrader 8\bin\Custom\Strategies\3. Index Book`:

- `4. OpenDrive_NT\OpenDriveNT8.cs:4-5`: author/copyright header.
- `4. OpenDrive_NT\OpenDriveNT8.cs:897`: Segoe UI / DemiBold dashboard typography.
- `4. OpenDrive_NT\OpenDriveNT8.cs:1154-1165`: platform-zone conversion.
- `4. OpenDrive_NT\OpenDriveNT8.cs:1187`: ImmediatelySubmit default.
- `7. SigmaBreakout_NT\SigmaBreakoutNT8.cs:488`: Segoe UI typography.
- `7. SigmaBreakout_NT\SigmaBreakoutNT8.cs:1460,1523-1524,1642-1647`: startup setting and explicit platform/Eastern zone conversion.
- `9. FVG_Duo_NT\FvgDuoCore.cs`: platform-free core reference, not generic strategy rules.

References establish style and implementation precedents, not safety certification.

## 3. Clocks and completed bars

Declare source timezone, timestamp kind, open/close stamp convention, bar period and session template. Use `Globals.GeneralOptions.TimeZoneInfo` for platform wall-clock bars; convert using `TimeZoneInfo` and `Eastern Standard Time`. Do not infer zone from machine locale or a single session bar.

Standard NT8 minute bars are close-stamped; convert to intended open stamp by explicitly declared bar duration. Custom bar types require their own verified contract. Do not scan session history and silently guess offset. Test March/November DST boundaries, missing opening bars and overnight sessions. Ambiguous wall-clock timestamps need explicit fold policy or preserved UTC identity; reject unresolved ambiguity.

DataLoaded configures state; CurrentBars may not yet contain usable series values. Read bars only after per-series readiness checks. Dispatch with declared BarsInProgress index and use `Opens[bip]`, `Highs[bip]`, `Lows[bip]`, `Closes[bip]`, `Times[bip]`. Feed completed context bars only. Historical OnBarClose does not provide tick-accurate first-tick execution; declare Calculate mode and intrabar series separately.

NYSE cash session and Globex futures session are different contracts. For VaeProfile parity preserve 18:00–17:00 Globex, unadjusted prices, tick-volume histogram and 70% Volume Area expansion. Holiday/early-close calendars must identify product and authoritative source; FVG Duo broker-derived tables are not universal calendars.

## 4. Risk and friction

Validate finite entry, stop, equity, tick size, point value and positive quantities. Reject invalid fixed size; never clamp it upward. Risk quantity is floor(budget / per-contract modeled loss), bounded by exposure and margin limits. Include declared fees and adverse slippage when budget is net-risk based. Quantity below minimum means skip; rounding cannot increase risk budget. Validate stop direction and broker-grid geometry again after snapping.

Tradeify Select round-trip fees per contract: ES/NQ $5.76, MES/MNQ $1.82, GC $6.20. Slippage: 1 tick normal / 2 ticks stressed per declared fill event. MGC fee is not specified; require explicit verified input, never inherit GC/ES silently. Use gross and net ledgers separately; commission excluded from existing FVG Duo rule-parity evidence. Model tick and instrument order tick are separate inputs; log both.

## 5. Visuals and branding

Match reference dashboard structure: readable Segoe UI, bold headings, muted labels, aligned metrics, compact cards. Proposed inherited palette: background #0C0A1B, border #B6CDEB at 0.4 alpha, cyan #0EF4FA, labels #A5B5CC, gain #5BD7A4, loss #FF7D80. Confirm exact palette/layout against selected reference before new UI work; these values are conventions, not verified pixel matches.

Use floating-point color division (`12f / 255f`), not integer division. Recreate/dispose render-target-bound brushes on target change; release resources on termination. Rendering must be side-effect free, handle absent ChartControl, avoid trading-thread/UI races and stay optional in Analyzer/headless mode. Scope draw tags per strategy instance; cleanup removes only owned objects.

Every source file keeps author/copyright. Strategy name/version must match chart title, journal and preset metadata. Never rename reference strategy and leave FVG-specific paths/rules behind.

## 6. Live execution and recovery evidence

Core parity and Analyzer are not live-order proof. Before reusing a shell, trace actual owned order/execution callbacks, including partial entry and exit fills, historical-to-realtime order remapping, stale handles and every replacement bracket generation. Reconcile broker/account exposure and owned order lineage before retry, resizing protection, closing or finalizing; request accepted/placed does not mean filled or flat. Reconcile exact executions and remaining quantity after every slice. Rejected/missing protection requires an explicit fail-safe; a rejected update is not successful protection. Persist close intent before send and retain it until broker order/deal plus remaining-position evidence settles; timeout or missing acknowledgement alone never permits duplicate close. Restart recovery must fail closed on incomplete, corrupt or foreign ownership evidence. Sweep all active orders proven owned at flat/finalize, not only current handles; never touch foreign account activity. Test worst-order callback interleavings, sliced OCO/stop fills, rejection, disconnect/restart around send acknowledgement, flat-but-tracked state and shared-account divergence. Label untested paths; source review and backtest do not establish live-demo soak.

Cancel-before-market-close prevents duplicate exits but removes resting protection after cancellation. Do not call this continuous protection; explicitly resolve the broker-specific close policy and risk interval. Optional no-stop strategy modes do not satisfy mandatory-stop policies; surface conflict rather than silently changing model behavior.

## 7. Acceptance gates

Freeze executable rules and parameter bundles; test pure core on canonical data. Compile actual NinjaTrader.Custom project, then test shell in Analyzer, Playback and Sim. Check entries, protection, quantity, modifications, exits, costs and recovery separately. A passing core does not prove shell event timing or live execution. Preserve logs and first mismatch; no fuzzy matching to hide residuals. Each strategy root carries its own runner/core rather than linking outside root.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 1. NT8 FVG Duo

Root: `C:\Users\Administrator\Documents\NinjaTrader 8\bin\Custom\Strategies\3. Index Book\9. FVG_Duo_NT`.

- **Gap — first-fill protection:** `FVG_Duo_NT8.cs:551–566` discards executions unless the order is already Filled. Earlier partial entry fills do not reach AttachProtection. Preserve per-execution quantity accounting/protection from older shells; no Filled-only gate.
- **Gap — risk floor:** `FVG_Duo_NT8.cs:523–545` clamps risk sizing to at least one contract and falls back to USD 100000 when account retrieval fails. Budget below one-contract loss still trades; metadata/account failure is not permission to invent capital.
- **Gap — startup/ownership:** `FVG_Duo_NT8.cs:204–271,480,603–625` has no explicit ImmediatelySubmit/reconciliation branch, no durable owned-order evidence and static FVG_/SL/TP names. Compilation and core replay do not establish restart safety. Do not transplant unmanaged mechanics blindly into this managed shell; use documented managed-order semantics plus explicit instance identity.
- **Gap — request/model divergence:** `FVG_Duo_NT8.cs:473–478,603–615` can skip entry on sizing/position state or clear rejected handles without notifying/reconciling the model. Trace core intent commitment and failed submission before reuse.
- **Source limitation — close:** `FVG_Duo_NT8.cs:495–501` submits managed exits alongside managed protection. Native managed-engine cancellation behavior must be verified; unmanaged double-exit conclusions cannot be asserted from these lines alone.
- **Gap — failure handling:** `FVG_Duo_NT8.cs:603–615` supplies no explicit rejected-stop recovery/alert. NT8 default RealtimeErrorHandling may stop/cancel/close; this review did not verify it against partial fills or restart.

Verdict: parity-tested core, not a safe live-shell reference. Preserve original evidence; no source changed.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 4. NT8 RBE

Root: NT8 Strategies root, `1. RBE_NT`.

- **Preserve:** `RangeBreakoutNT8.cs:691` ImmediatelySubmit; `1321–1350` serializes recovery/order/execution processing through recoveryStateGate.
- **Preserve:** `3457–3555` requires connected broker evidence, matches owned order name/signal/ID lineage, deduplicates execution IDs and fails on missing/unallocatable executions instead of assuming account net is owned.
- **Preserve:** `3560–3570` adopts a broker stop only as a tightening of recovered stop and restores cost-covered state from actual accepted stop.
- **Open:** remaining NetOrderUpdate/NetExecutionUpdate/NetFail close and seed paths not exhaustively traced; same-side shared-account allocation and finalization require follow-up. Source recovery design is not runtime certification.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 5. NT8 VaultBreak

Root: NT8 Strategies root, `3. Index Book\1. VaultBreak_NT`.

- **Preserve:** `VaultBreakNT8.cs:4044–4061` owned-prefix execution filter, execution-ID deduplication and exact signed ownedNet accounting.
- **Preserve:** `4063–4098` creates an independent named leg/OCO stop/target for each entry execution quantity; validates actual-fill geometry/risk rather than waiting for full entry order completion.
- **Preserve:** `2977–3005` repair waits for missing request acknowledgements, Unknown/CancelPending/CancelSubmitted state and execution catch-up. `3048–3065` allocates fresh repair names/OCO IDs.
- **Preserve:** `3905–3951` close waits until entry/protection terminal state and executions are reconciled before market close; duplicate close waits for pendingCloseFinal/pendingCloseExecuted.
- **Policy conflict, not silently approved:** `3919–3951` cancels protection before market close, creating an interval with no resting stop after cancel confirmation. Avoids double exit but conflicts with absolute continuous-stop requirement. Resolve explicit platform-safe close policy; never label this zero-naked-interval behavior.
- **Preserve with limitation:** `4133–4154` suspends on OCO overfill/partial exit and cancels tracked nonmarket orders at owned flatness. Whole-account owned-prefix generation sweep and late callback evidence still require dedicated validation.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 6. NT8 SigmaBreakout

Root: NT8 Strategies root, `3. Index Book\7. SigmaBreakout_NT`.

- **Preserve:** `SigmaBreakoutNT8.cs:2924–2975` persists pending request before submission; recovered orders use Account.CreateOrder/Submit and are tracked before send.
- **Preserve:** `3842–3878` owned-prefix/execution-ID accounting, actual-fill geometry checks and per-execution named stop protection.
- **Preserve:** `3899–3905,3944–3951` partial exit initiates reconciliation; opposite-band flip reopens only after old exposure/orders settle and cutoff remains eligible.
- **Preserve:** `3970–4014` close waits for terminal orders/execution catch-up and exact owned-position consistency; no retry from mere elapsed time.
- **Policy conflict:** `3392,3859–3890` SlPct=0 permits tracked exposure with no configured broker stop. This is actual optional model behavior, not compliance with mandatory resting-stop invariant. Preserve awareness; explicitly approve policy or reject deployment, not silently add a stop and claim unchanged model parity.
- **Policy conflict:** `3984–4014` same cancel-before-market-close protection gap as VaultBreak.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 7. NT8 OpeningShockContinuation

Root: NT8 Strategies root, `3. Index Book\6. OpeningShockContinuation_NT`.

- **Preserve:** `OpeningShockContinuationNT8.cs:3641–3658,3663–3698` filters owned executions, deduplicates IDs, accounts signed quantity and protects each entry slice with unique OCO stop/target based on actual fill and signal range. Actual cash risk breach suspends and starts close; not deferred until complete order fill.
- **Preserve:** `2763–2815` records pending recovery request before send; `2576–2589` protection repair waits for broker readiness, position consistency and execution catch-up.
- **Preserve:** `3598–3612` persists liquidation-only/low-net-liquidating-value restriction before recovery fault; no blind request retry. `3621–3635` rejected close disables close drive and invokes protection repair.
- **Gap:** `3614–3617` rejected recovered-protection request calls RecoveryBlock and returns. This branch itself provides no replacement stop or close; remaining accepted protection and operator alarm need runtime proof. Do not equate fault/block with protected exposure.
- **Policy conflict:** `3516–3527,3535–3554` cancels protection and waits for terminal execution evidence before market close. Prevents duplicate exit but creates resting-stop gap; same unresolved close policy as VaultBreak.
- **Open:** recovery callbacks, timer/subscription cleanup and complete all-generation flat sweep still require lifecycle tests. No incident/soak claim from code alone.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

### 10. NT8 FlashTriggerORB

Root: NT8 Strategies root, `3. Index Book\8. FlashTriggerORB_NT`.

- **Preserve:** `FlashTriggerOrbNT8.cs:2883–2934` write-ahead pending request; `3759–3806` owned execution deduplication, exact signed quantity, per-slice OCO bracket and cumulative actual-fill risk check. `3815–3820` partial exit initiates close; completion waits for flat owned exposure, no pending entry and settled/caught-up orders.
- **Preserve:** `3861–3914` persists close intent and waits for order/execution settlement before market close. Same-side ProductExposure policy at `3922–3930` is an explicit shared-account allocation design, not permission to adopt netted totals.
- **Policy conflict:** `3883–3913` cancel-before-market-close gap remains. `3778–3808` permits no-stop/no-target mode through RequiresStopProtection/RequiresTargetProtection; applicable configured model must be verified before mandatory protection verdict.
- **Open:** no direct GetRealtimeOrder call found in this entry source. Recovery may deliberately map by persisted broker IDs/names; lack of that symbol alone is not a defect. Prove mapping under historical-to-realtime transition and native callback timing.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 12. NT8 NQPrecisionBot

Root: `3. Index Book\5. NQPrecisionBot_NT`.

- Preserve `NQPrecisionBot.cs:3681` onward: owned-prefix execution processing, ID deduplication at `3688`, quantity-based brackets and actual-fill risk checking. Broker recovery scans `Account.Orders:2481–2483`; do not replace with cached handles only.
- Risk `3860` onward: settlement-gated close cancels owned nonmarket orders before market exit. No continuous resting-stop claim during that interval.
- Preserve model-specific time-close and entry-price recalibration; shared fix must not replace deadline with generic session close.
- Follow-up: recovered account-order transport versus native strategy transport, close rejection and remaining quantity under sliced fills.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 15. NT8 OvernightBiasRangeBreakout

Root: `3. Index Book\3. OvernightBiasRangeBreakout_NT`.

- Preserve `OvernightBiasRangeBreakoutNT8.cs:3968–4020`: execution-ID deduplication, per-slice protection, cumulative actual-fill risk and owned quantity.
- Preserve `2771–2779`: missing acknowledgement/Unknown/cancel-pending protection repair waits. `2538–2540` scans broker orders; state alone is not broker proof.
- Risk `4114–4158`: cancels nonmarket protection and waits for terminal execution catch-up before market close; explicit naked interval policy remains unresolved.
- Follow-up: late rejected repair, concurrent same-direction allocation, replay clock and every recovery bracket generation.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 19. NT8 OpenDrive

Root: `3. Index Book\4. OpenDrive_NT`.

- Preserve `OpenDriveNT8.cs:479–522`: durable stop intent after exact owned execution reconciliation, account transport tracks created order before send; `681–683` routes live execution through serialized callback/maintenance.
- Preserve `540–559`: durable account restriction before fault; retries are not permission to ignore broker denial.
- Risk `524–538`: recovered account transport cancels stop then waits; native managed transport uses ExitLong/ExitShort with managed stop. These are different close semantics; neither can inherit other's test result.
- Gap `627`: minimum-one quantity clamp needs budget-path review; cannot label all risk sizing safe from this reference. `587` capital floor also changes sizing contract.
- Gap `555–559`: rejected owned protection only latches fault at this branch. Demonstrate retained valid stop or explicit safe close; log/fault alone is not protection.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 21. NT8 TuesdayTurnaround

Root: `3. Index Book\10. TuesdayTurnaround_NT`.

- Preserve `TuesdayTurnaroundStrategy.cs:528–529`: historical handles remapped through GetRealtimeOrder. `1067` onward separate owned broker recovery; `852–856` deliberately bypasses normal execution handler in BrokerLive mode.
- Preserve late-fill news fence `866–870,882–888`; a cancelled entry can still fill and needs owned close handling.
- Risk non-BrokerLive `859–863`: each entry slice overwrites price/time rather than weighted accumulation; final exit logging only at flat `890–902`. Live broker path must be assessed separately; do not report this as its behavior.
- Follow-up: stop changes, exact remaining protection after rejected close, fee accumulation and historical/live mode equivalence. Native managed SetStopLoss behavior not equivalent to unmanaged OCO mechanics.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 22. NT8 TokyoCoil

Root: `2. TokyoCoil_NT`.

- Preserve `TokyoCoilNT8.cs:345–354`: remaps historical order handles. `1808–1824`: durable restriction/recovery routing and journal-owned tracking.
- Preserve `1850–1869`: execution-ID deduplication, owned-prefix filter and signed quantity; opposite-direction partial OCO race explicitly faults/emergency-closes `1879–1887`.
- Risk: recoveryBlocked branch dispatches reconciliation rather than processing ordinary execution; prove no execution is lost across transition and rejection.
- Follow-up: DriveClose/DriveEmergency protection overlap/cancel settlement, restoration of multiple sleeve quantities, timers and shutdown release. Direction exposure registry is not exact ownership proof by itself.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL SOURCE REVIEW — not current runtime certification; review date 2026-11-14.

## 25. NT8 VWAPPullback

Root: `3. Index Book\2. VWAPPullback_NT`.

- Preserve `VWAPPullbackNT8.cs:3752` onward execution-ID deduplication `3759`, per-slice quantity, actual-fill budget and named owned brackets; broker orders included via `2524–2526`.
- Risk `3902` onward settlement-gated cancel-before-market-close has same unprotected interval conflict.
- Preserve actual-fill/model-specific VWAP entry and management geometry; no generic Sigma/Flash trail substitution.
- Follow-up: missing/rejected repair, ownership claims on restart, all active generations at finalization and no-tick supervision.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 29. NT8 NQ_ORB

Root: `Others\NQ_ORB_NT`.

- Preserve `NQ_ORB_Strategy.cs:226–238`: quantity-bearing fill capture and flat-gated ledger exit; `292–294` native managed protection configured before entry.
- Gap `193–217`: only entry cancellation/rejection recorded; no explicit stop/target rejection recovery at this handler. Verify native RealtimeErrorHandling and owned protection behavior rather than transplant unmanaged code.
- Risk `220–238`: no execution-ID deduplication at this callback; exact entry/exit accumulation requires replayed callback test. Static signal scope/restart evidence not certified.
- Preserve cutoff late-fill test intent `NQ_ORB_SelfTest.cs:164` onward; test presence is not fresh execution proof.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 30. NT8 CRT

Root: `Others\CRT_NT`.

- Defect `CRT_Execution.cs:124–130`: unmanaged stop and target use empty OCO IDs. Both may survive/fill independently; needs fresh per-generation OCO plus remaining-quantity and terminal cancellation proof.
- Defect `CRT_Strategy.cs:575–591`: bracket created only after full entry OrderState.Filled; earlier partial exposure unprotected by this branch.
- Defect `607–641`: any matched exit execution computes PnL using full trade.Contracts, cancels sibling and removes entire trade. Partial exit leaves residual exposure without tracked state. Use actual execution quantity and confirmed remaining exposure.
- Gap `723–738`: protection orders are excluded from FindTradeByOrder; stop/target rejection does not reach entry-only rejection branch. Sibling cancellation `656–660` accepts only Working/Accepted, ignores other active states.
- Correction: entry executions are NOT processed as exits—FindTradeByExecution matches only tracked SL/TP. Defect is first partial exit retirement, not entry misclassification.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 31. NT8 VAE

Root: `Others\VAE_NT`.

- Preserve documented sliced-fill fix comments `VAE_Live.cs:829–837` and weighted EntryQty/ExitQty `846–882`; fixes first-execution-is-entry assumption.
- Defect/risk `839–842`: classifies entry from callback marketPosition Long/Short, not owned order action. Partial long exit can report Long while residual long remains and be added to EntryQty. Distinguish owned entry versus exit by order/action/lineage, not remaining position side.
- Gap `945–950`: rejection only clears unfilled record; no explicit protective rejection recovery. No callback execution-ID fence in traced path.
- Native managed stops at `682,732,809` need actual remaining-quantity and rejection validation. Preserve profile/session behavior and calibration; do not replace VaeProfile with arbitrary volume approximation.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 32. NT8 SPR

Root: `Others\SPR_NT`.

- Preserve `SPR_Live.cs:2022–2074`: filled-position flat gate, scoped managed stop/target names and retained non-null handles; all-generation prefix sweep `2686–2747`.
- Defect/risk `2153–2154`: same callback-marketPosition entry classification as VAE; partial exit can retain Long/Short and be misbooked as entry. Verify owned action/FromEntrySignal plus quantities.
- Risk `2102–2112`: unknown execution attributed FIFO to oldest live setup; this is logged allocation decision, not proven foreign ownership. Shared-account executions must not be guessed into owned ledger or trigger protection changes.
- Gap `2073–2074`: ProtectedQty advances when either stop OR target handle exists; target-only result is not resting-stop proof.
- Preserve documented setup-vs-lane attribution fixes. Rejection/partial shrink handling and sweep must be tested with broker callbacks; source comments alone do not prove invariant.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 33. NT8 Scalp

Root: `Others\Scalp_NT`.

- Preserve `Scalp_NT_Execution.cs:636–661`: all-generation owned-prefix sweep at trade close, with intentional still-armed pending-entry exemption. Exemption is model/user policy, not orphan exit exemption.
- Defect/risk `714–720`: sends cancellation then clears handles/IDs immediately; replacement bracket can overlap still-live old leg before terminal cancellation. Keep generations tracked until settlement.
- Gap `733–734`: through-market stop moved farther away to broker-valid side; changes actual risk/geometry. Explicit skip/close/approved re-price policy required.
- Gap `749–752`: missing stop logs and returns with exposure; no fail-safe close here.
- Risk `970–998`: side/flat gate and quantity cap exist, but drops record on divergence while only cancelling target; market fallback cancels target without settlement. Preserve live stop and verify earlier stop-to-market branch before sending second exit. Whole method requires event-interleaving test.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 34. NT8 NR4

Root: `Others\NR4_NT`.

- Gap `NR4_Strategy.cs:639–645`: tracks entry handles without rejection/error recovery.
- Gap `654–689`: each entry slice rewrites single row/visual; requested entry retained rather than weighted actual fills.
- Defect `NR4_Exit.cs:12–15`, `NR4_Strategy.cs:692–697`: any nonentry execution finalizes visual whenever _filled; no partial-exit remaining-quantity condition in helper. Ledger/cleanup continuation requires same quantity-safe gate.
- Preserve explicit `final_minute_open_approximation` exit policy; not exact source-boundary native execution. Do not silently equate approximate timing with parity.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 35. NT8 WayWard

Root: `Others\WayWard_NT`.

- Preserve documented 2026-09-03 replacement-bracket orphan fix `WayWard_Execution.cs:983–1027`, broker order relinking/remap `706–720`, live account flat gate `904–910` and instance prefix ownership.
- Defect/risk `933–966`: if stop active but ModifyInFlight, quote unavailable, or ChangeWorkingOrder throws, control can fall through to new market close while old stop remains active. Stop-to-market intent is not cancellation/terminal evidence; forbid second exit until old exit settles.
- Risk `908–910`: quantity capped only when account side matches trade; opposite-side divergence needs block/alarm, not uncapped exit submission.
- Preserve all-generation sweep and fresh OCO design; they do not cure second-exit fallback before flatness. Broker may reject a through-market stop modification; acceptance cannot be assumed.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 36. NT8 ORB

Root: `Others\ORB_NT`.

- Defect/risk `ORB_Strategy.cs:3785–3803`: cancels entry/SL/TP then submits market close without terminal cancellation/execution catch-up. Late bracket or entry fills can reverse/resize exposure.
- Defect `3816–3825`: cancels orders, submits flatten, clears every active slot/snapshot and logs FLATTENED before fills establish flatness. Preserve pending-close ownership until reconciliation.
- Policy conflict `3775–3795`: intentional signed per-slot allocations permit closing an internal leg even when account net flat/opposite. Generic account-flat guard would alter this model. Requires formally approved allocation policy and exact owned executions; not universal account-flat mandate by code transplant.
- Risk `ORB_Execution.cs:338–403`: static signal/OCO helpers are not per-instance identity. Confirm active use before changing legacy helper; distinguish dead helper from runtime shell.
- Preserve termination intent to cancel entries but leave owned SL/TP; exact prefix/ownership and restart adoption remain gates.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 37. NT8 ORB MarketExec

Root: `Others\ORB_MarketExec_NT`.

- Policy exception `ORBMarketExecNT8.cs:972–1007`: explicit Account.Flatten across account instruments. Never reuse as generic owned-strategy close; operator must approve account-wide behavior.
- Managed SetStopLoss `888` before entry `894–896` preserves platform-managed protection semantics; flip `809` onward and OnExecutionUpdate `430` require separate late-fill/rejection proof.
- Follow-up: account-wide blackout defaults, repeated close requests, static signals and shared account isolation. No native OrderUpdate rejection path located during source reconnaissance; do not infer safe rejection from managed configuration.


<!-- origin: README.md#historical-review-context -->
> HISTORICAL / EXCLUDED — no remediation authorized; review date 2026-11-14.

## 41. NT8 ATRBandReversion

Root: `Others\ATRBandReversion_NT`.

- Preserve entry handle remap `ATRBandReversion.cs:150`, cancellation/replacement waits for terminal state `306–312` and native preconfigured stop `500` before entry `505`.
- Gap `316–341`: Filled-only execution handler omits earlier slices from trace/quantity/recenter; tradeFilledQuantity becomes final callback quantity, not necessarily entire filled order quantity. Native pre-entry stop may protect slices, so do not call all earlier exposure unprotected.
- Gap `288–313`: only ATRLong entry order processed, no explicit stop/target rejection handling in this callback.
- Follow-up: actual weighted entry/quantity, visual and cost parity, replacement cancellation late-fill races and native stop rejection behavior.

## Unattended workflows (no NinjaTrader, no GUI)

NinjaTrader has no command-line compiler and no command-line backtest, and this machine has no
`NinjaTrader.Cbi.dll` to build the shell against. Everything below therefore splits the strategy in
two, and only the second half needs the terminal.

| Layer | File | Runs where |
|---|---|---|
| Decision core | `<Strategy>_NT/<Name>Core.cs` — platform-free, no `Strategy` type | `dotnet` (Windows/Linux/macOS) |
| Platform shell | `<Strategy>_NT/<Name>_NT8.cs` — orders, OCO, visuals, recovery | NinjaTrader only |

**Why the split is mandatory, not stylistic.** Any file that references
`NinjaTrader.NinjaScript.Strategy` can only be compiled inside NinjaTrader. Keeping the decisions in
a platform-free core is the only way to test them unattended. A console `Program.cs` must never be
placed under `Documents/NinjaTrader 8/bin/Custom/**` — NinjaTrader compiles every `.cs` below that
root into `NinjaTrader.Custom.dll`, so test drivers belong in `Building & Testing/engine/**` or a
project `tests/` folder.

### Build and run the core replay

The strategy ships as **one** `.cs` file. The core lives inside it between
`// >>> FVG-CORE-START` and `// <<< FVG-CORE-END`; `extract_core.py` turns that region into a
standalone compile unit, so the harness always compiles the shipped code and there is no copy to
drift. One command does extract + build + replay:

```
python engine/nt8/run_replay.py \
  --csv "CME Data/OHLC/NQ/NQ_1m_continuous.csv" \
  --warmup-start 2018-01-02 --start 2019-01-01 --end 2026-11-01 \
  --out "Other/FVG Duo/tests/nt8/core_replay_2019_20261101.csv"
```

`--strategy <path>` overrides the default strategy file, so the same harness drives any NT8
strategy that carries the two markers.

The harness loads 1-minute bars, resamples to the 10m/15m series the core asks for through
`IFvgDuoHistory`, calls `OnM1Open` at every bar open, then applies adverse-first stop/target fills
(a gap through the level fills at the open). Output is the same ledger shape as the Python oracle,
so `tests/parity/diff_oracle_vs_nt8.py` diffs it directly.

Full 2019–2026 NQ run: **2 m 48 s** over 5,054,891 bars. Latest result: entries 1362/1362 matched,
exits 1342/1362 on the same minute, exit reason 1347/1362.

### What still needs the terminal

Order submission, OCO/protection, partial fills, restart reconciliation and broker-accepted
slippage live only in the shell. Their *policies* are covered headlessly by
`Other/FVG Duo/tests/nt8_fill_risk/`; the transport itself stays a native-run gate.

### Core contract for portable engines

A strategy core that must run on EdgeOS, in this repo, and on any machine should expose exactly
this surface:

```csharp
interface IHistory { void GetCompletedBars(int minutes, DateTime from, DateTime to, List<Bar> dest); }
void OnBarOpen(DateTime nyOpen, double open, int sessionEndMinute, IHistory h, List<Action> out_);
```

Rules: every timestamp is a **New York wall-clock bar open**; the host owns platform-to-NY
conversion; the core never touches orders, money or the chart; the host mirrors fills back into the
core's position fields. That is the whole portability contract, and it is why one 664-line file can
be replayed by `dotnet`, mirrored by the MQL5 engine, and checked against the Python oracle.


## Failure modes found in production (FVG Duo NT8, 2026-11-20 to 11-22)

Every item below cost at least one owner compile+backtest cycle. Ordered by how much time it burned.

### 1. A guard that adopts a position it does not own pins the lifecycle forever

Adding "if the account shows a position, close it" outside the book's ownership evidence looked
like safety. It was not: `BeginClose` on a book with `OwnedQuantity == 0` left the book in a
closing intent, the transport guard then refused every entry, and the run produced 10 trades
instead of 1407 with an `[ORPHAN]` storm.

**Rule:** the book is the only thing allowed to originate a close. A session-end sweep may act only
on positions the book already owns. If account and book disagree, log it and hold; never improvise
a close to make them agree.

### 2. Never return silently on an exit fill

`OnExitExecution` matched an order name to a slice role and returned when the match failed. A fill
carrying our own prefix that did not name a live slice was discarded: `OwnedQuantity` stayed at 1
after the account went flat, `CompleteFinalization` could never satisfy `OwnedQuantity == 0`,
`_book` stayed non-null, and `ApplyEntry` rejected every later entry as "lifecycle not flat".

**Rule:** an owned-prefixed exit fill must always reduce owned quantity, matched by role else FIFO.
A discarded fill is invisible in the log and looks exactly like a strategy that stopped signalling.
It cost four diagnostic cycles.

### 3. Instrument the gate, not the code below it

The first diagnostic went inside `CompleteFinalization`, which is only called when the finalize gate
passes, so it printed nothing, ever. That run was wasted.

**Rule:** put the print where the condition is evaluated. Print its operands, one line per distinct
combination, not one line per tick:

```
[FVG_DUO][FINALIZE] still open: owned=1 settled=True account=0
```

That form finally identified the bug: the cycle repeated identically for every trade.

### 4. `BarsArray[bip].Count - 1` is not "the next bar"

In `OnBarUpdate` the secondary series' `.Count` is the whole loaded history, so clamping with
`Math.Min(CurrentBars[bip] + 1, BarsArray[bip].Count - 1)` reads a bar that has not happened. Use
`CurrentBars[bip]`. If an event appears one bar late, prove the cause; do not widen the index.

### 5. A platform flatten can hide a missing session-end bar

283 of 1407 trades exited at 16:59 instead of the intended 16:00. The core was correct: on those
days the 16:01 M1 bar was absent, so `tod >= sessionEndMinute` was never evaluated and the platform
session close ended the trade an hour late. A matched-trade count does not show this.

**Rule:** after any parity run, tabulate exit minutes, not just matched pairs:

```python
t = pd.to_datetime(ledger["exit_bar"]).dt.strftime("%H:%M")
print(t.value_counts().head(8))
```

A healthy strategy shows one dominant intended close (16:01, plus 12:59/13:14 on half days). A spike
at 16:59 means the strategy is not closing and the platform is doing it for you, which in live is an
hour of unintended exposure per trade.

### 6. A green core replay does not mean the shell is correct

`extract_core.py` covers only the model namespace between the FVG-CORE markers. The book,
transport, recovery and shell live outside them. For two days the core replay matched 1362/1362
entries while the native strategy took 10 trades.

**Rule:** core-replay green and native green are two separate gates. Nothing about a core pass is
evidence about order plumbing. Say which gate passed in every handoff.

### 7. Delete diagnostics; do not mute them

Debug scaffolding (`[FINALIZE] still open`, per-fill `[ORPHAN]`, `NoteFinalizeStuck`, the dead
`_finalizeStuck` field) is removed once it has done its job. What stays is rate-limited by the state
it reports, not by a flag: a divergence line now needs the same pair on three consecutive lifecycle
drives, so normal fill/account skew is silent while a real strand still prints.

### 8. Reverting is not progress; the ledger is

Two fixes were applied and reverted, each justified by "it compiles and the log looks better".
Compile-clean is not evidence. The acceptance test is always the same:

```
journal rows == previous accepted run        (1407)
matched / oracle-only / nt8-only             (1406 / 13 / 1)
net delta + median per trade                 (-3270 / -10.00)
exit-minute histogram                        intended close dominant
```

If a change does not move those numbers or explain a named residual, it is not done.
