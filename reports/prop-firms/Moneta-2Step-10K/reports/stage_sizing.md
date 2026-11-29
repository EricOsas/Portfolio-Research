# Moneta 2-Step stage sizing with real lot floors

Account USD 10,000. Phase 1 target 5% (USD 500), Phase 2 target 10% (USD 1,000), 4% daily loss (USD 400), 8% static maximum loss (USD 800), 3 profitable days of at least 0.5% (USD 50) per phase and per payout cycle, 88% split, 14 calendar-day cycles approximated as 10 trading days.

Sizing rule: `lots = max(0.01, floor(target / sleeves / 1R_per_lot * 100) / 100)`, so the target is divided equally but gold cannot go below 0.01 lot and overshoots.

## 0.01-lot 1R by sleeve

| Sleeve | 0.01-lot 1R |
|---|---:|
| Gold X9 (Very high) | $12.87 |
| Gold X9 (Moderate) | $11.44 |
| Gold X9 (High) | $10.77 |
| Gold X9 (Extremely low) | $10.15 |
| Gold X9 (Low) | $9.90 |
| Gold ORB (RBE) | $8.23 |
| Tokyo Coil | $1.67 |
| GotobiFix GBPJPY | $1.48 |
| GotobiFix EURJPY | $1.04 |
| GotobiFix USDJPY | $1.03 |
| FVG Duo | $0.87 |
| Sigma ORB | $0.83 |
| Noise Band Momentum | $0.79 |
| Flash ORB | $0.65 |
| Noise Band Momentum DE40 | $0.62 |
| Overnight Bias ORB | $0.61 |
| Opening-Shock Continuation | $0.54 |
| Vault Break | $0.47 |
| Open Drive | $0.38 |
| NQ Precision Bot | $0.26 |

## Books at each target

