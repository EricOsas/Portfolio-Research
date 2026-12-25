# LIVE-VALIDATION-AND-MAINTENANCE — Forward, Demo and Actual Account Evidence

Historical validation tells you whether a strategy worked in the past. This document tells you whether it is still working now, in a real account, with real money. It is a companion to the Validation SOP, not a replacement: the SOP's gates still stand, and this layer adds the day-to-day monitoring on top.

**Version:** 1.0  
**Date:** 2026-12-17  
**Owner:** Eric  
**Companion standard:** [Validation SOP v2.4](VALIDATION-SOP-v2.4.md)  
**Companions:** [Live Runlog Template](LIVE-RUNLOG-TEMPLATE-v1.0.md), [Research MODEL](MODEL-TEMPLATE-v2.4.md), [Research RUNLOG](RUNLOG-TEMPLATE-v2.4.md)  
**Scope:** after historical research has qualified a frozen strategy for forward/demo testing, through demo validation, authorized live deployment, routine maintenance, incident handling, strategy/book review and retirement.

This document defines the operating and evidence process. It does not replace the historical Validation SOP, rewrite its thresholds, or grant EdgeOS authority to trade or control terminals.

---

## 1. Purpose and authority

The historical Validation SOP v2.4 answers: *does this exact strategy implementation/configuration have sufficiently credible historical evidence to progress to forward testing?*

This standard answers: *does the exact implementation/configuration deployed in this exact terminal/account continue to behave as expected, remain operationally healthy, respect its account/firm constraints, and justify continued use?*

Use the two standards together:

1. Complete the applicable historical gates in Validation SOP v2.4.
2. Complete native platform parity to the level required by Stage 7.
3. Run the appropriate demo/forward lane in Stage 8.
4. Record an approved deployment identity before placing the version on an actual account.
5. Maintain separate live evidence, daily reconciliation, weekly replay/parity, risk reviews and book reviews under this document.

A historical PASS is eligibility evidence, not a guarantee of live profitability or permission to deploy. A profitable live week does not repair a failed historical gate. A live account result does not rewrite the historical model or convert a consumed period into clean OOS/HOLDOUT evidence.

### 1.1 Governing precedence

When documents disagree:

1. Owner hard constraints and explicit current instructions govern.
2. Validation SOP v2.4 governs historical validation, research trials, one-shot periods, statistical gates and Stage 5/5b definitions.
3. This document governs forward/live evidence and maintenance.
4. The exact account/prop-firm rule version governs account-specific limits, when verified.
5. The strategy MODEL, platform implementation record, deployment manifest and account mapping supply exact strategy/deployment facts.
6. A journal, screenshot, EA log or AI explanation is supporting evidence, not a replacement for a missing manifest or source record.

Do not introduce new historical thresholds in this document. Where this document refers to a gate defined by v2.4, use the exact v2.4 rule and cite the relevant Run ID.

### 1.2 Boundaries

- Historical research, forward simulation and broker-recorded execution are separate evidence lanes.
- Demo execution is not actual-money execution.
- Python live-forward signal P&L is simulated signal P&L, not broker-filled P&L.
- MT5 evidence does not prove NT8 behavior, and NT8 evidence does not prove MT5 behavior.
- A successful terminal load or a profitable period does not prove per-trade parity.
- An EA's internal log does not replace broker order/deal history.
- Broker account totals do not establish strategy attribution.
- A strategy-level pass does not prove that a particular book fits a particular account or prop product.
- EdgeOS is read-only for account monitoring. It does not place, modify or close live orders, restart trading terminals, attach/detach EAs, change risk settings or deploy binaries.
- No automated exposure reduction, disable, flatten, repair, version promotion or account mutation is authorized by this standard. Native EA controls operate only under their own approved implementation and account rules; EdgeOS records and explains evidence.

---

## 2. Evidence lanes and independent verdicts

Every observation and report must identify what it proves.

| Lane | Evidence | Permitted conclusion | Cannot prove |
|---|---|---|---|
| Historical Search / IS | Frozen Python research run on eligible IS data | Historical discovery and selection evidence | OOS, live fills or future performance |
| Historical OOS | One-shot frozen-config OOS run | Historical out-of-sample gate result | Actual broker fills or current health |
| HOLDOUT | One-shot frozen-config holdout after eligibility | Final isolated historical test | A reusable tuning sample |
| Python live-forward | Signals generated from a forward-updating source | Forward signal behavior under declared feed cadence and modeled costs | Broker execution, spread/latency or actual fills |
| MT5 demo forward | Native MT5 demo orders/deals and terminal logs | Behavior on that demo server/build/config | Live account fills or another broker's behavior |
| NT8 sim/demo forward | Native NT8 simulator/demo evidence | Behavior in that NT8 environment | MT5 or broker live fills |
| Broker-recorded execution | Actual broker order/deal/fill records and reconciled account observations | What the account actually executed and realized | Clean historical validation or a full strategy attribution when mapping is incomplete |
| VPS/runtime health | Terminal state, connection, process, EA load, resource and restart observations | Operational continuity and fault evidence | Strategy edge or profitability |
| Account/firm compliance | Verified equity/balance, rule version, daily reset, drawdown and other rule inputs | Account-specific allowance and compliance assessment to the available precision | Compliance when intraday/floating/statement fields are absent |
| Book-level outcome | Jointly time-aligned strategy/account outcomes under real sizing and rules | Combined book exposure and risk estimate | Independent strategy quality or cross-account fungibility |

Do not blend lane labels. Store separate rows, statuses and charts even when the user selects them together for comparison.

### 2.1 Four separate verdict dimensions

Every deployment should have independent statuses for:

1. **Historical eligibility:** v2.4 stage verdicts for the exact strategy/version/config/feed.
2. **Implementation parity:** platform code, signal, order and trade parity status.
3. **Forward/live observation:** sample size, elapsed time, actual-vs-reference behavior and uncertainty.
4. **Operational/account state:** terminal health, account reconciliation, firm constraints and current exposure.

