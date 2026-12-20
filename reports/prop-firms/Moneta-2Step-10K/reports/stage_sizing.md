# Moneta 2-Step stage sizing with real lot floors

Account USD 10,000. Phase 1 target 5% (USD 500), Phase 2 target 10% (USD 1,000), 4% daily loss (USD 400), 8% static maximum loss (USD 800), 3 profitable days of at least 0.5% (USD 50) per phase and per payout cycle, 88% split, USD 100 minimum payout, 14 calendar-day cycles approximated as 10 trading days. The funded 2% same-symbol floating-loss trigger and the 5+5 minute news window are not modeled (closed-trade exports only).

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
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $12 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.03, GotobiFix USDJPY 0.03, Open Drive 0.08 | $19.14 | 0.19% | 99.9% | 76.4% | 0.0% | 41.3% | 0.0% | 218 | $148 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $25 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.06, GotobiFix USDJPY 0.06, Open Drive 0.16 | $28.37 | 0.28% | 99.9% | 92.5% | 0.0% | 78.0% | 0.0% | 194 | $237 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $38 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.09, GotobiFix USDJPY 0.09, Open Drive 0.24 | $37.61 | 0.38% | 100.0% | 96.1% | 0.0% | 90.4% | 0.0% | 170 | $250 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, GotobiFix USDJPY 0.12, Open Drive 0.32 | $46.85 | 0.47% | 100.0% | 97.7% | 0.1% | 94.7% | 0.0% | 147 | $249 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $75 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.18, GotobiFix USDJPY 0.18, Open Drive 0.49 | $65.70 | 0.66% | 99.5% | 97.9% | 1.0% | 96.0% | 1.8% | 120 | $289 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $100 | Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, GotobiFix USDJPY 0.24, Open Drive 0.65 | $94.07 | 0.94% | 96.4% | 90.0% | 10.0% | 86.7% | 28.5% | 79 | $345 |
| 4-sleeve | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive | $150 | Gold X9 (Low) 0.03, GotobiFix EURJPY 0.36, GotobiFix USDJPY 0.36, Open Drive 0.98 | $141.30 | 1.41% | 87.8% | 70.4% | 29.6% | 62.1% | 82.1% | 51 | $342 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $12 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.10 | $16.01 | 0.16% | 99.7% | 69.0% | 0.0% | 34.1% | 0.0% | 219 | $122 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $25 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.20 | $22.13 | 0.22% | 99.9% | 83.2% | 0.0% | 57.4% | 0.0% | 205 | $192 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $38 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.30 | $28.24 | 0.28% | 100.0% | 90.7% | 0.0% | 76.0% | 0.0% | 193 | $241 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $50 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.40 | $44.26 | 0.44% | 99.9% | 99.4% | 0.0% | 98.5% | 0.0% | 124 | $385 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $75 | Gold X9 (Low) 0.03, Overnight Bias ORB 0.61 | $66.99 | 0.67% | 98.9% | 98.1% | 1.9% | 97.0% | 7.8% | 90 | $471 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $100 | Gold X9 (Low) 0.05, Overnight Bias ORB 0.81 | $99.02 | 0.99% | 91.1% | 80.2% | 19.8% | 73.8% | 61.3% | 61 | $505 |
| X9 + OBR pair | Gold X9 (Low) + Overnight Bias ORB | $150 | Gold X9 (Low) 0.07, Overnight Bias ORB 1.22 | $143.89 | 1.44% | 82.3% | 62.5% | 37.5% | 50.6% | 94.6% | 44 | $463 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $12 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.04, GotobiFix USDJPY 0.04 | $18.17 | 0.18% | 99.9% | 69.1% | 0.0% | 35.7% | 0.0% | 216 | $119 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $25 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.08, GotobiFix USDJPY 0.08 | $26.44 | 0.26% | 100.0% | 84.2% | 0.0% | 62.5% | 0.0% | 204 | $181 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $38 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, GotobiFix USDJPY 0.12 | $34.71 | 0.35% | 100.0% | 90.5% | 0.0% | 77.8% | 0.0% | 190 | $224 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.16, GotobiFix USDJPY 0.16 | $42.97 | 0.43% | 99.9% | 94.1% | 0.0% | 85.8% | 0.0% | 175 | $261 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $75 | Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, GotobiFix USDJPY 0.24 | $69.41 | 0.69% | 96.7% | 89.4% | 10.4% | 85.4% | 20.5% | 105 | $337 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $100 | Gold X9 (Low) 0.03, GotobiFix EURJPY 0.32, GotobiFix USDJPY 0.32 | $95.85 | 0.96% | 94.6% | 87.0% | 13.0% | 82.1% | 38.3% | 77 | $410 |
| 3-sleeve (no index) | Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY | $150 | Gold X9 (Low) 0.05, GotobiFix EURJPY 0.48, GotobiFix USDJPY 0.48 | $148.72 | 1.49% | 84.6% | 65.7% | 34.3% | 54.6% | 91.2% | 50 | $407 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $12 | Flash ORB 0.04, GotobiFix EURJPY 0.03, Tokyo Coil 0.01, Overnight Bias ORB 0.05 | $10.46 | 0.10% | 0.0% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $25 | Flash ORB 0.09, GotobiFix EURJPY 0.06, Tokyo Coil 0.03, Overnight Bias ORB 0.10 | $23.24 | 0.23% | 31.8% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $38 | Flash ORB 0.14, GotobiFix EURJPY 0.09, Tokyo Coil 0.05, Overnight Bias ORB 0.15 | $36.03 | 0.36% | 98.0% | 18.8% | 0.0% | 2.4% | 0.0% | 239 | $6 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $50 | Flash ORB 0.19, GotobiFix EURJPY 0.12, Tokyo Coil 0.07, Overnight Bias ORB 0.20 | $48.81 | 0.49% | 99.6% | 62.5% | 0.0% | 38.2% | 0.0% | 218 | $96 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $75 | Flash ORB 0.28, GotobiFix EURJPY 0.18, Tokyo Coil 0.11, Overnight Bias ORB 0.30 | $73.72 | 0.74% | 99.9% | 92.5% | 0.1% | 84.9% | 0.1% | 170 | $220 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $100 | Flash ORB 0.38, GotobiFix EURJPY 0.24, Tokyo Coil 0.14, Overnight Bias ORB 0.40 | $97.62 | 0.98% | 99.8% | 97.8% | 0.4% | 95.1% | 0.7% | 136 | $262 |
| no gold | Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB | $150 | Flash ORB 0.57, GotobiFix EURJPY 0.36, Tokyo Coil 0.22, Overnight Bias ORB 0.61 | $148.70 | 1.49% | 98.6% | 96.9% | 2.8% | 95.6% | 7.5% | 92 | $334 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $12 | Flash ORB 0.06, GotobiFix EURJPY 0.04, Overnight Bias ORB 0.06 | $11.75 | 0.12% | 0.4% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $25 | Flash ORB 0.12, GotobiFix EURJPY 0.08, Overnight Bias ORB 0.13 | $24.12 | 0.24% | 57.0% | 0.0% | 0.0% | 0.0% | 0.0% | nan | $0 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $38 | Flash ORB 0.19, GotobiFix EURJPY 0.12, Overnight Bias ORB 0.20 | $37.14 | 0.37% | 98.3% | 24.4% | 0.0% | 5.6% | 0.0% | 233 | $16 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $50 | Flash ORB 0.25, GotobiFix EURJPY 0.16, Overnight Bias ORB 0.27 | $49.50 | 0.49% | 99.6% | 63.3% | 0.0% | 39.2% | 0.0% | 213 | $100 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $75 | Flash ORB 0.38, GotobiFix EURJPY 0.24, Overnight Bias ORB 0.40 | $74.28 | 0.74% | 99.8% | 91.2% | 0.2% | 83.6% | 0.0% | 168 | $205 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $100 | Flash ORB 0.51, GotobiFix EURJPY 0.32, Overnight Bias ORB 0.54 | $99.66 | 1.00% | 99.6% | 96.2% | 0.7% | 93.3% | 1.0% | 133 | $265 |
| no gold, 3-sleeve | Flash ORB + GotobiFix EURJPY + Overnight Bias ORB | $150 | Flash ORB 0.76, GotobiFix EURJPY 0.48, Overnight Bias ORB 0.81 | $149.17 | 1.49% | 98.1% | 95.5% | 4.2% | 93.6% | 11.3% | 93 | $340 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $12 | Flash ORB 0.04, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.03, Tokyo Coil 0.01 | $17.30 | 0.17% | 99.8% | 65.4% | 0.0% | 32.0% | 0.0% | 221 | $114 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $25 | Flash ORB 0.09, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.06, Tokyo Coil 0.03 | $27.03 | 0.27% | 100.0% | 85.2% | 0.0% | 54.2% | 0.0% | 211 | $201 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $38 | Flash ORB 0.14, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.09, Tokyo Coil 0.05 | $36.75 | 0.37% | 100.0% | 94.3% | 0.0% | 80.5% | 0.0% | 194 | $267 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $50 | Flash ORB 0.19, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.12, Tokyo Coil 0.07 | $46.48 | 0.47% | 100.0% | 97.5% | 0.0% | 92.1% | 0.0% | 171 | $267 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $75 | Flash ORB 0.28, Gold X9 (Low) 0.01, GotobiFix EURJPY 0.18, Tokyo Coil 0.11 | $65.28 | 0.65% | 100.0% | 99.0% | 0.0% | 97.4% | 0.0% | 142 | $285 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $100 | Flash ORB 0.38, Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, Tokyo Coil 0.14 | $92.96 | 0.93% | 100.0% | 99.9% | 0.1% | 99.7% | 0.5% | 93 | $360 |
| with gold | Flash ORB + Gold X9 (Low) + GotobiFix EURJPY + Tokyo Coil | $150 | Flash ORB 0.57, Gold X9 (Low) 0.03, GotobiFix EURJPY 0.36, Tokyo Coil 0.22 | $141.11 | 1.41% | 94.6% | 89.4% | 10.6% | 85.9% | 41.5% | 64 | $406 |
| gold + OBR | Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $12 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.05, GotobiFix EURJPY 0.03, Tokyo Coil 0.01 | $17.75 | 0.18% | 99.9% | 71.6% | 0.0% | 34.6% | 0.0% | 218 | $126 |
| gold + OBR | Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $25 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.10, GotobiFix EURJPY 0.06, Tokyo Coil 0.03 | $27.26 | 0.27% | 100.0% | 91.1% | 0.0% | 65.8% | 0.0% | 205 | $241 |
| gold + OBR | Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $38 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.15, GotobiFix EURJPY 0.09, Tokyo Coil 0.05 | $36.78 | 0.37% | 100.0% | 97.5% | 0.0% | 89.3% | 0.0% | 182 | $290 |
| gold + OBR | Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $50 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.20, GotobiFix EURJPY 0.12, Tokyo Coil 0.07 | $46.29 | 0.46% | 100.0% | 99.4% | 0.0% | 96.5% | 0.0% | 160 | $288 |
| gold + OBR | Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $75 | Gold X9 (Low) 0.01, Overnight Bias ORB 0.30, GotobiFix EURJPY 0.18, Tokyo Coil 0.11 | $65.32 | 0.65% | 100.0% | 99.8% | 0.0% | 99.3% | 0.0% | 130 | $296 |
| gold + OBR | Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $100 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.40, GotobiFix EURJPY 0.24, Tokyo Coil 0.14 | $92.58 | 0.93% | 100.0% | 100.0% | 0.0% | 100.0% | 0.2% | 86 | $388 |
| gold + OBR | Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $150 | Gold X9 (Low) 0.03, Overnight Bias ORB 0.61, GotobiFix EURJPY 0.36, Tokyo Coil 0.22 | $141.15 | 1.41% | 99.9% | 99.6% | 0.4% | 99.4% | 2.9% | 63 | $505 |
| gold + Flash + OBR | Flash ORB + Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $12 | Flash ORB 0.03, Gold X9 (Low) 0.01, Overnight Bias ORB 0.04, GotobiFix EURJPY 0.02, Tokyo Coil 0.01 | $18.06 | 0.18% | 99.9% | 70.2% | 0.0% | 33.7% | 0.0% | 220 | $123 |
| gold + Flash + OBR | Flash ORB + Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $25 | Flash ORB 0.07, Gold X9 (Low) 0.01, Overnight Bias ORB 0.08, GotobiFix EURJPY 0.04, Tokyo Coil 0.02 | $26.86 | 0.27% | 100.0% | 87.2% | 0.0% | 54.8% | 0.0% | 211 | $216 |
| gold + Flash + OBR | Flash ORB + Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $38 | Flash ORB 0.11, Gold X9 (Low) 0.01, Overnight Bias ORB 0.12, GotobiFix EURJPY 0.07, Tokyo Coil 0.04 | $38.38 | 0.38% | 100.0% | 97.3% | 0.0% | 86.0% | 0.0% | 191 | $307 |
| gold + Flash + OBR | Flash ORB + Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $50 | Flash ORB 0.15, Gold X9 (Low) 0.01, Overnight Bias ORB 0.16, GotobiFix EURJPY 0.09, Tokyo Coil 0.05 | $47.19 | 0.47% | 100.0% | 98.9% | 0.0% | 95.5% | 0.0% | 168 | $292 |
| gold + Flash + OBR | Flash ORB + Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $75 | Flash ORB 0.22, Gold X9 (Low) 0.01, Overnight Bias ORB 0.24, GotobiFix EURJPY 0.14, Tokyo Coil 0.08 | $66.86 | 0.67% | 100.0% | 99.8% | 0.0% | 99.3% | 0.0% | 135 | $290 |
| gold + Flash + OBR | Flash ORB + Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $100 | Flash ORB 0.30, Gold X9 (Low) 0.02, Overnight Bias ORB 0.32, GotobiFix EURJPY 0.19, Tokyo Coil 0.11 | $97.09 | 0.97% | 100.0% | 100.0% | 0.0% | 99.9% | 0.1% | 88 | $373 |
| gold + Flash + OBR | Flash ORB + Gold X9 (Low) + Overnight Bias ORB + GotobiFix EURJPY + Tokyo Coil | $150 | Flash ORB 0.45, Gold X9 (Low) 0.03, Overnight Bias ORB 0.49, GotobiFix EURJPY 0.28, Tokyo Coil 0.17 | $146.56 | 1.47% | 97.1% | 93.6% | 6.4% | 91.8% | 26.0% | 62 | $446 |

