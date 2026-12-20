# DATA-04 — IC Markets-only rebuild: seam and coverage evidence (read-only)

Generated 2026-12-20T12:29:58Z from a read-only decode of the MT5 terminal history cache plus an MQL5 `CopyRates` cross-check. No canonical dataset, raw `.hcc` file or registry entry was modified, moved or deleted by this pass.

## 0. Correction and outcome (added 2026-12-20, after the admin directive)

This document is the pre-directive, read-only evidence pass. Two of its statements were
superseded by the rebuild measurements and must not be used as current:

1. **Dense start (sections 5, 6, 10).** The "first dense bar" is not 2017-01-02 18:00 NY. The
   2017 file still carries top-of-hour bars until April. The first genuine M1 bar is
   XAUUSD `2017-04-05 03:22 NY` (`2017-04-05T07:22:00Z`), USTEC `2017-04-03 14:53 NY`
   (`2017-04-03T18:53:00Z`), DE40 `2017-03-27 05:45 NY` (`2017-03-27T09:45:00Z`); for the FX
   pairs it is USDJPY `1999-01-04 00:08 NY`, EURJPY `1999-01-04 06:15 NY`, GBPJPY
   `1999-01-04 01:38 NY`. The 2017 hourly prefix is counted inside the pre-boundary exclusions.
2. **Planned outcome (section 10) and blocking decisions (section 11).** All six were rebuilt
   IC Markets-only, verified and published; the exact files listed there were pruned after
   their replacements passed. See `DATA-04-IC-ONLY-REBUILD-COMPLETION-2026-12-20.md` for the
   executed record, final row counts, hashes, exclusions and the CopyRates reconciliation.

Section 12's account identifier and terminal directory are placeholders (`<ACCOUNT_ID>`,
`<TERMINAL_ID>`) in this tracked copy.

The MetaQuotes-Demo reference `.hcc` cache was later deleted on user instruction 2026-12-20
(20 files, 422,181,750 bytes; see `DATA-04-METAQUOTES-CACHE-DELETED-2026-12-20.json`); the IC
raw cache is untouched.

## 1. Why this pass exists

The owner refreshed IC Markets history on 2026-12-20 by opening the monthly timeframe for every required symbol, and cleared the owner rules: IC Markets primary, MetaQuotes for earlier years only, never in the tail, no price adjustment, no averaging. The admin ruling of the same day approved that policy in principle but withheld the rebuild until DE40 and USDJPY seams were verified. This document supplies that evidence and records that the seam question is now void, because the refresh removed every cross-provider boundary.

## 2. Method

- Raw provider caches decoded offline with `engine/build_metaquotes_cfd.py::parse_file` (`<q4dqiq` 60-byte records, day-summary record skipped).
- IC Markets `2026.hcc` was locked by the running terminal. A temporary volume shadow copy was created, the six locked files were copied out, and the shadow copy was deleted immediately. Live and snapshot files were then decoded separately and compared.
- Server wall clock treated as NY+7h year-round; true UTC derived from strict `America/New_York` localization; bars are open-stamped; volume is provider tick volume.
- Independent cross-check: MQL5 script `MQL5/Scripts/D04_ReadOnlyDump.mq5` (`CopyRates`, no trading calls) exported 2026 M1 bars and symbol specifications to `Terminal\Common\Files\D04_*`.

## 3. Fresh provider coverage

| Symbol | IC first (NY) | IC last (NY) | IC rows | MQ first (NY) | MQ last (NY) | MQ rows |
|---|---|---|---|---|---|---|
| XAUUSD | 1998-07-09T17:00:00 | 2026-12-18T16:56:00 | 3,446,999 | 2004-06-11T00:18:00 | 2026-12-18T15:59:00 | 7,133,236 |
| USTEC | 2012-08-05T17:00:00 | 2026-12-18T16:59:00 | 3,415,342 | 2022-07-06T05:39:00 | 2026-12-18T15:59:00 | 1,510,731 |
| DE40 | 2012-08-05T17:00:00 | 2026-12-18T15:59:00 | 3,320,745 | 2012-08-05T17:00:00 | 2026-12-18T14:59:00 | 3,199,477 |
| USDJPY | 1998-07-09T17:00:00 | 2026-12-18T16:56:00 | 10,093,117 | 2010-04-11T17:16:00 | 2026-12-18T16:59:00 | 6,195,641 |
| EURJPY | 1998-07-09T17:00:00 | 2026-12-18T16:56:00 | 10,003,599 | 2013-02-13T17:00:00 | 2026-12-18T16:59:00 | 5,146,785 |
| GBPJPY | 1998-07-09T17:00:00 | 2026-12-18T16:56:00 | 10,126,394 | not listed | — | — |

