# Book recommendations — FTM $5,000 2-Step Plus

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Validation window 2024-02-23 → 2026-11-27 (1009 trading days), 5,000 paths,
252-day horizon. Full ranking: `addon_comparison.csv`.

## Evaluation (Phase 1 and Phase 2)

- **7-strategy book at a USD 25.00 book target** (USD 3.57 per sleeve; book 1R $29.17 = 0.583% of $5,000):
  Gold X9 (Low) 0.01, GotobiFix EURJPY 0.03, GotobiFix USDJPY 0.03,
  Flash ORB 0.05, Tokyo Coil 0.02, Open Drive 0.09, Overnight Bias ORB 0.05.
  - Pass at 70% split: 99.2% (0 daily-DD failures, 0 max-DD failures).
  - Per-sleeve 1R and share of $5,000: Gold 0.01 fixed by the minimum lot.
- **Do not take the 90% add-on.** It drops evaluation pass to 35–37% through
  the evaluation-phase Shield hard breach.

## Funded

- Same 7-strategy book, USD 25.00 book target. Funded breach rate 94% over the whole
  history is almost entirely the split ladder, not closure: account closure
  rate 0.0% in simulation. The 70/30 ladder drives the split to 50/50 and
  below in ~99.6% of paths.
- Funded-only (identical ladder for either split): 90% pays $625 vs $578 for
  70% over 12 months. Worth taking only if evaluation can be survived, which
  it cannot at this sizing.

## Caveats

- Gold X9 (Low) is the binding sleeve: 0.01 lot minimum costs $9.90 1R
  (0.198% of $5,000) and drives 19 of 22 historical Shield-breach days.
- Whole-lot floor means you cannot scale the gold sleeve below $9.90; remove
  it and the book loses its best sleeve (see `funded no gold` rows).
