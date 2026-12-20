"""Full NQ/USTEC data-integrity checks; no strategy/holdout evaluation.

python engine/test_marketdata.py [NQ USTEC]
GC/6J intentionally unchanged and not certified by this repair.
"""
from __future__ import annotations
import hashlib
import json
import sys
from pathlib import Path
import pandas as pd
sys.path.insert(0, str(Path(__file__).resolve().parent))
import marketdata as md
HERE = md.ROOT.parent / 'Other/FVG Duo/tests/python'
sys.path.insert(0, str(HERE))
import build_nq_continuous_native as nq


def check_dataset(symbol):
    entry = md.catalog()[symbol]
    path = md.ROOT / entry['path']
    assert md.sha256(path) == entry['sha256'], f'{symbol} hash mismatch'
    total = 0
    previous = None
    first = None
    for f in pd.read_csv(path, chunksize=200000):
        assert list(f) == md.SCHEMA
        md.validate(f, min_year=2012 if symbol == 'NQ' else 2017)
        if previous:
            assert f.ts_utc.iloc[0] > previous
        first = first or f.ts_utc.iloc[0]
        previous = f.ts_utc.iloc[-1]
        total += len(f)
    assert total == entry['rows']
    assert (first, previous) == (entry['first_utc'], entry['last_utc'])
    assert md.sha256(md.ROOT / entry['audit_path']) == entry['audit_sha256']
    print(f'PASS {symbol}: {total:,}, {first} .. {previous}; hash/schema/UTC-NY/order/duplicates/OHLC/volume/minute stamp')
    return entry


def check_nq(entry):
    audit = json.loads((md.ROOT / entry['audit_path']).read_text())
    assert not audit['errors']
    assert sum(r['selected_rows'] for r in audit['files']) == entry['rows']
    native, provenance = nq.native_schedule()
    assert native == audit['native_rolls']
    assert provenance == audit['roll_provenance']
    assert audit['clock_provenance'] == nq.clock_provenance()
    assert audit['ambiguous_fold_rows'] == audit['nonexistent_rows'] == 0
    assert md.sha256(HERE / 'vendor/ncd.py') == audit['decoder_sha256']
    rolls = {f"NQ {pd.Timestamp(r['contract_month']):%m-%y}": r['date'] for r in native}
    windows = {f"NQ {pd.Timestamp(r['contract_month']):%m-%y}":
               (r['date'], native[i+1]['date']) for i,r in enumerate(native[:-1])}
    # Independent full canonical membership checks, no textbook roll formula.
    for f in pd.read_csv(md.ROOT / entry['path'], chunksize=200000):
        for cname, bars in f.groupby('contract'):
            lo, hi = windows[cname]
            days = bars.ts_ny.str[:10]
            assert ((days >= max(lo, entry['sample_start_ny'])) & (days < hi)).all()
            for col in md.PRICE:
                assert ((bars[col] * 4).round() == bars[col] * 4).all(), f'non-NQ tick {col}'
    # Re-decode selected winter/summer + native-roll exceptions + final source file.
    candidates = []
    for year, month in [('2012','01'),('2012','07'),('2013','09'),('2024','03'),('2026','09')]:
        subset = [r for r in audit['files'] if r['selected_rows'] and Path(r['path']).name.startswith(year+month)]
        assert subset, (year, month)
        candidates.append(subset[len(subset)//2])
    candidates.append([r for r in audit['files'] if r['selected_rows']][-1])
    raw_frames = []
    for r in candidates:
        p = Path(r['path'])
        assert md.sha256(p) == r['sha256']
        raw_frames.append(nq.canonical_bars(nq.decode_native_file(p), p.parent.name))
    raw = pd.concat(raw_frames).set_index(['ts_utc','contract'])
    matches = 0
    for f in pd.read_csv(md.ROOT / entry['path'], chunksize=200000):
        m = f.set_index(['ts_utc','contract']).join(raw[md.PRICE+['volume']], rsuffix='_raw', how='inner')
        for col in md.PRICE+['volume']:
            assert (m[col] == m[col+'_raw']).all(), col
        matches += len(m)
    expected = sum(r['selected_rows'] for r in candidates)
    assert matches == expected, (matches, expected)
    print(f'PASS NQ: {len(native)} native roll entries; all canonical memberships + raw spot {matches:,} bars/{len(candidates)} files; no decode errors')
    print(f'Coverage: {audit["coverage"]["gap_count"]:,} observed gaps; {len(audit["absent_local_file_dates"]):,} absent local file dates (closures included, not proof of missing market bars)')


def check_ustec(entry):
    from test_data_repair import audit_ustec
    path = md.ROOT / entry['path']
    audit_ustec(path)
    audit = json.loads((md.ROOT / entry['audit_path']).read_text())
    assert audit['ambiguous_fold_rows'] == audit['nonexistent_rows'] == 0
    examples = {r['ts_ny']: r for r in audit['weekly_reopen_evidence']}
    assert examples['2018-03-04T18:00:00']['true_utc'] == '2018-03-04T23:00:00Z'
    assert examples['2018-03-11T18:00:00']['true_utc'] == '2018-03-11T22:00:00Z'
    print('PASS USTEC: DST folds/gaps=0; dated reopen evidence winter/summer')


if __name__ == '__main__':
    for symbol in sys.argv[1:] or ['NQ','USTEC']:
        entry = check_dataset(symbol)
        if symbol == 'NQ':
            check_nq(entry)
        elif symbol == 'USTEC':
            check_ustec(entry)
    print('ALL REQUESTED DATA CHECKS PASSED (not strategy parity or completeness certification)')
