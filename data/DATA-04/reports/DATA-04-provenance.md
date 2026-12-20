# DATA-04 provenance, sources and preservation inventory

Generated 2026-12-20T01:42:03Z read-only by `engine/data04_provenance.py`. No dataset, terminal cache or NinjaTrader file was modified to produce this report.

## Source identity

| Dataset/source | Server | Symbol | Local cache dir | `.hcc` files | Years | Total bytes |
|---|---|---|---|---:|---|---:|
| XAUUSD | MetaQuotes-Demo | XAUUSD | `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\bases\MetaQuotes-Demo\history\XAUUSD` | 23 | 2004.hcc..2026.hcc | 431,426,400 |
| USTEC_ICMarkets | ICMarketsSC-Demo | USTEC | `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\bases\ICMarketsSC-Demo\history\USTEC` | 15 | 2012.hcc..2026.hcc | 209,947,158 |
| USTEC_MetaQuotes | MetaQuotes-Demo | USTEC | `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\bases\MetaQuotes-Demo\history\USTEC` | 5 | 2022.hcc..2026.hcc | 108,250,872 |
| DE40 | MetaQuotes-Demo | DE40 | `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\bases\MetaQuotes-Demo\history\DE40` | 15 | 2012.hcc..2026.hcc | 387,260,793 |
| USDJPY | MetaQuotes-Demo | USDJPY | `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\bases\MetaQuotes-Demo\history\USDJPY` | 17 | 2010.hcc..2026.hcc | 653,399,679 |
| EURJPY | MetaQuotes-Demo | EURJPY | `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\bases\MetaQuotes-Demo\history\EURJPY` | 14 | 2013.hcc..2026.hcc | 325,624,656 |
| GBPJPY | ICMarketsSC-Demo | GBPJPY | `C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\bases\ICMarketsSC-Demo\history\GBPJPY` | 12 | 2015.hcc..2026.hcc | 249,137,244 |

Also present in the ICMarketsSC-Demo cache but not used as canonical: DE40 (2015-2026), XAUUSD (1998-2026), USDJPY (2012-2026), EURJPY (2015-2026), GER40 (2026 stub only).

NinjaTrader 8 cache: `C:\Users\Administrator\Documents\NinjaTrader 8\db\minute` — 849 contract folders, prefixes 6J, AUDUSD, CL, ES, EURCHF, EURGBP, EURJPY, EURUSD, FDAX, GBPUSD, GC, M2K, M6J, MBT, MCL, MES, MGC, MNQ, MYM, NNQ, NQ, SSPCX, USDCAD, USDCHF, USDJPY, YM.

## Instrument specifications

Status: **LIMITED / UNKNOWN**. CFD (MT5): terminal symbol specification binaries (symbols-*.dat) are not plaintext and no terminal was launched; digits, point/tick size, contract size, calculation mode, margin and trading sessions are UNKNOWN for XAUUSD, USTEC, DE40, USDJPY, EURJPY and GBPJPY. Observed price decimals and tick-volume integerness were derived from the canonical rows only. Futures (NinjaTrader 8): point value, tick size, merge policy and trading-hours template come from the local NT8 master instrument database (read-only); contract specification details beyond those fields are not in that table.

| Dataset | Observed max decimals (sampled first 200k rows) | Volume integer |
|---|---:|---|
| XAUUSD | 2 | True |
| USTEC | 1 | True |
| USTEC_ICMarkets | 1 | True |
| USTEC_MetaQuotes | 2 | True |
| DE40 | 1 | True |
| USDJPY | 3 | True |
| EURJPY | 3 | True |
| GBPJPY | 3 | True |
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

