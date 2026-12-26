"""NT8 runner: the same contract as the MT5 side, so parity is a data problem, not a format problem.

NT8 produces a "Trade performance" CSV or the Strategy Analyzer grid. This module normalises
either into engine.ledger.Trade so `engine.parity.compare` can run unchanged.
"""

from __future__ import annotations

import csv
import datetime as dt

from .ledger import Trade

# Strategy Analyzer / Trade performance column names (NinjaTrader 8).
_A = {"entry": "#", "market": "Instrument", "position": "Position", "qty": "Qty",
      "entry_time": "Entry time", "exit_time": "Exit time", "entry_price": "Entry price",
      "exit_price": "Exit price", "profit": "Profit", "commission": "Commission", "mae": "MAE", "mfe": "MFE"}


def _ts(value: str, tz_name: str = "America/New_York") -> dt.datetime:
    from zoneinfo import ZoneInfo

    for fmt in ("%m/%d/%Y %H:%M:%S", "%Y-%m-%d %H:%M:%S", "%m/%d/%Y %H:%M"):
        try:
            naive = dt.datetime.strptime(value.strip(), fmt)
            return naive.replace(tzinfo=ZoneInfo(tz_name)).astimezone(dt.timezone.utc)
        except ValueError:
            continue
    raise ValueError(f"unrecognised NT8 timestamp: {value!r}")


def load_trades(path, *, tz_name: str = "America/New_York"):
    """Read an NT8 trade list. NT8 timestamps are chart/exchange time, so the zone is explicit."""
    out = []
    with open(path, newline="", encoding="utf-8-sig") as fh:
        reader = csv.DictReader(fh)
        for row in reader:
            if not row or not row.get(_A["market"]):
                continue
            side = 1 if row.get(_A["position"], "").lower().startswith("long") else -1
            qty = float(str(row.get(_A["qty"], "0")).replace(",", "") or 0)
            profit = float(str(row.get(_A["profit"], "0")).replace(",", "").replace("$", "") or 0)
            comm = float(str(row.get(_A["commission"], "0")).replace(",", "").replace("$", "") or 0)
            out.append(
                Trade(
                    symbol=row[_A["market"]].strip(),
                    side=side,
                    qty=qty,
                    open_utc=_ts(row[_A["entry_time"]], tz_name),
                    open_fill_price=float(str(row[_A["entry_price"]]).replace(",", "")),
                    position_id=str(row.get(_A["entry"], "")),
                    close_utc=_ts(row[_A["exit_time"]], tz_name) if row.get(_A["exit_time"]) else None,
                    close_fill_price=float(str(row[_A["exit_price"]]).replace(",", ""))
                    if row.get(_A["exit_price"])
                    else None,
                    commission=comm,
                    gross=profit,
                    net=profit - comm,
                    platform="NT8",
                )
            )
    return out
