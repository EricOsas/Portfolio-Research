# Data engines — canonical 1-minute market data

Dated 2026-12-20 (supersedes the 2026-12-02 record). This folder owns the canonical
data build/refresh engines.

Every dataset below uses one schema:

```
ts_utc,ts_ny,open,high,low,close,volume,contract
```

`ts_utc` is true UTC. `ts_ny` is America/New_York (DST-aware). Bars are open-stamped.
`volume` is provider **tick** volume for CFD and exchange volume for CME futures — the
two are never mixed inside a dataset. Every row count, timestamp and SHA-256 is read
from `data_index.json`, not retyped by hand.

## Review status (2026-12-20 IC Markets-only rebuild)

| Dataset | Status | Reason |
|---|---|---|
| XAUUSD | READY | IC Markets only (admin directive 2026-12-20); genuine M1 from 2017-04-05T07:22Z. |
| USTEC | READY | IC Markets only; single canonical replaces composite + IC + MetaQuotes variants; genuine M1 from 2017-04-03T18:53Z. |
| DE40 | READY | IC Markets only; genuine M1 from 2017-03-27T09:45Z. |
| USDJPY | READY | IC Markets only; genuine M1 from 1999-01-04T05:08Z. |
| EURJPY | READY | IC Markets only; genuine M1 from 1999-01-04T11:15Z. |
| GBPJPY | READY | IC Markets only; genuine M1 from 1999-01-04T06:38Z. |
| NQ, GC, FDAX, 6J | READY | NinjaTrader 8 rebuild; FDAX and 6J authorized by the owner message of 2026-12-19T20:41:38Z item 5. Quarantined rows: FDAX 6, 6J 60. |
| USTEC_TICKS (registry entry) | OUT OF SCOPE | Pre-existing 2026-11-29 tick dataset; not touched or verified here. |

Earlier daily rows (1998-2015 for indices/gold, 1998 for FX), the 2016 hourly-only region,
pre-1998 rows and isolated post-boundary hourly days are excluded from every M1 canonical and
counted per instrument in its `.sources.json` sidecar. Raw `.hcc` caches are untouched.

CFD instrument specifications (digits, point/tick size, contract size, calc mode, trading
session) are UNKNOWN offline: MT5 `symbols-*.dat` is binary and no terminal was launched.
Futures point value, tick size, merge policy and trading-hours template come from the local
NinjaTrader 8 master instrument database read-only. See `DATA-04-provenance.md` for source
paths, raw `.hcc`/`.ncd` hashes, before/after inventory, the USTEC seam rows and the scope
authorization record.

## Current record — CFD (MT5 `.hcc` offline decode, IC Markets only)

| Symbol | Rows | First UTC | Last UTC | Source |
|---|---:|---|---|---|
| XAUUSD | 3,434,935 | 2017-04-05T07:22:00Z | 2026-12-18T21:56:00Z | ICMarketsSC-Demo (M1 only, no blending) |
| USTEC | 3,407,279 | 2017-04-03T18:53:00Z | 2026-12-18T21:59:00Z | ICMarketsSC-Demo (M1 only, no blending) |
| DE40 | 3,312,820 | 2017-03-27T09:45:00Z | 2026-12-18T20:59:00Z | ICMarketsSC-Demo (M1 only, no blending) |
| USDJPY | 10,092,992 | 1999-01-04T05:08:00Z | 2026-12-18T21:56:00Z | ICMarketsSC-Demo (M1 only, no blending) |
| EURJPY | 10,003,474 | 1999-01-04T11:15:00Z | 2026-12-18T21:56:00Z | ICMarketsSC-Demo (M1 only, no blending) |
| GBPJPY | 10,126,269 | 1999-01-04T06:38:00Z | 2026-12-18T21:56:00Z | ICMarketsSC-Demo (M1 only, no blending) |

## Current record — CME futures (NinjaTrader 8 native `.ncd` rebuild)

| Dataset | Rows | First UTC | Last UTC | Quarantined |
|---|---:|---|---|---:|
| NQ | 5,105,824 | 2012-01-03T11:00:00Z | 2026-12-18T21:59:00Z | 0 |
| GC | 5,930,719 | 2009-12-28T05:00:00Z | 2026-12-18T21:59:00Z | 0 |
| FDAX | 4,092,767 | 2009-12-28T07:00:00Z | 2026-12-18T21:03:00Z | 6 |
| 6J | 2,407,444 | 2020-01-01T23:00:00Z | 2026-12-18T21:59:00Z | 60 |

