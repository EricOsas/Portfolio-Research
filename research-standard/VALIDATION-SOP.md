# Validation SOP — Canonical Repository Pointer

**Current approved baseline:** EdgeOS Validation SOP v2.4, dated 2026-12-17.  
**Owner:** Eric.  
**Canonical repository:** [Portfolio-Research](https://github.com/EricOsas/Portfolio-Research/tree/main/research-standard).

This file is the stable pointer for agents and tools that expect the unversioned `VALIDATION-SOP.md` path. The full controlling specification is [VALIDATION-SOP-v2.4.md](VALIDATION-SOP-v2.4.md). This pointer does not replace that document.

## Required reading

1. [Full Validation SOP v2.4](VALIDATION-SOP-v2.4.md)
2. [MODEL template v2.4](MODEL-TEMPLATE-v2.4.md)
3. [RUNLOG template v2.4](RUNLOG-TEMPLATE-v2.4.md)
4. [Agent entry point](README.md)
5. [Autonomous variable construction](VARIABLE-CONSTRUCTION.md)
6. [Variable registry](VARIABLE-REGISTRY.md)
7. [Changelog](CHANGELOG.md)
8. [Migration provenance and source hashes](MIGRATION-MANIFEST.md)

## Version and evidence rules

Every strategy specification and run must identify:
- SOP version and full SOP file SHA-256;
- SOP Git commit SHA;
- MODEL and RUNLOG template versions/hashes;
- variable-registry version and commit SHA;
- strategy, implementation, version and configuration identities;
- exact data/feed revision and hash;
- run ID and immutable manifest hash.

## Non-negotiable interpretation

- Reconstruction-only parity work reproducing an author's demonstrated strategy does not consume an EdgeOS research era and does not increment cumulative EdgeOS IS `N_trials`, subject to the explicit boundary in SOP §§1.5 and 3A.
- New rule/parameter exploration, optimization, selection or performance-driven strategy debugging is EdgeOS research and must be recorded and counted under the SOP.
- Author metrics are comparison targets, not EdgeOS validation passes.
- A parity freeze is followed by EdgeOS's independent research and validation lifecycle.
- Agents may make additive variable-template/registry expansions under the repository update policy. They may not change validation gates, trial accounting, protected periods, data-consumption rules, verdict thresholds or risk limits without explicit owner approval.
