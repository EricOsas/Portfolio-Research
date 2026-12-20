"""Reusable market-data access for every project under ``Building & Testing``.

One canonical schema for every source, on disk as CSV:

    ts_utc, ts_ny, open, high, low, close, volume, contract

``ts_utc`` is bar-open UTC (``...Z``); ``ts_ny`` is the same instant as New York
wall clock. NQ uses native incoming-contract rolls. Legacy generic ``stitch``
for older GC/6J imports is nearest-delivery only, NOT verified NT8 merge parity.
CFDs encode server wall time as epoch seconds; NY = server - 7h, then DST-aware
NY -> true UTC.

Everything is journalled: every build appends to ``journal/runs.jsonl`` and
rewrites ``data_index.json``.
"""
from __future__ import annotations

import hashlib
import json
import os
import tempfile
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
INDEX = ROOT / "data_index.json"
JOURNAL = ROOT / "journal" / "runs.jsonl"
ET = ZoneInfo("America/New_York")
SCHEMA = ["ts_utc", "ts_ny", "open", "high", "low", "close", "volume", "contract"]
PRICE = ["open", "high", "low", "close"]
# Legacy broker WALL-clock relation, not a UTC offset; NY still observes DST.
SERVER_OFFSET_HOURS = 7


# ── roll schedule ─────────────────────────────────────────────────────────
def expiry_of(contract: str) -> date:
    """Contract delivery month as a sortable date, e.g. ``GC 12-10`` -> 2010-12-01."""
    month, year = contract.split()[-1].split("-")
    return date(2000 + int(year), int(month), 1)


def roll_date(year: int, month: int) -> date:
    """NT8 equity-index roll date: third Friday of the expiry month minus 8 days."""
    d = date(year, month, 1)
    fridays = 0
    while True:
        if d.weekday() == 4:
            fridays += 1
            if fridays == 3:
                return d - timedelta(days=8)
        d += timedelta(days=1)


def stitch(frames: list[pd.DataFrame]) -> pd.DataFrame:
    """Legacy nearest-delivery stitch; NOT native NT8 roll parity. NQ must not use it."""
    merged = pd.concat(frames, ignore_index=True)
    merged["_expiry"] = merged["contract"].map(expiry_of)
    merged = merged.sort_values(["ts_utc", "_expiry"], kind="stable")
    merged = merged.drop_duplicates("ts_utc", keep="first").drop(columns="_expiry")
    merged["ts_utc"] = pd.to_datetime(merged["ts_utc"], utc=True).dt.strftime("%Y-%m-%dT%H:%M:%SZ")
    return merged.sort_values("ts_utc", kind="stable").reset_index(drop=True)


# ── builders ──────────────────────────────────────────────────────────────
def to_canonical(frame: pd.DataFrame, ts_col: str, *, source_tz: str, close_stamped: bool,
                 contract: str | None = None) -> pd.DataFrame:
    """Source CSV columns -> internal frame (bar-open UTC nanoseconds + OHLCV)."""
    if source_tz == "server":
        ny = pd.to_datetime(frame[ts_col], unit="s") - pd.Timedelta(hours=SERVER_OFFSET_HOURS)
        ts_utc = ny.dt.tz_localize(ET, ambiguous="raise", nonexistent="raise").dt.tz_convert("UTC")
    else:
        ts = pd.to_datetime(frame[ts_col])
        if source_tz == "UTC":
            ts_utc = ts.dt.tz_localize("UTC")
        else:
            ts_utc = ts.dt.tz_localize(source_tz, ambiguous="raise", nonexistent="raise").dt.tz_convert("UTC")
    if close_stamped:
        ts_utc = ts_utc - pd.Timedelta(minutes=1)
    out = pd.DataFrame({
        "_ok": ts_utc.notna().to_numpy(),
        "ts_utc": ts_utc.dt.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "open": frame["open"].astype("float64"),
        "high": frame["high"].astype("float64"),
        "low": frame["low"].astype("float64"),
        "close": frame["close"].astype("float64"),
        "volume": frame["volume"].astype("int64"),
        "contract": contract if contract is not None else frame["contract"].astype(str),
    })
    return out[out["_ok"]].drop(columns="_ok").reset_index(drop=True)


def to_schema(frame: pd.DataFrame) -> pd.DataFrame:
    """Internal frame -> the on-disk canonical schema."""
    ts = pd.to_datetime(frame["ts_utc"], utc=True)
    return pd.DataFrame({
        "ts_utc": frame["ts_utc"],
        "ts_ny": ts.dt.tz_convert(ET).dt.tz_localize(None).dt.strftime("%Y-%m-%dT%H:%M:%S"),
        "open": frame["open"], "high": frame["high"], "low": frame["low"],
        "close": frame["close"], "volume": frame["volume"], "contract": frame["contract"],
    })[SCHEMA]


def validate(frame: pd.DataFrame, *, min_year: int = 2000) -> None:
    """Fail closed: UTC identity, minute-open stamps, sorted/unique, finite OHLCV."""
    import numpy as np
    if frame.empty:
        raise ValueError("empty dataset")
    ts = pd.to_datetime(frame["ts_utc"], utc=True, errors="raise")
    if ts.isna().any() or (ts.dt.year < min_year).any():
        raise ValueError("missing/year-loss timestamps")
    if not ts.is_monotonic_increasing or ts.duplicated().any():
        raise ValueError("unordered/duplicate UTC")
    if (ts.dt.second != 0).any() or (ts.dt.microsecond != 0).any():
        raise ValueError("not minute-open aligned")
    if "ts_ny" in frame:
        expected = ts.dt.tz_convert(ET).dt.tz_localize(None)
        actual = pd.to_datetime(frame['ts_ny'], errors='raise')
        if not (expected.to_numpy() == actual.to_numpy()).all():
            raise ValueError("UTC/NY mismatch")
    p = frame[PRICE].astype(float)
    if not np.isfinite(p.to_numpy()).all():
        raise ValueError("nonfinite OHLC")
    if not (p.low.le(p.open) & p.low.le(p.close) & p.high.ge(p.open) & p.high.ge(p.close) & p.low.le(p.high)).all():
        raise ValueError("invalid OHLC")
    if not (p.low.gt(0) & p.high.gt(0)).all():
        raise ValueError("non-positive OHLC")
    v = frame.volume.astype(float)
    if not (np.isfinite(v) & v.ge(0) & v.eq(np.floor(v))).all():
        raise ValueError("invalid volume")


