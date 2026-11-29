# Flash ORB (NinjaTrader 8) — 14:30 UTC target-candle breakout

| Field | Value |
|---|---|
| File | `FlashTriggerOrbNT8.cs` |
| Model | M15 target candle at 14:30 UTC, breakout confirmed by a completed M15 close |
| Direction | long only |
| Defaults | stop at the target low, R-multiple target, one entry per UTC date |
| Sizing | fixed contracts or risk % of net liquidation |

---

## 1. What it trades

The 14:30–14:45 UTC M15 candle is the day's trigger: its high and low are stored once the 15 minutes
are complete. A later completed M15 close strictly above the trigger high confirms that the move is
real rather than a wick, and the EA buys. The trigger low is the invalidation level and the initial
stop; the target is an R multiple of that stop distance.

Anchoring the trigger in UTC minutes keeps the candle at the same instant on every broker's server
clock, so the setup does not drift when a broker changes its offset.

## 2. Entry and exits

* **Entry:** market buy on the first tick after a completed M15 close above the trigger high.
* **Stop:** the trigger candle's low.
* **Target:** R-multiple of the stop distance (`Take Profit (R multiple)`), default per the shipped
  template.
* **Trail:** after `Trail activation (points)`, the stop follows the best completed M1 high minus
  `Trail offset (points)`, never loosening — the same point ratchet as the MT5 build.
* **One entry per UTC date; no retry.** After the first entry the EA waits for the next date.
* **Size:** fixed contracts, or risk % of net liquidation; `SkipSetupsAboveRiskBudget` with a fixed
  dollar budget refuses setups above the cap when variable sizing is used.

## 3. Parameters

| Parameter | Meaning |
|---|---|
| `EnableTrading` | Allow new entries. |
| `InstanceId` | Unique within the same strategy/account/instrument. |
| `UseFixedContracts` / `FixedContracts` | Fixed contract quantity instead of the risk budget. |
| `RiskPercent` | Risk % of net liquidation when variable sizing is used. |
| `AllowMinimumOneContract` | Take the minimum when the budget is below one contract. |
| `SkipSetupsAboveRiskBudget` / `RiskBudgetUsd` | Optional cap on initial stop-plus-cost risk. |
| `RewardRisk` (`Take Profit (R multiple)`) | Target in R of the stop distance. |
| `Trail activation (points)` / `Trail offset (points)` | Absolute-point trail activation and distance. |
| `BlockOpposingExposure` | Reject opposing index positions or pendings across visible NT8 accounts. |
| `ShowVisuals`, `WriteTradeLog` | Chart levels/markers and decision logging. |
| `InitialSizingEquity` | Sizing equity fallback for the Strategy Analyzer. |

## 4. Reference run

Export: `trades/nt8/NinjaTrader FlashORB Trades.csv` (2020.01.02–2026.10.29).

| Metric | Value |
|---|---:|
| Round trips | 1,207 |
| Net profit | +182,897.48 |
| Daily profit factor | 1.27 |
| Max drawdown | 15,467.96 |
| Daily Sharpe (252) | 1.36 |
| Positive days | 56.3 % |

## 5. Limitations

1. **Long only.** Downside breaks are not traded, by design.
2. **One attempt per UTC date.** A stop-out ends the day.
3. **UTC anchor.** A broker with a missing 14:30–14:45 block skips the day instead of guessing.
4. **Port parity.** The NT8 build mirrors the MT5 model; agreement on shared data is expected, so it
   is not independent out-of-sample evidence.
