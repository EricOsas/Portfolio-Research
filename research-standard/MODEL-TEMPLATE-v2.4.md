# MODEL-TEMPLATE — Strategy research specification

Think of this file as the strategy's contract. Fill it before you test anything, keep it honest, and never change it and the code in the same change set. If a field does not apply, write `n/a` and the reason — an empty box is not an answer.

**Aligned to:** VALIDATION-SOP v2.4  
**Purpose:** Define the strategy before Stage 0 passes. Python is the first/reference research implementation. MT5, NT8 or another execution platform is recorded later as a separate implementation.

Fill from the strategy's actual specification and code. Do not invent missing rules. Use `n/a` with a reason where a section does not apply. Exact signal rules, sizing logic and tunables must agree with the frozen implementation. Do not edit this MODEL and strategy code in the same change set.

This file can contain proprietary strategy rules. Store it only in private storage. A blank template or explicitly shareable preset is not permission to publish a completed MODEL or source code.

---

## Header and identity

| Field | Value |
|---|---|
| Strategy ID / name | |
| Parent idea / hypothesis | |
| Initial reference implementation | Python |
| Python source location / commit / hash | |
| Implementation ID | Python research implementation ID |
| Version ID | Frozen signal/exit/sizing version |
| Config ID | Preset/default and configuration hash |
| SOP version | 2.4 |
| Cumulative IS N_trials (unique configs across Strategy lineage) | |
| Stage 3S statistical gate status | pending / pass / fail / insufficient / limited / n/a with reason |
| Research status | research / testing / research result pending / research pass / research fail / limited |
| Intended execution platforms | none yet / MT5 / NT8 / other (name each separately) |
| Refit mode | fixed / refit (default fixed) |
| Intended market | futures / CFD / FX / other |
| Signal instrument | e.g. NQ data, GC data, IC Markets USTEC CFD |
| Data feed ID and revision | |
| Data status | RAW / STANDARDIZED / READY / LIMITED / BLOCKED |
| IS / OOS / HOLDOUT status | untouched / consumed / unavailable, with reason |
| Last completed stage | |
| Last run ID | |

## 1. Hypothesis and falsification

**Hypothesis:** What inefficiency is exploited, and why should it persist?

**Expected market conditions:** When should the strategy work?

**Failure conditions:** What market conditions or execution events should cause it to fail?

**Falsification rule:** What measurable result would disprove the hypothesis?

**Known limitations:** State what the strategy cannot prove or trade safely.

## 2. Instrument, data and clocks

| Item | Exact value |
|---|---|
| Signal instrument(s) | |
| Data provider/server | |
| Feed ID / revision / hash | |
| Data resolution | |
| Signal bar construction | |
| Source timezone | |
| UTC conversion and DST rule | |
| Native strategy clock | |
| Display clock | |
| Trading session(s) | |
| Trading-day boundary | |
| Holidays / special sessions | |
| Futures contract/continuous series rule | |
| CFD/broker symbol mapping | |
| Data gaps or limitations | |

Use one declared feed per historical run. Do not substitute a CFD proxy for a futures signal series. For futures strategies, identify the signal-data series separately from the later execution contract.

## 3. Exact entry and signal rules

| Component | Exact rule, including operators and clock |
|---|---|
| Signal formation | |
| Signal timing | |
| Entry condition | |
| Entry order type | |
| Entry price basis | |
| Direction rules | |
| Re-entry / retry | |
| Maximum attempts | |
| Simultaneous-position rules | |
| Missed-signal behavior | |

No examples or approximate prose in the final rules. State precise conditions. If code and MODEL disagree, stop before formal testing.

## 4. Exit rules

| Component | Exact rule |
|---|---|
| Initial stop | distance, formula or intentional none |
| Target | distance, formula or none |
| Trailing/BE | |
| Time exit | |
| Session/holiday exit | |
| News exit/block | |
| Signal reversal | |
| Same-bar stop/target tie-break | |
| Partial close / scale out | |
| Unusual gap behavior | |

State what 1-minute OHLC can and cannot resolve. Use the conservative stop-first assumption for an unresolved same-bar stop/target collision in risk gates.

## 5. Native position-sizing and risk model

Do not force every strategy into stop-based percentage risk. State the method actually used by the system.

