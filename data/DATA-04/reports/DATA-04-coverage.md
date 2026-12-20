# DATA-04 coverage verdict

Generated 2026-12-20T22:31:34Z from `data_index.json` and the per-dataset
`*.sources.json` audit sidecars. Every row count, first/last timestamp and SHA-256
below is read from the local registry, not retyped. Generating this report
does not modify any dataset.

Clock rule for every CFD row: `ts_utc` is true UTC derived by strict
`America/New_York` localization of the provider wall clock (server = NY+7h
year-round for both MetaQuotes-Demo and ICMarketsSC-Demo); `ts_ny` is the
derived New York time; bars are open-stamped; `volume` is provider tick
volume, not exchange-traded volume.

## Status summary (2026-12-20 reconciliation pass)

| Dataset | Status | Reason |
|---|---|---|
| XAUUSD | READY | IC Markets only (admin directive 2026-12-20). Genuine M1 from 2017-04-05T07:22Z; earlier daily/2016-hourly rows excluded and counted. |
| USTEC | READY | IC Markets only. Single canonical replaces the composite plus the IC and MetaQuotes variants; genuine M1 from 2017-04-03T18:53Z. |
| DE40 | READY | IC Markets only. Genuine M1 from 2017-03-27T09:45Z; earlier daily/2016-hourly rows excluded and counted. |
| USDJPY | READY | IC Markets only. Genuine M1 from 1999-01-04T05:08Z; 1998 daily rows and pre-1998 rows excluded and counted. |
| EURJPY | READY | IC Markets only. Genuine M1 from 1999-01-04T11:15Z; 1998 daily rows and pre-1998 rows excluded and counted. |
| GBPJPY | READY | IC Markets only. Genuine M1 from 1999-01-04T06:38Z; 1998 daily rows and pre-1998 rows excluded and counted. |
| NQ | READY | NinjaTrader 8 native rebuild, owner-authorized 2026-12-19; 0 errors, 0 quarantined. |
| GC | READY | NinjaTrader 8 native rebuild, owner-authorized 2026-12-19; 0 errors, 0 quarantined. Chicago-time archive kept separate, never blended. |
| FDAX | READY | NinjaTrader 8 native rebuild; owner expansion recorded 2026-12-19 (owner message item 5: 'Extract and patch NQ, 6J, FDAX and GC from NinjaTrader separately'). 6 rows quarantined (5 all-zero + 1 pre-existing bad bar), 0 errors. |
| 6J | READY | NinjaTrader 8 native rebuild; owner expansion recorded 2026-12-19 (same message item 5). 60 rows quarantined (duplicate UTC DST artifact in 6J 12-25), 0 errors. |

Out of scope (kept untouched, not part of M1 acceptance):

| Registry entry | Kind | Built | Rows | Reason |
|---|---|---|---:|---|
| USTEC_TICKS | cfd_ticks | 2026-11-29T16:29:35Z | 28,548,113 | Pre-existing registry entry outside the DATA-04 M1 scope; not verified, not modified, and excluded from the M1 acceptance report. USTEC_TICKS predates DATA-04 (built 2026-11-29T16:29:35Z, file mtime 2026-11-29); tick extraction was not authorized in DATA-04. |

## CFD (MT5 `.hcc` offline decode)

| Dataset | Rows | First UTC | Last UTC | SHA-256 |
|---|---:|---|---|---|
| XAUUSD | 3,434,935 | 2017-04-05T07:22:00Z | 2026-12-18T21:56:00Z | `90752a2bf0b1b102` |
| USTEC | 3,407,279 | 2017-04-03T18:53:00Z | 2026-12-18T21:59:00Z | `8425809b4fb2252f` |
| DE40 | 3,312,820 | 2017-03-27T09:45:00Z | 2026-12-18T20:59:00Z | `af50e5b702b28d34` |
| USDJPY | 10,092,992 | 1999-01-04T05:08:00Z | 2026-12-18T21:56:00Z | `555f557297fb809c` |
| EURJPY | 10,003,474 | 1999-01-04T11:15:00Z | 2026-12-18T21:56:00Z | `bf2f6c6d3ac100d2` |
| GBPJPY | 10,126,269 | 1999-01-04T06:38:00Z | 2026-12-18T21:56:00Z | `98e68e93b66af88e` |

## Resolution boundary and excluded rows (M1-only rule)

Each canonical keeps only genuine M1 bars, starting at the first bar whose New York
minute-of-hour is non-zero. Excluded rows stay in the raw `.hcc` cache; the counts below
come from each dataset's `.sources.json` audit sidecar.

| Dataset | Boundary UTC | Rows kept | Pre-1998 excluded | Pre-boundary excluded | Post-boundary higher-TF excluded | Higher-TF days remaining | Gate |
|---|---|---:|---:|---:|---:|---:|---|
| XAUUSD | 2017-04-05T07:22:00Z | 3,434,935 | 0 | 12,064 | 0 | 0 | True |
| USTEC | 2017-04-03T18:53:00Z | 3,407,279 | 0 | 8,063 | 0 | 0 | True |
| DE40 | 2017-03-27T09:45:00Z | 3,312,820 | 0 | 7,925 | 2 | 0 | True |
| USDJPY | 1999-01-04T05:08:00Z | 10,092,992 | 6,904 | 7,029 | 0 | 0 | True |
| EURJPY | 1999-01-04T11:15:00Z | 10,003,474 | 1,217 | 1,342 | 0 | 0 | True |
| GBPJPY | 1999-01-04T06:38:00Z | 10,126,269 | 1,216 | 1,341 | 0 | 0 | True |

