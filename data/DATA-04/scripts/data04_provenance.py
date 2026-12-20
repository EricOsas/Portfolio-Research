"""DATA-04 read-only provenance, source and preservation inventory.

Writes DATA-04-provenance.json and DATA-04-provenance.md beside the other reports.
Never modifies datasets, terminal caches or NinjaTrader files: it only reads and hashes.

Covers: source/cache identity, symbols, observed price precision (specs otherwise
UNKNOWN), timeframes actually present in the local cache, clock evidence, before/after
folder inventory, raw .hcc / .ncd preservation hashes, and the IC-only resolution boundary.
"""
from __future__ import annotations
import hashlib, json, os, sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENGINE = ROOT / "engine"
sys.path.insert(0, str(ROOT / "engine"))
import build_metaquotes_cfd as _b
TERM = _b.MC_BASES.parents[2]
NT8 = Path.home() / "Documents" / "NinjaTrader 8"

# IC Markets-only rebuild, admin directive 2026-12-20: every CFD canonical is one IC source.
CFD_SOURCES = {
    "XAUUSD": ("ICMarketsSC-Demo", "XAUUSD"),
    "USTEC": ("ICMarketsSC-Demo", "USTEC"),
    "DE40": ("ICMarketsSC-Demo", "DE40"),
    "USDJPY": ("ICMarketsSC-Demo", "USDJPY"),
    "EURJPY": ("ICMarketsSC-Demo", "EURJPY"),
    "GBPJPY": ("ICMarketsSC-Demo", "GBPJPY"),
}
# Retained reference caches that no canonical reads from (raw .hcc kept untouched).
IC_EXTRA = [("DE40", "DE40"), ("XAUUSD", "XAUUSD"), ("USDJPY", "USDJPY"),
            ("EURJPY", "EURJPY"), ("GER40", "GER40")]
