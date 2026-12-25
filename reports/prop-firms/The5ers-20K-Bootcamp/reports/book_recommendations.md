# The5ers $20k Bootcamp — book ranking

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Base comparison risk: USD 25 requested total risk per book trade.

Book selection uses training-only challenge/funded scores. All one-to-four-sleeve combinations are evaluated on the later validation sample; the validation-best row is shown separately as a diagnostic, not selected as the winner.
The funded-stage book is the highest training-funded-score book among the ten best training challenge books, so it is a book that can realistically reach funding.

This ranking holds one dollar risk per book trade across all three steps, so it compares
books like-for-like; it is not the deployment sizing. The account is deployed by scaling
risk with the stage balance (percentage x current balance), which keeps every 6% step the
same length instead of 12R, 24R and 36R. See [stage sizing](stage_sizing.md) for the
schedule and the payout-cadence frontier.

## Challenge candidate
- **funded_book_1** (Flash ORB + Gold X9 (Low) + GotobiFix USDJPY + Tokyo Coil)
  - Challenge-to-payout: 2.6%
  - Reach funded: 16.1%
  - Evaluation hard-breach rate: 0.1%
  - Funded hard-breach rate (conditional on funding): 0.0%
  - Median trading days to Step 1 pass: 50.0
  - Median trading days through all evaluation steps: 228.0
  - Median trading days to first The5ers payout: 239.0
  - Expected first The5ers payout across all paths: USD 4.59
  - Median The5ers payout on successful paths: USD 171.93

## RBE-excluded challenge sensitivity
- **funded_book_1** (Flash ORB + Gold X9 (Low) + GotobiFix USDJPY + Tokyo Coil)
  - Challenge-to-first-reward: 2.6%
  - Reach funded: 16.1%
  - Evaluation hard-breach rate: 0.1%
  - Funded hard-breach rate (conditional on funding): 0.0%

## Holdout validation leader (diagnostic only)
- **Gold ORB (RBE) + Gold X9 (Low)** (Gold ORB (RBE) + Gold X9 (Low))
  - Challenge-to-payout: 85.7%
  - Reach funded: 91.2%
  - Evaluation hard-breach rate: 6.1%

## Funded candidate
- **funded_book_1** (Flash ORB + Gold X9 (Low) + GotobiFix USDJPY + Tokyo Coil)
  - Conditional first-payout rate: 16.3%
  - Funded hard-breach rate (conditional on funding): 0.0%
  - Approximate 90-trading-day funded survival: 100.0%
  - Mean payout count over the horizon: 0.03
  - Median trading days to first The5ers payout: 239.0

### Challenge candidate risk ladder
Monthly PnL uses 21-trading-day blocks. P10 is the 10th-percentile month; P90 monthly DD is the 90th-percentile within-month peak-to-trough drawdown. The 252-day DD is the 95th-percentile full-path drawdown.
| Requested risk | Effective risk | Pass | Evaluation breach | Challenge-to-payout | Funded breach | 90-day survival | Median payout days | Expected first payout | Mean monthly PnL | P10 monthly PnL | P90 monthly DD | P95 252d max DD |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| $10 | $10 | 0.0% | 0.0% | 0.0% | 0.0% | nan% | — | $0.00 | — | — | — | — |
| $25 | $25 | 16.1% | 0.1% | 2.6% | 0.0% | 100.0% | 239 | $4.59 | $122 | $-7 | $94 | $214 |
| $50 | $50 | 92.2% | 2.6% | 81.6% | 0.0% | 100.0% | 185 | $171.91 | — | — | — | — |
| $100 | $100 | 83.4% | 16.5% | 83.0% | 2.4% | 98.8% | 102 | $232.08 | — | — | — | — |

## Expected account attempts before first payout
- Challenge pass probability: 16.1%.
- First-payout probability after funding with the selected funded book: 16.3%.
- Approximate payout probability per challenge start when switching to the selected funded book: 2.6%.
- Expected challenge accounts started per first payout: 38.17.
- Expected failed evaluation accounts before first payout: 32.03.
- Expected funded accounts entered per first payout: 6.14.
- Expected failed funded accounts before first payout: 5.14.
- Approximate combined hard-breach probability per challenge start: 0.1%.
These are geometric-repeat estimates. They assume each new account repeats the same probabilities; they are not a guarantee and do not include account fees.

## Near-floor recovery
Gold X9 (Low) + GotobiFix EURJPY at USD 12.50 risk per book trade: recovery probability 95.1%, breach probability 1.3%.

The5ers recovery is balance-only and targets return to the funded $20,000 initial balance above the static 4% loss floor; the 3% daily pause is modeled as a closed-PnL clip, and payout eligibility is not modeled in recovery paths.

These are simulated candidates, not live-deployment approvals. Use the full risk ladder and rule assumptions in the CSV/JSON reports.