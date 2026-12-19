# Adding a new strategy or system

This repository has one entry point for every analysed system: **`analysis/strategies.json`**.
Both Python engines read it, and the build refuses to publish if an export exists in
`trades/` that the registry does not mention. Follow these steps and no report or
document needs hand editing.

## What actually drives the build

| File | Role |
|---|---|
| `analysis/strategies.json` | Single source of truth: display name → export filename, per platform. |
| `trades/nt8/` | NT8 Strategy Analyzer CSV exports. |
| `trades/mt5/` | MT5 Strategy Tester XLSX exports (or custom completed-trade ledgers). |
| `strategies/mt5|nt8/` | Mirror of the live terminal source trees (`MQL5/Experts`, `bin/Custom/Strategies`). |
| `analysis/build_equity_reports.py` | Parses exports, writes `reports/nt8/`, `reports/mt5/`, `reports/run_summary.json`, and the platform `README.md` files. |
| `analysis/build_live_and_prop_reports.py` | Builds `reports/normalized-live/` and `reports/prop-firms/` from the normalized ledgers. |
| `.github/workflows/build-equity-reports.yml` | Runs both engines only on engine-input changes (`trades/**`, `analysis/*.py`, `analysis/strategies.json`, `analysis/requirements.txt`, `strategies/mt5/**`, the workflow file) and commits the output. Docs and other paths are inert. |

## Step 1 — Export the trades

- **NT8:** Strategy Analyzer → *Trades* list → CSV. Keep the native columns
  (`Entry time`, `Exit time`, `Instrument`, `Quantity`, `Profit`, `Commission`, …).
  `Profit` is already net of commission; do not adjust it.
- **MT5:** Strategy Tester → *Deals* table, save as XLSX. Standard reports use
  `Profit + Commission + Swap`. If the EA writes its own completed-trade ledger
  (like NQ Precision Bot, X9 or GotobiFix), export that ledger with its net-PnL
  column instead; the parser detects a `completed_trade` event type.
- Name the file `<Platform> <Strategy> Trades.<ext>` and drop it into the matching
  `trades/<platform>/` folder. Never leave a stray export in the folder without
  registering it — the build fails with an explicit "absent from
  analysis/strategies.json" error.

## Step 2 — Register it

Add one line to the platform block in `analysis/strategies.json`:

```json
{
  "NT8": { "FVG Duo": "NinjaTrader FVGDuo Trades.csv" },
  "MT5": { "GotobiFix EURJPY": "MT5 GotobiFix EURJPY Trades.xlsx" }
}
```

- The key is the display name used everywhere in the reports and charts.
- Variants of one EA are separate systems (GotobiFix EURJPY / GBPJPY / USDJPY).
- Use `null` as the filename only when the export is deliberately pending. A
  pending entry is reported in `strategy_manifest.csv` and does not fail the build;
  a registered filename that is missing does.

### One EA, several assets

