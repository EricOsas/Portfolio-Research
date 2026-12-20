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

## Review status (2026-12-20 reconciliation pass)

| Dataset | Status | Reason |
|---|---|---|
| XAUUSD | READY | MetaQuotes only (owner preference; also wider coverage). |
| USTEC | BLOCKED | Unapproved composite candidate: IC alone covers 2012-08-05..2026-12-18 with 3,415,342 rows and a 21:59Z tail; composite has 3,348,911 rows, ends 20:59Z and seams at 2022-07-06T09:38Z -> 09:39Z. Kept unchanged pending owner/coverage reconciliation. |
| USTEC_ICMarkets | READY | Measured coverage winner for USTEC. |
| USTEC_MetaQuotes | LIMITED | Kept for reference; only 2022-07-06 onward. |
| DE40 | LIMITED | MetaQuotes by owner preference; IC earlier (2015) but stale tail (2026-11-27). |
| USDJPY | READY | MetaQuotes only (owner preference and wider coverage). |
| EURJPY | LIMITED | MetaQuotes by explicit owner preference; IC has wider, earlier coverage (4,146,927 vs 3,275,758 rows). |
| GBPJPY | LIMITED | IC only; stale tail 2026-11-20T21:56Z. |
| NQ, GC, FDAX, 6J | READY | NinjaTrader 8 rebuild; FDAX and 6J authorized by the owner message of 2026-12-19T20:41:38Z item 5. Quarantined rows: FDAX 6, 6J 60. |
| USTEC_TICKS (registry entry) | OUT OF SCOPE | Pre-existing 2026-11-29 tick dataset; not touched or verified here. |

CFD instrument specifications (digits, point/tick size, contract size, calc mode, trading
session) are UNKNOWN offline: MT5 `symbols-*.dat` is binary and no terminal was launched.
Futures point value, tick size, merge policy and trading-hours template come from the local
NinjaTrader 8 master instrument database read-only. See `DATA-04-provenance.md` for source
paths, raw `.hcc`/`.ncd` hashes, before/after inventory, the USTEC seam rows and the scope
authorization record.

## Current record — CFD (MT5 `.hcc` offline decode)

| Dataset | Rows | First UTC | Last UTC | Source |
|---|---:|---|---|---|
| XAUUSD | 7,069,509 | 2004-11-15T23:06:00Z | 2026-12-18T20:59:00Z | MetaQuotes-Demo |
| USTEC | 3,348,911 | 2012-08-05T21:00:00Z | 2026-12-18T20:59:00Z | **composite** (IC prefix + MetaQuotes suffix) |
| USTEC_ICMarkets | 3,415,342 | 2012-08-05T21:00:00Z | 2026-12-18T21:59:00Z | ICMarketsSC-Demo |
| USTEC_MetaQuotes | 1,510,731 | 2022-07-06T09:39:00Z | 2026-12-18T20:59:00Z | MetaQuotes-Demo |
| DE40 | 2,980,593 | 2017-11-14T22:00:00Z | 2026-12-18T19:59:00Z | MetaQuotes-Demo |
| USDJPY | 5,795,339 | 2011-05-11T21:00:00Z | 2026-12-18T21:59:00Z | MetaQuotes-Demo |
| EURJPY | 3,275,758 | 2018-03-04T22:00:00Z | 2026-12-18T21:59:00Z | MetaQuotes-Demo |
| GBPJPY | 4,140,111 | 2015-10-11T21:05:00Z | 2026-11-20T21:56:00Z | ICMarketsSC-Demo (stale tail) |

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
cd "C:\Users\Administrator\Documents\Portfolio\Strategies\Building & Testing"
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

- IC Markets `GBPJPY\2026.hcc` was last written 2026-11-22, so the GBPJPY tail ends
  2026-11-20T21:56Z. It is stale, not complete. Refresh the terminal cache before
  treating it as current.
- `ICMarketsSC-Demo` has no `US100`; its Nasdaq CFD is `USTEC`. `MetaQuotes-Demo` has no
  GBPJPY at all, so GBPJPY is single-source and has no composite candidate.
- `ICMarketsSC-Demo\GER40` exists but holds only a 2026 stub — do not use it as a DE40
  source; DE40 is MetaQuotes-only.
- NQ/GC/FDAX/6J coverage is bounded by the NT8 `db/minute` folders actually present.
  Absent file dates and pre-history contract folders are recorded in `.sources.json`,
  not filled.