Do not collapse these into one pass badge. A deployment can be operationally healthy but statistically weak; statistically promising but operationally degraded; profitable but unreconciled; or parity-correct but unsuitable for an account's limits.

---

## 3. Lifecycle and state model

Keep strategy research status, implementation status, deployment state and account state separate.

### 3.1 Research-to-live lifecycle

| State | Entry condition | Exit condition |
|---|---|---|
| `HISTORICAL-RESEARCH` | MODEL and data work in progress | Required SOP historical gates completed or candidate rejected |
| `PORT-ELIGIBLE` | v2.4 requirements for a native platform port are met | Exact native implementation is built, tested and identified |
| `PARITY-PENDING` | Native implementation exists; required parity evidence incomplete | Stage 7 verdict recorded |
| `DEMO-READY` | Historical gates and applicable parity gates pass, or a clearly approved limited diagnostic lane is declared | Demo deployment identity and preflight complete |
| `DEMO-FORWARD` | Exact build/config is running in a named demo/sim account | Forward sample floor and review are complete, or a fault/logic change restarts the sample |
| `LIVE-ELIGIBLE` | Historical, parity, forward and account/book checks support progression | Owner authorizes the specific live deployment |
| `LIVE-VALIDATION` | Specific version is running on the authorized real account; evidence capture is active | Sample review accepts, restricts, pauses or rejects it |
| `LIVE-STABLE` | Required live observation and operational checks are current and acceptable | Drift, incident, version change or account/rule change moves it to another state |
| `WATCH` | A measured warning exists but no hard constraint is known to be breached | Evidence resolves, worsens or remains stale |
| `RESTRICTED` | Owner-approved operating restriction is recorded, e.g. one sleeve disabled in the terminal by the owner | Restriction lifted by owner after evidence review |
| `PAUSED` | Owner/native terminal has stopped new activity or the deployment is intentionally suspended | Recovery checks and explicit owner approval |
| `RECOVERY` | A documented fault or state divergence needs controlled restoration | Exact deployment identity and state are reconciled and a fresh validation window begins |
| `REJECTED` | Strategy or implementation fails a required gate or exhibits an unacceptable unresolved defect | New strategy/version and fresh applicable gates |
| `RETIRED` | Deployment is intentionally ended; no new activity should occur | Terminal/account record is archived; never reused as an active status |

The state labels are process vocabulary, not automatic terminal commands. EdgeOS may calculate and display a proposed state; it must not perform the state change on a trading account.

### 3.2 Events that create a new review identity

Create a new deployment or review revision when any of these change:

- EA/strategy binary, compiled artifact, source commit or dependency.
- Inputs, `.set`, chart profile or actual per-chart `.chr` values.
- Account, broker, trade server, terminal installation or platform build.
- Symbol/suffix, contract specification, leverage, margin mode or account currency.
- News/calendar source or behavior, time/session clock, DST interpretation or reset boundary.
- VPS, machine, operating environment, terminal restart/recovery or state-file format.
- Strategy logic, sizing model, stop/target/trailing behavior, execution guard or order ownership key.
- Prop product/rule version, payout cycle, drawdown basis or firm reset time.
- Data feed, data revision, tester model, spread/fill assumptions or cost model.

A new deployment identity does not always require a full historical retest. Use SOP v2.4 change classification to determine affected gates. Never reuse old parity evidence across a binary/config/data/account change without showing why the tested assumptions remain identical.

---

## 4. Deployment identity: the minimum required record

A live review is invalid until the deployment can be identified. Record the actual loaded environment, not what a manifest or published `.set` file was intended to contain.

### 4.1 Identity chain

**Strategy → Implementation → Version → Config → Deployment → Terminal → Account → Orders/Deals → Reconciliation.**

The linked research chain remains:

**Strategy → Implementation → Version → Config → Run → Feed/Data revision → Validation result.**

The two chains link where evidence supports the mapping; they do not merge into one ledger.

### 4.2 Deployment manifest fields

| Group | Required fields |
|---|---|
| Strategy | Strategy ID, name, hypothesis/model version |
| Implementation | MT5/NT8/Python identity; source commit/hash; implementation version |
| Artifact | Exact binary/file name, binary SHA-256, file size, build timestamp/toolchain where known |
| Configuration | Config ID/hash; `.set` hash; actual chart-profile/`.chr` hash; parsed effective inputs per chart |
| Terminal | Platform/build; terminal installation identity; VPS/host label held privately; server timezone/clock |
| Account | Private account reference; firm/product; demo/live flag; base currency; leverage/margin mode; verified rule-set revision |
| Deployment | Deployment ID; installed/activated time; deployment actor; prior version; rollback artifact; approval reference |
| Strategy routing | Symbol/suffix; timeframe; magic/comment/tag; per-chart ownership; position/order ownership rules |
| Risk | Native sizing formula; actual lot/contract; stop/target/trailing behavior; account constraints; current owner-approved book allocation |
| Market dependencies | Quote/source identity; sessions; clock/DST; news feed/calendar revision; required WebRequest/permissions |
| Evidence | Source manifests; logs captured; statement/export coverage; latest sync/observation; checksums; known gaps |

Do not place broker passwords, investor passwords, API keys, 2FA codes, session tokens or private connection strings in the manifest.

### 4.3 Actual loaded inputs outrank intended files

A `.set` file is not proof of the input values running on every chart. A terminal may override only some fields through chart profiles; different charts may hold different values. A weekly review must parse and save the actual loaded input snapshot for every deployment instance.

Minimum comparison:
- Published/recommended set.
- Actual per-chart `.chr` or terminal input values.
- Effective input values read from the running instance where the platform exposes them.
- Source-code defaults.
- Actual loaded binary hash.
- Repository binary/source hash.

Every difference is explicitly classified. Never assume a missing `.set` field was reset to the source default. Never assume a terminal uses the repo's newest `.ex5`/compiled DLL.

---

## 5. Preflight before each demo/live observation window

Preflight is an evidence check. The owner or authorized operator remains responsible for any terminal change.

### 5.1 Environment and account identity