## End-to-end plan with the funded switch

| Phase book | Phase target | Funded book | Funded target | Both phases | Eval breach | Payout | Conditional payout | Funded breach | Days |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 4-sleeve | $75 | no gold | $100 | 97.9% | 0.9% | 96.1% | 98.2% | 0.6% | 120 |
| 4-sleeve | $75 | no gold, 3-sleeve | $100 | 98.0% | 0.7% | 96.2% | 98.1% | 0.9% | 121 |
| 4-sleeve | $75 | with gold | $100 | 97.7% | 1.1% | 96.7% | 98.9% | 0.6% | 118 |
| 4-sleeve | $75 | gold + OBR | $100 | 97.8% | 0.9% | 97.0% | 99.2% | 0.2% | 116 |
| 4-sleeve | $75 | gold + Flash + OBR | $100 | 97.6% | 1.1% | 96.5% | 99.0% | 0.0% | 118 |
| X9 + OBR pair | $50 | no gold | $100 | 99.6% | 0.0% | 98.5% | 98.9% | 0.7% | 123 |
| X9 + OBR pair | $50 | no gold, 3-sleeve | $100 | 99.4% | 0.0% | 97.9% | 98.5% | 1.3% | 122 |
| X9 + OBR pair | $50 | with gold | $100 | 99.7% | 0.0% | 99.0% | 99.3% | 0.4% | 116 |
| X9 + OBR pair | $50 | gold + OBR | $100 | 99.6% | 0.0% | 99.1% | 99.5% | 0.1% | 116 |
| X9 + OBR pair | $50 | gold + Flash + OBR | $100 | 99.4% | 0.0% | 98.9% | 99.5% | 0.1% | 116 |
| 3-sleeve (no index) | $50 | no gold | $100 | 94.2% | 0.0% | 88.5% | 94.0% | 0.2% | 167 |
| 3-sleeve (no index) | $50 | no gold, 3-sleeve | $100 | 94.5% | 0.0% | 88.5% | 93.6% | 0.6% | 167 |
| 3-sleeve (no index) | $50 | with gold | $100 | 94.2% | 0.0% | 90.2% | 95.8% | 0.2% | 161 |
| 3-sleeve (no index) | $50 | gold + OBR | $100 | 93.9% | 0.0% | 90.4% | 96.3% | 0.1% | 163 |
| 3-sleeve (no index) | $50 | gold + Flash + OBR | $100 | 94.5% | 0.0% | 90.8% | 96.1% | 0.0% | 161 |