| Item | Exact value/formula |
|---|---|
| Sizing type | fixed lots/contracts / fixed dollars / fixed balance / balance % / stop-distance / range-based / volatility-based / variable / other |
| Reference balance | |
| Compounding | yes/no; exact rule |
| Risk budget basis | |
| Lot/contract formula | |
| Stop-distance or range input | |
| Minimum/maximum size | |
| Rounding / legal increment | |
| What happens below minimum size | skip / round under budget / other |
| What happens above maximum size | |
| Currency conversion | |
| Costs included in sizing | |
| No-stop design | intentional? explain; otherwise n/a |
| Permitted book-allocation overlay | none / fixed multiplier range and step / legal-size grid (must be explicit) |
| May Stage 5b scale native size? | yes/no; explain what relationship must be preserved |

### 5.1 Risk measures

| Measure | Definition for this strategy |
|---|---|
| `R_loss` | Per-unit losing net P&L normalization, if meaningful; state unit and calculation |
| `R_plan` | Planned initial stop risk including costs, only if a protective stop exists |
| `R_trade` denominator | Predeclared native planned cash risk or reference risk unit at each trade entry; formula and source |
| Reference risk unit | Exact unit, currency, sizing rule and eligibility for R normalization/SQN |
| Largest historical loss | value, currency, size and sample window |
| Historical loss beyond nominal budget | frequency, magnitude and sample window |
| Maximum drawdown basis | closed equity / other, exact definition |
| Intratrade MAE/MFE available | yes/no/source |
| No-stop risk method | actual historical losses, tails, loss streaks, drawdown and available MAE |
| Risk evidence class | clean OOS / legacy-consumed history / recorded execution / limited (state source and dates) |

An intentional no-stop strategy records `R_plan = N/A — intentional no protective stop`. Do not classify it as defective or automatically unplaceable. `R_loss` is a reporting normalizer, not a substitute for the declared sizing method. `R_trade` may use a different, explicitly declared native reference unit only where it is defined before the run and tied to actual sizing. Do not invent a stop-risk denominator. If no valid R unit exists, currency/points metrics remain available while average/median R and SQN-on-R are `N/A` with a reason.

## 6. Execution assumptions and guards

For the Python reference implementation, document signal calculation, price basis, cost model and any simulated order assumptions. For later platform implementations, add a separate platform-specific implementation record rather than silently changing this Python specification.

| Item | Exact behavior |
|---|---|
| Order assumptions | |
| Spread / bid-ask basis | |
| Commission | |
| Slippage | |
| Swap/funding/exchange fees | |
| Missing bars / feed gaps | |
| Session discontinuity | |
| Restart/recovery | |
| Duplicate signal protection | |
| Position ownership key | |
| Risk guard behavior | |
| Other execution constraints | |

## 7. Intentional properties and forbidden behavior

| Property | Intentional? | Rationale | How it is measured/reported |
|---|---|---|---|
| Example: no protective stop | yes/no | | |
| Example: variable position size | yes/no | | |
| Example: wide stop / large nominal loss | yes/no | | |

**Forbidden behavior:** list anything the implementation must never do, including fabricated bars, retroactive entries, unowned-position adoption or unapproved strategy changes.

## 8. Parameters and tunables

Only listed parameters may be swept or refit.

| Group | Parameter | Type (signal/sizing/execution) | Default | Allowed values/range | Step | Stage 3 range | Paired with |
|---|---|---|---|---|---|---|---|
| | | | | | | | |

Walk-forward method: anchored / rolling N years (only if justified).  
Production refit schedule, if any:  
Parameters excluded from optimization and why:


### 8.1 Adversarial falsification plan (complete before Stage 3X)

| Test family | Applicable? | Predeclared method/null | Matching or dependence controls | Metric and expected direction | Replications/seed | Evidence source |
|---|---|---|---|---|---|---|
| Causal timing / look-ahead audit | mandatory | | | | | |
| Signal versus risk-overlay isolation | if overlay proposed | | | | | |
| Execution realism / quote-side fills | mandatory assumption audit | | | | | |
| Random-entry / matched null | if meaningful | | | | | |
| Feature/signal permutation or circular shift | if meaningful | | | | | |
| Signal inversion | if meaningful | | | | | |
| Feature/filter ablation | if meaningful | | | | | |
| Regime / exceptional-period concentration | mandatory | | | | | |
| Measurement/data/parameter perturbation | if material uncertainty exists | | | | | |