| Book | Sleeves | Target | Lots | Actual risk | % of $10k | Phase 1 pass | Both phases | Eval breach | Payout | Funded breach | Days | Expected first payout |
|---|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $12 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.03, GotobiFix USDJPY 0.03, Open Drive 0.08 | $19.14 | 0.19% | 99.9% | 76.4% | 0.0% | 41.4% | 0.0% | 218 | $147 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $25 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.06, GotobiFix USDJPY 0.06, Open Drive 0.16 | $28.37 | 0.28% | 99.9% | 92.5% | 0.0% | 78.6% | 0.0% | 193 | $231 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $38 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.09, GotobiFix USDJPY 0.09, Open Drive 0.24 | $37.61 | 0.38% | 100.0% | 96.1% | 0.0% | 91.1% | 0.0% | 169 | $236 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, GotobiFix USDJPY 0.12, Open Drive 0.32 | $46.85 | 0.47% | 100.0% | 97.7% | 0.1% | 95.3% | 0.0% | 145 | $227 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $75 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.18, GotobiFix USDJPY 0.18, Open Drive 0.49 | $65.70 | 0.66% | 99.5% | 97.9% | 1.0% | 96.2% | 1.8% | 118 | $258 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $100 | Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, GotobiFix USDJPY 0.24, Open Drive 0.65 | $94.07 | 0.94% | 96.4% | 90.0% | 10.0% | 86.8% | 28.5% | 77 | $318 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $150 | Gold X9 (Low) 0.03, GotobiFix EURJPY 0.36, GotobiFix USDJPY 0.36, Open Drive 0.98 | $141.30 | 1.41% | 87.8% | 70.4% | 29.6% | 62.6% | 82.2% | 50 | $324 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $12 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.10 | $16.01 | 0.16% | 99.7% | 69.0% | 0.0% | 34.4% | 0.0% | 219 | $122 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $25 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.20 | $22.13 | 0.22% | 99.9% | 83.2% | 0.0% | 57.7% | 0.0% | 204 | $190 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $38 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.30 | $28.24 | 0.28% | 100.0% | 90.7% | 0.0% | 76.6% | 0.0% | 193 | $237 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $50 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.40 | $44.26 | 0.44% | 99.9% | 99.4% | 0.0% | 98.6% | 0.0% | 123 | $368 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $75 | Gold X9 (Low) 0.03, Overnight Bias ORB 0.61 | $66.99 | 0.67% | 98.9% | 98.1% | 1.9% | 97.0% | 7.9% | 89 | $450 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $100 | Gold X9 (Low) 0.05, Overnight Bias ORB 0.81 | $99.02 | 0.99% | 91.1% | 80.2% | 19.8% | 74.0% | 61.2% | 60 | $486 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $150 | Gold X9 (Low) 0.07, Overnight Bias ORB 1.22 | $143.89 | 1.44% | 82.3% | 62.5% | 37.5% | 50.9% | 94.6% | 44 | $453 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $12 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.04, GotobiFix USDJPY 0.04 | $18.17 | 0.18% | 99.9% | 69.1% | 0.0% | 36.0% | 0.0% | 216 | $118 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $25 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.08, GotobiFix USDJPY 0.08 | $26.44 | 0.26% | 100.0% | 84.2% | 0.0% | 63.4% | 0.0% | 204 | $177 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $38 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, GotobiFix USDJPY 0.12 | $34.71 | 0.35% | 100.0% | 90.5% | 0.0% | 78.7% | 0.0% | 189 | $214 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.16, GotobiFix USDJPY 0.16 | $42.97 | 0.43% | 99.9% | 94.1% | 0.0% | 86.6% | 0.0% | 173 | $248 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $75 | Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, GotobiFix USDJPY 0.24 | $69.41 | 0.69% | 96.7% | 89.4% | 10.4% | 85.7% | 20.5% | 105 | $320 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $100 | Gold X9 (Low) 0.03, GotobiFix EURJPY 0.32, GotobiFix USDJPY 0.32 | $95.85 | 0.96% | 94.6% | 87.0% | 13.0% | 82.3% | 38.2% | 76 | $391 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $150 | Gold X9 (Low) 0.05, GotobiFix EURJPY 0.48, GotobiFix USDJPY 0.48 | $148.72 | 1.49% | 84.6% | 65.7% | 34.3% | 54.9% | 91.2% | 50 | $396 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $12 | Flash ORB 0.04, GotobiFix EURJPY 0.03, Tokyo Coil 0.01, Overnight Bias ORB 0.05 | $10.46 | 0.10% | 0.0% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $25 | Flash ORB 0.09, GotobiFix EURJPY 0.06, Tokyo Coil 0.03, Overnight Bias ORB 0.10 | $23.24 | 0.23% | 31.8% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $38 | Flash ORB 0.14, GotobiFix EURJPY 0.09, Tokyo Coil 0.05, Overnight Bias ORB 0.15 | $36.03 | 0.36% | 98.0% | 18.8% | 0.0% | 2.5% | 0.0% | 238 | $6 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $50 | Flash ORB 0.19, GotobiFix EURJPY 0.12, Tokyo Coil 0.07, Overnight Bias ORB 0.20 | $48.81 | 0.49% | 99.6% | 62.5% | 0.0% | 39.1% | 0.0% | 218 | $93 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $75 | Flash ORB 0.28, GotobiFix EURJPY 0.18, Tokyo Coil 0.11, Overnight Bias ORB 0.30 | $73.72 | 0.74% | 99.9% | 92.5% | 0.1% | 86.1% | 0.1% | 170 | $204 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $100 | Flash ORB 0.38, GotobiFix EURJPY 0.24, Tokyo Coil 0.14, Overnight Bias ORB 0.40 | $97.62 | 0.98% | 99.8% | 97.8% | 0.4% | 95.7% | 0.7% | 133 | $236 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $150 | Flash ORB 0.57, GotobiFix EURJPY 0.36, Tokyo Coil 0.22, Overnight Bias ORB 0.61 | $148.70 | 1.49% | 98.6% | 96.9% | 2.8% | 95.7% | 7.6% | 90 | $299 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $12 | Flash ORB 0.06, GotobiFix EURJPY 0.04, Overnight Bias ORB 0.06 | $11.75 | 0.12% | 0.4% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $25 | Flash ORB 0.12, GotobiFix EURJPY 0.08, Overnight Bias ORB 0.13 | $24.12 | 0.24% | 57.0% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $38 | Flash ORB 0.19, GotobiFix EURJPY 0.12, Overnight Bias ORB 0.20 | $37.14 | 0.37% | 98.3% | 24.4% | 0.0% | 5.8% | 0.0% | 233 | $16 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $50 | Flash ORB 0.25, GotobiFix EURJPY 0.16, Overnight Bias ORB 0.27 | $49.50 | 0.49% | 99.6% | 63.3% | 0.0% | 40.4% | 0.0% | 213 | $96 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $75 | Flash ORB 0.38, GotobiFix EURJPY 0.24, Overnight Bias ORB 0.40 | $74.28 | 0.74% | 99.8% | 91.2% | 0.2% | 85.0% | 0.0% | 165 | $181 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $100 | Flash ORB 0.51, GotobiFix EURJPY 0.32, Overnight Bias ORB 0.54 | $99.66 | 1.00% | 99.6% | 96.2% | 0.7% | 93.8% | 1.1% | 130 | $232 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $150 | Flash ORB 0.76, GotobiFix EURJPY 0.48, Overnight Bias ORB 0.81 | $149.17 | 1.49% | 98.1% | 95.5% | 4.2% | 93.7% | 11.7% | 90 | $299 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $12 | Flash ORB 0.04, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.03, Tokyo Coil 0.01 | $17.30 | 0.17% | 99.8% | 65.4% | 0.0% | 32.2% | 0.0% | 221 | $114 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $25 | Flash ORB 0.09, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.06, Tokyo Coil 0.03 | $27.03 | 0.27% | 100.0% | 85.2% | 0.0% | 54.4% | 0.0% | 211 | $200 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $38 | Flash ORB 0.14, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.09, Tokyo Coil 0.05 | $36.75 | 0.37% | 100.0% | 94.3% | 0.0% | 80.9% | 0.0% | 193 | $264 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $50 | Flash ORB 0.19, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, Tokyo Coil 0.07 | $46.48 | 0.47% | 100.0% | 97.5% | 0.0% | 92.4% | 0.0% | 171 | $259 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $75 | Flash ORB 0.28, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.18, Tokyo Coil 0.11 | $65.28 | 0.65% | 100.0% | 99.0% | 0.0% | 97.6% | 0.0% | 141 | $270 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $100 | Flash ORB 0.38, Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, Tokyo Coil 0.14 | $92.96 | 0.93% | 100.0% | 99.9% | 0.1% | 99.7% | 0.5% | 91 | $336 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $150 | Flash ORB 0.57, Gold X9 (Low) 0.03, GotobiFix EURJPY 0.36, Tokyo Coil 0.22 | $141.11 | 1.41% | 94.6% | 89.4% | 10.6% | 86.0% | 41.6% | 63 | $383 |

