"""Rebuild every canonical dataset under ``Building & Testing``.

    python engine/build_data.py            # rebuild all
    python engine/build_data.py GC USTEC   # rebuild a subset

Raw per-contract futures files stay in ``CME Data/RAW/<symbol>/``; the single
usable series lands in ``CME Data/OHLC/<symbol>/<symbol>_1m_continuous.csv``.
Broker CFDs land in ``CFD data/<symbol>/``. Every build is journalled and
recorded in ``data_index.json``.
"""
from __future__ import annotations

import os
import shutil
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import marketdata as md

ROOT = md.ROOT
CME_RAW = ROOT / "CME Data" / "RAW"
CME_OHLC = ROOT / "CME Data" / "OHLC"
CFD = ROOT / "CFD data"

NQ_MERGED = CME_OHLC / "NQ" / "NQ_1m_merged.csv"
USTEC_SRC = Path(os.environ.get("APPDATA") or (Path.home() / "AppData" / "Roaming")) / "MetaQuotes" / "Terminal" / "Common" / "Files" / "FVG_Duo" / "m1_server.csv"
ROLL_RULE = "Legacy nearest-delivery stitch (NOT verified native NT8 roll parity), raw prices"


def _finish(symbol: str, frame: pd.DataFrame, out: Path, *, source: str, kind: str,
            origin: str, roll_rule: str) -> dict:
    md.write(frame, out)
    entry = md.register(symbol, out, source=source, kind=kind, origin=origin,
                        roll_rule=roll_rule, rows=len(frame), frame=frame)
    md.journal("build", symbol=symbol, rows=int(len(frame)),
               contracts=entry.get("contracts"), first=entry.get("first_utc"),
               last=entry.get("last_utc"), path=entry["path"], sha256=entry["sha256"])
    return entry


def build_futures(symbol: str) -> dict:
    files = sorted((CME_RAW / symbol).glob(f"{symbol}_*_1m_raw.csv"))
    if not files:
        raise SystemExit(f"no raw files for {symbol} under {CME_RAW / symbol}")
    frames = [md.to_canonical(pd.read_csv(path), "timestamp_nt8_raw",
                              source_tz="America/New_York", close_stamped=True)
              for path in files]
    stitched = md.stitch(frames)
    return _finish(symbol, stitched, CME_OHLC / symbol / f"{symbol}_1m_continuous.csv",
                   source="CME", kind="futures", roll_rule=ROLL_RULE,
                   origin=f"NT8 .ncd per-contract exports ({len(files)} files)")


def build_nq() -> dict:
    """Full native NT8 rebuild; never ingest corrupt canonical as source."""
    sys.path.insert(0, str(ROOT / "engine"))
    from build_nq_native import build
    return build()


def build_ustec() -> dict:
    """Incremental MT5 append through the local updater; no external script imports."""
    sys.path.insert(0, str(ROOT / "engine"))
    from update_ustec_1m import main as update_ustec
    rc = update_ustec(["--write"])
    if rc:
        raise SystemExit(f"USTEC update failed: {rc}")
    return md.catalog()["USTEC"]


BUILDERS = {"GC": lambda: build_futures("GC"), "6J": lambda: build_futures("6J"),
            "NQ": build_nq, "USTEC": build_ustec}


def main(argv: list[str]) -> int:
    wanted = [a.upper() for a in argv] or list(BUILDERS)
    for symbol in wanted:
        if symbol not in BUILDERS:
            raise SystemExit(f"unknown dataset {symbol}; known: {sorted(BUILDERS)}")
        entry = BUILDERS[symbol]()
        print(f"{symbol}: {entry['rows']:,} rows -> {entry['path']}  sha256={entry['sha256'][:16]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