IC Markets starts 1998-07-09 17:00 NY for XAUUSD, USDJPY, EURJPY and GBPJPY and 2012-08-05 17:00 NY for USTEC and DE40, and all six end 2026-12-18 16:56-16:59 NY. MetaQuotes starts later than IC Markets for every symbol, or at the identical instant for DE40.

## 4. Consequence: the MetaQuotes prefix rule yields nothing

| Symbol | Earlier-start test | MQ prefix required | MQ tail | Canonical source |
|---|---|---|---|---|
| XAUUSD | IC 1998-07-09 vs MQ 2004-06-11 | no | forbidden | IC only |
| USTEC | IC 2012-08-05 vs MQ 2022-07-06 | no | forbidden | IC only |
| DE40 | IC 2012-08-05 vs MQ 2012-08-05 (identical) | no | forbidden | IC only |
| USDJPY | IC 1998-07-09 vs MQ 2010-04-11 | no | forbidden | IC only |
| EURJPY | IC 1998-07-09 vs MQ 2013-02-13 | no | forbidden | IC only |
| GBPJPY | IC 1998-07-09, no MQ symbol | no | forbidden | IC only |

No canonical file therefore contains a cross-provider seam. The DE40 and USDJPY seam verification the admin required has nothing left to verify: there is no "last selected source bar" followed by a "first continuation bar" from another provider in any of the six planned datasets.

## 5. IC Markets internal resolution transitions

The only remaining discontinuities are inside IC Markets history, where the broker switches from daily bars to full M1. Sparse years 1998-2015 (and FX 1998) hold one row per trading day stamped 17:00 NY; 2016 holds about 22 bars per day (see section 6).

| Symbol | Sparse years | Sparse rows | Last sparse bar (NY) | Close | First dense bar (NY) | Open | Gap (min) | Overlap |
|---|---|---|---|---|---|---|---|---|
| XAUUSD | 1998, 1999, 2000, 2001, 2002, 2003, 2004, 2005, 2006, 2007, 2008, 2009, 2010, 2011, 2012, 2013, 2014, 2015, 2016 | 10,543 | 2016-12-30 16:00 | 1152.59 | 2017-01-02 18:00 | 1150.96 | 4440 | 0 |
| USTEC | 2012, 2013, 2014, 2015, 2016 | 6,570 | 2016-12-30 16:00 | 4862.9 | 2017-01-02 18:00 | 4884.3 | 4440 | 0 |
| DE40 | 2012, 2013, 2014, 2015, 2016 | 6,553 | 2016-12-30 16:00 | 11431.4 | 2017-01-02 18:00 | 11581.1 | 4440 | 0 |
| USDJPY | 1998 | 125 | 1998-12-30 17:00 | 113.7 | 1999-01-04 00:08 | 113.47 | 6188 | 0 |
| EURJPY | 1998 | 125 | 1998-12-30 17:00 | 133.0 | 1999-01-04 06:15 | 133.82 | 6555 | 0 |
| GBPJPY | 1998 | 125 | 1998-12-30 17:00 | 188.88 | 1999-01-04 01:38 | 189.17 | 6278 | 0 |

These gaps are the ordinary year-end market closure plus the resolution change, not a provider switch. No overlapping minute exists at any transition, so no row is dropped or duplicated.

## 6. LIMIT: sparse years are daily bars, not M1

Average bars per trading day (rows divided by 260 calendar trading days):

| Symbol | 2012 | 2013 | 2014 | 2015 | 2016 | 2017 | 2018 | 2019 | 2020 | 2021 | 2022 | 2023 | 2024 | 2025 | 2026 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| XAUUSD | 1.1 | 1.0 | 1.0 | 1.0 | 21.9 | 1011.4 | 1360.3 | 1359.1 | 1363.7 | 1357.5 | 1360.7 | 1355.8 | 1367.9 | 1362.2 | 1318.5 |
| USTEC | 0.4 | 1.0 | 1.0 | 1.0 | 21.9 | 976.3 | 1338.7 | 1341.8 | 1339.3 | 1355.7 | 1361.4 | 1354.9 | 1365.0 | 1355.8 | 1321.8 |
| DE40 | 0.4 | 1.0 | 1.0 | 1.0 | 21.9 | 957.1 | 1289.9 | 1299.0 | 1322.6 | 1324.8 | 1326.5 | 1320.7 | 1309.0 | 1304.0 | 1293.4 |

For the FX pairs, 1998 is the only sparse year at 0.5-1.0 bars/day and 1999 onward is 1,047-1,147 bars/day.

