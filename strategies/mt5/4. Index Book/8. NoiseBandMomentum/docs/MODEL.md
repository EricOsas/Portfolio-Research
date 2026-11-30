# NoiseBandMomentum — two models, one core rule

| Field | Value |
|---|---|
| File | `NoiseBandMomentum.mq5` (shell, version 1.16) |
| Modules | `StrategyEngine.mqh` (model table, session, signal, sizing), `ExecutionRuntime.mqh` (orders, exits, news guard) |
| Magic | `260601` |
| Models | `InpModel=0` NASDAQ / USTEC · `InpModel=1` DAX 40 |
| Timeframe | decided by the model (H1 for NASDAQ, M30 for DAX); the chart timeframe is irrelevant |
| Instruments | the chart symbol; the EA selects nothing in Market Watch |
| Direction | long and short, symmetric |
| Positions | at most one per symbol, one entry per session day, no pyramiding |
| News filter | red-impact blackout on USD (default), configurable or off |
| Visuals | `ChartVisuals.mqh` — dashboard, noise band, checkpoints and the last three sessions of trades, switched by `ShowVisuals` |

---

## 1. The core rule

After the cash open an index does not instantly choose a direction: it wanders inside a **noise band**
whose width grows with the square root of elapsed time, because that is how a random walk's dispersion
grows. A move that stays inside the band is noise; a move that leaves it is information, and the model
bets it continues into the session close rather than reversing.

The band is measured in current volatility (ATR), not in points, so `k` means the same thing on the
NASDAQ index and on the DAX, in a quiet week and around a CPI print. Both models share exactly this
rule and differ only in the parameter block applied by `NBMModelApply()`:

```
ATR       = ATR(atrPeriod) on the model timeframe, read at shift 1
move      = (close(K) - close(1 + K)) / ATR      # close(1+K) = last close before the open
threshold = round_to_0.05( k * sqrt(K) )

move >  threshold  -> buy
move < -threshold  -> sell
otherwise          -> no trade
```

`close(K)` is the close of the K-th model candle after the open, and `close(1+K)` is the candle that
straddles (or immediately precedes) the open, so the reference never drifts with `K`. Equality is not a
signal. The threshold is rounded to 0.05 ATR (`MathRound(x*20)/20`) so the decision is reproducible
rather than sitting on a floating-point knife edge.

## 2. The two models

| | NASDAQ (`InpModel=0`) | DAX 40 (`InpModel=1`) |
|---|---|---|
| Session (wall clock) | 09:30–16:00 **New York** | 09:00–17:30 **Central European** |
| Candle | H1 (`PERIOD_H1`) | M30 (`PERIOD_M30`) |
| Checkpoints `K` | 1 … 4 | 3 … 8 |
| Band `k` | 1.4 | 0.8 |
| ATR period | 28 | 14 |
| Initial stop | 2.0 ATR | 2.0 ATR |
| Take profit | 2 R (fixed) | none |
| Max holding time | 10 H1 bars | none (session close only) |
| Trailing | disabled | disabled |
| Entries per day | 1 | 1 |
| Model name logged | `NASDAQ 09:30-16:00 NY` | `DAX 09:00-17:30 CET` |

Both models resolve their session through the clock adapter rather than a server hour: NASDAQ in New
York wall time, DAX in Central European wall time (its own DST rule), so neither session drifts in the
weeks when the US and the EU change clocks on different dates. The DAX model deliberately ignores the
first hour (K1–K2): the opening auction and the first half hour are noise by construction, and the
band is judged from the third half hour, carried to the close with no target and no time stop.

## 3. Exits

On every tick, in this priority order:

1. **Session close.** Flat when the model's wall clock reaches the close minute (16:00 NY / 17:30 CET)
   or when the position's session date differs from today's. Nothing is carried overnight.
2. **Maximum holding time** — NASDAQ only: flat after 10 H1 bars. DAX has no time stop; its session
   close already bounds the trade.
3. **Take profit** — NASDAQ only: fixed at 2 R, where 1 R is the initial stop distance.
4. **Trailing stop** — implemented but disabled in both presets (`trailAtr = 0`), so the stop stays
   where the entry put it. `InpTrailSeconds` throttles modifications for a future preset that enables
   it; with trailing off, the input has no effect.

Stops and targets are broker-side. The EA never widens a stop and never adds to a position.

## 4. Sizing

