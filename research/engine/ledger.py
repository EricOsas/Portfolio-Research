"""Ledger: the one trade record every platform writes and every comparator reads.

Fields are deliberately explicit so a missing fact stays missing instead of being invented:
`exit_reason` is only set when the platform reported it, `price` is the FILL, and `model_price`
is what the rule asked for. Timestamps are UTC; the broker/NY rendering is derived, never stored.
"""

from __future__ import annotations

import csv
import datetime as dt
from dataclasses import dataclass, field, asdict, fields

COLUMNS = [
    "signal_id", "position_id", "symbol", "side", "qty",
    "open_utc", "open_model_price", "open_fill_price",
    "close_utc", "close_model_price", "close_fill_price",
    "stop", "target", "exit_reason", "commission", "swap", "gross", "net",
    "clock_source", "platform", "note",
]


@dataclass
class Trade:
    symbol: str
    side: int                       # +1 long, -1 short
    qty: float
    open_utc: dt.datetime
    open_fill_price: float
    signal_id: str = ""
    position_id: str = ""
    open_model_price: float | None = None
    close_utc: dt.datetime | None = None
    close_model_price: float | None = None
    close_fill_price: float | None = None
    stop: float | None = None
    target: float | None = None
    exit_reason: str = ""
    commission: float = 0.0
    swap: float = 0.0
    gross: float = 0.0
    net: float = 0.0
    clock_source: str = ""
    platform: str = ""
    note: str = ""

    def __post_init__(self):
        if self.side not in (1, -1):
            raise ValueError("side must be +1 or -1")
        if self.open_utc.tzinfo is None:
            raise ValueError("open_utc must be timezone-aware UTC")

    @property
    def is_open(self) -> bool:
        return self.close_utc is None

    def to_row(self) -> dict:
        row = {}
        for f in fields(self):
            v = getattr(self, f.name)
            if isinstance(v, dt.datetime):
                v = v.strftime("%Y-%m-%dT%H:%M:%SZ")
            row[f.name] = "" if v is None else v
        return row


def write(path, trades):
    with open(path, "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=COLUMNS)
        w.writeheader()
        for t in trades:
            w.writerow(t.to_row())


def read(path):
    out = []
    with open(path, newline="", encoding="utf-8-sig") as fh:
        for row in csv.DictReader(fh):
            kw = {}
            for f in fields(Trade):
                raw = row.get(f.name, "")
                if f.name in ("open_utc", "close_utc"):
                    kw[f.name] = dt.datetime.fromisoformat(raw.replace("Z", "+00:00")) if raw else None
                elif f.type in (float, "float") or f.name in ("qty", "commission", "swap", "gross", "net"):
                    kw[f.name] = float(raw) if raw not in ("", None) else 0.0
                elif f.name in ("stop", "target", "open_model_price", "close_model_price", "close_fill_price"):
                    kw[f.name] = float(raw) if raw not in ("", None) else None
                elif f.name == "side":
                    kw[f.name] = int(float(raw))
                else:
                    kw[f.name] = raw
            out.append(Trade(**kw))
    return out


def summarise(trades):
    closed = [t for t in trades if not t.is_open]
    wins = [t for t in closed if t.net > 0]
    losses = [t for t in closed if t.net < 0]
    gross_win = sum(t.net for t in wins)
    gross_loss = -sum(t.net for t in losses)
    return {
        "trades": len(closed),
        "open": len(trades) - len(closed),
        "net": round(sum(t.net for t in closed), 2),
        "win_rate": round(100.0 * len(wins) / len(closed), 2) if closed else 0.0,
        "profit_factor": round(gross_win / gross_loss, 3) if gross_loss else None,
        "commission": round(sum(t.commission for t in closed), 2),
    }
