"""Native NT8 unadjusted NQ canonical builder, NY 2012-01-01 -> raw tail.

Read-only SQLite UserData -> native MasterInstrument.FromBytes -> authoritative
RolloverCollection (incoming activation dates). No account, GUI, DB load or network.
Each NCD date/tick field is native LOCAL Eastern per Config.xml. Decode local
fields losslessly, strictly localize to UTC; output utc_us is minute CLOSE.
Subtract 60 seconds exactly once.
"""
from __future__ import annotations
import argparse
from contextlib import closing
from datetime import date, timedelta
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import pandas as pd

HERE = Path(__file__).resolve().parent
BT = HERE.parent
sys.path.insert(0, str(BT / 'engine'))
import marketdata as md
import ncd
PRICE_COLS = ('open', 'high', 'low', 'close')
DB = Path(r'C:\Users\Administrator\Documents\NinjaTrader 8\db\minute')
SQLITE = DB.parent / 'NinjaTrader.sqlite'
CORE = Path(r'C:\Program Files\NinjaTrader 8\bin\NinjaTrader.Core.dll')
OUT = BT / 'CME Data/OHLC/NQ/NQ_1m_continuous.csv'
ROLL_RULE = 'Native NT8 incoming RolloverCollection.Date, ET midnight [Date,next Date); raw unadjusted'


def native_schedule(database=SQLITE, core=CORE, symbol='NQ'):
    with closing(sqlite3.connect(f'file:{database.as_posix()}?mode=ro', uri=True)) as con:
        row = con.execute('select UserData from MasterInstruments where Name=?', (symbol,)).fetchone()
    if not row:
        raise ValueError(f'NT8 {symbol} instrument missing')
    blob = row[0]
    # Native FromBytes parser, no brittle date-byte scan or inferred expiry mapping.
    fd, temp = tempfile.mkstemp(suffix='.bin')
    try:
        with os.fdopen(fd, 'wb') as f:
            f.write(blob)
        esc = lambda s: str(s).replace("'", "''")
        ps = """
$ErrorActionPreference='Stop'
try {
 $a=[Reflection.Assembly]::LoadFrom('CORE')
 $f=[Reflection.BindingFlags]'Public,NonPublic,Instance'
 $dt=$a.GetType('NinjaTrader.Core.Deserializer')
 $d=[Activator]::CreateInstance($dt,$true)
 $d.Bytes=[IO.File]::ReadAllBytes('BLOB')
 $dt.GetProperty('Length',$f).GetSetMethod($true).Invoke($d,@($d.Bytes.Length)) | Out-Null
 $mt=$a.GetType('NinjaTrader.Cbi.MasterInstrument')
 $m=[Activator]::CreateInstance($mt,$true)
 $mt.GetMethod('FromBytes',$f).Invoke($m,@($d)) | Out-Null
 $m.RolloverCollection | ForEach-Object {
  [PSCustomObject]@{contract_month=$_.ContractMonth.ToString('yyyy-MM-dd'); date=$_.Date.ToString('yyyy-MM-dd'); risk_only=$_.IsRiskManagementOnly; edited=$_.WasEdited}
 } | ConvertTo-Json -Compress
 [Environment]::Exit(0)
} catch { [Console]::Error.WriteLine($_.Exception.ToString()); [Environment]::Exit(1) }
""".replace('CORE', esc(core)).replace('BLOB', esc(temp))
        run = subprocess.run(['powershell.exe', '-NoProfile', '-Command', ps], capture_output=True, text=True, timeout=180)
        if run.returncode:
            raise RuntimeError(run.stderr)
        records = json.loads(run.stdout)
    finally:
        Path(temp).unlink(missing_ok=True)
    if len(records) < 60:
        raise ValueError('truncated native roll schedule')
    previous = None
    for r in records:
        month, activation = date.fromisoformat(r['contract_month']), date.fromisoformat(r['date'])
        if month.day != 1 or r['risk_only']:
            raise ValueError(f'unsupported native rollover {r}')
        # Contract month cycles differ per instrument (NQ 3/6/9/12, GC 2/4/6/8/12);
        # the native schedule itself is authority, the bounds only catch corruption.
        if not timedelta(days=30) < month-activation < timedelta(days=200):
            raise ValueError(f'implausible native rollover {r}')
        if previous is not None and activation <= previous:
            raise ValueError('unordered native roll schedule')
        previous = activation
    return records, dict(database=str(database), userdata_sha256=hashlib.sha256(blob).hexdigest(),
                         core=str(core), core_sha256=md.sha256(core), method='MasterInstrument.FromBytes / RolloverCollection')


