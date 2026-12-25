# The5ers $20,000 Bootcamp

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


**Status: live.** Phase 1 of the $20,000 Bootcamp is traded at 0.15% per sleeve across seven MT5 sleeves; the funded stage stays at 0.15%. The deployed sets are [set-files/The5ers-20K-Bootcamp/Phase-1](../../../set-files/The5ers-20K-Bootcamp/Phase-1/README.md), and the live-versus-model notes are under `live/`. Live chart inputs captured 2026-12-19 confirm the dial (RiskMoney 7.19 / 7.34 / 6.67 per sleeve = 0.14% of the $5,000 step; Gold sits on the 0.01-lot floor).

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
- [2026-12-07-vps-live-state](live/2026-12-07-vps-live-state.md)
- [2026-12-08-tokyocoil-10015-requote](live/2026-12-08-tokyocoil-10015-requote.md)
- [Week 2 live vs backtest](live/2026-12-14-week2-live-vs-backtest.md)
- [Week 3 live vs backtest](live/2026-12-15-week3-live-vs-backtest.md)
- [2026-12-20-gold-x9-funded-decision](live/2026-12-20-gold-x9-funded-decision.md)

The model uses normalized daily R-multiples and a 5-trading-day block bootstrap aligned to complete Monday-Friday weeks. Each simulation uses 5,000 paths over 252 trading days. Risk ladder is USD 10–100 total book risk per trade, allocated equally across sleeves. That ladder is a continuous-sizing idealization: it does not enforce broker minimum lots. At 0.01 lot Gold X9 (Low) already risks about USD 9.90 per trade (0.20% of the $5k Step 1), so the real stage risk is set by that floor, not by the ladder. [Stage sizing with real lot floors](reports/stage_sizing.md) models the book with minimum-lot floors, the mid-account switch to the funded book, and per-sleeve percent sizing; [underlying CSV](reports/stage_sizing.csv). MT5 cash flows are divided by traded volume before the R unit is calibrated, so balance-compounding exports (Gold X9, Tokyo Coil) enter at per-lot risk.

## The scaled plan

The deployable answer is in [stage sizing](reports/stage_sizing.md): risk is a percentage of the
*stage balance*, so each 6% step takes the same number of days instead of three times longer on
every step. The deployed book is seven sleeves (Gold X9 (Low), GotobiFix EURJPY and USDJPY,
Flash ORB, Tokyo Coil, Open Drive, Overnight Bias ORB) at 0.15% per sleeve through Steps 1-3, then
the no-gold funded book at 0.15% of USD 20,000 (USD 30 per sleeve). Simulated result: 97.0% reach
funded, 3.0% evaluation breach, 2.0% funded breach, 96.1% first payout, median 109 trading days
(~5.0 months) to the first withdrawal.

That dial is a policy choice, not the fastest acceptable point. The frontier in
[cadence_plan.csv](reports/cadence_plan.csv) shows 0.20%/sleeve at 91.8% reach funded and a 91-day
median, 0.25% at 85.4% and 78 days, 0.30% at 76.4% and 68 days, and 0.70% at 47.9% and 40 days.
Each step down the table buys roughly one day of cadence for about one point of breach
probability, so the two-month first payout is a ~50/50 account, not a better one. The three-step
6%/5% structure sets that floor; a 2-step account such as the Moneta $10k is the cheaper route to
a faster cadence.

At the broker minimum the dial is nearly physical on Step 1: 0.01 lot Gold X9 already risks about
USD 9.90, which is 0.198% of USD 5,000 by itself, so the percentage cannot be matched from below.
The shipped Phase-1 pack places 0.01 / 0.07 / 0.07 / 0.11 / 0.04 / 0.19 / 0.12 lots for a book 1R
of USD 52.78, i.e. about 1.06% of the step, or 0.15% per sleeve on average.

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


