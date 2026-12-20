"""Build canonical MetaQuotes-Demo CFD M1 CSVs from the terminal .hcc history cache.

The MetaQuotes-Demo server wall clock is the same broker convention used by the
existing CFD pipeline: server = NY + 7h year-round; true UTC comes from strict
America/New_York localization, bars are open-stamped, volume = tick_volume.

Usage:
    python engine/build_metaquotes_cfd.py XAUUSD [--write]
"""
from __future__ import annotations
import argparse, hashlib, json, os, struct, sys, tempfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "engine"))
import marketdata as md

def _terminal_root() -> Path:
    """MT5 data dir. MT5_TERMINAL_ID wins, else the first terminal that has broker bases."""
    root = Path(os.environ.get("APPDATA") or (Path.home() / "AppData" / "Roaming")) / "MetaQuotes" / "Terminal"
    tid = os.environ.get("MT5_TERMINAL_ID")
    if tid:
        return root / tid
    for d in sorted(root.iterdir()) if root.exists() else []:
        if (d / "bases").is_dir():
            return d
    return root / "<TERMINAL_ID>"


MC_BASES = _terminal_root() / "bases" / "MetaQuotes-Demo" / "history"
FMT = "<q4dqiq"  # server_wall_epoch, open, high, low, close, tick_volume, spread, real_volume
SZ = 60
HEADER = ",".join(md.SCHEMA)


def fmt(v: float) -> str:
    s = f"{v:.6f}".rstrip("0").rstrip(".")
    return "0" if s in ("", "-0") else s


def parse_file(path: Path, sym: str):
    raw = path.read_bytes()
    mark = b"\x81\x00" + sym.encode("utf-16-le")
    recs = {}
    conflicts = 0
    anomalies = 0
    pos = raw.find(mark)
    while pos != -1:
        a = pos + 129 + SZ  # first 60-byte record of each chunk is the day summary, not M1 bar
        while a + SZ <= len(raw):
            t, o, h, l, c, tv, sp, rv = struct.unpack(FMT, raw[a:a + SZ])
            if not (900000000 < t < 1900000000):
                break
            if not (0.0001 < o < 1e7 and 0.0001 < h < 1e7 and 0.0001 < l < 1e7 and 0.0001 < c < 1e7):
                break
            if h < max(o, c) or l > min(o, c):
                break
            rec = (t, o, h, l, c, tv)
            old = recs.get(t)
            if old is not None:
                if old != rec:
                    conflicts += 1
            else:
                recs[t] = rec
            a += SZ
        nxt = raw.find(mark, pos + 1)
        if a != (nxt if nxt != -1 else len(raw)):
            anomalies += 1
        pos = nxt
    return recs, conflicts, anomalies


def build(sym: str):
    d = MC_BASES / sym
    files = sorted(f for f in os.listdir(d) if f.endswith(".hcc"))
    rows = []
    stats = []
    for f in files:
        recs, conflicts, anomalies = parse_file(d / f, sym)
        ts = sorted(recs)
        stats.append(dict(file=f, uniq=len(ts), conflicts=conflicts, anomalies=anomalies))
        rows.extend(ts)
    ts = sorted(set(rows))
    return ts, stats


