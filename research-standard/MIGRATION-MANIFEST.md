# Validation SOP v2.4 migration manifest

**Migration date:** 2026-12-17  
**Repository:** `EricOsas/Portfolio-Research`  
**Branch:** `docs/full-validation-sop-v2.4-2026-12-17`  
**Source bundle:** `EdgeOS-Validation-v2.4-parity-correction.zip`

## Source provenance

The source bundle was recovered from the owner's Library and its archive SHA-256 was checked before extraction.

| Source file | SHA-256 |
|---|---|
| `EdgeOS-Validation-v2.4-parity-correction.zip` | `599c7f5ead4633b775479f1c42b2019fca9b3cb6536805c5dfa00bc999b469fb` |
| Embedded `VALIDATION-SOP-v2.3.md` | `d04ddfdfbc7522b4ddc30f912396cab2cc6e0c8d71954b411cd4d5d721fb09b7` |
| Embedded `MODEL-TEMPLATE-v2.3.md` | `4c6a2b6a3089bf4f59971037ad1ea264358094c5d964721213c16e7540115b55` |
| Embedded `RUNLOG-TEMPLATE-v2.3.md` | `efa1077f8441b598948b86da8878c53bed3fe40a4bd66d442acf680bcfea9c89` |

The filenames embedded in the ZIP retain legacy `v2.3` labels. Their document metadata identifies the SOP, MODEL and RUNLOG as v2.4 dated/aligned 2026-12-17. Repository filenames therefore use the canonical `v2.4` suffix.

## Canonical repository files

| Repository file | SHA-256 | Git blob SHA |
|---|---|---|
| `research-standard/VALIDATION-SOP-v2.4.md` | `d04ddfdfbc7522b4ddc30f912396cab2cc6e0c8d71954b411cd4d5d721fb09b7` | `a8fe403eb5af5afd0ac5c7e3480aa793a745f035` |
| `research-standard/MODEL-TEMPLATE-v2.4.md` | `f435a25e7ebce375b3a64f47853c55bd8564f6236887fa5230ee5b70f2328a00` | `58c54e0c38e53bb7a2e7b8bdefabee98e97775a3` |
| `research-standard/RUNLOG-TEMPLATE-v2.4.md` | `efa1077f8441b598948b86da8878c53bed3fe40a4bd66d442acf680bcfea9c89` | `05870b6bc672b902e27a27c394a9df0677f6b45e` |

### Explicit normalization

The approved MODEL source has a single stale identity-table row, `| SOP version | 2.3 |`, despite its header saying **Aligned to: VALIDATION-SOP v2.4**. The migrated template changes that one row to `| SOP version | 2.4 |`. No other MODEL text was intentionally changed.

- Original MODEL SHA-256: `4c6a2b6a3089bf4f59971037ad1ea264358094c5d964721213c16e7540115b55`
- Migrated MODEL SHA-256: `f435a25e7ebce375b3a64f47853c55bd8564f6236887fa5230ee5b70f2328a00`

## Verification

- The full SOP was transferred in ordered, line-preserving chunks. Each temporary chunk's Git blob SHA was compared against a locally computed Git blob SHA from the extracted source chunk.
- The assembled repository SOP's Git blob SHA matches the locally computed Git blob SHA of the original embedded SOP, confirming byte-for-byte identity.
- The MODEL and RUNLOG were transferred in full; their assembled repository Git blob SHAs match the expected locally computed Git blob SHAs. MODEL has only the explicit one-line version normalization described above.
- Temporary transfer chunks are not part of the intended final repository layout and are removed before the pull request is opened.
- Only public methodology, blank templates and provenance metadata are included. No completed strategy MODEL, account export, credential or private validation artifact is included.


## 2026-12-18 additive Stage 3X amendment

The 2026-12-17 migration hashes above describe the original byte-preserved migration snapshot. They are retained as historical provenance and are not the current file hashes after this additive amendment.

Stage 3X — Adversarial falsification and execution realism — was added to the v2.4 SOP on 2026-12-18. The MODEL and RUNLOG templates were extended to capture its predeclared tests and immutable evidence. The original source bundle was not modified; these are repository-authored additions.

| Current amended repository file | Git blob SHA after amendment |
|---|---|
| `research-standard/VALIDATION-SOP-v2.4.md` | `a4d82d0432053a7d5e505ec6f5e38e5e7457b8cb` |
| `research-standard/MODEL-TEMPLATE-v2.4.md` | `4771c54b8c0d262d78c7fc90ff75b91ac3520f8f` |
| `research-standard/RUNLOG-TEMPLATE-v2.4.md` | `bff7167d510001699c5545467d48cf5eab4f840a` |

The Git blob SHAs above identify the exact amended contents. They are not represented as SHA-256 file-content hashes. No strategy was run or revalidated as part of this documentation amendment.
