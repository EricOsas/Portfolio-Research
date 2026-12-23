# Trailing Stops and Position Management

Trailing stops feel like free money until you measure them. Treat every trail, break-even and partial exit as a research variable with its own trial count, and compare it honestly against doing nothing.

| Variable ID | Definition | Research notes |
|---|---|---|
| TRAIL.BREAK_EVEN | Move stop to entry or offset after activation | Define trigger, offset, timing and whether activation is intrabar or bar-close. |
| TRAIL.FIXED_DISTANCE | Follow favourable price at fixed distance | Define high-water/low-water tracking and update frequency. |
| TRAIL.ATR | Trail using ATR distance | Freeze ATR calculation and update cadence. |
| TRAIL.SWING | Trail behind confirmed swing structure | Define swing confirmation and stop-update timing. |
| TRAIL.PARTIAL_EXIT | Close a fraction at a defined condition | Define fraction, trigger, rounding and remaining-position management. |
| TRAIL.MAX_HOLD | Maximum holding period | Define elapsed-time/bar count and session-crossing behaviour. |

A trailing stop is not assumed to improve risk. It is a research variable and must be compared against the baseline with realistic execution semantics.
