# DATA-04 — persistent market-data ingestion proposal (design only)

Status: **proposal, not implemented.** No Cloudflare, GitHub Actions, Worker, R2/D1,
secret, scheduled upload or EdgeOS schema change exists. No credential is stored in
any repository. Nothing in this document authorizes spend.

Scope: how the local datasets built under DATA-04 stay current after the local
extraction pass. Read-only collector, data-only, incapable of placing orders.

---

## 1. What already exists (the part that must not be rebuilt)

| Layer | Today | Owner |
|---|---|---|
| Raw source | MT5 terminal `.hcc` cache (`MetaQuotes-Demo`, `ICMarketsSC-Demo`), NinjaTrader `db/minute/*.ncd` | terminal, read-only |
| Canonical CSV | `CFD data/OHLCV/<SYM>/*.csv`, `CME Data/OHLC/<SYM>/*.csv`, schema `ts_utc,ts_ny,open,high,low,close,volume,contract` | `engine/` |
| Builders | `build_metaquotes_cfd.py`, `build_nq_native.py`, `build_ustec_composite.py` | `engine/` |
| Registry | `data_index.json` — rows, first/last UTC, SHA-256, clock rule, provenance | `engine/marketdata.py` |
| Audit sidecars | `<SYM>_1m_continuous.sources.json`, `USTEC_1m_composite.sources.json` | builders |
| Journal | `journal/runs.jsonl` | `engine/marketdata.py` |

Every builder is already **idempotent over source files**: re-running on an unchanged
`.hcc`/`.ncd` set reproduces the same rows and the same SHA-256. That property is the
whole basis of the update path below — no new diff engine is needed.

---

## 2. Three jobs, deliberately separated

1. **Collect** (local, Windows): read new raw bars from the terminal, append to the
   canonical CSV, re-register, re-hash.
2. **Publish** (network): push a compact incremental payload to storage EdgeOS reads.
3. **Serve** (EdgeOS): read-only API over that storage.

They fail independently. A dead network must never block a local build, and a broken
local terminal must never corrupt what EdgeOS already serves.

---

## 3. Collector (local, read-only)

Runs on the Windows machine as a scheduled task, one process per source.

**MT5 CFD.** Python `MetaTrader5` package, `initialize(path=...)` against the existing
terminal, then `copy_rates_range(symbol, TIMEFRAME_M1, from, to)`. Read-only calls
only: `initialize`, `copy_rates_range`, `symbol_info`, `terminal_info`. The collector
module must not import or call any trading function (`order_send`, `position_*`).

Two hard constraints learned in DATA-04:

- `initialize()` attaches to the **currently logged-in account**, so it inherits
  whichever server the owner has open. The collector must read `account_info().server`
  and refuse to write unless it matches the expected server for that dataset. A
  mismatch is a *stop*, not a retry.
- Terminal login state is the owner's. The collector never logs in, never switches
  account, never requests credentials.

**NinjaTrader.** No supported headless API. Two options, both owner-dependent:

- (a) NinjaScript `AddOn`/`Strategy` that writes the same canonical CSV on a timer,
  using `BarsRequest` for the rolling window. Preferred: no external process, no
  file parsing of `.ncd`.
- (b) Keep the current `.ncd` decoder and require the owner to leave NT8 running and
  its minute data current. Cheaper, but the collector cannot tell "no new bars" from
  "NT8 was closed all week" — it needs an explicit freshness assertion from the owner
  or from NT8's own last-write timestamp.

Until (a) exists, NT8 is **manual**: the owner runs `build_nq_native.py` after an NT8
data update. Do not pretend this is automated.

**Append rule.** The collector only appends bars strictly newer than
`last_utc` in `data_index.json`, and only after verifying that the last *N* existing
bars in the canonical CSV match the source byte-for-byte on OHLCV. If they do not
match, the run stops and reports a revision conflict (§6) instead of appending.

**Composite (USTEC only).** The composite is rebuilt, not appended: its IC prefix is
frozen at the seam, its MetaQuotes suffix is rebuilt from source. Rebuild cost is
~90 s, so it runs whenever the suffix moves.

---

## 4. Publish payload

Per dataset, per run, one immutable object plus a mutable pointer.

```
market-data/v1/<dataset>/<revision>/bars.parquet.zst   # only the new rows
market-data/v1/<dataset>/<revision>/meta.json          # see below
market-data/v1/<dataset>/latest.json                   # pointer: {revision, rows, last_utc}
```

`meta.json`:

```json
{
  "dataset": "NQ", "source": "NinjaTrader8", "kind": "futures",
  "revision": "2026-12-19T22:10:04Z",
  "base_revision": "2026-12-18T22:04:11Z",
  "from_utc": "2026-12-18T22:00:00Z", "to_utc": "2026-12-19T22:00:00Z",
  "rows": 1440, "cumulative_rows": 5105824, "cumulative_sha256": "3f201ff3...",
  "schema": ["ts_utc","ts_ny","open","high","low","close","volume","contract"],
  "clock_rule": "NT8 .ncd ET-local close stamp -> utc - 60s; strict America/New_York",
  "volume_semantics": "exchange volume",
  "previous_object": "market-data/v1/NQ/2026-12-18T22:04:11Z/bars.parquet.zst"
}
```

