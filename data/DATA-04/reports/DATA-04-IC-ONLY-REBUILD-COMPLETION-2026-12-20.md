# DATA-04 — IC Markets-only M1 rebuild: execution record (2026-12-20)

Executed under the admin directive of 2026-12-20: IC Markets only for all six CFDs, no
MetaQuotes prefix or tail, no averaging, blending, price adjustment or splicing. Each
instrument was staged alone, verified against every check, then published and only its
listed superseded CSVs were pruned. Raw `.hcc` caches are untouched.

## 1. Final canonical files

| Symbol | Canonical file | Rows | First UTC | Last UTC | Bytes | SHA-256 |
|---|---|---:|---|---|---:|---|
| XAUUSD | XAUUSD_1m_icmarkets.csv | 3,434,935 | 2017-04-05T07:22:00Z | 2026-12-18T21:56:00Z | 284,903,235 | `90752a2bf0b1b1026b03ac9900b19c2a5aadf4ec2534c2fbe3dbdf8a961b8ec6` |
| USTEC | USTEC_1m_icmarkets.csv | 3,407,279 | 2017-04-03T18:53:00Z | 2026-12-18T21:59:00Z | 275,160,057 | `8425809b4fb2252f8d88cf70f3674b1c338ba446d43e9d1e9aa24771342620f0` |
| DE40 | DE40_1m_icmarkets.csv | 3,312,820 | 2017-03-27T09:45:00Z | 2026-12-18T20:59:00Z | 265,047,067 | `af50e5b702b28d34bfe3b4a6a90639893b4146e1fb0efc0a670880384645a7c1` |
| USDJPY | USDJPY_1m_icmarkets.csv | 10,092,992 | 1999-01-04T05:08:00Z | 2026-12-18T21:56:00Z | 809,345,355 | `555f557297fb809cf38ae41524fc63b8433c7491f5a7b3ca489912a4d595d3bc` |
| EURJPY | EURJPY_1m_icmarkets.csv | 10,003,474 | 1999-01-04T11:15:00Z | 2026-12-18T21:56:00Z | 811,315,751 | `bf2f6c6d3ac100d27f0dbd4326eac2a81cb7549cccaec9f8864749c2d89453ea` |
| GBPJPY | GBPJPY_1m_icmarkets.csv | 10,126,269 | 1999-01-04T06:38:00Z | 2026-12-18T21:56:00Z | 821,643,635 | `98e68e93b66af88e87574c858ac7e691bdd0e2f900b993e4b8b4d9277755d69d` |

All six are genuine 1-minute bars only. Each file is NTFS-compressed in place; SHA-256 and
logical byte size are unchanged by compression (re-hashed after compaction).

## 2. Resolution boundary and excluded rows

Boundary rule: first bar whose New York minute-of-hour is non-zero (end of the daily and
2016 hourly-only prefix). Excluded rows stay in the raw `.hcc` cache and are counted here.

| Symbol | Boundary NY | Boundary UTC | Rows kept | Pre-1998 excluded | Pre-boundary excluded | Post-boundary higher-TF excluded | Higher-TF days remaining |
|---|---|---|---:|---:|---:|---:|---:|
| XAUUSD | 2017-04-05 03:22:00 | 2017-04-05T07:22:00Z | 3,434,935 | 0 | 12,064 | 0 | 0 |
| USTEC | 2017-04-03 14:53:00 | 2017-04-03T18:53:00Z | 3,407,279 | 0 | 8,063 | 0 | 0 |
| DE40 | 2017-03-27 05:45:00 | 2017-03-27T09:45:00Z | 3,312,820 | 0 | 7,923 | 2 | 0 |
| USDJPY | 1999-01-04 00:08:00 | 1999-01-04T05:08:00Z | 10,092,992 | 6,904 | 125 | 0 | 0 |
| EURJPY | 1999-01-04 06:15:00 | 1999-01-04T11:15:00Z | 10,003,474 | 1,217 | 125 | 0 | 0 |
| GBPJPY | 1999-01-04 01:38:00 | 1999-01-04T06:38:00Z | 10,126,269 | 1,216 | 125 | 0 | 0 |

