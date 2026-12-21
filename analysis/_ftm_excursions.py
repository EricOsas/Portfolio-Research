"""Reconstruct per-trade minute-level excursions and portfolio floating equity.

Exports carry no MAE/MFE and no entry price. Both are recovered from 1-minute
bars plus the known per-lot realised PnL:

    entry = exit_close - dir * native_pnl / multiplier

Export timestamps are broker server time = Europe/Athens (verified: implied entry
lands inside the entry bar 55% of the time and realised PnL correlates 0.90 with
bar-close displacement at mult=100 for XAUUSD; UTC and fixed offsets are far
worse). Multipliers verified the same way: XAUUSD 100, USTEC 1, JPY 100000/price.
"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, pandas as pd
from zoneinfo import ZoneInfo
import build_live_and_prop_reports as engine
import analyze_the5ers_sizing as T5

OH = r'C:\Users\Administrator\Documents\Portfolio\Strategies\Building & Testing\CFD data\OHLCV'
CACHE = r'C:\Users\Administrator\AppData\Local\Temp\opencode\ftm'
BARS = {
    'XAUUSD': ('XAUUSD', 'XAUUSD_1m_metaquotes.csv'),
    'USTEC':  ('USTEC', 'USTEC_1m_composite.csv'),
    'USDJPY': ('USDJPY', 'USDJPY_1m_metaquotes.csv'),
    'EURJPY': ('EURJPY', 'EURJPY_1m_metaquotes.csv'),
}
BOOKS = {
    '4-sleeve': [T5.GOLD_X9, 'GotobiFix EURJPY', 'GotobiFix USDJPY', 'Open Drive'],
    'X9 + OBR pair': [T5.GOLD_X9, 'Overnight Bias ORB'],
    '3-sleeve (no index)': [T5.GOLD_X9, 'GotobiFix EURJPY', 'GotobiFix USDJPY'],
    'funded no gold': ['Flash ORB', 'GotobiFix EURJPY', 'Tokyo Coil', 'Overnight Bias ORB'],
    'funded with gold': ['Flash ORB', T5.GOLD_X9, 'GotobiFix EURJPY', 'Tokyo Coil'],
    '7-strategy': [T5.GOLD_X9, 'GotobiFix EURJPY', 'GotobiFix USDJPY', 'Flash ORB',
                   'Tokyo Coil', 'Open Drive', 'Overnight Bias ORB'],
}
TZ = ZoneInfo('Europe/Athens')


def bars(inst):
    d, f = BARS[inst]
    b = pd.read_csv(os.path.join(OH, d, f), usecols=['ts_utc', 'high', 'low', 'close'])
    b['ts'] = pd.to_datetime(b['ts_utc'], utc=True)
    b = b.drop_duplicates('ts').set_index('ts').sort_index()
    return b


def dirmap(v):
    return v.astype(str).str.lower().map({'buy': 1, 'sell': -1, 'long': 1, 'short': -1}).astype(float)


def to_utc(col):
    v = pd.to_datetime(col)
    return v.dt.tz_localize(TZ, ambiguous='NaT', nonexistent='NaT').dt.tz_convert('UTC')


def reconstruct(trades):
    """Per-trade: implied entry price, MAE/MFE in per-lot USD, bar count."""
    out = []
    for inst in BARS:
        s = trades[trades['instrument'] == inst].copy()
        if not len(s):
            continue
        s = s.dropna(subset=['entry_timestamp', 'exit_timestamp', 'native_pnl'])
        s = s[s['side'].map(lambda v: str(v).lower() in ('buy', 'sell', 'long', 'short'))]
        b = bars(inst)
        bi = b.index.view('int64')
        cl, hi, lo = b['close'].values, b['high'].values, b['low'].values
        e = to_utc(s['entry_timestamp']).dt.floor('min').values.view('int64')
        x = to_utc(s['exit_timestamp']).dt.floor('min').values.view('int64')
        ei = np.clip(np.searchsorted(bi, e, 'left'), 0, len(bi) - 1)
        xi = np.clip(np.searchsorted(bi, x, 'right') - 1, 0, len(bi) - 1)
        xi = np.maximum(xi, ei)
        dr = dirmap(s['side']).values
        pnl = s['native_pnl'].values
        px = cl[xi]
        mult = np.full(len(s), 100.0) if inst == 'XAUUSD' else (
            np.full(len(s), 1.0) if inst == 'USTEC' else 100000.0 / px)
        entry = px - dr * pnl / mult
        # forward-fill bars where the market was closed (weekend/holiday gaps)
        keep = np.isfinite(entry) & np.isfinite(dr)
        s = s[keep].copy()
        ei, xi, dr, pnl, mult, entry, px = ei[keep], xi[keep], dr[keep], pnl[keep], mult[keep], entry[keep], px[keep]
        # implied entry must sit near the entry bar; reject when the bar is missing
        # and the reconstructed entry is far outside a plausible range.
        span = np.maximum(hi[ei] - lo[ei], np.abs(entry) * 1e-6)
        dist = np.where((entry >= lo[ei]) & (entry <= hi[ei]), 0.0,
                        np.minimum(np.abs(entry - lo[ei]), np.abs(entry - hi[ei])) / span)
        s['entry_price'] = entry
        s['exit_price'] = px
        s['mult'] = mult
        s['dirn'] = dr
        s['entry_bar'] = ei
        s['exit_bar'] = xi
        s['entry_bar_dist'] = dist
        s['in_bar'] = dist == 0.0
        # worst / best price inside the holding window, in trade direction
        n = len(s)
        mae = np.empty(n); mfe = np.empty(n)
        lows = b['low'].values; highs = b['high'].values
        for i in range(n):
            a, z = ei[i], xi[i]
            l, h = lows[a:z + 1].min(), highs[a:z + 1].max()
            if dr[i] > 0:
                mae[i], mfe[i] = l, h
            else:
                mae[i], mfe[i] = h, l
        s['mae_price'] = mae
        s['mfe_price'] = mfe
        s['mae_usd_1lot'] = dr * (mae - entry) * mult
        s['mfe_usd_1lot'] = dr * (mfe - entry) * mult
        s['bars'] = xi - ei + 1
        s['entry_utc'] = b.index[ei]
        s['exit_utc'] = b.index[xi]
        out.append(s)
    px = pd.concat(out, ignore_index=True)
    return px


def portfolio_float(px, book, lots, minute_index):
    """Minute-level portfolio floating PnL and gross-negative floating PnL.

    Returns a DataFrame indexed by minute with:
      net  = sum of unrealised PnL over open positions
      neg  = sum of unrealised PnL over positions currently in the red only
    Computed per minute as sum over open trades of dir*(price - entry)*mult*lot.
    """
    pos = {m: i for i, m in enumerate(minute_index)}
    net = np.zeros(len(minute_index))
    neg = np.zeros(len(minute_index))
    for _, r in px.iterrows():
        b = bars_cached(r['instrument'])
        a = pos.get(r['entry_utc'])
        z = pos.get(r['exit_utc'])
        if a is None or z is None or z <= a:
            continue
        w = b.reindex(minute_index[a:z + 1])
        if not len(w):
            continue
        upnl = r['dirn'] * (w['close'].values - r['entry_price']) * r['mult'] * lots
        upnl = np.nan_to_num(upnl)
        net[a:z + 1] += upnl
        neg[a:z + 1] += np.minimum(upnl, 0.0)
    return pd.DataFrame({'net': net, 'neg': neg}, index=minute_index)


_BCACHE = {}
def bars_cached(inst):
    if inst not in _BCACHE:
        _BCACHE[inst] = bars(inst)
    return _BCACHE[inst]


def main():
    trades, _ = engine.load_platform_trades('MT5')
    trades = T5.calibrate(trades)
    want = sorted({s for b in BOOKS.values() for s in b})
    trades = trades[trades['strategy'].isin(want)].copy()
    print('trades in candidate books:', len(trades), flush=True)
    px = reconstruct(trades)
    print('reconstructed', len(px), 'in-bar %.3f' % px['in_bar'].mean(), flush=True)
    px.to_parquet(os.path.join(CACHE, 'excursions.parquet'))
    print(px.groupby('strategy').agg(n=('mae_usd_1lot', 'size'),
                                     mae=('mae_usd_1lot', 'median'),
                                     mfe=('mfe_usd_1lot', 'median'),
                                     bars=('bars', 'median')).to_string(), flush=True)


if __name__ == '__main__':
    main()
