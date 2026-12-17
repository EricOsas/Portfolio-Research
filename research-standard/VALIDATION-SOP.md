# Validation SOP — Canonical Repository Pointer

**Current approved baseline:** EdgeOS Validation SOP v2.4, dated 2026-12-17.  
**Owner:** Eric.  
**Canonical repository:** [Portfolio-Research](https://github.com/EricOsas/Portfolio-Research).

This file is the stable repository entry point for the validation standard. It is not a substitute for the complete stage/gate specification.

## Required companion material

- [Agent entry point](README.md)
- [Autonomous variable construction](VARIABLE-CONSTRUCTION.md)
- [Variable registry](VARIABLE-REGISTRY.md)
- [Changelog](CHANGELOG.md)

## Version and evidence rules

Every strategy specification and run must identify:
- SOP version;
- SOP Git commit SHA;
- variable-registry version and commit SHA;
- strategy, implementation, version and configuration identities;
- exact data/feed revision and hash;
- run ID and immutable manifest hash.

The currently approved v2.4 working bundle includes:
- Validation SOP v2.4 with the reconstruction-parity correction;
- MODEL template v2.4;
- RUNLOG template v2.4.

**Migration status:** the full approved v2.4 stage/gate document and exact companion templates have not yet been copied into this repository. Until that migration is complete, agents must not claim this repository contains the complete SOP or execute a gate based only on this pointer. Retrieve the approved v2.4 working bundle from the owner-provided project workspace. If it is unavailable, stop and request it. Do not recreate thresholds or gates from memory.

## Non-negotiable interpretation

- Reconstruction-only parity work reproducing an author's demonstrated strategy does not consume an EdgeOS research era and does not increment cumulative EdgeOS IS `N_trials`.
- New rule/parameter exploration, optimization, selection or performance-driven strategy debugging is EdgeOS research and must be recorded and counted under the SOP.
- Author metrics are comparison targets, not EdgeOS validation passes.
- A parity freeze is followed by EdgeOS's independent research and validation lifecycle.
- The owner may authorize additive variable-template expansion; this does not grant agents authority to change validation gates or protected data-use rules.