## End-to-end plan with the funded switch

| Phase book | Phase target | Funded book | Funded target | Both phases | Eval breach | Payout | Conditional payout | Funded breach | Days |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 4-sleeve | $75 | no gold | $100 | 97.9% | 0.9% | 96.4% | 98.5% | 0.6% | 119 |
| 4-sleeve | $75 | no gold, 3-sleeve | $100 | 98.0% | 0.7% | 96.6% | 98.6% | 1.0% | 119 |
| 4-sleeve | $75 | with gold | $100 | 97.7% | 1.1% | 96.8% | 99.1% | 0.6% | 117 |
| X9 + OBR pair | $50 | no gold | $100 | 99.1% | 0.0% | 98.3% | 99.2% | 0.5% | 119 |
| X9 + OBR pair | $50 | no gold, 3-sleeve | $100 | 99.5% | 0.0% | 98.5% | 99.1% | 1.2% | 119 |
| X9 + OBR pair | $50 | with gold | $100 | 99.6% | 0.0% | 99.0% | 99.4% | 0.4% | 116 |
| 3-sleeve (no index) | $50 | no gold | $100 | 93.2% | 0.0% | 88.7% | 95.1% | 0.4% | 165 |
| 3-sleeve (no index) | $50 | no gold, 3-sleeve | $100 | 94.0% | 0.0% | 89.6% | 95.3% | 0.7% | 165 |
| 3-sleeve (no index) | $50 | with gold | $100 | 95.0% | 0.0% | 91.7% | 96.6% | 0.3% | 161 |

Recommended: **X9 + OBR pair** at USD 50 through Phase 1-2, then **no gold** at USD 100 when funded (98.3% first payout, 0.5% funded breach).


## Selected allocations

| Stage | Book | Target | Lots | Actual risk | Both phases / payout | Eval breach |
|---|---|---:|---|---:|---:|---:|
| Phase 1-2 | 4-sleeve | $75 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.18, GotobiFix USDJPY 0.18, Open Drive 0.49 | $65.70 | 97.9% / 96.2% | 1.0% |
| Phase 1-2 | X9 + OBR pair | $50 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.40 | $44.26 | 99.4% / 98.6% | 0.0% |
| Phase 1-2 | 3-sleeve (no index) | $50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.16, GotobiFix USDJPY 0.16 | $42.97 | 94.1% / 86.6% | 0.0% |
| Funded | no gold | $100 | Flash ORB 0.38, GotobiFix EURJPY 0.24, Tokyo Coil 0.14, Overnight Bias ORB 0.40 | $97.62 | 97.9% / 0.7% | – |
| Funded | no gold, 3-sleeve | $100 | Flash ORB 0.51, GotobiFix EURJPY 0.32, Overnight Bias ORB 0.54 | $99.66 | 97.5% / 1.1% | – |
| Funded | with gold | $100 | Flash ORB 0.38, Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, Tokyo Coil 0.14 | $92.96 | 99.8% / 0.5% | – |

Machine-readable allocation for the EA set files: [ea_allocation.json](ea_allocation.json).