Excluded rows by year (pre-boundary daily/hourly prefix):

| Symbol | By year |
|---|---|
| XAUUSD | 1998: 124, 1999: 259, 2000: 260, 2001: 261, 2002: 261, 2003: 261, 2004: 262, 2005: 260, 2006: 262, 2007: 473, 2008: 260, 2009: 259, 2010: 272, 2011: 311, 2012: 295, 2013: 259, 2014: 258, 2015: 258, 2016: 5,688, 2017: 1,521 |
| USTEC | 2012: 105, 2013: 259, 2014: 259, 2015: 259, 2016: 5,688, 2017: 1,493 |
| DE40 | 2012: 102, 2013: 255, 2014: 255, 2015: 257, 2016: 5,684, 2017: 1,370 |
| USDJPY | 1998: 125 |
| EURJPY | 1998: 125 |
| GBPJPY | 1998: 125 |

Post-boundary rows removed as higher-timeframe residue (isolated NY-hourly/daily day):

- **XAUUSD**: none
- **USTEC**: none
- **DE40**: 2017-12-26 17:00:00 (2017-12-26T22:00:00Z) OHLCV [13074.2, 13074.2, 13074.2, 13074.2, 1]; 2018-01-01 17:00:00 (2018-01-01T22:00:00Z) OHLCV [12854.3, 12854.3, 12854.3, 12854.3, 1]
- **USDJPY**: none
- **EURJPY**: none
- **GBPJPY**: none

2016 interval distribution confirmed before classification: XAUUSD 5,688 rows, USTEC 5,688,
DE40 5,684 — all New York minute 00 only, 3600-second spacing (hourly top-of-hour bars).
Indices/gold 2012-2015 and FX 1998 are daily bars. No row is inferred to be M1 by average.

## 3. Validation (10-check gate per instrument)

| Symbol | Schema/OHLC/volume | Independent re-read | Rows match | SHA/size match | First/last match | Pre-boundary rows | Higher-TF days left | Exclusions recorded | Registry verified | Final re-read |
|---|---|---|---|---|---|---:|---:|---|---|---|
| XAUUSD | pass | True | True | True | True | 0 | 0 | True | True | True |
| USTEC | pass | True | True | True | True | 0 | 0 | True | True | True |
| DE40 | pass | True | True | True | True | 0 | 0 | True | True | True |
| USDJPY | pass | True | True | True | True | 0 | 0 | True | True | True |
| EURJPY | pass | True | True | True | True | 0 | 0 | True | True | True |
| GBPJPY | pass | True | True | True | True | 0 | 0 | True | True | True |

Per-day post-boundary bar counts: XAUUSD 3020 days, median 1377, min 313, max 1379; USTEC 3020 days, median 1365, min 24, max 1381; DE40 2987 days, median 1352, min 156, max 1379; USDJPY 8730 days, median 1398, min 2, max 1440; EURJPY 8581 days, median 1420, min 1, max 1440; GBPJPY 8733 days, median 1419, min 1, max 1440.

Days under 50 bars post-boundary (all genuine M1 minutes, kept): XAUUSD none; USTEC 2020-03-15 (24 bars); DE40 none; USDJPY 2000-12-31 (2 bars); EURJPY 2000-05-12 (5 bars), 2000-05-26 (1 bars), 2000-08-02 (3 bars), 2000-08-16 (25 bars), 2000-12-31 (1 bars), 2009-10-31 (1 bars); GBPJPY 1999-06-20 (45 bars), 2000-12-31 (5 bars), 2009-10-31 (1 bars).

Duplicate-timestamp handling: within a year file the same timestamp can appear in several
chunk copies with differing values. Canonical takes the later chunk record (stable last
occurrence), which is what CopyRates returns; counts of extra records and conflicts:

