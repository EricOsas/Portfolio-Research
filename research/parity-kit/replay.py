"""Deterministic transport/fill fixture. Not a trading strategy or live simulator."""
import csv
import hashlib
import json
import os
import sys
from datetime import datetime
from decimal import Decimal
from pathlib import Path

FIELDS = ['signal_id', 'side', 'entry_utc', 'exit_utc', 'entry_model', 'stop', 'target', 'exit_price', 'exit_reason', 'quantity']
BAR_FIELDS = ['time_utc', 'open', 'high', 'low', 'close', 'volume', 'signal']


def replay(source, output):
    raw = source.read_bytes()
    records = list(csv.DictReader(raw.decode('utf-8-sig').splitlines()))
    if not records or list(records[0]) != BAR_FIELDS:
        raise ValueError('Expected canonical bar header and at least one bar')
    rows = []
    previous = None
    for index, bar in enumerate(records, 1):
        stamp = datetime.strptime(bar['time_utc'], '%Y-%m-%dT%H:%M:%SZ')
        if previous is not None and stamp <= previous:
            raise ValueError('Timestamps must increase strictly')
        previous = stamp
        o, h, low, close, volume = (Decimal(bar[k]) for k in BAR_FIELDS[1:6])
        if not all(x.is_finite() for x in [o, h, low, close, volume]) or not low <= min(o, close) <= max(o, close) <= h or volume < 0:
            raise ValueError('Invalid OHLC/volume')
        side = int(bar['signal'])
        if side not in [-1, 0, 1]:
            raise ValueError('Signal must be -1, 0, or 1')
        if not side:
            continue
        stop, target = o - side * 2, o + side * 4
        stopped = low <= stop if side == 1 else h >= stop
        targeted = h >= target if side == 1 else low <= target
        price = stop if stopped else target if targeted else close
        reason = 'STOP' if stopped else 'TARGET' if targeted else 'TIME'
        rows.append([index, 'LONG' if side == 1 else 'SHORT', bar['time_utc'], bar['time_utc'], o, stop, target, price, reason, 1])
    output.parent.mkdir(parents=True, exist_ok=True)
    temp = output.with_suffix(output.suffix + '.tmp')
    with temp.open('w', encoding='utf-8', newline='') as f:
        writer = csv.writer(f, lineterminator='\n')
        writer.writerow(FIELDS)
        writer.writerows(rows)
    os.replace(temp, output)
    manifest = {'model': 'single-bar-fixture-v1', 'data_sha256': hashlib.sha256(raw).hexdigest(), 'bar_count': len(records), 'trade_count': len(rows), 'timestamp': 'UTC bar open; exit stamp identifies same bar, not actual intrabar time', 'friction': 'zero', 'fill_policy': 'stop-first; unresolved exits at bar close; no carry'}
    output.with_suffix('.manifest.json').write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    print(f'PASS: {len(records)} bars, {len(rows)} trades')


if __name__ == '__main__':
    try:
        if len(sys.argv) != 3:
            raise ValueError('Usage: python replay.py BARS.csv TRADES.csv')
        replay(Path(sys.argv[1]), Path(sys.argv[2]))
    except (ValueError, OSError, KeyError, ArithmeticError, csv.Error) as error:
        print(f'FAIL: {error}', file=sys.stderr)
        sys.exit(1)