**Causal-input register:** for every decision input, state source timestamp, availability timestamp, calculation window, lag, bar-close rule and earliest legal use. Include dynamic stops, ATR/volatility sizing, regime features and quote/order-book inputs.

**Execution evidence tier:** actual reconciled fills / timestamped bid-ask quote replay / tick replay / bar approximation. State missing evidence, order-side pricing, gap/stop treatment, latency model and unverified assumptions.

**Risk-overlay isolation:** baseline signal/entry/exit hashes; overlay hash; trade-membership comparison; size/stop differences; confirmation that the overlay does not silently alter signal logic. If trade membership changes, classify as a new strategy/configuration.

**Regime plan:** objective regime variables, timestamp availability, period buckets, concentration metrics and predeclared treatment of exceptional periods. Any post-hoc filter is a new IS trial.

**Null-test safeguards:** explain why the null is valid, what dependence is preserved, how candidates are matched, the complete test family and multiple-testing treatment. A randomization result is diagnostic unless a gate is declared before testing.

## 9. Python research record

| Stage | Run ID | Date | Feed revision | Era/window | Config ID | Verdict | Artifact/manifest |
|---|---|---|---|---|---|---|---|
| RECON_PARITY (if applicable; engineering only) | | | | | | | |
| 0D data readiness | | | | | | | |
| 2 IS | | | | | | | |
| 3 robustness | | | | | | | |
| 3S statistical selection | | | | | | | |
| 6 walk-forward | | | | | | | |
| 4 OOS | | | | | | | |
| 4b HOLDOUT | | | | | | | |
| 5 risk profile | | | | | | | |

HOLDOUT remains untouched until Stage 4 passes and the calendar year has closed. Consumed eras must be labelled `CONSUMED — INFO only`. A faithful external reconstruction-parity run is logged separately as `RECON_PARITY`, does not increment EdgeOS `N_trials` and does not by itself consume IS/OOS/HOLDOUT. Any strategy-rule/parameter exploration outside reproduction is a counted EdgeOS IS trial.

## 10. Platform port register

Each platform is a separate implementation. Do not overwrite the Python reference record. State whether it preserves the same instrument/feed, changes provider for the same instrument, or adapts the strategy to a different instrument/proxy. Different instruments require their own Python target-instrument reference before exact platform parity can be claimed.

| Field | Python reference | MT5 implementation | NT8 implementation | Other |
|---|---|---|---|---|
| Implementation ID | | | | |
| Version/source hash | | | | |
| Execution symbol/contract | | | | |
| Data feed/revision | | | | |
| Instrument relationship to Python | reference | same instrument / different instrument or proxy | same instrument / different instrument or proxy | |
| Data relationship to Python | reference feed | exact same revision / different provider same instrument / pending | exact same revision / different provider same instrument / pending | |
| Platform/tester build | | | | |
| Cost/fill assumptions | | | | |
| Parity status | reference | not started / pending / pass / fail / unresolved | not started / pending / pass / fail / unresolved | |
| Latest parity Run ID | | | | |

### 10.1 MT5 tester export chain

| Version | Run ID | Broker/server | Symbol | Date window | Tester settings | Export hash | Parity verdict | Supersedes |
|---|---|---|---|---|---|---|---|---|
| | | | | | | | | |

Each fix/retest is a new version/run. Earlier evidence remains available while the parity case is open. Temporary raw exports are deleted when the case closes; retain a minimal hash/summary/deletion audit record.

## 11. Forward evidence by lane

| Lane | Runtime/account | Feed | Start date | Last observation | Sample count | Status | Latest Run ID |
|---|---|---|---|---|---:|---|---|
| PYTHON LIVE-FORWARD | | | | | | | |
| MT5 DEMO FORWARD | | | | | | | |
| NT8 SIM/DEMO FORWARD | | | | | | | |
| BROKER RECORDED EXECUTION | | | | | | | |

Keep each lane independent. Python live-forward is not broker-filled performance. MT5 evidence does not prove NT8. Broker records must be attributed, not guessed.

## 12. Trade attribution rules

| Source/account/terminal | Magic number | Comment rule | Strategy/Implementation ID | Effective date | Mapping version |
|---|---|---|---|---|---|
| | | | | | |

Uncertain trades remain `UNMATCHED`. AI may suggest mappings; user confirmation is required when confidence or source identifiers are insufficient.

