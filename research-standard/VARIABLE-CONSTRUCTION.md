# Autonomous Strategy Variable Construction

This is the playbook for building the research space around a strategy idea. The owner brings the idea and the hard constraints; you bring the rest — the exits, stops, filters, sizing and the discipline to count every trial. Do not skip steps because they feel tedious; they are the tedious parts that keep a strategy honest.

**Status:** Normative agent procedure.  
**Registry:** [VARIABLE-REGISTRY.md](VARIABLE-REGISTRY.md).

## 1. Input contract

The owner may provide only a strategy concept and its core entry requirements. The agent must not require the owner to design every surrounding component.

Owner-specified items are classified as:
- **HARD CONSTRAINT:** immutable unless the owner changes it.
- **PREFERENCE:** a default preference that may be researched when the owner permits.
- **HYPOTHESIS / ENTRY REQUIREMENT:** part of the strategy's defining idea; preserve it in the baseline.
- **REQUESTED FEATURE:** assess applicability; do not assume it improves the strategy.

The agent records ambiguities. It may proceed with independent work where safe, but must not invent missing facts about the intended entry hypothesis.

## 2. Agent-owned construction

For each new strategy, the agent must:

1. Identify the strategy archetype, market, instrument, timeframe, session and intended trading behaviour.
2. Translate the owner's entry idea into explicit, falsifiable conditions.
3. Inspect the current registry and applicable variable families.
4. Select relevant components for exits, stop placement, targets, trailing, break-even, partial exits, time exits, filters, sessions, sizing, frequency controls, execution and costs.
5. Identify components that are inapplicable, redundant, incompatible or unsupported by the available data/runtime.
6. Define a baseline configuration and a bounded research space for each eligible variable.
7. Document each variable's rationale, units, defaults, candidate values, allowed range, dependencies, interaction groups and implementation semantics.
8. Create controlled candidate configurations and register them before evaluation.
9. Record every tested configuration and account for trials under the Validation SOP.
10. Freeze the selected specification and configuration before protected validation stages.

Agents must consider new or emerging mechanisms where justified. The registry is a reusable marketplace, not a closed menu and not a mandate to use every feature.

## 3. Variable record requirements

Every variable receives a stable ID and a complete record containing:

| Field | Required content |
|---|---|
| Variable ID | Stable unique identifier |
| Name and family | Human-readable name and registry family |
| Purpose | What behaviour it controls |
| Applicability | Archetypes/conditions where it makes sense |
| Semantics | Exact calculation and execution meaning |
| Units | Points, ticks, price, ATR multiple, bars, time, percent, currency, etc. |
| Default | Baseline value and reason |
| Candidate values | Predeclared test values or generation rule |
| Bounds | Permissible minimum/maximum and step, where applicable |
| Dependencies | Other variables or conditions required |
| Interactions | Variables whose joint effect must be considered |
| Exclusions | Known incompatible or redundant combinations |
| Data requirements | Resolution, fields and history needed |
| Runtime constraints | Whether Python/MT5/NT8 can implement it faithfully |
| Rationale | Why this variable belongs in this strategy's research space |
| Evidence | Source, derivation or prior research supporting the design |
| Maturity | PROPOSED / RESEARCH-USED / SUPPORTED / RETIRED |
| Version | Registry/template version introducing the definition |

## 4. Research-space construction

- Do not automatically include every registry variable. Select only those relevant to the hypothesis and supported by the intended market/data.
- Do not choose ranges because they produce attractive historical results. Use instrument mechanics, market structure, strategy logic, execution constraints, prior evidence or explicitly bounded exploratory ranges.
- Separate categorical choices from numeric parameters.
- Define sensible coarse screening before any finer search. Avoid brute-force Cartesian products by default.
- Group dependent variables and declare interaction tests.
- Include a baseline/no-feature control where meaningful.
- Use ablation to test whether optional filters or management features add value.
- Record exclusions and why they were excluded.
- Count every unique EdgeOS IS configuration evaluated under the SOP's cumulative trial rules. Do not hide failed, duplicate-looking or abandoned trials.
- Do not use OOS or HOLDOUT for parameter discovery, debugging, selection or retuning.

## 5. Feature decision rules

For each candidate feature, assign one:
- **INCLUDE:** relevant and testable; define its research values.
- **OPTIONAL-RESEARCH:** plausible but uncertain; test against a baseline.
- **EXCLUDE:** irrelevant, redundant, incompatible or unsupported; record reason.
- **BLOCKED:** potentially relevant but required data/runtime semantics are unavailable.

Examples include fixed/structural/volatility-based stops, fixed or dynamic targets, trailing stops, break-even activation, partial exits, signal invalidation, volatility/trend filters, time/session filters, cooldown/re-entry, spread/slippage constraints and risk sizing. The examples do not prescribe universal settings.

## 6. Adding a new variable type

If no existing registry entry represents a required variable:

1. Search the entire registry and family files for an equivalent concept.
2. If genuinely new, assign a new stable ID. Never repurpose an existing ID.
3. Define it using the full variable record in Section 3.
4. Create or extend the appropriate family file.
5. Add the entry to the central registry.
6. Define compatibility, dependency and data/runtime requirements.
7. Add or update machine-readable schema/template support if needed.
8. Record the change and rationale in CHANGELOG.md.
9. Add a minimal example showing how an agent should use it.
10. Open a pull request and link the strategy/run that exposed the missing capability, with sensitive details removed.

Agents are authorized to make these additive variable/template changes without waiting for owner approval. The agent must not change validation gates, trial accounting, protected-period rules, data-consumption policy, pass thresholds or owner hard constraints under this authority.

## 7. Repeatability

Every strategy specification and run must pin:
- SOP version and commit;
- registry version and commit;
- selected variable IDs and versions;
- exact defaults and candidate ranges;
- configuration IDs and hashes;
- exclusions and rationale.

Two agents using the same strategy input and pinned registry should produce materially consistent research specifications. Different experimental results must remain traceable to their implementation, data, configuration and run identities.