Quarantined rows are recorded in the dataset's `.sources.json` with the exact reason;
the raw `.ncd` is untouched. Liquid OHLC must also be positive (`low > 0`, `high > 0`);
FDAX was rebuilt after 5 all-zero rows (`2010-03-22..26T06:50Z`) were caught, taking it
from 4,092,772 to 4,092,767 rows with 6 quarantined total (5 zero rows + 1 pre-existing
invalid bar on `2019-03-14T03:59Z`). The pre-repair CSV is kept beside it as
`FDAX_1m_continuous.pre-repair-7b5431ed58199da8.csv`.

## Reports

| File | What it is |
|---|---|
| `DATA-04-coverage.md` | human-readable coverage verdict |
| `DATA-04-manifest.json` | machine-readable manifest: every registry field + audit summary |
| `DATA-04-verify.json` | independent full re-read: rows, recomputed SHA-256, monotonic UTC, `ts_ny` round-trip, OHLC integrity, volume type, gap statistics |
| `DATA-04-overlap.json` | IC Markets vs MetaQuotes overlap per CFD instrument, incl. per-file IC parser conflict/anomaly counts |
| `DATA-04-provenance.json` / `DATA-04-provenance.md` | read-only source identity, cache dirs, instrument specs/UNKNOWNs, timeframes, raw `.hcc`/`.ncd` preservation hashes, before/after inventory, USTEC seam rows, scope authorization |
| `DATA-04-PERSISTENT-INGESTION-PROPOSAL.md` | design only; nothing implemented |

Regenerate the read-only reports (no dataset is written):

```bat
cd "%USERPROFILE%\Documents\Portfolio\Strategies\Building & Testing"
python engine\data04_verify.py --jobs=6
python engine\data04_overlap.py
python engine\data04_provenance.py
python engine\data04_manifest.py
```

`data04_manifest.py` embeds the verify and overlap results, so run it last. It also
separates the twelve DATA-04 M1 datasets from unrelated pre-existing registry entries
(`USTEC_TICKS`).

## Builders

```bat
python engine\build_metaquotes_cfd.py XAUUSD --write
python engine\build_metaquotes_cfd.py GBPJPY --base "...\bases\ICMarketsSC-Demo\history" ^
       --source ICMarketsSC-Demo --out "...\CFD data\OHLCV\GBPJPY\GBPJPY_1m_icmarkets.csv" --key GBPJPY --write
python engine\build_nq_native.py --symbol NQ  --start 2012-01-01 --quarantine-invalid
python engine\build_nq_native.py --symbol FDAX --start 2009-12-01 --quarantine-invalid
python engine\build_ustec_composite.py --write
```

`build_metaquotes_cfd.py` is generic: `--base` picks the terminal server directory and
`--source` is recorded as provenance, so the same decoder serves both MT5 servers.

## Clock provenance (verified, not assumed)

- **CFD**: MT5 server wall is NY+7h year-round for both `MetaQuotes-Demo` and
  `ICMarketsSC-Demo`. `ts_utc` comes from strict `America/New_York` localization of the
  derived New York wall time; DST folds/gaps raise instead of being guessed.
- **CME**: NinjaTrader `Config.xml` records `Eastern Standard Time` and
  `MergeNonBackAdjusted`. `.ncd` timestamps are Eastern **local minute CLOSE**, the
  filename is the local bar-open date; the builder localizes strictly and subtracts 60 s
  once. NinjaTrader's own CSV *export* is documented as UTC end-of-bar — that is a
  different convention and must not be double-converted.
- **GC Chicago archive** (`GC\Chicago time 1m.7z`): DD/MM/YYYY Chicago wall clock,
  2007-04-01 17:00 → 2026-01-07, 6,603,165 rows. Not converted. The NT8 GC rebuild
  (2009-12-28 →) supersedes it and the two are never blended.

## Source gates

- All six CFD canonicals are IC Markets-only per the admin directive 2026-12-20. No MetaQuotes
  prefix or tail, no averaging/blending, no price adjustment, no splicing.
- Raw IC caches are read-only and untouched. The unused MetaQuotes reference `.hcc` cache
  was deleted on user instruction 2026-12-20.
- `ICMarketsSC-Demo` has no `US100`; its Nasdaq CFD is `USTEC`. `MetaQuotes-Demo` has no GBPJPY.
- `ICMarketsSC-Demo\GER40` exists but holds only a 2026 stub — not used.
- NQ/GC/FDAX/6J coverage is bounded by the NT8 `db/minute` folders actually present.
  Absent file dates and pre-history contract folders are recorded in `.sources.json`, not filled.
