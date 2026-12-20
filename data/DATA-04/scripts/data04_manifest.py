"""Generate the DATA-04 coverage verdict + machine-readable manifest.

Reads the local registry (data_index.json) and each builder's *.sources.json audit
sidecar, and writes one Markdown verdict plus one JSON manifest. Read-only on the
datasets themselves; it only writes into the output directory given.

The twelve M1 datasets are the DATA-04 deliverable set. Other registry entries
(e.g. the pre-existing 2026-11-29 USTEC tick series) are listed separately as
out-of-scope rather than counted as DATA-04 datasets.
"""
from __future__ import annotations
import json, sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(r"C:\Users\Administrator\Documents\Portfolio\Strategies\Building & Testing")
CFD = ROOT / "CFD data" / "OHLCV"
CME = ROOT / "CME Data" / "OHLC"

M1_KEYS = ["XAUUSD", "USTEC", "USTEC_ICMarkets", "USTEC_MetaQuotes", "DE40",
           "USDJPY", "EURJPY", "GBPJPY", "NQ", "GC", "FDAX", "6J"]

# Review status after the 2026-12-20 reconciliation pass.
STATUS = {
    "XAUUSD": ("READY", "MetaQuotes single source, owner-preferred ('perfect as they are', owner 2026-12-19). "
                        "IC overlap differs materially (4.5% closes exact, p95 |d| 0.78): no composite."),
    "USTEC": ("BLOCKED", "Unapproved composite candidate, kept unchanged. IC alone covers 2012-08-05..2026-12-18 "
                         "with 3,415,342 rows and a later tail (21:59Z vs 20:59Z) than the 3,348,911-row composite; "
                         "seam 2022-07-06T09:38Z->09:39Z; p95 |d| 27.8 over 1,502,440 common minutes. "
                         "Needs owner/coverage reconciliation before acceptance."),
    "USTEC_ICMarkets": ("READY", "Measured coverage winner for USTEC (earliest start, latest tail, most rows)."),
    "USTEC_MetaQuotes": ("LIMITED", "Kept for reference; only covers 2022-07-06 onward (1,510,731 rows)."),
    "DE40": ("LIMITED", "MetaQuotes single source, owner-preferred. IC has earlier start (2015 vs 2017) and more "
                        "rows but a stale tail (IC last 2026-11-27, MQ last 2026-12-18); no composite."),
    "USDJPY": ("READY", "MetaQuotes single source, owner-preferred; also the wider coverage (5,795,339 vs "
                        "5,368,467 IC rows)."),
    "EURJPY": ("LIMITED", "MetaQuotes single source by explicit owner preference ('perfect as they are'); "
                          "IC is the measured coverage winner (4,146,927 vs 3,275,758 rows, earlier start, "
                          "906,594 IC-only minutes). Not reconciled against coverage evidence."),
    "GBPJPY": ("LIMITED", "IC Markets only (MetaQuotes-Demo carries no GBPJPY). Tail stale: "
                          "last bar 2026-11-20T21:56Z from a 2026.hcc last written 2026-11-22."),
    "NQ": ("READY", "NinjaTrader 8 native rebuild, owner-authorized 2026-12-19; 0 errors, 0 quarantined."),
    "GC": ("READY", "NinjaTrader 8 native rebuild, owner-authorized 2026-12-19; 0 errors, 0 quarantined. "
                    "Chicago-time archive kept separate, never blended."),
    "FDAX": ("READY", "NinjaTrader 8 native rebuild; owner expansion recorded 2026-12-19 (owner message item 5: "
                      "'Extract and patch NQ, 6J, FDAX and GC from NinjaTrader separately'). 6 rows quarantined "
                      "(5 all-zero + 1 pre-existing bad bar), 0 errors."),
    "6J": ("READY", "NinjaTrader 8 native rebuild; owner expansion recorded 2026-12-19 (same message item 5). "
                    "60 rows quarantined (duplicate UTC DST artifact in 6J 12-25), 0 errors."),
}

