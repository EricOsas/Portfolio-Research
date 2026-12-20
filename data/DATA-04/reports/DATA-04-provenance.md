# DATA-04 provenance, sources and preservation inventory

Generated 2026-12-20T22:24:45Z read-only by `engine/data04_provenance.py`. No dataset, terminal cache or NinjaTrader file was modified to produce this report.

## Source identity

| Dataset/source | Server | Symbol | Local cache dir | `.hcc` files | Years | Total bytes |
|---|---|---|---|---:|---|---:|
| XAUUSD | ICMarketsSC-Demo | XAUUSD | `%USERPROFILE%\AppData\Roaming\MetaQuotes\Terminal\<TERMINAL_ID>\bases\ICMarketsSC-Demo\history\XAUUSD` | 29 | 1998.hcc..2026.hcc | 209,303,196 |
| USTEC | ICMarketsSC-Demo | USTEC | `%USERPROFILE%\AppData\Roaming\MetaQuotes\Terminal\<TERMINAL_ID>\bases\ICMarketsSC-Demo\history\USTEC` | 15 | 2012.hcc..2026.hcc | 210,030,336 |
| DE40 | ICMarketsSC-Demo | DE40 | `%USERPROFILE%\AppData\Roaming\MetaQuotes\Terminal\<TERMINAL_ID>\bases\ICMarketsSC-Demo\history\DE40` | 15 | 2012.hcc..2026.hcc | 202,514,886 |
| USDJPY | ICMarketsSC-Demo | USDJPY | `%USERPROFILE%\AppData\Roaming\MetaQuotes\Terminal\<TERMINAL_ID>\bases\ICMarketsSC-Demo\history\USDJPY` | 56 | 1971.hcc..2026.hcc | 609,925,317 |
| EURJPY | ICMarketsSC-Demo | EURJPY | `%USERPROFILE%\AppData\Roaming\MetaQuotes\Terminal\<TERMINAL_ID>\bases\ICMarketsSC-Demo\history\EURJPY` | 34 | 1993.hcc..2026.hcc | 850,510,497 |
| GBPJPY | ICMarketsSC-Demo | GBPJPY | `%USERPROFILE%\AppData\Roaming\MetaQuotes\Terminal\<TERMINAL_ID>\bases\ICMarketsSC-Demo\history\GBPJPY` | 34 | 1993.hcc..2026.hcc | 857,491,293 |

Every CFD canonical is now IC Markets-only (admin directive 2026-12-20). The unused MetaQuotes raw `.hcc` cache was deleted on user instruction 2026-12-20; the IC raw `.hcc` cache is retained untouched; GER40 in the IC cache is a 2026 stub and is not used.

NinjaTrader 8 cache: `%USERPROFILE%\Documents\NinjaTrader 8\db\minute` — 849 contract folders, prefixes 6J, AUDUSD, CL, ES, EURCHF, EURGBP, EURJPY, EURUSD, FDAX, GBPUSD, GC, M2K, M6J, MBT, MCL, MES, MGC, MNQ, MYM, NNQ, NQ, SSPCX, USDCAD, USDCHF, USDJPY, YM.

## Instrument specifications

Status: **LIMITED / UNKNOWN**. CFD (MT5): terminal symbol specification binaries (symbols-*.dat) are not plaintext and no terminal was launched; digits, point/tick size, contract size, calculation mode, margin and trading sessions are UNKNOWN for XAUUSD, USTEC, DE40, USDJPY, EURJPY and GBPJPY. Observed price decimals and tick-volume integerness were derived from the canonical rows only. Futures (NinjaTrader 8): point value, tick size, merge policy and trading-hours template come from the local NT8 master instrument database (read-only); contract specification details beyond those fields are not in that table.

| Dataset | Observed max decimals (sampled first 200k rows) | Volume integer |
|---|---:|---|
| XAUUSD | 2 | True |
| USTEC | 1 | True |
| DE40 | 1 | True |
| USDJPY | 2 | True |
| EURJPY | 2 | True |
| GBPJPY | 2 | True |
| NQ | 2 | True |
| GC | 1 | True |
| FDAX | 1 | True |
| 6J | 7 | True |

### NinjaTrader 8 instrument definitions (local `db/NinjaTrader.sqlite`, read-only)

| Symbol | Description | Type | Currency code | PointValue | TickSize | MergePolicy | TradingHours |
|---|---|---:|---:|---:|---:|---:|---|
| 6J | Japanese Yen Futures | 0 | 7 | 12500000.0 | 5e-07 | 3 | CME FX Futures ETH |
| FDAX | DAX Futures | 0 | 3 | 25.0 | 1.0 | 3 | Eurex Equity Index Futures |
| GC | Gold Futures | 0 | 7 | 100.0 | 0.1 | 3 | Nymex Metals - Energy ETH |
| NQ | E-mini NASDAQ 100 Futures | 0 | 7 | 20.0 | 0.25 | 3 | CME US Index Futures ETH |

