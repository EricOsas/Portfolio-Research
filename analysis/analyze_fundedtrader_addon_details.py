"""Shield diagnostics, 70-vs-90 funded payout comparison, break-even, sensitivity.

Run after analyze_fundedtrader_addon.py; reuses its validated rule model and the
minute-level floating reconstruction. Outputs land next to addon_comparison.csv.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))

import analyze_the5ers_sizing as T5
import analyze_fundedtrader_addon as A
import build_live_and_prop_reports as engine

OUT = A.OUT
# Chosen configuration: the whole 7-strategy book at the sizing that maximises
# 12-month expected payout under the 70% split and 10% static max loss.
BOOK_NAME = "7-strategy"
TARGET = 25.0
SENS_TARGETS = [12.5, 18.75, 25.0, 31.25]


def build():
    px = pd.read_parquet(A.CACHE)
    trades, _ = engine.load_platform_trades("MT5")
    trades = T5.calibrate(trades)
    dates, _, _, _, _ = engine.make_matrices(trades)
    val = dates[max(1, int(len(dates) * 0.60)):]
    grid = A.MinuteGrid(val)
    smin = A.strategy_minutes(px, grid)
    return trades, grid, smin


def shield_diagnostics(grid, smin, lots):
    """Attribute the worst combined floating loss of each day to strategies."""
    fl = {}
    for s, lot in lots.items():
        fl[s] = smin[s][0].astype(np.float64) * lot
    net = sum(fl.values())
    net = net.reshape(grid.n_days, 1440)
    idx = net.argmin(axis=1)
    worst = net.min(axis=1)
    rows = []
    for d in range(grid.n_days):
        if worst[d] > -A.SHIELD:
            continue
        minute = int(idx[d])
        parts = {s: float(fl[s].reshape(grid.n_days, 1440)[d, minute]) for s in lots}
        worst_s = min(parts, key=parts.get)
        # how many minutes of the day the book sat inside 90-100% of the limit
        near = int(((net[d] <= -0.9 * A.SHIELD) & (net[d] > -A.SHIELD)).sum())
        rows.append({
            "date": grid.day_dates[d].date(),
            "hour_utc": (grid.day_dates[d] + pd.Timedelta(minutes=minute)).hour,
            "worst_float_usd": round(float(worst[d]), 2),
            "worst_strategy": worst_s,
            "worst_strategy_usd": round(parts[worst_s], 2),
            "near_limit_minutes": near,
            "breach_minutes": int((net[d] <= -A.SHIELD).sum()),
        })
    return pd.DataFrame(rows)


def funded_only(smin, grid, lots, split_start):
    """Funded stage in isolation, no evaluation, 252-day horizon."""
    feat = A.day_features(grid, smin, lots)
    arr = feat.set_index("date").reindex(grid.day_dates)
    for c in ("realized", "worst_equity", "worst_float"):
        arr[c] = arr[c].fillna(0.0)
    M = arr[["realized", "worst_equity", "worst_float"]].values
    idx = T5.sample_joint(M, grid.day_dates, A.SEED + 9000)
    rz, we, wf = idx[:, :, 0], idx[:, :, 1], idx[:, :, 2]
    n, h = rz.shape
    phase = np.full(n, 3, dtype=np.int8)
    bal = np.full(n, A.SIZE)
    pdays = np.zeros(n, dtype=np.int16)
    level = np.zeros(n, dtype=np.int16)
    rates = np.array([split_start] + list(A.LADDER))
    payout = np.zeros(n)
    first = np.full(n, -1, dtype=int)
    breaches = np.zeros(n, dtype=np.int16)
    failed = np.zeros(n, dtype=bool)
    pay3 = np.zeros(n); pay6 = np.zeros(n)
    for d in range(h):
        live = ~failed
        f_shield = live & (wf[:, d] <= -A.SHIELD)
        breaches += f_shield.astype(np.int16)
        level = np.where(f_shield, np.minimum(level + 1, len(A.LADDER)), level)
        f_fail = live & ((we[:, d] <= -A.DAILY_LOSS) | (bal + we[:, d] <= A.SIZE - A.MAX_LOSS))
        failed |= f_fail
        ok = live & ~f_fail
        bal = np.where(ok, bal + rz[:, d], bal)
        pdays = np.where(ok & (rz[:, d] >= A.PROFIT_DAY), pdays + 1, pdays)
        rate = rates[np.clip(level, 0, len(rates) - 1)]
        ready = ok & (pdays >= A.MIN_FUNDED_DAYS) & (bal > A.SIZE)
        payout += np.where(ready, bal - A.SIZE, 0.0) * rate
        first = np.where(ready & (first < 0), d, first)
        bal = np.where(ready, A.SIZE, bal)
        pdays = np.where(ready, 0, pdays)
        if d == 62: pay3 = payout.copy()
        if d == 125: pay6 = payout.copy()
    return {
        "split_start": split_start,
        "first_payout_rate": float((first >= 0).mean()),
        "days_to_first_payout": float(np.median(first[first >= 0])) if (first >= 0).any() else -1.0,
        "payout_3m": float(pay3.mean()), "payout_6m": float(pay6.mean()),
        "payout_12m": float(payout.mean()),
        "share_with_any_breach": float((breaches >= 1).mean()),
        "share_with_2plus_breach": float((breaches >= 2).mean()),
        "mean_breaches": float(breaches.mean()),
        "closure_rate": float(failed.mean()),
    }


def main():
    trades, grid, smin = build()
    lots, risk = A.loads(trades, A.BOOKS[BOOK_NAME], TARGET)
    print("book", BOOK_NAME, "1R", round(sum(risk.values()), 2), "lots", lots, flush=True)

    # 1. Shield diagnostics on the real history at the chosen sizing
    diag = shield_diagnostics(grid, smin, lots)
    diag.to_csv(OUT / "shield_breach_days.csv", index=False)
    print("breach days", len(diag), "worst", diag["worst_float_usd"].min(), flush=True)
    print(diag["worst_strategy"].value_counts().to_string(), flush=True)
    print("hour buckets", diag["hour_utc"].value_counts().sort_index().to_dict(), flush=True)

    # 2. Funded-only 70 vs 90 payout comparison
    rows = [funded_only(smin, grid, lots, s) for s in (0.70, 0.90)]
    pd.DataFrame(rows).to_csv(OUT / "funded_payout_comparison.csv", index=False)
    for r in rows:
        print({k: (round(v, 3) if isinstance(v, float) else v) for k, v in r.items()}, flush=True)

    ev70, ev90 = rows[0]["payout_12m"], rows[1]["payout_12m"]
    p_be = 1.0 - ev70 / ev90
    print("break-even eval shield hard-fail probability", round(p_be, 4), flush=True)

    # 3. Sensitivity: scale the per-sleeve target (risk) up/down
    sens = []
    for t in SENS_TARGETS:
        l, r = A.loads(trades, A.BOOKS[BOOK_NAME], t)
        feat = A.day_features(grid, smin, l)
        arr = feat.set_index("date").reindex(grid.day_dates).fillna(0.0)
        M = arr[["realized", "worst_equity", "worst_float"]].values
        idx = T5.sample_joint(M, grid.day_dates, A.SEED + 700 + len(sens))
        rz, we, wf = idx[:, :, 0], idx[:, :, 1], idx[:, :, 2]
        s70 = A.simulate(rz, we, wf, 0.70, False)
        s90 = A.simulate(rz, we, wf, 0.90, True)
        sens.append({
            "target_usd": t, "risk_scale": round(t / TARGET, 2),
            "book_1R_usd": round(sum(r.values()), 2),
            "book_1R_pct": round(sum(r.values()) / A.SIZE * 100, 3),
            "days_float_breach": int((feat["worst_float"] <= -A.SHIELD).sum()),
            "pass70": s70["eval_pass_rate"], "pass90": s90["eval_pass_rate"],
            "shield_fail90": s90["eval_fail_shield"],
            "payout12_70": s70["expected_payout_12m"],
            "payout12_90": s90["expected_payout_12m"],
            "lots": ", ".join(f"{s} {l[s]:.2f}" for s in l),
        })
        print("sens", t, sens[-1]["book_1R_usd"], round(sens[-1]["pass70"], 3),
              round(sens[-1]["pass90"], 3), round(sens[-1]["payout12_70"], 1),
              round(sens[-1]["payout12_90"], 1), flush=True)
    pd.DataFrame(sens).to_csv(OUT / "addon_sensitivity.csv", index=False)
    print("done", flush=True)


if __name__ == "__main__":
    main()