Verify and record:
- Correct broker, exact trade server and account reference.
- Correct demo/live classification and firm/product.
- Correct terminal installation and platform build.
- VPS clock and broker server clock; offset and DST state.
- Terminal connected, trade permissions and symbol subscription.
- No unexpected parallel terminal/session or unauthorized account login.
- Account currency, balance/equity, leverage, margin mode and verified rule version.
- No unowned orders, positions or pending orders; unresolved items remain visible.

For deployment or rearm, complete the target-account recheck in the [contract spec checklist](BOOK-CONTRACT-SPEC-CHECKLIST.md) for every execution instrument. Log the evidence before enabling trading; missing, stale or mismatched specs block release.

### 5.2 Strategy/EA configuration

Verify:
- Expected chart set, symbol, timeframe and EA identity.
- Exact binary hash on the terminal.
- Exact effective inputs for every chart.
- Magic/comment/tag uniqueness and mapping to the exact deployment.
- Intended sizing and minimum/maximum lot behavior.
- Stop/target/trailing and no-stop behavior exactly as MODEL declares.
- News source is fresh and correct for the strategy's required period; missing/stale data follows the documented MODEL behavior.
- Session, trading-day boundary and reset clock.
- State files, consumed-signal markers, daily counters and restart-recovery state.
- No duplicate instances or unexpected duplicate ownership keys.
- Strategy-specific guard/initialization messages are present and no unexplained init failure exists.

### 5.3 Market and execution readiness

Record:
- Bid/ask availability, spread and symbol specification.
- Market/session open state, trading permissions, contract/lot increments.
- Data freshness, gaps and expected source.
- Required calendar/news availability and age.
- Expected order type and execution behavior.
- Margin headroom and verified account/firm limits.
- Current exposure, pending orders and aggregate book risk.

The preflight result is `PASS`, `WARN`, `BLOCKED` or `NOT CHECKED`, with evidence. A blocked preflight prevents a claim that the deployment was ready; it does not authorize an automated flatten or terminal repair.

---

## 6. Daily monitoring and reconciliation

Daily review is about the account's actual state and operational continuity, not only closed-trade profit.

### 6.1 Capture windows

Capture at least:
1. Pre-session state.
2. Material events during the session (restart, disconnect, EA init/deinit, rejected orders, configuration change, account switch, risk guard activation).
3. End-of-day state after the account's declared trading-day boundary.
4. A final export/statement snapshot when the provider's history is delayed or incomplete.

Store observation time, source time, timezone/offset, freshness and capture coverage. Do not label a partial day as a completed daily result.

### 6.2 Required daily records

| Domain | Capture |
|---|---|
| Account state | Balance, equity, floating P&L, margin/free margin, currency, observed time |
| Trading activity | Orders, deals, tickets/IDs, symbol, side, volume, entry/exit times and prices, partial fills, close reason |
| Costs | Commission, swap, fees, spread basis and available slippage/fill deviations |
| Risk | Open exposure, planned risk where defined, largest current loss, daily P&L, high-water mark, daily and overall allowance remaining |
| Strategy attribution | Magic, comment, EA/deployment ID, confidence and unmatched rows |
| Runtime | Connection status, EA instances, init/deinit, warnings/errors, restarts, uptime and state recovery |
| Market dependencies | Spread, quote freshness, news feed age, session and time basis |
| Data health | Expected versus received observations, gaps, duplicate IDs, statement completeness, import revision |
| Book | Combined account outcome, overlap, simultaneous positions, concentration and binding account/firm constraints |

### 6.3 Reconciliation order

1. Preserve raw native terminal/account export exactly; hash it.
2. Normalize into a new revision; never overwrite the original.
3. Reconcile orders to deals/fills using native identifiers, then partial-fill/position relationships.
4. Reconcile closed deals to statement/account balance changes, including commission, swaps, fees, deposits and withdrawals.
5. Reconcile open exposure and floating P&L separately from closed-trade history.
6. Attribute each execution using scoped magic/comment/deployment mapping. Ambiguous trades remain `UNMATCHED`.
7. Compare trade totals to the account statement and balance/equity observations.
8. Record residuals, missing fields, provider limits and unresolved differences.
9. Only then produce strategy-level and book-level actual results.

A provider's last-N-trades endpoint, account snapshot or EA journal is not a complete statement. Myfxbook history limits and missing magic/volume fields must be represented as source limitations, not silently filled from another source. Native MT5 exports are required where complete ticket/deal reconciliation is necessary.

### 6.4 Daily status

Daily state may be:
- `CURRENT`: required observations are fresh and reconcile within the declared source tolerance.
- `PARTIAL`: a specific feed/statement/log window is missing.
- `STALE`: latest expected observation is overdue under the account/source cadence.
- `UNMATCHED`: one or more executions cannot yet be assigned to a strategy.
- `DIVERGED`: live state differs from the recorded deployment or expected risk/configuration.
- `INCIDENT`: a hard operational or account-risk exception is present.
- `NOT OBSERVED`: evidence was not collected.

Do not substitute a zero for missing account history. Do not extrapolate a daily curve from a few snapshots and label it a full realized-equity history.

---

## 7. Weekly live-versus-reference validation

Weekly review is mandatory for every active demo/live deployment while the evidence sample is being established, and continues at the owner's chosen maintenance cadence after stabilization. Weekly cadence never overrides immediate incident review.

### 7.1 Review scope

For each deployment:
- Capture the entire completed account trading week using the account's actual trading-day boundary.
- Preserve raw history, statement, journal, terminal logs, chart profiles, effective inputs, binaries and book audit.
- Confirm the capture is complete through the last intended review boundary.
- Rebuild tester/replay evidence in an isolated portable terminal or separate simulator workspace. Never run a tester job inside the live terminal.
- Use the exact live binary and effective inputs, when possible.
- Record every unavailable or mismatched tester assumption.
- Match per trade and, where possible, compare missed opportunities/signals that did not become fills.
- Produce an exception table and an overall verdict. A weekly P&L summary alone is not a parity report.

### 7.2 Exact replay requirements

