# RUNLOG-TEMPLATE — Append-only validation run index

If a run is not in this log, it did not happen. Every run gets one row, one manifest and one verdict. Append only — never edit or delete a row, even when you wish you could. A retest is a new row with a new Run ID, and a correction points back at the row it fixes.

**Aligned to:** VALIDATION-SOP v2.4  
**Location:** private validation storage, for example `reports/validation/RUNLOG.md`. The same format applies on the owner's PC and in EdgeOS.

One row per run. Never edit or delete an old row. A retest or corrected export receives a new Run ID. A correction uses `VOID` and points to the exact prior Run ID. Each row links to an immutable machine-readable run manifest containing the full identity and detailed evidence.

## 1. Compact row format

```text
run_id | timestamp_utc | strategy_id | implementation_id | version_id | config_id | stage | era/window | feed_revision | data_relation | runtime/platform | seed | N_trials | verdict | manifest_sha256 | artifact_ref
```

| Field | Meaning |
|---|---|
| `run_id` | Unique immutable run identifier. |
| `timestamp_utc` | Run creation/completion timestamp in UTC. |
| `strategy_id` | Parent research idea; never inferred from a folder name if identity is ambiguous. |
| `implementation_id` | Python reference, MT5 implementation, NT8 implementation or another named target. |
| `version_id` | Frozen implementation/version being tested. |
| `config_id` | Exact preset/config and hash. |
| `stage` | `RECON_PARITY`, `00_SPEC`, `00D_DATA`, `01_FREEZE`, `02_IS`, `03_ROBUST`, `03_STAT`, `03X_FALSIFY`, `06_WF`, `04_OOS`, `04B_HOLDOUT`, `05_RISK`, `05B_BOOK`, `07_PARITY`, `08_PYTHON_FORWARD`, `08_MT5_FORWARD`, `08_NT8_FORWARD`, `08_BROKER_RECORD`, `REVAL`, `ROLL`, `ATTRIBUTION`. |
| `era/window` | `IS`, `OOS`, `HOLDOUT`, `FOLD:<id>`, `LIVE:<from..to>` or `—`. Include exact dates in manifest. |
| `feed_revision` | One feed ID and exact revision/hash for a single-feed run. A book run references each sleeve feed in its manifest; do not write a fake `mixed` feed. |
| `data_relation` | `SAME-DATA`, `DIFFERENT-FEED-SAME-INSTRUMENT`, `DIFFERENT-INSTRUMENT`, `DATA-COMPARISON`, `DATA-CHECK-PENDING` or `N/A`. A different provider for the same instrument is not the same as a different underlying instrument/proxy. |
| `runtime/platform` | Python runtime/engine version, MT5 terminal/tester build, NT8 build or other named environment. |
| `seed` | Deterministically derived seed, or `—` for non-random work. The derivation inputs live in the manifest. |
| `N_trials` | Cumulative unique EdgeOS IS configurations evaluated in the Strategy lineage; required on relevant optimization/WF/statistical-selection records. Reconstruction-only `RECON_PARITY` runs do not increment it. |
| `verdict` | `PASS`, `FAIL`, `VOID`, `INSUFFICIENT`, `LIMITED`, `INFO` or `UNRESOLVED`. |
| `manifest_sha256` | SHA-256 of the immutable run manifest. |
| `artifact_ref` | Private path/ID to the reports, tester export or summary. Temporary raw exports follow the Stage 7 retention rule. |

`05B_BOOK`: attach the [contract spec checklist](BOOK-CONTRACT-SPEC-CHECKLIST.md) evidence and sizing revision for each planned execution instrument on each firm/product/stage, server and target account. Missing, stale or mismatched evidence is not a `PASS`.

## 2. Manifest requirements

The manifest must contain, at minimum:

- Strategy ID, Implementation ID, Version ID, Config ID and Run ID;
- source commit/hash, MODEL version/hash and SOP version;
- exact preset/set hash or shipped-default identity;
- feed ID, data revision, source hash, transformation version, manifest, coverage and clock/session mapping;
- instrument and execution-contract mapping, tick size, point value, multiplier, fees and currency conversion;
- cost-model hash and fill assumptions;
- engine/runtime/platform/tester build, settings and dependency lock where applicable;
- era/window, start/end timestamps and trading-day boundary;
- risk evidence class (`CLEAN-OOS`, `LEGACY-RISK-EVIDENCE`, `RECORDED-EXECUTION` or `LIMITED`) where Stage 5/5B uses empirical risk;
- for Stage 5B: account/firm rule revision, every sleeve Run ID, contract economics, permitted allocation overlays, allocation grid, solver version and ordered objective/tie-break outcome;
- sample counts, trade IDs/match counts and any excluded boundary records;
- deterministic seed and exact derivation inputs;
- parameters/grid and cumulative N_trials, including the trial ledger or auditable reference;
- Stage 3X adversarial falsification evidence: causal-input/availability register; source/code audit and timestamp tests; baseline/overlay identity and trade-membership reconciliation; execution evidence tier and quote-side/gap/latency assumptions; matched-null/control definitions and results, dependence design, replications/seeds and complete test family; regime/period/concentration diagnostics; perturbation distributions and rationale; per-test verdicts and artifact hashes;
- Stage 3S statistical gate evidence: DSR probability and inputs; PBO value, CSCV partition count and exact candidate universe; Hansen SPA benchmark, implementation/resampling settings and p-value; HAC method/lag/t-statistic; neighbor-retention and top-10 concentration calculations; integrity/leakage review;
- paired candidate/proposal comparison settings, candidate types (grid/rule-based/heuristic), frozen definitions/hashes, paired 20-trading-day block indices/seed, 1,000 replications, predeclared metric/direction/threshold, difference, 95% interval and probability of superiority where Stage 3S comparison is run;
- Stage 4b 2x-cost results and Holdout/Search Sharpe basis/value;
- Stage 5 block-bootstrap and permutation settings separately, including 5,000 bootstrap paths, 10,000 trade-order permutations, distinct seeds, trade-order-only flag, DD percentiles, verified cumulative-DD limits for permutations, daily-loss limits only for day-preserving bootstrap paths, streak/recovery outputs and limitations;
- standardized report metrics for each eligible window/cost layer: trade count, gross/net P&L, PF, expectancy, annualized daily Sharpe, SQN and its R series/basis, average/median trade P&L in currency/points/R, trade/day/month hit-rate numerators and denominators, average win/loss ratio, break-even win rate, capital denominator, ROI, simple annualized ROI and CAGR/TWR where valid;
- year-by-month net-P&L matrix artifact/hash, currency, selected cost layer, cell trade counts, zero/no-trade/incomplete-period flags;
- post-exam Search-versus-HOLDOUT comparison artifact/hash with Search/IS and HOLDOUT kept separate, OOS separate, and Gross/1x/2x columns;
- Stage 5 diagnostic outputs: mean/median, gross/1x/2x cost results, break-even cost multiple, rolling 63/126-day Sharpe and daily-return standard deviation (absolute and baseline ratio), frozen full-OOS baseline reference, MAE/MFE source/precision, duration/exit-reason metrics, and hour/weekday/month 95% block-bootstrap CIs for mean net expectancy (5/10/20-trade blocks; conservative interval) and bucket counts;
- visible report-warning states: `CONSUMED — INFORMATIONAL ONLY`, `POST-HOC FILTER / SPLIT = NEW TRIAL`, `LOW SAMPLE — n < 30` and `HOLDOUT ISOLATED`, with evidence and trigger reason;
- all reported metrics with units, currency, R basis and sample size;
- warnings, gaps, mismatches and limitations;
- verdict, reason, artifact hashes and superseded/corrected Run IDs;
- actor/source and completion timestamp.

A screenshot or platform report alone is not the full identity manifest.

## 3. Illustrative rows

```text
RUN-0001 | 2026-12-16T09:00:00Z | STRAT-A | PYTHON-REF | V1 | CFG-A | 02_IS | IS:2012..2021 | NQ-CME-1M@r3 | SAME-DATA | Python:3.x | — | — | PASS | <manifest-sha> | reports/validation/STRAT-A/RUN-0001/
RUN-0002 | 2026-12-16T10:00:00Z | STRAT-A | NT8-PORT | V1 | CFG-A | 07_PARITY | LIVE:sample-window | NQ-CME-1M@r3 | SAME-DATA | NT8:<build> | — | — | PASS | <manifest-sha> | reports/parity/STRAT-A/RUN-0002/
RUN-0003 | 2026-12-16T11:00:00Z | STRAT-B | MT5-PORT | V2 | CFG-B | 07_PARITY | LIVE:sample-window | IC-XAUUSD-M1@r1 | DIFFERENT-FEED-SAME-INSTRUMENT | MT5:<build> | — | — | UNRESOLVED | <manifest-sha> | reports/parity/STRAT-B/RUN-0003/
RUN-0004 | 2026-12-16T12:00:00Z | STRAT-B | MT5-PORT | V3 | CFG-B | 07_PARITY | LIVE:sample-window | IC-XAUUSD-M1@r1 | SAME-DATA | MT5:<build> | — | — | PASS | <manifest-sha> | reports/parity/STRAT-B/RUN-0004/
RUN-0005 | 2026-12-16T13:00:00Z | STRAT-A | PYTHON-REF | V1 | CFG-A | 05B_BOOK | — | per-sleeve refs in manifest | N/A | Python:3.x | <seed> | — | INFO | <manifest-sha> | reports/books/BOOK-01/RUN-0005/
```