def load(p: Path):
    if not p.exists():
        return None
    with p.open(encoding="utf-8") as fh:
        return json.load(fh)

def sidecar(sym: str, path_str: str):
    path = ROOT / path_str
    base = path.parent
    for name in (f"{path.stem}.sources.json", f"{sym}_1m_continuous.sources.json",
                 f"{sym}_1m_composite.sources.json"):
        a = load(base / name)
        if a:
            return name, a
    return None, None

def compact_audit(a: dict) -> dict:
    """Only the facts a verdict needs; keeps the manifest small and diffable."""
    blocks = [b for b in a.get("blocks", []) if b.get("rows")]
    return {
        "rows": a.get("rows"),
        "first_utc": a.get("first_utc"),
        "last_utc": a.get("last_utc"),
        "sha256": a.get("sha256"),
        "errors": len(a.get("errors", [])),
        "quarantined_rows": a.get("quarantined_row_count", len(a.get("quarantined_rows", []) or [])),
        "quarantine_reasons": sorted({q.get("reason", "").split(";")[0] for q in a.get("quarantined_rows", []) or []}),
        "prehistory_absent_contracts": len(a.get("prehistory_absent_contracts", []) or []),
        "absent_local_file_dates": len(a.get("absent_local_file_dates", []) or []),
        "contracts_with_data": len(blocks),
        "contracts_first_last": [blocks[0]["contract"], blocks[-1]["contract"]] if blocks else None,
        "files_read": len(a.get("files", []) or []),
        "conflicts": a.get("conflicts"),
        "anomalies": a.get("anomalies"),
        "staged_validation": a.get("staged_validation"),
        "clock": {k: v for k, v in (a.get("clock_provenance") or {}).items()
                  if k in ("raw_stamp", "utc_rule", "TimeZoneInfoSerializable", "GlobalMergePolicy")},
        "completeness": a.get("completeness"),
    }