| Symbol | Duplicate extra records | Conflict timestamps | Cross-file duplicates dropped | Truncated chunks |
|---|---:|---:|---:|---:|
| XAUUSD | 10,134 | 4 | 0 | 57 |
| USTEC | 69,458 | 6 | 0 | 0 |
| DE40 | 39,018 | 7 | 0 | 0 |
| USDJPY | 5,655 | 2 | 0 | 135 |
| EURJPY | 4,125,389 | 0 | 0 | 135 |
| GBPJPY | 4,118,550 | 0 | 0 | 136 |

## 4. Superseded CSVs pruned (only these, after all checks passed)

| Symbol | Path | Action | Old rows | Old bytes | Old SHA-256 |
|---|---|---|---:|---:|---|
| XAUUSD | CFD data/OHLCV/XAUUSD/XAUUSD_1m_metaquotes.csv | deleted_superseded | 7069509 | 574,799,738 | `6904fecdff1798e5686652720987fe714c5ed1dfbf94f0385d7dbc4fd3e0b7a9` |
| USTEC | CFD data/OHLCV/USTEC/USTEC_1m_composite.csv | deleted_superseded | 3348911 | 305,455,361 | `afc1887d3efd82ad0fe347db5efadb3a897d58307c9b39f9fe523d1a4cdba1a4` |
| USTEC | CFD data/OHLCV/USTEC/USTEC_1m_metaquotes.csv | deleted_superseded | 1510731 | 125,181,461 | `d255df93c9f1b3b99779d3696968cee6bc663ac237b16c6bd0209ec9a9d968fb` |
| USTEC | CFD data/OHLCV/USTEC/USTEC_1m_icmarkets.csv | replaced_in_place | 3415342 | 275,795,401 | `e7576582f05963beaeee78fa65aa73241f5dad33d9d4348b765010ab9db0be5e` |
| DE40 | CFD data/OHLCV/DE40/DE40_1m_metaquotes.csv | deleted_superseded | 2980593 | 238,703,306 | `2bffed9786f39d3facd2c275b664548ef9713cb0c5d6dc7616fea2a9acd97ea1` |
| USDJPY | CFD data/OHLCV/USDJPY/USDJPY_1m_metaquotes.csv | deleted_superseded | 5795339 | 475,495,554 | `4faaac2177ff017451d42f11da048bd31deb5d1a069e9b56174354b0999b8a6c` |
| EURJPY | CFD data/OHLCV/EURJPY/EURJPY_1m_metaquotes.csv | deleted_superseded | 3275758 | 271,189,542 | `479f3f28bcd8fcb2bc1246af953605a4abdd85c268ff3424a1474f9ef7aa5294` |
| GBPJPY | CFD data/OHLCV/GBPJPY/GBPJPY_1m_icmarkets.csv | replaced_in_place | 4140111 | 343,543,461 | `d26de1aa764f0bc21c8b6348bba1552b1ba647b5996ea7dc71514509909acb04` |

No other dataset, cache or report was deleted. `USTEC_ICMarkets` and `USTEC_MetaQuotes`
registry entries were removed after their files were superseded by the single IC canonical.

## 5. CopyRates 2026 reconciliation

Each export has 250,000 rows (the CopyRates per-call limit, covering 2026-04 to 2026-12).
Every exported row exists in the decoded `2026.hcc`; every row matches the last-chunk record.
The 19 earlier mismatches were all bars present as multiple chunk copies with differing
values; the export equals the later chunk record. They are 16-75 days before the export
date, so none is a forming bar or a recently closed bar. Exact timestamps and values:

| Symbol | Export rows | Unmatched under last-chunk rule | Duplicate extra records (2026) | Conflict timestamps |
|---|---:|---:|---:|---:|
| XAUUSD | 250,000 | 0 | 10,134 | 4 |
| USTEC | 250,000 | 0 | 69,458 | 6 |
| DE40 | 250,000 | 0 | 39,018 | 7 |
| USDJPY | 250,000 | 0 | 5,655 | 2 |
| EURJPY | 250,000 | 0 | 311,341 | 0 |
| GBPJPY | 250,000 | 0 | 310,254 | 0 |