```
risk_cash    = balance * InpRiskPercent / 100
loss_per_lot = |OrderCalcProfit(ORDER_TYPE_BUY, sym, 1.0, ask, ask - stopDist)|
lots         = floor(min(risk_cash / loss_per_lot, VOLUME_MAX) / VOLUME_STEP) * VOLUME_STEP
```

`OrderCalcProfit` prices the loss in the account's own currency, so sizing is correct on USD, EUR and
cent accounts without a denomination factor. If the platform cannot price the synthetic close, the
EA falls back to `stopDist / tickSize * tickValue` and sizes from that loss instead. If the computed size is below `SYMBOL_VOLUME_MIN`,
`InpAllowMinLotOverride` decides once for the EA: `true` takes the broker minimum and logs
`MIN_LOT_OVERRIDE … lots=… estimatedRisk=… intendedRisk=…`; `false` drops the signal and logs
`RISK_BELOW_MIN_LOT …`.

## 5. Inputs

| Input | Default | Meaning |
|---|---|---|
| `InpModel` | `0` | `0` = NASDAQ 09:30–16:00 NY (H1); `1` = DAX 09:00–17:30 CET (M30). Every other parameter of the rule comes from this choice. |
| `InpRiskPercent` | `1.0` | Risk per trade as a percentage of **balance**. |
| `InpAllowMinLotOverride` | `true` | `true`: take the broker minimum when the budget is below it and log the real risk; `false`: skip the signal. |
| `InpMagic` | `260601` | Ownership tag. |
| `InpSlippage` | `30` | Maximum deviation in points. |
| `InpTrailSeconds` | `300` | Minimum seconds between trailing modifications (unused while `trailAtr = 0`). |
| `News_Impact` | `NEWS_RED_ONLY` | Minimum impact that blocks entries (`NEWS_DISABLED` turns the guard off). |
| `News_Window` | `NEWS_WINDOW_10` | Blackout width around a release, in minutes. |
| `News_Flatten_Before` | `false` | Close the position before the release instead of only blocking entries. |
| `ShowVisuals` | `true` | Draw the dashboard, the noise band, the checkpoints and the last three sessions of trades. Off, and in a non-visual tester, the visuals cost nothing. |

Clock-mode inputs (`ClockMode`, `ManualDstRule`, `ManualBaseMinutes`, `TesterClockAnchor`,
`ClockEvidenceSymbol`) are shared by every EA in the book and documented in `AI-HANDOFF.md`.

## Chart visuals

`ChartVisuals.mqh` draws everything from the model in force, so the panel and the drawings follow
`InpModel` with no setting beyond `ShowVisuals`. The panel (top left) shows the model name and
model timeframe, the session clock with open–close and the K window, the geometry (`k`, ATR, stop,
target or "no TP", trail, time cap), the model-clock time with the next checkpoint, the session
reference and its ATR, the band at that checkpoint and the move in ATR against it, the owned
position with its open R, and the state (PRE-SESSION, ARMED FOR K*n*, IN TRADE, DONE FOR TODAY,
WINDOW OVER, SESSION CLOSED). Its collapse button hides the rows.

On the chart: the reference close is a dotted line; the noise band is drawn in K steps at
`reference ± threshold(K)·ATR` over each checkpoint segment; a dotted vertical line marks each
checkpoint close; tooltips carry the values. The band's ATR is the model ATR read on the bar before
the session start, so one session has one band; the rule itself reads the ATR of the checkpoint bar
for its threshold and stop, so a fast volatility rise can put the decision slightly outside the
drawn band. For owned trades (magic `InpMagic`, this symbol) the chart shows the entry line, the
entry-to-exit box, the initial stop and target lines and an entry arrow.

Only the current session and the two before it are scanned and drawn. A session's start bar is the
bar whose model-clock minute equals `(g_openMin / g_barMin) * g_barMin`, its reference is the close
of the bar before it, and band segment K spans `start + (K−1)·bar` to `start + K·bar`, stopping at
the session close. A session scan runs once per model candle, never per tick, and a new candle
rebuilds every object, so a session that has left the three-session window cannot leave drawings
behind.

With `ShowVisuals = false` — and in a tester run without visual mode — the visual update returns on
its first check: no object is created, no history is selected and no chart is redrawn. The visuals
cannot place, modify or close an order, and the rule runs exactly as it does with the switch on.

## 6. Restart and recovery

