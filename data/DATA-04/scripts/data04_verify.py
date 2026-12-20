"""DATA-04 independent read-back verification.

Full-scans every registered dataset read-only and records: header check, row count,
recomputed SHA-256, ts_utc strictly increasing, ts_utc -> ts_ny (America/New_York)
round-trip, OHLC integrity, volume integer semantics, gap statistics (largest gaps,
gaps > 1 minute) and a first/last sample row. Writes DATA-04-verify.json beside the
verdict. No dataset is modified.
"""
from __future__ import annotations
import hashlib, json, sys
from datetime import datetime, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(r"C:\Users\Administrator\Documents\Portfolio\Strategies\Building & Testing")
NY = ZoneInfo("America/New_York")
EXPECTED = "ts_utc,ts_ny,open,high,low,close,volume,contract"


def scan(path: Path):
    h = hashlib.sha256()
    rows = 0
    bad_header = False
    non_mono = 0
    ny_mismatch = 0
    ohlc_bad = 0
    vol_bad = 0
    gaps = []
    prev = None
    prev_dt = None
    first = last = None
    with path.open("rb") as fh:
        header = fh.readline()
        h.update(header)
        bad_header = header.decode("ascii", "replace").strip() != EXPECTED
        for line in fh:
            h.update(line)
            rows += 1
            parts = line.decode("ascii", "replace").rstrip("\n").split(",")
            if len(parts) != 8:
                ohlc_bad += 1
                continue
            tsu, tsny, o, hh, l, c, v, con = parts
            dt = datetime.strptime(tsu, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
            if prev_dt is not None:
                d = (dt - prev_dt).total_seconds()
                if d <= 0:
                    non_mono += 1
                elif d > 60:
                    gaps.append((int(d), tsu))
            prev_dt = dt
            nt = dt.astimezone(NY).strftime("%Y-%m-%dT%H:%M:%S")
            if nt != tsny:
                ny_mismatch += 1
            try:
                ov, hv, lv, cv = float(o), float(hh), float(l), float(c)
            except ValueError:
                ohlc_bad += 1
            else:
                if hv < max(ov, cv) or lv > min(ov, cv) or lv <= 0 or hv <= 0:
                    ohlc_bad += 1
            if not v.isdigit():
                vol_bad += 1
            if first is None:
                first = line.decode("ascii", "replace").strip()
            last = line.decode("ascii", "replace").strip()
    gaps.sort(reverse=True)
    return {
        "rows": rows,
        "sha256": h.hexdigest(),
        "header_ok": not bad_header,
        "non_monotonic_ts": non_mono,
        "ts_ny_mismatch": ny_mismatch,
        "ohlc_invalid": ohlc_bad,
        "volume_non_integer": vol_bad,
        "gaps_over_1m": len(gaps),
        "top_gaps_minutes": [[round(g / 60, 1), ts] for g, ts in gaps[:8]],
        "first_row": first,
        "last_row": last,
    }


def main():
    idx = json.loads((ROOT / "data_index.json").read_text(encoding="utf-8"))["datasets"]
    dest = ROOT / "engine" / "DATA-04-verify.json"
    out = json.loads(dest.read_text(encoding="utf-8")) if (len(sys.argv) > 1 and dest.exists()) else {}
    syms = sys.argv[1:] or ["XAUUSD", "USTEC", "USTEC_ICMarkets", "USTEC_MetaQuotes", "DE40",
                            "USDJPY", "EURJPY", "GBPJPY", "NQ", "GC", "FDAX", "6J"]
    for key in syms:
        v = idx.get(key)
        if not v:
            print("MISSING KEY", key, flush=True)
            continue
        p = ROOT / v["path"]
        print("scan", key, flush=True)
        r = scan(p)
        r["index_rows_match"] = (r["rows"] == v.get("rows"))
        r["index_sha_match"] = (r["sha256"] == v.get("sha256"))
        out[key] = r
        print("  ", key, r["rows"], r["index_rows_match"], r["index_sha_match"],
              "mono", r["non_monotonic_ts"], "ny", r["ts_ny_mismatch"],
              "ohlc", r["ohlc_invalid"], "vol", r["volume_non_integer"],
              "gaps>1m", r["gaps_over_1m"], flush=True)
    dest.write_text(json.dumps(out, indent=1, sort_keys=True), encoding="utf-8")
    print("wrote", dest, "datasets", len(out))


if __name__ == "__main__":
    main()