### XAUUSD chunk revisions (NY time, values per chunk copy)

- `2026-12-02T05:54:00` (`2026-12-02T12:54:00Z`): 2 copies; first chunk 239 o=3629.22 h=3630.22 l=3629.01 c=3630.22 v=209; last chunk 240 o=3629.22 h=3630.34 l=3629.01 c=3630.31 v=269
- `2026-12-04T08:32:00` (`2026-12-04T15:32:00Z`): 5 copies; first chunk 242 o=3700.62 h=3704.65 l=3690.97 c=3691.33 v=3301; last chunk 246 o=3700.62 h=3704.65 l=3690.97 c=3691.33 v=3316
- `2026-12-04T11:41:00` (`2026-12-04T18:41:00Z`): 5 copies; first chunk 242 o=3751.83 h=3752.7 l=3751.09 c=3751.97 v=872; last chunk 246 o=3751.83 h=3752.7 l=3751.09 c=3751.97 v=870
- `2026-12-04T13:32:00` (`2026-12-04T20:32:00Z`): 5 copies; first chunk 242 o=3760.31 h=3760.31 l=3760.15 c=3760.15 v=14; last chunk 246 o=3760.31 h=3762.74 l=3760.06 c=3760.68 v=1071

### USTEC chunk revisions (NY time, values per chunk copy)

- `2026-11-23T03:25:00` (`2026-11-23T10:25:00Z`): 2 copies; first chunk 263 o=25840.7 h=25851.5 l=25833.6 c=25851.4 v=264; last chunk 265 o=25840.7 h=25851.5 l=25833.6 c=25851.4 v=263
- `2026-11-23T03:26:00` (`2026-11-23T10:26:00Z`): 2 copies; first chunk 263 o=25853.0 h=25858.1 l=25852.5 c=25856.5 v=12; last chunk 265 o=25853.0 h=25862.6 l=25846.9 c=25849.0 v=252
- `2026-11-30T14:31:00` (`2026-11-30T21:31:00Z`): 2 copies; first chunk 296 o=27109.6 h=27110.6 l=27099.9 c=27105.0 v=246; last chunk 297 o=27109.6 h=27110.6 l=27099.9 c=27105.0 v=245
- `2026-11-30T14:32:00` (`2026-11-30T21:32:00Z`): 2 copies; first chunk 296 o=27105.2 h=27108.9 l=27098.1 c=27099.4 v=183; last chunk 297 o=27105.2 h=27108.9 l=27096.4 c=27098.9 v=249
- `2026-12-02T12:04:00` (`2026-12-02T19:04:00Z`): 2 copies; first chunk 299 o=27341.0 h=27343.7 l=27337.9 c=27341.3 v=209; last chunk 300 o=27341.0 h=27343.7 l=27337.9 c=27341.3 v=260
- `2026-12-04T13:32:00` (`2026-12-04T20:32:00Z`): 5 copies; first chunk 302 o=26981.7 h=26982.2 l=26978.7 c=26978.7 v=5; last chunk 306 o=26981.7 h=26986.2 l=26966.2 c=26967.2 v=275

### DE40 chunk revisions (NY time, values per chunk copy)

