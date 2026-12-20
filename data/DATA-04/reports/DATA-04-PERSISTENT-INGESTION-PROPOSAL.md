# DATA-04 — persistent market-data ingestion and delivery proposal (design only)

Status: **design record, not implemented.** No R2 bucket, D1/KV binding, secret,
schedule, Worker endpoint, schema change or EdgeOS edit exists. No credential is stored
in any repository. Nothing here authorizes spend.

Admin decision of 2026-12-20: the local IC Markets-only M1 rebuild is accepted as
complete (Portfolio-Research/main `22790fa23692b4f0a34ca46ab7e2e4da0f21412f`); the
hosting and delivery design below is approved in principle. No EdgeOS changes,
hosting changes or further local deletions are authorized in that batch. This document
is the required design-only update for separate owner review.

Scope: the six canonical CFD datasets only — XAUUSD, USTEC, DE40, USDJPY, EURJPY,
GBPJPY — IC Markets only, genuine M1 bars, schema
`ts_utc,ts_ny,open,high,low,close,volume,contract`, `volume` = tick volume, clock =
strict America/New_York, bars open-stamped. MetaQuotes and the USTEC composite are
not revived. CME futures (NQ, GC, FDAX, 6J) stay on the existing local DATA-04 path
and are not part of this proposal.

---

## 1. What already exists (the part that must not be rebuilt)

| Layer | Today | Owner |
|---|---|---|
| Raw source | MT5 terminal `.hcc` cache (`ICMarketsSC-Demo`), read-only | terminal |
| Canonical CSV | `CFD data/OHLCV/<SYM>/<SYM>_1m_icmarkets.csv` + `.sources.json` | `engine/build_ic_m1.py` |
| Registry | `data_index.json` — rows, first/last UTC, SHA-256, boundary, exclusions, provenance | `engine/marketdata.py` |
| Builders | `build_ic_m1.py` (CFDs), `build_nq_native.py` (CME) | `engine/` |
| Reports | `data/DATA-04/reports/` — completion record, manifest, verify, overlap, provenance, CopyRates reconciliation | DATA-04 |

Builders are idempotent over source files: re-running on an unchanged `.hcc` set
reproduces the same rows and the same SHA-256. The current six canonicals total
**3.267 GB**.

---

## 2. Where the canonical data should live (R2 layout and revision strategy)

Preferred architecture: **Cloudflare R2 Standard** for bulk data, the **existing
EdgeOS Worker** as the controlled access layer, **D1 or the existing approved
catalogue layer** for metadata, revision records and current-version pointers,
**GitHub** for builder code, schemas, small manifests, tests and provenance only.

- Do not put multi-gigabyte OHLCV files in GitHub, D1 or browser assets.
- Do not create another Worker or another production site.
- Six separate CFD datasets, each with its own source identity and revision history.

Object layout (proposed; immutable, time-partitioned increments):

```
market-data/cfd/<SYM>/revisions/<revision>/bars-<from>_<to>.csv.gz   # or .csv / .parquet release
market-data/cfd/<SYM>/revisions/<revision>/manifest.json
market-data/cfd/<SYM>/current.json            # pointer row in D1/catalogue (not R2-only)
market-data/cfd/bundles/<bundle_id>.zip       # short-lived on-demand archive
```

Each revision records: dataset, source (`ICMarketsSC-Demo`), schema, clock rule,
volume semantics, `revision`, `base_revision`, changed interval (`from_utc`/`to_utc`),
row count, cumulative row count, cumulative SHA-256, per-object SHA-256, exclusions
summary, `revision_kind` (`increment` | `correction`), `corrects`, and
`published_at`. Increments are stored, not a full 3.27 GB replacement every six hours.
A correction creates a new identifiable revision; previously referenced research data
is never silently mutated. A restore test must reconstruct each canonical from the
revision chain and match its recorded cumulative SHA-256.

---

## 3. Six-hour ingestion and correction protocol

