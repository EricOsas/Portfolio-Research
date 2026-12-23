# Strategy Variable Registry

A marketplace of reusable building blocks, not a shopping list you must buy from. Pick what fits the hypothesis, define it precisely, and leave the rest on the shelf. Nothing here is endorsed as profitable — each entry is just a well-defined idea waiting to be tested.

**Registry version:** 0.1.0  
**Status:** Initial catalogue; additive and agent-maintained.  
**Normative construction rules:** [VARIABLE-CONSTRUCTION.md](VARIABLE-CONSTRUCTION.md).

The registry is a marketplace of reusable variable definitions and templates. It does not imply that every variable belongs in every strategy or that any default is profitable.

## Families

| Family ID | Family | Examples | Family file |
|---|---|---|---|
| ENTRY | Entry and signal definition | Trigger confirmation, breakout buffer, retest, signal expiry | [entry.md](variable-families/entry.md) |
| STOP | Initial risk and stop placement | Fixed distance, ATR, swing, structural invalidation | [stops-and-targets.md](variable-families/stops-and-targets.md) |
| TARGET | Profit target and exit objective | Fixed target, R multiple, structure, dynamic target | [stops-and-targets.md](variable-families/stops-and-targets.md) |
| TRAIL | Trailing and position management | Break-even, fixed trail, ATR trail, swing trail, partial exit | [trailing-and-management.md](variable-families/trailing-and-management.md) |
| FILTER | Market condition filters | Trend, volatility, momentum, volume, spread, news proxy | [filters.md](variable-families/filters.md) |
| SESSION | Time and session behaviour | Session window, opening range, day filters, forced close | [session-and-frequency.md](variable-families/session-and-frequency.md) |
| FREQUENCY | Trade frequency and re-entry | Max trades, cooldown, re-entry, consecutive-loss pause | [session-and-frequency.md](variable-families/session-and-frequency.md) |
| SIZE | Position sizing and risk | Fixed quantity, fixed risk, volatility-adjusted, caps | [risk-and-execution.md](variable-families/risk-and-execution.md) |
| EXEC | Execution assumptions | Order type, entry offset, spread, slippage, fill policy | [risk-and-execution.md](variable-families/risk-and-execution.md) |
| EXIT | Non-target exit conditions | Signal reversal, time stop, session close, invalidation | [stops-and-targets.md](variable-families/stops-and-targets.md) |

## Initial variable catalogue

| Variable ID | Name | Family | Candidate semantics | Maturity |
|---|---|---|---|---|
| ENTRY.BREAKOUT_BUFFER | Breakout buffer | ENTRY | Offset beyond trigger level, in instrument ticks/points | PROPOSED |
| ENTRY.RETEST_REQUIRED | Retest requirement | ENTRY | Require a return to a defined trigger zone before entry | PROPOSED |
| ENTRY.CONFIRMATION | Entry confirmation | ENTRY | Close, intrabar touch, consecutive bars or other explicit confirmation | PROPOSED |
| STOP.FIXED_DISTANCE | Fixed stop distance | STOP | Fixed instrument-native distance | PROPOSED |
| STOP.ATR_MULTIPLE | ATR stop multiple | STOP | Stop distance derived from a frozen ATR definition and multiplier | PROPOSED |
| STOP.SWING_STRUCTURE | Swing-structure stop | STOP | Stop beyond a specified confirmed swing/structure | PROPOSED |
| STOP.SIGNAL_INVALIDATION | Signal invalidation stop | STOP | Stop at the level that invalidates the entry hypothesis | PROPOSED |
| TARGET.FIXED_DISTANCE | Fixed target distance | TARGET | Fixed instrument-native target distance | PROPOSED |
| TARGET.R_MULTIPLE | R-multiple target | TARGET | Target expressed as multiple of initial risk | PROPOSED |
| TARGET.STRUCTURE | Structural target | TARGET | Target at a predeclared market structure level | PROPOSED |
| TRAIL.BREAK_EVEN | Break-even activation | TRAIL | Move stop to entry or defined offset after a trigger | PROPOSED |
| TRAIL.FIXED_DISTANCE | Fixed-distance trail | TRAIL | Trail behind favourable price by a fixed distance | PROPOSED |
| TRAIL.ATR | ATR trailing stop | TRAIL | Trail using a frozen ATR calculation and multiplier | PROPOSED |
| TRAIL.SWING | Swing trailing stop | TRAIL | Trail behind confirmed swing structure | PROPOSED |
| TRAIL.PARTIAL_EXIT | Partial exit | TRAIL | Close a declared fraction at a defined condition | PROPOSED |
| FILTER.TREND | Trend filter | FILTER | Directional regime from a declared indicator/structure | PROPOSED |
| FILTER.VOLATILITY | Volatility filter | FILTER | Volatility regime or range threshold | PROPOSED |
| FILTER.MOMENTUM | Momentum filter | FILTER | Direction/strength threshold | PROPOSED |
| FILTER.SPREAD | Spread filter | FILTER | Maximum permitted spread under source price semantics | PROPOSED |
| SESSION.WINDOW | Session window | SESSION | Allowed entry/management window with timezone and DST rules | PROPOSED |
| SESSION.DAY_FILTER | Day filter | SESSION | Explicit weekday/session exclusion | PROPOSED |
| FREQ.MAX_TRADES | Maximum trades | FREQUENCY | Maximum entries per declared period | PROPOSED |
| FREQ.COOLDOWN | Re-entry cooldown | FREQUENCY | Minimum elapsed bars/time after a trade or exit | PROPOSED |
| SIZE.FIXED_QUANTITY | Fixed quantity | SIZE | Constant lots/contracts/units | PROPOSED |
| SIZE.FIXED_RISK | Fixed risk sizing | SIZE | Quantity derived from declared cash/percentage risk and stop distance | PROPOSED |
| SIZE.VOLATILITY_ADJUSTED | Volatility-adjusted size | SIZE | Quantity scaled using a frozen volatility measure | PROPOSED |
| EXEC.ORDER_TYPE | Entry order type | EXEC | Market, limit, stop or stop-limit with precise trigger semantics | PROPOSED |
| EXEC.SPREAD_COST | Spread/cost model | EXEC | Source-aware spread and commission assumptions | PROPOSED |
| EXEC.SLIPPAGE | Slippage model | EXEC | Predeclared slippage model or sensitivity range | PROPOSED |
| EXIT.TIME_STOP | Time-based exit | EXIT | Exit after a fixed elapsed time or bar count | PROPOSED |
| EXIT.SIGNAL_REVERSAL | Signal reversal exit | EXIT | Exit on a precisely defined opposite/reversal signal | PROPOSED |
| EXIT.SESSION_CLOSE | Session close exit | EXIT | Force close at declared session/time boundary | PROPOSED |

## Maturity meanings

- **PROPOSED:** defined in the registry but not yet supported by sufficient completed research.
- **RESEARCH-USED:** used in one or more recorded strategy research spaces; not a general endorsement.
- **SUPPORTED:** implementation semantics and applicability have been reviewed and demonstrated in the stated scope. Not a profitability claim.
- **RETIRED:** no longer recommended for new work; retained for traceability and migration.

A variable's maturity is not a strategy validation verdict. Support is scoped to specific data, instruments, resolutions and runtimes.
