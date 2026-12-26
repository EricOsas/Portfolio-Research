"""Strict ordered ledger comparison. No fuzzy join or silent tolerance."""
import csv
import sys
from decimal import Decimal
from pathlib import Path

NUMERIC = {'signal_id', 'entry_model', 'stop', 'target', 'exit_price', 'quantity'}
FIELDS = ['signal_id', 'side', 'entry_utc', 'exit_utc', 'entry_model', 'stop', 'target', 'exit_price', 'exit_reason', 'quantity']


def load(path):
    with path.open(encoding='utf-8-sig', newline='') as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != FIELDS:
            raise ValueError(f'{path}: unexpected header')
        rows = list(reader)
    if not rows or any(set(row) != set(FIELDS) or any(value is None for value in row.values()) for row in rows):
        raise ValueError(f'{path}: empty or malformed ledger')
    for row in rows:
        for field in NUMERIC:
            if not Decimal(row[field]).is_finite():
                raise ValueError(f'{path}: non-finite {field}')
    return rows


def compare(expected, actual):
    left, right = load(expected), load(actual)
    if len(left) != len(right):
        raise ValueError(f'Trade count: expected {len(left)}, actual {len(right)}')
    for index, (a, b) in enumerate(zip(left, right), 1):
        for field in FIELDS:
            same = Decimal(a[field]) == Decimal(b[field]) if field in NUMERIC else a[field] == b[field]
            if not same:
                raise ValueError(f'Row {index}, {field}: expected {a[field]}, actual {b[field]}')
    print(f'PASS: {len(left)} trades; all {len(FIELDS)} fields exact')


if __name__ == '__main__':
    try:
        if len(sys.argv) != 3:
            raise ValueError('Usage: python compare.py EXPECTED.csv ACTUAL.csv')
        compare(Path(sys.argv[1]), Path(sys.argv[2]))
    except (ValueError, OSError, ArithmeticError, csv.Error) as error:
        print(f'FAIL: {error}', file=sys.stderr)
        sys.exit(1)