Record:
- Tester platform build and isolated terminal path.
- Exact start/end window and whether end timestamp is inclusive/exclusive.
- Model/tick mode and whether real ticks, generated ticks or OHLC were used.
- Tester deposit, leverage, account currency and symbol specification.
- Exact tester history coverage and source/extension method.
- Binary hashes and input hashes used in the replay.
- Every chart profile and its parsed/effective input set.
- Spread mode/value, commission, swap, slippage and execution assumptions.
- News/calendar behavior in live versus tester. If tester calendar is inert/unavailable, mark the comparison limited for news-triggered exits/entries.
- State-file initialization, consumed signals and restart conditions. A no-restart tester cannot prove restart recovery parity.
- Trade export status. If the EA's trade export fails, use independently parsed tester report with an explicit source limitation; do not claim the missing export succeeded.

A replay on the repo binary is not a replay of the VPS binary unless the hashes match. A replay on the published `.set` is not a replay of a running chart whose `.chr` inputs differ.

### 7.3 Trade-level match fields

Match with deterministic rules, using the account/strategy/session mapping:
- signal/opportunity date and source bar/time;
- entry timestamp, direction, order type and entry price;
- requested versus executed lot size/contract;
- order ticket and deal/fill identifiers;
- stop/target/trailing values and modifications;
- exit timestamp, price, reason and partial fills;
- gross P&L, commission, swap, fees and net P&L;
- spread, slippage/gap and relevant market conditions;
- current deployment/binary/config identity.

Use exact event identifiers where available. If matching by time/direction/symbol is needed, predeclare the time tolerance and resolve ambiguous matches without forcing a pairing. A many-to-one or FIFO match may be a diagnostic only when it is not a proven native relationship.

### 7.4 Divergence taxonomy

Every unmatched or different trade receives one primary class and optional secondary classes:

| Code | Class | Typical evidence |
|---|---|---|
| `DATA` | Feed/history mismatch | Different bars, quote, tick coverage, gaps or timestamps |
| `CLOCK` | Clock/session/DST mismatch | Server offset, UTC conversion, trading-day boundary or wrong session |
| `IDENTITY` | Wrong account/terminal/deployment | Different account, server, terminal or chart owner |
| `BINARY` | Different build/artifact | Binary hash or build differs |
| `CONFIG` | Different effective inputs | `.set` vs `.chr`, chart-specific input or unrecorded override |
| `INIT` | Initialization/input rejection | Init error, invalid parameter, missing dependency |
| `STATE` | State/restart/recovery divergence | Consumed signal, counter, state key or restart path differs |
| `SIGNAL` | Strategy decision mismatch | One implementation produced/ignored a signal under same verified inputs |
| `ORDER` | Order lifecycle mismatch | Pending order reject/cancel/replace, duplicate suppression, OCO/race |
| `SIZE` | Volume/risk mismatch | Lot formula, rounding, min lot, contract economics |
| `SPREAD` | Spread/price model difference | Tester vs broker bid/ask, synthetic tick, stop price vs gap fill |
| `EXIT` | Management/exit mismatch | Trailing, time/news/session exit, stop/target or partial close |
| `COST` | Commission/swap/fee mismatch | Gross/net reconciliation |
| `BROKER` | Broker rule/execution behavior | Trade permissions, stop level, requote, invalid price, market closure |
| `RUNTIME` | Infrastructure/terminal issue | Disconnect, CPU/memory, restart, missing process or log gap |
| `ATTRIBUTION` | Unknown strategy ownership | Magic/comment absent, conflict or duplicate mapping |
| `CAPTURE` | Evidence incomplete | Missing statement, logs, binary or chart inputs |
| `UNRESOLVED` | Cause not established | Evidence does not distinguish causes |

Do not call a mismatch a strategy bug merely because the live result differs from the tester. First isolate data, identity, configuration, costs, tester limitations and execution semantics. Equally, do not excuse a real logic/state bug as "broker noise" without evidence.

### 7.5 Parity score and Stage 7 relationship

- Apply the Stage 7 six measures and exact thresholds from SOP v2.4 when the data relationship and evidence permit a valid parity test.
- Do not weaken the 95% entry/exit, P&L, trade-count, aggregate P&L or equity requirements because the account is live or the sample is small.
- If a metric cannot be calculated, mark `INSUFFICIENT`, `DATA-COMPARISON` or `UNRESOLVED` as appropriate. Missing metrics are not passes.
- A Stage 7 same-data pass requires the exact data revision and relevant assumptions to be proven identical.
- Different provider/same instrument and different instrument/proxy must retain their SOP classifications.
- The weekly report should display strict entry+direction match, direction match, sizing match, exit match, P&L-sign match and all six SOP parity measures separately. A blended score cannot hide a failed measure.
- Every week with fewer than the needed trade opportunities is a small-sample observation; it does not reset or lower historical Stage 7 requirements.

### 7.6 Weekly report verdict

Each week's verdict is one of:
- `PARITY-PASS`: applicable Stage 7 criteria pass for the exact tested identity and window.
- `PARITY-FAIL`: a required criterion fails or a real implementation fault is established.
- `PARITY-LIMITED`: comparison is materially constrained by source, data, tester or capture limitations.
- `PARITY-INSUFFICIENT`: too few comparable observations or incomplete coverage.
- `PARITY-UNRESOLVED`: divergence exists but its cause cannot be established.
- `NO-TRADE / NO-OPPORTUNITY`: no comparable signals/trades occurred; not a parity PASS.

Keep the Stage 7 overall verdict separate from a single week's descriptive result. A weekly clean match cannot erase a prior open failure without the exact affected issue being closed by new evidence.

---

## 8. Live performance and strategy-health monitoring

### 8.1 Separate metric panels

Maintain four separate metric views:

1. **Historical research:** Search/IS, OOS and HOLDOUT under v2.4, with their own identities and protection.
2. **Live/forward outcomes:** the actual or simulated forward sample only, labelled by its lane.
3. **Account/book health:** real account equity, floating exposure, drawdown, daily loss and firm allowances.
4. **Operational health:** freshness, runtime, terminal state, deployment drift, errors and reconciliation.

