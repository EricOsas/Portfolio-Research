# Flash ORB (MT5) — 14:30 UTC target-candle breakout

| Field | Value |
|---|---|
| File | `FlashTriggerORB.mq5` + `StrategyEngine.mqh` / `ExecutionRuntime.mqh` / `ChartVisuals.mqh` / `ADXPane.mq5` |
| Model | M15 target candle at **14:30 UTC**, breakout confirmed by a completed M15 close |
| Direction | **long only** |
| Defaults | stop = target low, target = close + 3 × (close − target low), 1 entry per UTC date |
| Trail | absolute points: activate at +70 points, follow the best completed M1 high − 25 points |
| News | News Guard v2.0 inputs; red-impact blackout on USD by default |

---

## 1. What it trades

The 14:30–14:45 UTC M15 candle is the day's *trigger*: the EA stores its high and low once those 15
M1 minutes are complete. A later completed M15 candle that closes **strictly above the target high**
confirms that the move is real rather than a wick, and the EA buys the next tick. The target candle's
low is the initial stop — the same level that would invalidate the breakout read.

Because the trigger is anchored in UTC minutes, it is independent of the broker's server hour: the
clock adapter converts the fixed UTC instant, so the candle is 14:30 UTC in London and in New York
DST alike, and the signal does not drift when a broker changes its offset.

## 2. Entry, stop and target

* **Entry:** market buy on the first tick after a completed M15 close above `flashTargetHigh`.
* **Initial stop:** `flashTargetLow` (the target candle's low), one stop per position.
* **Target:** `signal close + 3 × (signal close − target low)` — a measured 3:1 extension of the
  breakout candle, not a fixed R multiple of the stop distance.
* **Trail:** once the trade is +70 index points from the fill, the stop follows the best completed M1
  high minus 25 points, never loosening. The ratchet uses completed M1 bars only, so an intrabar wick
  cannot drag the stop.
* **One entry per UTC date; no retry.** After the first entry (win or loss) the EA waits for the next
  UTC date. Positions are not force-flattened at the session end on CFDs.
* **Risk guards:** `SkipSetupsAboveRiskBudget` with `RiskBudgetUsd` refuses setups whose initial
  stop-and-cost risk exceeds the cash cap; `AllowMinimumOneLot` decides whether a sub-minimum budget
  is rounded up to the broker's minimum or skipped.

## 3. Inputs

| Input | Default | Meaning |
|---|---|---|
| `EnableTrading` | `true` | Allow new entries; open trades stay managed when off. |
| `UseFixedSize` | `true` | Size by fixed lots instead of the risk budget. |
| `FixedLots` | `1.0` | Lots per trade when fixed sizing is on. |
| `RiskMoney` | `250.0` | Cash risk per trade in account currency; 0 = risk %. |
| `AllowMinimumOneLot` | `true` | Take the broker minimum when the budget is below it. |
| `SkipSetupsAboveRiskBudget` | `false` | Skip setups whose initial risk exceeds the cash cap. |
| `RiskBudgetUsd` | `250.0` | Cash cap per trade when the skip flag is on. |
| `CommissionPerLot` | `7.0` | Fallback round-turn commission per lot. |
| `SlippagePoints` | `3` | Allowed slippage per side, in points. |
| `News_Impact` | `NEWS_RED_ONLY` | Minimum impact that blocks entries. |
| `News_Window` | `NEWS_WINDOW_10` | Blackout width around a release. |
| `News_Block_Modification` | `true` | Pause stop changes during the blackout. |
| `News_Flatten_Before` | `false` | Close before the release instead of only blocking entries. |
| `ShowVisuals` | `true` | Draw the trigger levels, markers and info panel. |
| `WriteTradeLog` | `false` | Write a decision and trade log. |

`ADXPane.mq5` is the ADX(14) pane the chart panel reads; the signal does not depend on it.

## 4. Reference run

Export: `trades/mt5/MT5 FlashORB Trades.xlsx` (IC Markets demo, 2020.01.01–2026.11.28).

| Metric | Value |
|---|---:|
| Round trips | 2,560 |
| Net profit | +9,259.47 |
| Daily profit factor | 1.25 |
| Max drawdown | 1,123.31 |
| Daily Sharpe (252) | 1.21 |
| Positive days | 55.8 % |

The curve is one trade a day at fixed 1.0 lot, so the dollar total is modest; the value of the system
in a book is its shallow drawdown and its independence from the gold sleeves.

## 5. Limitations

1. **Long only.** A downside break is not traded, by design; the model is a continuation filter for
   upside momentum, not a symmetric breakout system.
2. **One attempt per day.** A stop-out ends the day; there is no re-entry or same-day retry.
3. **UTC anchor.** The trigger is defined in UTC, so the structural 14:30 candle is stable across
   brokers, but a broker with a missing 14:30–14:45 block skips the day instead of guessing.
4. **No overnight flat.** On CFDs the position can be carried past the cash close; the stop and the
   point trail remain the only exits.
5. **Clock dependency.** If the server→UTC mapping cannot be proven the EA refuses new entries.
