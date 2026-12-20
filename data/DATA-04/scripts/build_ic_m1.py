"""DATA-04 IC Markets-only M1 rebuild builder (2026-12-20 directive).

Decodes the ICMarketsSC-Demo .hcc cache offline, keeps only verified M1 bars
(from the first bar whose NY minute-of-hour is non-zero onward) and writes a
canonical CSV. Excluded (pre-1998, daily, hourly/higher-timeframe, isolated
daily-residue) rows stay in the raw cache and are counted in the audit.

Usage:
    python engine/build_ic_m1.py SYMBOL stage|verify|publish|all
"""
from __future__ import annotations
import argparse, json, os, shutil, subprocess, sys, time
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
ENGINE = ROOT / "engine"
sys.path.insert(0, str(ENGINE))
import marketdata as md
import data04_verify as v04
import build_metaquotes_cfd as _b

BASE = _b.MC_BASES.parents[1] / "ICMarketsSC-Demo" / "history"
TMP = Path(os.environ.get("TEMP") or (Path.home() / "AppData" / "Local" / "Temp")) / "opencode"
SOURCE = "ICMarketsSC-Demo"
PLACEHOLDER = "%APPDATA%/MetaQuotes/Terminal/<TERMINAL_ID>/bases/ICMarketsSC-Demo/history"
SCHEMA = md.SCHEMA
DT = np.dtype([('t', '<i8'), ('o', '<f8'), ('h', '<f8'), ('l', '<f8'), ('c', '<f8'),
               ('tv', '<i8'), ('sp', '<i4'), ('rv', '<i8')])

SYMS = {
    "XAUUSD": dict(canon="XAUUSD_1m_icmarkets.csv", supersedes=["XAUUSD_1m_metaquotes.csv"], est_rows=3434935),
    "USTEC": dict(canon="USTEC_1m_icmarkets.csv",
                  supersedes=["USTEC_1m_composite.csv", "USTEC_1m_metaquotes.csv", "USTEC_1m_icmarkets.csv"], est_rows=3407279),
    "DE40": dict(canon="DE40_1m_icmarkets.csv", supersedes=["DE40_1m_metaquotes.csv"], est_rows=3312820),
    "USDJPY": dict(canon="USDJPY_1m_icmarkets.csv", supersedes=["USDJPY_1m_metaquotes.csv"], est_rows=10092992),
    "EURJPY": dict(canon="EURJPY_1m_icmarkets.csv", supersedes=["EURJPY_1m_metaquotes.csv"], est_rows=10003474),
    "GBPJPY": dict(canon="GBPJPY_1m_icmarkets.csv", supersedes=["GBPJPY_1m_icmarkets.csv"], est_rows=10126269),
}


def state_path(sym):
    return TMP / f"d04_ic_state_{sym}.json"


def load_state(sym):
    p = state_path(sym)
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


def save_state(sym, st):
    state_path(sym).write_text(json.dumps(st, indent=1), encoding="utf-8")


def out_path(sym):
    return ROOT / "CFD data" / "OHLCV" / sym / SYMS[sym]["canon"]


def stage_path(sym):
    return out_path(sym).with_suffix(out_path(sym).suffix + ".stage")


def decode_file(path: Path, sym: str, lo: int):
    raw = path.read_bytes()
    mark = b"\x81\x00" + sym.encode("utf-16-le")
    pos = []
    p = raw.find(mark)
    while p != -1:
        pos.append(p)
        p = raw.find(mark, p + 1)
    out = []
    truncated = 0
    for i, p in enumerate(pos):
        nxt = pos[i + 1] if i + 1 < len(pos) else len(raw)
        a = p + 129 + 60
        n = (nxt - a) // 60
        if n <= 0:
            continue
        arr = np.frombuffer(raw[a:a + n * 60], dtype=DT)
        m = ((arr['t'] > lo) & (arr['t'] < 1900000000)
             & (arr['o'] > 0.0001) & (arr['o'] < 1e7)
             & (arr['h'] >= np.maximum(arr['o'], arr['c'])) & (arr['l'] <= np.minimum(arr['o'], arr['c']))
             & (arr['l'] > 0.0001) & (arr['h'] < 1e7) & (arr['l'] < 1e7)
             & (arr['c'] > 0.0001) & (arr['c'] < 1e7))
        bad = np.flatnonzero(~m)
        stop = int(bad[0]) if len(bad) else n
        if stop < n:
            truncated += 1
        if stop:
            out.append(arr[:stop].copy())
    if not out:
        return np.zeros(0, dtype=DT), len(pos), truncated
    return np.concatenate(out), len(pos), truncated