def native_rolls():
    records, _ = native_schedule()
    return {f"NQ {date.fromisoformat(r['contract_month']):%m-%y}": date.fromisoformat(r['date']) for r in records}


def decode_native_file(path):
    """Existing decoder's UTC mode losslessly exposes LOCAL numeric time fields.

    Then strict Eastern localization. Never invoke decoder's guessed fold=1 path.
    This source zone is independently checked against Config.xml + weekly reopens.
    """
    data = ncd.decode_file(path, tz='UTC')
    local = pd.to_datetime(data['utc_us'], unit='us')
    utc = local.tz_localize(md.ET, ambiguous='raise', nonexistent='raise').tz_convert('UTC')
    data['utc_us'] = utc.as_unit('us').asi8
    return data


def clock_provenance():
    import xml.etree.ElementTree as ElementTree
    config = DB.parents[1] / 'Config.xml'
    root = ElementTree.parse(config).getroot()
    fields = {e.tag:e.text for e in root.iter() if e.tag in ('TimeZoneInfoSerializable', 'GlobalMergePolicy')}
    if fields.get('TimeZoneInfoSerializable') != 'Eastern Standard Time' or fields.get('GlobalMergePolicy') != 'MergeNonBackAdjusted':
        raise ValueError(f'unsupported native source configuration: {fields}')
    return dict(path=str(config), sha256=md.sha256(config), **fields,
                raw_stamp='Eastern local minute CLOSE; filename local bar-open date',
                utc_rule='strict America/New_York localization -> utc_us; subtract60s once')


def canonical_bars(data, contract):
    ts = pd.to_datetime(data['utc_us'], unit='us', utc=True) - pd.Timedelta(minutes=1)
    frame = pd.DataFrame({k: data[k] for k in ('open', 'high', 'low', 'close', 'volume')})
    frame['ts_utc'] = ts.strftime('%Y-%m-%dT%H:%M:%SZ')
    frame['contract'] = contract
    return md.to_schema(frame)