CFD instrument specifications (digits, point/tick size, contract size, calc mode, trading session) are UNKNOWN: MT5 `symbols-*.dat` is binary and no terminal was launched.

## Timeframes actually present

- MT5 history cache: `.hcc` files. Canonical CSVs keep genuine M1 bars only; the earlier daily rows and the 2016 hourly-only region stay in the raw cache and are excluded.
- NinjaTrader: `db/minute` 1-minute `.ncd` files. `db/tick` and `db/day` folders exist but were not accessed.
- Terminal `bases/<server>/ticks` directories exist; tick history was not extracted or processed (out of DATA-04 scope; `USTEC_TICKS` is a pre-existing 2026-11-29 registry entry).

## Clocks and bar convention

- CFD: MT5 server wall = NY+7h year-round; strict `America/New_York` localization gives true UTC; `ts_utc` is bar-open; `ts_ny` is the NY wall-clock view; `volume` is provider tick volume.
- NinjaTrader: Config.xml {"TimeZoneInfoSerializable": "Eastern Standard Time", "GlobalMergePolicy": "MergeNonBackAdjusted"}; `.ncd` stamps are Eastern local minute close, filename is local bar-open date, subtract 60s once.
- GC Chicago archive (`GC\Chicago time 1m.7z`) is Chicago wall clock, inspected only, not converted, never blended.

## Raw preservation (hashes)

Per-file raw `.hcc` paths, sizes and SHA-256 are in `DATA-04-provenance.json` (`sources.<dataset>.files`). Current hash equals the hash at this audit pass; no earlier per-file `.hcc` audit existed, so there is nothing older to compare against.

NinjaTrader `.ncd` files: current SHA-256 checked against the recorded audit in each `.sources.json`:

| Dataset | Recorded files | Hash match | Mismatch | Missing | Excluded files | Present | Quarantined | Errors |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| NQ | 4835 | 4835 | 0 | 0 | 892 | 892 | None | 0 |
| GC | 5457 | 5457 | 0 | 0 | 307 | 307 | None | 0 |
| FDAX | 5080 | 5080 | 0 | 0 | 247 | 247 | 6 | 0 |
| 6J | 2275 | 2275 | 0 | 0 | 40 | 40 | 60 | 0 |

## Per-file parser audit (raw `.hcc`, read-only)

Every year file was decoded again for audit only. `conflicts` counts minutes where two
records in the same file disagree; `anomalies` counts structurally odd records. No CSV
was written or replaced by this pass.

| Dataset | Server | Files | Unique minutes | Conflicts | Anomalies |
|---|---|---:|---:|---:|---:|
| DE40 | MetaQuotes-Demo | 15 | 3,199,477 | 0 | 0 |
| EURJPY | MetaQuotes-Demo | 14 | 5,126,630 | 0 | 0 |
| GBPJPY | ICMarketsSC-Demo | 12 | 4,140,111 | 0 | 0 |
| USDJPY | MetaQuotes-Demo | 17 | 6,195,641 | 76 | 0 |
| USTEC_ICMarkets | ICMarketsSC-Demo | 15 | 3,415,342 | 9 | 0 |
| USTEC_MetaQuotes | MetaQuotes-Demo | 5 | 1,510,731 | 0 | 0 |
| XAUUSD | MetaQuotes-Demo | 23 | 7,133,236 | 0 | 0 |

Per-file rows, conflicts, anomalies and SHA-256 are in `DATA-04-provenance.json` under `hcc_parser_audit.<dataset>.files`.

## Before / after workspace inventory

Files now present (no source moved or deleted; pre-existing originals retained):

### `CFD data/OHLCV`

- `CFD data/OHLCV/DE40/DE40_1m_icmarkets.csv` — 265,047,067 bytes — mtime 2026-12-20T19:44:11Z
- `CFD data/OHLCV/DE40/DE40_1m_icmarkets.sources.json` — 12,262 bytes — mtime 2026-12-20T19:49:26Z
- `CFD data/OHLCV/EURJPY/EURJPY_1m_icmarkets.csv` — 811,315,751 bytes — mtime 2026-12-20T20:39:50Z
- `CFD data/OHLCV/EURJPY/EURJPY_1m_icmarkets.sources.json` — 15,320 bytes — mtime 2026-12-20T20:55:32Z
- `CFD data/OHLCV/GBPJPY/GBPJPY_1m_icmarkets.csv` — 821,643,635 bytes — mtime 2026-12-20T21:09:36Z
- `CFD data/OHLCV/GBPJPY/GBPJPY_1m_icmarkets.sources.json` — 15,129 bytes — mtime 2026-12-20T21:20:28Z
- `CFD data/OHLCV/USDJPY/USDJPY_1m_icmarkets.csv` — 809,345,355 bytes — mtime 2026-12-20T20:11:15Z
- `CFD data/OHLCV/USDJPY/USDJPY_1m_icmarkets.sources.json` — 18,444 bytes — mtime 2026-12-20T20:23:53Z
- `CFD data/OHLCV/USTEC/USTEC_1m_composite.sources.json` — 1,753 bytes — mtime 2026-12-19T21:46:39Z
- `CFD data/OHLCV/USTEC/USTEC_1m_icmarkets.csv` — 275,160,057 bytes — mtime 2026-12-20T19:34:09Z
- `CFD data/OHLCV/USTEC/USTEC_1m_icmarkets.sources.json` — 12,701 bytes — mtime 2026-12-20T19:38:38Z
- `CFD data/OHLCV/XAUUSD/XAUUSD_1m_icmarkets.csv` — 284,903,235 bytes — mtime 2026-12-20T19:06:28Z
- `CFD data/OHLCV/XAUUSD/XAUUSD_1m_icmarkets.sources.json` — 21,256 bytes — mtime 2026-12-20T19:29:08Z

