"""Bars: canonical OHLCV access, session slicing and the UTC/New York boundary rules.

The loader accepts the two shapes this project actually produces:
  * canonical CSV:  ts_utc,open,high,low,close,volume      (ISO-8601 UTC)
  * MT5 export:     date,time,open,high,low,close,tick_volume,spread,real_volume (server wall)
Broker wall time is converted with an explicit Clock - never with a constant offset.
"""

from __future__ import annotations

import csv
import datetime as dt
from dataclasses import dataclass

from .clock import Clock, UTC


@dataclass(frozen=True)
class Bar:
    ts: dt.datetime          # UTC
    o: float
    h: float
    l: float
    c: float
    v: float = 0.0


def _iso(value: str) -> dt.datetime:
    return dt.datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(UTC)


def load_csv(path, *, clock: Clock | None = None, timeframe_minutes: int = 1):
    """Load bars. With `clock`, a server-wall file is converted to UTC; without it, timestamps
    must already be UTC (ISO-8601 with an offset)."""
    out = []
    with open(path, newline="", encoding="utf-8-sig") as fh:
        sample = fh.readline()
        fh.seek(0)
        has_header = any(ch.isalpha() for ch in sample.split(",")[0])
        reader = csv.reader(fh)
        if has_header:
            header = [h.strip().lower() for h in next(reader)]
        else:
            header = None
        for row in reader:
            if not row or len(row) < 5:
                continue
            if header and "date" in header and "time" in header:
                d, t = row[header.index("date")], row[header.index("time")]
                wall = dt.datetime.strptime(f"{d} {t}", "%Y.%m.%d %H:%M:%S")
                ts = clock.to_utc(wall)[0] if clock else wall.replace(tzinfo=UTC)
                o, h, l, c = (float(row[header.index(k)]) for k in ("open", "high", "low", "close"))
                v = float(row[header.index("tick_volume")]) if "tick_volume" in header else 0.0
            else:
                ts = _iso(row[0])
                o, h, l, c = (float(x) for x in row[1:5])
                v = float(row[5]) if len(row) > 5 and row[5] else 0.0
            out.append(Bar(ts, o, h, l, c, v))
    return sort_and_dedupe(out)


def sort_and_dedupe(bars):
    seen = {}
    for b in bars:
        seen[b.ts] = b
    return [seen[k] for k in sorted(seen)]


def session_bars(bars, clock: Clock, start_minute: int, end_minute: int, ymd: int | None = None):
    """Bars whose New York minute-of-day falls in [start, end) on one NY date."""
    out = []
    for b in bars:
        if ymd is not None and clock.to_ny_ymd(b.ts) != ymd:
            continue
        ny = clock.to_ny(b.ts)
        minute = ny.hour * 60 + ny.minute
        if start_minute <= minute < end_minute:
            out.append(b)
    return out


def gap_weeks(bars, min_gap_hours: int = 40):
    """(last bar before gap, first bar after gap) for every weekend discontinuity."""
    pairs = []
    for prev, cur in zip(bars, bars[1:]):
        if (cur.ts - prev.ts).total_seconds() >= min_gap_hours * 3600:
            pairs.append((prev, cur))
    return pairs


def to_utc_csv(bars, path):
    with open(path, "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["ts_utc", "open", "high", "low", "close", "volume"])
        for b in bars:
            w.writerow([b.ts.strftime("%Y-%m-%dT%H:%M:%SZ"), b.o, b.h, b.l, b.c, b.v])