A chart may offer side-by-side comparison where identities and units are compatible. It must not concatenate the records or present them as one continuous strategy curve.

### 8.2 Rolling performance

- Preserve the FORM contract from SOP v2.4: exactly `Window 100/200` (default 100) and `Source Historical/Live`.
- The selected source means the source lane is explicit; it does not authorize pooling incompatible feeds, deployments, strategies or account statements.
- Display completed-trade sample count, period, run/deployment identity, cost basis and coverage with every rolling result.
- Report expectancy, PF, per-trade Sharpe and daily annualized Sharpe distinctly. Do not substitute one for another.
- Maintain rolling return/drawdown, recovery, win/loss, loss streak, trade frequency, exposure and cost metrics where the ledger contains the necessary observations.
- Preserve the difference between closed-equity drawdown and intratrade/floating-equity drawdown.
- When fewer observations exist than the chosen window, show actual sample size and mark the view `INSUFFICIENT`; do not pad with zeros or duplicates.
- Use active-day and calendar-day denominators exactly as defined. No-trade days are not winning active days.
- A strategy with no protective stop retains its native no-stop semantics. Do not invent R_plan or a stop-risk denominator.

### 8.3 Live vs OOS

A live-vs-OOS comparison is valid only when:
- strategy/implementation relationship is explicit;
- signal and execution instruments are correctly mapped;
- platform and broker/source identity are stated;
- sizing and contract economics are normalized transparently;
- costs and return basis are comparable;
- time windows do not overlap improperly;
- attribution and coverage are sufficient.

Show OOS and live in separate columns/panels. Compare distribution, expectancy, PF, win rate, drawdown, holding time, frequency and cost/fill characteristics only when the underlying definitions match. Where comparison cannot be made, state the exact incompatibility.

Do not promote a live version because its P&L exceeds OOS. Do not lower the historical OOS threshold or re-open OOS based on live outcomes. A strategy-logic change creates a new version with its own historical validation requirements; it does not get to "repair" the old version's OOS.

### 8.4 Monte Carlo: keep the samples distinct

Use the Monte Carlo methods and constants defined by SOP v2.4. This document specifies how to label and compare the resulting samples:

| Monte Carlo view | Input sample | What it answers | What it does not answer |
|---|---|---|---|
| Search/IS risk diagnostics | Eligible Search/IS trade/daily records, clearly labelled | Sensitivity of the selected historical sample | Untouched out-of-sample future risk |
| OOS risk profile | Eligible OOS records under Stage 5 | Risk envelope from the frozen OOS sample | Live broker execution behavior |
| HOLDOUT risk profile | Only after the one-shot HOLDOUT is legitimately opened and completed | Independent final historical risk sample | A tuning source or extra Search sample |
| Demo-forward risk | Demo-forward outcomes only | How demo execution behaves under its specific environment | Real broker fills/slippage |
| Live deployment risk | Reconciled actual execution/account observations for the exact deployment | Observed live distribution, account impact and uncertainty | Reliable tail probability when live sample is small or incomplete |
| Book risk | Joint same-account calendar-day sleeve records under Stage 5b | Combined portfolio and rule-limit behavior | Sum of standalone sleeve probabilities |

Rules:
- Do not pool IS, OOS, HOLDOUT, demo and actual live records into one simulation sample.
- Do not blend independent per-strategy Monte Carlo paths to create book risk. Use the joint calendar-day book method from Stage 5b.
- Do not call sequence permutations a forward forecast. They are sequence-sensitivity diagnostics only.
- Use the SOP's 5,000 dependence-preserving block bootstrap, 500 outer samples and 10,000 separate trade-order permutations where required. Record block length, seed, horizon and sample identity.
- For live Monte Carlo, disclose that a short live sample may not estimate rare losses. Use `INSUFFICIENT` rather than implying precision from thousands of resampled paths.
- Never use a Monte Carlo output as a guaranteed maximum loss, a substitute for firm rules or authority for automated account actions.
- Never attach calendar dates to shuffled trade-order permutations. Date-aware daily-loss analysis must preserve calendar-day blocks.

### 8.5 Drift and control limits

Monitor, when supported:
- Live-vs-reference expectancy and PF difference.
- Entry frequency and missed/extra signals.
- Volume/size drift.
- Average spread, slippage, commission and swap.
- Entry/exit timing and holding-time drift.
- Stop/trailing/target modifications.
- Drawdown level, duration and recovery.
- Losing streak and loss clustering.
- Strategy concentration and overlap with other deployed sleeves.
- Runtime errors/restarts, stale feeds/news and deployment drift.

A drift metric is a warning or review trigger, not proof of strategy decay. Use control boundaries declared before review or derived from a documented reference distribution. Avoid changing thresholds after seeing the current result.

---

## 9. Strategy ranking, grading and selection

Ranking is not the same as historical validation, operational health, account compliance or deployment suitability.

### 9.1 Separate rankings

Maintain separate, explicitly named rankings:

| Ranking | Eligible evidence | Intended use |
|---|---|---|
| Historical research quality | Valid Search/IS and robustness evidence with OOS/HOLDOUT shown separately | Compare historical candidates under compatible scopes |
| OOS evidence | Frozen one-shot OOS gate and supporting metrics | Rank or filter by independent historical evidence without re-opening it |
| Demo-forward health | Native demo outcomes, parity and sample completeness | Assess implementation readiness |
| Live strategy performance | Reconciled actual fills attributed to exact deployments | Compare live results for compatible live evidence |
| Operational reliability | Uptime, init/restart incidents, stale data, errors, configuration drift | Identify deployment reliability, not trading edge |
| Account/prop suitability | Current verified account rules, actual capital, size/margin and joint book simulation | Decide whether a strategy/book fits a named account |
| Book quality | Joint same-account returns, correlation/overlap, drawdown and rule constraints | Build and maintain the account book |

An overall dashboard may summarize these separate dimensions, but must not hide a failed gate behind a composite grade.