- `2026-10-06T03:18:00` (`2026-10-06T10:18:00Z`): 26 copies; first chunk 0 o=25457.3 h=25459.3 l=25449.8 c=25454.3 v=143; last chunk 219 o=25457.3 h=25459.3 l=25449.8 c=25457.3 v=155
- `2026-10-06T03:19:00` (`2026-10-06T10:19:00Z`): 15 copies; first chunk 102 o=25457.8 h=25458.3 l=25457.8 c=25458.3 v=2; last chunk 219 o=25457.8 h=25459.3 l=25450.8 c=25455.3 v=128
- `2026-10-06T06:48:00` (`2026-10-06T13:48:00Z`): 2 copies; first chunk 218 o=25426.8 h=25426.8 l=25426.8 c=25426.8 v=1; last chunk 219 o=25426.8 h=25426.8 l=25417.8 c=25421.3 v=78
- `2026-10-07T05:07:00` (`2026-10-07T12:07:00Z`): 2 copies; first chunk 220 o=25256.8 h=25256.8 l=25255.3 c=25255.3 v=9; last chunk 221 o=25256.8 h=25256.8 l=25246.8 c=25253.3 v=95
- `2026-10-08T13:08:00` (`2026-10-08T20:08:00Z`): 2 copies; first chunk 222 o=24888.1 h=24893.6 l=24885.1 c=24890.1 v=176; last chunk 223 o=24888.1 h=24893.6 l=24885.1 c=24890.1 v=175
- `2026-10-08T13:22:00` (`2026-10-08T20:22:00Z`): 2 copies; first chunk 222 o=24919.1 h=24920.6 l=24918.6 c=24919.6 v=8; last chunk 223 o=24919.1 h=24921.6 l=24915.6 c=24917.6 v=133
- `2026-11-12T07:33:00` (`2026-11-12T14:33:00Z`): 2 copies; first chunk 248 o=26832.6 h=26834.1 l=26826.6 c=26829.1 v=49; last chunk 249 o=26832.6 h=26834.1 l=26826.6 c=26827.6 v=66

### USDJPY chunk revisions (NY time, values per chunk copy)

- `2026-11-20T15:15:00` (`2026-11-20T22:15:00Z`): 2 copies; first chunk 230 o=158.433 h=158.443 l=158.424 c=158.443 v=128; last chunk 232 o=158.433 h=158.443 l=158.424 c=158.443 v=127
- `2026-11-20T15:23:00` (`2026-11-20T22:23:00Z`): 2 copies; first chunk 230 o=158.479 h=158.491 l=158.479 c=158.479 v=52; last chunk 232 o=158.479 h=158.491 l=158.468 c=158.477 v=114

Full per-copy values are in `DATA-04-COPYRATES-RECONCILIATION-2026-12-20.json`.

## 6. Raw caches

Raw `.hcc`/`.ncd` caches were read only: not written, moved or modified by the rebuild.
Per-file SHA-256 was recorded at build time in each dataset's `.sources.json`; the
pre-rebuild inventory is in `DATA-04-RAW-HCC-HASHES-2026-12-20.json`.

Post-rebuild re-hash of the ICMarketsSC-Demo raw cache against that inventory: 183 of 183
files byte-identical, 0 mismatch, 0 missing, 2,939,775,525 bytes. The rebuild scripts only
ever opened that IC cache.

The MetaQuotes-Demo reference `.hcc` cache was unused by the IC-only rebuild and was deleted
on the user's instruction on 2026-12-20: 20 files, 422,181,750 bytes, file list and SHA-256 in
`DATA-04-METAQUOTES-CACHE-DELETED-2026-12-20.json`. The pre-rebuild hash inventory remains as
a historical record.

## 7. Excluded MetaQuotes / composite leftovers

- MetaQuotes canonical CSVs (XAUUSD, USTEC, DE40, USDJPY, EURJPY) and the USTEC composite were
  the exact files pruned after their IC replacements passed verification.
- The unused MetaQuotes reference `.hcc` cache was deleted on user instruction (20 files, 422,181,750 bytes); IC raw caches stay untouched.
- Pre-rebuild measurements in `DATA-04-IC-ONLY-REBUILD-EVIDENCE-2026-12-20.md` section 5
  listed the first dense bar as 2017-01-02 18:00 NY; the actual first genuine M1 bar is
  later (XAUUSD 2017-04-05 03:22 NY, USTEC 2017-04-03 14:53 NY, DE40 2017-03-27 05:45 NY) and
  the 2017 hourly prefix is included in the pre-boundary exclusion counts above.

