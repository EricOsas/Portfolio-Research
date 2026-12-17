# Portfolio Research Standard — Agent Entry Point

**Canonical location:** [Portfolio-Research / research-standard](https://github.com/EricOsas/Portfolio-Research/tree/docs/research-sop-entrypoint-2026-12-17/research-standard)  
**Owner:** Eric  
**Current validation baseline:** EdgeOS Validation SOP v2.4 (2026-12-17 parity correction)  
**Status:** Repository entry point and autonomous variable-construction rules established. The complete v2.4 stage/gate text and its matching MODEL/RUNLOG templates are being migrated from the approved working bundle; do not treat this index as a replacement for missing gate details.

## Start here — required for every agent

1. Read this file.
2. Read [VARIABLE-CONSTRUCTION.md](VARIABLE-CONSTRUCTION.md).
3. Read [VARIABLE-REGISTRY.md](VARIABLE-REGISTRY.md) and all applicable family files.
4. Read the current [Validation SOP](VALIDATION-SOP.md) and its linked templates before designing or running research. If a required stage, gate, threshold, or data rule is unavailable, stop that stage and report the missing rule. Do not invent a substitute.
5. Pin the exact SOP version, registry version and Git commit SHA in the strategy specification and every run manifest.
6. Use the SOP's MODEL and RUNLOG templates. Keep research artifacts, proprietary strategy details and account data in approved private storage.

## What this standard governs

This standard governs creation of new strategies from hypotheses, autonomous construction of their surrounding variables, controlled research, validation and evidence recording.

The owner may provide:
- the strategy idea or market behaviour;
- the core entry requirements;
- explicit hard constraints, preferences or requested features.

The agent is responsible for completing the rest of the research specification using the registered templates: exits, stops, targets, trailing behaviour, filters, session logic, sizing, execution assumptions and other relevant components. It must explain why each component applies, identify alternatives and dependencies, and register the research space before testing.

## Two distinct workflows

### A. Hypothesis-to-strategy research

Use this standard when developing a strategy idea. The agent constructs the full candidate strategy and researches its variables under the Validation SOP.

### B. Existing export registration

[Adding a new strategy](../analysis/ADDING-A-STRATEGY.md) remains a separate workflow. It registers an already-existing NT8/MT5 export and its source notes for the repository's export-analysis engines. It does not authorize strategy redesign, parameter research or validation.

Do not confuse an export registration with a new-strategy research run.

## Canonical documents

- [Variable construction protocol](VARIABLE-CONSTRUCTION.md)
- [Variable marketplace / registry](VARIABLE-REGISTRY.md)
- [Validation SOP](VALIDATION-SOP.md)
- [Change history](CHANGELOG.md)
- [Existing export registration instructions](../analysis/ADDING-A-STRATEGY.md)

## Repository update policy

The SOP and registry are living standards. Agents may propose and publish new variable types, families and templates when a strategy requires something not already represented.

- Additive variable/template updates may be authored by an agent without prior owner approval.
- Every addition needs a stable ID, definition, rationale, applicability, parameter semantics, dependencies, compatibility, evidence and maturity status.
- Update the registry, family file, changelog and relevant schemas/templates together.
- Do not silently redefine or delete existing variable IDs. Deprecate and supersede them with a migration note.
- Changes to validation gates, trial accounting, IS/OOS/HOLDOUT protections, data-consumption rules, verdict thresholds, risk limits or owner-controlled constraints require explicit owner approval.
- Keep changes on a dedicated branch and open a pull request. Do not push directly to main unless the owner explicitly authorizes it.
- Agents working from any machine or coding harness must fetch the latest repository version before work and can push their changes remotely if their GitHub credentials grant access.

## CI isolation

SOP-only files live under `research-standard/**`. They must not be added to the path filters for the expensive portfolio report rebuild. Changes to the standard must not regenerate equity, Monte Carlo, prop-firm or set-file reports.

## Privacy and safety

Do not commit private completed MODEL files, raw account exports, credentials, tokens, broker identifiers tied to private accounts, proprietary source code, or private validation artifacts. Commit only blank templates, approved public methodology and non-sensitive registry definitions.