When a single EA covers several instruments through a model selector, register **one system per
run**, each with its own export: NoiseBandMomentum v1.16 ships `InpModel=0` (USTEC, "Noise Band
Momentum") and `InpModel=1` (DAX, "Noise Band Momentum DE40"). Do not put them in a
`strategy_family`: a family marks mutually exclusive presets of the *same* run (Gold X9's
`TradeFrequency` levels), while these are separate trade streams on different symbols that a book
may legitimately hold side by side. The selector belongs in the EA's `MODEL.md` and in the set file
(`InpModel`), so the preset reproduces the run it was sized from.

## Step 3 — Add the source/model notes

`strategies/mt5/` and `strategies/nt8/` mirror the live terminal trees — MT5
`MQL5/Experts` and NT8 `bin/Custom/Strategies` — so a new system goes into the same
numbering the machine uses (`4. Index Book/<n>. <Name>`, `3. Index Book/<n>. <Name>_NT`).
Each folder carries its source (also keep the matching `.mqh`/`.cs` files) and a
`README.md` or `MODEL.md` with platform, instrument set, entry/exit logic, risk unit,
runtime ownership/recovery assumptions and known validation gaps.

`strategies/` is documentation and reference only: the analysis engines never read it.
Keep it free of broker credentials, journal files and build artifacts (`obj/`,
`.ex5`/`.dll`, compiled binaries, spreadsheets, account numbers).

## Step 4 — Build and verify

```bash
python -m pip install -r analysis/requirements.txt
python analysis/build_equity_reports.py
python analysis/inspect_mt5_headers.py          # refreshes reports/source_schemas
python analysis/build_live_and_prop_reports.py
```

The equity build prints parsed/expected counts per platform. It fails instead of
publishing when a registered export is missing, unparsable, or when an
unregistered file sits in a `trades/` folder. `build_live_and_prop_reports.py`
needs the normalized ledgers from the first build and is much slower (5,000
Monte Carlo paths per candidate book).

Then check:

- `reports/run_summary.json` — `parsed_strategies` equals `expected_strategies`.
- `reports/nt8/reports/data_quality.json`, `reports/mt5/reports/data_quality.json` — new entry is
  `"status": "parsed"` with sensible instruments and event counts.
- `reports/nt8/reports/recommendations.md`, `reports/mt5/reports/recommendations.md` — the
  shortlist may change when a new system is added; that is expected.
- `reports/normalized-live/<platform>/reports/book_rankings.csv` — the new sleeve appears
  in one-to-four-sleeve combinations.
- `reports/prop-firms/*/reports/*` — only changes if the new system is eligible for that
  platform's account simulation.
- `set-files/` — run `python analysis/build_set_files.py set-files` after the prop build; the
  builder reads each EA's declared inputs from `strategies/` and refuses to emit a key the source
  no longer has (the stale Tokyo Coil / NBM keys were found this way).

## Step 5 — Update the narrative documents

Generated by the build (do not edit by hand):

- `reports/nt8/README.md`, `reports/mt5/README.md`
- `reports/normalized-live/NT8|MT5/README.md`, `reports/normalized-live/README.md`
- `reports/prop-firms/README.md`, `reports/prop-firms/<firm>/README.md`
- every `reports/*.csv|json|md` under `reports/nt8/`, `reports/mt5/`, `reports/normalized-live/`, `reports/prop-firms/`

Still maintained by hand, so update them when counts, shortlists or system roles
change:

- `README.md` (export inventory, shortlist, portfolio table)
- `analysis/README.md`
- `reports/strategy_suitability.md` (per-sleeve role and book suitability)
- `reports/prop-firms/methodology.md` and `reports/normalized-live/methodology.md` if the method
  changed rather than just the data

## Step 6 — Commit

```bash
git add trades analysis strategies reports set-files README.md
git commit -m "Add <strategy>: export, registry entry, source notes, rebuilt reports"
git push
```

Pushing an export or engine change also triggers the GitHub Actions rebuild; the
bot commits the regenerated reports as `chore: refresh platform equity reports`.

## Edge cases

- **Preset families (one EA, several parameter sets):** register each preset as its
  own export, but give them a shared family key. `strategy_family()` in
  `build_equity_reports.py` and `build_live_and_prop_reports.py` returns
  `Gold X9` for any name starting with `Gold X9`, and both the selection screen and
  the book enumeration drop any book with two members of one family: the presets
  are the same trades at different frequencies, so a book holding two of them would
  double-count one stream. Pick the family's standard member in one place
  (`GOLD_X9` in `analyze_the5ers_sizing.py`) and let the set-file builder write the
  matching parameter (`TradeFrequency` for X9).
- **New prop firm / account model:** firm rules live in code
  (`simulate_the5ers`, `simulate_moneta`, `simulate_tradeify`, `write_rule_docs`), not in the registry.
  Add a simulator, a `reports/prop-firms/<Firm>-<Account>/` output path, and a README block
  in `write_readmes()`; then rerun the prop build.
- **New platform:** add a `trades/<platform>/` folder, a registry
  block, a parser branch in `build_equity_reports.py`, and update the workflow path
  filter.
- **MT5 exports without position IDs** (RBE, and any Deals-only export): legs are
  paired by symbol/side and exact volume with FIFO fallback. Cash flows reconcile,
  but duration and per-trade risk retain pairing uncertainty — say so in the model
  notes.
- **Custom ledger formats:** if the export is not a standard Deals table, confirm
  the parser maps its realised-PnL column to `net_pnl` and its close time to
  `timestamp`, then verify the summed net PnL against the report's own total.

## Separate workflow: new strategy hypotheses

This document covers only registration of an already-existing exported system for portfolio report analysis. It does not govern creating a strategy from a hypothesis, selecting entry/exit logic, constructing stop/target/trailing variables, optimizing parameters or running independent validation.

For a new strategy idea, use the [Research Standard](../research-standard/README.md). Agents must follow its autonomous variable-construction protocol and versioned registry. Do not alter the export-registration workflow to perform hypothesis research, and do not treat a registered export as a validated strategy.

