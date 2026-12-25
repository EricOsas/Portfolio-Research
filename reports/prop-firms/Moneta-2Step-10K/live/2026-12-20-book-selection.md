# Moneta Funded $10,000 2-Step (4% daily / 8% static) — rule fit and book choice

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Rules verified 2026-12-20 from the primary sources listed in
[`reports/account_rules.json`](../reports/account_rules.json). Account purchased
2026-12-20, nothing deployed, no trades placed.

Model outputs regenerated the repo way after the rule refresh
(`analysis/analyze_moneta_sizing.py`, then `analysis/build_live_and_prop_reports.py`).
The selected book did **not** change; the set files therefore do not need
regeneration.

## Stage books (whole 0.01 lots at USD 10,000)

| Stage | Sleeve | Symbol | Lots | Risk USD | % of stage | Book 1R |
|---|---|---|---:|---:|---:|---:|
| Phase 1 + 2 | Gold X9 (Low) | XAUUSD | 0.02 | 19.80 | 0.20% | |
| Phase 1 + 2 | Overnight Bias ORB | USTEC | 0.40 | 24.46 | 0.24% | **44.26** |
| Funded | Flash ORB | USTEC | 0.38 | 24.83 | 0.25% | |
| Funded | GotobiFix EURJPY | EURJPY | 0.24 | 24.99 | 0.25% | |
| Funded | Tokyo Coil | USDJPY | 0.14 | 23.34 | 0.23% | |
| Funded | Overnight Bias ORB | USTEC | 0.40 | 24.46 | 0.24% | **97.62** |

Targets: Phase book USD 50 → realised USD 44.26 (89%); funded USD 100 → realised
USD 97.62 (98%). Gold misses target only because 0.01 lot is the floor
(1R USD 9.90).

## Worst case against the real limits

Validation window, 721 sessions, closed-trade daily PnL at the lots above
([`reports/worst_day.csv`](../reports/worst_day.csv)). Daily allowance USD 400
(4% of the initial balance, fixed); static floor USD 9,200 (8%).

| Stage | Worst day | vs USD 400 daily | P1 day | Worst peak-to-trough | vs USD 800 static |
|---|---:|---:|---:|---:|---:|
| Phase 1 + 2 | −267.23 | 67% of allowance | −128.38 | −440.97 | 55% of the buffer |
| Funded | −176.85 | 44% of allowance | −120.87 | −465.85 | 58% of the buffer |

Both books survive the historical worst day without touching either limit, but
the Phase book spends two thirds of one day's allowance on a single X9 session.
Moneta treats "a substantial portion of the allowable daily loss on a single
trade idea" as non-compliant behaviour, so that is the binding rule fit, not the
arithmetic.

## Rule-fit ratings (10 = snug, no exposure)

| Dimension | Rating | Why |
|---|---:|---|
| Sizing vs 4% daily limit | 6 | Phase worst day 67% of allowance; funded 44% |
| Sizing vs 8% static max loss | 7 | worst historical drawdown 55–58% of the buffer |
| EA class allowed (own EAs, no grid/martingale/HFT) | 9 | all sleeves are self-developed; no grid or bracket logic |
| Funded same-symbol concentration (2% floating trigger, hedging ban) | 5 | Flash ORB + OBR are both USTEC: 49.29 USD = 0.49% of size, and 74 of 356 historical overlapping Flash/OBR trades were opposite-side |
| News rule fit | 8 | Moneta bans opening **or closing** 5 min either side of red-folder releases, eval and funded; sets now pin `News_Impact=1`, `News_Window=10`, `News_Block_Modification=true`, `News_Flatten_Before=false`, `News_Cancel_Pending=true` where declared |
| Payout model fit | 8 | USD 100 minimum now modelled; 14 calendar-day cycle approximated as 10 trading days |
| **Overall rule fit** | **7** | news guard now enabled in every set; remaining exposure is the USTEC double-up in the funded book and the X9 ladder against the 2% floating trigger |

## Resolved with the owner (2026-12-20)

1. **Drawdown config: 4% daily / 8% static.** Confirmed; every number here uses it.
2. **Host: the existing VPS, one terminal per account.** Owner's call - the Moneta
   rule as written permits VPS/VPN only from China, Russia, Turkmenistan, Syria
   and only a private exclusive VPS, so the shared VPS is a recorded rule risk,
   not an unknown. Isolation is by separate portable data dir / terminal, never a
   shared one.
3. **Gold in the funded book: see
   [`2026-12-20-gold-x9-decision.md`](2026-12-20-gold-x9-decision.md).** The
   factual comparison says gold belongs in the funded book. **Applied 2026-12-20
   (owner yes):** funded book = X9 (Low) 0.02 + OBR 0.40 + GotobiFix EURJPY 0.24
   + Tokyo Coil 0.14 (Flash ORB dropped); sets regenerated and published.
4. **News guard: done.** Every generated set now pins the guard on; both Moneta and
   The5ers sets were regenerated through `analysis/sync_set_files.py`.