Recommended: **X9 + OBR pair** at USD 50 through Phase 1-2, then **gold + OBR** at USD 100 when funded (99.1% first payout, 0.1% funded breach).

### Gold X9 in the funded book

Gold X9 (Low) stays in the funded book. Owner decision 2026-12-20 after the sleeve
comparison in `live/2026-12-20-gold-x9-decision.md`: X9 (Low) has the best PF (2.55)
and mean R (0.396) of the catalogue, and the funded gold books beat the no-gold book
on first payout and breach. Open-model caveat: the 2% same-symbol floating-loss
trigger is not visible to a closed-trade bootstrap. X9 (Low) ran up to 15 same-side
XAUUSD legs (2 of 723 days >= 11 legs); at 0.02 lots 11 legs = USD 218 open risk >
the USD 200 trigger, at 0.01 lots the peak is USD 148. Watch the ladder count daily.


## Selected allocations

| Stage | Book | Target | Lots | Actual risk | Both phases / payout | Eval breach |
|---|---|---:|---|---:|---:|---:|
| Phase 1-2 | 4-sleeve | $75 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.18, GotobiFix USDJPY 0.18, Open Drive 0.49 | $65.70 | 97.9% / 96.0% | 1.0% |
| Phase 1-2 | X9 + OBR pair | $50 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.40 | $44.26 | 99.4% / 98.5% | 0.0% |
| Phase 1-2 | 3-sleeve (no index) | $50 | Gold X9 (Low) 0.01, GotobiFix EURJPY 0.16, GotobiFix USDJPY 0.16 | $42.97 | 94.1% / 85.8% | 0.0% |
| Funded | no gold | $100 | Flash ORB 0.38, GotobiFix EURJPY 0.24, Tokyo Coil 0.14, Overnight Bias ORB 0.40 | $97.62 | 97.2% / 0.7% | – |
| Funded | no gold, 3-sleeve | $100 | Flash ORB 0.51, GotobiFix EURJPY 0.32, Overnight Bias ORB 0.54 | $99.66 | 97.0% / 1.0% | – |
| Funded | with gold | $100 | Flash ORB 0.38, Gold X9 (Low) 0.02, GotobiFix EURJPY 0.24, Tokyo Coil 0.14 | $92.96 | 99.8% / 0.5% | – |
| Funded | gold + OBR | $100 | Gold X9 (Low) 0.02, Overnight Bias ORB 0.40, GotobiFix EURJPY 0.24, Tokyo Coil 0.14 | $92.58 | 100.0% / 0.2% | – |
| Funded | gold + Flash + OBR | $100 | Flash ORB 0.30, Gold X9 (Low) 0.02, Overnight Bias ORB 0.32, GotobiFix EURJPY 0.19, Tokyo Coil 0.11 | $97.09 | 100.0% / 0.1% | – |

Machine-readable allocation for the EA set files: [ea_allocation.json](ea_allocation.json).