### 9.2 Comparability requirements

Do not rank candidates together unless they share a valid comparison basis:
- same or explicitly compatible instrument and contract economics;
- comparable feed/source and session;
- compatible version/config and sample;
- same cost layer and return units;
- comparable sizing/risk basis and currency conversion;
- similar evidence lane and era;
- adequate sample and coverage.

Otherwise place them in separate groups or `UNRANKED — INCOMPATIBLE BASIS`.

### 9.3 Unranked states

A candidate is not automatically assigned a bad rank for missing evidence. Use:
- `UNRANKED — NO TRADE LEDGER`
- `UNRANKED — INSUFFICIENT SAMPLE`
- `UNRANKED — STALE`
- `UNRANKED — ATTRIBUTION INCOMPLETE`
- `UNRANKED — FEED / UNIT INCOMPATIBLE`
- `UNRANKED — VALIDATION FAILED`
- `UNRANKED — DEPLOYMENT IDENTITY UNKNOWN`

Never use zero as a substitute for missing values.

### 9.4 No single universal winner

A strategy with high historical expectancy may be unsuitable for an account because of minimum lot size, floating drawdown, trading-hour or firm constraints. A strategy with lower standalone return may improve a book through lower overlap or a different loss pattern. Rank strategies for a declared purpose; do not let a public showcase grade dictate live allocation.

---

## 10. Book construction, sorting and maintenance

### 10.1 Build the book from sleeves and constraints

A book is a set of strategy sleeves applied to one exact account under one declared allocation and execution contract.

Inputs:
- account balance/equity, base currency, capital flows and reset boundary;
- verified firm/product rules and effective dates;
- each strategy's native sizing MODEL and current validated deployment version;
- per-sleeve historical/OOS/live evidence and provenance;
- contract/symbol specifications, legal increments, spread/costs and margin;
- time-aligned trades/daily P&L, overlap and simultaneous exposure;
- open risk, floating equity and pending orders;
- prop-specific payout/consistency/reset rules where applicable.

Stage 5b owns the joint book model, legal sizing and allocation solver. This live standard does not replace it with a new ranking score or lot ladder.

### 10.2 Rules

- Run book simulations on joint calendar days so co-movement and overlapping losses remain together.
- Respect each account's own balance, currency, daily reset and drawdown basis.
- Keep one firm's rules separate from another firm's product and account.
- A rule must include source, access date, effective date, product, account type and verification status.
- Do not infer one-step, one-phase, instant, two-phase, funded or payout rules from a similarly named product.
- Minimum lot is not automatically forbidden or safe. Use actual legal increments and the full book model.
- Preserve strategy-native sizing. Portfolio scaling is only an explicitly permitted overlay; it cannot silently alter strategy logic.
- No-stop strategies retain no-stop behavior. Assess actual loss/tail/exposure evidence; do not add a synthetic stop.
- Keep each account's hard constraints independent. A pass on one account cannot certify another.
- Cross-account aggregate exposure may be displayed separately, but must not be treated as one account for firm breach calculations.
- Sort books by declared objective and binding constraints. Explain why a sleeve is included, excluded or resized.
- Save rejected and alternative feasible books with reasons. Do not show only the winning configuration.

### 10.3 Book maintenance triggers

Review the book when:
- a sleeve is added, removed, paused or replaced;
- strategy version/config or allocation overlay changes;
- balance/equity/capital flows change materially;
- firm/account/product rules change;
- instrument/contract, broker/server or lot increment changes;
- correlation/overlap or concentration materially changes;
- the live drawdown or daily-loss cushion changes;
- a reconciliation or deployment identity is unresolved.

Account allocation changes rerun the applicable Stage 5b book process; they do not rewrite the historical strategy verdict.

---

## 11. Incident handling and maintenance workflow

### 11.1 Severity

| Severity | Examples | Required response |
|---|---|---|
| `P0 — Account/security` | Unknown login/session, unowned order, credential exposure, account identity mismatch, unexpected exposure or possible unauthorized action | Immediate owner/operator review; preserve evidence; no AI guesswork |
| `P1 — Trading safety` | Missing protective behavior where required, EA initialization failure, duplicate orders, unresolved state/restart hazard, breached/near-hard account limit | Mark deployment `INCIDENT`/`PAUSED` recommendation; owner/operator decides terminal action |
| `P2 — Data/parity` | Missing statement/log, stale news feed, bar gap, unexplained replay divergence, cost mismatch | Restrict performance claims; investigate before promotion |
| `P3 — Analytics/product` | Metric delay, report mismatch, visualization/cache issue not affecting source records | Keep raw evidence; correct the report path under normal release review |

The severity describes the review priority. It does not trigger an EdgeOS trading action.

### 11.2 Incident workflow

1. Preserve evidence first: logs, statement/export, account snapshot, chart profiles, effective inputs, binary hashes and time basis.
2. Record the account/deployment affected and the exact time interval.
3. Separate known facts, inferred causes and unknowns.
4. Identify whether the issue is account identity, binary, configuration, data, clock, state, order, broker, runtime, attribution or capture.
5. Determine which research/parity/forward/book results depend on the affected identity.
6. Mark only the affected evidence `VOID`, `LIMITED`, `UNRESOLVED` or `CONSUMED` as appropriate. Do not invalidate unrelated historical evidence.
7. Propose a reversible correction and the verification required.
8. The owner/operator authorizes and performs terminal/account changes.
9. Capture before/after proof and a new deployment/review revision.
10. Start a new forward observation window when strategy logic or the tested execution behavior has materially changed.

### 11.3 Restart and recovery

Every restart/reconnect review records:
- why and who initiated it;
- account/server/terminal identity before and after;
- running EAs/charts and actual inputs;
- pending orders/positions before and after;
- state files, counters, consumed signals and per-day keys;
- connection/data/news availability;
- initialization/deinitialization logs and errors;
- binary/config hashes before and after.

The tester must reproduce the relevant restart condition where it is part of the failure hypothesis. A continuous tester session cannot prove a state machine that failed only after live restarts.