### `CME Data/OHLC`

- `CME Data/OHLC/6J/6J_1m_continuous.csv` — 218,977,656 bytes — mtime 2026-12-19T22:27:34Z
- `CME Data/OHLC/6J/6J_1m_continuous.sources.json` — 7,775,299 bytes — mtime 2026-12-19T22:27:59Z
- `CME Data/OHLC/FDAX/FDAX_1m_continuous.csv` — 351,852,424 bytes — mtime 2026-12-19T23:57:13Z
- `CME Data/OHLC/FDAX/FDAX_1m_continuous.sources.json` — 19,882,009 bytes — mtime 2026-12-19T23:58:12Z
- `CME Data/OHLC/GC/GC_1m_continuous.csv` — 481,886,171 bytes — mtime 2026-12-19T21:04:58Z
- `CME Data/OHLC/GC/GC_1m_continuous.sources.json` — 9,600,917 bytes — mtime 2026-12-19T21:06:00Z
- `CME Data/OHLC/NQ/NQ_1m_continuous.csv` — 435,061,714 bytes — mtime 2026-12-19T18:22:17Z
- `CME Data/OHLC/NQ/NQ_1m_continuous.sources.json` — 15,930,818 bytes — mtime 2026-12-19T18:30:10Z

### `CFD data/TICKS`

- `CFD data/TICKS/README.md` — 3,877 bytes — mtime 2026-11-29T17:03:58Z

`USTEC.7z` and `USTEC_1m_continuous.csv` (+ `.clock-audit.json`) are the pre-DATA-04 originals, retained untouched. Pre-repair backups `NQ_...pre-repair-81f5341084dff13a.csv`, `6J_...pre-repair-808e1af56f6234b3.csv` and `FDAX_...pre-repair-7b5431ed58199da8.csv` retain the exact predecessor bytes, so every replacement is reversible.

## IC resolution boundary per canonical

Every CFD canonical is IC Markets-only. Each starts at the first genuine M1 bar; earlier
daily rows, the 2016 hourly-only region and pre-1998 rows stay in the raw `.hcc` cache.

| Dataset | Boundary (NY) | Boundary (UTC) | Rows kept | Pre-1998 excluded | Pre-boundary excluded | Post-boundary higher-TF excluded | Gate |
|---|---|---|---:|---:|---:|---:|---|
| XAUUSD | 2017-04-05 03:22:00 | 2017-04-05T07:22:00Z | 3,434,935 | 0 | 12,064 | 0 | True |
| USTEC | 2017-04-03 14:53:00 | 2017-04-03T18:53:00Z | 3,407,279 | 0 | 8,063 | 0 | True |
| DE40 | 2017-03-27 05:45:00 | 2017-03-27T09:45:00Z | 3,312,820 | 0 | 7,925 | 2 | True |
| USDJPY | 1999-01-04 00:08:00 | 1999-01-04T05:08:00Z | 10,092,992 | 6,904 | 7,029 | 0 | True |
| EURJPY | 1999-01-04 06:15:00 | 1999-01-04T11:15:00Z | 10,003,474 | 1,217 | 1,342 | 0 | True |
| GBPJPY | 1999-01-04 01:38:00 | 1999-01-04T06:38:00Z | 10,126,269 | 1,216 | 1,341 | 0 | True |

Superseded CSVs and their SHA-256 are recorded per instrument in the same sidecar; only
those exact files were pruned, and only after the replacement passed all ten checks.

## Scope confirmation

- **FDAX and 6J**: authorized. Owner instruction in OpenCode message `msg_29009e20e0014e3Z6zgTlTgVl2` (2026-12-19T20:41:38Z), item 5: "Extract and patch NQ, 6J, FDAX and GC from NinjaTrader separately." The issue #56 body still says they need separate expansion; this message is that expansion and is recorded here; issue text should be updated by the owner.
- **USTEC_TICKS**: OUT OF SCOPE. Pre-existing registry entry built 2026-11-29T16:29:35Z (file mtime 2026-11-29), before DATA-04 began; tick extraction was not authorized and the file was not opened, processed or modified. Excluded from DATA-04 M1 manifest counts.

