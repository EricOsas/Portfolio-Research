"""Generate the DATA-04 coverage verdict + machine-readable manifest.

Reads the local registry (data_index.json) and each builder's *.sources.json audit
sidecar, and writes one Markdown verdict plus one JSON manifest. Read-only on the
datasets themselves; it only writes into the output directory given.
"""
from __future__ import annotations
import json, os, sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(r"C:\Users\Administrator\Documents\Portfolio\Strategies\Building & Testing")
CFD = ROOT / "CFD data" / "OHLCV"
CME = ROOT / "CME Data" / "OHLC"


def load(p: Path):
    if not p.exists():
        return None
    with p.open(encoding="utf-8") as fh:
        return json.load(fh)


def sidecar(sym: str, base: Path):
    for name in (f"{sym}_1m_continuous.sources.json", f"{sym}_1m_composite.sources.json"):
        a = load(base / sym / name)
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
                "root": str(ROOT), "datasets": {}}

    for key, v in sorted(datasets.items()):
        path = Path(v.get("path", ""))
        entry = {
            "key": key,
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
        base = CFD if "CFD data" in str(path) else CME
        name, audit = sidecar(key, base)
        if audit:
            entry["audit_file"] = name
            entry["audit"] = compact_audit(audit)
        manifest["datasets"][key] = entry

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
            "monotonic UTC, `ts_utc` -> `ts_ny` America/New_York round-trip, OHLC integrity",
            "(including non-positive prices), integer volume, and gap statistics.",
            "",
            "| Dataset | Rows | Index rows match | SHA match | Non-monotonic | NY mismatch | Invalid OHLC | Bad volume | Gaps > 1m |",
            "|---|---:|---|---|---:|---:|---:|---:|---:|",
        ]
        for key in [k for k in order if k in ver] + [k for k in ["NQ", "GC", "FDAX", "6J"] if k in ver]:
            r = ver[key]
            lines.append(f"| {key} | {r['rows']:,} | {r['index_rows_match']} | {r['index_sha_match']} | "
                         f"{r['non_monotonic_ts']} | {r['ts_ny_mismatch']} | {r['ohlc_invalid']} | "
                         f"{r['volume_non_integer']} | {r['gaps_over_1m']:,} |")
        lines += ["", "Gaps are reported, never filled. Market closures (weekends, holidays, daily",
                  "maintenance) are expected; the largest gaps per dataset are in the JSON.", ""]

    ov = load(outdir / "DATA-04-overlap.json")
    if ov:
        lines += [
            "## IC Markets vs MetaQuotes overlap (same CFD instrument)",
            "",
            "IC minutes decoded from `.hcc`; MetaQuotes minutes read from the canonical CSV. Join",
            "key is the derived New York minute, so a clock-convention error would show up as a",
            "near-zero common count, not as a plausible small offset.",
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
            "different spread model). Only USTEC is composited — an explicit hard time split, never",
            "an average — because MetaQuotes has no earlier coverage for it and the owner asked for",
            "the two feeds to be joined there. The other instruments keep the single provider the",
            "owner approved (MetaQuotes for XAUUSD/DE40/USDJPY/EURJPY, IC Markets for GBPJPY).",
            "",
        ]

    (outdir / "DATA-04-coverage.md").write_text("\n".join(lines), encoding="utf-8")
    print("wrote", mpath, "and DATA-04-coverage.md")
    print("datasets:", len(manifest["datasets"]))
    missing = [k for k, e in manifest["datasets"].items() if not e["bytes_on_disk"]]
    if missing:
        print("MISSING ON DISK:", missing)


if __name__ == "__main__":
    main()
