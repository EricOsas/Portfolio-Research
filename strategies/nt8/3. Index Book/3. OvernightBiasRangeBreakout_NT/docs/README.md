# Overnight Bias Range Breakout (NinjaTrader 8)

| Field | Value |
|---|---|
| File | `OvernightBiasRangeBreakoutNT8.cs` |
| Model | overnight-range bias, then breakout of the 08:30–08:45 CT range |
| Gate | completed M15 close after 09:00 CT, ADX filter |
| Attempts | at most two per day: one same-side retry after a losing stop |
| Exits | ATR stop, R target, session management |

---

## 1. What it trades

The overnight range already contains the market's answer to the Asian and European sessions. Where
the 08:30 Central (09:30 New York) open prints inside that range is the bias: an open in the upper
third favours the long side, the lower third the short side, and the middle is a no-trade zone.

The trigger is the break of the first fifteen minutes after that open (08:30–08:45 CT), confirmed by a
completed M15 candle closing after 09:00 CT. The ADX gate keeps the EA out of flat, directionless
tape where a 15-minute break is mostly noise.

## 2. Entry and exits

* **Bias:** classify the 08:30 CT open against the overnight range into upper third / middle / lower
  third; only the outer thirds are tradable.
* **Signal:** completed M15 close beyond the 08:30–08:45 CT range in the bias direction, after 09:00 CT.
* **Risk:** ATR-based stop; R-multiple target; one same-side retry after a losing stop, capped at two
  attempts per day.
* **Management:** owned-position protection — the EA only manages positions carrying its own tag.

## 3. Parameters

| Parameter | Meaning |
|---|---|
| `EnableTrading` | Allow new entries; open trades stay managed when off. |
| `RiskMoney` | Cash risk per trade including costs. |
| `UseFixedSize` / `FixedContracts` | Fixed contract quantity instead of the dollar risk budget. |
| `CommissionPerContract` | Round-trip commission fallback until NT supplies real charges. |
| `SlippagePoints` | Cost reserve per side in 0.01 price units. |
| `BlockOpposingExposure` | Reject opposing index positions or pendings across visible NT8 accounts. |
| `ShowVisuals`, `WriteTradeLog` | Chart levels/markers and decision logging. |

## 4. Reference run

Export: `trades/nt8/NinjaTrader OvernightBiasRB Trades.csv` (2020.02.12–2026.10.30).

| Metric | Value |
|---|---:|
| Round trips | 673 |
| Net profit | +267,560.72 |
| Daily profit factor | 1.71 |
| Max drawdown | 14,851.56 |
| Daily Sharpe (252) | 1.88 |
| Positive days | 57.6 % |

## 5. Limitations

1. **Bias, not certainty.** An open in the upper third can still break down; the stop and the retry cap
   are the risk control, not the bias.
2. **Two attempts only.** A second stop-out ends the day even if a third, cleaner setup appears.
3. **Clock and session dependency.** The 08:30 CT open and the 09:00 CT confirmation are exchange-wall
   facts; running the EA on a different session template changes the statistics.
4. **Port parity.** The NT8 build mirrors the MT5 model; agreement on shared data is expected, so it
   is not independent out-of-sample evidence.