### 11.4 Deployment/update procedure

No binary or configuration changes during a live review without a recorded change:
1. freeze prior artifact/config and checksums;
2. classify change under SOP v2.4;
3. create a new implementation/config/deployment revision;
4. compile/verify in an isolated environment;
5. run deterministic unit/fixture and parity tests;
6. review source and diff;
7. prepare rollback artifact and account impact;
8. owner explicitly approves the specific deployment;
9. authorized operator deploys; capture actual terminal hashes/inputs;
10. run initialization and post-deploy checks;
11. open a new forward evidence window for changed behavior.

No self-updating EA, AI code edit or auto-deploy is authorized by this document.

---

## 12. Weekly, monthly and event-driven cadence

| Cadence | Required work | Output |
|---|---|---|
| Before each session | Preflight exact account/terminal/deployment and market readiness | Preflight record |
| During session | Capture material runtime/order/risk events | Event log |
| Daily | Account snapshot, execution import, costs, open risk, reconciliation, freshness | Daily account/deployment status |
| Weekly | Full live capture, isolated tester replay, per-trade divergence report, risk/book review | Weekly live-vs-reference report |
| Monthly | Rolling 100/200 window, live-vs-OOS distribution view, account fit, deployment reliability and book composition | Monthly strategy/book review |
| Event-driven | Restart, binary/config change, account switch, rule update, broker/server change, unexplained position/order, hard-limit warning, data/news failure | Incident/change record |
| At retirement | Final statement, open exposure resolution by operator, export/hash, mappings, rule version and reason | Retirement record |

A missed review is recorded as `NOT OBSERVED`, not silently skipped.

---

## 13. Prop-firm and account-rule control

Rules are product-specific and time-sensitive.

For every account, store a private, versioned rule record:
- firm and exact product/account type;
- evaluation/funded/live state;
- account size and currency;
- daily loss limit and reset timezone/time;
- static/trailing/max drawdown definition and reference basis;
- consistency and profitable-day requirements;
- payout eligibility, schedule and minimum balances;
- prohibited strategies/practices, inactivity, news/holding and automation restrictions;
- instrument, lot/contract and position limits;
- official source URL, access date, publication/effective date and captured source hash;
- interpretation notes and any support-confirmed clarification;
- `VERIFIED`, `PARTIAL`, `UNVERIFIED` or `EXPIRED` status.

A rule change creates a new revision. Never edit the old rule record in place. Do not simulate or label compliance against an unverified/expired rule set. If floating equity, intraday path, reset clock or full statement is unavailable, state which breaches cannot be evaluated.

Account-specific details supplied later by the owner are added as private account records. Until the owner supplies current official product and account evidence, the relevant account remains `PENDING OWNER DATA`; do not infer it from old products, old trial reports or similar firms.

---

## 14. Evidence quality and privacy

### 14.1 Evidence priority

Prefer, in order:
1. broker/account statement and native order/deal export;
2. terminal transaction history and journal;
3. binary/config/chart-profile files and hashes;
4. broker/terminal account snapshots with exact observation time;
5. tester export and exact tester setup;
6. EA-generated trade exports/logs;
7. screenshots;
8. narrative recollection.

A lower-priority artifact can support a hypothesis, but cannot override contradictory higher-priority evidence without a documented reason.

### 14.2 Completeness labels

Every period is labelled:
- `COMPLETE`: all expected source artifacts and timestamps exist for the stated scope.
- `PARTIAL`: exact missing interval/artifact is stated.
- `RECONSTRUCTED`: values calculated from source trades but no final statement/account close confirms them.
- `SNAPSHOT-ONLY`: point-in-time account observations; not a full equity history.
- `LOG-ONLY`: terminal events without complete broker fills.
- `UNATTRIBUTED`: trades exist but strategy ownership is not established.
- `UNVERIFIED`: evidence or source authenticity has not been confirmed.

A report must carry the label forward into charts, metrics, MC and rankings.

### 14.3 Privacy boundary

The Portfolio-Research repository is public. It may contain:
- reusable methodology and blank templates;
- approved anonymized examples and non-sensitive test fixtures;
- hashes and high-level evidence metadata where they do not identify private accounts or expose private source files.

It must not contain:
- account numbers, master/investor logins, statements, private deal exports or balances;
- VPS IP addresses, host access details or account-linked machine paths;
- passwords, API keys, tokens, 2FA or session material;
- private strategy source, completed proprietary MODELs or private deployment manifests.

Store those in a private approved workspace. Do not make a public report safe merely by masking one number if the surrounding host, date, symbol, tickets or file paths re-identify the account.

---

## 15. EdgeOS consumption contract

EdgeOS may present, calculate, compare and explain the records defined here, but must not change a trading account.

Minimum product-facing data:
- deployment registry with exact version/config/binary/input identity;
- read-only terminal/account observation timeline;
- broker execution ledger and reconciliation state;
- unmatched attribution worklist;
- daily account equity/floating-risk observations;
- actual strategy-attributed trade results;
- weekly parity reports with divergence taxonomy;
- distinct historical, OOS, HOLDOUT, Python-forward, demo and actual-live panels;
- strategy health/ranking dimensions and confidence/sample disclosures;
- joint book risk and account/firm rule status;
- event/incident records and owner approval references;
- stale, partial, unknown and unavailable states.

The same source/run/deployment IDs must follow the view across Overview, Monitor, Library, Accounts and Portfolio. No page may run its own conflicting calculations over copied data.

### 15.1 EdgeOS must not

- place, modify or close orders;
- attach/detach EAs or change inputs;
- restart terminals or services;
- alter account credentials or provider configuration;
- compile/deploy strategy binaries automatically;
- flatten or hedge an account;
- automatically resize a book or move capital;
- turn a warning into a suspension/flatten action;
- publish private account data;
- claim an integration or control path works before acceptance evidence exists.

Any future operational automation requires a separate, explicitly approved permissions/action specification, immutable audit, confirmation and rollback design. It is not implied by this document.

---

## 16. Canonical weekly report structure

