# Tradeify $50,000 Growth futures

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


**Status: simulation only.** No Tradeify account is held, so this folder models the Growth rules with nothing deployed.

- [Account rules and assumptions](reports/account_rules.json)
- [Monte Carlo results](reports/monte_carlo_evaluation_funded_payout.csv)
- [Methodology](../methodology.md)
- [Book rankings](reports/book_rankings.csv)
- [Book recommendations](reports/book_recommendations.md)
- [Recovery-mode scenarios](reports/recovery_mode.csv)
- [Intraday MAE / soft-DLL stress](reports/mae_soft_dll_stress.csv)
- [Stage sizing in whole contracts](reports/stage_sizing.md)
- [Stage sizing data](reports/stage_sizing.csv)

The model uses normalized daily R-multiples and a 5-trading-day block bootstrap aligned to complete Monday-Friday weeks. Each simulation uses 5,000 paths over 252 trading days. Growth evaluation has no consistency rule. At least one trade per complete Monday-Friday week is required during evaluation and funded trading. Funded payouts require 35% consistency, five winning days above $150, a $53,000 balance and the microscalping test. Whole-micro sizing uses at least one micro per active sleeve and a four-mini concurrent cap; effective risk after minimum sizing is shown. One micro per sleeve is already about 1% of the $50k account and roughly 4R from the $2,000 trail, so size is set by the broker minimum and the drawdown, not by the four-mini cap. [Stage sizing in whole contracts](reports/stage_sizing.md) enumerates the allocations.

## Important limits

- The source exports are closed-trade records, not a complete tick-by-tick account equity path.
- The initial $1,250 soft daily-loss limit is modeled as a closed-PnL clip; after the funded balance reaches $53,000, the model applies the official $2,000 DLL from the next session. Intraday trigger timing, overshoot and trade sequence remain unknown. The EOD trailing drawdown is modeled from daily closes; NT8 MAE is a separate diagnostic.
- NT8 MAE stacks same-entry-day adverse excursions across active sleeves; it is not a synchronized intraday equity replay.
- Timestamps remain as exported. The firm's timezone/session boundaries are not reconstructed.
- Strategy execution, native exits and stop behavior are not changed.
- Recovery curves are balance-only. The $53,000 target does not enforce payout consistency, five $150 winning days or payout processing.
- Treat results as historical scenario estimates, not promises.

## Charts

![Challenge-to-payout probability](charts/challenge_to_payout_probability.png)

![Drawdown breach probability](charts/drawdown_breach_probability.png)

![Recovery probability](charts/recovery_probability.png)


![Evaluation drawdown breach probability](charts/evaluation_breach_probability.png)
![Intraday MAE / soft-DLL stress](charts/mae_soft_dll_stress.png)
![Recovery to $53,000 balance (payout eligibility not enforced)](charts/recovery_payout_threshold_probability.png)

