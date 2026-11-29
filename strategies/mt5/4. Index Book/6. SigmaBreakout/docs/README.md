# Sigma ORB (MT5) — N3/1.7 mean-deviation band breakout

| Field | Value |
|---|---|
| File | `SigmaBreakout.mq5` + `StrategyEngine.mqh` / `ExecutionRuntime.mqh` / `ChartVisuals.mqh` / `ADXPane.mq5` |
| Model | M30 completed-bar band breakout, RTH 09:30–16:00 ET |
| Band | mean of the last `N_Sigma` sessions at the same slot, widened by `BandMult` × mean absolute deviation |
| Defaults | `N_Sigma=3`, `BandMult=1.7`, fixed 1.0 lot, stop `SlPct=0` (virtual/flip exit) |
| Direction | long and short, one position, same-side retry allowed |
| News | News Guard v2.0 inputs; red-impact blackout on USD by default |

---

## 1. What it trades

The index spends most of the session inside the range it has recently accepted, and a close outside
the band built from that range is treated as a change of regime rather than a one-tick wick. For each
intraday time slot the EA takes the closes of the same slot on the previous `N_Sigma` sessions and
computes their mean and mean absolute deviation (MAD). The traded band is

```
upper = mean + BandMult * MAD
lower = mean - BandMult * MAD
```

MAD is used instead of standard deviation so a single gap day does not widen the band for weeks. The
signal is evaluated only on a *completed* M30 bar inside the RTH window (`09:30–16:00` New York), so a
bar that is still forming cannot trigger an entry.

## 2. Entry and exits

* **Entry:** market order when the completed M30 close is above `upper` (buy) or below `lower` (sell).
* **Flip / stop:** an opposite-band breach closes the position and may open the mirror trade; with
  `SlPct=0` there is no fixed-percentage stop and the band itself is the stop.
* **Session cutoff:** everything is flat at `15:44` New York, before the cash close, so no position is
  carried into the auction or overnight.
* **Retry:** one same-side retry per day after a losing stop, capped at two attempts.
* **Trail:** an M1 R-step ratchet — once the trade earns the step, the stop advances on completed M1
  bars and never loosens.
* **Take profit:** optional R-multiple target; with the shipped defaults the trade lives until the band
  flips or the session cutoff.

## 3. Sizing and costs

`UseFixedSize=true` ships with `FixedLots=1.0`. With fixed sizing off, `RiskMoney` is cash risk per
trade in account currency; when it is 0 the risk-percentage path is used. `RiskBudgetUsd` caps the
initial risk when `SkipSetupsAboveRiskBudget` is on. `CommissionPerLot` is the fallback round-turn cost
used by the research sizing, and `SlippagePoints` is passed to the order request.

## 4. Inputs

| Input | Default | Meaning |
|---|---|---|
| `EnableTrading` | `true` | Allow new entries; open trades stay managed when off. |
| `SlPct` | `0.0` | Synthetic stop distance in %; 0 = no stop, band flip or session exit. |
| `UseFixedSize` | `true` | Size by fixed lots instead of the risk budget. |
| `FixedLots` | `1.0` | Lots per trade when fixed sizing is on. |
| `RiskMoney` | `250.0` | Cash risk per trade in account currency; 0 = risk %. |
| `SkipSetupsAboveRiskBudget` | `false` | Skip setups whose initial risk exceeds the cash cap. |
| `RiskBudgetUsd` | `250.0` | Cash cap per trade when the skip flag is on. |
| `N_Sigma` | `3` | Prior RTH sessions used for each band slot. |
| `BandMult` | `1.7` | Band width in mean absolute deviations. |
| `CommissionPerLot` | `7.0` | Fallback round-turn commission per lot. |
| `SlippagePoints` | `3` | Allowed slippage per side, in points. |
| `News_Impact` | `NEWS_RED_ONLY` | Minimum impact that blocks entries. |
| `News_Window` | `NEWS_WINDOW_10` | Blackout width around a release. |
| `News_Flatten_Before` | `false` | Close before the release instead of only blocking entries. |
| `ShowVisuals` | `true` | Draw band levels, markers and the info panel. |
| `WriteTradeLog` | `false` | Write a decision and trade log. |

`ADXPane.mq5` is the ADX(14) pane `ChartVisuals.mqh` reads for the panel; no entry decision depends
on it.

## 5. Reference run

Export: `trades/mt5/MT5 SigmaORB Trades.xlsx` (IC Markets demo, 2020.01.01–2026.11.28).

| Metric | Value |
|---|---:|
| Round trips | 4,298 |
| Net profit | +9,281.31 |
| Daily profit factor | 1.10 |
| Max drawdown | 4,010.45 |
| Daily Sharpe (252) | 0.55 |
| Positive days | 51.3 % |

The dollar figures are small relative to the band's trade count because the shipped run is fixed-lot
1.0; the strategy's contribution to a book comes from its low correlation, not from leverage.

## 6. Limitations

1. **Band parameters are static.** A regime change widens the true range before the past-session band
   catches up, so the first days of a new volatility regime are the weakest.
2. **No target by default.** A favourable move can round-trip back to the band; the session cutoff is
   the only guaranteed exit.
3. **Clock dependency.** The RTH window is New York wall time resolved through the shared clock
   adapter; if the mapping cannot be proven the EA refuses to trade rather than guessing.
4. **One instrument per chart**, no cross-asset hedging and no position adoption beyond its own magic.
