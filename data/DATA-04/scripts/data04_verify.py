"""DATA-04 independent read-back verification.

Full-scans every registered dataset read-only and records: header check, row count,
recomputed SHA-256, ts_utc strictly increasing, duplicate timestamps, ts_utc -> ts_ny
(America/New_York) round-trip, OHLC integrity (finite, positive, high/low bounds),
integer volume, malformed rows, gap statistics and first/last sample row. Independent
of the builder's own validation (does not call marketdata.validate). Vectorised over
pandas chunks so a full re-scan stays practical for ~50M rows.

Usage: python data04_verify.py [dataset ...]. With arguments, only those registry
keys are rescanned and merged into the existing DATA-04-verify.json. No dataset is
modified.
"""
from __future__ import annotations
import hashlib, json, os, sys
from pathlib import Path

import numpy as np
import pandas as pd
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parent.parent
NY = ZoneInfo("America/New_York")
EXPECTED = "ts_utc,ts_ny,open,high,low,close,volume,contract"
COLS = EXPECTED.split(",")
KEYS = ["XAUUSD", "USTEC", "DE40", "USDJPY", "EURJPY", "GBPJPY", "NQ", "GC", "FDAX", "6J"]
CHUNK = 250_000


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


def sha256(path: Path) -> tuple[str, int]:
    h = hashlib.sha256()
    lines = 0
    with path.open("rb") as fh:
        for b in iter(lambda: fh.read(1 << 20), b""):
            h.update(b)
            lines += b.count(b"\n")
    return h.hexdigest(), lines


def scan(path: Path) -> dict:
    with path.open("rb") as fh:
        header = fh.readline()
    header_ok = header.decode("ascii", "replace").rstrip("\r\n") == EXPECTED

    rows = 0
    malformed = 0
    non_mono = 0
    dup_ts = 0
    ny_mismatch = 0
    nonfinite = 0
    nonpositive = 0
    hl_invalid = 0
    vol_bad = 0
    gaps: list[tuple[int, str]] = []
    prev_last = None
    prev_row = None
    first_row = last_row = None

    reader = pd.read_csv(path, dtype=str, keep_default_na=False, na_filter=False,
                         chunksize=CHUNK)
    while True:
        try:
            chunk = next(reader)
        except StopIteration:
            break
        except Exception:
            # pandas cannot parse the remaining bytes (wrong field count etc.)
            malformed += 1
            break
        if list(chunk.columns) != COLS:
            malformed += len(chunk)
            break
        rows += len(chunk)
        if first_row is None:
            first_row = ",".join(chunk.iloc[0].tolist())
        last_row = ",".join(chunk.iloc[-1].tolist())

        ts = pd.to_datetime(chunk["ts_utc"], format="%Y-%m-%dT%H:%M:%SZ", utc=True,
                            errors="coerce")
        bad_ts = ts.isna()
        malformed += int(bad_ts.sum())
        valid = ts.dropna()
        if len(valid):
            d = valid.diff().dt.total_seconds()
            if prev_last is not None:
                d.iloc[0] = (valid.iloc[0] - prev_last).total_seconds()
            non_mono += int((d <= 0).sum())
            dup_ts += int((d == 0).sum())
            g = d[d > 60]
            for idx, delta in g.items():
                gaps.append((int(delta), chunk.at[idx, "ts_utc"]))
            prev_last = valid.iloc[-1]

        exp_ny = ts.dt.tz_convert(NY).dt.strftime("%Y-%m-%dT%H:%M:%S")
        ny_mismatch += int((exp_ny != chunk["ts_ny"]).sum())

        ohlc = chunk[["open", "high", "low", "close"]].apply(pd.to_numeric, errors="coerce")
        arr = ohlc.to_numpy(dtype=float)
        bad_num = ~np.isfinite(arr).all(axis=1)
        nonfinite += int(bad_num.sum())
        ok = ~bad_num
        o, h, l, c = arr[:, 0], arr[:, 1], arr[:, 2], arr[:, 3]
        np_mask = ok & ((o <= 0) | (h <= 0) | (l <= 0) | (c <= 0))
        nonpositive += int(np_mask.sum())
        viol = ok & ((h < np.maximum(o, c)) | (l > np.minimum(o, c)) | (l > h))
        hl_invalid += int(viol.sum())
        vol_bad += int((~chunk["volume"].str.fullmatch(r"\d+")).sum())
    gaps.sort(reverse=True)
    digest, raw_lines = sha256(path)
    malformed = max(malformed, raw_lines - 1 - rows) if header_ok else malformed
    return {
        "rows": rows,
        "sha256": digest,
        "header_ok": header_ok,
        "non_monotonic_ts": non_mono,
        "duplicate_ts": dup_ts,
        "malformed_rows": malformed,
        "ts_ny_mismatch": ny_mismatch,
        "nonfinite_ohlc": nonfinite,
        "nonpositive_ohlc": nonpositive,
        "hl_invalid": hl_invalid,
        "ohlc_invalid": nonfinite + nonpositive + hl_invalid,
        "volume_non_integer": vol_bad,
        "gaps_over_1m": len(gaps),
        "top_gaps_minutes": [[round(g / 60, 1), ts] for g, ts in gaps[:8]],
        "first_row": first_row,
        "last_row": last_row,
    }


def _check(key: str) -> tuple[str, dict]:
    idx = json.loads((ROOT / "data_index.json").read_text(encoding="utf-8"))["datasets"]
    v = idx.get(key)
    if not v:
        return key, {"error": "missing key"}
    r = scan(ROOT / v["path"])
    r["index_rows_match"] = (r["rows"] == v.get("rows"))
    r["index_sha_match"] = (r["sha256"] == v.get("sha256"))
    return key, r


def main():
    dest = ROOT / "engine" / "DATA-04-verify.json"
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    jobs = next((int(a.split("=", 1)[1]) for a in sys.argv[1:] if a.startswith("--jobs=")), 4)
    out = json.loads(dest.read_text(encoding="utf-8")) if (args and dest.exists()) else {}
    syms = args or KEYS
    from concurrent.futures import ProcessPoolExecutor, as_completed
    with ProcessPoolExecutor(max_workers=max(1, min(jobs, len(syms)))) as ex:
        futs = {ex.submit(_check, k): k for k in syms}
        for fut in as_completed(futs):
            key, r = fut.result()
            if r.get("error"):
                print("MISSING KEY", key, flush=True)
                continue
            out[key] = r
            print("  ", key, r["rows"], r["index_rows_match"], r["index_sha_match"],
                  "mono", r["non_monotonic_ts"], "dup", r["duplicate_ts"], "ny", r["ts_ny_mismatch"],
                  "nonfinite", r["nonfinite_ohlc"], "nonpos", r["nonpositive_ohlc"], "hl", r["hl_invalid"],
                  "vol", r["volume_non_integer"], "malformed", r["malformed_rows"],
                  "gaps>1m", r["gaps_over_1m"], flush=True)
            dest.write_text(_san(json.dumps(out, indent=1, sort_keys=True)), encoding="utf-8")
    dest.write_text(_san(json.dumps(out, indent=1, sort_keys=True)), encoding="utf-8")
    print("wrote", dest, "datasets", len(out))


if __name__ == "__main__":
    main()