def dedupe_last(arr):
    """Stable last-occurrence-wins per timestamp (latest chunk revision, matches CopyRates)."""
    if not len(arr):
        return arr, 0, 0
    a = arr[np.argsort(arr['t'], kind='stable')]
    keep = np.r_[a['t'][1:] != a['t'][:-1], True]
    groups = int((~keep).sum())
    conflicts = 0
    if groups:
        same = a['t'][1:] == a['t'][:-1]
        eq = (same & (a['o'][1:] == a['o'][:-1]) & (a['h'][1:] == a['h'][:-1])
              & (a['l'][1:] == a['l'][:-1]) & (a['c'][1:] == a['c'][:-1])
              & (a['tv'][1:] == a['tv'][:-1]))
        gid = np.cumsum(np.r_[True, ~same]) - 1
        conflicts = int(len(np.unique(gid[:-1][same & ~eq]))) if (same & ~eq).any() else 0
    return a[keep], groups, conflicts


def ny_wall(t):
    return pd.Series(pd.to_datetime(np.asarray(t, dtype='int64') - 7 * 3600, unit='s'))


def fmt_prices(vals):
    return [f"{v:.6f}".rstrip("0").rstrip(".") or "0" for v in np.asarray(vals, dtype=float).tolist()]


def utc_str(t):
    wall = ny_wall(t)
    return wall.dt.tz_localize(md.ET, ambiguous="raise", nonexistent="raise").dt.tz_convert("UTC").dt.strftime("%Y-%m-%dT%H:%M:%SZ").tolist()


