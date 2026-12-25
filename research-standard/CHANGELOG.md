# Research Standard Changelog

A changelog is a promise that nothing changes in secret. Every addition, correction and retirement is recorded here with its date, so you can always tell when a rule appeared and why.

## 2026-12-22 — Per-instrument contract spec evidence required

- Stage 5b and deployment/rearm now reference one [contract spec checklist](BOOK-CONTRACT-SPEC-CHECKLIST.md). Both runlog templates record the evidence requirement. Prior runs retain their original records and verdicts.

## 2026-12-17 — Live validation and maintenance standard added

- Added the post-historical forward/demo/live lifecycle as a separate companion to Validation SOP v2.4.
- Added deployment identity, preflight, daily account reconciliation, weekly live-vs-reference replay, divergence classification, operational health, separate live/OOS/Monte Carlo panels, strategy ranking, book maintenance, incident response and account-rule versioning.
- Added the blank append-only live review/runlog template.
- Preserved Stage 7 and Stage 8 authority in the historical SOP; this standard does not invent replacement gates.
- Referenced the existing The5ers Weeks 1–3 reports as case evidence and recorded their transferable lessons. No private account identifiers or records copied.
- Recorded the public-repository privacy boundary: account identifiers, statements, live balances, VPS access details and credentials remain in private storage.
- FTMO and Moneta account-specific registers remain pending owner-provided evidence.

## 2026-12-17 — Full Validation SOP v2.4 migrated

- Added the complete approved Validation SOP v2.4 stage/gate specification, including the reconstruction-only `RECON_PARITY` boundary, the complete validation sequence, statistical-selection gates, OOS/HOLDOUT protections, strategy/book risk, platform parity, forward evidence and standardized reporting contract.
- Added the matching v2.4 MODEL and RUNLOG templates.
- Corrected the MODEL template's internal default `SOP version` field from 2.3 to 2.4. All other template content is preserved from the approved bundle.
- Replaced the migration-pending pointer with direct links to the complete versioned documents.
- Recorded exact source archive and document hashes in [MIGRATION-MANIFEST.md](MIGRATION-MANIFEST.md).
- The existing variable-construction registry/family documents remain additive companions; they do not change validation gates.
- Kept all changes under `research-standard/**`; no strategy exports, data, engines, workflows, report artifacts, schemas or runtime code were changed.

## 2026-12-17 — Initial repository entry point

- Established `research-standard/` as the canonical agent entry point for hypothesis-to-strategy construction and validation.
- Added autonomous variable-construction protocol and initial variable marketplace.
- Authorized additive agent-authored variable/family/template expansion under review.
- Reserved owner approval for changes to validation gates, trial accounting, protected periods, data-consumption policy, thresholds and hard constraints.
- Kept existing exported-strategy registration as a separate workflow.
- Confirmed SOP-only files must remain outside expensive report-build workflow path filters.


## 2026-12-18 — Stage 3X adversarial falsification addendum

- Added a pre-OOS falsification stage covering causal timing/look-ahead, risk-overlay isolation, execution realism, matched null/negative controls, regime/concentration diagnosis and evidence-based perturbation.
- Updated MODEL and RUNLOG templates to require predeclared test plans and immutable evidence manifests.
- Existing Stage 3/3S, OOS/HOLDOUT, Monte Carlo and live-validation requirements remain in force; Stage 3X supplements rather than replaces them.
- No strategy result was tested or changed by this documentation update.
