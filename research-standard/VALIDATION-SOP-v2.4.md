# VALIDATION-SOP — Trading System Research and Platform Validation

**Owner:** Eric  
**Version:** 2.4 — 2026-12-17
**Applies to:** strategy research and validation performed locally, on another machine, or through EdgeOS. One SOP governs every location. The runner and artifact storage may differ; the methodology and verdict rules do not.

## What this SOP governs

Think of this document as the referee, not the coach. It does not tell you how to find a good strategy; it tells you, plainly and without negotiation, whether the one you found is actually good. If a number is missing, the verdict is missing too.

This is the single validation standard for a strategy from its first Python research implementation through historical testing, robustness, portfolio-risk analysis, platform port parity and forward evidence.

It does not define EdgeOS site operations. Terminal probes, deployment orchestration, scheduled account management, automatic exposure changes, disabling, flattening, repair and release automation belong in a separate EdgeOS Operations specification. This SOP supplies the validation evidence and risk envelopes those systems may consume.

The same SOP applies whether the work is run on the owner's PC, another local machine, or EdgeOS. A local runner and an on-site runner must produce equivalent inputs, manifests, calculations and outputs for the same frozen identity. Location does not change a threshold or verdict.

## How to read this SOP

This document is the rulebook, not a suggestion list. Read it in order the first time: the iron rules in §0.2, then the data and clock rules in §1, then the stage map in §3, then the stage you are about to run. Each stage states its own pass/fail test; a stage that is not run, or that fails, is never implied by a later one.

Three ideas carry the whole standard:

- **Evidence is era-specific.** In-sample research, one-shot OOS and one-shot HOLDOUT are separate windows with separate rules. A good IS result never earns an OOS pass, and OOS never authorizes a retune.
- **Identity is immutable.** Every PASS is bound to the full chain: strategy, implementation, version, config, data revision, costs, platform build and SOP version. Change any link and you have a new run.
- **Failure stops promotion, not learning.** A failed gate halts promotion but keeps the evidence. Record it, learn from it, and move on with a new identity rather than editing the old one.

## 0. Autonomy and core rules

### 0.1 Autonomy

1. The agent applies the fixed rules and constants in this SOP. It does not ask the owner to choose metrics, thresholds, parameter grids, seeds, block sizes, optimization objectives or verdicts.
2. The owner supplies only facts that cannot be inferred safely: strategy intent where the source is ambiguous, account/book constraints when Stage 5b is triggered, and explicit authorization for consequential platform testing or deployment outside this SOP.
3. If an input is missing or a rule is silent, record the exact gap and continue independent work. Do not invent a value or silently promote an incomplete result.
4. Change a constant only through a new owner-approved SOP revision. Old runs retain the SOP version under which they were executed.

### 0.2 Iron rules

1. Run stages in order, except Stage 6 which runs before Stage 4 for refit systems. A failed gate stops promotion; it does not erase earlier evidence.
2. Every PASS is bound to a complete immutable identity: strategy, implementation, version, config, data revision, costs, platform/engine build and SOP version.
3. OOS is a one-shot exam. Do not optimize, tune, debug or select a configuration using OOS or HOLDOUT results.
4. HOLDOUT is opened once per eligible config, only after OOS passes and the holdout period is complete.
5. Every run is logged. No orphan tests or unreferenced exports.
6. An execution bug may be fixed without changing the hypothesis, but the affected implementation receives a new version and the required replay/parity checks. A strategy-logic change creates a new strategy version and restarts affected research stages.
7. Do not change a MODEL and the strategy implementation in the same change set. Keep specification and code review separable.
8. Historical gate tests use 1-minute OHLC bars. MT5 uses its 1-minute OHLC tester mode; NT8 uses 1-minute bars; Python uses the exact standardized 1-minute OHLCV feed declared in the run manifest. Tick-dependent logic is outside this SOP unless separately specified and approved.
9. Every random seed is deterministic and derived. Re-running to shop for a better result is forbidden.
10. Never invent historical bars, fills, account balances, costs, metrics, test coverage or validation evidence. Distinguish simulated results from recorded execution.
11. Preserve source data and prior revisions. Cleaning and standardization create new outputs; they never overwrite original uploads.
12. A PASS for one data feed, platform implementation or strategy version does not transfer automatically to another.
13. **Human-only OOS unseal.** OOS stays sealed throughout all IS work. Only the human owner may authorize an actual OOS unseal, through an explicit instruction plus a committed stage-approval record. An agent never loads, inspects, tunes on or unseals OOS on its own.
14. **No dashed metrics.** Every candidate, baseline and standalone regime cell gets its own causal backtest, so every metric column is populated. Never leave a metric blank or estimated.
15. **Zero lookahead.** Run a future-mutation causality check on every new adapter, timeframe wrapper or filter: multiply bars at or after the midpoint by 1.5x and assert that all pre-midpoint closed trades have a bit-identical count and net P&L. A failure is a hard stop.

## 1. Data, instruments and trading clocks

### 1.1 Source and data-status language

Avoid generic placeholder statuses. Describe the actual condition and use these plain states:

| State | Meaning | Permitted use |
|---|---|---|
| `RAW` | Original source as received; not yet normalized. | Preserve and inspect. Do not use for a formal validation run. |
| `STANDARDIZED` | Converted to the canonical schema and units, with the original source and transformation retained. | Research and testing may proceed with declared limitations. |
| `READY` | Required integrity, clock, coverage and instrument checks have passed for the intended use. | Eligible for formal research validation on the declared scope. |
| `LIMITED` | Usable, but one or more known limitations materially constrain the period, claim or comparison. | Labelled diagnostic or limited research only; disclose the exact limitation. |
| `BLOCKED` | A specific defect prevents reliable use for the declared purpose. | Do not run affected validation stages until resolved. |

A dataset does not need to be replaced just because it differs from another vendor's data. The owner datasets are intended research inputs. External comparison measures and documents quality; it does not automatically veto an owner dataset or force vendor substitution.

The owner's current NQ 1-minute dataset is the designated primary NQ research source and reference format for standardizing the other futures datasets. The owner considers it the best available NQ source. Preserve it and its hash; do not rewrite it. GC Chicago-time data is the intended GC source and must be normalized to the NQ reference schema while preserving its original time basis and raw file. USTEC is considered close to ready and should be checked against the same standardized requirements, not rebuilt unnecessarily. These are owner designations; the run manifest still records the exact file/revision used.

For every feed, state `RAW`, `STANDARDIZED`, `READY`, `LIMITED` or `BLOCKED`, and write the reason. Data availability and the strength of a research verdict are separate questions.

### 1.2 Required data checks

Before formal performance validation, record:

- exact instrument and provider identity;
- source file/API/server, acquisition date and permitted-use basis;
- resolution, timezone, source clock, UTC conversion and DST behavior;
- first and last timestamps, coverage, expected sessions and gaps;
- duplicates, malformed rows, missing bars, outliers and volume semantics;
- symbol/contract mapping, tick size, point value, multiplier and currency where applicable;
- futures contract calendar, roll selection and adjustment method, where applicable;
- raw-file hash, row count, byte size and first/last source records;
- standardization code/version, parameters, output hash and revision identity.

The validator is read-only with respect to source files. It must reject path traversal, symlinks/junctions escaping the approved root and ambiguous inputs. It must not silently repair, delete, overwrite or promote data. Any cleaning operation is a separate, reproducible transformation that creates a new revision and records what changed.

For a feed to be `READY` for a formal run, the relevant checks must pass: structure/schema; byte integrity; reproducibility of the standardized output where a builder exists; clock and session interpretation; instrument/contract mapping; and source provenance/usage permissions. A check that does not apply must say why. Exact reproducibility is required where the source builder and inputs exist; otherwise state the precise limitation and whether the run is `LIMITED`.

### 1.3 Source roles and separation

- **Futures research:** use the owner's standardized CME futures datasets for the relevant instrument. NQ and GC price series remain the reference signal data for their respective strategies.
- **CFD research:** use the selected broker's historical feed for the actual CFD instrument being studied. IC Markets is the first MT5 broker feed to evaluate because it is the owner's current broker reference. Its suitability and coverage must be measured per symbol, not assumed.
- **MT5 server comparison:** a MetaTrader terminal receives history from the connected trade server. “MetaQuotes data” is not a single guaranteed history set. Treat each actual server/symbol/timeframe as a separate feed and compare its coverage and quality against IC Markets before selecting a default.
- **Dukascopy:** use only for Python live-forward signal testing on the approved delayed refresh cadence. It is not a historical backtest source and must not be used to validate historical performance or replace the owner's historical datasets.
- **No blending:** one historical validation run uses one declared feed. Do not splice CME futures, broker CFDs, IC Markets, MetaQuotes-server data or Dukascopy into one synthetic source without an explicitly tested and documented methodology. A CFD proxy never silently becomes a futures contract.