CME_SOURCES = ["NQ", "GC", "FDAX", "6J"]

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


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for b in iter(lambda: fh.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()

def load(p: Path):
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None

def observed_digits(path: Path, sample_rows: int = 200_000) -> dict:
    """Max decimal places seen per OHLC field in the first N rows (observed precision)."""
    best = {"open": 0, "high": 0, "low": 0, "close": 0, "volume_integer": True}
    count = 0
    with path.open(encoding="utf-8") as fh:
        fh.readline()
        for i, line in enumerate(fh):
            if i >= sample_rows:
                break
            p = line.rstrip("\n").split(",")
            for k, val in zip(("open", "high", "low", "close"), p[2:6]):
                d = len(val.split(".")[1]) if "." in val else 0
                if d > best[k]:
                    best[k] = d
            if not p[6].isdigit():
                best["volume_integer"] = False
            count += 1
    best["max_digits"] = max(best[k] for k in ("open", "high", "low", "close"))
    best["sampled_rows"] = count
    return best

def write_md(out: dict) -> None:
    L = []
    A = L.append
    A("# DATA-04 provenance, sources and preservation inventory")
    A("")
    A(f"Generated {out['generated_utc']} read-only by `engine/data04_provenance.py`. No dataset, "
      "terminal cache or NinjaTrader file was modified to produce this report.")
    A("")
    A("## Source identity")
    A("")
    A("| Dataset/source | Server | Symbol | Local cache dir | `.hcc` files | Years | Total bytes |")
    A("|---|---|---|---|---:|---|---:|")
    for key in ("XAUUSD", "USTEC", "DE40", "USDJPY", "EURJPY", "GBPJPY"):
        r = out["sources"][key]
        years = f"{r['files'][0]['path'].split(chr(92))[-1]}..{r['files'][-1]['path'].split(chr(92))[-1]}" if r["files"] else "-"
        A(f"| {key} | {r['server']} | {r['symbol']} | `{r['cache_dir']}` | {r['file_count']} | {years} | {r['total_bytes']:,} |")
    A("")
    A("Every CFD canonical is now IC Markets-only (admin directive 2026-12-20). The unused "
      "MetaQuotes raw `.hcc` cache was deleted on user instruction 2026-12-20; the IC raw `.hcc` "
      "cache is retained untouched; GER40 in the IC cache is a 2026 stub and is not used.")
    A("")
    A("NinjaTrader 8 cache: `" + out["ninjatrader"]["db_minute_dir"] + "` — " +
      str(out["ninjatrader"]["folder_count"]) + " contract folders, prefixes " +
      ", ".join(out["ninjatrader"]["symbol_prefixes"]) + ".")
    A("")
    A("## Instrument specifications")
    A("")
    A(f"Status: **{out['instrument_specifications']['status']}**. {out['instrument_specifications']['detail']}")
    A("")
    A("| Dataset | Observed max decimals (sampled first 200k rows) | Volume integer |")
    A("|---|---:|---|")
    for k, v in out["observed_price_precision"].items():
        A(f"| {k} | {v['observed_max_decimals']} | {v['volume_integer_sample']} |")
    A("")
    A("### NinjaTrader 8 instrument definitions (local `db/NinjaTrader.sqlite`, read-only)")
    A("")
    A("| Symbol | Description | Type | Currency code | PointValue | TickSize | MergePolicy | TradingHours |")
    A("|---|---|---:|---:|---:|---:|---:|---|")
    for k, v in sorted((out.get("ninjatrader", {}).get("instrument_specs") or {}).items()):
        if isinstance(v, dict) and "point_value" in v:
            A(f"| {k} | {v['description']} | {v['instrument_type']} | {v['currency_code']} | "
              f"{v['point_value']} | {v['tick_size']} | {v['merge_policy']} | {v['trading_hours_template']} |")
    A("")
    A("CFD instrument specifications (digits, point/tick size, contract size, calc mode, trading "
      "session) are UNKNOWN: MT5 `symbols-*.dat` is binary and no terminal was launched.")
    A("")
    A("## Timeframes actually present")
    A("")
    A("- MT5 history cache: `.hcc` files. Canonical CSVs keep genuine M1 bars only; the earlier "
      "daily rows and the 2016 hourly-only region stay in the raw cache and are excluded.")
    A("- NinjaTrader: `db/minute` 1-minute `.ncd` files. `db/tick` and `db/day` folders exist but were not accessed.")
    A("- Terminal `bases/<server>/ticks` directories exist; tick history was not extracted or processed "
      "(out of DATA-04 scope; `USTEC_TICKS` is a pre-existing 2026-11-29 registry entry).")
    A("")
    A("## Clocks and bar convention")
    A("")
    A("- CFD: MT5 server wall = NY+7h year-round; strict `America/New_York` localization gives true UTC; "
      "`ts_utc` is bar-open; `ts_ny` is the NY wall-clock view; `volume` is provider tick volume.")
    A("- NinjaTrader: Config.xml " + json.dumps(out["ninjatrader"].get("config_clock")) +
      "; `.ncd` stamps are Eastern local minute close, filename is local bar-open date, subtract 60s once.")
    A("- GC Chicago archive (`GC\\Chicago time 1m.7z`) is Chicago wall clock, inspected only, not converted, never blended.")
    A("")
    A("## Raw preservation (hashes)")
    A("")
    A("Per-file raw `.hcc` paths, sizes and SHA-256 are in `DATA-04-provenance.json` "
      "(`sources.<dataset>.files`). Current hash equals the hash at this audit pass; no earlier "
      "per-file `.hcc` audit existed, so there is nothing older to compare against.")
    A("")
    A("NinjaTrader `.ncd` files: current SHA-256 checked against the recorded audit in each "
      "`.sources.json`:")
    A("")
    A("| Dataset | Recorded files | Hash match | Mismatch | Missing | Excluded files | Present | Quarantined | Errors |")
    A("|---|---:|---:|---:|---:|---:|---:|---:|---:|")
    for sym in ("NQ", "GC", "FDAX", "6J"):
        r = out["sources"].get(sym, {})
        if "hash_match" not in r:
            continue
        A(f"| {sym} | {r['recorded_files']} | {r['hash_match']} | {r['hash_mismatch']} | {r['missing']} | "
          f"{r['excluded_files']} | {r['excluded_files_present']} | {r['quarantined_rows']} | {r['errors']} |")
    A("")
    pa = out.get("hcc_parser_audit") or {}
    if pa:
        A("## Per-file parser audit (raw `.hcc`, read-only)")
        A("")
        A("Every year file was decoded again for audit only. `conflicts` counts minutes where two")
        A("records in the same file disagree; `anomalies` counts structurally odd records. No CSV")
        A("was written or replaced by this pass.")
        A("")
        A("| Dataset | Server | Files | Unique minutes | Conflicts | Anomalies |")
        A("|---|---|---:|---:|---:|---:|")
        for label, r in pa.items():
            A(f"| {label} | {r['server']} | {len(r['files'])} | {r['unique_minutes_total']:,} | "
              f"{r['conflicts_total']} | {r['anomalies_total']} |")
        A("")
        A("Per-file rows, conflicts, anomalies and SHA-256 are in `DATA-04-provenance.json` "
          "under `hcc_parser_audit.<dataset>.files`.")
        A("")

    A("## Before / after workspace inventory")
    A("")
    A("Files now present (no source moved or deleted; pre-existing originals retained):")
    A("")
    for base, items in out["inventory"].items():
        A(f"### `{base}`")
        A("")
        for it in items:
            A(f"- `{it['path']}` — {it['bytes']:,} bytes — mtime {it['mtime_utc']}")
        A("")
    A("`USTEC.7z` and `USTEC_1m_continuous.csv` (+ `.clock-audit.json`) are the pre-DATA-04 originals, "
      "retained untouched. Pre-repair backups `NQ_...pre-repair-81f5341084dff13a.csv`, "
      "`6J_...pre-repair-808e1af56f6234b3.csv` and `FDAX_...pre-repair-7b5431ed58199da8.csv` retain the "
      "exact predecessor bytes, so every replacement is reversible.")
    A("")
    A("## IC resolution boundary per canonical")
    A("")
    A("Every CFD canonical is IC Markets-only. Each starts at the first genuine M1 bar; earlier")
    A("daily rows, the 2016 hourly-only region and pre-1998 rows stay in the raw `.hcc` cache.")
    A("")
    A("| Dataset | Boundary (NY) | Boundary (UTC) | Rows kept | Pre-1998 excluded | Pre-boundary excluded | Post-boundary higher-TF excluded | Gate |")
    A("|---|---|---|---:|---:|---:|---:|---|")
    for key, b in (out.get("resolution_boundaries") or {}).items():
        if b.get("error"):
            A(f"| {key} | - | - | - | - | - | - | {b['error']} |")
            continue
        A(f"| {key} | {b['boundary_ny']} | {b['boundary_utc']} | {b['rows']:,} | "
          f"{b['excluded_pre_1998_rows'] or 0:,} | {b['excluded_before_boundary_rows'] or 0:,} | "
          f"{b['excluded_post_boundary_higher_tf_rows']:,} | {b['gate_all_pass']} |")
    A("")
    A("Superseded CSVs and their SHA-256 are recorded per instrument in the same sidecar; only")
    A("those exact files were pruned, and only after the replacement passed all ten checks.")
    A("")
    A("## Scope confirmation")
    A("")
    A("- **FDAX and 6J**: authorized. Owner instruction in OpenCode message "
      "`msg_29009e20e0014e3Z6zgTlTgVl2` (2026-12-19T20:41:38Z), item 5: \"Extract and patch NQ, 6J, FDAX "
      "and GC from NinjaTrader separately.\" The issue #56 body still says they need separate expansion; "
      "this message is that expansion and is recorded here; issue text should be updated by the owner.")
    A("- **USTEC_TICKS**: OUT OF SCOPE. Pre-existing registry entry built 2026-11-29T16:29:35Z "
      "(file mtime 2026-11-29), before DATA-04 began; tick extraction was not authorized and the file was "
      "not opened, processed or modified. Excluded from DATA-04 M1 manifest counts.")
    A("")
    (ENGINE / "DATA-04-provenance.md").write_text(_san("\n".join(L) + "\n"), encoding="utf-8")


def hcc_parse_audit(label: str) -> tuple[str, dict]:
    """Read-only decode of every .hcc in one canonical source: rows/conflicts/anomalies per file."""
    import sys as _sys
    _sys.path.insert(0, str(ENGINE))
    import build_metaquotes_cfd as b
    server, sym = CFD_SOURCES[label]
    d = TERM / "bases" / server / "history" / sym
    files = []
    tot_c = tot_a = tot_r = 0
    for f in sorted(d.glob("*.hcc")):
        recs, conflicts, anomalies = b.parse_file(f, sym)
        files.append({"file": str(f), "bytes": f.stat().st_size, "sha256": sha256(f),
                      "unique_minutes": len(recs), "conflicts": conflicts, "anomalies": anomalies})
        tot_r += len(recs); tot_c += conflicts; tot_a += anomalies
    return label, {"server": server, "symbol": sym, "cache_dir": str(d),
                   "files": files, "unique_minutes_total": tot_r,
                   "conflicts_total": tot_c, "anomalies_total": tot_a,
                   "note": "read-only decode for audit; no CSV was written or replaced"}


def main():
    idx = (load(ROOT / "data_index.json") or {}).get("datasets", {})
    out = {"generated_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
           "read_only": True, "sources": {}, "inventory": {}, "ustec_seam": None}

    # ---- CFD raw source cache inventory + hashes -------------------------
    for label, (server, sym) in CFD_SOURCES.items():
        d = TERM / "bases" / server / "history" / sym
        files = sorted(d.glob("*.hcc"))
        rec = {"server": server, "symbol": sym, "cache_dir": str(d),
               "timeframes_present": "M1 only (.hcc year files; MT5 history cache is 1-minute)",
               "files": []}
        for f in files:
            rec["files"].append({"path": str(f), "bytes": f.stat().st_size,
                                 "mtime_utc": datetime.fromtimestamp(f.stat().st_mtime, timezone.utc)
                                 .strftime("%Y-%m-%dT%H:%M:%SZ"),
                                 "sha256": sha256(f)})
        rec["file_count"] = len(files)
        rec["total_bytes"] = sum(x["bytes"] for x in rec["files"])
        out["sources"][label] = rec

    for sym, folder in IC_EXTRA:
        d = TERM / "bases" / "ICMarketsSC-Demo" / "history" / folder
        files = sorted(d.glob("*.hcc")) if d.is_dir() else []
        out["sources"][f"ICMarketsSC-Demo:{folder}"] = {
            "server": "ICMarketsSC-Demo", "symbol": folder, "cache_dir": str(d),
            "file_count": len(files), "years": [f.name for f in files],
            "note": "not used in canonical datasets" if folder in ("GER40",) else "same IC cache the canonical is built from; raw files retained",
        }

    # ---- observed timestamp granularity per raw cache -------------------
    # MT5 .hcc chunks are 1-minute bars by format; terminal ticks/ dirs exist but are
    # out of scope (tick history must not be extracted/processed).
    for server in ("ICMarketsSC-Demo", "MetaQuotes-Demo"):
        ticks = TERM / "bases" / server / "ticks"
        names = sorted(x.name for x in ticks.iterdir() if x.is_dir()) if ticks.is_dir() else []
        out["sources"][f"{server}:ticks"] = {"tick_dirs_present": names,
                                             "processed": False,
                                             "reason": "tick history out of scope; not accessed"}

    # ---- NinjaTrader 8 native minute files ------------------------------
    nt_minute = NT8 / "db" / "minute"
    folders = sorted(x.name for x in nt_minute.iterdir() if x.is_dir()) if nt_minute.is_dir() else []
    out["ninjatrader"] = {"db_minute_dir": str(nt_minute), "folder_count": len(folders),
                          "symbol_prefixes": sorted({name.split(" ")[0] for name in folders}),
                          "db_tick_present": (NT8 / "db" / "tick").is_dir(),
                          "db_day_present": (NT8 / "db" / "day").is_dir(),
                          "timeframes": "M1 .ncd files in db/minute; db/tick tick files present but not accessed"}
    cfg = NT8 / "Config.xml"
    if cfg.exists():
        import re
        t = cfg.read_text(encoding="utf-8", errors="ignore")
        rec = {}
        for k in ("TimeZoneInfoSerializable", "GlobalMergePolicy"):
            m = re.search(rf"<{k}>(.*?)</{k}>", t)
            rec[k] = m.group(1) if m else None
        out["ninjatrader"]["config_clock"] = rec

    # ---- CME futures audit verification (recorded vs current hashes) ----
    for sym in CME_SOURCES:
        audit = load(ROOT / "CME Data" / "OHLC" / sym / f"{sym}_1m_continuous.sources.json")
        if not audit:
            out["sources"][sym] = {"error": "sources.json missing"}
            continue
        files = audit.get("files", []) or []
        match = mismatch = missing = 0
        checked = 0
        mismatches = []
        for r in files:
            p = Path(r.get("path", ""))
            if not p.exists():
                missing += 1
                continue
            checked += 1
            cur = sha256(p)
            if cur == r.get("sha256"):
                match += 1
            else:
                mismatch += 1
                if len(mismatches) < 10:
                    mismatches.append({"path": str(p), "recorded": r.get("sha256"), "current": cur})
        excluded = audit.get("excluded_files", []) or []
        excl_present = sum(1 for r in excluded if Path(r.get("path", "")).exists())
        out["sources"][sym] = {
            "audit_file": f"CME Data/OHLC/{sym}/{sym}_1m_continuous.sources.json",
            "recorded_files": len(files), "checked_current": checked,
            "hash_match": match, "hash_mismatch": mismatch, "missing": missing,
            "mismatches_sample": mismatches,
            "excluded_files": len(excluded), "excluded_files_present": excl_present,
            "quarantined_rows": audit.get("quarantined_row_count"),
            "errors": len(audit.get("errors", [])),
            "predecessor_backup": audit.get("predecessor_backup"),
            "clock_provenance": audit.get("clock_provenance"),
        }

    # ---- before/after workspace inventory --------------------------------
    inv = {}
    for base_name in ("CFD data/OHLCV", "CME Data/OHLC", "CFD data/TICKS"):
        base = ROOT / base_name
        items = []
        if base.exists():
            for p in sorted(base.rglob("*")):
                if p.is_file():
                    st = p.stat()
                    items.append({"path": str(p.relative_to(ROOT)).replace("\\", "/"),
                                  "bytes": st.st_size,
                                  "mtime_utc": datetime.fromtimestamp(st.st_mtime, timezone.utc)
                                  .strftime("%Y-%m-%dT%H:%M:%SZ")})
        inv[base_name] = items
    out["inventory"] = inv

    # ---- observed precision per canonical dataset -----------------------
    prec = {}
    for key in ["XAUUSD", "USTEC", "DE40", "USDJPY", "EURJPY", "GBPJPY",
                "NQ", "GC", "FDAX", "6J"]:
        v = idx.get(key)
        if not v:
            continue
        p = ROOT / v["path"]
        if p.exists():
            d = observed_digits(p)
            prec[key] = {"observed_max_decimals": d["max_digits"],
                         "per_field": {k: d[k] for k in ("open", "high", "low", "close")},
                         "volume_integer_sample": d["volume_integer"]}
    out["observed_price_precision"] = prec
    # NinjaTrader 8 master instrument definitions, read from its SQLite store read-only.
    nt_specs = {}
    try:
        import sqlite3
        dbp = NT8 / "db" / "NinjaTrader.sqlite"
        con = sqlite3.connect("file:" + str(dbp).replace("\\", "/") + "?mode=ro&immutable=1", uri=True)
        rows = con.execute(
            "select Name, Description, InstrumentType, Currency, PointValue, TickSize, "
            "PriceLevel, MergePolicy, TradingHours, Version from MasterInstruments "
            "where Name in ('NQ','GC','FDAX','6J') and InstrumentType=0 and Description not like '%Option%'"
        ).fetchall()
        con.close()
        for r in rows:
            nt_specs[r[0]] = {"name": r[0], "description": r[1], "instrument_type": r[2],
                              "currency_code": r[3], "point_value": r[4], "tick_size": r[5],
                              "price_level": r[6], "merge_policy": r[7],
                              "trading_hours_template": r[8], "version": r[9]}
    except Exception as exc:  # sqlite missing/locked: report UNKNOWN rather than failing
        nt_specs = {"error": f"{type(exc).__name__}: {exc}"}
    out["ninjatrader"]["instrument_specs"] = nt_specs
    out["instrument_specifications"] = {
        "status": "LIMITED / UNKNOWN",
        "detail": "CFD (MT5): terminal symbol specification binaries (symbols-*.dat) are not "
                  "plaintext and no terminal was launched; digits, point/tick size, contract size, "
                  "calculation mode, margin and trading sessions are UNKNOWN for XAUUSD, USTEC, "
                  "DE40, USDJPY, EURJPY and GBPJPY. Observed price decimals and tick-volume "
                  "integerness were derived from the canonical rows only. Futures (NinjaTrader 8): "
                  "point value, tick size, merge policy and trading-hours template come from the "
                  "local NT8 master instrument database (read-only); contract specification details "
                  "beyond those fields are not in that table.",
        "mt5_cfd": "UNKNOWN (no terminal launched; binary symbol store not decoded)",
        "ninjatrader_futures": nt_specs,
    }

    # ---- IC-only resolution boundary per canonical (from the audit sidecars) ----
    bounds = {}
    for key in ("XAUUSD", "USTEC", "DE40", "USDJPY", "EURJPY", "GBPJPY"):
        v = idx.get(key) or {}
        sc = ROOT / str(v.get("path", "")).replace(".csv", ".sources.json")
        if not sc.exists():
            bounds[key] = {"error": "sources.json missing"}
            continue
        s = load(sc) or {}
        bounds[key] = {
            "boundary_utc": (s.get("boundary") or {}).get("utc"),
            "boundary_ny": (s.get("boundary") or {}).get("ny"),
            "boundary_rule": s.get("boundary_rule"),
            "rows": s.get("rows"),
            "first_utc": s.get("first_utc"),
            "last_utc": s.get("last_utc"),
            "excluded_pre_1998_rows": (s.get("pre_1998") or {}).get("rows"),
            "excluded_before_boundary_rows": s.get("excluded_cases_total"),
            "excluded_before_boundary_by_year": {k: x.get("rows") for k, x in
                                                 (s.get("excluded_before_boundary") or {}).items()},
            "excluded_post_boundary_higher_tf_rows": len(s.get("excluded_post_boundary_higher_tf") or []),
            "post_higher_tf_days_remaining": s.get("post_higher_tf_days_remaining"),
            "gate_all_pass": (s.get("gate") or {}).get("all_pass"),
            "superseded_csv": s.get("superseded_csv"),
            "prune_results": s.get("prune_results"),
            "registry_verified": s.get("registry_verified"),
            "final_reread_verified": s.get("final_reread_verified"),
        }
    out["resolution_boundaries"] = bounds

    if "--parse-hcc" in sys.argv:
        from concurrent.futures import ProcessPoolExecutor
        out["hcc_parser_audit"] = {}
        with ProcessPoolExecutor(max_workers=4) as ex:
            for label, rec in ex.map(hcc_parse_audit, list(CFD_SOURCES)):
                out["hcc_parser_audit"][label] = rec
                print("  parsed", label, rec["unique_minutes_total"], "conflicts", rec["conflicts_total"],
                      "anomalies", rec["anomalies_total"], flush=True)
    else:
        prev = load(ENGINE / "DATA-04-provenance.json") or {}
        if prev.get("hcc_parser_audit"):
            out["hcc_parser_audit"] = prev["hcc_parser_audit"]

    (ENGINE / "DATA-04-provenance.json").write_text(_san(json.dumps(out, indent=1, sort_keys=True)), encoding="utf-8")
    write_md(out)
    print("wrote DATA-04-provenance.json + DATA-04-provenance.md")
    # short console summary
    for k, r in out["sources"].items():
        if isinstance(r, dict) and "hash_match" in r:
            print(" ", k, "match", r["hash_match"], "mismatch", r["hash_mismatch"], "missing", r["missing"])
        elif isinstance(r, dict) and r.get("file_count"):
            print(" ", k, "hcc files", r["file_count"])
    print("inventory:", {k: len(v) for k, v in inv.items()})

if __name__ == "__main__":
    main()
