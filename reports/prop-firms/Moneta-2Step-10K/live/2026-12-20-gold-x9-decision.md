# Gold X9 in the Moneta $10k books — factual comparison

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Same MT5 export, same calibration, same validation window (721 sessions), same
block-bootstrap seed as the stage sizing. Whole 0.01 lots at USD 10,000.
Data files: [`gold_x9_stats.csv`](../reports/gold_x9_stats.csv),
[`gold_x9_books.csv`](../reports/gold_x9_books.csv).

## 1. Sleeve quality (full MT5 history)

| Sleeve | Trades | Win % | Mean R | PF | Sharpe/R | Worst trade | Max same-symbol legs |
|---|---:|---:|---:|---:|---:|---:|---:|
| Gold X9 (Extremely low) | 558 | 76.5 | 0.614 | 3.31 | 0.437 | −4.71 | 11 |
| **Gold X9 (Low)** | 1871 | 79.7 | 0.396 | 2.55 | 0.263 | −4.83 | 15 |
| Gold X9 (Moderate) | 4147 | 82.3 | 0.254 | 2.17 | 0.236 | −4.18 | 25 |
| Gold X9 (High) | 5525 | 82.3 | 0.241 | 2.09 | 0.224 | −4.44 | 32 |
| Gold X9 (Very high) | 13403 | 86.3 | 0.131 | 1.71 | 0.154 | −8.29 | 43 |
| Overnight Bias ORB | 722 | 56.1 | 0.284 | 1.59 | 0.173 | −4.49 | 1 |
| GotobiFix EURJPY | 946 | 61.7 | 0.349 | 1.90 | 0.207 | −7.03 | 1 |
| Tokyo Coil | 782 | 41.7 | 0.270 | 1.45 | 0.134 | −2.64 | 1 |
| Flash ORB | 1280 | 55.9 | 0.111 | 1.23 | 0.090 | −4.07 | 1 |
| Open Drive | 1759 | 38.8 | 0.139 | 1.19 | 0.057 | −6.98 | 1 |

X9's per-trade edge falls as frequency rises and its ladder size rises with it.
The owner's read is right: X9 is the strongest sleeve in the catalogue.

## 2. Phase book at USD 50

| Book | Both phases | Eval breach | Median days to funded | Worst day | Worst DD |
|---|---:|---:|---:|---:|---:|
| **X9 (Low) 0.02 + OBR 0.40 (current)** | **99.3%** | 0.12% | 99 | −267 | −441 |
| X9 (Low) 0.01 + OBR 0.27 + Tokyo 0.09 | 97.9% | **0.00%** | 140 | **−130** | **−288** |
| X9 (Low) 0.01 + OBR 0.27 + Flash 0.25 | 96.4% | 0.02% | 147 | −163 | −303 |
| X9 (Low) 0.01 + Gotobi pair + Open Drive | 97.6% | 0.10% | 125 | −217 | −317 |
| no gold: OBR + Flash + Tokyo + Gotobi | 64.4% | 0.00% | 198 | −88 | −233 |
| X9 (Extremely low) 0.02 + OBR 0.40 | 91.8% | 0.00% | 146 | −194 | −337 |
| X9 (Moderate) 0.02 + OBR 0.40 | 80.3% | 19.70% | 61 | −459 | −1555 |
| X9 (High) 0.02 + OBR 0.40 | 66.8% | 33.16% | 48 | −664 | −1783 |
| X9 (Very high) 0.01 + OBR 0.40 | 97.0% | 2.88% | 69 | −345 | −1187 |

Phase verdict: **keep the current book.** Without gold the pass rate collapses
to 64%; Moderate/High frequencies breach an account in one of five. The only
book that beats the current one on risk is the three-sleeve Low+OBR+Tokyo,
which cuts the worst day from 67% to 33% of the USD 400 allowance at a cost of
1.4 pp pass probability and 40 days.

## 3. Funded book at USD 100

| Book | Payout | Funded breach | Median days | Expected 1st payout | Worst day | Worst DD |
|---|---:|---:|---:|---:|---:|---:|
| no gold, 4-sleeve (current) | 97.7% | 0.60% | 133 | $265 | **−177** | −466 |
| no gold, 3-sleeve | 94.6% | 4.16% | 138 | $266 | −236 | −686 |
| gold 0.02 + Flash + Gotobi + Tokyo | 99.9% | 0.36% | 93 | $357 | −278 | −529 |
| gold 0.01 + Flash + Gotobi + Tokyo | 99.2% | 0.08% | 122 | $294 | −181 | −395 |
| **gold 0.02 + OBR + Gotobi + Tokyo** | **100.0%** | **0.14%** | **87** | **$386** | −257 | **−450** |
| gold 0.02 + Flash + OBR + Gotobi + Tokyo | 99.9% | 0.20% | 88 | $371 | −287 | −465 |

Funded verdict: gold belongs in the funded book. Every gold book beats the
current one on payout, breach and time to payout. The best is
**Gold X9 (Low) 0.02 + OBR 0.40 + GotobiFix EURJPY 0.24 + Tokyo Coil 0.14**
(drop Flash ORB — it is the weakest sleeve at PF 1.23 and collides with OBR on
USTEC).

## 4. The one rule the closed-trade model cannot see

Moneta's funded 2% same-symbol floating-loss trigger (USD 200) auto-closes that
symbol, blocks it until the 22:00 UTC reset and imposes a 1.5% risk-per-trade-
idea cap (breach above 1.5%).

X9's ladder runs up to **15 same-side legs** on XAUUSD (2 of 723 days peak at
≥11 legs; 45 days at ≥6; median 2, p90 4, p99 9).

| X9 lots | 1R per leg | 11 legs = open 1R risk | vs USD 200 trigger |
|---:|---:|---:|---|
| 0.02 | USD 19.80 | USD 218 | **over on ~2 days per 723** |
| 0.01 | USD 9.90 | USD 109 | never (needs 21 legs) |

Booked risk per symbol at the current whole-lot sizes: XAUUSD 19.80, USTEC
24.46–49.29, EURJPY 24.99, USDJPY 23.34 — every one far below both the USD 200
trigger and the USD 150 risk-per-idea cap. The exposure is the ladder stacking,
not a single trade.

## 5. Recommendation

1. **Phase 1–2: keep** X9 (Low) 0.02 + OBR 0.40.
2. **Funded: switch** to X9 (Low) 0.02 + OBR 0.40 + GotobiFix EURJPY 0.24 +
   Tokyo Coil 0.14. Expected first payout $386 vs $265, 87 vs 133 days, breach
   0.14% vs 0.60%, and it removes the USTEC double-up.
3. If you want zero exposure to the 2% floating trigger instead, the same book
   with gold at 0.01 (1R USD 9.90) still beats the current one: payout 99.2%,
   breach 0.08%, worst day −181, expected $294.

**Applied 2026-12-20 (owner yes).** `analysis/analyze_moneta_sizing.py` now
carries the gold-inclusive funded book; `analysis/build_set_files.py` emits it
(`Funded\01. Gold X9 Low.set` 0.02 magic 770301 + OBR 0.40/770302 +
GotobiFix EURJPY 0.24/770303 + Tokyo Coil 0.14/770304; Flash ORB dropped).
Phase-1/Phase-2 books unchanged (X9 0.02 + OBR 0.40). Deployed to the VPS
account 811057 — see [`2026-12-20-deployment.md`](2026-12-20-deployment.md).