The pre-2017 rows for XAUUSD, USTEC and DE40 and the 1998 rows for the FX pairs are not minute coverage: one daily bar through 2015 and about 22 bars per day in 2016, carried under an M1 timestamp. They must not be presented as M1 coverage. Two options need an explicit decision before the rebuild: (a) keep them and label the sparse region in the provenance sidecar and README; (b) keep only the dense region and start each canonical file at its first dense bar. Option (a) preserves history without inventing resolution; option (b) is cleaner for minute-level research but drops 1998-2016 for the indices.

## 7. Rows excluded by the 1998 lower bound

| Symbol | Pre-1998 files | Pre-1998 rows | First (NY) | Last (NY) |
|---|---|---|---|---|
| XAUUSD | 0 | 0 | — | — |
| USTEC | 0 | 0 | — | — |
| DE40 | 0 | 0 | — | — |
| USDJPY | 27 | 6,904 | 1971-01-03 17:00 | 1997-12-30 17:00 |
| EURJPY | 5 | 1,217 | 1993-04-26 17:00 | 1997-12-30 17:00 |
| GBPJPY | 5 | 1,216 | 1993-04-18 17:00 | 1997-12-30 17:00 |

`parse_file` rejects timestamps below 1998-07-09, so these daily rows never enter a canonical build. They are documented here so the exclusion is a recorded decision rather than an accident.

## 8. 2026 M1 completeness and independent cross-check

| Symbol | Decoded 2026 rows | Decoded range (NY) | CopyRates rows | Minute price matches | Minute volume matches |
|---|---|---|---|---|---|
| XAUUSD | 342,823 | 2026-12-18T16:56:00 | 250,000 | 249,998 | 249,996 |
| USTEC | 343,680 | 2026-12-18T16:59:00 | 250,000 | 249,997 | 249,994 |
| DE40 | 336,274 | 2026-12-18T15:59:00 | 250,000 | 249,994 | 249,993 |
| USDJPY | 360,581 | 2026-12-18T16:56:00 | 250,000 | 249,999 | 249,998 |
| EURJPY | 360,124 | 2026-12-18T16:56:00 | 250,000 | 250,000 | 250,000 |
| GBPJPY | 360,520 | 2026-12-18T16:56:00 | 250,000 | 250,000 | 250,000 |

`CopyRates` returned at most 250,000 bars per request, so the export covers 2026-04 to 2026-12 only; the decoded `.hcc` carries the full year. The handful of price differences are bars the terminal rewrote between the snapshot and the export; EURJPY and GBPJPY match exactly. The decoded cache is therefore the authoritative 2026 source, and it is complete to Friday 2026-12-18.

Live `2026.hcc` and the shadow-copy `2026.hcc` decode to identical rows and values for all six symbols (differences in file hash are container padding, not data):

| Symbol | Rows | Live-vs-snapshot row delta | Value deltas |
|---|---|---|---|
| XAUUSD | 342,823 | 0 | 0 |
| USTEC | 343,680 | 0 | 0 |
| DE40 | 336,274 | 0 | 0 |
| USDJPY | 360,581 | 0 | 0 |
| EURJPY | 360,124 | 0 | 0 |
| GBPJPY | 360,520 | 0 | 0 |

## 9. Symbol specifications (IC Markets demo, read-only)

| Symbol | Path | Digits | Tick size | Contract size | Calc mode | Volume min/step/max | Stops level | Session |
|---|---|---|---|---|---|---|---|---|
| XAUUSD | Commodities\Metals\XAUUSD | 2 | 0.0100000000 | 100.0000 | 0 | 0.010000/0.010000/100.000000 | 0 | Mon#0 01:02-23:59; Tue#0 01:02-23:59; Wed#0 01:02-23:59; Thu#0 01:02-23:59; Fri#0 01:02-23:57 |
| USTEC | Indices\Indices Spot\Major Spot Indices\USTEC | 2 | 0.0100000000 | 1.0000 | 2 | 0.100000/0.100000/250.000000 | 0 | Mon#0 01:00-23:59; Tue#0 01:00-23:59; Wed#0 01:00-23:59; Thu#0 01:00-23:59; Fri#0 01:00-23:59 |
| DE40 | Indices\Indices Spot\Major Spot Indices\DE40 | 2 | 0.0100000000 | 1.0000 | 2 | 0.100000/0.100000/250.000000 | 0 | Mon#0 01:05-02:15; Mon#1 02:16-23:59; Tue#0 01:05-02:15; Tue#1 02:16-23:59; Wed#0 01:05-02:15; W |
| USDJPY | Forex\Majors\USDJPY | 3 | 0.0010000000 | 100000.0000 | 0 | 0.010000/0.010000/200.000000 | 0 | Mon#0 00:01-23:59; Tue#0 00:01-23:59; Wed#0 00:01-23:59; Thu#0 00:01-23:59; Fri#0 00:01-23:57 |
| EURJPY | Forex\Minors\EURJPY | 3 | 0.0010000000 | 100000.0000 | 0 | 0.010000/0.010000/100.000000 | 0 | Mon#0 00:01-23:59; Tue#0 00:01-23:59; Wed#0 00:01-23:59; Thu#0 00:01-23:59; Fri#0 00:01-23:57 |
| GBPJPY | Forex\Minors\GBPJPY | 3 | 0.0010000000 | 100000.0000 | 0 | 0.010000/0.010000/100.000000 | 0 | Mon#0 00:01-23:59; Tue#0 00:01-23:59; Wed#0 00:01-23:59; Thu#0 00:01-23:59; Fri#0 00:01-23:57 |

