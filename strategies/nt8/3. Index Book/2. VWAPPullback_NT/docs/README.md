# VWAP Pullback (NinjaTrader 8) — opening-range break, VWAP reclaim

| Field | Value |
|---|---|
| File | `VWAPPullbackNT8.cs` |
| Model | long-only opening-range breakout, then a session-VWAP pullback and reclaim |
| Filter | ADX(14) must be above 20 and non-rising |
| Entry cadence | one trade per day |
| Exits | ATR stop, R-multiple target, confirmed breakeven, stepped trail |

---

## 1. What it trades

The morning breakout sets the day's direction; the trade is not taken on the break itself but on the
first disciplined pullback to the session VWAP that then reclaims. That sequence — break, retrace,
reclaim — is the model's whole thesis: it filters out breakouts that were already exhausted at the
first print and only pays for the ones where the VWAP held as support.

The ADX gate (`> 20`, non-rising) is a trend-quality condition, not a directional one: a falling ADX
during the pullback is accepted, a rising one is not, because the pullback is supposed to be a pause
inside an established trend.

## 2. Entry and exits

* **Opening range:** the first 30 one-minute bars after the cash open define `RangeHigh` / `RangeLow`
  (`RangeReady`), and the session VWAP is accumulated from the same start.
* **Signal:** price breaks above the range high, trades back to the VWAP, and a completed bar closes
  back above it while the ADX gate holds. One entry per day; the setup is consumed when it fires.
* **Stop:** ATR-based initial stop from the entry.
* **Target:** R-multiple target (the NT8 parameter exposes the R multiple).
* **Breakeven:** once the trade has earned the configured R, the stop moves to the entry plus costs.
* **Trail:** stepped trail in R after the target-approach stage; the stop never loosens.

## 3. Parameters

| Parameter | Meaning |
|---|---|
| `EnableTrading` | Allow new entries; open trades stay managed when off. |
| `RiskMoney` | Cash risk per trade including costs. |
| `UseFixedSize` / `FixedContracts` | Fixed contract quantity instead of the dollar risk budget. |
| `CommissionPerContract` | Round-trip commission fallback until NT supplies the account's real charges. |
| `SlippagePoints` | Cost reserve per side in 0.01 price units (25 = one NQ tick). |
| `ShowVisuals` | Draw levels, markers and the info panel. |
| `BlockOpposingExposure` | Reject opposing index positions or pendings across visible NT8 accounts. |
| `WriteTradeLog` | Write decision and trade logs. |

## 4. Reference run

Export: `trades/nt8/NinjaTrader VWAPPullback Trades.csv` (2020.01.03–2026.10.29).

| Metric | Value |
|---|---:|
| Round trips | 657 |
| Net profit | +65,920.48 |
| Daily profit factor | 1.30 |
| Max drawdown | 9,701.44 |
| Daily Sharpe (252) | 0.96 |
| Positive days | 50.4 % |

## 5. Limitations

1. **Long only.** Downside breaks are not traded; the model is a continuation filter, not a symmetric
   system.
2. **One shot per day.** A stop-out ends the day; there is no retry or re-entry.
3. **Session definition is exchange-time based.** The opening range and VWAP start assume the cash
   session of the traded index; a different session template changes the setup.
4. **Port parity.** This is the NT8 port of the MT5 model; the MT5 folder documents the same rule and
   the two are expected to agree trade for trade on identical data, not to be independent evidence.
