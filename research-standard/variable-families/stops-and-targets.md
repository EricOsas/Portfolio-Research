# Stops, Targets and Exit Variables

A stop is a bet on how much you are willing to lose; a target is a bet on how much the market will give. Both must be defined before you know the result, or the backtest is just a story you tell yourself.

| Variable ID | Definition | Research notes |
|---|---|---|
| STOP.FIXED_DISTANCE | Initial stop at a fixed instrument-native distance | Record tick size, price basis and rounding. |
| STOP.ATR_MULTIPLE | Initial stop based on ATR | Freeze period, timeframe, smoothing, sampling bar and multiplier. |
| STOP.SWING_STRUCTURE | Initial stop beyond a confirmed swing | Define swing confirmation and lookback without future leakage. |
| STOP.SIGNAL_INVALIDATION | Stop at hypothesis invalidation | Define invalidation price and gap handling. |
| TARGET.FIXED_DISTANCE | Fixed target distance | Define order type, price basis and rounding. |
| TARGET.R_MULTIPLE | Target based on initial risk | Initial R must be frozen at entry. |
| TARGET.STRUCTURE | Target at predeclared structure | Define level selection and tie-breaking. |
| EXIT.TIME_STOP | Exit after elapsed bars/time | Define whether measured from signal, order or fill. |
| EXIT.SIGNAL_REVERSAL | Exit on opposite signal | Define signal timing and same-bar precedence. |
| EXIT.SESSION_CLOSE | Force exit at session boundary | Define timezone, DST, holidays and cutoff. |
