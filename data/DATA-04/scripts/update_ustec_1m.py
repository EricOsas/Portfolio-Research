
"""Idempotent USTEC 1m append from an MT5 CopyRates export (broker server wall clock).

Run the MT5 script engine/mt5/ExportUSTEC.mq5 first; it writes
Terminal/Common/Files/USTEC_M1_tail.csv. This module verifies overlap OHLCV
against the live canonical, appends only newer minutes, validates the whole
staged file, then publishes atomically and re-registers the dataset.
"""
from __future__ import annotations
import argparse, json, os, shutil, sys
from datetime import timedelta
from io import StringIO
from pathlib import Path
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "engine"))
import marketdata as md

CANON = ROOT / "CFD data/OHLCV/USTEC/USTEC_1m_continuous.csv"
EXPORT = Path(os.environ.get("APPDATA") or (Path.home() / "AppData" / "Roaming")) / "MetaQuotes" / "Terminal" / "Common" / "Files" / "USTEC_M1_tail.csv"
HEADER = ",".join(md.SCHEMA)

def load_export() -> pd.DataFrame:
    d = pd.read_csv(EXPORT)
    if list(d.columns) != ["server_ts", "open", "high", "low", "close", "volume"]:
        raise SystemExit(f"unexpected export columns: {list(d.columns)}")
    ny = pd.to_datetime(d.server_ts, unit="s") - pd.Timedelta(hours=md.SERVER_OFFSET_HOURS)
    utc = ny.dt.tz_localize(md.ET, ambiguous="raise", nonexistent="raise").dt.tz_convert("UTC")
    d["ts_utc"] = utc.dt.strftime("%Y-%m-%dT%H:%M:%SZ")
    d["ts_ny"] = ny.dt.strftime("%Y-%m-%dT%H:%M:%S")
    d = d[["ts_utc", "ts_ny", "open", "high", "low", "close", "volume"]]
    d["contract"] = "USTEC"
    if d.ts_utc.duplicated().any():
        raise SystemExit("export has duplicate minutes")
    return d.sort_values("ts_utc").reset_index(drop=True)

def tail_frame(path: Path, last_utc: str) -> pd.DataFrame:
    size = path.stat().st_size
    with path.open("rb") as f:
        f.seek(max(0, size - 4_000_000))
        chunk = f.read().decode("utf-8")
    lines = chunk.splitlines()
    lines = [ln for ln in lines if ln and ln[0].isdigit()]
    return pd.read_csv(StringIO(HEADER + "\n" + "\n".join(lines)))

def fmt(v: float) -> str:
    s = f"{v:.6f}".rstrip("0").rstrip(".")
    return "0" if s in ("", "-0") else s

def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    args = ap.parse_args(argv)

    entry = md.catalog()["USTEC"]
    live_sha = md.sha256(CANON)
    if live_sha != entry["sha256"]:
        raise SystemExit("canonical hash differs from index; refusing to append")
    exp = load_export()
    last = entry["last_utc"]
    tail = tail_frame(CANON, last)
    # exact overlap check
    ov = exp[exp.ts_utc <= last].merge(tail, on="ts_utc", suffixes=("_new", "_old"))
    if len(ov) == 0:
        raise SystemExit("no overlap between export and canonical tail; cannot verify clock/values")
    for col in ["open", "high", "low", "close"]:
        if not (ov[f"{col}_new"] - ov[f"{col}_old"]).abs().le(1e-9).all():
            bad = ov[(ov[f"{col}_new"] - ov[f"{col}_old"]).abs() > 1e-9].head(3)
            raise SystemExit(f"overlap OHLC mismatch in {col}:\n{bad}")
    if not (ov.volume_new.astype("int64") == ov.volume_old.astype("int64")).all():
        raise SystemExit("overlap volume mismatch")
    if not (ov.ts_ny_new == ov.ts_ny_old).all():
        raise SystemExit("overlap NY clock mismatch")
    print(f"overlap rows verified: {len(ov)}  last canonical: {last}")

    new = exp[exp.ts_utc > last].copy()
    if new.empty:
        print("already current; nothing to append")
        return 0
    first_new = new.ts_utc.iloc[0]
    expected = (pd.Timestamp(last) + pd.Timedelta(minutes=1)).strftime("%Y-%m-%dT%H:%M:%SZ")
    if first_new != expected:
        print(f"WARNING: first appended bar {first_new} != expected {expected} (gap)")
    print(f"appending {len(new)} bars: {first_new} .. {new.ts_utc.iloc[-1]}")
    print(new.head(2).to_string(index=False))
    print(new.tail(2).to_string(index=False))

    stage = CANON.with_name(CANON.stem + ".stage.csv")
    shutil.copyfile(CANON, stage)
    with stage.open("a", encoding="utf-8", newline="") as f:
        for r in new.itertuples(index=False):
            f.write(f"{r.ts_utc},{r.ts_ny},{fmt(r.open)},{fmt(r.high)},{fmt(r.low)},{fmt(r.close)},{int(r.volume)},USTEC\n")
    print(f"staged {stage} bytes={stage.stat().st_size}")

    # full independent validation of the staged file
    count = 0
    prev = None
    for chunk in pd.read_csv(stage, chunksize=200_000):
        md.validate(chunk, min_year=2017)
        if prev is not None and chunk.ts_utc.iloc[0] <= prev:
            raise SystemExit("staged boundary disorder")
        prev = chunk.ts_utc.iloc[-1]
        count += len(chunk)
    expected_rows = int(entry["rows"]) + len(new)
    if count != expected_rows:
        raise SystemExit(f"staged rows {count} != {expected_rows}")
    stamp = md.sha256(stage)
    print(f"staged rows={count} sha256={stamp}")

    if not args.write:
        print("dry run OK; re-run with --write to publish")
        stage.unlink(missing_ok=True)
        return 0

    backup = md.publish_staged(stage, CANON)
    if md.sha256(CANON) != stamp:
        raise SystemExit("published hash mismatch")
    small = pd.DataFrame({"ts_utc": [entry["first_utc"], new.ts_utc.iloc[-1]], "contract": ["USTEC", "USTEC"]})
    rec = md.register(
        "USTEC", CANON, source="ICMarkets", kind="cfd",
        origin="MT5 CopyRates bid OHLC/tick volume; idempotent append from server-stamped M1 export",
        roll_rule="none (single CFD symbol)", rows=count, frame=small,
        contracts=["USTEC"], timezone_rule=entry.get("timezone_rule"),
        external_sources=entry.get("external_sources", []),
        raw_source_status="external MT5 export; no local raw copy retained",
    )
    md.journal("update_1m", symbol="USTEC", rows=count, first_utc=entry["first_utc"],
               last_utc=new.ts_utc.iloc[-1], sha256=stamp, predecessor=backup,
               appended=len(new), export=str(EXPORT))
    print(json.dumps(rec, indent=2))
    return 0

if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