## CME futures (NinjaTrader 8 native `.ncd` rebuild)

| Dataset | Rows | First UTC | Last UTC | SHA-256 | Quarantined | Errors |
|---|---:|---|---|---|---:|---:|
| NQ | 5,105,824 | 2012-01-03T11:00:00Z | 2026-12-18T21:59:00Z | `3f201ff36fdf6cc9` | 0 | 0 |
| GC | 5,930,719 | 2009-12-28T05:00:00Z | 2026-12-18T21:59:00Z | `a62c91e28df7cc6a` | 0 | 0 |
| FDAX | 4,092,767 | 2009-12-28T07:00:00Z | 2026-12-18T21:03:00Z | `d0c599c7115046b7` | 6 | 0 |
| 6J | 2,407,444 | 2020-01-01T23:00:00Z | 2026-12-18T21:59:00Z | `c44cbe91f7741bab` | 60 | 0 |

Full SHA-256 values and the complete audit summary per dataset are in
`DATA-04-manifest.json` beside this file.

## Independent re-read (`data04_verify.py`)

Every dataset was re-read from disk and re-hashed, and each row was checked for
monotonic UTC, duplicate timestamps, `ts_utc` -> `ts_ny` America/New_York round-trip,
OHLC integrity (finite, positive, high/low bounds), integer volume, and gap statistics.

| Dataset | Rows | Index rows match | SHA match | Non-monotonic | Duplicates | NY mismatch | Non-finite OHLC | Non-positive OHLC | Bad H/L | Bad volume | Malformed | Gaps > 1m |
|---|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| XAUUSD | 3,434,935 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 2,953 |
| USTEC | 3,407,279 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 9,632 |
| DE40 | 3,312,820 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 29,416 |
| USDJPY | 10,092,992 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 189,475 |
| EURJPY | 10,003,474 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 139,237 |
| GBPJPY | 10,126,269 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 178,841 |
| NQ | 5,105,824 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 106,070 |
| GC | 5,930,719 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 57,761 |
| FDAX | 4,092,767 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 135,735 |
| 6J | 2,407,444 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 52,355 |

Gaps are reported, never filled. Market closures (weekends, holidays, daily
maintenance) are expected; the largest gaps per dataset are in the JSON.

## IC cache vs IC canonical consistency

Every CFD canonical is now a single IC Markets file, so the former cross-provider
overlap is void. This check decodes the IC `.hcc` cache and merges it against the IC
canonical CSV on the derived New York minute: cache-only minutes are exactly the
documented excluded sparse/pre-1998 rows, and canonical-only minutes would be an error.
IC parser conflicts/anomalies are retained per file in `ic_parser`.

| Dataset | Cache minutes | Canonical minutes | Common | Cache only (excluded) | Canonical only | Close exact | OHLC exact | Volume exact | median |\|d\| p95 | max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| XAUUSD | 3,446,999 | 3,434,935 | 3,434,935 | 12,064 | 0 | 3,434,933 | 3,434,933 | 3,434,931 | 0.0 | 0.0 | 0.53 |
| USTEC | 3,415,342 | 3,407,279 | 3,407,279 | 8,063 | 0 | 3,407,276 | 3,407,276 | 3,407,273 | 0.0 | 0.0 | 11.5 |
| DE40 | 3,320,745 | 3,312,820 | 3,312,820 | 7,925 | 0 | 3,312,814 | 3,312,814 | 3,312,813 | 0.0 | 0.0 | 5.5 |
| USDJPY | 10,093,117 | 10,092,992 | 10,092,992 | 125 | 0 | 10,092,991 | 10,092,991 | 10,092,990 | 0.0 | 0.0 | 0.002 |
| EURJPY | 10,003,599 | 10,003,474 | 10,003,474 | 125 | 0 | 10,003,474 | 10,003,474 | 10,003,474 | 0.0 | 0.0 | 0.0 |
| GBPJPY | 10,126,394 | 10,126,269 | 10,126,269 | 125 | 0 | 10,126,269 | 10,126,269 | 10,126,269 | 0.0 | 0.0 | 0.0 |

A non-zero canonical-only count, or a close/OHLC/volume mismatch, would mean the
canonical file and the retained cache disagree; both are treated as failures.

### Source-selection rationale

- **All six CFDs**: IC Markets only, per the admin directive of 2026-12-20. No MetaQuotes
  prefix, no MetaQuotes tail, no averaging, no price adjustment, no splicing.
- **Resolution boundary**: each canonical starts at the first genuine M1 bar. Earlier
  daily rows (1998-2015 for the indices and gold, 1998 for the FX pairs), the 2016
  hourly-only region and pre-1998 rows stay in the raw cache and are counted per
  instrument in the `.sources.json` audit sidecar.
- **MetaQuotes**: the raw `.hcc` caches are preserved untouched for reference; the
  MetaQuotes canonical CSVs and the USTEC composite were pruned only after their
  replacements passed every check. The unused MetaQuotes reference `.hcc` cache was
  deleted on user instruction 2026-12-20; IC raw cache is untouched.
