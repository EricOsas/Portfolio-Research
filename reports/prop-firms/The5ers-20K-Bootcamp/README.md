# The5ers $20,000 Bootcamp

- [Account rules and assumptions](reports/account_rules.json)
- [Monte Carlo results](reports/monte_carlo_challenge_payout.csv)
- [Methodology](../methodology.md)
- [Book rankings](reports/book_rankings.csv)
- [Book recommendations](reports/book_recommendations.md)
- [Recovery-mode scenarios](reports/recovery_mode.csv)
- [Stage sizing with real lot floors](reports/stage_sizing.md)
- [Stage sizing data](reports/stage_sizing.csv)
- [Pre-configured EA set files](../../../set-files/The5ers-20K-Bootcamp/README.md)
- [Week 1 live vs backtest](live/2026-12-06-week1-live-vs-backtest.md)
- [Week 1 model audit](live/2026-12-06-week1-model-audit.md)

The model uses normalized daily R-multiples and a 5-trading-day block bootstrap aligned to complete Monday-Friday weeks. Each simulation uses 5,000 paths over 252 trading days. Risk ladder is USD 10–100 total book risk per trade, allocated equally across sleeves. That ladder is a continuous-sizing idealization: it does not enforce broker minimum lots. At 0.01 lot Gold X9 (Low) already risks about USD 9.90 per trade (0.20% of the $5k Step 1), so the real stage risk is set by that floor, not by the ladder. [Stage sizing with real lot floors](reports/stage_sizing.md) models the book with minimum-lot floors, the mid-account switch to the funded book, and per-sleeve percent sizing; [underlying CSV](reports/stage_sizing.csv). MT5 cash flows are divided by traded volume before the R unit is calibrated, so balance-compounding exports (Gold X9, Tokyo Coil) enter at per-lot risk.

## The scaled plan

The deployable answer is in [stage sizing](reports/stage_sizing.md): risk is a percentage of the
*stage balance*, so each 6% step takes the same number of days instead of three times longer on
every step. The book is seven sleeves (Gold X9 (Low), GotobiFix EURJPY and USDJPY, Flash ORB,
Tokyo Coil, Open Drive, Overnight Bias ORB), then the no-gold funded book at 0.15% of USD 20,000
(USD 30 per sleeve).

**The shipped pack is 0.15% per sleeve** (USD 7.50 on Step 1, USD 15 on Step 2, USD 22.50 on
Step 3): 97.0% reach funded, 3.0% evaluation breach, 2.0% funded breach, 96.1% first payout,
median 109 trading days (~5.0 months) to the first withdrawal, ~USD 236 per payout cycle. The
realised book 1R is USD 52.78 / 96.03 / 151.49 / 116.86 because Gold X9 sits on the 0.01-lot
floor. The 0.30% pack this replaced (USD 15 / 30 / 45) was 76.4% / 23.6% / 3.1% / 75.9% at a
68-day median: ~23 days faster and one evaluation account in four lost. That frontier is
[cadence_plan.csv](reports/cadence_plan.csv); every row is a choice, and 0.15 is the one the
account is run at.

The two-month cadence is priced in the same table: 0.70%/sleeve gives a 40-trading-day median first
payout, but the evaluation breach rises to 52% and only 48% of paths ever pay. The three-step
6%/5% structure, not the book, sets that floor; a two-month first payout is a ~50/50 account, and
the 2-step Moneta account is the cheaper route to that cadence.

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