def build(*, out=OUT, start='2012-01-01', db=DB, symbol='NQ', quarantine_invalid=False):
    start_day = date.fromisoformat(start)
    schedule, provenance = native_schedule(symbol=symbol)
    windows = [(f"{symbol} {date.fromisoformat(r['contract_month']):%m-%y}", date.fromisoformat(r['date']), date.fromisoformat(schedule[i+1]['date']))
               for i, r in enumerate(schedule[:-1])]
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    audit_path = out.with_suffix('.sources.json')
    fd, temp = tempfile.mkstemp(dir=out.parent, suffix='.tmp')
    os.close(fd)
    stage = Path(temp)
    audit = dict(sample_start_ny=start, roll_rule=ROLL_RULE, roll_provenance=provenance, clock_provenance=clock_provenance(),
                 native_rolls=schedule, files=[], absent_local_file_dates=[], errors=[], blocks=[])
    total = 0
    previous = None
    first = last = None
    native_folders = sorted(d.name for d in db.glob(f'{symbol} *') if d.is_dir() and any(d.glob('*.Last.ncd')))
    first_existing_month = None
    if native_folders:
        tag = native_folders[0].split()[-1]
        first_existing_month = date(2000 + int(tag[-2:]), int(tag[:2]), 1)
    try:
        for cname, activation, stop in windows:
            lo = max(activation, start_day)
            if stop <= lo:
                continue
            folder = db / cname
            all_files = sorted(folder.glob('*.Last.ncd'))
            if not all_files:
                # Future contracts absent are not missing historical history; nor is
                # a contract month older than the instrument's earliest native folder.
                if lo <= date.today():
                    tag = cname.split()[-1]
                    month = date(2000 + int(tag[-2:]), int(tag[:2]), 1)
                    if first_existing_month is not None and month < first_existing_month:
                        audit.setdefault('prehistory_absent_contracts', []).append(
                            dict(contract=cname, start=str(lo), end=str(stop)))
                    else:
                        audit['errors'].append(dict(contract=cname, error='absent contract folder/files', start=str(lo), end=str(stop)))
                continue
            # Native filename is LOCAL bar-OPEN day; final close can be next-day00:00.
            lower = pd.Timestamp(lo, tz=md.ET).tz_convert('UTC')
            upper = pd.Timestamp(stop, tz=md.ET).tz_convert('UTC')
            files = [p for p in all_files if lo <= date.fromisoformat(f'{p.name[:4]}-{p.name[4:6]}-{p.name[6:8]}') <= stop]
            if not files:
                continue
            end_file_day = min(stop, date.fromisoformat(f'{all_files[-1].name[:4]}-{all_files[-1].name[4:6]}-{all_files[-1].name[6:8]}'))
            names = {p.name[:8] for p in files}
            day = lo
            while day <= end_file_day:
                if day.strftime('%Y%m%d') not in names:
                    audit['absent_local_file_dates'].append(dict(contract=cname, date=str(day), weekday=day.weekday()))
                day += timedelta(days=1)
            block = dict(contract=cname, activation_ny=str(activation), end_exclusive_ny=str(stop), rows=0,
                         files_available=len(all_files), files_outside_window=len(all_files)-len(files))
            for p in files:
                record = dict(path=str(p), sha256=md.sha256(p), bytes=p.stat().st_size)
                audit['files'].append(record)
                try:
                    data = decode_native_file(p)
                    record['decoded_rows'] = len(data['utc_us'])
                    if not len(data['utc_us']):
                        record.update(status='empty', selected_rows=0)
                        continue
                    frame = canonical_bars(data, cname)
                    stamps = pd.to_datetime(frame.ts_utc, utc=True)
                    open_days = stamps.dt.tz_convert(md.ET).dt.date
                    expected_day = date.fromisoformat(f'{p.name[:4]}-{p.name[4:6]}-{p.name[6:8]}')
                    if not (open_days == expected_day).all():
                        raise ValueError('stamp outside native filename LOCAL bar-open day')
                    frame = frame[(stamps >= lower) & (stamps < upper)].reset_index(drop=True)
                    record['selected_rows'] = len(frame)
                    record['status'] = 'selected' if len(frame) else 'outside_roll_window'
                    if frame.empty:
                        continue
                    pf = frame[list(PRICE_COLS)].astype(float)
                    bad = ~(pf.low.le(pf.open) & pf.low.le(pf.close) & pf.high.ge(pf.open)
                            & pf.high.ge(pf.close) & pf.low.le(pf.high)
                            & pf.low.gt(0) & pf.high.gt(0))
                    dup = frame['ts_utc'].duplicated(keep='first')
                    if bad.any() or dup.any():
                        if not quarantine_invalid:
                            if bad.any():
                                raise ValueError('invalid OHLC')
                            raise ValueError('unordered/duplicate UTC')
                        if bad.any():
                            audit.setdefault('quarantined_rows', []).extend(
                                dict(path=str(p), contract=cname, ts_utc=str(r.ts_utc),
                                     open=float(r.open), high=float(r.high), low=float(r.low),
                                     close=float(r.close), volume=int(r.volume),
                                     reason='invalid OHLC in raw NT8 .ncd; excluded from canonical, raw file untouched')
                                for r in frame[bad].itertuples())
                            record['quarantined_invalid_ohlc'] = int(bad.sum())
                        if dup.any():
                            audit.setdefault('quarantined_rows', []).extend(
                                dict(path=str(p), contract=cname, ts_utc=str(r.ts_utc),
                                     open=float(r.open), high=float(r.high), low=float(r.low),
                                     close=float(r.close), volume=int(r.volume),
                                     reason='duplicate UTC minute in raw NT8 .ncd (DST fall-back artifact); first occurrence kept, duplicate excluded, raw file untouched')
                                for r in frame[dup].itertuples())
                            record['quarantined_duplicate_utc'] = int(dup.sum())
                        frame = frame[~(bad | dup)].reset_index(drop=True)
                        if frame.empty:
                            record['status'] = 'all_rows_quarantined'
                            continue
                    md.validate(frame, min_year=start_day.year)
                    if previous is not None and frame.ts_utc.iloc[0] <= previous:
                        raise ValueError('overlapping/unordered files')
                    previous = frame.ts_utc.iloc[-1]
                    frame.to_csv(stage, index=False, mode='a', header=total == 0, lineterminator='\n')
                    first = first or frame.ts_utc.iloc[0]
                    last = previous
                    total += len(frame)
                    block['rows'] += len(frame)
                except Exception as exc:
                    record.update(status='error', error=str(exc))
                    audit['errors'].append(dict(path=str(p), error=str(exc)))
                    print(f'ERROR {p}: {exc}', flush=True)
            audit['blocks'].append(block)
            print(f'{cname}: {block["rows"]:,} rows', flush=True)
        selected_paths = {r['path'] for r in audit['files']}
        audit['excluded_files'] = [dict(path=str(p), reason='outside amended sample/native active-contract window; not decoded')
                                   for folder in sorted(db.glob(f'{symbol} *')) for p in sorted(folder.glob('*.Last.ncd'))
                                   if str(p) not in selected_paths]
        audit.update(rows=total, first_utc=first, last_utc=last)
        audit['quarantined_row_count'] = len(audit.get('quarantined_rows', []))
        # Persist full error ledger even when publication fails; never silently skip.
        md.atomic_json(audit_path, audit)
        if audit['errors'] or not total:
            md.journal('data_repair_failed', symbol=symbol, audit=str(audit_path), errors=audit['errors'], staged_rows=total)
            raise ValueError(f'{symbol} publication blocked: {len(audit["errors"])} source errors; {audit_path}')
        audit['coverage'] = coverage(stage)
        audit['sha256'] = md.sha256(stage)
        audit['ambiguous_fold_rows'] = audit['nonexistent_rows'] = 0
        audit['decoder_sha256'] = md.sha256(HERE / 'ncd.py')
        backup = md.publish_staged(stage, out)
        audit['predecessor_backup'] = backup
        md.atomic_json(audit_path, audit)
        entry = md.register(symbol, out, source='CME', kind='futures', origin='Native NT8 db/minute .Last.ncd; strict Eastern-local to UTC-close decode; no price adjustments',
                            roll_rule=ROLL_RULE, rows=total, first_utc=first, last_utc=last,
                            contracts=[b['contract'] for b in audit['blocks'] if b['rows']], sample_start_ny=start,
                            timezone_rule='Native Eastern local close strictly localized to UTC -60s once; America/New_York derived',
                            audit_path=str(audit_path.relative_to(BT)), audit_sha256=md.sha256(audit_path),
                            coverage={k:v for k,v in audit['coverage'].items() if k != 'gaps'}, completeness='observed raw coverage only; gaps/absent files disclosed, no gap filling')
        md.journal('data_repair', symbol=symbol, entry=entry, predecessor_backup=backup)
        return entry
    finally:
        stage.unlink(missing_ok=True)