Examples are formatting illustrations only. They are not real test results.

## 3A. Reconstruction parity records

Use stage `RECON_PARITY` for an externally demonstrated system recreated only to compare the author's demonstrated behavior. Include source/video ID and hash, timecodes, author configuration, exact reconstruction implementation/config/data/cost identities, comparison targets, predeclared tolerances, mismatch classifications, missing evidence and frozen candidate hash. Mark the record `INFO`, `PASS`, `FAIL` or `UNRESOLVED` for parity only; never use a parity verdict as a research-validation verdict.

A `RECON_PARITY` record does not increment `N_trials` and does not mark an EdgeOS era consumed by itself. Any rule/parameter exploration, selection, filtering or strategy-behavior debugging outside faithful reproduction must be separately recorded as an EdgeOS IS trial and counted. If the same era/config was independently exposed to EdgeOS research/selection/validation, record its consumed status and reason separately.

## 4. Rules

1. Append-only. A rerun creates a new row and Run ID.
2. PASS applies only to its exact immutable identity. Do not copy PASS to another feed, version, platform or config.
3. A code/config/data/cost/platform change creates a new identity and reruns affected stages. The manifest records exactly which prior evidence is superseded or remains valid.
4. HOLDOUT is opened once per eligible config. A second performance read is `VOID` or `FAIL` according to whether it was invalid or genuinely re-run; either way, the holdout is consumed and cannot produce a fresh PASS.
5. OOS/HOLDOUT must never appear in optimization, robustness sweeps, Stage 3S statistical selection, paired candidate comparisons or walk-forward training. A leak is recorded, the affected run is `VOID`, and the era/config is marked consumed. Reconstruction-only `RECON_PARITY` is not such a selection activity; see §3A and SOP §1.5/§3A. A genuine research use remains subject to the ordinary one-shot rules.
6. Stage 3S must record the complete eligible IS trial universe and every gate; `NOT APPLICABLE` for PBO requires evidence that no multi-configuration selection process existed. Missing evidence is not PASS.
7. Stage 4 count-only `INSUFFICIENT` records trade count only; do not expose performance columns before the minimum sample is met.
8. A tester mode other than 1-minute OHLC is `VOID` for gates under this SOP.
9. A seed not matching the deterministic derivation is `VOID`.
10. Platform parity records `SAME-DATA` only when the exact feed revision and relevant transformations are proven identical. A different provider for the same instrument is `DIFFERENT-FEED-SAME-INSTRUMENT`; compare bars and replay the Python reference on the exported platform bars where possible. A different instrument or proxy is `DIFFERENT-INSTRUMENT` and needs its own Python target-instrument reference before platform parity. Do not score different instruments as exact parity.
11. Each MT5/NT8 export and retest is a separate versioned record. Keep earlier attempts while the parity case is open. On case closure, delete temporary raw export files and record the deletion event; preserve hashes and a non-sensitive summary.
12. Book runs reference each sleeve's own Run ID and feed revision. Never combine them into a fictional single-feed identity.
13. Broker-export trades that cannot be attributed reliably remain `UNMATCHED`; an AI suggestion is not a confirmed mapping.
14. Stage 5B allocation changes do not rewrite strategy research verdicts. FORM, ranking/showcase, prop-fit and operational monitoring states remain separately identified.
15. `INFO` is not PASS. `UNRESOLVED` is not PASS. `LIMITED` is not equivalent to full validation.
16. Credentials, passwords, API keys, 2FA values and private keys never appear in the RUNLOG, manifest or artifacts.
17. Search/IS, OOS and HOLDOUT are separate windows. Never pool them in reports, matrices, rankings, trial counts or selection. The Search-versus-HOLDOUT comparison is generated only after the eligible one-shot Stage 4b read.
18. Every report metric records its basis. `R_trade`/SQN are unavailable when no valid predeclared R unit exists; ROI is unavailable without the declared capital denominator.
19. A post-hoc filter, split or proposal adds a new IS trial and updates N_trials; OOS/HOLDOUT one-shot protection is never reset by a new report view.
## 5. Temporary parity-export retention

| Case state | Raw export handling |
|---|---|
| Parity open / repair in progress | Retain restricted temporary exports and version history for comparison. |
| `PARITY-PASS` | Delete temporary raw exports after the final summary/manifest is committed. |
| `PARITY-FAIL` / implementation rejected | Delete temporary raw exports after the final summary/manifest is committed. |
| `PARITY-UNRESOLVED` | Delete temporary raw exports after the case is formally closed as not achievable. |

The permanent audit record contains export hashes, dates, version/run IDs, summary metrics, discrepancy classifications and deletion timestamp. It does not retain full statements or credentials.
