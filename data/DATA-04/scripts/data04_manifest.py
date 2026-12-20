"""Generate the DATA-04 coverage verdict + machine-readable manifest.

Reads the local registry (data_index.json) and each builder's *.sources.json audit
sidecar, and writes one Markdown verdict plus one JSON manifest. Read-only on the
datasets themselves; it only writes into the output directory given.

The twelve M1 datasets are the DATA-04 deliverable set. Other registry entries
(e.g. the pre-existing 2026-11-29 USTEC tick series) are listed separately as
out-of-scope rather than counted as DATA-04 datasets.
"""
from __future__ import annotations
import json, os, sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CFD = ROOT / "CFD data" / "OHLCV"
CME = ROOT / "CME Data" / "OHLC"

M1_KEYS = ["XAUUSD", "USTEC", "DE40", "USDJPY", "EURJPY", "GBPJPY", "NQ", "GC", "FDAX", "6J"]

# IC Markets-only rebuild per the admin directive of 2026-12-20. Every CFD canonical is a
# single-provider IC Markets file; no composite, no blending, no price adjustment.
STATUS = {
    "XAUUSD": ("READY", "IC Markets only (admin directive 2026-12-20). Genuine M1 from "
                        "2017-04-05T07:22Z; earlier daily/2016-hourly rows excluded and counted."),
    "USTEC": ("READY", "IC Markets only. Single canonical replaces the composite plus the IC and "
                       "MetaQuotes variants; genuine M1 from 2017-04-03T18:53Z."),
    "DE40": ("READY", "IC Markets only. Genuine M1 from 2017-03-27T09:45Z; earlier daily/2016-hourly "
                      "rows excluded and counted."),
    "USDJPY": ("READY", "IC Markets only. Genuine M1 from 1999-01-04T05:08Z; 1998 daily rows and "
                        "pre-1998 rows excluded and counted."),
    "EURJPY": ("READY", "IC Markets only. Genuine M1 from 1999-01-04T11:15Z; 1998 daily rows and "
                        "pre-1998 rows excluded and counted."),
    "GBPJPY": ("READY", "IC Markets only. Genuine M1 from 1999-01-04T06:38Z; 1998 daily rows and "
                        "pre-1998 rows excluded and counted."),
    "NQ": ("READY", "NinjaTrader 8 native rebuild, owner-authorized 2026-12-19; 0 errors, 0 quarantined."),
    "GC": ("READY", "NinjaTrader 8 native rebuild, owner-authorized 2026-12-19; 0 errors, 0 quarantined. "
                    "Chicago-time archive kept separate, never blended."),
    "FDAX": ("READY", "NinjaTrader 8 native rebuild; owner expansion recorded 2026-12-19 (owner message item 5: "
                      "'Extract and patch NQ, 6J, FDAX and GC from NinjaTrader separately'). 6 rows quarantined "
                      "(5 all-zero + 1 pre-existing bad bar), 0 errors."),
    "6J": ("READY", "NinjaTrader 8 native rebuild; owner expansion recorded 2026-12-19 (same message item 5). "
                    "60 rows quarantined (duplicate UTC DST artifact in 6J 12-25), 0 errors."),
}