def convert(ts, sym):
    import pandas as pd
    s = pd.to_datetime(pd.Series(ts, dtype="int64"), unit="s") - pd.Timedelta(hours=md.SERVER_OFFSET_HOURS)
    utc = s.dt.tz_localize(md.ET, ambiguous="raise", nonexistent="raise").dt.tz_convert("UTC")
    ny = s.dt.strftime("%Y-%m-%dT%H:%M:%S")
    return utc.dt.strftime("%Y-%m-%dT%H:%M:%SZ"), ny


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("symbol")
    ap.add_argument("--out", help="output csv path")
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--key", default=None, help="data_index key (default symbol)")
    ap.add_argument("--base", default=str(MC_BASES), help="terminal history/<SERVER> dir to read")
    ap.add_argument("--source", default=None, help="source label (default: last path component of --base)")
    args = ap.parse_args(argv)
    sym = args.symbol
    base = Path(args.base)
    source = args.source or base.name
    d = base / sym
    files = sorted(f for f in os.listdir(d) if f.endswith(".hcc"))
    print("symbol", sym, "files", len(files), flush=True)

    out = Path(args.out) if args.out else ROOT / f"CFD data/OHLCV/{sym}/{sym}_1m_metaquotes.csv"
    tmp = out.with_suffix(out.suffix + ".stage")
    out.parent.mkdir(parents=True, exist_ok=True)

    import pandas as pd
    seen = set()
    total = 0
    prev_last = None
    conflicts_total = 0
    anomalies_total = 0
    first_ts = None
    last_ts = None
    file_audit = []
    with tmp.open("w", encoding="utf-8", newline="") as fh:
        fh.write(HEADER + "\n")
        for f in files:
            fpath = d / f
            recs, conflicts, anomalies = parse_file(fpath, sym)
            conflicts_total += conflicts
            anomalies_total += anomalies
            file_audit.append(dict(file=str(fpath), bytes=fpath.stat().st_size, sha256=md.sha256(fpath),
                                   uniq=len(recs), conflicts=conflicts, anomalies=anomalies))
            ts = sorted(recs)
            if not ts:
                continue
            utc_s, ny_s = convert(ts, sym)
            # drop any timestamp crossing previous year file (duplicate boundary)
            lines = []
            for i, t in enumerate(ts):
                if t in seen:
                    continue
                seen.add(t)
                t_, o, h, l, c, tv = recs[t]
                lines.append(f"{utc_s.iloc[i]},{ny_s.iloc[i]},{fmt(o)},{fmt(h)},{fmt(l)},{fmt(c)},{int(tv)},{sym}\n")
            fh.write("".join(lines))
            fh.flush()
            total += len(lines)
            if first_ts is None:
                first_ts = (utc_s.iloc[0], ny_s.iloc[0])
            last_ts = (utc_s.iloc[-1], ny_s.iloc[-1])
            print(f"  {f}: uniq={len(ts)} wrote={len(lines)} conflicts={conflicts} anomalies={anomalies} total={total}", flush=True)

    h = hashlib.sha256()
    with tmp.open("rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    sha = h.hexdigest()
    print(json.dumps(dict(symbol=sym, rows=total, sha256=sha, first_utc=first_ts[0] if first_ts else None,
                          last_utc=last_ts[0] if last_ts else None, conflicts=conflicts_total,
                          anomalies=anomalies_total, stage=str(tmp), bytes=tmp.stat().st_size), indent=1))
    if not args.write:
        print("dry run (stage kept):", tmp)
        return 0
    validation = md.validate_csv(tmp)
    os.replace(tmp, out)
    if h.hexdigest() != md.sha256(out):
        raise SystemExit("published hash mismatch")
    audit_path = out.with_suffix(".sources.json")
    md.atomic_json(audit_path, dict(
        kind="cfd", symbol=sym, source=source, base=str(base),
        built_utc=datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        rows=total, first_utc=first_ts[0] if first_ts else None,
        last_utc=last_ts[0] if last_ts else None, sha256=sha, bytes=out.stat().st_size,
        conflicts=conflicts_total, anomalies=anomalies_total,
        staged_validation=validation, files=file_audit,
    ))
    # register
    small = pd.DataFrame({"ts_utc": [first_ts[0], last_ts[0]], "contract": [sym, sym]})
    key = args.key or sym
    entry = md.register(
        key, out, source=source, kind="cfd",
        origin=f"MT5 {source} server M1 history cache (.hcc) decoded offline; bid OHLC + tick volume",
        roll_rule="none (single CFD symbol)", rows=total, frame=small,
        contracts=[sym], timezone_rule="true UTC from strict America/New_York; server wall = NY+7h",
        raw_source_status=f"terminal cache {base}\\{sym}\\YYYY.hcc retained; no copy published",
    )
    md.journal("build_cfd_metaquotes", symbol=sym, rows=total, first_utc=first_ts[0],
               last_utc=last_ts[0], sha256=sha, path=str(out))
    print(json.dumps(entry, indent=1))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
