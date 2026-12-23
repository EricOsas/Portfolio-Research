# Risk, Sizing and Execution Variables

Execution is where a beautiful backtest meets the broker. Model the real costs, the real fills and the real size limits, or your edge is a spreadsheet fantasy.

| Variable ID | Definition | Research notes |
|---|---|---|
| SIZE.FIXED_QUANTITY | Fixed lots/contracts/units | Record contract multiplier and lot/quantity constraints. |
| SIZE.FIXED_RISK | Quantity from declared cash/percentage risk | Requires stop distance, point value, conversion and rounding. |
| SIZE.VOLATILITY_ADJUSTED | Size scaled by volatility | Define target volatility, cap/floor and lookback. |
| SIZE.MAX_EXPOSURE | Maximum simultaneous exposure | Define gross/net, instrument correlation and account scope. |
| EXEC.ORDER_TYPE | Market/limit/stop/stop-limit | Define trigger and fill semantics per platform. |
| EXEC.SPREAD_COST | Spread/commission model | Identify source and whether spread is already in bars/fills. |
| EXEC.SLIPPAGE | Slippage model | Predeclare baseline and sensitivity; never infer from desired results. |
| EXEC.GAP_FILL | Gap-through-stop/target handling | Define fill price and available data resolution. |