Tick value depends on the live quote and is not a stable constant; it is recorded in `D04_specs.csv` but must not be hard-coded into any calculator.

## 10. Planned canonical outcome (not executed)

| Symbol | Canonical file | Rows | Supersedes |
|---|---|---|---|
| XAUUSD | XAUUSD_1m_icmarkets.csv | 3,446,999 | XAUUSD_1m_metaquotes.csv (7,069,509) |
| USTEC | USTEC_1m_icmarkets.csv | 3,415,342 | USTEC_1m_composite.csv (3,348,911) + ic + mq |
| DE40 | DE40_1m_icmarkets.csv | 3,320,745 | DE40_1m_metaquotes.csv (2,980,593) |
| USDJPY | USDJPY_1m_icmarkets.csv | 10,093,117 | USDJPY_1m_metaquotes.csv (5,795,339) |
| EURJPY | EURJPY_1m_icmarkets.csv | 10,003,599 | EURJPY_1m_metaquotes.csv (3,275,758) |
| GBPJPY | GBPJPY_1m_icmarkets.csv | 10,126,394 | GBPJPY_1m_icmarkets.csv (4,140,111) |

Total 40,406,196 rows against 26,610,221 today. At the measured 82.8 bytes per row this is about 3.35 GB, against 2.61 GB of CSV on disk now (including the USTEC ic and mq duplicates). Free space is about 2.5 GB; each instrument is staged, verified and pruned before the next one starts, so peak usage stays inside one instrument's working set.

## 11. Blocking decisions

1. Green light to rebuild, verify and prune, per the admin ruling that withheld it pending seam evidence.
2. Sparse-region handling: keep and label, or start at the first dense bar (section 6).
3. Whether the pre-1998 daily rows stay excluded (section 7).

Nothing above authorizes a rebuild, a deletion or an EdgeOS change on its own.

## 12. Raw cache identity and per-file hashes

Source caches (untouched by this pass):

- IC Markets: `%APPDATA%\MetaQuotes\Terminal\<TERMINAL_ID>\bases\ICMarketsSC-Demo\history\<SYMBOL>\<YYYY>.hcc`. Server `ICMarketsSC-Demo`, account `<ACCOUNT_ID>` (probe log `D04_probe_status.txt` and terminal lock names). Symbols are unsuffixed `XAUUSD`, `USTEC`, `DE40`, `USDJPY`, `EURJPY`, `GBPJPY`.
- MetaQuotes: `...\bases\MetaQuotes-Demo\history\<SYMBOL>\<YYYY>.hcc`. No GBPJPY directory exists in this cache.
- Record format: 60-byte `<q4dqiq` records decoded by `engine/build_metaquotes_cfd.py::parse_file`; one day-summary record per file skipped.

Inventory and SHA-256 for every raw `.hcc` file: `DATA-04-RAW-HCC-HASHES-2026-12-20.json` (257 files, 4,846,950,816 bytes).

| Provider | Symbol | Files | Bytes | First year | Last year |
|---|---|---|---|---|---|
| IC | XAUUSD | 29 | 209,303,196 | 1998 | 2026 |
| IC | USTEC | 15 | 210,030,336 | 2012 | 2026 |
| IC | DE40 | 15 | 202,514,886 | 2012 | 2026 |
| IC | USDJPY | 56 | 609,925,317 | 1971 | 2026 |
| IC | EURJPY | 34 | 850,510,497 | 1993 | 2026 |
| IC | GBPJPY | 34 | 857,491,293 | 1993 | 2026 |
| MQ | XAUUSD | 23 | 431,426,589 | 2004 | 2026 |
| MQ | USTEC | 5 | 108,251,061 | 2022 | 2026 |
| MQ | DE40 | 15 | 387,260,982 | 2012 | 2026 |
| MQ | USDJPY | 17 | 653,399,868 | 2010 | 2026 |
| MQ | EURJPY | 14 | 326,836,791 | 2013 | 2026 |
| MQ | GBPJPY | 0 | — | — | no symbol directory |

None of these files was modified, moved or deleted by this pass.