## 13. Historical performance and risk summary

| Era | Exact window | Trades | Gross P&L | Net P&L 1x | Net P&L 2x | PF 1x | Annualized daily Sharpe | SQN | Avg/median trade ($ / points / R) | Trade/day/month hit rates | ROI / annualized ROI | Max DD | Status / consumed state |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|---|---:|---|
| Search / IS | | | | | | | | | | | | | |
| OOS | | | | | | | | | | | | | |
| HOLDOUT | SEALED until eligible | | | | | | | | | | | | untouched / unavailable |

Always state currency, sample size, risk unit, actual sizing and whether values are simulated or recorded. N_trials is cumulative across every distinct IS configuration evaluated in the Strategy lineage, including manual/AI variants, failed/discarded configurations, optimizer candidates and walk-forward grid points; count each unique config once and keep an auditable trial ledger.

## 13A. External reconstruction / VideoMind evidence (complete when applicable)

| Field | Record |
|---|---|
| Reconstruction source ID / URL / file hash | |
| Source title / author / publication date | |
| Video timecodes inspected | |
| Author's stated instrument / timeframe / session / timezone | |
| Author's stated feed / date range / costs / sizing / execution assumptions | |
| Visible rules and settings evidence | |
| Transcript-only claims | |
| Inferred / conflicting / unknown rules | |
| Displayed analytics and exact comparison targets | |
| Author validation method | AUTHOR-DEMONSTRATED / NOT SHOWN / CONFLICTING |
| Reconstructed implementation/version/config hashes | |
| Parity data feed/revision/hash and deviations from author environment | |
| Predeclared parity tolerances and units | |
| Parity verdict and unresolved differences | |
| Frozen reconstruction candidate hash/date | |

**Research-era eligibility declaration:** Historical data and results used solely for this reconstruction-parity lane are not EdgeOS research exposure and do not by themselves consume IS/OOS/HOLDOUT or increment `N_trials`. Declare whether any separate EdgeOS research, rule/parameter selection, filtering, strategy-behavior debugging or validation touched the same period/configuration. If yes, identify the affected era/config and consumption reason. After the reconstruction is frozen, all EdgeOS validation stages run independently under SOP v2.4.

## 14. Change history

| Date | Implementation/version | Config | Change class | Summary | Stages to rerun | Run ID |
|---|---|---|---|---|---|---|
| | | | | | | |

## 15. Statistical selection and robustness evidence

Complete this section from IS-only evidence before Stage 4. Do not populate it using OOS or HOLDOUT results. Link each result to its immutable Run ID, manifest and artifact.

| Check | Required threshold / method | Observed value | Sample / candidate universe | Run ID / artifact | Verdict / limitation |
|---|---|---|---|---|---|
| DSR probability | >=0.95; daily net returns; non-normality and cumulative N_trials adjustment | | | | |
| PBO | <=0.05; CSCV, 16 contiguous partitions of as-nearly-equal observation count; all 12,870 half/half assignments; list trial count and aligned universe | | | | |
| Hansen SPA | p<0.05; zero-net-return benchmark unless predeclared otherwise | | | | |
| Dependence-adjusted t | >=3.0; Newey-West HAC, Bartlett weights, lag=floor(4 x (T/100)^(2/9)) | | | | |
| Neighbor expectancy retention | >=70% across ±20%; PF >=1.0; no sign flip | | | | |
| Top-10 concentration | Sum of up to 10 largest positive net trades / total net P&L <=25% | | | | |
| Look-ahead/data leakage review | No proven leakage; data lineage and timestamps verified | | | | |
| Cost/execution assumptions | Verified and frozen; Stage 3 1.5x cost stress remains positive | | | | |

PBO status is `NOT APPLICABLE` only when no multi-configuration selection process exists; explain and evidence why. Missing trial coverage or insufficient aligned observations is `INSUFFICIENT`, not PASS. PBO diagnoses selection reliability; it does not prove data or backtest correctness.

### 15.1 Candidate and rule-based proposal comparison

| Candidate A | Candidate B | Type (grid / rule-based / heuristic) | Frozen definition/version/hash | Metric/direction/threshold set before test | Paired 20-trading-day bootstrap (1,000 reps) | Difference / 95% interval / probability of superiority | N_trials / Run ID |
|---|---|---|---|---|---|---|---|
| | | | | | | | |

