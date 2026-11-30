# Plug-and-play set files

Pre-configured MT5 preset files, one folder per stage, for each prop firm the
research models. Load the file that matches the stage you are trading; the rest
of each EA's inputs stay at their shipped defaults.

| Firm | Account | Stages | Files |
|---|---|---|---|
| [Moneta](Moneta-2Step-10K/README.md) | USD 10,000 2-Step Standard | Phase 1, Phase 2, Funded | MT5 `.set` |
| [The5ers](The5ers-20K-Bootcamp/README.md) | USD 20,000 Bootcamp | Phase 1, Phase 2, Phase 3, Funded | MT5 `.set` |
| [Tradeify](Tradeify-50K-Growth/README.md) | USD 50,000 Growth futures | Challenge, Funded | NinjaTrader settings |

Each stage folder also contains `manifest.csv` (EA, symbol, lots, dollar risk,
magic number) and the firm README repeats it as a table. The5ers sizes every
stage off that stage's own balance (0.30% per sleeve in Phase 1-3, 0.15% once
funded), so the lot table changes between steps; Moneta runs one fixed book per
stage.

Every MT5 set pins the news guard off (`News_Impact=0`, `News_Window=10`,
`News_Flatten_Before=false`, plus `News_Block_Modification` and
`News_Cancel_Pending` where the EA declares them). The exports were produced in
the Strategy Tester, which has no economic calendar, so a live load of the same
EA with the guard on would add a blackout the backtest never saw. The generator
reads each mirrored `.mq5`/`.mqh` and emits only inputs that EA declares, so a
set cannot fail to load on an unknown input.

Noise Band Momentum is not a sleeve in any modelled book; its two presets live
beside the EA in `strategies/mt5/4. Index Book/8. NoiseBandMomentum/docs/sets/`.
Neither preset is a prop-firm set: they are the DAX (`InpModel=1`, magic
260602) and NASDAQ (`InpModel=0`) instances, sized by `InpRiskPercent`.

Regenerate after any research change:

```
python analysis/analyze_moneta_sizing.py
python analysis/build_set_files.py
```

The sizing in these files is the minimum-lot analysis, not a percentage of
balance: on XAUUSD the broker minimum is 0.01 lot and that alone risks more than
a small percentage would allow. Treat the dollar column as the expected 1R, not a
guaranteed stop loss.