- MT5 history cache: `.hcc` files, 1-minute bars only (server-side cache layout).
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
| XAUUSD | MetaQuotes-Demo | 23 | 7,133,236 | 0 | 0 |
| USTEC_ICMarkets | ICMarketsSC-Demo | 15 | 3,415,342 | 9 | 0 |
| USTEC_MetaQuotes | MetaQuotes-Demo | 5 | 1,510,731 | 0 | 0 |
| DE40 | MetaQuotes-Demo | 15 | 3,199,477 | 0 | 0 |
| USDJPY | MetaQuotes-Demo | 17 | 6,195,641 | 76 | 0 |
| EURJPY | MetaQuotes-Demo | 14 | 5,126,630 | 0 | 0 |
| GBPJPY | ICMarketsSC-Demo | 12 | 4,140,111 | 0 | 0 |

Per-file rows, conflicts, anomalies and SHA-256 are in `DATA-04-provenance.json` under `hcc_parser_audit.<dataset>.files`.

## Before / after workspace inventory

Files now present (no source moved or deleted; pre-existing originals retained):

### `CFD data/OHLCV`

- `CFD data/OHLCV/DE40/DE40_1m_metaquotes.csv` — 238,703,306 bytes — mtime 2026-12-19T16:29:12Z
- `CFD data/OHLCV/EURJPY/EURJPY_1m_metaquotes.csv` — 271,189,542 bytes — mtime 2026-12-19T16:56:33Z
- `CFD data/OHLCV/GBPJPY/GBPJPY_1m_icmarkets.csv` — 343,543,461 bytes — mtime 2026-12-19T22:53:44Z
- `CFD data/OHLCV/USDJPY/USDJPY_1m_metaquotes.csv` — 475,495,554 bytes — mtime 2026-12-19T16:36:00Z
- `CFD data/OHLCV/USTEC/USTEC.7z` — 29,402,201 bytes — mtime 2026-12-02T19:54:22Z
- `CFD data/OHLCV/USTEC/USTEC_1m_composite.csv` — 305,455,361 bytes — mtime 2026-12-19T21:45:57Z
- `CFD data/OHLCV/USTEC/USTEC_1m_composite.sources.json` — 1,753 bytes — mtime 2026-12-19T21:46:39Z
- `CFD data/OHLCV/USTEC/USTEC_1m_continuous.clock-audit.json` — 22,455 bytes — mtime 2026-11-20T15:34:56Z
- `CFD data/OHLCV/USTEC/USTEC_1m_continuous.csv` — 256,590,765 bytes — mtime 2026-12-02T16:39:47Z
- `CFD data/OHLCV/USTEC/USTEC_1m_icmarkets.csv` — 275,795,401 bytes — mtime 2026-12-19T21:36:27Z
- `CFD data/OHLCV/USTEC/USTEC_1m_metaquotes.csv` — 125,181,461 bytes — mtime 2026-12-19T16:26:41Z
- `CFD data/OHLCV/XAUUSD/XAUUSD_1m_metaquotes.csv` — 574,799,738 bytes — mtime 2026-12-19T16:19:02Z

### `CME Data/OHLC`

- `CME Data/OHLC/6J/6J_1m_continuous.csv` — 218,977,656 bytes — mtime 2026-12-19T22:27:34Z
- `CME Data/OHLC/6J/6J_1m_continuous.pre-repair-808e1af56f6234b3.csv` — 138,292,637 bytes — mtime 2026-11-18T08:21:19Z
- `CME Data/OHLC/6J/6J_1m_continuous.sources.json` — 7,775,299 bytes — mtime 2026-12-19T22:27:59Z
- `CME Data/OHLC/FDAX/FDAX_1m_continuous.csv` — 351,852,424 bytes — mtime 2026-12-19T23:57:13Z
- `CME Data/OHLC/FDAX/FDAX_1m_continuous.pre-repair-7b5431ed58199da8.csv` — 351,852,779 bytes — mtime 2026-12-19T22:23:17Z
- `CME Data/OHLC/FDAX/FDAX_1m_continuous.sources.json` — 19,882,009 bytes — mtime 2026-12-19T23:58:12Z
- `CME Data/OHLC/GC/Chicago time 1m.7z` — 39,353,346 bytes — mtime 2026-12-02T17:46:23Z
- `CME Data/OHLC/GC/GC_1m_continuous.csv` — 481,886,171 bytes — mtime 2026-12-19T21:04:58Z
- `CME Data/OHLC/GC/GC_1m_continuous.sources.json` — 9,600,917 bytes — mtime 2026-12-19T21:06:00Z
- `CME Data/OHLC/NQ/NQ_1m_continuous.csv` — 435,061,714 bytes — mtime 2026-12-19T18:22:17Z
- `CME Data/OHLC/NQ/NQ_1m_continuous.pre-repair-81f5341084dff13a.csv` — 430,586,490 bytes — mtime 2026-11-20T16:27:36Z
- `CME Data/OHLC/NQ/NQ_1m_continuous.sources.json` — 15,930,818 bytes — mtime 2026-12-19T18:30:10Z