Use common aligned IS daily returns and resample identical blocks for both candidates. Any proposal created after viewing a result is a new IS trial and increments cumulative N_trials. OOS/HOLDOUT cannot participate. This comparison does not replace Stage 6 or the one-shot OOS exam. A probability threshold has no gate status unless declared in this MODEL before results are seen.

### 15.2 Risk and diagnostic reporting requirements

| Output | Required record |
|---|---|
| Stage 5 block bootstrap | 5,000 paths; trade blocks 5/10/20; 500 outer samples; block 10; DD95* |
| Trade-order permutations | 10,000 permutations; fixed-size systems reorder realized net P&L; path-dependent sizing replays normalized outcomes through frozen native sizing; cumulative drawdown limits only; sequence-sensitivity label |
| Drawdown / breach | DD percentiles 1/5/10/25/50/75/90/95/99; permutation probabilities only for verified cumulative account/firm drawdown limits; daily-loss breach probabilities only from day-preserving bootstrap paths |
| Streak / recovery | Losing-streak distribution; trades to trough/recovery on shuffled paths; historical/bootstrap calendar days to trough/recovery; top-10 drawdown recovery |
| P&L / costs | Mean and median; gross, 1x and 2x costs; break-even cost multiple at PF=1 |
| Rolling metrics | 63/126 trading-day Sharpe and rolling daily-net-return standard deviation versus frozen full-OOS baseline (absolute value and ratio); baseline Run ID/hash |
| Trade path | MAE/MFE and MFE capture with bar/time source and precision limitations |
| Duration / exit | Net result versus trade duration; exit-reason P&L |
| Time buckets | Hour, weekday and month 95% block-bootstrap CIs for mean net expectancy (5/10/20-trade blocks; most conservative interval) and counts; n<30 greyed/de-emphasized and excluded from automatic filter suggestions |

Use the declared native strategy sizing and account currency. One-minute OHLC may only approximate intrabar MAE/MFE; state this limitation. Rolling deviation is a diagnostic relative to the frozen baseline, not an automatic strategy or exposure action.


### 15.3 Standardized performance report basis

Complete before Stage 1 freeze. These are reporting definitions, not additional pass/fail gates.

| Field | Declared basis |
|---|---|
| Report windows | Search/IS ends no later than 2021-12-31; OOS 2022-2025; HOLDOUT 2026, one-shot after year-end only |
| Cost layers | Gross / base 1x costs / 2x scalable costs; exact cost model and components |
| Capital denominator | Starting/reference capital used for ROI; state why it is appropriate for this strategy/account |
| Annualized return convention | Simple annualized ROI; CAGR where valid; TWR where external flows exist |
| Trade hit-rate population | Closed trades; net after the selected cost layer |
| Day hit-rate population | Active trading days with at least one closed trade; aggregate daily net result |
| Month hit-rate population | Active calendar months with at least one closed trade; aggregate monthly net result |
| Break-even win rate | Absolute mean net loss / (mean net win + absolute mean net loss) |
| Average win/loss | Mean net winning trade / absolute mean net losing trade |
| `R_trade` denominator | Exact predeclared per-trade native planned risk/reference unit; no invented stop risk |
| SQN | sqrt(N) × mean(R_trade) / sample standard deviation(R_trade); N and R basis required |
| Heatmap | Year rows × Jan-Dec columns; signed net P&L, cost layer, currency, trade count, zero/no-trade/incomplete-period distinction |
| Search/HOLDOUT comparison | Post-HOLDOUT only; same frozen config; distinct era columns and Gross/1x/2x layers; OOS remains a separate block |
| Subgroup warning | n<30 greyed/de-emphasized and excluded from automated suggestions |
| Consumed/post-hoc warning | Explicit consumed state; post-hoc filters/splits/rules increment N_trials |

Do not fill HOLDOUT values before Stage 4b eligibility. The report must never pool Search, OOS and HOLDOUT or use HOLDOUT to select/re-rank a configuration.

## 16. Separation from EdgeOS grades and operations

This MODEL specifies strategy rules and validation identity only. It does not define EdgeOS ranking/showcase grade, FORM window/source, prop fit, book allocation, live monitoring state, exposure action, terminal-probe permissions or deployment authorization. Those remain separate product systems/specifications.
