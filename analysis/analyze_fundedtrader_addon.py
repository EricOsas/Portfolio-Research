"""Funded Trader Markets $5,000 2-Step Plus: 70% vs 90% profit-split add-on.

Sizes the candidate books to whole 0.01 lots on a $5,000 account, reconstructs
the minute-level floating equity the exports do not carry, and runs the repo's
block bootstrap over the validation window with the firm's real rules.

Rules verified against the official pages 2026-12-20 (see account_rules.json):
  Phase 1 target 8% ($400), Phase 2 target 5% ($250), daily loss 4% ($200) from
  the 5 PM ET reset snapshot, overall loss 10% static ($500), minimum 3 profit
  days (>= 0.5% net) in each evaluation phase and 5 in the funded stage for
  payout eligibility, no consistency rule, on-demand payouts, 70% split default
  / 90% add-on.
  Shield Risk Protocol: floating loss limited to 1% of the initial balance
  ($50), monitored real time; on breach all positions auto-close and the split
  steps 70/30 -> 50/50 -> 40/60 -> 30/70 -> permanently 20/80. The Shield is
  always active on the funded account. The 90% add-on extends it into the
  evaluation: first violation is a soft breach (evaluation continues), the
  second is a hard fail.

The exports carry no MAE/MFE and no entry price, so both are recovered from
1-minute bars plus the known per-lot realised PnL; see _ftm_excursions.py.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
import pandas as pd
import pyarrow as pa
import pyarrow.csv as pcsv

sys.path.insert(0, str(Path(__file__).resolve().parent))

import analyze_the5ers_sizing as T5
import build_live_and_prop_reports as engine

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "reports" / "prop-firms" / "FundedTraderMarkets-5K-2Step" / "reports"
CACHE = Path(r"C:\Users\Administrator\AppData\Local\Temp\opencode\ftm\excursions.parquet")

OH = r"C:\Users\Administrator\Documents\Portfolio\Strategies\Building & Testing\CFD data\OHLCV"
BARS = {
    "XAUUSD": ("XAUUSD", "XAUUSD_1m_metaquotes.csv"),
    "USTEC": ("USTEC", "USTEC_1m_composite.csv"),
    "USDJPY": ("USDJPY", "USDJPY_1m_metaquotes.csv"),
    "EURJPY": ("EURJPY", "EURJPY_1m_metaquotes.csv"),
}

SIZE = 5000.0
DAILY_LOSS = 0.04 * SIZE          # $200
MAX_LOSS = 0.10 * SIZE            # $500 static from the initial balance
SHIELD = 0.01 * SIZE              # $50 floating-loss limit
P1_TARGET = 0.08 * SIZE           # $400
P2_TARGET = 0.05 * SIZE           # $250 on top of the Phase 2 starting balance
PROFIT_DAY = 0.005 * SIZE         # $25 minimum for a day to count
MIN_EVAL_DAYS = 3
MIN_FUNDED_DAYS = 5
# FAQ: 1st violation -> 50/50, 2nd -> 40/60, 3rd -> 30/70, 4th -> permanently 20/80
LADDER = (0.50, 0.40, 0.30, 0.20)
DAY_START_UTC_HOUR = 22           # 5 PM ET reset, approximated at 22:00 UTC

N_SIMS = 5000
HORIZON = 252
BLOCK = 5
SEED = engine.SEED + 501

BOOKS = {
    "X9(L)+OBR": [T5.GOLD_X9, "Overnight Bias ORB"],
    "4-sleeve": [T5.GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Open Drive"],
    "3-sleeve (no index)": [T5.GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY"],
    "funded no gold": ["Flash ORB", "GotobiFix EURJPY", "Tokyo Coil", "Overnight Bias ORB"],
    "funded with gold": ["Flash ORB", T5.GOLD_X9, "GotobiFix EURJPY", "Tokyo Coil"],
    "7-strategy": [T5.GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Flash ORB",
                   "Tokyo Coil", "Open Drive", "Overnight Bias ORB"],
}
TARGETS = [10.0, 15.0, 20.0, 25.0, 30.0, 40.0]


def loads(trades, book, target):
    unit = {s: float(trades.loc[trades["strategy"] == s, "risk_unit"].iloc[0]) for s in book}
    per = target / len(book)
    lots = {s: max(0.01, math.floor(per / unit[s] * 100.0 + 1e-9) / 100.0) for s in book}
    return lots, {s: lots[s] * unit[s] for s in book}


# --------------------------------------------------------------------------
# minute-level floating equity
# --------------------------------------------------------------------------

class MinuteGrid:
    """5 PM ET day boundaries on a 1-minute UTC grid."""

    def __init__(self, dates):
        self.start = pd.Timestamp(dates[0], tz="UTC") + pd.Timedelta(hours=DAY_START_UTC_HOUR)
        end = pd.Timestamp(dates[-1], tz="UTC") + pd.Timedelta(hours=DAY_START_UTC_HOUR + 24)
        self.n_days = int(math.ceil((end - self.start).total_seconds() / 86400))
        self.n = self.n_days * 1440
        self.start_ns = self.start.value
        self.day_dates = pd.date_range(self.start, periods=self.n_days, freq="1440min")


_CLOSES = {}


def minute_close(inst, grid):
    """Close price on the minute grid, forward filled across session gaps."""
    if inst in _CLOSES:
        return _CLOSES[inst]
    d, f = BARS[inst]
    lo = (grid.start - pd.Timedelta(days=7)).strftime("%Y-%m-%dT%H:%M:%SZ")
    hi = (grid.start + pd.Timedelta(minutes=grid.n)).strftime("%Y-%m-%dT%H:%M:%SZ")
    tab = pcsv.read_csv(OH + "\\" + d + "\\" + f, convert_options=pcsv.ConvertOptions(
        include_columns=["ts_utc", "close"],
        column_types={"ts_utc": pa.string(), "close": pa.float64()}))
    df = tab.to_pandas()
    df = df[(df["ts_utc"] >= lo) & (df["ts_utc"] <= hi)]
    b = pd.Series(df["close"].values,
                  index=pd.to_datetime(df["ts_utc"], utc=True)).sort_index()
    b = b[~b.index.duplicated()]
    full = pd.date_range(grid.start, periods=grid.n, freq="1min")
    s = b.reindex(full.union(b.index)).sort_index().ffill().reindex(full).bfill().values.astype(np.float32)
    _CLOSES[inst] = s
    return s


def strategy_minutes(px, grid):
    """Per strategy minute arrays: floating PnL, gross-negative floating, realised.

    All per 1.00 lot, in USD.
    """
    closes = {inst: minute_close(inst, grid) for inst in BARS}
    out = {}
    for strat, s in px.groupby("strategy"):
        fl = np.zeros(grid.n, dtype=np.float32)
        ng = np.zeros(grid.n, dtype=np.float32)
        ex = np.zeros(grid.n, dtype=np.float32)
        for inst, g in s.groupby("instrument"):
            if inst not in closes:
                continue
            arr = closes[inst]
            m0 = ((g["entry_utc"].values.astype("datetime64[ns]").astype("int64")
                   - grid.start_ns) // 60_000_000_000)
            m1 = ((g["exit_utc"].values.astype("datetime64[ns]").astype("int64")
                   - grid.start_ns) // 60_000_000_000)
            dr = g["dirn"].values
            en = g["entry_price"].values
            mt = g["mult"].values
            pnl = g["native_pnl"].values
            jpy = inst.endswith("JPY")
            for i in range(len(g)):
                a = int(m0[i]); z = int(m1[i])
                if z < 0 or a >= grid.n or z < a:
                    continue
                a = max(a, 0); z = min(z, grid.n - 1)
                p = arr[a:z + 1]
                if jpy:
                    up = dr[i] * (p - en[i]) * 100000.0 / np.maximum(p, 1e-9)
                else:
                    up = dr[i] * (p - en[i]) * mt[i]
                fl[a:z + 1] += up
                ng[a:z + 1] += np.minimum(up, 0.0)
                ex[z] += pnl[i]
        out[strat] = (fl, ng, ex)
    return out


def day_features(grid, smin, lots):
    """Per analysis day: realised PnL, worst intraday equity and floating loss."""
    fl = np.zeros(grid.n)
    ng = np.zeros(grid.n)
    ex = np.zeros(grid.n)
    for s, lot in lots.items():
        a, b, c = smin[s]
        fl += a.astype(np.float64) * lot
        ng += b.astype(np.float64) * lot
        ex += c.astype(np.float64) * lot
    fl = fl.reshape(grid.n_days, 1440)
    ng = ng.reshape(grid.n_days, 1440)
    ex = ex.reshape(grid.n_days, 1440)
    eq = np.cumsum(ex, axis=1) + fl
    return pd.DataFrame({
        "date": grid.day_dates,
        "realized": ex.sum(axis=1),
        "worst_equity": eq.min(axis=1),
        "worst_float": fl.min(axis=1),
        "worst_negfloat": ng.min(axis=1),
        "near_limit_minutes": ((fl <= -0.9 * SHIELD) & (fl > -SHIELD)).sum(axis=1),
        "breach_minutes_net": (fl <= -SHIELD).sum(axis=1),
        "breach_minutes_neg": (ng <= -SHIELD).sum(axis=1),
        "active_minutes": (np.abs(fl) > 1e-9).sum(axis=1),
    })


# --------------------------------------------------------------------------
# simulator
# --------------------------------------------------------------------------

def simulate(realized, worst_eq, worst_float, split_start, shield_eval):
    """FTM 2-Step Plus day loop, vectorised over paths.

    shield_eval: True for the 90% add-on (Shield active in evaluation).
    Payout model: on-demand, paid once 5 profit days are banked and the account
    is above its starting balance; the paid profit leaves the account.
    """
    n, h = realized.shape
    phase = np.ones(n, dtype=np.int8)          # 1,2 evaluation; 3 funded; 4 failed
    bal = np.full(n, SIZE)
    pdays = np.zeros(n, dtype=np.int16)
    eval_viol = np.zeros(n, dtype=np.int16)
    split_level = np.zeros(n, dtype=np.int16)
    rates = np.array([split_start] + list(LADDER))
    payout = np.zeros(n)
    first_payout_day = np.full(n, -1, dtype=int)
    reached_funded = np.zeros(n, dtype=bool)
    funded_day = np.full(n, -1, dtype=int)
    eval_fail_daily = np.zeros(n, dtype=bool)
    eval_fail_max = np.zeros(n, dtype=bool)
    eval_fail_shield = np.zeros(n, dtype=bool)
    eval_fail_days = np.zeros(n, dtype=bool)
    funded_breach = np.zeros(n, dtype=bool)
    funded_fail = np.zeros(n, dtype=bool)
    payout_m3 = np.zeros(n)
    payout_m6 = np.zeros(n)

    for d in range(h):
        pnl = realized[:, d]
        weq = worst_eq[:, d]
        wfl = worst_float[:, d]

        # --- evaluation --------------------------------------------------------
        ev = (phase <= 2)
        daily_hit = ev & (weq <= -DAILY_LOSS)
        max_hit = ev & (bal + weq <= SIZE - MAX_LOSS)
        shield_hit = np.zeros(n, dtype=bool)
        if shield_eval:
            shield_hit = ev & (wfl <= -SHIELD)
        hard = shield_hit & (eval_viol >= 1)
        eval_viol = np.where(shield_hit, eval_viol + 1, eval_viol)
        eval_fail_daily |= daily_hit
        eval_fail_max |= max_hit
        eval_fail_shield |= hard
        failed = daily_hit | max_hit | hard
        # a failed phase-2 day after a phase-1 pass still ends the account
        ok = ev & ~failed
        bal = np.where(ok, bal + pnl, bal)
        pdays = np.where(ok & (pnl >= PROFIT_DAY), pdays + 1, pdays)
        p1_done = ok & (phase == 1) & (bal >= SIZE + P1_TARGET) & (pdays >= MIN_EVAL_DAYS)
        pdays = np.where(p1_done, 0, pdays)
        phase = np.where(p1_done, 2, phase)
        p2_done = ok & (phase == 2) & (bal >= SIZE + P1_TARGET + P2_TARGET) & (pdays >= MIN_EVAL_DAYS)
        pdays = np.where(p2_done, 0, pdays)
        phase = np.where(p2_done, 3, phase)
        reached_funded |= p2_done
        funded_day = np.where(p2_done, d, funded_day)
        bal = np.where(p2_done, SIZE, bal)
        split_level = np.where(p2_done, 0, split_level)
        phase = np.where(ev & failed, 4, phase)

        # --- funded ------------------------------------------------------------
        fd = phase == 3
        f_daily = fd & (weq <= -DAILY_LOSS)
        f_max = fd & (bal + weq <= SIZE - MAX_LOSS)
        f_shield = fd & (wfl <= -SHIELD)
        funded_breach |= f_shield
        split_level = np.where(f_shield, np.minimum(split_level + 1, len(LADDER)), split_level)
        f_failed = f_daily | f_max
        funded_fail |= f_failed
        ok = fd & ~f_failed
        bal = np.where(ok, bal + pnl, bal)
        pdays = np.where(ok & (pnl >= PROFIT_DAY), pdays + 1, pdays)
        phase = np.where(f_failed, 4, phase)
        rate = rates[np.clip(split_level, 0, len(rates) - 1)]
        ready = ok & (pdays >= MIN_FUNDED_DAYS) & (bal > SIZE)
        gain = np.where(ready, bal - SIZE, 0.0)
        payout += gain * rate
        first_payout_day = np.where(ready & (first_payout_day < 0), d, first_payout_day)
        bal = np.where(ready, SIZE, bal)
        pdays = np.where(ready, 0, pdays)

        if d == 62:
            payout_m3 = payout.copy()
        if d == 125:
            payout_m6 = payout.copy()

    never_funded = ~reached_funded
    return {
        "eval_pass_rate": float(reached_funded.mean()),
        "eval_fail_daily": float((eval_fail_daily & never_funded).mean()),
        "eval_fail_max": float((eval_fail_max & never_funded).mean()),
        "eval_fail_shield": float((eval_fail_shield & never_funded).mean()),
        "eval_fail_days": float((eval_fail_days & never_funded).mean()),
        "eval_unresolved": float((phase[never_funded] != 4).mean()) if never_funded.any() else 0.0,
        "funded_first_payout_rate": float((first_payout_day >= 0).mean()),
        "first_payout_conditional": float((first_payout_day >= 0)[reached_funded].mean()) if reached_funded.any() else 0.0,
        "days_to_first_payout": float(np.median(first_payout_day[first_payout_day >= 0] - funded_day[first_payout_day >= 0]))
        if (first_payout_day >= 0).any() else -1.0,
        "expected_payout_3m": float(payout_m3.mean()),
        "expected_payout_6m": float(payout_m6.mean()),
        "expected_payout_12m": float(payout.mean()),
        "funded_breach_rate": float(funded_breach[reached_funded].mean()) if reached_funded.any() else 0.0,
        "funded_fail_rate": float(funded_fail[reached_funded].mean()) if reached_funded.any() else 0.0,
        "failed_rate": float((phase == 4).mean()),
    }


def main():
    px = pd.read_parquet(CACHE)
    allt, _ = engine.load_platform_trades("MT5")
    trades = T5.calibrate(allt)
    dates, _, _, _, _ = engine.make_matrices(trades)
    cut = max(1, min(len(dates) - 1, int(len(dates) * 0.60)))
    val = dates[cut:]
    print("validation window", val[0].date(), "->", val[-1].date(), len(val), "days", flush=True)

    want = sorted({s for b in BOOKS.values() for s in b})
    trades = trades[trades["strategy"].isin(want)].copy()

    grid = MinuteGrid(val)
    smin = strategy_minutes(px, grid)
    print("minute grid", grid.n_days, "days", flush=True)

    rows = []
    for bname, book in BOOKS.items():
        for target in TARGETS:
            lots, risk = loads(trades, book, target)
            feat = day_features(grid, smin, lots)
            arr = feat.set_index("date").reindex(grid.day_dates)
            for c in ("realized", "worst_equity", "worst_float"):
                arr[c] = arr[c].fillna(0.0)
            M = arr[["realized", "worst_equity", "worst_float"]].values
            idx = T5.sample_joint(M, grid.day_dates, SEED + len(rows))
            rz, we, wf = idx[:, :, 0], idx[:, :, 1], idx[:, :, 2]
            r70 = simulate(rz, we, wf, 0.70, False)
            r90 = simulate(rz, we, wf, 0.90, True)
            rows.append({
                "book": bname, "target_usd": target,
                "lots": ", ".join(f"{s} {lots[s]:.2f}" for s in book),
                "book_1R_usd": round(sum(risk.values()), 2),
                "book_1R_pct": round(sum(risk.values()) / SIZE * 100, 3),
                "shield_in_1R": round(SHIELD / max(sum(risk.values()), 1e-9), 2),
                "days_float_breach": int((feat["worst_float"] <= -SHIELD).sum()),
                "days_negfloat_breach": int((feat["worst_negfloat"] <= -SHIELD).sum()),
                "breach_minutes_net": int(feat["breach_minutes_net"].sum()),
                "max_float_usd": round(float(feat["worst_float"].min()), 2),
                "max_negfloat_usd": round(float(feat["worst_negfloat"].min()), 2),
                "pass70": r70["eval_pass_rate"], "pass90": r90["eval_pass_rate"],
                "shield_fail90": r90["eval_fail_shield"],
                "payout12_70": r70["expected_payout_12m"],
                "payout12_90": r90["expected_payout_12m"],
                "first_pay70": r70["funded_first_payout_rate"],
                "first_pay90": r90["funded_first_payout_rate"],
                "breach_funded70": r70["funded_breach_rate"],
                "breach_funded90": r90["funded_breach_rate"],
            })
            print(f"{bname:20s} {target:5.0f} 1R {rows[-1]['book_1R_usd']:6.2f} "
                  f"| 70 pass {r70['eval_pass_rate']:.3f} pay {r70['expected_payout_12m']:7.1f} "
                  f"| 90 pass {r90['eval_pass_rate']:.3f} pay {r90['expected_payout_12m']:7.1f} "
                  f"| shieldfail {r90['eval_fail_shield']:.3f}", flush=True)

    df = pd.DataFrame(rows)
    OUT.mkdir(parents=True, exist_ok=True)
    df.to_csv(OUT / "addon_comparison.csv", index=False)
    print("wrote", OUT / "addon_comparison.csv", flush=True)


if __name__ == "__main__":
    main()