def classify_year_rows(ts):
    t = np.asarray(ts, dtype='int64')
    wall = t - 7 * 3600
    days = wall // 86400
    ud, cnt = np.unique(days, return_counts=True)
    diffs = np.diff(t)
    vals, c = np.unique(diffs, return_counts=True)
    top = sorted(zip(vals.tolist(), c.tolist()), key=lambda x: -x[1])[:8]
    all_min0 = bool((((wall // 60) % 60) == 0).all())
    daily = bool(all_min0 and int(cnt.max()) <= 2)
    return {"rows": int(len(t)), "days": int(len(ud)),
            "max_bars_per_day": int(cnt.max()) if len(cnt) else 0,
            "all_ny_minute_zero": all_min0,
            "classification": "daily" if daily else "hourly_or_higher_timeframe",
            "top_intervals_seconds": [[int(a), int(b)] for a, b in top]}


def is_higher_tf_day(ts):
    ts = np.asarray(ts, dtype='int64')
    if len(ts) == 0:
        return False
    wall = ts - 7 * 3600
    if not (((wall // 60) % 60) == 0).all():
        return False
    if len(ts) <= 2:
        return True
    d = np.diff(ts)
    return bool(((d >= 3600) & (d % 3600 == 0)).all())


def stage(sym):
    cfg = SYMS[sym]
    out = out_path(sym)
    stagef = stage_path(sym)
    d = BASE / sym
    files = sorted(d.glob("*.hcc"))
    pre1998_files = [f for f in files if int(f.stem) < 1998]
    normal_files = [f for f in files if int(f.stem) >= 1998]
    need = int(cfg["est_rows"] * 90) + 150 * 1024 * 1024
    free = shutil.disk_usage(str(ROOT)).free
    print(f"[{sym}] stage start files={len(files)} est_rows={cfg['est_rows']} free={free/1e9:.3f}GB need>={need/1e9:.3f}GB", flush=True)
    if free < need:
        raise SystemExit(f"ABORT: free {free} < required estimate {need}")

    audit = {
        "symbol": sym, "source": SOURCE,
        "source_cache_placeholder": f"{PLACEHOLDER}/{sym}",
        "canonical_file": cfg["canon"],
        "boundary_rule": "first bar whose New York minute-of-hour is non-zero (end of daily/hourly prefix)",
        "pre_1998": {"files": [], "rows": 0, "first_ny": None, "last_ny": None},
        "excluded_before_boundary": {}, "excluded_post_boundary_higher_tf": [],
        "files": [], "truncated_chunks_total": 0,
        "duplicate_extra_records": 0, "conflict_timestamps": 0,
    }
    for f in pre1998_files:
        arr, chunks, trunc = decode_file(f, sym, 0)
        audit["pre_1998"]["files"].append({"file": f.name, "bytes": f.stat().st_size, "sha256": md.sha256(f)})
        if len(arr):
            t = np.sort(np.unique(arr['t']))
            audit["pre_1998"]["rows"] += int(len(t))
            wall = ny_wall(t)
            if audit["pre_1998"]["first_ny"] is None:
                audit["pre_1998"]["first_ny"] = str(wall.iloc[0])[:19]
            audit["pre_1998"]["last_ny"] = str(wall.iloc[-1])[:19]
    print(f"[{sym}] pre-1998 files={len(audit['pre_1998']['files'])} rows={audit['pre_1998']['rows']} range={audit['pre_1998']['first_ny']}..{audit['pre_1998']['last_ny']}", flush=True)

    out.parent.mkdir(parents=True, exist_ok=True)
    if stagef.exists():
        stagef.unlink()

    boundary = None
    boundary_ny = boundary_utc = None
    total = 0
    first_utc = last_utc = None
    last_written = None
    cross_dropped = 0
    written_days = Counter()
    low_days = []

    def write_records(records):
        nonlocal total, first_utc, last_utc, last_written, cross_dropped
        if not len(records):
            return
        ts = np.asarray(records['t'], dtype='int64')
        if last_written is not None:
            keepm = ts > last_written
            if not keepm.all():
                cross_dropped += int((~keepm).sum())
                records = records[keepm]
                ts = np.asarray(records['t'], dtype='int64')
        if not len(ts):
            return
        wall = ny_wall(ts)
        utc = wall.dt.tz_localize(md.ET, ambiguous="raise", nonexistent="raise").dt.tz_convert("UTC")
        df = pd.DataFrame({
            "ts_utc": utc.dt.strftime("%Y-%m-%dT%H:%M:%SZ").tolist(),
            "ts_ny": wall.dt.strftime("%Y-%m-%dT%H:%M:%S").tolist(),
            "open": fmt_prices(records['o']), "high": fmt_prices(records['h']),
            "low": fmt_prices(records['l']), "close": fmt_prices(records['c']),
            "volume": np.asarray(records['tv'], dtype='int64'),
            "contract": sym,
        })[SCHEMA]
        df.to_csv(stagef, mode='a', header=(total == 0), index=False, lineterminator='\n')
        if first_utc is None:
            first_utc = df["ts_utc"].iloc[0]
        last_utc = df["ts_utc"].iloc[-1]
        total += len(df)
        last_written = int(ts[-1])

    def handle_groups(rows):
        """Process complete NY-day groups: exclude higher-TF residues, record day stats, write rest."""
        if not len(rows):
            return
        ts = np.asarray(rows['t'], dtype='int64')
        days = (ts - 7 * 3600) // 86400
        bnd = np.flatnonzero(np.r_[True, days[1:] != days[:-1]])
        for i, s in enumerate(bnd):
            e = int(bnd[i + 1]) if i + 1 < len(bnd) else len(ts)
            seg = rows[s:e]
            sts = ts[s:e]
            if is_higher_tf_day(sts):
                for r in seg:
                    wall = ny_wall(np.array([r['t']])).iloc[0]
                    audit["excluded_post_boundary_higher_tf"].append({
                        "ts_utc": utc_str(np.array([r['t']]))[0],
                        "ts_ny": str(wall)[:19],
                        "ohlcv": [float(r['o']), float(r['h']), float(r['l']), float(r['c']), int(r['tv'])],
                        "reason": "post-boundary isolated day with NY minute-of-hour 00 and hourly/daily spacing",
                    })
                continue
            cnt = int(e - s)
            written_days[cnt] += 1
            if cnt < 50:
                low_days.append({"day_ny": str(ny_wall(np.array([sts[0]])).iloc[0])[:10], "bars": cnt})
            write_records(seg)

    carry = np.zeros(0, dtype=DT)
    for fi, f in enumerate(normal_files):
        t0 = time.time()
        arr, chunks, trunc = decode_file(f, sym, 900000000)
        audit["truncated_chunks_total"] += trunc
        a, groups, conflicts = dedupe_last(arr)
        audit["duplicate_extra_records"] += groups
        audit["conflict_timestamps"] += conflicts
        audit["files"].append({"file": f.name, "bytes": f.stat().st_size, "sha256": md.sha256(f),
                               "chunks": chunks, "records_valid": int(len(arr)), "unique_ts": int(len(a)),
                               "duplicate_extra_records": groups, "conflict_timestamps": conflicts,
                               "truncated_chunks": trunc})
        if len(a):
            ts = np.asarray(a['t'], dtype='int64')
            wall = ts - 7 * 3600
            if boundary is None:
                nzm = ((wall // 60) % 60) != 0
                if not nzm.any():
                    audit["excluded_before_boundary"][f.stem] = classify_year_rows(ts)
                    print(f"[{sym}] {f.name}: pre-boundary excluded rows={len(ts)} ({time.time()-t0:.1f}s)", flush=True)
                    continue
                bi = int(np.flatnonzero(nzm)[0])
                boundary = int(ts[bi])
                boundary_ny = str(ny_wall(np.array([boundary])).iloc[0])[:19]
                boundary_utc = utc_str(np.array([boundary]))[0]
                if bi > 0:
                    audit["excluded_before_boundary"][f.stem] = classify_year_rows(ts[:bi])
                a = a[bi:]
                ts = np.asarray(a['t'], dtype='int64')
                print(f"[{sym}] boundary ny={boundary_ny} utc={boundary_utc} excluded_in_file={bi}", flush=True)
            else:
                m = ts >= boundary
                if not m.all():
                    audit["excluded_late_before_boundary"] = audit.get("excluded_late_before_boundary", 0) + int((~m).sum())
                    a = a[m]
                    ts = np.asarray(a['t'], dtype='int64')
            if len(carry):
                rows = np.concatenate([carry, a])
            else:
                rows = a
            rts = np.asarray(rows['t'], dtype='int64')
            days = (rts - 7 * 3600) // 86400
            bnd = np.flatnonzero(np.r_[True, days[1:] != days[:-1]])
            if len(bnd) == 1:
                carry = rows
            else:
                cut = int(bnd[-1])
                handle_groups(rows[:cut])
                carry = rows[cut:]
        print(f"[{sym}] {f.name}: unique={len(a)} total_written={total} carry={len(carry)} ({time.time()-t0:.1f}s)", flush=True)
        del arr, a
    if len(carry):
        handle_groups(carry)

    rows_out = int(total)
    sha = md.sha256(stagef)
    bytes_ = stagef.stat().st_size
    day_counts = sorted(written_days.elements())
    audit.update({
        "boundary": {"ny": boundary_ny, "utc": boundary_utc, "server_epoch": boundary},
        "rows": rows_out, "first_utc": first_utc, "last_utc": last_utc,
        "sha256": sha, "bytes": bytes_,
        "cross_file_duplicates_dropped": cross_dropped,
        "excluded_cases_total": sum(v["rows"] for v in audit["excluded_before_boundary"].values())
        + audit["pre_1998"]["rows"] + len(audit["excluded_post_boundary_higher_tf"]),
        "post_daily_counts": {"days": len(day_counts), "min": day_counts[0],
                              "median": day_counts[len(day_counts) // 2], "max": day_counts[-1]},
        "post_days_under_50_bars": low_days,
        "post_higher_tf_days_excluded": len({x["ts_ny"][:10] for x in audit["excluded_post_boundary_higher_tf"]}),
        "built_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    })
    md.atomic_json(TMP / f"d04_ic_audit_{sym}.json", audit)
    st = load_state(sym)
    st.update({"stage": str(stagef), "audit_file": str(TMP / f"d04_ic_audit_{sym}.json"),
               "rows": rows_out, "sha256": sha, "bytes": bytes_})
    save_state(sym, st)
    print(f"[{sym}] stage done rows={rows_out} first={first_utc} last={last_utc} bytes={bytes_} sha={sha[:16]} free={shutil.disk_usage(str(ROOT)).free/1e9:.3f}GB", flush=True)


def fast_scan(path: Path):
    """Independent streaming re-read of the completed CSV (not the builder's code path)."""
    h = md.sha256(path)
    with path.open("rb") as fh:
        header = fh.readline().decode("ascii", "replace").rstrip("\r\n")
        raw_lines = 0
        for b in iter(lambda: fh.read(1 << 20), b""):
            raw_lines += b.count(b"\n")
    expected = ",".join(SCHEMA)
    header_ok = header == expected
    rows = malformed = nonmono = dup = ny_mismatch = nonfinite = nonpos = hl_bad = vol_bad = 0
    gaps = 0
    prev_last = None
    first_row = last_row = None
    for chunk in pd.read_csv(path, dtype={"ts_utc": str, "ts_ny": str, "contract": str,
                                          "open": "float64", "high": "float64", "low": "float64",
                                          "close": "float64", "volume": "int64"},
                             keep_default_na=False, chunksize=1_000_000):
        if list(chunk.columns) != SCHEMA:
            malformed += len(chunk)
            break
        rows += len(chunk)
        if first_row is None:
            first_row = ",".join(str(x) for x in chunk.iloc[0].tolist())
        last_row = ",".join(str(x) for x in chunk.iloc[-1].tolist())
        ts = pd.to_datetime(chunk["ts_utc"], format="%Y-%m-%dT%H:%M:%SZ", utc=True, errors="coerce")
        bad = ts.isna()
        malformed += int(bad.sum())
        d = ts.diff().dt.total_seconds()
        if prev_last is not None:
            d.iloc[0] = (ts.iloc[0] - prev_last).total_seconds()
        nonmono += int((d <= 0).sum())
        dup += int((d == 0).sum())
        gaps += int((d > 60).sum())
        prev_last = ts.iloc[-1]
        exp_ny = ts.dt.tz_convert(md.ET).dt.tz_localize(None)
        act_ny = pd.to_datetime(chunk["ts_ny"], format="%Y-%m-%dT%H:%M:%S", errors="coerce")
        ny_mismatch += int((exp_ny.to_numpy() != act_ny.to_numpy()).sum())
        o = chunk["open"].to_numpy(); hh = chunk["high"].to_numpy()
        lo = chunk["low"].to_numpy(); c = chunk["close"].to_numpy()
        fin = np.isfinite(o) & np.isfinite(hh) & np.isfinite(lo) & np.isfinite(c)
        nonfinite += int((~fin).sum())
        nonpos += int((fin & ((o <= 0) | (hh <= 0) | (lo <= 0) | (c <= 0))).sum())
        hl_bad += int((fin & ((hh < np.maximum(o, c)) | (lo > np.minimum(o, c)) | (lo > hh))).sum())
        v = chunk["volume"].to_numpy()
        vol_bad += int((~np.isfinite(v.astype(float))).sum())
    return {"rows": rows, "sha256": h, "header_ok": header_ok, "malformed_rows": max(malformed, raw_lines - 1 - rows),
            "non_monotonic_ts": nonmono, "duplicate_ts": dup, "ts_ny_mismatch": ny_mismatch,
            "nonfinite_ohlc": nonfinite, "nonpositive_ohlc": nonpos, "hl_invalid": hl_bad,
            "ohlc_invalid": nonfinite + nonpos + hl_bad, "volume_non_integer": vol_bad,
            "gaps_over_1m": gaps, "first_row": first_row, "last_row": last_row}


def verify(sym):
    st = load_state(sym)
    stagef = Path(st["stage"])
    audit = json.loads(Path(st["audit_file"]).read_text(encoding="utf-8"))
    checks = {}
    v = md.validate_csv(stagef, min_year=1998)
    checks["schema_validation"] = {"pass": True, "result": v}
    indep = fast_scan(stagef)
    checks["independent_scan"] = indep
    ind_ok = (indep["header_ok"] and indep["non_monotonic_ts"] == 0 and indep["duplicate_ts"] == 0
              and indep["ts_ny_mismatch"] == 0 and indep["ohlc_invalid"] == 0
              and indep["volume_non_integer"] == 0 and indep["malformed_rows"] == 0)
    checks["independent_scan_pass"] = bool(ind_ok)
    rows_match = indep["rows"] == st["rows"] == v["rows"]
    sha = md.sha256(stagef)
    size = stagef.stat().st_size
    sha_match = (sha == st["sha256"]) and (size == st["bytes"]) and (indep["sha256"] == sha)
    checks["row_count_match"] = bool(rows_match)
    checks["sha_size_match"] = bool(sha_match)
    checks["first_utc_match"] = indep["first_row"].split(",")[0] == audit["first_utc"]
    checks["last_utc_match"] = indep["last_row"].split(",")[0] == audit["last_utc"]
    # independent cadence re-read from the completed CSV
    days = Counter()
    htf_days = []
    first_row_utc = None
    with stagef.open(encoding="utf-8") as fh:
        fh.readline()
        cur = None
        mins = []
        for line in fh:
            p = line.rstrip("\n").split(",")
            if first_row_utc is None:
                first_row_utc = p[0]
            d = p[1][:10]
            if d != cur:
                if cur is not None and mins and len(mins) <= 2 and all(m == 0 for m in mins):
                    htf_days.append(cur)
                cur = d
                mins = []
            mins.append(int(p[1][14:16]))
            days[d] += 1
        if cur is not None and mins and len(mins) <= 2 and all(m == 0 for m in mins):
            htf_days.append(cur)
    counts = sorted(days.values())
    checks["cadence"] = {"days": len(counts), "min_bars_per_day": counts[0],
                         "median_bars_per_day": counts[len(counts) // 2], "max_bars_per_day": counts[-1],
                         "days_under_50_bars": sum(1 for c in counts if c < 50),
                         "pre_boundary_rows": 0 if first_row_utc >= audit["boundary"]["utc"] else 1,
                         "higher_tf_days_remaining": len(htf_days),
                         "higher_tf_day_list": htf_days[:20]}
    checks["exclusions_recorded"] = bool(audit["excluded_before_boundary"] or audit["pre_1998"]["rows"]
                                         or audit["excluded_post_boundary_higher_tf"])
    checks["all_pass"] = bool(checks["schema_validation"]["pass"] and checks["independent_scan_pass"]
                              and rows_match and sha_match and checks["first_utc_match"]
                              and checks["last_utc_match"] and checks["cadence"]["pre_boundary_rows"] == 0
                              and checks["cadence"]["higher_tf_days_remaining"] == 0)
    gate = {"symbol": sym, "checks": checks, "audit": audit}
    (TMP / f"d04_ic_gate_{sym}.json").write_text(json.dumps(gate, indent=1), encoding="utf-8")
    st["gate_file"] = str(TMP / f"d04_ic_gate_{sym}.json")
    st["gate_pass"] = checks["all_pass"]
    save_state(sym, st)
    print(f"[{sym}] verify pass={checks['all_pass']} rows={indep['rows']} gaps>1m={indep['gaps_over_1m']} cadence={checks['cadence']}", flush=True)
    if not checks["all_pass"]:
        raise SystemExit(1)


def sidecar_entry(sym, audit, gate):
    e = {
        "kind": "cfd", "symbol": sym, "source": SOURCE,
        "source_cache": audit["source_cache_placeholder"],
        "origin": f"MT5 {SOURCE} server M1 history cache (.hcc) decoded offline; bid OHLC + tick volume; IC Markets only, no blending",
        "built_utc": audit["built_utc"], "rows": audit["rows"],
        "first_utc": audit["first_utc"], "last_utc": audit["last_utc"],
        "sha256": audit["sha256"], "bytes": audit["bytes"],
        "boundary": audit["boundary"], "boundary_rule": audit["boundary_rule"],
        "pre_1998": audit["pre_1998"],
        "excluded_before_boundary": audit["excluded_before_boundary"],
        "excluded_post_boundary_higher_tf": audit["excluded_post_boundary_higher_tf"],
        "excluded_cases_total": audit["excluded_cases_total"],
        "post_daily_counts": audit["post_daily_counts"],
        "post_days_under_50_bars": audit["post_days_under_50_bars"],
        "post_higher_tf_days_remaining": gate["checks"]["cadence"]["higher_tf_days_remaining"],
        "conflicts": audit["conflict_timestamps"], "anomalies": audit["truncated_chunks_total"],
        "duplicate_extra_records": audit["duplicate_extra_records"],
        "cross_file_duplicates_dropped": audit["cross_file_duplicates_dropped"],
        "files": audit["files"], "staged_validation": gate["checks"]["schema_validation"]["result"],
        "independent_scan": {k: gate["checks"]["independent_scan"][k] for k in
                             ("rows", "sha256", "non_monotonic_ts", "duplicate_ts", "ts_ny_mismatch",
                              "ohlc_invalid", "volume_non_integer", "malformed_rows", "gaps_over_1m")},
        "gate": {"all_pass": gate["checks"]["all_pass"], "checks": gate["checks"]},
        "errors": [],
    }
    for k in ("superseded_csv", "prune_results", "registry_verified", "final_reread_verified",
              "registry_sha256", "ntfs_compacted"):
        if k in audit:
            e[k] = audit[k]
    return e


def publish(sym):
    cfg = SYMS[sym]
    st = load_state(sym)
    if not st.get("gate_pass"):
        raise SystemExit("gate not passed; refusing publish")
    audit = json.loads(Path(st["audit_file"]).read_text(encoding="utf-8"))
    gate = json.loads(Path(st["gate_file"]).read_text(encoding="utf-8"))
    out = out_path(sym)
    stagef = Path(st["stage"])
    folder = out.parent
    superseded = []
    for name in cfg["supersedes"]:
        p = folder / name
        if p.exists():
            superseded.append({"path": str(p.relative_to(ROOT)).replace("\\", "/"),
                               "rows": None, "bytes": p.stat().st_size, "sha256": md.sha256(p)})
    idx = json.loads((ROOT / "data_index.json").read_text(encoding="utf-8"))
    for s in superseded:
        for k, e in idx["datasets"].items():
            if e.get("path") == s["path"]:
                s["rows"] = e.get("rows")
                s["registry_key"] = k
    audit["superseded_csv"] = superseded
    sidecar_path = out.with_suffix(".sources.json")
    md.atomic_json(sidecar_path, sidecar_entry(sym, audit, gate))
    free = shutil.disk_usage(str(ROOT)).free
    if free < 50 * 1024 * 1024:
        raise SystemExit(f"ABORT publish: low free space {free}")
    os.replace(stagef, out)
    small = pd.DataFrame({"ts_utc": [audit["first_utc"], audit["last_utc"]], "contract": [sym, sym]})
    md.register(
        sym, out, source=SOURCE, kind="cfd",
        origin=f"MT5 {SOURCE} server M1 history cache (.hcc) decoded offline; bid OHLC + tick volume; IC Markets only, no blending",
        roll_rule="none (single CFD symbol)", rows=audit["rows"], frame=small, contracts=[sym],
        timezone_rule="true UTC from strict America/New_York; server wall = NY+7h",
        raw_source_status=f"terminal cache {PLACEHOLDER}/{sym}/YYYY.hcc retained; no copy published",
        audit_path=str(sidecar_path.relative_to(ROOT)).replace("\\", "/"),
        boundary_utc=audit["boundary"]["utc"], boundary_ny=audit["boundary"]["ny"],
        m1_only=True,
        excluded_pre_boundary_rows=sum(v["rows"] for v in audit["excluded_before_boundary"].values()),
        excluded_pre_1998_rows=audit["pre_1998"]["rows"],
        excluded_post_boundary_higher_tf_rows=len(audit["excluded_post_boundary_higher_tf"]),
    )
    if sym == "USTEC":
        for k in ("USTEC_ICMarkets", "USTEC_MetaQuotes"):
            idx = json.loads((ROOT / "data_index.json").read_text(encoding="utf-8"))
            idx["datasets"].pop(k, None)
            md.atomic_json(ROOT / "data_index.json", idx)
    pruned = []
    for s in superseded:
        p = ROOT / s["path"]
        if p.exists():
            if p.resolve() == out.resolve():
                pruned.append({"path": s["path"], "action": "replaced_in_place", "old_sha256": s["sha256"],
                               "old_bytes": s["bytes"], "old_rows": s["rows"]})
                continue
            p.unlink()
            pruned.append({"path": s["path"], "action": "deleted_superseded", "old_sha256": s["sha256"],
                           "old_bytes": s["bytes"], "old_rows": s["rows"]})
    audit["prune_results"] = pruned
    idx = json.loads((ROOT / "data_index.json").read_text(encoding="utf-8"))
    e = idx["datasets"][sym]
    reg_ok = (e["sha256"] == md.sha256(out) == audit["sha256"] and e["rows"] == audit["rows"]
              and e["path"] == str(out.relative_to(ROOT)).replace("\\", "/"))
    final_scan = fast_scan(out)
    final_ok = (final_scan["rows"] == audit["rows"] and final_scan["sha256"] == audit["sha256"])
    audit["registry_verified"] = bool(reg_ok)
    audit["final_reread_verified"] = bool(final_ok)
    audit["registry_sha256"] = e["sha256"]
    md.atomic_json(sidecar_path, sidecar_entry(sym, audit, gate))
    st.update({"published": True, "published_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
               "superseded": superseded, "prune_results": pruned, "registry_verified": reg_ok,
               "final_reread_verified": final_ok})
    if reg_ok and final_ok:
        sha_before = audit["sha256"]
        r = subprocess.run(["compact.exe", "/c", "/f", str(out)], capture_output=True, text=True)
        sha_after = md.sha256(out)
        audit["ntfs_compacted"] = bool(r.returncode == 0 and sha_after == sha_before)
        audit["ntfs_compact_note"] = r.stdout.strip().splitlines()[-1] if r.stdout.strip() else ""
        audit["logical_bytes"] = out.stat().st_size
        if sha_after != sha_before:
            raise SystemExit("ABORT: compressed hash mismatch")
        md.atomic_json(sidecar_path, sidecar_entry(sym, audit, gate))
        idx = json.loads((ROOT / "data_index.json").read_text(encoding="utf-8"))
        idx["datasets"][sym]["audit_sha256"] = md.sha256(sidecar_path)
        md.atomic_json(ROOT / "data_index.json", idx)
    save_state(sym, st)
    md.atomic_json(TMP / f"d04_ic_audit_{sym}.json", audit)
    print(f"[{sym}] publish reg_ok={reg_ok} final_ok={final_ok} pruned={[x['path'] for x in pruned]} compacted={audit.get('ntfs_compacted')} free={shutil.disk_usage(str(ROOT)).free/1e9:.3f}GB", flush=True)
    if not (reg_ok and final_ok):
        raise SystemExit("publish verification failed")


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("symbol", choices=list(SYMS) + ["all"])
    ap.add_argument("action", choices=["stage", "verify", "publish", "all"])
    args = ap.parse_args(argv)
    syms = list(SYMS) if args.symbol == "all" else [args.symbol]
    for sym in syms:
        if args.action in ("stage", "all"):
            stage(sym)
        if args.action in ("verify", "all"):
            verify(sym)
        if args.action in ("publish", "all"):
            publish(sym)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