A read-only collector acquires closed M1 bars from the already-authenticated IC
Markets MT5 terminal session. It verifies the expected server before accepting data:
if `account_info().server` is not the expected IC Markets server, the run stops and
publishes nothing. It never logs in, never switches accounts and never imports or
calls trading functions (`order_send`, `position_*`).

Every refresh run:

1. Uses an overlap window to detect corrections and duplicate timestamps.
2. Rejects incomplete or forming bars; accepts closed M1 bars only.
3. Validates OHLC integrity, finite/positive prices, high/low bounds, integer volume,
   timestamp uniqueness/ordering, UTC→NY conversion and M1 cadence.
4. Applies the same boundary/cadence rules as `build_ic_m1.py`; no sparse daily or
   higher-timeframe rows enter a revision.
5. Is idempotent: same source state produces the same revision content and hash;
   re-publishing an existing revision is a no-op.
6. Records duplicate/gap statistics and gap lists; never fills gaps silently.
7. Publishes a new immutable revision only after verification passes.
8. Advances the current-version pointer atomically only after successful publication.
9. Reports `last_successful_sync` and `latest_available_bar_utc`; if the terminal is
   offline or source is stale, the previous revision stays current and freshness shows
   the real age. A failed collector never presents stale data as current.

A source value change against an already-published minute produces a `correction`
revision with an explicit list of corrected timestamps; consumers choose whether to
re-fetch. Fail-closed on source identity, validation or partial upload failure
(pointer not advanced; rollback is re-pointing to the previous revision).

---

## 4. Dataset metadata and revision pointer design

- D1 or existing approved catalogue layer holds: dataset row (key, name, symbol,
  source, timeframe, schema, clock rule, volume semantics, coverage, exclusions
  reference), revision records (revision id, base_revision, kind, interval, row counts,
  cumulative SHA-256, object keys, published_at, validation result) and the per-dataset
  current pointer (`revision`, `rows`, `first_utc`, `last_utc`, `last_successful_sync`,
  `latest_bar_utc`, freshness status).
- EdgeOS AI, Projects and Research use the same dataset catalogue and access contract;
  no duplicate dataset system for AI, Research or Projects.
- Python research runs record the exact dataset revision(s) and hashes used.

---

## 5. Authentication and short-lived download authorization

- Data is owner-only/private until the provider permission gate clears; no public
  bucket and no public dataset access before then.
- The existing EdgeOS Worker authenticates the owner's session, checks authorization
  and either streams data or issues a short-lived, object-specific download URL.
- R2 presigned URLs are bearer tokens: keep expiries short, scope each URL to one
  object, never expose R2 credentials to browser JavaScript.
- Account data stays behind auth and never shares a bucket with market data.

---

## 6. Individual download and on-demand ZIP64 bundle flow

Two delivery levels:

| Download | Decision |
|---|---|
| Individual instrument | Direct CSV download; Parquet also available for analytical use |
| All six CFD instruments | On-demand ZIP64 bundle |
| 7z | Deferred until comparative tests show a meaningful benefit over ZIP64 |

- The bundle contains six separate instruments, never an artificial combined series.
- Every download includes a manifest: instrument, source, timeframe, row count,
  coverage, clock and volume conventions, exclusions, revision, file sizes and SHA-256
  hashes; the bundle also has a bundle hash.
- Archives are generated from one pinned set of revisions; a six-hour update occurring
  during export must not mix dataset versions.
- Multi-gigabyte archives are not compressed inside a Free Worker (Free Worker CPU
  limit is 10 ms per request). The approved Python compute runner creates the archive;
  temporary archives are stored in R2 with a short expiry and removed automatically
  after delivery.
- Worker path: authenticate, authorize, then stream data or issue a short-lived
  object-specific URL.

---

## 7. Python runner responsibilities and temporary cleanup