The provider decision for MT5 validation is evidence-based. For each intended symbol, compare available history start/end, session coverage, missing bars, timestamp conventions, spread fields, symbol specifications and reproducibility. Use the same symbols and date windows where possible. Do not claim that IC Markets or a MetaQuotes server has “more data” until the comparison is measured. MetaTrader documentation describes history as being requested from the connected trade server; therefore the exact server is part of the feed identity (https://www.mql5.com/en/docs/series/timeseries_access; https://www.metatrader5.com/en/terminal/help/trading/market_watch).

### 1.4 Futures data and execution contracts

A strategy may use NQ or GC price data as its canonical signal series while the execution contract is NQ/MNQ or GC/MGC. Keep these identities separate:

- **Signal data:** the futures price series and contract/continuous-series construction used by Python research.
- **Execution instrument:** the actual mini or micro contract used by the platform/account.
- **Contract economics:** tick size, tick value, point value, multiplier, fees, currency conversion and margin, all versioned for the run date.

MNQ and MGC are valid execution-size choices where supported by account and venue rules. A one-mini basis is not mandatory for deployment or book sizing. Map the micro's economics to the same underlying NQ/GC signal series; do not pretend that the micro has a separate historical signal series when the strategy is using NQ/GC prices.

### 1.5 Eras and one-shot protection

| Era | Window | Use |
|---|---|---|
| IS | eligible feed start through 2021-12-31 | research, fitting, sensitivity and walk-forward training |
| OOS | 2022-01-01 through 2025-12-31 | frozen-config one-shot test; Stage 5 input |
| HOLDOUT | 2026-01-01 through 2026-12-31 | final one-shot test after the year closes and data are finalized |

Feed start is specific to each feed. Minimum IS length: at least five years for an unrestricted research verdict; two to under five years is `LIMITED`; under two years is `INSUFFICIENT HISTORY`.

An era/configuration is `CONSUMED` for EdgeOS research only when its results have influenced EdgeOS strategy discovery, hypothesis/rule design, parameter or variant selection, filtering, robustness decisions, debugging of strategy behavior, model selection, or a validation decision. Record the exact era, configuration, exposure and reason. Do not infer consumption merely because historical prices or published results have been viewed for a non-research engineering purpose.

**Reconstruction-parity exception:** Historical periods, trade lists, equity curves and published metrics shown by a strategy author may be used solely as reference evidence to reconstruct and reproduce that author's demonstrated implementation. This activity is an engineering parity exercise, not EdgeOS strategy search, variant selection or validation. It does not by itself consume the period for EdgeOS IS/OOS/HOLDOUT, does not increment `N_trials`, and does not disqualify the period from later EdgeOS research. The author’s metrics are comparison targets only; they are not accepted as EdgeOS evidence or a PASS.

To qualify for this exception, the parity work must be explicitly scoped and logged as `RECON_PARITY`, with the source video/material, demonstrated period, author configuration/settings, feed identity, implementation version, comparison targets, tolerances and discrepancies. The parity process may correct transcription, code-recovery, displayed-setting, clock/session, data mapping, cost and execution-semantics mismatches needed to reproduce the demonstrated system. It must not search for alternative strategy rules or optimize parameters to force a metric/equity match. Any such rule/parameter exploration leaves the parity-only lane: record it as a new EdgeOS IS research trial, increment cumulative `N_trials`, and subject it to the normal SOP. Keep parity evidence and EdgeOS research evidence in separate run records and reports.

Once the reconstructed implementation and configuration are frozen, EdgeOS begins its own full research lifecycle on its eligible data: Stage 0/0D/1, IS, robustness, walk-forward where applicable, statistical selection, one-shot OOS, eligible HOLDOUT, risk and later platform/forward stages. No author-published metric or validation method substitutes for any SOP gate. If the author's validation method is shown, record it as `AUTHOR-DEMONSTRATED` for comparison; if not shown, record `NOT SHOWN`. Independently validate the frozen reconstruction under this SOP.

The exception does not override ordinary leakage rules. If the same period was separately used for EdgeOS discovery, selection, filtering, strategy debugging or validation before/during/after parity, mark the affected EdgeOS era/configuration consumed. If reconstruction iterations become strategy experimentation, separate and log those trials. OOS remains a one-shot exam once EdgeOS opens it; HOLDOUT remains sealed until eligible and is opened once only.

At Stage 4, count closed trades first. If fewer than 100, record `INSUFFICIENT` and do not inspect the performance result. Once the EdgeOS OOS performance is inspected, that config's OOS is consumed even if it fails. HOLDOUT is examined once only after Stage 4 passes. As at 2026-12-17, the 2026 HOLDOUT is incomplete; do not run Stage 4b until year-end closure and feed finalization.

### 1.6 Clock rules

Canonical timestamps are UTC instants. Preserve original timestamp, source timezone, UTC offset and DST rule. Display ET (`America/New_York`) as the common display clock; retain the instrument's native clock (for example America/Chicago) where it is used by strategy rules.

Declare each feed's trading-day boundary. Broker rollover, exchange session, 17:00 ET futures session boundary and prop-firm daily reset are distinct. Daily P&L, daily loss, bootstrap grouping and parity use the declared trading-day boundary, not the UI display clock.

### 1.7 Costs and tester assumptions

Pin spread/bid-ask basis, commission, slippage, swaps/funding, exchange fees, session gaps, order type, fill assumptions and currency conversion. Use the same cost model for points being compared. Cost changes create a new config/run identity and invalidate affected cost-sensitive stages.

Historical gates use 1-minute OHLC. OHLC does not prove intrabar tick ordering or actual fills. MODEL must state tie-break behavior. If stop and target can both be touched in one bar and order is unknown, use the conservative stop-first assumption for risk evaluation and label the ambiguity. Do not claim tick-level execution proof from OHLC data.

## 2. Strategy identity, model and change classification

The permanent research identity is:

**Strategy → Implementation → Version → Config → Run → Feed/Data revision → Validation result → Sleeve → Book.**

- **Strategy:** falsifiable trading idea and hypothesis.
- **Implementation:** one realization of the idea, initially Python; later a separate MT5, NT8 or other platform implementation.
- **Version:** frozen signal, exit and sizing logic with source hash.
- **Config:** parameters, presets and declared execution settings.
- **Run:** one immutable execution with a complete manifest.
- **Feed/Data revision:** one provider, instrument, resolution, coverage, clock, transformation and source hash.
- **Sleeve:** one strategy implementation/config applied to an account under a declared sizing method.
- **Book:** the sleeves combined in one account/package.

Python is the reference research implementation. A platform implementation is separately versioned and earns its own parity status. A Python research result does not automatically validate MT5 or NT8 code. A platform port does not automatically require the original Python research to be repeated when the research implementation and data have not changed; it requires the applicable platform parity and forward checks.

### 2.1 Change classification

| Class | Meaning | Required response |
|---|---|---|
| EXECUTION BUG | Code fails to implement the frozen MODEL. | Fix in a new implementation version; rerun affected execution/parity checks. If the bug changes signals or trade outcomes in historical logic, rerun affected research stages too. |
| STRATEGY CHANGE | Entry, exit, signal filters, risk logic or hypothesis changes. | New strategy version; restart affected research stages from Stage 2. |
| SIZING-MODEL CHANGE | Changes the strategy's native position-sizing formula or its parameters. | New config/version as appropriate; repeat Stage 5 and Stage 5b, plus affected strategy stages if sizing changes historical P&L. |
| ACCOUNT ALLOCATION CHANGE | Changes account size, sleeve mix, allowed exposure, contract choice or firm package without changing strategy logic. | Re-run Stage 5b only, provided sleeve data and strategy identities remain valid. |
| DATA / COST / SYMBOL CHANGE | Changes feed, data revision, costs, symbol mapping, contract economics or trading clock. | Re-run every affected data-dependent stage; keep old runs intact. |
| PLATFORM PORT CHANGE | Translates Python research into MT5/NT8/another platform without changing the hypothesis. | New Implementation ID/version; run Stage 7 parity using the same data where possible. |

An idea discovered during a test is recorded as a research note. Do not quietly change the frozen model during a gate.

## 3. Stage overview

| Stage | Name | Main purpose |
|---|---|---|
| RP | Reconstruction parity (optional intake lane) | Reproduce an externally demonstrated system for engineering comparison only; does not itself consume an EdgeOS research era or add an IS trial. |
| 0 | Specification | Write the exact hypothesis, rules, risk model and permitted tunables. |
| 0D | Data readiness | Confirm the selected feed is standardized and ready for the intended test. |
| 1 | Freeze | Freeze strategy/version/config/data/costs/engine and test window. |
| 2 | In-sample | Establish initial after-cost evidence on IS. |
| 3 | Robustness | Test declared parameter neighborhoods and cost stress on IS only. |
| 6 | Walk-forward | Test the refit/selection process, if the strategy actually refits. |
| 3S | Statistical selection gate | Apply after Stage 3 for fixed systems, or after Stage 6 for refit systems; always before OOS. |
| 3X | Adversarial falsification | Causal timing, risk-overlay isolation, execution realism, matched null controls and regime/concentration diagnosis before OOS. |
| 4 | OOS | One-shot frozen-config out-of-sample exam. |
| 4b | HOLDOUT | One-shot final exam after the holdout year closes. |
| 5 | Strategy risk profile | Build the strategy-level return/loss/drawdown distribution from eligible OOS evidence. |
| 5b | Book sizing and allocation | Allocate strategies across one account under real account/firm/contract constraints. |
| 7 | Platform parity | Compare a native platform implementation against Python reference trades. |
| 8 | Forward evidence | Evaluate live-forward Python signals and/or native terminal forward evidence by lane. |

## 3A. Reconstruction parity lane — external demonstrations and VideoMind

This lane applies when an implementation is reconstructed from a video, article, source fragment, chart, public report or other external demonstration. Its purpose is to determine whether the recreated engine does what the author demonstrated. It is not a strategy-selection stage.

1. Preserve source identity and timestamped evidence. Separate observed visual facts, transcript claims, inferred rules, conflicts and unknowns.
2. Freeze the author's demonstrated settings and the closest reproducible data/feed/execution assumptions. Record any mismatch between the author's environment and EdgeOS inputs.
3. Compare rule/parameter fidelity, signal and trade-event alignment, trade count/list, equity/drawdown path and displayed metric values. Predeclare tolerances and units. Classify each difference as evidence-extraction, implementation, data, clock/session, cost, fill-model or unresolved.
4. Correct reconstruction errors and missing demonstrated settings. Do not optimize alternative strategy parameters or invent rules to force the published outcome.
5. Record `RECON_PARITY` runs separately from `02_IS`, `03_ROBUST`, `06_WF`, `03_STAT`, `04_OOS` and `04B_HOLDOUT`. Reconstruction-only runs are excluded from `N_trials`.
6. Freeze the reconstructed MODEL, source hash, config, data identity and parity report. Then begin the normal EdgeOS research lifecycle without inheriting the author's performance claims or validation verdict.

Required reconstruction fields: source/video ID and hash; timecodes; author-stated instrument/timeframe/session; visible settings and analytics; extracted rules; OBSERVED/INFERRED/CONFLICTING/UNKNOWN status; exact implementation/config/data/cost identity; author comparison target; predeclared tolerance; mismatch classification; missing evidence; parity verdict; frozen candidate hash.

**Hard boundary:** Any change whose purpose is to find a better-performing rule/configuration rather than reproduce the demonstrated one is EdgeOS research. It must be versioned and counted under the ordinary IS trial ledger. If the work cannot cleanly distinguish reproduction correction from strategy experimentation, stop the parity-only claim and classify the uncertain work as research trials conservatively.

## 4. Stage 0 — Strategy specification

Create one MODEL document from `MODEL-TEMPLATE.md` before formal testing. The first implementation is Python. The MODEL must describe the strategy's actual research instrument and data feed; it is not assumed to be CME if the strategy is a CFD or another market.

Specify the hypothesis, falsification condition, exact signal/entry/exit rules, session and clock, intentional properties, data dependencies, native position-sizing method, tunables and version. The agent compares the MODEL against the Python implementation. Missing or conflicting rules block Stage 2; the agent does not infer strategy intent from a chart or performance result.

Stage 0 produces a frozen Python research specification. Later platform ports are recorded as separate Implementation IDs and must reference the same parent Strategy ID and the exact Python reference Version ID.

### 4.1 First-principles deconstruction (before any grid)

Before sweeping a single parameter, state the strategy's structural core and explicit hypotheses in the MODEL:

1. **Core mechanism:** what is the edge? (breakout, pullback-snapback, mean reversion, session opening range, momentum continuation, or other).
2. **Structural levers to test:** range/lookback window; entry timing and order type (bar close vs stop vs limit); timeframe and higher-timeframe confluence; session and timezone windows that drive vs dilute the move.
3. **Hypothesis goal:** tag every proposed change as either *reduce downside risk* (cut losses and drawdown) or *expand upside return*. Never tune blindly.

Stage 0 is not complete until the core mechanism, the levers to test and the downside/upside hypotheses are written down.

### 4.2 Winner and loser anatomy (Fold 1 Train only)

Before any grid is run, decompose the Fold 1 Train baseline trades separately into two pictures:

- **Winner anatomy:** where profit lives — holding-time buckets, MFE capture, front-loaded (up to about 3.5 days) versus multi-day trend tail (5 to 10 days and beyond), winning sessions, weekdays and years.
- **Loser anatomy:** where losses cluster — MAE versus stop distance, rapid stop-outs (under half a day), gap stops, whipsaw hours and sessions (notably New York hours), losing weekdays and the worst drawdown clusters.

Produce an anatomy chart without touching the Validation slice. Stage 0/2 is not complete until you can state in one sentence where the upside lives and where the downside bleeds on Fold 1 Train.

### 4.3 Timeframe benchmark (when sensitivity is unknown)

When timeframe sensitivity is unknown, benchmark candidate timeframes on the unchanged baseline first, before any parameter sweep. Record which timeframe expresses the signal best and why. A timeframe change is a new configuration and counts toward the trial ledger.

## 5. Stage 0D — Feed readiness

Select one feed for the strategy's intended instrument. Confirm its status, revision, schema, coverage, clock, source provenance, contract mapping and costs. The feed must be at least `STANDARDIZED`; formal gates require `READY`. A `LIMITED` feed may be used for a clearly labelled diagnostic run, but the result cannot claim a full validation pass beyond the documented scope. `BLOCKED` data stop the affected run.

Stage 0D is a readiness check, not a demand to replace an owner dataset with an external vendor. If a known gap or discrepancy does not affect the declared strategy window, document the boundary and continue only where the affected scope is genuinely excluded. Never bridge a missing interval with another provider without creating a new declared feed/revision and methodology.

## 6. Stage 1 — Environment and identity freeze

Before the run, freeze:

- Strategy ID, Implementation ID, Version ID and Config ID;
- Python source commit/hash and MODEL version/hash;
- preset/set hash or explicit shipped-default identity;
- feed ID, data revision/hash, manifest and transformation version;
- symbol/contract specifications, roll mapping and currency basis;
- cost-model hash and execution assumptions;
- engine/runtime version, dependency lock and relevant platform/tester build;
- 1-minute OHLC setting, timezone map, era window and session boundary;
- SOP version, stage-code version and derived seed.

If an item that affects the run is not pinned, do not start the gate. A rerun with a changed identity is a new Run ID.

## 7. Stage 2 — In-sample test

Run the frozen candidate once on IS using the pinned feed and costs. Do not optimize in this stage.

**Pass:** at least 300 closed trades, PF greater than 1.3 and positive net expectancy after costs. Fewer than 300 trades is `INSUFFICIENT`, not a pass. A fail returns the strategy to research; any new config is a new identity.

Record trade count, gross/net P&L, expectancy, PF, trade win rate, average win/loss, drawdown, exposure and the exact data/cost basis. The standardized report in §18 adds SQN, risk-multiple trade averages, capital-based returns, active-day/month hit rates, break-even hit rate and the year-by-month result matrix. These are reporting requirements, not new Stage 2 pass/fail gates. All sample and return measures must identify whether they are actual currency, percentage, points, contracts or normalized units.

## 8. Stage 3 — Robustness scan (IS only)

1. Sweep only parameters declared in MODEL.
2. Continuous numeric parameters use -30/-20/-10/0/+10/+20/+30% around the base, snapped to the legal step.
3. Categorical/boolean parameters use every declared legal value. Time parameters use the explicitly declared time steps.
4. Cross the two parameters with the largest one-at-a-time expectancy range and every pair declared in MODEL.
5. Apply the same feed, date window and cost model to each point. Never use OOS or HOLDOUT.
6. Classify the response shape: PLATEAU, SPIKE, BOUNDARY or SIGN-FLIP.

**Pass:** within ±20%, retain at least 60% of base expectancy, PF at least 1.0 and no expectancy sign flip. A 1.5x stress on spread, slippage and commission must remain positive after costs. A SPIKE is rejected. A BOUNDARY optimum is expanded once; if it keeps running away, reject. A sign flip inside ±20% rejects unless the parameter is hard-constrained in a new MODEL/version and the affected research restarts.

`N_trials` is every distinct IS configuration evaluated in the Strategy lineage, including manual/AI-generated configurations, discarded variants and walk-forward grid points, counted once per unique configuration. Maintain the cumulative count and preserve the trial ledger. It is an input to the Deflated Sharpe Ratio (DSR). Do not omit failed or abandoned trials. No OOS/HOLDOUT result may enter the trial set, model selection or debugging.

### 8.2 Expanding folds and IS partition (robustness of the research process)

When a strategy generates many candidate configurations, do not trust a single IS window. Partition IS into roughly 70% initial Train and 30% Validation, and divide the Validation slice into three equal expanding folds (for example IS 2018-01 to 2023-12 becomes Train 2018-01 to 2022-03, Val 1 2022-04 to 2022-10, Val 2 2022-11 to 2023-05, Val 3 2023-06 to 2023-12, with warmup before IS start). Benchmark the unchanged baseline across all three folds, the Validation slice and full IS before any grid is run. A candidate that fails a fold is dropped; a lucky single fold never carries a candidate forward.

### 8.3 Ridge-peak versus cliff-spike classification (candidate selection)

When a parameter sweep produces many cells, score every cell on both raw performance and a 3x3 neighbourhood stability test (neighbour mean, neighbour positive percentage and neighbour retention ratio = neighbour mean / cell score). Classify:

- **Valid ridge peak (eligible):** high-profit cell surrounded by at least 75% positive neighbours with at least 65% Sharpe retention. Keep it.
- **Fragile cliff spike (reject):** high cell whose neighbours fall off a cliff (below 50% retention or below 65% positive). Drop it as curve-fit.

From the eligible cells, build a Pareto front across (Sharpe, expectancy in R, return-to-drawdown, CAGR) and retain 4 to 5 diverse candidates separated across parameter space, never adjacent clones: a balanced risk-adjusted plateau, a high-expectancy/asymmetric candidate, a capital-efficiency/low-drawdown candidate, a validated high-profit ridge peak, and optionally a distinct secondary cluster. Early kill gate: if fewer than 50% of grid cells are profitable, or no plateau/ridge reaches IS Sharpe of at least 0.65, stop optimising and go straight to the statistical and kill gates instead of polishing noise.

### 8.4 Three-zone banded materiality gate (promoting any variant)

Never promote a variant on a small or noisy gain. Print a delta table (delta return, CAGR, max drawdown, return-to-drawdown, win rate, profit factor, Sharpe, Sortino, expectancy, trade count) versus the baseline or incumbent, and classify:

- **Zone 1 — noise/reject (keep baseline):** Sharpe delta below +0.05 and Sortino below +0.08 and return-to-drawdown below +10% and max-drawdown cut below 10% and expectancy delta below +8%.
- **Zone 2 — borderline/review:** at least one metric in the borderline band (Sharpe +0.05 to +0.12, Sortino +0.08 to +0.18, return-to-drawdown +10% to +20%, max-drawdown cut 10% to 20%, expectancy +8% to +15%). Promote only if at least three core metrics improve together on both Train and Validation, with no material degradation elsewhere and a clear structural or economic reason; otherwise keep the simpler baseline.
- **Zone 3 — clear material lift (promote):** Sharpe delta at least +0.12 or Sortino at least +0.18 or return-to-drawdown at least +20% or max-drawdown cut at least 20% with at least 90% of return retained or expectancy at least +15%, confirmed on both Train and Validation.

Hidden trade-off guard: reject any candidate that worsens max drawdown by more than 15% relative, drops profit factor by more than 0.08, or cuts trade count by more than 30% (unless it removes a proven negative-expectancy bleed regime). A new rule or filter needs stronger multi-metric consensus than tuning an existing parameter.

### 8.5 Exit engineering (trailing stop and maximum hold)

Guided by the winner/loser anatomy, sweep causal trailing stops (for example an EMA/ATR trail, keep-target and no-target variants) and finite maximum holding times (1 to 10 days) on Fold 1 Train only, then evaluate the top winners across all three expanding folds and the Validation slice. A variant replaces the incumbent only if it passes the three-zone banded materiality gate on both Fold 1 Train and Validation, with zero added ambiguity.

### 8.6 Session, time-range, MTF and weekday gating

Derived strictly from loser anatomy, test causal intraday session and time-range windows, weekday blocks and higher/lower-timeframe entry or stop refinements across all three expanding folds plus Validation. If the baseline timeframe is daily, also test intraday (for example 4-hour) session variants with the same parameters. A filter is promoted only when it clears the three-zone gate across both Fold 1 Train and Validation, with the complexity penalty (a new rule or filter needs stronger multi-metric consensus than tuning an existing parameter) and a passing causality check.

### 8.7 Multi-position scaling

Test maximum positions of 1, 2 and 3 on the surviving candidates across all three expanding folds, the Validation slice and full IS versus baseline. Record the effect on return, drawdown and exposure. A scaling change that worsens the risk profile without a material return lift is rejected.

 ### 8.1 Stage 3S — Statistical selection and robustness gate (IS only)

Stage 3S is mandatory before Stage 4. Run it after Stage 3 and, for refit systems, after Stage 6 has completed and the production configuration is frozen. It evaluates whether the research/selection process has credible statistical support. It does not replace Stage 2, Stage 3 neighborhood checks, Stage 6 walk-forward checks, Stage 4 OOS or Stage 4b HOLDOUT.

**Required gates on the frozen IS selection record:**

1. **Deflated Sharpe Ratio:** DSR probability at least `0.95`, computed from the selected configuration's daily net returns after costs, the observed return distribution's skewness/kurtosis and cumulative Strategy-lineage `N_trials`. Use a zero-Sharpe benchmark unless a different benchmark was declared in MODEL before testing. Record the exact implementation/version and all inputs.
2. **Probability of Backtest Overfitting:** PBO no greater than `0.05`, estimated with combinatorially symmetric cross-validation (CSCV). Use 16 contiguous time partitions of equal observation count as nearly as possible, and evaluate every symmetric half-in-sample/half-out-of-sample assignment (all 12,870 half/half assignments). For each split, select the best-performing trial in the in-sample half and record whether it ranks below the median of all trial configurations in the paired out-of-sample half. PBO is the fraction of such selection events. The comparison matrix must contain the eligible trial configurations on the same dates, feed revision, instrument, return basis and cost model. Include the entire eligible candidate set, not only the final winner. Include every distinct configuration actually evaluated by manual searches, grid searches and optimizer steps when it belongs to the declared aligned candidate universe; retain discarded/failed configurations in the trial ledger. Do not omit a trial merely because it was an intermediate or non-winning optimizer result. PBO is a selection-process diagnostic, not proof that the backtest assumptions or data are correct. The <=0.05 cutoff follows the original paper’s stated customary rejection approach; it is an EdgeOS policy threshold, not a universal mathematical constant (Bailey et al., “The Probability of Backtest Overfitting,” Journal of Computational Finance, 2017, https://escholarship.org/uc/item/4w1110bb). If there is no multi-configuration selection process (only one eligible configuration and no alternatives), mark PBO `NOT APPLICABLE` with evidence; do not fabricate a value. Otherwise missing candidate coverage or insufficient aligned observations is `INSUFFICIENT`, never PASS.
3. **Hansen Superior Predictive Ability (SPA):** p-value below `0.05` against the predeclared zero-net-return/no-trade benchmark using daily net returns after costs and the frozen candidate set. Pin the SPA implementation, studentization, dependence-preserving bootstrap design, replication count and deterministic seed before reading the result; record them in the manifest. The benchmark and test design cannot be changed after seeing the p-value.
4. **Dependence-adjusted t-statistic:** at least `3.0` for mean daily net excess return, using a Newey-West heteroskedasticity/autocorrelation-consistent standard error with Bartlett weights. Use the deterministic bandwidth rule `floor(4 × (T/100)^(2/9))`, where `T` is the number of eligible daily observations; record T, lag and statistic. The reference return is the declared benchmark, default zero net return.
5. **Neighbour stability:** across the existing Stage 3 ±20% neighborhood, the weakest evaluated neighbor must retain at least `70%` of base net expectancy (no more than `30%` deterioration), with positive expectancy and PF at least `1.0`. The existing Stage 3 requirement to retain at least `60%` remains in force; the stricter Stage 3S gate is additive and governs promotion.
6. **Top-10 concentration:** the sum of the up to ten largest positive net trade results after costs divided by total net P&L after costs must be no greater than `25%`. Calculate on the selected IS configuration. If total net P&L is not positive or the denominator is not meaningful, the strategy already fails the positive-edge requirement and this metric cannot PASS.
7. **Integrity prerequisites:** no look-ahead, survivorship, timestamp, execution-order or data leakage; feed eligibility and execution/cost assumptions must be verified and pinned. A proven leak or unverified material assumption blocks promotion; it is not offset by a strong statistical score.

For comparison of two parameter candidates—including the selected grid configuration versus a separately specified rule-based/heuristic proposal—run a **paired block bootstrap** on their date-aligned IS daily net-return series: resample the same 20-trading-day blocks for both candidates, jointly, for 1,000 replications. Both candidates must use the same feed revision, dates, instrument, costs, execution assumptions, sizing basis and frozen metric. Report the paired difference, 95% interval and bootstrap probability that the predeclared preferred candidate is superior. The metric, direction and any decision threshold must be declared in MODEL before the comparison. A probability such as 0.80 is informational unless explicitly predeclared as a policy gate; it is not an automatic default threshold. This comparison is an IS-only selection diagnostic; it does not substitute for Stage 6 or the one-shot OOS exam. A proposal created after reviewing the selected result is a new IS trial, increments cumulative N_trials and requires the applicable Stage 3/3S checks. Never compare candidates using OOS or HOLDOUT.

Use the same eligible IS return series and exact identity for all Stage 3S metrics. A statistical gate that is not computable is `INSUFFICIENT` or `NOT APPLICABLE` only under the specific rules above; it is never silently waived. Stage 3S failure stops promotion. A changed model/configuration is a new identity and restarts affected research stages.


## 8A. Stage 3X — Adversarial falsification and execution realism (IS only)

Stage 3X is a structured attempt to invalidate the frozen strategy before its one-shot OOS exam. It follows Stage 3S and precedes Stage 4. It supplements, and does not replace, Stage 3, Stage 3S, Stage 6 or any OOS/HOLDOUT gate. All discovery and model-selection experiments use IS only. Record every test, including tests marked NOT APPLICABLE, LIMITED or INSUFFICIENT.

**A. Freeze the claim before trying to break it**

1. Restate the primary edge hypothesis, expected market conditions, known failure conditions and falsification rule from MODEL.
2. Freeze the signal/entry/exit implementation, hashes, feed identity, costs, execution assumptions and sizing formula.
3. Classify each test as integrity audit, execution sensitivity, null/control experiment, regime/concentration diagnosis or risk overlay.
4. Do not change the primary signal, entry, exit or trade membership while claiming to test a risk-only overlay. Such a change creates a new Strategy Version/Config and counts as a new IS trial.
5. Predeclare each test's null, matching rules, statistic, expected direction, resampling design, replications and seed. Preserve failed tests and the complete test family. Performance-selection experiments count toward the lineage trial ledger; pure integrity checks do not.

**B. Causal and information-timing audit — mandatory**

Audit every value that can influence a decision at time t: signals, filters, volatility estimates, stops, targets, size, regime labels, session state and market-derived features. Record source timestamp, availability timestamp, calculation window, bar-close convention and earliest legal use.

Verify that rolling statistics use only available observations; higher-timeframe bars are closed; ATR/volatility/skew/breadth/order-flow inputs are available before the decision; finalized/revised data and future contract mappings do not leak backward; stops and quantity use information available at order decision; and quote/order-book state is not assumed before its timestamp. Verify timezone, DST, session and event clocks.

Use source/data lineage inspection and timestamp-level tests. Where practical, remove or perturb post-decision data and verify earlier decisions do not change. Any proven future-information dependency is a hard FAIL regardless of performance. Correct it in a new identity and rerun affected stages; never repair a result in place.

**Concrete future-mutation test.** For every new adapter, timeframe wrapper or filter, multiply bars at or after the midpoint by 1.5x and assert that all pre-midpoint closed trades have a bit-identical count and net P&L. Record the test, the midpoint used and the result. A failure blocks promotion.

**C. Signal-versus-risk-overlay isolation**

Where a proposed improvement changes only risk management, retain the frozen baseline signal and trade opportunities. Compare baseline and overlay on the same dates, feed, signal events, execution model and cost basis. Report unchanged signal/entry/exit hashes, trade-membership reconciliation, size/stop changes by trade, gross/net results, drawdown, tail loss, exposure and account-limit effects.

If the overlay changes eligibility, order timing, fill probability or trade membership, it is not a pure sizing overlay and must be classified as a new strategy/configuration. Risk overlays may use only causal inputs and must be declared in MODEL. Optimizing weak IS periods is permitted only as a predeclared experiment; it does not authorize OOS/HOLDOUT inspection and increases the trial count. Always report the untouched baseline.

**D. Execution realism ladder — mandatory assumption audit**

Reconcile the backtest fill model against the strongest eligible execution evidence available:
1. Actual reconciled executions for the exact implementation/account.
2. Timestamped bid/ask quote replay with correct order-side pricing.
3. Tick/trade replay with bounded spread and fill assumptions.
4. Bar approximation with conservative same-bar and gap handling.

State the strongest level available and what remains unproven. Test market and stop orders separately where applicable. Include spread, commission, exchange/broker fees, slippage, gaps, partial fills, latency, rejection and price improvement only where supported. Buys require ask-side evidence and sells require bid-side evidence; do not assume fills at unavailable mid/last prices. Stops must account for gaps and adverse execution rather than assuming a fill at the stop price. OHLC does not establish order-book depth, queue position or fill probability.

Report base, adverse and severe-but-plausible execution scenarios with their evidence. Human/latency delay must use a measured or explicitly bounded delay model, not an arbitrary universal penalty. If quote/tick/order-book data are absent, retain the lower evidence tier and mark execution realism LIMITED. If changed fills alter trade membership, create a separate Run/Config rather than a cost-only recalculation.

**Broker-realism scenarios.** Where the owner's live broker is known (for example Pepperstone Razor on MT4/MT5/cTrader/TradingView), verify its asset-specific live specs before the pre-OOS package: raw spread, commission (3.50 USD per lot per side on MT5/TradingView, 3.00 on cTrader for FX and XAUUSD, spread-only with zero commission on non-gold index/commodity CFDs), realistic slippage, contract and tick size, and overnight swap including the Wednesday triple charge for multi-day holds. Run at least three named environments inside IS — Engine Default, Broker All-In and Broker Harsh — plus combined stress at 2x, 3x and 4x with the worst year, worst quarter, top 5% of wins and a 10% random-day skip removed. Record which specs were verified against the broker and which were assumed.

**E. Matched null and negative-control experiments — conditional**

Use only controls meaningful to the hypothesis and valid for the data structure. Examples: random entries matched on eligible session/time, direction opportunity, holding/exit rule and costs; signal-label/direction permutation where exchangeability is defensible; circular shifts or block permutations of explanatory features; signal inversion as a directional diagnostic; and one-at-a-time feature/filter ablation.

Define the null, matching constraints, replication count, block/shift design, seed and statistic before execution. Preserve serial dependence where relevant. Naively pairing one day's feature with another day's price, shuffling individual minutes or independently randomizing correlated observations can create an invalid null.

Report the observed statistic against the null distribution, finite-sample-corrected empirical tail probability, uncertainty where available and complete test universe. Failure to beat one chosen null does not prove an edge; passing a null test does not prove causality or execution feasibility. Controls are diagnostic unless a MODEL-declared gate says otherwise. Disclose the complete family and multiple-testing treatment; never report only the most favorable test.

**F. Regime, period and concentration diagnosis — mandatory**

Investigate exceptional years, months, sessions and market conditions without selecting a favorable narrative after seeing results. Use objectively measurable, timestamp-valid regime definitions. Report year/month/session/regime P&L, expectancy, sample count and uncertainty; contribution of largest positive days/trades; worst periods; results with exceptional periods removed (diagnostic only); and whether the regime can be identified in real time.

Do not infer causality from a calendar label. A post-hoc regime split or filter is a new IS trial and must be declared, counted and revalidated. OOS/HOLDOUT cannot be used to invent or tune regime definitions.

**Regime-classifier audit.** When a regime or volatility classifier is used, keep the Validation slice sealed during Train attribution. Audit the classifier first and report its out-of-sample next-day accuracy, macro and per-class precision, recall and F1 against persistence and majority baselines. Run standalone causal backtests for every volatility cell, direction cell and volatility-times-direction cell with no dashed metrics, plus any candidate sizing or block rule. Only after the owner authorises unsealing the Validation slice may the proposed regime rules be tested on it, using the three-zone materiality gate, and any rule that degrades Validation Sharpe or max drawdown versus the flat one-times baseline is rejected.

**G. Parameter, data and noise sensitivity — reconcile with existing gates**

Stage 3 already requires parameter-neighborhood tests and Stage 3S records the complete selection universe. Do not duplicate those sweeps. Where MODEL identifies material data/measurement uncertainty, run bounded perturbations based on documented uncertainty: timestamp jitter within known clock error, price/feature noise within measured precision, legal parameter perturbations, or alternate eligible feed revisions as separate identities.

Do not inject arbitrary noise levels or claim robustness because many random variants remain profitable. State the perturbation distribution, magnitude, dependence structure, seed and rationale. Report the full distribution and failures, not only the median or best case. New feeds, transformations, signals or configurations receive new identities and trial accounting.

**Stage 3X outcome**

Record each test as PASS, FAIL, LIMITED, NOT APPLICABLE or INSUFFICIENT with evidence and reason. A proven causal leak is FAIL and blocks promotion. An unverified material execution assumption is LIMITED and cannot be described as execution-validated. A failed diagnostic null is not automatically a strategy failure unless its gate was predeclared. Missing required evidence cannot become PASS.

Stage 3X does not permit early OOS/HOLDOUT inspection. Proceed to Stage 4 only if all existing gates and hard integrity requirements pass. Any corrective code/config/data change creates a new identity and restarts affected stages. Keep baseline, overlays, null controls and execution scenarios as separate immutable runs.

### H. Matched null, drift attribution and fill-resolution audit

For every surviving finalist, before the pre-OOS package:

1. **Matched null (MCPT):** run at least 100 simulations with p below 0.05, matching the null to the filter type — bar null for price patterns, time-of-day null for session or hour filters, day null for weekday filters.
2. **Drift attribution:** compare against passive buy-and-hold on return, CAGR, max drawdown, Sharpe, Sortino and exposure percentage. State whether the edge comes from timing or from holding the asset.
3. **LTF fill-resolution audit:** replay higher-timeframe signals on 1-minute (or the finest available 5-minute) bars so every entry, stop, target and exit resolves at intraday order with zero ambiguity; verify trade count, win rate and Sharpe parity.

### I. Pre-OOS forensic audit and portfolio contribution

Before presenting the pre-OOS readiness package for human authorisation, verify: two-cut causality; plus or minus 15% parameter stability; yearly consistency; removal of the top 5% of wins with profit factor still above 1.0; a 0.000% metric cross-check; and per-leg correlation and combined impact against the untouched standing portfolio. Publish chosen finalists through the dashboard with chart-first display, summaries displayed and zero unavailable panels. Then stop and wait for human OOS authorisation.

### J. Pre-OOS 4 × 5,000 Monte Carlo suite (on broker all-in)

Before the pre-OOS readiness package, on the Pepperstone Razor all-in cost basis, run 5,000 simulations each of reshuffling, resampling, block reshuffling (block size 10) and block resampling (block size 10). Report P5, median and P95 return, CAGR and max drawdown; probability of drawdown exceeding 10, 15, 20 and 30 percent; probability of loss; maximum underwater days; average recovery days; and maximum losing streak. Use these to calibrate realistic soft-warn and hard kill switches. Record the seeds and design in the manifest.

## 9. Stage 6 — Walk-forward (refit systems only)

Required only when MODEL declares that production re-selects parameters/configuration on a schedule. Fixed systems skip Stage 6.

Use anchored folds unless MODEL explicitly declares rolling. Minimum train window is three years, or five years where training activity is below 40 trades/year. Each fold trains on data available through year Y-1 and tests once on year Y. Never expose the fold test year to selection.

For every fold, use only the declared MODEL grid. If the full grid exceeds 5,000 configurations, retain the four parameters with the largest Stage 3 one-at-a-time expectancy range and freeze the rest at defaults. No genetic or randomized optimizer.

Candidate eligibility on train: at least 100 trades, positive after-cost expectancy, PF above 1.0 and a valid positive Ulcer denominator. If none qualify, record `NO-SELECTION`; the fold trades nothing and counts as unprofitable.

Select by the fixed smoothed UPI rule: annualized net P&L per unit divided by Ulcer Index, where Ulcer is the root mean squared daily drawdown from the running peak of constant-unit closed-trade equity. Smooth each candidate by the median UPI of itself and its one-step neighbors; ineligible neighbors count as zero. Tie-break by smallest normalized distance to MODEL defaults, then parameter-name order.

**Pass:** at least 70% profitable test folds; walk-forward efficiency at least 0.5; parameter dispersion no more than 0.5 of the allowed range; no more than 40% boundary picks; no fold breaches the applicable reference risk gate. The parameter-wise median of fold picks, snapped to the declared grid, must pass the Stage 3 neighborhood gate on full IS.

Run Stage 6 before Stage 3S and Stage 4. The resulting frozen production config then completes the Stage 3S statistical gate and takes its one-shot OOS exam. Later scheduled refits are separate configs and do not reopen a consumed OOS/HOLDOUT exam.

## 10. Stage 4 — OOS test (one shot)

Run the frozen config once on 2022–2025 OOS. Calculate and record trade count first. If fewer than 100 closed trades, record `INSUFFICIENT` and do not inspect performance columns. Otherwise read and record the full result.

**Pass:** positive net expectancy after costs and PF at least `max(1.0, 0.6 × IS PF)`, with at least 100 closed trades. Failure invalidates that config's OOS result. A different config restarts at Stage 2; do not retest the failed config on the same OOS window.

Report OOS Sharpe on the same daily-return and annualization basis used for the IS Search Sharpe. Generate the OOS report block separately from Search/IS; do not merge its rows, heatmap cells, trials or ranking inputs into Search. Report Stage 3S metrics as frozen IS evidence; do not recompute or re-select them using OOS. Stage 4 performance remains one-shot and cannot be used to tune, rank or debug variants. Apply the standardized performance metrics and cost layers in §18 only after the one-shot trade-count gate permits performance inspection.

### 10.1 Post-OOS drift-versus-alpha decomposition

Once the one-shot OOS result is recorded, test whether survival came from genuine timing edge rather than a passive rally:

1. **CAPM decomposition:** regress strategy returns on the asset's returns; report Jensen's alpha, beta, t-statistic, p-value and information ratio.
2. **Zero-drift detrended OOS:** strip the asset's drift from OOS returns and re-evaluate.
3. **Drift-preserving OOS MCPT:** run bar and time-of-day null tests that preserve drift, to show the timing component survives.

None of these steps permit retuning. They are diagnostic only.

## 11. Stage 4b — HOLDOUT (one shot)

Only after Stage 4 passes, run the identical frozen config once on the completed 2026 HOLDOUT. Do not inspect, tune or debug against HOLDOUT before this run. Keep the Stage 4 floor unchanged: at least 100 closed trades, positive net expectancy after costs and PF at least `max(1.0, 0.6 × IS PF)`. Add these holdout requirements: (a) positive net P&L when the pinned spread, slippage and commission components are each stressed to `2.0x`; and (b) Holdout/Search Sharpe retention of at least `0.50`, defined as HOLDOUT annualized daily Sharpe divided by the selected IS-search annualized daily Sharpe on the same return basis. If the Search Sharpe denominator is not positive or either Sharpe cannot be calculated on a valid aligned daily series, the retention metric is unavailable and Stage 4b cannot PASS. If fewer than 100 trades, record `INSUFFICIENT` with performance sealed. After the one-shot HOLDOUT read is complete, render the post-exam Search-versus-HOLDOUT comparison defined in §18. The two eras remain separately labelled and are never summed, pooled, fed back into Search, included in the IS trial universe or used to re-rank configurations. The 2026 HOLDOUT remains inaccessible until the calendar year is closed and the complete eligible feed is finalized; the exam is one-shot.

## 12. Stage 5 — Strategy risk profile

Stage 5 characterizes the strategy's own realized risk. It does not force every strategy into a stop-risk model or determine the final account allocation by itself.

### 12.1 Inputs

Prefer eligible, non-consumed OOS trade and daily-equity records from the exact strategy/version/feed/cost identity. Include actual strategy-native position sizing. Preserve zero-trade days and aggregate P&L by the declared trading-day boundary. Use HOLDOUT only after it has been completed and formally rolled into the eligible historical sample under the annual roll rule; do not mix an untouched holdout into a sizing calculation.

A consumed/legacy OOS period is still usable for a clearly labelled **risk-only profile** when it represents the strategy's actual available history. Actual broker/terminal recorded trades may also support a separate risk-only profile. These records can inform Stage 5b book sizing; they do not create a clean OOS validation verdict and must not be relabelled as untouched research evidence. Preserve each source, feed and implementation separately. Record sample size, date range, completeness, missing intervals, open/floating exposure availability and any known contamination. Where the evidence is thin or incomplete, widen the reported uncertainty and mark the book allocation accordingly; do not invent a clean sample or silently pool unrelated feeds.

### 12.2 Risk model types

MODEL must declare how the strategy sizes. Supported types include:

- fixed lots/contracts;
- fixed dollar risk or fixed cash amount;
- fixed-balance sizing (risk calculated from a declared reference balance, without compounding);
- balance-percentage or compounding sizing;
- stop-distance/range-based sizing, where lot size changes with the protective stop/range;
- volatility- or signal-strength-variable sizing;
- strategy-specific sizing, with exact formula and limits;
- intentional no-protective-stop sizing/exit logic.

The sizing formula is part of the strategy identity. Do not replace a strategy's declared method with a generic percent-risk calculation. When variable sizing is used, report both the actual size path and normalized per-unit results. Keep fixed-balance and compounding cases distinct.

### 12.3 Risk measures

Report at least:

- net and gross expectancy, PF, win rate and trade count;
- daily net P&L and daily return on the declared reference balance;
- maximum closed-equity drawdown, drawdown duration and recovery time;
- largest loss, loss streaks, worst day/week/month and tail-loss quantiles;
- P&L-to-drawdown and return-to-drawdown measures;
- exposure, trade overlap, average/maximum position size and time in market;
- MAE/MFE or intratrade adverse excursion when the source actually contains it;
- stop-risk and planned-risk measures where stops exist;
- actual historical loss behavior for no-stop or signal/time-exit systems.

`R_loss` may be reported as a normalization measure (mean absolute losing net P&L per declared unit size on IS) where a meaningful unit exists. It is not assumed to be the strategy's true per-trade stop risk or a complete risk model. `R_plan` is defined only when the strategy has a protective initial stop and is the planned stop loss including modeled costs. A deliberate no-stop strategy records `R_plan = N/A — intentional no protective stop`; do not label it defective or untradable. For the report's per-trade risk multiple (`R_trade`), use the predeclared native planned cash risk or reference risk unit applicable to that trade at entry. Where a protective stop exists, planned cash risk is the initial stop distance in points × verified point value × actual units/contracts, plus modeled costs. For no-stop or non-stop-native strategies, a separate reference cash-risk unit may be used only when the strategy actually defines it. It must be derived from the actual sizing/risk contract and frozen before the run. Do not substitute `R_loss`, maximum historical loss, a later stop distance or an arbitrary fixed dollar denominator. If a valid per-trade reference unit does not exist, report currency/points and set `R_trade`, mean/median R and SQN-on-R to `N/A` with the reason.

For a dynamic sizing system, define the reference unit and show how actual sizing varies with balance, range, volatility, fixed-dollar rules or other drivers. Never divide variable-sized P&L by an arbitrary lot to create a misleading comparison.

### 12.4 Monte Carlo

Use both methods below on the selected risk-evidence sample. Prefer eligible, non-consumed OOS evidence. For legacy/recorded risk-only profiles, use the explicitly declared actual sample window and retain its evidence label. Path length for the block bootstrap is `round(sample_trade_count × 252 / sample_trading_days)` trades, representing one year of that strategy's observed activity.

**A. Dependence-preserving block bootstrap — future return-path uncertainty.** Run 5,000 deterministic paths using trade-block resampling of lengths 5, 10 and 20 trades; report the most conservative drawdown result. Aggregate to declared trading days for daily-loss and account-level analysis. Compute DD95 as the 95th percentile of path max drawdown. Estimate DD95 uncertainty with 500 outer block-bootstrap samples of the selected risk-evidence sample, using block length 10 trades, and use the 90th percentile of those DD95 estimates as `DD95*`. For Stage 5B, retain its separate joint calendar-day book bootstrap and existing sleeve co-movement rules.

**B. Trade-order permutations — sequence sensitivity only.** Run 10,000 deterministic random permutations without replacement, using the same observed trade-outcome records and changing order only. For fixed-size/fixed-cash systems, reorder the exact realized net P&L records without changing their values, sizes, costs or membership. For balance-dependent, compounding or other path-dependent sizing, permute the normalized per-unit outcome records (for example, the declared return or R unit) and reapply the frozen native sizing formula sequentially to each path; do not simply shuffle dollar P&L if that would detach it from the sizing rule. If the native formula cannot be reconstructed exactly, mark this permutation result `UNAVAILABLE` and explain why rather than substituting an invalid calculation. This estimates sensitivity to ordering of the realized sample. It is not a forward-return model, does not preserve serial dependence or calendar clustering and cannot replace the block bootstrap. Report historical versus shuffled maximum drawdown, the shuffled max-drawdown percentiles `1, 5, 10, 25, 50, 75, 90, 95, 99`, and probabilities of breaching each supplied cumulative account/firm drawdown limit. Do not calculate daily-loss-limit breach probabilities from shuffled trades; retain those calculations in the day-preserving block-bootstrap/book methods. Report losing-streak distributions and trade count to trough/recovery. Do not attach calendar-day timestamps to shuffled paths; calendar days to trough/recovery belong to the historical or date-preserving bootstrap paths. Do not invent a breach limit where no verified account/firm threshold has been supplied.

Use deterministic seeds derived from the frozen identity and method-specific stage code; record the exact concatenation order and encoded inputs in the manifest. No manual seed selection.

Also report mean versus median trade P&L; gross, 1x-cost and 2x-cost results; and the break-even cost multiple at which PF reaches 1.0 (or `UNAVAILABLE` where the cost model cannot be scaled or solved reliably). Report the ten largest drawdowns and their recovery durations. Calculate 63- and 126-trading-day rolling annualized Sharpe and rolling standard deviation of daily net returns. Show the absolute value and ratio versus the frozen full-OOS baseline standard deviation; record the baseline Run ID/hash and never recompute the reference as the window moves. Report MAE/MFE, MFE capture, result versus trade duration and exit-reason P&L where the exact underlying bars/timestamps support them. One-minute OHLC may only approximate intrabar MAE/MFE and cannot resolve unknown intrabar order; label the estimate and its limitations. For hour-of-entry, weekday and month buckets, display the 95% block-bootstrap confidence interval for mean net expectancy after costs, using 5/10/20-trade blocks and showing the most conservative interval, plus sample count. Buckets with fewer than 30 trades are visibly greyed/de-emphasized and excluded from automatic filter recommendations.

Rolling deviation and recovery duration are diagnostic observations against the frozen baseline and may inform a future, separately approved EdgeOS Operations specification. They are not automatic strategy kill, suspension, exposure-reduction or deployment triggers in this SOP.

Seed: `int(sha256(strategy_version + config_hash + feed_revision_hash + cost_hash + stage_code)[:8], 16)`. The exact concatenation order and encoded values are stored in the manifest. No manual seed selection.

For risk-only legacy/recorded profiles, report the evidence class and do not call the results a research validation gate. Keep separate feeds and implementation records separate; do not pool them to make one sample look deeper. A supplementary full-history or IS stress test is allowed but must be labeled NON-GATING.

### 12.5 Stage 5 output

Produce a strategy risk profile/envelope bound to the exact identity and explicitly label its evidence class (`CLEAN-OOS`, `LEGACY-RISK-EVIDENCE`, `RECORDED-EXECUTION` or `LIMITED`). Include both Monte Carlo methods and all required sequence/return-path diagnostics from §12.4. It supplies risk evidence to Stage 5b and later monitoring systems. It does not itself assign a global EdgeOS grade, ranking, prop-fit label or live operating state.

## 13. Stage 5b — Book sizing and allocation

Stage 5b replaces the former generic risk ladder and the former rule that a strategy is automatically unplaceable when a minimum lot exceeds a theoretical one-trade risk number.

Its job is standard portfolio allocation: determine which legal size configuration for each strategy can operate together inside the actual account or firm constraints, using empirical strategy behavior and the joint risk of the book.

### 13.1 When it runs

Run when a book is created or materially changed: account size/currency/limits change, firm/package changes, sleeve is added or removed, execution contract changes, or a material sizing configuration changes. Do not rerun strategy research simply because the book allocation changes.

### 13.2 Inputs

- account size, base currency, equity/balance basis and any external capital movements;
- actual firm/package rules, including daily loss, overall/static/trailing drawdown, reset clock, consistency, payout and prohibited-practice constraints;
- account owner-specified daily-loss and overall drawdown limits for non-prop accounts;
- all sleeve Stage 5 profiles and their daily/trade-level history;
- each strategy's native sizing formula and current config;
- execution contract, lot/contract increment, point value, tick value, currency conversion, commission, slippage and margin;
- trade dates/times and daily P&L needed to preserve co-movement and overlap.

For a prop account, research the official current rules and preserve URL, access date, effective date and package/version. An unverified rule cannot be treated as compliant. Model one chronological daily-start attempt per eligible trading day where the firm rules require attempts; attempts that overlap in calendar time are not independent. For a standard account, the owner supplies the actual risk limits; the agent does not invent a “risk appetite level”.

Before sizing, complete the [contract spec checklist](BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned execution instrument on each target firm/product/stage, server and account. Record verified specs and sizing evidence in the book manifest. Missing or mismatched evidence blocks Stage 5b approval and deployment.

### 13.3 Portfolio calculation

1. Combine sleeves by calendar day using each sleeve's actual trading-day convention and currency conversion. Preserve days with no trades. For a prop account, use 80% of the binding firm drawdown budget as the working ceiling for simulated drawdown; the remaining reserve covers floating excursions, slippage and overshoot. Never use the reserve to exceed the firm's actual hard limit. For a standard account, use the owner's stated daily-loss and overall-drawdown limits as the hard ceilings; do not invent a risk-appetite percentage.
2. Resample joint calendar-day blocks of 5, 10 and 20 days so correlated strategies and overlapping market periods remain together. Do not treat sleeves or attempts as independent when they share dates.
3. Simulate each sleeve's actual declared sizing method, including variable stop/range sizing, fixed-balance sizing, compounding and fixed-size rules. Any portfolio-level exposure adjustment must be an explicit allocation overlay allowed by the MODEL; it must preserve the strategy's native sizing relationships and cannot silently rewrite its logic.
4. Run at least 5,000 joint book paths over 252 trading days of activity using calendar-day block lengths 5, 10 and 20; report the most conservative breach/drawdown outcome. For book DD95*, take the 95th percentile of path maximum drawdown, repeat this estimate on 500 outer joint-calendar-day block-bootstrap samples of length 10 days, and use the 90th percentile of those estimates. For daily loss, take each path's largest one-day loss and report its 95th percentile. Derive the seed from the frozen book manifest and stage code. The manifest includes each sleeve Run ID, feed/revision, account/firm rule revision, contract economics, allocation grid and solver version.
5. Respect legal lot/contract increments, margin, max position, account and firm restrictions. Model the execution contract's economics, not only the signal feed's point movement.
6. Calculate expected net return, maximum drawdown, DD95*, daily-loss quantiles, expected shortfall of daily losses, risk of breach, margin use, concentration and each sleeve's marginal contribution to book risk.
7. Establish feasibility before optimizing. For standard accounts, the p95 daily-loss estimate must remain within the owner's daily-loss ceiling and DD95* within the owner's overall-drawdown ceiling. For prop accounts, simulate the actual firm's daily and overall loss rules and keep the drawdown working ceiling at 80% of the binding firm budget. Report p99/worst observed outcomes as stress information, not as guaranteed bounds.
8. Search legal sleeve-size combinations deterministically. First apply a common exposure scale to the permitted allocation overlays and find a feasible starting vector by bisection, rounding down to legal increments. Then perform coordinate ascent in stable sleeve-ID order, increasing one sleeve by one legal increment at a time and keeping a change only when all constraints remain satisfied and the objective improves. Repeat full sweeps until no improvement or 200 iterations. If an overlay is not permitted or a sizing method is not safely scalable, hold its native output fixed and optimize only the other declared controls. Reject only configurations that fail actual constraints, not because a single generalized 1R estimate is too large.

### 13.4 Objective and constraints

For a standard account, maximize expected net portfolio return over the 252-trading-day horizon, subject to the p95 daily-loss, DD95*, margin, legal-size and instrument constraints in §13.3. Use the empirical joint-path distribution, not a normal-return assumption. If two feasible allocations have expected returns within one bootstrap standard error, prefer, in order: lower DD95*, lower expected shortfall of the worst 5% of daily outcomes, lower margin use, then lower concentration. These tie-breaks are applied in the same order every time.

For a prop account, first satisfy every verified firm constraint, including daily loss, trailing/static drawdown, reset clock, consistency and payout eligibility. Where the package has a payout target, maximize probability of reaching the first eligible payout; ties minimize median time to payout, then lower DD95*, daily-loss expected shortfall and margin use. The solver must not relax firm limits or exploit an ambiguity to improve payout odds.

Do not use prefilled conservative/normal/aggressive probability profiles as substitutes for actual constraints. The solver reports the probabilities implied by the proposed allocation. An owner may ask for alternative scenarios, but the active allocation must identify its selected account/firm constraints.

### 13.5 Strategy-specific risk and no-stop systems

A strategy with wide stops, no protective stop, historical-loss sizing, range-based lot sizing, fixed-balance sizing or unusually high nominal per-trade exposure is not automatically rejected. Model its actual historical loss distribution and sizing behavior, including large losses, loss clusters, max drawdown, recovery and portfolio contribution. State limitations when intratrade MAE or floating exposure is unavailable.

A no-stop strategy has no `R_plan`; the book solver uses the realized daily/trade loss distribution, available MAE, position exposure, drawdown path and stress scenarios. Do not invent a stop or force the system into stop-based sizing.

A minimum lot/contract is not an automatic rejection. It becomes `NOT PLACEABLE` only when the smallest legal size fails a binding account/firm/margin constraint under the full simulated book model, or when the instrument cannot be traded under the account rules. Otherwise the solver may use the minimum size and show the resulting exposure and risk.

### 13.6 Futures micros

The solver may use MNQ/MGC contract economics with NQ/GC signal data, where the strategy and venue permit it. It must calculate the micro contract's point/tick value, fees, margin and legal increment separately. A $50k–$100k account is not automatically considered safe; the solver demonstrates the resulting risk distribution and constraints for the chosen contract size.

### 13.7 Stage 5b outputs

Return a versioned book allocation with the selected size per sleeve, allowed sizing method, account/firm constraint set, joint simulation assumptions, expected net return, return-to-drawdown and P&L-to-drawdown ratios, return/risk distributions, breach probabilities, margin/concentration, each sleeve's marginal risk contribution, binding constraints, alternative feasible allocations and reasons for any rejected size. The book artifact references each sleeve's own Strategy/Implementation/Version/Config/Feed/Run IDs. It does not collapse the book into one fake feed or one strategy verdict.

## 14. Stage 7 — Native platform port parity

Python is the reference research implementation. A strategy becomes `PORT-ELIGIBLE` after Python Stages 0, 0D, 1, 2 and 3 pass; Stage 6 must also pass when the MODEL declares refitting; and Stage 4 must pass on an eligible OOS window. A `LIMITED` result may proceed only with the LIMITED label retained. Stage 4b is completed when the holdout year is closed and eligible; it is not run early merely to authorize a port. Platform work is a new Implementation ID and version. It does not require repeating Python historical research when the Python reference, MODEL and data identity remain unchanged.

### 14.1 Same-data parity

The strongest parity condition is that Python and the platform analyzer consume the exact same standardized data revision, instrument mapping, session clock and relevant costs. This is the intended path for an NT8/C# port of an NQ/GC futures strategy when the same CME dataset can be loaded in both environments.

When inputs are identical, compare the trade decisions directly: entry timestamp/bar, direction, exit timestamp/bar and reason, trade count and per-trade P&L/equity after matching execution and cost assumptions. The platform port must reproduce the Python reference within the declared tolerances. No separate Python historical retest is needed merely because the implementation is C#.

### 14.2 Different-feed parity (typically MT5 CFD)

There are two distinct cases:

- **Different feed, same instrument:** compare the input bars over the exact overlap (timestamps, sessions, OHLC, spread/bid-ask, missing bars, clock, symbol specifications and costs). If the platform bars can be exported, load that exact revision into Python and replay the Python reference on it. Then compare both implementations on the same bars. Do not score an unexplained trade mismatch as a code defect until data differences are isolated. If the exact bars cannot be reconstructed, record `DATA-COMPARISON` or `UNRESOLVED`; do not claim six-gate same-data parity.
- **Different instrument or proxy:** for example, an NQ futures research series later adapted to a USTEC CFD. This is not a same-instrument parity test. Create a separately identified target-instrument implementation and Python reference on that target's own feed, validate the target-instrument behavior to the extent required by the strategy change, and then compare its native platform port against that Python reference. Never demand identical trades between different instruments or treat CFD results as NQ futures validation.

For MT5, the user runs Strategy Tester on the selected demo server/instrument and exports tester results from their PC to EdgeOS. Record server/feed identity, symbol specifications, tester settings, date window, timezone and data revision. Export underlying bars too where the terminal/provider permits it; otherwise state exactly what can and cannot be verified. Each export and retest is versioned.

IC Markets is the first MT5 broker feed to benchmark. A MetaQuotes-branded server is evaluated as a specific server/feed, not assumed to be a universal source. Select the usual MT5 validation provider only after measuring coverage and quality by symbol. Dukascopy remains excluded from historical testing and parity-provider selection; it is reserved for Python live-forward.

### 14.3 Six parity measures

Apply these measures only after the data relationship is established. Use the same denominator and matching algorithm in all runs.

1. **Entry match:** one-to-one match on same asset and direction within ±1 bar. Choose matches by minimizing total absolute timestamp difference. Jaccard match rate `matched / (reference_count + platform_count − matched)` must be at least 95%.
2. **Exit match:** among entry-matched trades, at least 95% exit within ±1 bar; record exit reason and boundary treatment.
3. **Per-trade P&L:** at least 95% of matched trades have absolute P&L error no greater than `max(5% of absolute platform P&L, 0.05 × declared R_loss)` in the same account currency, after declared cost/contract mapping. Report mean, median, p95 and maximum error.
4. **Trade count:** absolute count difference divided by platform trade count is no greater than 3%. Report boundary-truncated trades separately and exclude only those explicitly identified from the agreed denominator.
5. **Aggregate P&L:** absolute aggregate difference is no greater than `3% × max(abs(platform aggregate P&L), one platform R_loss in account currency)`. Both aggregates use the same currency and cost basis.
6. **Equity curve:** maximum aligned closed-equity deviation is no greater than 1 platform `R_loss`, using the same balance basis and currency.

All six are reported separately. A single blended parity score cannot conceal a failed measure. If the feeds differ, first perform a separate data comparison. Do not apply or report a same-data parity PASS to different bars. Where the user can export the MT5/other platform bars, load that exact exported data revision into Python and replay the Python reference against it; then compare both implementations on the same bars. Otherwise classify the result as `DATA-COMPARISON` or `UNRESOLVED`, not a completed code-parity PASS.

### 14.4 Versioned export and repair history

Each MT5/NT8 parity attempt is a distinct version/run. A code fix, configuration change, data change or retest creates a new version/run and retains earlier exports for comparison while the parity case is open. A later successful export never overwrites an earlier failed one.

Tester exports and any temporary raw files are stored in a restricted temporary parity area. Retain them while the case is unresolved. When the case closes as `PARITY-PASS`, `PARITY-FAIL`/implementation rejected, or `PARITY-UNRESOLVED` because parity could not be achieved, delete the temporary raw export files according to the retention rule. Keep only the minimum non-sensitive audit record: hashes, run IDs, summary metrics, discrepancy classification, decision and deletion event. Do not retain credentials or full account statements in the parity area.

## 15. Stage 8 — Forward evidence

Forward evidence is kept separate by source and what it proves. It does not replace historical validation and one lane cannot inherit a PASS from another.

| Lane | Meaning | What it does not prove |
|---|---|---|
| `PYTHON LIVE-FORWARD` | Python strategy signals generated in the EdgeOS/local Python runtime using a forward-updating feed. Dukascopy may be used here only, under the approved six-hour refresh cadence. | It is not a historical backtest, tick-live stream or broker-filled execution. |
| `MT5 DEMO FORWARD` | Native MT5 implementation running in an MT5 demo terminal; export/import its actual terminal evidence. | It does not prove NT8 or Python implementation parity. |
| `NT8 SIM/DEMO FORWARD` | Native NT8 implementation running in the specified simulator/demo environment. | It does not prove MT5 behavior or broker live fills. |
| `BROKER RECORDED EXECUTION` | Actual trades/fills imported from a broker/prop account and attributed to a strategy where evidence supports it. | It does not prove a clean historical experiment or permit unmatched trades to be assigned by guess. |

For all lanes record feed timestamp, observation timestamp, lag, gaps, implementation/version/config, errors, restarts, sample count and costs. Python live-forward must clearly disclose the six-hour update cadence and resulting delay. For terminal forward evidence, identify actual fill semantics and whether the account was demo, simulation or live.

Where sufficient comparable observations exist, retain the forward sample floor of at least 100 completed trade outcomes and six weeks (whichever completes later). For `PYTHON LIVE-FORWARD`, assess at least 100 signal outcomes and six weeks where the system produces that sample; require non-negative expectancy under the frozen execution/cost model, and label all P&L `SIMULATED SIGNAL P&L`. PF and win-rate comparisons are descriptive only unless the signal model has an explicitly comparable fill definition. For MT5 demo and NT8 sim/demo lanes, use actual terminal fills from the demo/simulation environment: require non-negative expectancy, PF at least 0.7 × the comparable OOS PF, win rate within ±10 percentage points of comparable OOS and no strategy-logic changes. If a lane has no comparable OOS fill definition, report its metrics without manufacturing a PF gate. `BROKER RECORDED EXECUTION` is reconciled evidence; it is not automatically a clean research gate and requires reliable attribution and source completeness.

A strategy-logic change during forward testing creates a new version and starts a fresh forward sample for that version. An execution bug fix receives a new platform implementation version and must pass the applicable parity replay before its new forward evidence is treated as clean.

## 16. Trade attribution for uploaded account exports

The Python/analytics pipeline must attempt to attribute imported trades to a strategy using reliable fields: magic number, order/deal comment, strategy tag, symbol, account, terminal and time. A configured mapping is scoped to the relevant broker/server, account, terminal and strategy implementation/version; it must not silently apply to unrelated accounts.

AI may suggest likely matches from comments, magic values and known strategy metadata. It must not silently guess. When confidence is insufficient or identifiers conflict, place the trade in `UNMATCHED` and ask the user to map it. The user may map one or more magic numbers/comment patterns to a strategy from an explicit selector. Preserve the raw value, chosen mapping, actor/time and mapping revision so attribution can be reversed.

If an export contains several strategies, matching should occur at trade/order/deal level where the source supports it. Do not assign an entire file to one strategy merely because most rows match. Unattributed trades remain visible as unmatched and are excluded from strategy-specific analytics until resolved.

## 17. Keep EdgeOS grading and operating states separate

This SOP governs validation stages and the evidence produced by them. It does not define or replace every EdgeOS score or label.

Keep these concepts distinct:

1. **SOP validation result:** whether a specific strategy/version/config/feed passed a specific research or platform gate.
2. **Strategy ranking/showcase grade:** separate product logic; it may use selected validated metrics but does not rewrite SOP PASS/FAIL.
3. **FORM analytics:** separate rolling performance/health view. Its Historical/Live source and 100/200 window do not become validation gates.
4. **Prop/account fit and book allocation:** Stage 5b outputs based on a specific firm/account and book. It is not a universal strategy grade.
5. **Forward evidence status:** one label per lane in Stage 8.
6. **Operational monitoring state and exposure action:** owned by the future EdgeOS Operations specification, not this SOP.

A strategy can pass research and still rank poorly, be unsuitable for a particular prop package, show WATCH in live monitoring or be suspended operationally. Conversely, a high ranking, attractive historical metric or profitable account export does not create an SOP PASS.

For analytics continuity, preserve the existing FORM design: exactly two controls (Window 100/200, default 100; Source Historical/Live). Keep per-trade Sharpe distinct from daily annualized Sharpe and daily PF. FORM results are analytical and advisory, not a replacement for validation or the Operations policy.

## 18. Standardized performance report and showcase contract

This section standardizes the report payload and its presentation. It does not add pass/fail gates beyond the stages above. A displayed metric is not a verdict. Every result must retain its immutable Strategy/Implementation/Version/Config/Run identity, feed revision, exact date window, cost model, currency, capital basis, risk-unit basis and sample count.

### 18.1 Window and information boundaries

Use these exact labels:

- **Search / IS:** only the in-sample period available to optimization and selection, ending no later than 2021-12-31 under the current era split. The selected configuration's IS result and the complete trial ledger remain distinguishable.
- **OOS:** 2022-01-01 through 2025-12-31, tested once under Stage 4. Report in its own block; it is not Search data.
- **HOLDOUT:** 2026-01-01 through 2026-12-31, tested once under Stage 4b only after the year closes, the feed is finalized and Stage 4 passes.

A report window that crosses these boundaries is not a substitute for the fixed eras. In particular, a Search window extending into 2022 or later is not eligible for selection under this SOP. Historical reports whose dates/results were inspected for EdgeOS research discovery, selection, filtering, debugging or validation are labelled `CONSUMED — INFORMATIONAL ONLY`; they cannot be represented as a clean one-shot OOS/HOLDOUT result. A `RECON_PARITY` exercise solely reproducing an external demonstration is excluded and does not by itself consume an EdgeOS era; see §§1.5 and 3A. The 2026 HOLDOUT remains sealed as at 2026-12-17.

### 18.2 Cost layers and metric consistency

For each eligible report window, show the same frozen trade set at three clearly named cost layers:

1. **Before costs / Gross:** excludes spread, slippage, commission and other declared transaction costs.
2. **After costs / 1x:** applies the pinned base cost model.
3. **After 2x costs:** doubles each declared scalable cost component using the same cost-model rules.

Cost-layer recalculation must not silently change the trade list, signal timing or fills. If a cost assumption changes execution, order acceptance, stop/target behavior or trade membership, that is a separate run/configuration, not a simple cost sensitivity column. State any cost component that cannot validly be doubled.

### 18.3 Mandatory performance metrics

For each cost layer where computable, report:

- trade count, gross/net P&L, expectancy, profit factor and maximum drawdown;
- annualized daily Sharpe, with return sampling frequency and annualization factor stated;
- System Quality Number (SQN), computed from the per-trade `R_trade` series as `sqrt(N) × mean(R_trade) / sample_std(R_trade)`. Show N and the R-unit definition. SQN is descriptive, not a gate, and must be `N/A` where the R denominator is unavailable or the sample variance is undefined;
- average and median net trade P&L in account currency and points, plus average and median `R_trade` where the valid predeclared R unit exists;
- number and percentage of winning trades, with the denominator shown;
- average net winning trade divided by the absolute average net losing trade (`average win / average loss`), and the break-even trade win rate `abs(mean loss) / (mean win + abs(mean loss))`. Both use the same cost layer and completed-trade population. Mark unavailable when either winning or losing observations are absent;
- ROI and annualized return only when MODEL declares the capital denominator before the run. ROI is cumulative net P&L divided by the declared starting/reference capital, expressed as a percentage. **Simple annualized ROI** is ROI multiplied by `365.25 / elapsed calendar days`; label it as simple annualization, not CAGR. Where equity remains positive and there are no external cash flows, also report CAGR as `(ending equity / starting equity)^(365.25 / elapsed calendar days) - 1`. Where external capital flows exist, use a documented time-weighted return instead of treating cash flows as strategy profit. If no defensible capital denominator or equity path exists, report ROI/annualized return as `N/A`; do not infer capital from margin or notional exposure.

Trade count is based on the frozen executed/simulated trade population and should remain constant across simple cost layers. A cost model that alters execution requires a separate run. The same winners/losers and all derived hit rates must be recalculated independently at each layer because costs can change the sign of a trade.

### 18.4 Trade, day and month hit rates

Report three separate rates; do not call all of them `win rate` without a qualifier:

- **Trade hit rate:** positive net closed trades divided by all eligible closed trades.
- **Trading-day hit rate:** trading days with positive aggregate closed-trade net P&L divided by trading days with at least one closed trade. A day with trades but exactly zero net P&L remains in the denominator and is not a winning day. Days with no trades are excluded from this hit-rate denominator but remain in daily-return series where the relevant Sharpe calculation requires them.
- **Calendar-month hit rate:** calendar months with positive aggregate closed-trade net P&L divided by calendar months containing at least one closed trade. Flat active months remain in the denominator and are not winning months.

For each rate, show numerator, denominator and percentage. Calculate trade break-even win rate and average-win/average-loss ratio using §18.3. These are descriptive statistics, not additional acceptance gates. Low-sample groups follow §18.7.

### 18.5 Year-by-month net P&L matrix

The performance report must include a calendar matrix with years as rows and January–December as columns. Each populated cell contains signed net P&L after the selected cost layer, in the account currency, and the closed-trade count. The default view is After costs / 1x; provide separate Gross and 2x views rather than blending cost layers. Distinguish a genuine zero-P&L active month from a month with no trades. Mark incomplete first/last years and incomplete periods clearly. Use a restrained diverging scale: losses warm/orange-red, zero neutral dark grey, profits blue; do not imply that color intensity is a statistical confidence measure. The matrix is descriptive and is not a selection filter by itself.

Render Search/IS, OOS and HOLDOUT as separate matrices. Never create a single continuous matrix that visually implies the OOS or HOLDOUT years were part of Search. HOLDOUT cells remain hidden/sealed until Stage 4b is legitimately opened.

### 18.6 Search versus HOLDOUT comparison block

After the one-shot Stage 4b exam is complete, show a side-by-side **Search / IS versus HOLDOUT** table for the same frozen configuration. Keep OOS as its own separate Stage 4 result block; do not silently relabel OOS as Search. Each era column must show the three cost layers Gross / 1x / 2x. Include at minimum: trade count, net P&L, PF, annualized daily Sharpe, SQN, average net trade (currency and R where available), winning trades and trade hit rate, and maximum drawdown. Include ROI/annualized ROI only where the same predeclared capital denominator is meaningful for both windows.

The table is a post-exam descriptive comparison, not an additional test or a combined score. Do not sum Search and HOLDOUT profit, combine their trade samples, merge heatmaps, add HOLDOUT to Search leaderboards, or use HOLDOUT results to adjust parameters, filters, model rules, statistical selection or N_trials. Before HOLDOUT eligibility, show a sealed-state message and no HOLDOUT performance values. A table may compare completed eras side by side only after the one-shot exam; it never converts HOLDOUT into Search evidence.

### 18.7 Rule-based / heuristic proposal comparison

The Stage 3S paired comparison supports both grid-selected configurations and separately specified rule-based/heuristic proposals. Record each proposal in MODEL with its exact rules, source hash/version, date of definition and parameter values. Freeze both alternatives before the comparison. Use aligned IS daily net returns and the paired 20-trading-day block bootstrap with 1,000 replications from §8.1. Report the frozen metric, paired difference, 95% interval, bootstrap probability of superiority, candidate identities and trial counts.

A rule-based proposal added after viewing the selected grid result is a new trial and must be entered into cumulative `N_trials`; the relevant selection analysis must be rerun before OOS. No proposal comparison may inspect or use OOS/HOLDOUT performance to select the winner. A displayed example threshold such as 0.80 has no gate status unless it was explicitly declared in MODEL before results were seen. This comparison does not amend the DSR/PBO/SPA/HAC, Stage 2, Stage 3, Stage 6, OOS or HOLDOUT gates.

### 18.8 Required warnings and low-sample treatment

Reports and any website rendering of these reports must display the following states prominently and persistently where relevant:

- `CONSUMED — INFORMATIONAL ONLY`: for an era/configuration already used for EdgeOS research discovery, strategy-rule/parameter selection, filtering, strategy-behavior debugging or validation in a way that prevents clean one-shot status. Faithful external `RECON_PARITY` alone is excluded. The report may be displayed for historical understanding, but not presented as an untouched PASS.
- `POST-HOC FILTER / SPLIT = NEW TRIAL`: adding a filter, subgroup, split, rule or proposal after seeing the result creates another research trial. Add it to cumulative IS `N_trials` and repeat affected selection checks. If the inspected data were OOS/HOLDOUT, the applicable one-shot protection applies; the test cannot be reopened.
- `LOW SAMPLE — n < 30`: visibly grey/de-emphasize the affected bucket, show its sample count and confidence interval if computable, and exclude it from automated filter/proposal recommendations. This rule applies to hour, weekday, month and any other subgroup shown in the report; it does not suppress a separately valid whole-strategy result.
- `HOLDOUT ISOLATED`: display when HOLDOUT data are eligible or shown. State that HOLDOUT is never added to Search results, Search rankings, optimization, the IS trial universe or model selection.

If multiple filters or groups are inspected, state that apparent winners may occur by chance across many comparisons. Count the searches/trials; do not present the best-looking subgroup as a validated discovery merely because its displayed result is positive.

### 18.9 Presentation and implementation boundary

The immutable run manifest and RUNLOG remain the authoritative evidence. A screenshot, chart, heatmap, browser-rendered comparison table or showcase page is only a view of that evidence and cannot replace it. The separate `STRATEGY-SHOWCASE-REPORT-DESIGN-v1.md` defines the presentation layout and visual hierarchy. This SOP specifies the required data, labels, warnings and separation rules; it does not authorize website code, backend, database, authentication, API, Worker, data-pipeline or deployment changes.

## 19. Verdicts and recordkeeping

Stage verdicts:

- `PASS`: the specific gate passed for the exact immutable identity.
- `FAIL`: the specific gate failed; record the failed metric and evidence.
- `INSUFFICIENT`: sample or data do not support a verdict; record why.
- `LIMITED`: the applicable rules permit only a constrained/short-history conclusion; state the limit.
- `VOID`: invalid run or superseded evidence; point to the correction/new Run ID.
- `INFO`: informational evidence that is not a formal gate.
- `UNRESOLVED`: the comparison or evidence could not be completed; do not treat as PASS or FAIL.

Do not collapse all stages and lanes into a single “grade”. A Python research result, a platform parity result, a forward-lane result, a ranking score and an operational state each retain their own identity and vocabulary.

Every run gets a unique Run ID and a machine-readable immutable manifest. `RUNLOG-TEMPLATE.md` defines the concise append-only human index. The manifest contains the full identity, input hashes, settings, seed, metrics, warnings, verdict and artifact hashes. A run without a manifest or RUNLOG entry is not an accepted validation run.

A correction or retest creates a new row. Never rewrite prior verdicts. A downstream PASS is voided only when a changed input affects the assumptions it depends on; record the dependency and reason rather than voiding unrelated results.

## Appendix A — Fixed constants

| Constant | Value | Type |
|---|---:|---|
| IS / OOS / HOLDOUT | feed start–2021-12-31 / 2022–2025 / 2026 | Policy |
| Minimum IS for full / LIMITED / insufficient | 5 years / 2–under 5 years / under 2 years | Policy |
| Stage 2 | 300 trades; PF >1.3; expectancy >0 | Policy |
| Stage 3 grid | -30,-20,-10,0,+10,+20,+30% | Policy |
| Stage 3 neighborhood | retain >=60% expectancy; PF >=1.0; no sign flip | Policy |
| Stage 3S DSR / PBO / SPA / HAC t | DSR >=0.95; PBO <=0.05 where estimable; SPA p<0.05; HAC t>=3.0 | Policy |
| Stage 3S CSCV | 16 contiguous partitions of as-nearly-equal observation count; all 12,870 half/half assignments | Policy |
| Stage 3S neighbour / concentration | retain >=70% expectancy across ±20%; top 10 net positive trades <=25% of total net P&L | Policy |
| Paired candidate/proposal bootstrap | 1,000 paired resamples; 20 trading-day blocks; IS-only | Policy |
| Report cost layers | Gross / 1x base costs / 2x scalable costs | Reporting |
| Low-sample subgroup warning | n<30 greyed; no automated filter recommendations | Reporting |
| Search / OOS / HOLDOUT | separate windows and result blocks; no pooling | Policy |
| Cost stress | 1.5x spread, slippage and commission in Stage 3; 2.0x in Stage 4b | Policy |
| Stage 4 / 4b | >=100 trades; expectancy >0; PF >=max(1.0, 0.6 x IS PF); 4b also positive net P&L at 2x costs and Holdout/Search Sharpe >=0.50 | Policy |
| Monte Carlo paths / horizon | 5,000 block-bootstrap paths / 252 trading days of activity | Policy |
| Stage 5 methods | 5,000 block-bootstrap paths with 5/10/20-trade blocks; 500 outer samples (10-trade blocks); plus 10,000 trade-order permutations; separate diagnostics | Policy |
| Stage 5b book blocks | 5, 10, 20 calendar days; most conservative breach/drawdown reported | Policy |
| Stage 5b outer bootstrap | 500 joint calendar-day resamples; block 10 days; 90th percentile DD95 estimate | Policy |
| Outer bootstrap | 500 resamples; block 10; 90th percentile DD95 estimate | Policy |
| Seed | SHA-256 of frozen identity components + stage code, first 8 hex digits | Derived |
| Stage 6 minimum train | 3 years; 5 years if <40 trades/year | Policy |
| Stage 6 eligibility | >=100 trades; expectancy >0; PF >1.0 | Policy |
| Stage 6 gates | >=70% profitable folds; efficiency >=0.5; dispersion <=0.5; boundary <=40% | Policy |
| Stage 6 grid cap | 5,000; then top four Stage 3-range parameters | Policy |
| Stage 7/7P entry | >=95% within ±1 bar | Policy |
| Stage 7/7P exit | >=95% of matched entries within ±1 bar | Policy |
| Stage 7/7P P&L | >=95% within max(5% reference P&L, 0.05 R_loss) | Policy |
| Stage 7/7P trade count | difference <=3% | Policy |
| Stage 7/7P aggregate P&L | abs diff <= 3% × max(abs(platform aggregate), one platform R_loss in account currency) | Policy |
| Stage 7/7P equity | max aligned closed-equity deviation <=1 declared R unit | Policy |
| Stage 8 forward floor | >=100 trades and >=6 weeks, whichever later, where applicable | Policy |
| Dukascopy forward refresh | 6 hours | Product decision |
| Dukascopy stale flag | >12 hours during open market | Product decision |
| FORM | Window 100/200, default 100; Source Historical/Live | Product decision |

Any fixed account/firm risk threshold comes from the exact account or official rule set, not a generic percentage ladder in this appendix.

## Appendix B — Known boundaries and outstanding work

1. The previous prop-sizing engine used a first-60%/last-40% export split that could include 2026 in the Monte Carlo sample and did not conform to the OOS-only/IS `R_loss` rules. Existing sizing packs that used this method remain legacy/non-conformant until recalculated under the applicable current SOP version.
2. Earlier repo notes used “per micro” for NQ risk while parts of the sizing code used mini-contract economics. Verify and document the exact contract multiplier and raw export basis before using any legacy futures sizing result.
3. Some MT5 CFD histories begin in 2020 and therefore provide only two years of IS under the current era split; those results are `LIMITED` unless an approved historical source extends the same feed identity.
4. Stage 5 now contains a defined 10,000-permutation trade-order diagnostic alongside, not instead of, the 5,000-path dependence-preserving block bootstrap. Permutations measure sequence sensitivity only; the former ad hoc browser shuffle is superseded and must not be treated as a forecast or a replacement Monte Carlo method.
5. MT5 provider selection is not yet final. Benchmark IC Markets demo history and any specific MetaQuotes server against identical symbols and date windows. MetaTrader retrieves available history from the connected trade server; it does not guarantee one universal “MetaQuotes dataset”. Dukascopy is excluded from historical validation and reserved for Python live-forward use.
6. The exact data export and artifact schema for MT5 parity upload, temporary retention and deletion must be implemented separately from this methodology.
7. EdgeOS trade attribution requires reliable magic/comment capture. Unmatched trades must remain unmatched until mapped.
8. The future EdgeOS Operations specification must define terminal probe authority, automated exposure changes, suspension/flatten rules, repair/release workflow, permissions and audit. This SOP does not authorize those operations.
9. Stage 3X formalizes pre-OOS falsification and execution-realism evidence. It does not make tick/order-book data mandatory where they are unavailable; it requires the strongest available evidence tier and explicit limitations.

---

## Version history

### 2.4 addendum — 2026-12-18

- Added pre-OOS Stage 3X for causal/look-ahead audit and regime/period/concentration diagnosis.
- Formalized signal-versus-risk-overlay isolation, evidence-tiered execution realism and conditional matched-null/negative-control experiments.
- Clarified that randomization/noise tests require a defensible null, preserve dependence where relevant, disclose the complete test family and do not independently prove an edge.
- Added bounded, evidence-based perturbation guidance without duplicating Stage 3/3S parameter and selection gates.


### 2.3 — 2026-12-16

- Standardized the performance report: SQN, average/median R per trade, ROI and annualized returns, trade/day/month hit rates, break-even win rate and average-win/average-loss ratio. These are reporting metrics, not new gates.
- Added the year-by-month net-P&L matrix and the post-exam Search-versus-HOLDOUT comparison, with separate cost layers and strict era separation.
- Extended paired IS candidate comparison to separately defined rule-based/heuristic proposals; post-hoc proposals count as new trials.
- Required persistent CONSUMED, POST-HOC FILTER/NEW TRIAL, LOW SAMPLE and HOLDOUT ISOLATED report warnings.
- Added the dedicated showcase report presentation contract while keeping website implementation and deployment outside this SOP. Existing Stage 2/3/3S/4/4b/5/5b/6/7/8 gates and 2026 HOLDOUT closure requirement remain unchanged.

### 2.2 — 2026-12-16

- Added the mandatory Stage 3S statistical selection gate: DSR, PBO/CSCV, Hansen SPA, dependence-adjusted t-statistic, stricter neighbor stability, top-10 concentration and integrity prerequisites.
- Set the PBO gate at <=0.05 using the original Bailey et al. customary rejection threshold; PBO remains a selection-process measure, not a data/backtest correctness test.
- Added paired 20-trading-day block bootstrap comparison for candidate parameter sets (1,000 paired replications).
- Preserved the 100-trade OOS/HOLDOUT floor and all prior Stage 2/3/6/OOS gates; added 2x-cost and Holdout/Search Sharpe >=0.50 requirements to the one-shot HOLDOUT.
- Kept the 5,000-path block bootstrap and added 10,000 trade-order permutations as a separate sequence-sensitivity diagnostic.
- Expanded Stage 5 reporting: drawdown percentiles/limit breaches, streak and recovery, costs/break-even cost multiple, rolling 63/126-day metrics against a frozen baseline, MAE/MFE, duration, exit reasons and low-sample bucket confidence intervals.
- Clarified that rolling deviation is diagnostic only and grants no automatic operational action.

### 2.1 — 2026-12-16

- One governing validation SOP for local, remote and EdgeOS execution; no separate on-site/off-site validation standards.
- Research begins in Python; platform ports are separate implementations and use data-aware parity.
- Replaced ambiguous dataset-state wording with RAW/STANDARDIZED/READY/LIMITED/BLOCKED states.
- Reworked Stage 5/5b around actual strategy-native risk, dynamic sizing and deterministic constrained book allocation; removed generic live-risk ladder and blanket minimum-lot rejection.
- Allowed clearly labelled legacy/recorded risk evidence to inform book sizing without upgrading consumed research history into a clean validation verdict.
- Defined owner datasets as intended research sources; Dukascopy restricted to Python live-forward, not historical validation.
- Added same-data and different-feed platform parity, MT5 tester export versioning/temporary retention, and trade attribution.
- Removed site deployment/terminal operations from the validation scope; separated all EdgeOS grading systems and operational states.
