# Sigma ORB (NinjaTrader 8) — N3/1.7 band breakout

| Field | Value |
|---|---|
| File | `SigmaBreakoutNT8.cs` |
| Model | M30 completed-bar band breakout, RTH 09:30–16:00 ET |
| Band | mean of the prior `NSigmaDays` sessions at the same slot ± `BandMultiplier` × mean absolute deviation |
| Defaults | `NSigmaDays=3`, `BandMultiplier=1.7`, `SlPct=0`, `FixedLot=1` |
| Reference | RTH open (optional prior completed M30 VWAP) |

---

## 1. What it trades

For each intraday slot the EA takes the same slot's closes on the previous `NSigmaDays` sessions and
builds a band from their mean and mean absolute deviation. A completed M30 close outside that band is
treated as a regime signal rather than a wick, and the EA trades in the direction of the break. MAD is
used instead of standard deviation so a single gap day does not widen the band for weeks.

The reference price is the RTH open by default; `UseVwapReference` switches it to the prior completed
M30 VWAP, which the active N3/1.7 candidate leaves **off**.

## 2. Entry and exits

* **Entry:** market order when a completed M30 close is above the upper band (long) or below the lower
  band (short), inside RTH.
* **Stop:** `SlPct=0` means no protective stop by default — the band flip is the exit. A non-zero `SlPct`
  adds a percentage stop.
* **Session cutoff:** flat before the cash close, so nothing is carried into the auction.
* **Retry:** same-side retry after a losing stop, capped at two attempts.

## 3. Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `EnableTrading` | `true` | Allow new entries. |
| `InstanceId` | — | Unique within the same strategy/account/instrument. |
| `NSigmaDays` | `3` | Prior sessions per band slot. |
| `BandMultiplier` | `1.7` | Band width in mean absolute deviations. |
| `UseVwapReference` | `false` | Prior completed M30 VWAP instead of the RTH open. |
| `SlPct` | `0` | Percentage stop; 0 = off. |
| `FixedLot` | `1` | Contracts when the stop is off (fixed sizing). |
| `RiskPct` | — | Risk % of net liquidation when variable sizing is used. |
| `FixedRiskUsd` | `0` | Fixed risk per trade; 0 = use `RiskPct`. |
| `InitialSizingEquity` | — | Sizing equity fallback for the Strategy Analyzer. |

## 4. Reference run

Export: `trades/nt8/NinjaTrader SigmaORB Trades.csv` (2020.01.08–2026.10.30).

| Metric | Value |
|---|---:|
| Round trips | 1,066 |
| Net profit | +422,052.24 |
| Daily profit factor | 1.53 |
| Max drawdown | 34,422.48 |
| Daily Sharpe (252) | 1.80 |
| Positive days | 58.2 % |

## 5. Limitations

1. **Fixed-lot reference run.** The shipped defaults trade one contract regardless of account size,
   so the dollar figures are not a risk-parity result; variable sizing must be re-run for a book.
2. **Static band.** A regime change widens the true range before the past-session band catches up.
3. **No protective stop by default.** The band flip is the exit; a fast gap through it is the tail risk.
4. **Port parity.** This NT8 build mirrors the MT5 model; shared-data agreement is expected, not
   independent evidence.
