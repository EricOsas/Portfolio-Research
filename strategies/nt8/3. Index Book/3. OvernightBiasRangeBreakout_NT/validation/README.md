# Overnight Bias Range Breakout validation

Current sources: `../OvernightBiasRangeBreakoutNT8.cs`; model and inputs: `../docs/README.md`.

## Current repair — 2026-10-08

The supplied 2026 report contains ten one-MNQ trades, all September 11–October 6. Fixed quantity bypasses the cash-risk sizing filter and its post-fill budget check; the code does not intentionally reduce the signal history in fixed mode. Both strategy and hosted ADX had explicitly requested only 60,000 M1 bars. With approximately 25 completed daily sessions required for ATR warmup, that cap is consistent with the observed late start. The CSV alone does not prove the exact loaded first-bar date or that no other rejection occurred.

All source requests now use the selected chart/Analyzer date range, without that bar-count cap. ETH, completed-bar confirmation, ATR/ADX rules, fixed-sizing semantics and execution protection remain intact. Provider history can still be unavailable. Load at least 45 calendar days before a period you intend to compare and filter the export to that period; more may be needed with sparse history.

The native public inputs are trading, cash/fixed sizing, costs, visuals, logs and the optional opposing-exposure blocker. Model rules and ownership remain internal. Active model/cost/source-recovery checks are under tests; the C# contract fixture is stored as `.cs.txt` so NinjaTrader cannot auto-compile it as a bot. Current compilation receipt is `BUILD_RECEIPT.txt`.

Old repair notes, generated executables and large/superseded compile logs were preserved at `C:/Users/Administrator/Documents/StrategyValidationArchive/2026-10-08/OvernightBiasRangeBreakout_NT`. The archive's SHA-256 manifest records retained files. The supplied CSV remains here unchanged. No new 2026 run or model tuning was performed.

Native Analyzer confirmation with the corrected build and date range remains pending. No replacement trade count or profitability claim is inferred from compilation. Chart/reconnect and broker lifecycle testing are independent gates.

## ADX display repair — 2026-10-09

The former hosted indicator saved a single most-recent published ADX and reused it during historical chart callbacks. When the strategy completed its source history before the indicator replayed chart bars, the entire plot showed the final value, hiding earlier threshold crossings. The entry filter uses the strategy's own WilderAdx instance, not this displayed plot.

The plot now records timestamped strategy values and performs a binary-search lookup at each chart bar's end. Future publications cannot overwrite earlier bars. Unchanged values are compressed; native/provider recovery rebuilds the timeline and repaints historical values once. Both MNQ and NNQ use this repaired indicator. The hosted calculation remains fixed M1-to-M15 across viewed timeframes; the period, threshold and trading rules were not changed.

`tests/test_adx_display.py` executes the production publication and chart callbacks. It failed on the old source with future-value leakage, then passed for changing historical values, threshold crossings, live same-time updates and provider-rebuild repaint. Existing model/cost/source-recovery checks remain separate.

A read-only numeric audit used actual production Candle, Aggregate and WilderAdx methods on 24,156 decoded native MNQ12-26 cached M1 bars, September 15–October 8. Cache timestamps were treated as native New York bar ends and converted to Central by subtracting one hour. No trades, backtest or parameter tuning were run. Ready completed M15 ADX ranges and counts above 20:

| NY date | Minimum | Maximum | M15 bars above 20 / observed |
|---|---:|---:|---:|
| October 1 | 11.207 | 35.605 | 58 / 92 |
| October 2 | 15.248 | 33.081 | 46 / 69 |
| October 5 | 16.616 | 41.325 | 75 / 92 |
| October 6 | 11.250 | 30.463 | 26 / 92 |
| October 7 | 14.471 | 59.129 | 59 / 92 |
| October 8, partial cache | 13.002 | 42.443 | 36 / 47 |

The cache ends October 8 at 11:35 New York; the last completed M15 value is 23.0746366475 at 11:30. It cannot validate the screenshot's later 18.18276033 panel reading or the VPS feed. This establishes changing model values on the inspected cache and the display defect, not current native runtime readiness.

## NNQ execution context repair — 2026-10-09

Execution metadata is pinned to the primary order contract, even during NQ fallback callbacks. This covers the panel, risk/cost point value, tick rounding, BE tick allowance, commission scope and foreign-exposure checks. Orders still submit on the execution series; native NNQ history remains preferred when sufficient. Separate signal/order labels appear only for an actual source split.

The model-local `tests/test_execution_context.py` passes production rounding, costs and commission-scope helpers with different NQ/NNQ contract specifications across primary/source/execution callbacks. Commission deduplication and cost-covered BE tests pass. Prior NNQ sizing and runtime behavior require revalidation; no new strategy backtest or trading-rule tuning was performed.