Why increments and not the whole file: NQ alone is 415 MB CSV; the daily increment is
~1 MB. Parquet + zstd cuts that again, roughly 4×.

`cumulative_sha256` is what makes the store verifiable: a consumer can rebuild the
whole series from the chain of increments and compare to one hash, without trusting
any individual upload.

---

## 5. Storage and EdgeOS read path

| Need | Choice | Why |
|---|---|---|
| Bulk bar objects | **R2** | no egress fee, S3 API, immutable object per revision |
| Pointer + dataset catalogue | **KV** (or D1 table) | one small read per request |
| Query/index | **D1** optional | only if EdgeOS needs cross-dataset SQL; a KV pointer plus R2 range reads covers charts |
| Code, schema, manifests | **GitHub** | diffable, reviewable; **not** bulk bars |

GitHub is the wrong store for OHLCV: 400 MB per dataset, per revision, with no
immutable-per-revision semantics and hard repo size limits. Keep only `meta.json`
chain summaries and the schema in git.

Read path: `GET /api/data/<dataset>/manifest` → pointer from KV; `GET /api/data/<dataset>/bars?from=&to=`
→ Worker reads R2, filters, returns JSON or Arrow. Public read, no auth, because
market data is not account data. **Account data stays behind auth and never shares a
bucket with market data** — that separation is PRIV-01's lesson.

---

## 6. Correctness rules

- **Idempotency.** Object key = `<dataset>/<revision>`. Re-uploading the same
  revision is a no-op; R2 `If-None-Match` on the object makes it cheap.
- **Revision conflict.** If new source bars change an already-published minute
  (provider corrections do happen), publish a *new* revision with
  `"revision_kind": "correction"` and an explicit `corrects: [ts...]` list. Never
  mutate a published object. Consumers choose whether to re-fetch.
- **Gap repair.** A run that sees a gap in the source larger than the market's normal
  closed window records `gaps: [[from,to,minutes]]` in `meta.json`. It does not fill
  it. Backfill is a separate, explicitly triggered job that re-reads a date range and
  publishes a correction revision.
- **Clock.** `ts_utc` is derived once, at collect time, by the same rules the local
  builders use. The publisher never re-derives it. Every payload carries `clock_rule`.
- **Volume.** `volume_semantics` is mandatory (`tick_volume` for CFD,
  `exchange_volume` for CME). A consumer that mixes the two is a bug in the consumer,
  but the field makes it detectable.
- **Freshness.** `latest.json` carries `published_at`. EdgeOS shows the data timestamp
  to the user; it never presents a stale series as live.

---

## 7. Failure handling

| Failure | Behaviour |
|---|---|
| Terminal not running / not logged in | collector exits non-zero, publishes nothing, writes a local run record |
| Wrong server on the terminal | stop; do not write; alert |
| Source has fewer bars than the canonical tail | stop; report truncation, do not publish |
| Source bar differs from canonical | correction revision path |
| Upload fails mid-run | object write is atomic per revision; pointer not advanced, so consumers still see the previous revision |
| Two collectors run at once | single-instance mutex on the Windows task plus `base_revision` precondition on publish; a stale base is rejected |
| Bad payload reaches R2 | pointer still points at the previous revision; roll back by repointing |

**Rollback** is one KV write: point `latest.json` at the previous revision. No data
deletion, no schema migration.

---

## 8. Cost and limits (order of magnitude, not a quote)

- R2: ~3 GB total for all 12 datasets compressed, ~1 MB/day growth. Storage and
  Class A writes sit inside the free tier; Class B reads dominate and are cheap.
- Workers: one request per chart range. Free tier is enough for a single user;
  the first thing that would exceed it is per-minute polling from many clients.
- KV: one pointer read per manifest request.
- No paid data source, no egress charge, no GPU.

Set a hard monthly cap on the Cloudflare account before the first upload, and a
kill switch: disable the scheduled task on Windows, repoint `latest.json`, done.

---

## 9. What this proposal does NOT do

- Does not touch `FivePercentOnline-Real` or any trading terminal session beyond
  read-only rate queries.
- Does not put MT5 credentials, upload tokens or account data in any repository.
- Does not implement Cloudflare, Workers, R2, D1, KV, Actions or EdgeOS schema
  changes. Those are separate, explicitly authorized tasks.
- Does not promote, backtest or claim validity for any dataset.

---

## 10. Proposed sequence, if the owner approves

1. Collector for MT5 CFD only, writing locally, no network. One dataset (XAUUSD).
   Prove idempotency: two runs, same SHA-256.
2. Add the publish step to R2 for that one dataset; verify a rebuild from the
   increment chain reproduces `cumulative_sha256`.
3. EdgeOS read endpoint, read-only, for that dataset.
4. Widen to the remaining CFD datasets.
5. NT8 path: decide (a) NinjaScript writer vs (b) manual + freshness assertion, then
   implement whichever the owner picks.
6. Only then schedule anything.