def coverage(path):
    """Observable gaps, not invented tradable-minute counts; closures remain present."""
    years = {}
    gaps = []
    previous = None
    for f in pd.read_csv(path, chunksize=200000, usecols=['ts_utc','ts_ny']):
        ts = pd.to_datetime(f.ts_utc, utc=True)
        diff = ts.diff().dt.total_seconds().div(60)
        if previous is not None:
            diff.iloc[0] = (ts.iloc[0]-previous).total_seconds()/60
        for i in diff.index[diff > 1]:
            loc = f.index.get_loc(i)
            before = ts.iloc[loc-1] if loc else previous
            gaps.append(dict(after=before.strftime('%Y-%m-%dT%H:%M:%SZ'), before=ts.loc[i].strftime('%Y-%m-%dT%H:%M:%SZ'), absent_minutes=int(diff.loc[i]-1)))
        previous = ts.iloc[-1]
        for y, n in f.ts_ny.str[:4].value_counts().items():
            years[y] = years.get(y, 0) + int(n)
    return dict(rows_by_ny_year=dict(sorted(years.items())), gap_count=len(gaps),
                absent_minutes_between_observed_bars=sum(g['absent_minutes'] for g in gaps),
                note='Includes weekends, maintenance, holidays and no-trade minutes; not all are missing market data.', gaps=gaps)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--symbol', default='NQ')
    ap.add_argument('--out', type=Path, default=None)
    ap.add_argument('--start', default=None)
    ap.add_argument('--quarantine-invalid', action='store_true',
                    help='exclude individual invalid-OHLC rows into audit ledger instead of failing the file')
    args = ap.parse_args()
    sym = args.symbol
    out = args.out or BT / f'CME Data/OHLC/{sym}/{sym}_1m_continuous.csv'
    start = args.start or ('2012-01-01' if sym == 'NQ' else '2009-12-01')
    entry = build(out=out, start=start, symbol=sym, quarantine_invalid=args.quarantine_invalid)
    print(json.dumps(entry, indent=2))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