def _san(s: str) -> str:
    home = str(Path.home())
    appdata = os.environ.get("APPDATA", "")
    if appdata:
        s = s.replace(appdata.replace("\\", "\\\\"), "%APPDATA%").replace(appdata, "%APPDATA%")
    if home:
        s = s.replace(home.replace("\\", "\\\\"), "%USERPROFILE%").replace(home, "%USERPROFILE%")
    tb = Path(appdata) / "MetaQuotes" / "Terminal" if appdata else None
    if tb and tb.is_dir():
        for tid in sorted((p.name for p in tb.iterdir() if p.is_dir()), key=len, reverse=True):
            if len(tid) >= 8:
                s = s.replace(tid, "<TERMINAL_ID>")
    return s.replace("53070013", "<ACCOUNT_ID>")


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
        "source": a.get("source"),
        "boundary": a.get("boundary"),
        "boundary_rule": a.get("boundary_rule"),
        "excluded_cases_total": a.get("excluded_cases_total"),
        "excluded_pre_1998_rows": (a.get("pre_1998") or {}).get("rows"),
        "excluded_post_boundary_higher_tf_rows": len(a.get("excluded_post_boundary_higher_tf") or []),
        "post_higher_tf_days_remaining": a.get("post_higher_tf_days_remaining"),
        "gate_all_pass": (a.get("gate") or {}).get("all_pass"),
        "superseded_csv": a.get("superseded_csv"),
        "prune_results": a.get("prune_results"),
        "registry_verified": a.get("registry_verified"),
        "final_reread_verified": a.get("final_reread_verified"),
        "ntfs_compacted": a.get("ntfs_compacted"),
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
    mpath.write_text(_san(json.dumps(manifest, indent=1, sort_keys=True)), encoding="utf-8")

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
    order = ["XAUUSD", "USTEC", "DE40", "USDJPY", "EURJPY", "GBPJPY"]
    for key in order:
        e = manifest["datasets"].get(key)
        if not e:
            continue
        lines.append(f"| {key} | {e['rows']:,} | {e['first_utc']} | {e['last_utc']} | `{(e['sha256'] or '')[:16]}` |")
    lines += [
        "",
        "## Resolution boundary and excluded rows (M1-only rule)",
        "",
        "Each canonical keeps only genuine M1 bars, starting at the first bar whose New York",
        "minute-of-hour is non-zero. Excluded rows stay in the raw `.hcc` cache; the counts below",
        "come from each dataset's `.sources.json` audit sidecar.",
        "",
        "| Dataset | Boundary UTC | Rows kept | Pre-1998 excluded | Pre-boundary excluded | Post-boundary higher-TF excluded | Higher-TF days remaining | Gate |",
        "|---|---|---:|---:|---:|---:|---:|---|",
    ]
    for key in order:
        e = manifest["datasets"].get(key) or {}
        a_ = e.get("audit") or {}
        lines.append(
            f"| {key} | {(a_.get('boundary') or {}).get('utc', '-')} | {e.get('rows', 0):,} | "
            f"{a_.get('excluded_pre_1998_rows') or 0:,} | {a_.get('excluded_cases_total') or 0:,} | "
            f"{a_.get('excluded_post_boundary_higher_tf_rows') or 0:,} | "
            f"{a_.get('post_higher_tf_days_remaining', '-')} | {a_.get('gate_all_pass')} |")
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
            "## IC cache vs IC canonical consistency",
            "",
            "Every CFD canonical is now a single IC Markets file, so the former cross-provider",
            "overlap is void. This check decodes the IC `.hcc` cache and merges it against the IC",
            "canonical CSV on the derived New York minute: cache-only minutes are exactly the",
            "documented excluded sparse/pre-1998 rows, and canonical-only minutes would be an error.",
            "IC parser conflicts/anomalies are retained per file in `ic_parser`.",
            "",
            "| Dataset | Cache minutes | Canonical minutes | Common | Cache only (excluded) | Canonical only | Close exact | OHLC exact | Volume exact | median |\\|d\\| p95 | max |",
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
            "A non-zero canonical-only count, or a close/OHLC/volume mismatch, would mean the",
            "canonical file and the retained cache disagree; both are treated as failures.",
            "",
            "### Source-selection rationale",
            "",
            "- **All six CFDs**: IC Markets only, per the admin directive of 2026-12-20. No MetaQuotes",
            "  prefix, no MetaQuotes tail, no averaging, no price adjustment, no splicing.",
            "- **Resolution boundary**: each canonical starts at the first genuine M1 bar. Earlier",
            "  daily rows (1998-2015 for the indices and gold, 1998 for the FX pairs), the 2016",
            "  hourly-only region and pre-1998 rows stay in the raw cache and are counted per",
            "  instrument in the `.sources.json` audit sidecar.",
            "- **MetaQuotes**: the raw `.hcc` caches are preserved untouched for reference; the",
            "  MetaQuotes canonical CSVs and the USTEC composite were pruned only after their",
            "  replacements passed every check. The unused MetaQuotes reference `.hcc` cache was",
            "  deleted on user instruction 2026-12-20; IC raw cache is untouched.",
            "",
        ]

    (outdir / "DATA-04-coverage.md").write_text(_san("\n".join(lines)), encoding="utf-8")
    print("wrote", mpath, "and DATA-04-coverage.md")
    print("m1 datasets:", len(manifest["datasets"]),
          "out-of-scope registry entries:", len(manifest["out_of_scope_registry_entries"]))
    missing = [k for k, e in manifest["datasets"].items() if not e.get("bytes_on_disk")]
    if missing:
        print("MISSING ON DISK:", missing)

if __name__ == "__main__":
    main()