### `CFD data/TICKS`

- `CFD data/TICKS/README.md` — 3,877 bytes — mtime 2026-11-29T17:03:58Z
- `CFD data/TICKS/USTEC/USTEC_ticks_continuous.csv` — 1,912,723,786 bytes — mtime 2026-11-29T16:28:33Z
- `CFD data/TICKS/USTEC/USTEC_ticks_continuous.source.json` — 972 bytes — mtime 2026-11-29T16:33:29Z

`USTEC.7z` and `USTEC_1m_continuous.csv` (+ `.clock-audit.json`) are the pre-DATA-04 originals, retained untouched. Pre-repair backups `NQ_...pre-repair-81f5341084dff13a.csv`, `6J_...pre-repair-808e1af56f6234b3.csv` and `FDAX_...pre-repair-7b5431ed58199da8.csv` retain the exact predecessor bytes, so every replacement is reversible.

## USTEC composite seam evidence

- Seam: last IC bar `2022-07-06T09:38:00Z` then first MetaQuotes bar `2022-07-06T09:39:00Z` (1-minute contiguous, no overlap, no averaging).

| Source | ts_utc | open | high | low | close | volume |
|---|---|---:|---:|---:|---:|---:|
| IC | 2022-07-06T09:37:00Z | 11754 | 11754.7 | 11749.8 | 11750.7 | 89 |
| IC | 2022-07-06T09:38:00Z | 11750.8 | 11752.3 | 11747.8 | 11748.9 | 80 |
| IC | 2022-07-06T09:39:00Z | 11747.9 | 11751.7 | 11746.2 | 11750.4 | 87 |
| IC | 2022-07-06T09:40:00Z | 11750.2 | 11758.7 | 11749 | 11757.5 | 88 |
| MQ | 2022-07-06T09:39:00Z | 11747.4 | 11751.7 | 11746.3 | 11750.4 | 58 |
| MQ | 2022-07-06T09:40:00Z | 11750.2 | 11758.7 | 11749 | 11757.5 | 88 |

- Rows: IC alone 3,415,342; MetaQuotes alone 1,510,731; composite 3,348,911. composite ends 2026-12-18T20:59:00Z (MQ tail); IC ends 21:59:00Z.
- The composite therefore loses 1 hour of each day's tail versus IC alone and has 66,431 fewer rows. It is retained unchanged but classified BLOCKED / unapproved composite candidate until reconciled.

## Scope confirmation

- **FDAX and 6J**: authorized. Owner instruction in OpenCode message `msg_29009e20e0014e3Z6zgTlTgVl2` (2026-12-19T20:41:38Z), item 5: "Extract and patch NQ, 6J, FDAX and GC from NinjaTrader separately." The issue #56 body still says they need separate expansion; this message is that expansion and is recorded here; issue text should be updated by the owner.
- **USTEC_TICKS**: OUT OF SCOPE. Pre-existing registry entry built 2026-11-29T16:29:35Z (file mtime 2026-11-29), before DATA-04 began; tick extraction was not authorized and the file was not opened, processed or modified. Excluded from DATA-04 M1 manifest counts.