def validate_csv(path: Path, *, chunk_rows: int = 1_000_000, min_year: int = 2000) -> dict:
    """Stream-validate a complete canonical CSV (schema, UTC, NY, OHLC, volume, uniqueness)."""
    with path.open("r", encoding="utf-8", newline="") as fh:
        header = fh.readline().rstrip("\r\n").split(",")
        if header != SCHEMA:
            raise ValueError(f"bad header in {path}: {header}")
    rows = 0
    prev_last = None
    first_utc = None
    last_utc = None
    for chunk in pd.read_csv(path, chunksize=chunk_rows):
        validate(chunk, min_year=min_year)
        ts = pd.to_datetime(chunk["ts_utc"], utc=True)
        if prev_last is not None and not (ts.iloc[0] > prev_last):
            raise ValueError("cross-chunk ordering/duplicate UTC")
        if first_utc is None:
            first_utc = chunk["ts_utc"].iloc[0]
        prev_last = ts.iloc[-1]
        last_utc = chunk["ts_utc"].iloc[-1]
        rows += len(chunk)
    if not rows:
        raise ValueError(f"empty dataset: {path}")
    return {"rows": rows, "first_utc": first_utc, "last_utc": last_utc}


def atomic_json(path: Path, value) -> None:
    fd, tmp = tempfile.mkstemp(dir=path.parent, suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(json.dumps(value, indent=2, sort_keys=True) + "\n")
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, path)
    finally:
        Path(tmp).unlink(missing_ok=True)


def publish_staged(stage: Path, path: Path) -> str | None:
    """Preserve exact predecessor, keep canonical present until atomic replacement."""
    import shutil
    backup = None
    if path.exists() and sha256(stage) != sha256(path):
        old_sha = sha256(path)
        backup = path.with_name(f"{path.stem}.pre-repair-{old_sha[:16]}.csv")
        if not backup.exists():
            shutil.copy2(path, backup)
        if sha256(backup) != old_sha:
            raise ValueError(f"predecessor backup hash mismatch: {backup}")
    os.replace(stage, path)
    return str(backup) if backup else None


def write(frame: pd.DataFrame, path: Path) -> Path:
    validate(frame)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, suffix=".tmp")
    os.close(fd)
    try:
        to_schema(frame).to_csv(tmp, index=False)
        os.replace(tmp, path)
    finally:
        Path(tmp).unlink(missing_ok=True)
    return path


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


# ── catalogue ─────────────────────────────────────────────────────────────
def register(symbol: str, path: Path, *, source: str, kind: str, origin: str,
             roll_rule: str, rows: int, frame: pd.DataFrame | None = None, **metadata) -> dict:
    entry = {
        "symbol": symbol,
        "source": source,
        "kind": kind,
        "path": str(path.relative_to(ROOT)).replace("\\", "/"),
        "rows": int(rows),
        "sha256": sha256(path),
        "schema": SCHEMA,
        "origin": origin,
        "roll_rule": roll_rule,
        "built_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }
    if frame is not None:
        entry["first_utc"] = frame["ts_utc"].iloc[0]
        entry["last_utc"] = frame["ts_utc"].iloc[-1]
        entry["contracts"] = sorted(frame["contract"].unique().tolist())
    entry.update(metadata)
    index = json.loads(INDEX.read_text(encoding="utf-8")) if INDEX.exists() else {"datasets": {}}
    index["datasets"][symbol] = entry
    atomic_json(INDEX, index)
    return entry


def catalog() -> dict:
    return json.loads(INDEX.read_text(encoding="utf-8"))["datasets"] if INDEX.exists() else {}


def journal(event: str, **fields) -> None:
    JOURNAL.parent.mkdir(parents=True, exist_ok=True)
    record = {"utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "event": event}
    record.update(fields)
    with JOURNAL.open("a", encoding="utf-8") as f:
        f.write(json.dumps(record, default=str) + "\n")


# ── loading ───────────────────────────────────────────────────────────────
def load(symbol: str, *, start: str | None = None, end: str | None = None,
         tz: str = "utc", record: bool = True) -> pd.DataFrame:
    """Canonical frame for ``symbol``; index is tz-aware bar-open time."""
    entries = catalog()
    if symbol not in entries:
        raise KeyError(f"{symbol} not in data_index.json; known: {sorted(entries)}")
    frame = pd.read_csv(ROOT / entries[symbol]["path"])
    frame["ts"] = pd.to_datetime(frame["ts_utc"], utc=True)
    if start:
        frame = frame[frame["ts"] >= pd.Timestamp(start, tz="UTC")]
    if end:
        frame = frame[frame["ts"] <= pd.Timestamp(end, tz="UTC")]
    frame = frame.set_index("ts")
    if tz == "ny":
        frame.index = frame.index.tz_convert(ET)
    if record:
        journal("load", symbol=symbol, start=start, end=end, rows=int(len(frame)), tz=tz)
    return frame[["open", "high", "low", "close", "volume", "contract"]]