Per-symbol state that cannot be recovered from the position is persisted to terminal
`GlobalVariables`, keyed `NBM_<magic>_<symbol>_<field>`: the entry time (`entry`), 1 R (`risk`),
the best price (`best`), the trailing throttle (`trail`) and the day marker (`day`). The day marker
survives a restart so the same session cannot re-enter. A missing state after an upgrade rebuilds
entry time, risk and best price from the position and logs `NBM_STATE_NEW no saved state; re-armed
trailing at the entry price` — a one-time degradation, never silent.

A checkpoint is only considered when bar 1 is the bar immediately before the forming bar
(`iTime(0) - iTime(1) == PeriodSeconds`). After a data hole the newest closed bar can be hours old,
and the check returns 0 — no signal is evaluated, so the EA cannot enter outside the session. This
is the guard that caught the USTEC 2024.05.27 20:00-01:00 hole, which otherwise would have entered
checkpoint 7 at 18:00 New York.

## 7. Reference runs (the exports in `trades/mt5/`)

Both runs: IC Markets demo, 100 000 USD, 1 % risk, 2020.01.01–2026.11.28, M1 chart (the model
timeframe comes from `InpModel`), news guard off, `Model=1` OHLC. The requested window began
2019.01.01, but this broker's USTEC and DE40 history starts on 2020.01.01, so the runs cover the
history the terminal actually holds.

| Metric | USTEC (`InpModel=0`) | DE40 (`InpModel=1`) |
|---|---:|---:|
| Round trips | 793 | 1,189 |
| Net profit | +209,491.68 | +362,545.24 |
| Daily profit factor | 1.38 | 1.25 |
| Max drawdown | 24,672.53 | 60,484.30 |
| Net / max DD | 8.49 | 5.99 |
| Daily Sharpe (252) | 1.36 | 1.01 |
| Positive days | 52.2 % | 43.5 % |
| Positive years | 100 % | 85.7 % |
| Best / worst day | +6,220.88 / −3,133.20 | +28,137.38 / −4,771.17 |

Sources: `trades/mt5/MT5 NoiseBandMomentum Trades.xlsx` and
`trades/mt5/MT5 NoiseBandMomentum DE40 Trades.xlsx`; the daily figures above are recomputed by
`analysis/build_equity_reports.py` into `reports/mt5/reports/strategy_metrics.csv`. The presets that
reproduce the two runs are `docs/sets/NoiseBandMomentum_USTEC_NASDAQ.set` (`InpModel=0`) and
`docs/sets/NoiseBandMomentum_DE40_DAX.set` (`InpModel=1`); both pin the news guard off.

## 8. Limitations, stated plainly

1. **One model per chart.** `InpModel` selects a single asset's rule set; the EA never trades two
   assets from one instance. Run USTEC and DE40 as two charts (or two tester runs), each with its
   own preset and magic.
2. **The session depends on the clock being resolvable.** If the adapter cannot prove the
   server→UTC mapping it refuses to trade rather than guessing; in the tester the absolute base must
   be anchored (`TesterClockAnchor=AUTO`).
3. **Balance-based sizing.** Risk is recomputed from balance on every signal, so a winning streak
   increases size and a losing streak decreases it. Equity-based sizing is not implemented.
4. **No take profit on DAX.** The DAX trade lives until the session close or the stop; a large
   favourable excursion can be given back. That is the tested behaviour, not an oversight.
5. **News data is broker-side.** With `News_Impact` above `NEWS_DISABLED` the guard needs the
   terminal's economic calendar; in the tester the guard is inert, which is why the reference runs
   used `News_Impact=0`.

## 9. Change log

| Version | Change |
|---|---|
| 1.16 | Two models in one EA: the NASDAQ preset moved to H1 with a 2 R target (1.4·√K band, ATR 28, K1–K4), and the new DAX preset (0.8·√K band, ATR 14, K3–K8, M30, no target, no time stop) was added with its own EU clock. Session exits are now wall-clock facts of the model's clock. Checkpoint freshness guard and persisted day marker added. |
| 1.15 | News Guard v2.0 vocabulary (`News_Impact`, `News_Window`, `News_Flatten_Before`) and durable news-close state. |
| 1.10 | Split the single-file build into shell + `StrategyEngine.mqh` + `ExecutionRuntime.mqh`; no behaviour change. |
| 1.00 | First release (M30, single NASDAQ session). |