Every weekly review contains:

1. **Identity:** account alias, firm/product, terminal/server, deployment IDs and period. Sensitive identifiers remain private.
2. **Evidence inventory:** each source file/export, hash, capture time, time basis and completeness.
3. **Deployment snapshot:** binaries, inputs, chart profiles, symbol mappings, magic/comments and risk settings.
4. **Account reconciliation:** opening/closing observations, deposits/withdrawals, gross/net P&L, costs, floating exposure, statement difference.
5. **Strategy activity:** expected signals, live orders/deals, unmatched activity and attribution.
6. **Tester replay:** exact isolated terminal, binaries, inputs, history, costs, model and known limitations.
7. **Per-trade comparison:** entry, direction, size, exit, result, costs and match class.
8. **Divergence register:** primary class, severity, evidence, root-cause status, affected versions and required next test.
9. **Live health:** rolling sample, drawdown/recovery, frequency, spread/slippage/cost and runtime diagnostics.
10. **Book/account review:** joint exposure, rule limits, allowance and feasible alternatives.
11. **Verdicts:** historical gate, parity gate, forward/live observation, account reconciliation, operational state.
12. **Actions:** owner decision required, approved correction, next review date and rollback evidence.

Every statement distinguishes `OBSERVED`, `CALCULATED`, `INFERRED`, `UNRESOLVED` or `NOT AVAILABLE`.

---

## 17. Lessons retained from existing Weeks 1–3 evidence

The Week 1–3 The5ers reports in `reports/prop-firms/The5ers-20K-Bootcamp/live/` demonstrate why this standard is needed. They are case evidence, not a complete generic standard and not proof about other accounts.

The reports surfaced these reusable controls:
- The tester book and the actually deployed live book can differ even when the intended manifest looks correct.
- Different terminals and accounts may be active simultaneously; account identity must be proven from the actual terminal/server rather than assumed from the hostname.
- Published `.set` inputs may differ from actual chart-profile `.chr` inputs.
- Repository source/binary hashes may not match the binary currently loaded on the VPS.
- A tester may use a different spread model, tick-generation mode, leverage or quote history than the live broker.
- Generated-tick tester exits may differ from broker fills at gaps or stop prices.
- A continuous tester run does not reproduce live restart/state behavior.
- News/calendar actions may be inert in tester mode even though live mode performs them.
- A missing account statement means the live P&L is reconstructed or partial, not booked/fully reconciled.
- A weekly replay may have a clean entry match while failing sizing, exits or P&L parity; each dimension must remain visible.
- A partial week cannot be reported as a full weekly live validation.

The week-2 report's strict entry-minute/direction match was below the v2.4 Stage 7 threshold, so it did not pass that gate. The week-3 report is explicitly partial and contains an unresolved difference between main and research terminal configurations. Neither becomes a general live PASS through a profitable result or a later report.

A VPS weekly parity procedure v1.0 was reported as written locally during that period. Its exact local file is not treated as the canonical repository standard until its contents are reconciled with this document and committed. This v1.0 document makes the complete repository standard explicit.

---

## 18. Acceptance checklist for a deployment

A deployment cannot move to `LIVE-ELIGIBLE` unless the applicable evidence exists:

- [ ] Applicable Validation SOP v2.4 historical gates recorded.
- [ ] Platform implementation and version identity pinned.
- [ ] Stage 7 parity complete or exact limited status recorded.
- [ ] Stage 8 forward/demo evidence and sample floor evaluated.
- [ ] Account and firm/product rule revision verified.
- [ ] Book sizing/constraints reviewed under Stage 5b.
- [ ] Exact binary, input and chart-profile hashes recorded.
- [ ] Terminal/server/account identities verified.
- [ ] Magic/comment/deployment mapping reviewed.
- [ ] Statement/history completeness and reconciliation method tested.
- [ ] Preflight checks pass.
- [ ] Weekly capture/replay path tested in isolation.
- [ ] Incident/rollback and owner-contact procedure documented.
- [ ] Owner explicitly approves the named account, version, config and deployment window.

This is not a generic authorization to deploy to another account. Approval is deployment-specific.

---

## 19. Versioning and change control

- This standard's maintenance procedure may be extended through a new version and changelog entry.
- The owner controls changes to historical SOP gates, account-risk limits, hard constraints, data-consumption rules and one-shot protection.
- Every strategy/EA code or execution-logic change gets a new implementation version.
- Every input change gets a new config identity.
- Every install/update gets a new deployment revision.
- Every weekly review gets a new report/run ID; never overwrite a prior week.
- Every corrected account import creates a new source revision and reconciliation event.
- No implementation is accepted because a document or issue says it exists. Require actual tests, hashes, screenshots where relevant, live/demo evidence and owner acceptance.
- Keep one writer per runtime. No concurrent edits to shared terminal files or accounts.
- Do not include secrets in prompts, journals, artifacts or reports.

## Appendix A — Related repository records

- Week 1 live-vs-backtest report: `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-06-week1-live-vs-backtest.md`
- Week 1 model audit: `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-06-week1-model-audit.md`
- VPS state audit: `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-07-vps-live-state.md`
- Week 2 live-vs-backtest report: `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-14-week2-live-vs-backtest.md`
- Week 3 partial live-vs-backtest report: `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-15-week3-live-vs-backtest.md`
- Historical Validation SOP: `research-standard/VALIDATION-SOP-v2.4.md`
- Model specification template: `research-standard/MODEL-TEMPLATE-v2.4.md`
- Research runlog template: `research-standard/RUNLOG-TEMPLATE-v2.4.md`

## Version history

### 1.0 — 2026-12-17
- Establishes the post-historical forward/demo/live evidence and maintenance lifecycle.
- Separates research, OOS/HOLDOUT, Python-forward, demo, live execution, operational health and account-compliance evidence.
- Formalizes deployment identity, daily reconciliation, weekly replay/parity, Monte Carlo sample separation, ranking, book maintenance and incidents.
- Incorporates general lessons from the repository's Weeks 1–3 live reports without copying account identifiers or private records.