- Archive creation (pinned revision), validation, and on-demand bundle generation.
- Historical-data processing and research reads bind to exact revisions and hashes.
- Temporary local working files and temporary archives are deleted when the run or
  delivery expiry completes; nothing temporary becomes canonical.

---

## 8. Free-tier capacity and hard-stop behavior

- Current six CSVs: 3.267 GB → fits inside R2 Standard's 10 GB-month free storage
  allowance and free egress; free tier includes 1,000,000 Class A and 10,000,000
  Class B operations per month. Six-hour increments add roughly 1 MB/day per dataset.
- Hard stops: set a monthly account budget/cap before first upload; fail closed when a
  cap, quota, validation or identity check fails; keep the previous pointer; provide a
  kill switch (disable the Windows scheduled task, re-point the pointer).
- EdgeOS AI requests instruments and date ranges, not repeated downloads of whole
  histories.

---

## 9. Provider permission status (gate)

IC Markets SCB terms §10.24 state that market pricing and volume data may be
proprietary and that display, dissemination or other use may be restricted. Before
uploading to R2 or enabling downloads: record the applicable agreement and obtain
written confirmation that it permits private cloud storage and owner-only access across
the owner's devices; request written clarification if necessary.

Until settled: no public dataset access, no R2 upload, no external distribution and no
EdgeOS dataset endpoint.

---

## 10. Local retention and recovery sequence

Desired end state: no permanent canonical CSV collection on this Windows machine.
**Do not delete the local canonicals now.** Deletion is gated on all of:

1. Written data-use permission for the proposed hosting and delivery.
2. Hosted objects verified against the exact six SHA-256 hashes.
3. A successful independent download and re-verification.
4. A successful restore/reconstruction test from the hosted revision chain.
5. A working, verified six-hour update cycle.
6. Confirmation that the required source-recovery material is preserved elsewhere.

After that handoff, remove the six generated canonical CSVs, staging files and
temporary exports from this machine; keep the builder, validators, tests, small
manifests and audit reports in the repository. The raw IC Markets `.hcc` cache is a
separate source archive, not an EdgeOS download asset; it must also be transferred to
a verified backup location and a tested reconstruction route preserved before removing
it from this machine. Do not sacrifice the ability to reconstruct the canonicals just
to clear local disk space.

---

## 11. EdgeOS ownership (future work packages)

| Work | Owner |
|---|---|
| Local extraction and canonical source evidence | DATA-04 #56 |
| Persistent six-hour ingestion and R2 publishing | DATA-03 #48 |
| Market-data catalogue, Settings and download interface | DATA-02 #37 |
| Private authentication and storage access | INF-01 #24 |
| Python data loading and run revision binding | ENG-01 #28 |
| On-site AI consumption (shared data access contract) | AI-04 |
| Backup, retention and operational monitoring | OPS-01 |

DATA-04 does not absorb the EdgeOS download interface or the Worker/private-storage
layer. No EdgeOS modification or deployment is authorized by this proposal.

PRIV-01 #40 remains closed and user-accepted; the old here.now account-publication hold
was superseded and here.now retirement does not reopen it. The market-data delivery
requirements here (provider data-use permission, private storage, authenticated
access) are separate from that incident.

---

## 12. Unresolved gates and proposed sequence

Unresolved gates: provider data-use written permission; R2/D1 bindings, credentials and
budget cap; EdgeOS catalogue/download implementation under DATA-02/DATA-03/INF-01;
independent download + reconstruction test; six-hour collector verification; backup of
raw IC `.hcc` and local retention handoff.

Sequence after separate approval: (1) provider permission → (2) read-only six-hour
collector design/implementation with local dry runs → (3) R2 revision publishing and
restore test → (4) Worker auth + short-lived download links, individual CSV/Parquet →
(5) on-demand ZIP64 bundle via approved Python runner → (6) independent download and
hash verification → (7) retention handoff and local cleanup gate.

No buckets, bindings, secrets, schedules, endpoints, schemas, archives, upload tokens
or public links are created by this document.