def main():
    outdir = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "engine"
    outdir.mkdir(parents=True, exist_ok=True)

    idx = load(ROOT / "data_index.json") or {}
    datasets = idx.get("datasets", idx)

    manifest = {"generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
                "root": str(ROOT), "m1_datasets": M1_KEYS,
                "datasets": {}, "out_of_scope_registry_entries": {}}

    for key in M1_KEYS:
        v = datasets.get(key)
        if not v:
            manifest["datasets"][key] = {"key": key, "error": "missing from data_index.json"}
            continue
        path = ROOT / str(v.get("path", ""))
        entry = {
            "key": key,
            "data04_status": STATUS[key][0],
            "status_reason": STATUS[key][1],
            "kind": v.get("kind"),
            "path": v.get("path"),
            "rows": v.get("rows"),
            "first_utc": v.get("first_utc"),
            "last_utc": v.get("last_utc"),
            "sha256": v.get("sha256"),
            "source": v.get("source"),
            "origin": v.get("origin"),
            "roll_rule": v.get("roll_rule"),
            "timezone_rule": v.get("timezone_rule"),
            "contracts": (v.get("contracts") or [])[:6],
            "contracts_total": len(v.get("contracts") or []),
            "raw_source_status": v.get("raw_source_status"),
            "bytes_on_disk": path.stat().st_size if path.exists() else None,
        }
        name, audit = sidecar(key, str(v.get("path", "")))
        if audit:
            entry["audit_file"] = name
            entry["audit"] = compact_audit(audit)
        manifest["datasets"][key] = entry

    for key, v in sorted(datasets.items()):
        if key in M1_KEYS:
            continue
        manifest["out_of_scope_registry_entries"][key] = {
            "key": key, "kind": v.get("kind"), "path": v.get("path"),
            "rows": v.get("rows"), "built_utc": v.get("built_utc"),
            "first_utc": v.get("first_utc"), "last_utc": v.get("last_utc"),
            "reason": "Pre-existing registry entry outside the DATA-04 M1 scope; not verified, "
                      "not modified, and excluded from the M1 acceptance report. "
                      "USTEC_TICKS predates DATA-04 (built 2026-11-29T16:29:35Z, file mtime 2026-11-29); "
                      "tick extraction was not authorized in DATA-04.",
        }

    mpath = outdir / "DATA-04-manifest.json"
    mpath.write_text(json.dumps(manifest, indent=1, sort_keys=True), encoding="utf-8")

    # Markdown verdict
    lines = [
        "# DATA-04 coverage verdict",
        "",
        f"Generated {manifest['generated_utc']} from `data_index.json` and the per-dataset",
        "`*.sources.json` audit sidecars. Every row count, first/last timestamp and SHA-256",
        "below is read from the local registry, not retyped. Generating this report",
        "does not modify any dataset.",
        "",
        "Clock rule for every CFD row: `ts_utc` is true UTC derived by strict",
        "`America/New_York` localization of the provider wall clock (server = NY+7h",
        "year-round for both MetaQuotes-Demo and ICMarketsSC-Demo); `ts_ny` is the",
        "derived New York time; bars are open-stamped; `volume` is provider tick",
        "volume, not exchange-traded volume.",
        "",
        "## Status summary (2026-12-20 reconciliation pass)",
        "",
        "| Dataset | Status | Reason |",
        "|---|---|---|",
    ]
    for key in M1_KEYS:
        e = manifest["datasets"].get(key) or {}
        lines.append(f"| {key} | {e.get('data04_status', '?')} | {e.get('status_reason', '')} |")
    lines += [
        "",
        "Out of scope (kept untouched, not part of M1 acceptance):",
        "",
        "| Registry entry | Kind | Built | Rows | Reason |",
        "|---|---|---|---:|---|",
    ]
    for key, e in manifest["out_of_scope_registry_entries"].items():
        lines.append(f"| {key} | {e['kind']} | {e['built_utc']} | {e['rows']:,} | {e['reason']} |")
    lines += [
        "",
        "## CFD (MT5 `.hcc` offline decode)",
        "",
        "| Dataset | Rows | First UTC | Last UTC | SHA-256 |",
        "|---|---:|---|---|---|",
    ]
    order = ["XAUUSD", "USTEC", "USTEC_ICMarkets", "USTEC_MetaQuotes", "DE40",
             "USDJPY", "EURJPY", "GBPJPY"]
    for key in order:
        e = manifest["datasets"].get(key)
        if not e:
            continue
        lines.append(f"| {key} | {e['rows']:,} | {e['first_utc']} | {e['last_utc']} | `{(e['sha256'] or '')[:16]}` |")
    lines += [
        "",
        "## CME futures (NinjaTrader 8 native `.ncd` rebuild)",
        "",
        "| Dataset | Rows | First UTC | Last UTC | SHA-256 | Quarantined | Errors |",
        "|---|---:|---|---|---|---:|---:|",
    ]
    for key in ["NQ", "GC", "FDAX", "6J"]:
        e = manifest["datasets"].get(key)
        if not e:
            continue
        a = e.get("audit") or {}
        lines.append(f"| {key} | {e['rows']:,} | {e['first_utc']} | {e['last_utc']} | "
                     f"`{(e['sha256'] or '')[:16]}` | {a.get('quarantined_rows', 0)} | {a.get('errors', 0)} |")
    lines += [
        "",
        "Full SHA-256 values and the complete audit summary per dataset are in",
        "`DATA-04-manifest.json` beside this file.",
        "",
    ]

    # Independent re-read results, if the verifier has run.
    ver = load(outdir / "DATA-04-verify.json")
    if ver:
        lines += [
            "## Independent re-read (`data04_verify.py`)",
            "",
            "Every dataset was re-read from disk and re-hashed, and each row was checked for",
            "monotonic UTC, duplicate timestamps, `ts_utc` -> `ts_ny` America/New_York round-trip,",
            "OHLC integrity (finite, positive, high/low bounds), integer volume, and gap statistics.",
            "",
            "| Dataset | Rows | Index rows match | SHA match | Non-monotonic | Duplicates | NY mismatch | Non-finite OHLC | Non-positive OHLC | Bad H/L | Bad volume | Malformed | Gaps > 1m |",
            "|---|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
        ]
        for key in [k for k in order if k in ver] + [k for k in ["NQ", "GC", "FDAX", "6J"] if k in ver]:
            r = ver[key]
            lines.append(
                f"| {key} | {r['rows']:,} | {r['index_rows_match']} | {r['index_sha_match']} | "
                f"{r['non_monotonic_ts']} | {r.get('duplicate_ts', 0)} | {r['ts_ny_mismatch']} | "
                f"{r.get('nonfinite_ohlc', 0)} | {r.get('nonpositive_ohlc', 0)} | {r.get('hl_invalid', 0)} | "
                f"{r['volume_non_integer']} | {r.get('malformed_rows', 0)} | {r['gaps_over_1m']:,} |")
        lines += ["", "Gaps are reported, never filled. Market closures (weekends, holidays, daily",
                  "maintenance) are expected; the largest gaps per dataset are in the JSON.", ""]

    ov = load(outdir / "DATA-04-overlap.json")
    if ov:
        lines += [
            "## IC Markets vs MetaQuotes overlap (same CFD instrument)",
            "",
            "IC minutes decoded from `.hcc`; MetaQuotes minutes read from the canonical CSV. Join",
            "key is the derived New York minute, so a clock-convention error would show up as a",
            "near-zero common count, not as a plausible small offset. IC parser conflicts/anomalies",
            "are retained per file in `ic_parser`.",
            "",
            "| Dataset | IC minutes | MQ minutes | Common | IC only | MQ only | Close exact | OHLC exact | Volume exact | median |\\|d\\| p95 | max |",
            "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
        ]
        for key in order:
            r = ov.get(key)
            if not r or r.get("status") != "compared":
                continue
            lines.append(
                f"| {key} | {r['ic_minutes']:,} | {r['mq_minutes']:,} | {r['common_minutes']:,} | "
                f"{r['ic_only_minutes']:,} | {r['mq_only_minutes']:,} | {r['close_exact']:,} | "
                f"{r['ohlc_exact']:,} | {r['volume_exact']:,} | {r['close_delta_median']} | "
                f"{r['close_delta_p95']} | {r['close_delta_max']} |")
        lines += [
            "",
            "Interpretation is deliberately conservative: two feeds can agree on the clock and",
            "still be different products (different liquidity, different last-tick selection,",
            "different spread model).",
            "",
            "### Source-selection rationale",
            "",
            "- **USTEC composite**: owner asked on 2026-12-19 to stitch IC Markets and MetaQuotes;",
            "  the build uses a hard time split (never an average) at the seam. Measured coverage,",
            "  however, shows IC alone covers the same era and extends 1 hour later every day, so the",
            "  composite is retained as an **unapproved composite candidate** (BLOCKED pending",
            "  owner/coverage reconciliation) and all three USTEC files stay unchanged.",
            "- **XAUUSD, USDJPY**: MetaQuotes is both the owner preference and the wider coverage.",
            "- **DE40, EURJPY**: MetaQuotes is the explicit owner preference ('perfect as they are',",
            "  owner 2026-12-19) while IC Markets has the measured wider/earlier coverage — recorded",
            "  as owner preference (LIMITED), not as a coverage win.",
            "- **GBPJPY**: IC Markets only; stale tail disclosed.",
            "",
        ]

    (outdir / "DATA-04-coverage.md").write_text("\n".join(lines), encoding="utf-8")
    print("wrote", mpath, "and DATA-04-coverage.md")
    print("m1 datasets:", len(manifest["datasets"]),
          "out-of-scope registry entries:", len(manifest["out_of_scope_registry_entries"]))
    missing = [k for k, e in manifest["datasets"].items() if not e.get("bytes_on_disk")]
    if missing:
        print("MISSING ON DISK:", missing)

if __name__ == "__main__":
    main()
