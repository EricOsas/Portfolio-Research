# Analysis engines

## 1. Raw export analysis

`build_equity_reports.py` reads NT8 and MT5 source exports, normalizes realized PnL events, writes platform-separated metrics and charts, and produces a transparent export-level screening shortlist.

Source exports are stored under `trades/nt8/` (10 CSV files) and `trades/mt5/` (20 XLSX files). `analysis/strategies.json` is the single registry: both engines read it, and the build preflights every registered file, then refuses to publish partial results or to ignore an export that is present but unregistered. To add a system, see [ADDING-A-STRATEGY.md](ADDING-A-STRATEGY.md).

- NT8 Profit is used as exported; it is already net of Commission.
- MT5 standard Strategy Tester reports use deal Profit + Commission + Swap.
- NQ Precision Bot, Gold X9 and GotobiFix use custom completed-trade ledgers.
- Gold X9 is registered at five `TradeFrequency` presets; they are one mutually exclusive family, and `GOLD_X9` in `analyze_the5ers_sizing.py` names the standard member (`Low`).
- Gold X9 and Tokyo Coil size from account balance (compounding tester runs); the platform README flags them and the normalized layer divides cash flow by traded volume.

## 2. Normalized live and prop-firm analysis

`build_live_and_prop_reports.py` creates:

- `reports/normalized-live/NT8`: one exported contract equivalent per strategy, no starting balance.
- `reports/normalized-live/MT5`: fixed USD 100 risk proxy per completed trade on per-lot PnL (cash flow divided by traded volume), no starting balance.
- `reports/prop-firms/The5ers-20K-Bootcamp`: The5ers $20k Bootcamp 3-step evaluation and $20k funded account simulation.
- `reports/prop-firms/Moneta-2Step-10K`: Moneta Funded $10k 2-Step Standard (5% / 10% targets, 4% daily, 8% static, 88% split).
- `reports/prop-firms/Tradeify-50K-Growth-Futures`: Tradeify $50k Growth futures account simulation.

Methodology:
- Chronological 60/40 train/validation split. Each sleeve's realized-loss R unit is calibrated on training data and held fixed in validation; book selection uses training data and Monte Carlo uses validation data.
- All one-to-four-sleeve combinations are screened on the normalized daily series.
- 5,000 Monte Carlo paths, five-day blocks aligned to Monday-Friday validation weeks, 252-trading-day horizon.
- Prop-firm CSVs include mean/median/P10/P90 monthly strategy PnL, monthly peak-to-trough drawdown percentiles and 252-day max drawdown. Monthly figures are pre-account-rule strategy-stream estimates; pass/breach and payout simulation outputs remain separate.
- Tradeify futures sizing uses whole-micro increments, at least one micro per active sleeve, and a four-mini concurrent exposure cap.
- Tradeify minimum activity is checked on complete validation weeks and applies to evaluation and funded trading; Monte Carlo resamples complete calendar-week blocks. Evaluation pass rates exclude books that fail minimum activity or position-limit eligibility. Funded payout eligibility additionally requires the microscalping test.
- Tradeify's funded DLL rises from $1,250 to $2,000 after the $53,000 balance threshold; the model clips closed daily PnL at the applicable limit. The separate NT8 MAE / soft-DLL stress report is not an intraday equity replay.
- The5ers evaluation has no daily limit; the funded 3% daily pause is modeled as a closed-PnL clip, and the 5% funded scale-up ladder is not modeled.
- Recovery scenarios include no-trade controls and model the probability of reaching a buffer or payout target before breaching the account floor.

## Size-specific steps

`analyze_the5ers_sizing.py`, `analyze_moneta_sizing.py` and `analyze_tradeify_sizing.py`
re-run the same validation bootstrap with broker minimum sizing (0.01 lot / one micro)
and write each firm's `stage_sizing.{md,csv}`; The5ers and Moneta also write the simulated
funded-stage switch (`plan_switch.csv`), and Moneta writes `ea_allocation.json`. The5ers
also writes `cadence_plan.csv`: a sweep of the per-sleeve percentage against time-to-first-payout,
so the recommended plan is chosen on payout cadence and breach probability together rather than on
a single fixed risk.
`build_set_files.py` turns those allocations into plug-and-play MT5 `.set` files and
commits a copy under `set-files/` (the working copy for a live machine goes to the directory named by
`PROP_SET_FILES_DIR` or `--out`, not to a hard-coded path).

## Scope controls

The engines intentionally do not re-optimize strategy parameters, redesign strategy logic, change native stops/targets/entries/exits, add protective stops, or add assumed costs on top of source costs. They do not convert timestamps between platform timezones. Prop-firm rule models are separate from native strategy execution.

## Important limitations

- Trade exports are not a tick-level replay or an independent NQ minute-bar backtest.
- MT5 RBE has no position ID; entry/exit legs use exact-volume matching where possible and FIFO fallback.
- Realized-loss risk units are training-sample proxies, not verified initial stop risk.
- Intraday floating losses, broker margin, news restrictions, correlated-product hedging, and instrument-specific lot minima are not fully reconstructed.
- Read the README and account_rules.json inside each output directory before using its estimates.

## Separate strategy research standard

This directory's export-analysis engines screen existing NT8/MT5 trade exports. They intentionally do not redesign or optimize strategy logic. New strategy hypotheses, autonomous construction of surrounding variables, and independent validation are governed by the [Research Standard](../research-standard/README.md). Keep these workflows separate.

