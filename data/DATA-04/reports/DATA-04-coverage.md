# DATA-04 coverage verdict

Generated 2026-12-20T01:49:36Z from `data_index.json` and the per-dataset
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
| XAUUSD | READY | MetaQuotes single source, owner-preferred ('perfect as they are', owner 2026-12-19). IC overlap differs materially (4.5% closes exact, p95 |d| 0.78): no composite. |
| USTEC | BLOCKED | Unapproved composite candidate, kept unchanged. IC alone covers 2012-08-05..2026-12-18 with 3,415,342 rows and a later tail (21:59Z vs 20:59Z) than the 3,348,911-row composite; seam 2022-07-06T09:38Z->09:39Z; p95 |d| 27.8 over 1,502,440 common minutes. Needs owner/coverage reconciliation before acceptance. |
| USTEC_ICMarkets | READY | Measured coverage winner for USTEC (earliest start, latest tail, most rows). |
| USTEC_MetaQuotes | LIMITED | Kept for reference; only covers 2022-07-06 onward (1,510,731 rows). |
| DE40 | LIMITED | MetaQuotes single source, owner-preferred. IC has earlier start (2015 vs 2017) and more rows but a stale tail (IC last 2026-11-27, MQ last 2026-12-18); no composite. |
| USDJPY | READY | MetaQuotes single source, owner-preferred; also the wider coverage (5,795,339 vs 5,368,467 IC rows). |
| EURJPY | LIMITED | MetaQuotes single source by explicit owner preference ('perfect as they are'); IC is the measured coverage winner (4,146,927 vs 3,275,758 rows, earlier start, 906,594 IC-only minutes). Not reconciled against coverage evidence. |
| GBPJPY | LIMITED | IC Markets only (MetaQuotes-Demo carries no GBPJPY). Tail stale: last bar 2026-11-20T21:56Z from a 2026.hcc last written 2026-11-22. |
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
| XAUUSD | 7,069,509 | 2004-11-15T23:06:00Z | 2026-12-18T20:59:00Z | `6904fecdff1798e5` |
| USTEC | 3,348,911 | 2012-08-05T21:00:00Z | 2026-12-18T20:59:00Z | `afc1887d3efd82ad` |
| USTEC_ICMarkets | 3,415,342 | 2012-08-05T21:00:00Z | 2026-12-18T21:59:00Z | `e7576582f05963be` |
| USTEC_MetaQuotes | 1,510,731 | 2022-07-06T09:39:00Z | 2026-12-18T20:59:00Z | `d255df93c9f1b3b9` |
| DE40 | 2,980,593 | 2017-11-14T22:00:00Z | 2026-12-18T19:59:00Z | `2bffed9786f39d3f` |
| USDJPY | 5,795,339 | 2011-05-11T21:00:00Z | 2026-12-18T21:59:00Z | `4faaac2177ff0174` |
| EURJPY | 3,275,758 | 2018-03-04T22:00:00Z | 2026-12-18T21:59:00Z | `479f3f28bcd8fcb2` |
| GBPJPY | 4,140,111 | 2015-10-11T21:05:00Z | 2026-11-20T21:56:00Z | `d26de1aa764f0bc2` |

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
| XAUUSD | 7,069,509 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 192,946 |
| USTEC | 3,348,911 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 18,028 |
| USTEC_ICMarkets | 3,415,342 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 17,695 |
| USTEC_MetaQuotes | 1,510,731 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1,577 |
| DE40 | 2,980,593 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 21,708 |
| USDJPY | 5,795,339 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 5,132 |
| EURJPY | 3,275,758 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1,418 |
| GBPJPY | 4,140,111 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 4,099 |
| NQ | 5,105,824 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 106,070 |
| GC | 5,930,719 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 57,761 |
| FDAX | 4,092,767 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 135,735 |
| 6J | 2,407,444 | True | True | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 52,355 |

Gaps are reported, never filled. Market closures (weekends, holidays, daily
maintenance) are expected; the largest gaps per dataset are in the JSON.

## IC Markets vs MetaQuotes overlap (same CFD instrument)

IC minutes decoded from `.hcc`; MetaQuotes minutes read from the canonical CSV. Join
key is the derived New York minute, so a clock-convention error would show up as a
near-zero common count, not as a plausible small offset. IC parser conflicts/anomalies
are retained per file in `ic_parser`.

| Dataset | IC minutes | MQ minutes | Common | IC only | MQ only | Close exact | OHLC exact | Volume exact | median |\|d\| p95 | max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| XAUUSD | 3,446,999 | 7,069,509 | 3,404,727 | 42,272 | 3,664,782 | 153,058 | 11,633 | 48,415 | 0.07 | 0.78 | 193.18 |
| USTEC | 3,415,342 | 1,510,731 | 1,502,440 | 1,912,902 | 8,291 | 1,104,207 | 978,561 | 1,025,760 | 0.0 | 27.8 | 838.2 |
| DE40 | 3,299,535 | 2,980,593 | 2,954,307 | 345,228 | 26,286 | 2,736,145 | 2,695,360 | 2,702,200 | 0.0 | 4.8 | 1560.5 |
| USDJPY | 5,368,467 | 5,795,339 | 5,356,473 | 11,994 | 438,866 | 2,143,452 | 1,779,593 | 1,831,981 | 0.001 | 0.012 | 2.474 |
| EURJPY | 4,146,927 | 3,275,758 | 3,240,333 | 906,594 | 35,425 | 202,223 | 5,646 | 51,448 | 0.004 | 0.048 | 1.871 |

Interpretation is deliberately conservative: two feeds can agree on the clock and
still be different products (different liquidity, different last-tick selection,
different spread model).

### Source-selection rationale

- **USTEC composite**: owner asked on 2026-12-19 to stitch IC Markets and MetaQuotes;
  the build uses a hard time split (never an average) at the seam. Measured coverage,
  however, shows IC alone covers the same era and extends 1 hour later every day, so the
  composite is retained as an **unapproved composite candidate** (BLOCKED pending
  owner/coverage reconciliation) and all three USTEC files stay unchanged.
- **XAUUSD, USDJPY**: MetaQuotes is both the owner preference and the wider coverage.
- **DE40, EURJPY**: MetaQuotes is the explicit owner preference ('perfect as they are',
  owner 2026-12-19) while IC Markets has the measured wider/earlier coverage — recorded
  as owner preference (LIMITED), not as a coverage win.
- **GBPJPY**: IC Markets only; stale tail disclosed.
