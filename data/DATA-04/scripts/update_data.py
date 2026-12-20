
"""One entry point for the 1-minute dataset refresh.

    python engine/update_data.py status
    python engine/update_data.py USTEC
    python engine/update_data.py NQ --full
    python engine/update_data.py all

NQ/GC read the local NinjaTrader store; USTEC reads the broker M1 export written
by engine/mt5/ExportUSTEC.mq5. Every update is verified before publication and
is idempotent: a second run with no new source rows changes nothing.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INDEX = ROOT / "data_index.json"
NT8_MINUTE = Path.home() / "Documents" / "NinjaTrader 8" / "db" / "minute"
USTEC_EXPORT = Path(os.environ.get("APPDATA") or (Path.home() / "AppData" / "Roaming")) / "MetaQuotes" / "Terminal" / "Common" / "Files" / "USTEC_M1_tail.csv"


def catalog() -> dict:
    return json.loads(INDEX.read_text(encoding="utf-8"))["datasets"]


def nt8_latest(symbol: str) -> date | None:
    dates = []
    for folder in NT8_MINUTE.glob(f"{symbol} *"):
        for p in folder.glob("*.Last.ncd"):
            try:
                dates.append(datetime.strptime(p.name[:8], "%Y%m%d").date())
            except ValueError:
                pass
    return max(dates) if dates else None


def ustec_export_last() -> str | None:
    if not USTEC_EXPORT.exists():
        return None
    with USTEC_EXPORT.open("rb") as f:
        f.seek(max(0, USTEC_EXPORT.stat().st_size - 4096))
        lines = [ln for ln in f.read().decode("utf-8", "replace").splitlines() if ln and ln[0].isdigit()]
    if not lines:
        return None
    ts = int(lines[-1].split(",", 1)[0])
    ny = datetime.fromtimestamp(ts, tz=timezone.utc) - timedelta(hours=7)
    return ny.strftime("%Y-%m-%dT%H:%M (NY wall)")


def status() -> int:
    idx = catalog()
    print(f"{'dataset':8} {'rows':>10}  {'last_utc':20}  source")
    for sym in ("NQ", "GC", "USTEC"):
        e = idx[sym]
        print(f"{sym:8} {e['rows']:10,d}  {e['last_utc']:20}  {e['source']}")
    print()
    latest = nt8_latest("NQ")
    print(f"NT8 minute store newest file: {latest} (NQ); GC newest: {nt8_latest('GC')}")
    print(f"USTEC export tail: {ustec_export_last() or 'MISSING'}  ({USTEC_EXPORT})")
    return 0


def update_ustec() -> int:
    return subprocess.call([sys.executable, str(ROOT / "engine" / "update_ustec_1m.py"), "--write"])


def check_cme(symbol: str, full: bool) -> int:
    idx = catalog()
    last = date.fromisoformat(idx[symbol]["last_utc"][:10])
    newest = nt8_latest(symbol)
    if newest is None:
        print(f"{symbol}: no NT8 minute files found")
        return 1
    if newest <= last:
        print(f"{symbol}: up to date; NT8 newest {newest} <= canonical last {last}")
        return 0
    print(f"{symbol}: NT8 has newer files ({newest} > {last})")
    if not full:
        print(f"{symbol}: run with --full to rebuild the native series (long, full history).")
        return 2
    sys.path.insert(0, str(ROOT / "engine"))
    import build_nq_native
    entry = build_nq_native.build(symbol=symbol,
                                  out=ROOT / f"CME Data/OHLC/{symbol}/{symbol}_1m_continuous.csv",
                                  start="2012-01-01" if symbol == "NQ" else "2009-12-01")
    print(f"{symbol} rebuilt: {entry['rows']:,} rows, last {entry['last_utc']}")
    return 0


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("target", nargs="?", default="status", choices=["status", "USTEC", "NQ", "GC", "all"])
    ap.add_argument("--full", action="store_true", help="allow a full NQ rebuild when NT8 has new bars")
    args = ap.parse_args(argv)
    if args.target == "status":
        return status()
    if args.target in ("USTEC", "all"):
        rc = update_ustec()
        if rc:
            return rc
    if args.target in ("NQ", "all"):
        rc = check_cme("NQ", args.full)
        if rc == 1:
            return rc
    if args.target in ("GC", "all"):
        rc = check_cme("GC", False)
        if rc == 1:
            return rc
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
