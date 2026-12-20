"""DATA-04 IC cache vs IC canonical consistency check (read-only, streaming).

All six CFD canonicals are IC Markets-only after the 2026-12-20 rebuild, so the
old cross-provider overlap is void. This instead decodes the ICMarketsSC-Demo
.hcc cache and merges it against each IC canonical CSV (ts_ny join key): rows,
common/cache-only/canonical-only minutes, close/OHLC/volume agreement. Cache-only
minutes are the documented excluded sparse/pre-1998 rows. The legacy "mq_*" keys
below now denote the canonical CSV side.

Memory-light: a single sorted merge over (a) IC .hcc decoded one year file at a
time and (b) the canonical CSV streamed in order. Nothing is written except the
JSON report.

Usage: python engine/data04_overlap.py [SYM ...]
"""
from __future__ import annotations
import json, os, sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "engine"))
import build_metaquotes_cfd as b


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

IC_BASE = b.MC_BASES.parents[1] / "ICMarketsSC-Demo" / "history"
MQ_CSV = {"XAUUSD": "CFD data/OHLCV/XAUUSD/XAUUSD_1m_icmarkets.csv",
          "USTEC": "CFD data/OHLCV/USTEC/USTEC_1m_icmarkets.csv",
          "DE40": "CFD data/OHLCV/DE40/DE40_1m_icmarkets.csv",
          "USDJPY": "CFD data/OHLCV/USDJPY/USDJPY_1m_icmarkets.csv",
          "EURJPY": "CFD data/OHLCV/EURJPY/EURJPY_1m_icmarkets.csv",
          "GBPJPY": "CFD data/OHLCV/GBPJPY/GBPJPY_1m_icmarkets.csv"}
SERVER_OFFSET = timedelta(hours=7)


def ny_key(server_epoch: int) -> str:
    return (datetime.fromtimestamp(server_epoch, timezone.utc) - SERVER_OFFSET).strftime("%Y-%m-%dT%H:%M:%S")


def ic_minutes(icdir: Path, sym: str, parser: dict | None = None):
    """Yield (ts_ny, o,h,l,c,v) in ascending order, one year file at a time.

    Per-file parser conflict/anomaly counts from ``build_metaquotes_cfd.parse_file``
    are accumulated into ``parser`` instead of being discarded.
    """
    prev_key = None
    for f in sorted(x for x in icdir.iterdir() if x.suffix == ".hcc"):
        recs, conflicts, anomalies = b.parse_file(f, sym)
        if parser is not None:
            parser.setdefault("files", []).append(
                {"file": str(f), "uniq": len(recs), "conflicts": conflicts, "anomalies": anomalies})
            parser["conflicts_total"] = parser.get("conflicts_total", 0) + conflicts
            parser["anomalies_total"] = parser.get("anomalies_total", 0) + anomalies
        for t in sorted(recs):
            k = ny_key(t)
            if k == prev_key:
                continue
            prev_key = k
            o, h, l, c, v = recs[t][1:]
            yield k, o, h, l, c, v


def mq_minutes(path: Path):
    with path.open(encoding="utf-8") as fh:
        fh.readline()
        for line in fh:
            p = line.rstrip("\n").split(",")
            yield p[1], float(p[2]), float(p[3]), float(p[4]), float(p[5]), int(p[6])


def compare(sym: str):
    icdir = IC_BASE / sym
    mqpath = ROOT / MQ_CSV[sym]
    if not icdir.is_dir() or not mqpath.exists():
        return {"symbol": sym, "status": "single_source",
                "ic_present": icdir.is_dir(), "mq_present": mqpath.exists()}

    parser: dict = {}
    gi = ic_minutes(icdir, sym, parser)
    gm = mq_minutes(mqpath)
    a = next(gi, None)
    c = next(gm, None)

    ic_n = mq_n = common = ic_only = mq_only = 0
    close_exact = ohlc_exact = vol_exact = 0
    dabs = []
    ic_first = mq_first = ic_last = mq_last = None

    while a is not None or c is not None:
        if c is not None and (a is None or c[0] < a[0]):
            mq_n += 1
            mq_only += 1
            mq_first = mq_first or c[0]
            mq_last = c[0]
            c = next(gm, None)
        elif a is not None and (c is None or a[0] < c[0]):
            ic_n += 1
            ic_only += 1
            ic_first = ic_first or a[0]
            ic_last = a[0]
            a = next(gi, None)
        else:
            ic_n += 1
            mq_n += 1
            common += 1
            ic_first = ic_first or a[0]
            ic_last = a[0]
            mq_first = mq_first or c[0]
            mq_last = c[0]
            if a[4] == c[4]:
                close_exact += 1
            if a[1:5] == c[1:5]:
                ohlc_exact += 1
            if a[5] == c[5]:
                vol_exact += 1
            dabs.append(abs(a[4] - c[4]))
            a = next(gi, None)
            c = next(gm, None)

    dabs.sort()

    def pct(p):
        return round(dabs[min(len(dabs) - 1, int(len(dabs) * p))], 6) if dabs else None

    return {
        "symbol": sym, "status": "compared", "comparison": "ic_hcc_vs_ic_canonical",
        "ic_minutes": ic_n, "mq_minutes": mq_n,
        "common_minutes": common, "ic_only_minutes": ic_only, "mq_only_minutes": mq_only,
        "close_exact": close_exact, "ohlc_exact": ohlc_exact, "volume_exact": vol_exact,
        "close_delta_median": pct(0.5), "close_delta_p95": pct(0.95),
        "close_delta_max": pct(1.0),
        "close_delta_mean": round(sum(dabs) / len(dabs), 6) if dabs else None,
        "ic_first_ny": ic_first, "ic_last_ny": ic_last,
        "mq_first_ny": mq_first, "mq_last_ny": mq_last,
        "ic_parser": {"files": len(parser.get("files", [])),
                      "conflicts_total": parser.get("conflicts_total", 0),
                      "anomalies_total": parser.get("anomalies_total", 0),
                      "per_file": parser.get("files", [])},
    }


def main(argv):
    syms = argv[1:] or ["XAUUSD", "USTEC", "DE40", "USDJPY", "EURJPY", "GBPJPY"]
    rep = {}
    for s in syms:
        print("compare", s, flush=True)
        r = compare(s)
        rep[s] = r
        print("  ", r.get("status"), "ic", r.get("ic_minutes"), "mq", r.get("mq_minutes"),
              "common", r.get("common_minutes"), "ic_only", r.get("ic_only_minutes"),
              "mq_only", r.get("mq_only_minutes"), "close_exact", r.get("close_exact"),
              "p95", r.get("close_delta_p95"), flush=True)
    dest = ROOT / "engine" / "DATA-04-overlap.json"
    txt = json.dumps(rep, indent=1, sort_keys=True)
    txt = _san(txt)
    dest.write_text(txt, encoding="utf-8")
    print("wrote", dest)


if __name__ == "__main__":
    main(sys.argv)
