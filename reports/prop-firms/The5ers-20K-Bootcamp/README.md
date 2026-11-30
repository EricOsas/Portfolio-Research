# The5ers $20,000 Bootcamp

- [Account rules and assumptions](reports/account_rules.json)
- [Monte Carlo results](reports/monte_carlo_challenge_payout.csv)
- [Methodology](../methodology.md)
- [Book rankings](reports/book_rankings.csv)
- [Book recommendations](reports/book_recommendations.md)
- [Recovery-mode scenarios](reports/recovery_mode.csv)
- [Stage sizing with real lot floors](reports/stage_sizing.md)
- [Stage sizing data](reports/stage_sizing.csv)
- [Payout-cadence frontier](reports/cadence_plan.csv)
- [Pre-configured EA set files](../../../set-files/The5ers-20K-Bootcamp/README.md)

The model uses normalized daily R-multiples and a 5-trading-day block bootstrap aligned to complete Monday-Friday weeks. Each simulation uses 5,000 paths over 252 trading days. Risk ladder is USD 10–100 total book risk per trade, allocated equally across sleeves. That ladder is a continuous-sizing idealization: it does not enforce broker minimum lots. At 0.01 lot Gold X9 (Low) already risks about USD 9.90 per trade (0.20% of the $5k Step 1), so the real stage risk is set by that floor, not by the ladder. [Stage sizing with real lot floors](reports/stage_sizing.md) models the book with minimum-lot floors, the mid-account switch to the funded book, and per-sleeve percent sizing; [underlying CSV](reports/stage_sizing.csv). MT5 cash flows are divided by traded volume before the R unit is calibrated, so balance-compounding exports (Gold X9, Tokyo Coil) enter at per-lot risk.

The base-risk ladder is a comparison grid, not a deployment plan: a flat USD 25 book needs 12R + 24R + 36R to clear the three steps because the target grows with the balance, which takes about 300 trading days at these books' ~0.23R/day. The 252-day horizon therefore reports most flat-risk paths as unfunded rather than failed (0.1% evaluation breach).

## The scaled plan

The deployable answer is in [stage sizing](reports/stage_sizing.md): risk is a percentage of the *stage balance*, so each 6% step takes the same number of days instead of three times longer on every step. The recommended book is seven sleeves (Gold X9 (Low), GotobiFix EURJPY and USDJPY, Flash ORB, Tokyo Coil, Open Drive, Overnight Bias ORB) at 0.30% per sleeve, which is USD 15 per sleeve on Step 1, USD 30 on Step 2, USD 45 on Step 3, then the no-gold funded book at 0.15% of USD 20,000 (USD 30 per sleeve). Simulated result: 76.4% reach funded, 23.6% evaluation breach, 3.1% funded breach, 75.9% first payout, median 68 trading days (~3.1 months) to the first withdrawal, and about 5 withdrawals a year once funded.

The two-month cadence is priced in the same table: 0.70%/sleeve gives a 40-trading-day median first payout, but the evaluation breach rises to 52% and only 48% of paths ever pay. The three-step 6%/5% structure, not the book, sets that floor; a two-month first payout is a ~50/50 account, and the 2-step Moneta account is the cheaper route to that cadence.

## Important limits

- The source exports are closed-trade records, not a complete tick-by-tick account equity path.
- Evaluation has no daily loss limit, so only the 5% static per-step maximum loss can fail a step. The funded account adds a 3% daily pause, modeled as a closed-PnL clip: intraday trigger timing and overshoot are not visible in the exports, and the 5% funded scale-up ladder is not modeled.
- MT5 RBE entry/exit legs use exact-volume matching where possible and FIFO fallback because the Deals export has no position IDs.
- Timestamps remain as exported. The firm's timezone/session boundaries are not reconstructed.
- Strategy execution, native exits and stop behavior are not changed.
- Recovery curves are balance-only; The5ers recovery measures return to the funded $20,000 initial balance above the static 4% floor, not payout eligibility.
- Treat results as historical scenario estimates, not promises.

## Charts

![Challenge-to-payout probability](charts/challenge_to_payout_probability.png)

![Drawdown breach probability](charts/drawdown_breach_probability.png)

![Recovery probability](charts/recovery_probability.png)


