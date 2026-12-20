"""The5ers Bootcamp stage sizing: percent-of-balance risk with minimum-lot floors.

The main prop engine sizes a book in fixed dollars. Real EAs size from the
current account balance, and the smallest tradable position (0.01 lot) sets a
dollar floor per sleeve. This script models what the operator actually places:

    risk_i(day) = max(pct * current_balance, min_lot_risk_i)

for each sleeve i, with the evaluation book used through Steps 1-3 and the
funded book used after funding (the real mid-account switch, not a
multiplication of two independent runs).

It writes reports/prop-firms/The5ers-20K-Bootcamp/reports/stage_sizing.csv,
stage_sizing.md, book_sizing.csv, pair_sizing.csv and plan_switch.csv. Run:
python analysis/analyze_the5ers_sizing.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "analysis"))
import build_live_and_prop_reports as engine  # noqa: E402

OUT = ROOT / "reports" / "prop-firms" / "The5ers-20K-Bootcamp" / "reports"
# The five Gold X9 exports are one EA at five TradeFrequency settings and are
# mutually exclusive: a book may hold one preset, never two.
GOLD_X9 = "Gold X9 (Low)"  # preset chosen by the screening; see reports/strategy_suitability.md
INSTRUMENTS = {
    GOLD_X9: "XAUUSD", "GotobiFix EURJPY": "EURJPY", "GotobiFix USDJPY": "USDJPY",
    "Open Drive": "USTEC", "Flash ORB": "USTEC", "Tokyo Coil": "USDJPY",
    "Overnight Bias ORB": "USTEC",
}
N_SIMS = 5000
HORIZON = 252
BLOCK = 5
SEED = 20261122

EVAL_BOOK = [GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Open Drive"]
FUNDED_BOOK = ["Flash ORB", GOLD_X9, "GotobiFix EURJPY", "Tokyo Coil"]
FUNDED_NO_X9 = ["Flash ORB", "GotobiFix EURJPY", "Tokyo Coil", "Overnight Bias ORB"]
# Funded book approved by the owner 2026-12-20 (reports/prop-firms/The5ers-20K-Bootcamp/
# live/2026-12-20-gold-x9-funded-decision.md): Gold X9 (Low) at 0.02 lot (USD 19.80 1R,
# 0.10% of USD 20,000 - deliberately below the 0.15% dial because the 15-leg ladder has
# no per-symbol floating-loss cap at The5ers), Flash ORB dropped, the other three sleeves
# at the deployed 0.15% lots. Fixed lots, the same numbers the funded .set files carry.
FUNDED_APPROVED_BOOK = [GOLD_X9, "Overnight Bias ORB", "GotobiFix EURJPY", "Tokyo Coil"]
FUNDED_APPROVED_LOTS = {GOLD_X9: 0.02, "Overnight Bias ORB": 0.49,
                        "GotobiFix EURJPY": 0.28, "Tokyo Coil": 0.17}
PAIRS = [
    [GOLD_X9, "Overnight Bias ORB"],
    ["GotobiFix EURJPY", "Overnight Bias ORB"],
    ["GotobiFix USDJPY", "Overnight Bias ORB"],
    ["Flash ORB", "Overnight Bias ORB"],
    ["Gold ORB (RBE)", GOLD_X9],
    ["GotobiFix EURJPY", "Tokyo Coil"],
]
EQUAL_SPLIT_USD = 25.0

# Three books, sized to a target risk in whole 0.01 lots.
BOOKS = {
    "Phase book (4 sleeves)": [GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Open Drive"],
    "Phase book (X9 + OBR pair)": [GOLD_X9, "Overnight Bias ORB"],
    "Funded book (no gold)": ["Flash ORB", "GotobiFix EURJPY", "Tokyo Coil", "Overnight Bias ORB"],
    "Low-risk book (Flash + OBR)": ["Flash ORB", "Overnight Bias ORB"],
}
TARGETS = [25.0, 50.0, 100.0]

# (label, evaluation pct per sleeve, funded pct per sleeve, funded book)
SCENARIOS = [
    ("A. Physical minimum, no scaling", 0.00001, 0.00001, FUNDED_BOOK),
    ("B. 0.05%/sleeve, scaled", 0.0005, 0.0005, FUNDED_BOOK),
    ("C. 0.125%/sleeve, scaled", 0.00125, 0.00125, FUNDED_BOOK),
    ("D. 0.25%/sleeve, scaled", 0.0025, 0.0025, FUNDED_BOOK),
    ("E. 0.5%/sleeve, scaled", 0.005, 0.005, FUNDED_BOOK),
    ("F. Min eval, funded without X9 at 0.125%/sleeve", 0.0005, 0.00125, FUNDED_NO_X9),
    ("G. Min eval, funded without X9 at 0.25%/sleeve", 0.0005, 0.0025, FUNDED_NO_X9),
]


def min_lot_risk(trades: pd.DataFrame, strategy: str) -> float:
    """1R in dollars at the broker minimum (0.01 lot).

    Uses the same frozen training-sample risk_unit the R-multiples are built
    from, so the dollar floor and the simulated R paths share one calibration.
    """
    unit = trades.loc[trades["strategy"] == strategy, "risk_unit"]
    if len(unit) and np.isfinite(float(unit.iloc[0])) and float(unit.iloc[0]) > 0:
        return float(unit.iloc[0]) * 0.01
    x = trades[(trades["strategy"] == strategy) & (trades["native_pnl"] < 0)]
    return float((x["native_pnl"].abs() / (x["quantity"] * 100.0)).mean() * 0.01)


def sample_joint(matrix: np.ndarray, date_index, seed: int):
    """Block-bootstrap whole rows so sleeve correlation survives resampling."""
    rng = np.random.default_rng(seed)
    n_days = len(matrix)
    block = max(1, min(BLOCK, n_days))
    nblocks = int(math.ceil(HORIZON / block))
    dates = pd.DatetimeIndex(date_index)
    candidates = np.flatnonzero((dates.weekday == 0) &
                                (np.arange(n_days) + block <= n_days))
    if len(candidates) == 0:
        candidates = np.arange(max(1, n_days - block + 1))
    starts = rng.choice(candidates, size=(N_SIMS, nblocks), replace=True)
    idx = (starts[:, :, None] + np.arange(block)[None, None, :]) % n_days
    idx = idx.reshape(N_SIMS, -1)[:, :HORIZON]
    return matrix[idx]


def simulate_stages(eval_r: np.ndarray, eval_floors: np.ndarray,
                    funded_r: np.ndarray, funded_floors: np.ndarray,
                    eval_pct: float, funded_pct: float):
    n = eval_r.shape[0]
    h = eval_r.shape[1]
    step = np.ones(n, dtype=np.int8)          # 1..3 evaluation, 4 funded, 5 failed
    bal = np.full(n, 5000.0)
    step_balance = (5000.0, 10000.0, 15000.0)
    target = tuple(b * 1.06 for b in step_balance)
    floor = tuple(b * 0.95 for b in step_balance)
    funded_balance = 20000.0
    funded_floor = funded_balance * 0.96

    pass1 = np.full(n, -1, dtype=int)
    pass2 = np.full(n, -1, dtype=int)
    pass3 = np.full(n, -1, dtype=int)
    fail_step = np.zeros((3, n), dtype=bool)
    fail_max = np.zeros(n, dtype=bool)
    f_breach = np.zeros(n, dtype=bool)
    f_breach_day = np.full(n, -1, dtype=int)
    f_age = np.zeros(n, dtype=int)
    payout_day = np.full(n, -1, dtype=int)
    payout = np.zeros(n)
    payout_count = np.zeros(n, dtype=int)
    total_cash = np.zeros(n)
    risk_ratio = np.zeros((4, n))              # realized risk / balance by stage
    risk_days = np.zeros(4, dtype=int)

    for d in range(h):
        start = step.copy()
        start_bal = bal.copy()

        # Evaluation book, one risk budget per sleeve.
        eval_risk = np.maximum(eval_pct * start_bal[:, None], eval_floors[None, :])
        eval_daily = (eval_r[:, d, :] * eval_risk).sum(axis=1)
        # Funded book, same rule.
        f_risk = np.maximum(funded_pct * start_bal[:, None], funded_floors[None, :])
        f_daily = (funded_r[:, d, :] * f_risk).sum(axis=1)

        for idx, st in enumerate((1, 2, 3)):
            m = start == st
            if not m.any():
                continue
            bal[m] += eval_daily[m]
            risk_ratio[idx, m] += eval_risk[m].sum(axis=1) / start_bal[m]
            risk_days[idx] += int(m.sum())
            bad = m & (bal <= floor[idx])
            fail_step[idx] |= bad
            fail_max |= bad
            step[bad] = 5
            ok = m & (step == st) & (bal >= target[idx])
            if ok.any():
                step[ok] = st + 1
                bal[ok] = (10000.0, 15000.0, funded_balance)[idx]
                if st == 1:
                    pass1[ok] = d
                elif st == 2:
                    pass2[ok] = d
                else:
                    pass3[ok] = d
                    f_age[ok] = 0

        funded = (start == 4) & (step == 4)
        if funded.any():
            pause = 0.03 * start_bal[funded]
            raw = f_daily[funded]
            bal[funded] += np.maximum(raw, -pause)
            risk_ratio[3, funded] += f_risk[funded].sum(axis=1) / start_bal[funded]
            risk_days[3] += int(funded.sum())
            f_age[funded] += 1
            bad = funded & (bal <= funded_floor)
            f_breach |= bad
            f_breach_day[bad] = d
            fail_max |= bad
            step[bad] = 5
            # USD 300 gross minimum payout (USD 150 net); smaller gains carry forward.
            due = funded & (step == 4) & (f_age > 0) & (f_age % 10 == 0) & (bal - funded_balance >= 300.0 - 1e-9)
            if due.any():
                amt = np.zeros(n)
                amt[due] = (bal[due] - funded_balance) * 0.50
                total_cash[due] += amt[due]
                payout_count[due] += 1
                first = due & (payout_day < 0)
                payout_day[first] = d
                payout[first] = amt[first]
                bal[due] = funded_balance

    reached = pass3 >= 0
    first_payout = payout_day >= 0
    realized = [float(risk_ratio[i].sum() / risk_days[i]) if risk_days[i] else np.nan
                for i in range(4)]
    return {
        "pass_step1_rate": float((pass1 >= 0).mean()),
        "pass_step2_conditional": float((pass2 >= 0).sum() / max(1, (pass1 >= 0).sum())),
        "pass_step3_conditional": float((pass3 >= 0).sum() / max(1, (pass2 >= 0).sum())),
        "reach_funded_rate": float(reached.mean()),
        "evaluation_hard_breach_rate": float((fail_step[0] | fail_step[1] | fail_step[2]).mean()),
        "funded_first_payout_conditional": float(first_payout[reached].mean()) if reached.any() else 0.0,
        "funded_hard_breach_conditional": float(f_breach[reached].mean()) if reached.any() else 0.0,
        "payout_rate_from_start": float(first_payout.mean()),
        "median_days_to_payout": float(np.median(payout_day[first_payout]) + 1) if first_payout.any() else np.nan,
        "expected_first_payout_usd": float(payout.mean()),
        "median_payout_conditional_usd": float(np.median(payout[first_payout])) if first_payout.any() else np.nan,
        "total_payout_cash_usd": float(total_cash.mean()),
        "payout_count_mean": float(payout_count.mean()),
        "realized_risk_pct_stage1": realized[0] * 100,
        "realized_risk_pct_stage2": realized[1] * 100,
        "realized_risk_pct_stage3": realized[2] * 100,
        "realized_risk_pct_funded": realized[3] * 100,
    }


def calibrate(trades: pd.DataFrame) -> pd.DataFrame:
    """Same frozen training-sample 1R calibration the prop engine uses."""
    dates = pd.bdate_range(trades["exit_date"].min(), trades["exit_date"].max())
    cut = max(1, min(len(dates) - 1, int(len(dates) * 0.60)))
    train_end = dates[cut - 1]
    for strategy, idx in trades.groupby("strategy").groups.items():
        train = trades.loc[idx]
        train = train[train["exit_date"] <= train_end]
        losses = train["native_pnl"]
        losing = losses[losses < 0]
        unit = abs(float(losing.mean())) if len(losing) else float(losses.abs().median())
        if not np.isfinite(unit) or unit <= 0:
            unit = float(losses.abs().mean()) if len(losses) else 1.0
        trades.loc[idx, "risk_unit"] = unit
        trades.loc[idx, "r_multiple"] = trades.loc[idx, "native_pnl"] / unit
        trades.loc[idx, "gross_r_multiple"] = trades.loc[idx, "gross_pnl"] / unit
        trades.loc[idx, "live_pnl"] = trades.loc[idx, "r_multiple"] * 100.0
    return trades


def main():
    trades, _ = engine.load_platform_trades("MT5")
    trades = calibrate(trades)
    dates, rmat, _, _, _ = engine.make_matrices(trades)
    cut = max(1, min(len(dates) - 1, int(len(dates) * 0.60)))
    val = dates[cut:]

    sleeves = sorted({s for _, _, _, book in SCENARIOS for s in book}
                     | set(EVAL_BOOK) | {s for book in PAIRS for s in book})
    floors = {s: min_lot_risk(trades, s) for s in sleeves}
    # Non-gold sleeves quoted in the report's floor prose. Kept explicit so the
    # sentence cannot drift from the table above it.
    cheap = [floors[s] for s in ("GotobiFix EURJPY", "GotobiFix USDJPY", "Open Drive",
                                 "Flash ORB", "Tokyo Coil", "Overnight Bias ORB")]
    print("min-lot 1R ($, 0.01 lot):", {k: round(v, 2) for k, v in floors.items()})

    eval_r = np.stack([rmat.loc[val, s].values for s in EVAL_BOOK], axis=1)
    eval_paths = sample_joint(eval_r, val, SEED)
    eval_floor_arr = np.array([floors[s] for s in EVAL_BOOK])

    sampled = {}
    for book in {tuple(b) for _, _, _, b in SCENARIOS}:
        book = list(book)
        sampled[tuple(book)] = (
            sample_joint(np.stack([rmat.loc[val, s].values for s in book], axis=1), val, SEED + 1),
            np.array([floors[s] for s in book]),
        )

    rows = []
    for label, ep, fp, fbook in SCENARIOS:
        funded_paths, funded_floor_arr = sampled[tuple(fbook)]
        res = simulate_stages(eval_paths, eval_floor_arr, funded_paths,
                              funded_floor_arr, ep, fp)
        rows.append({"scenario": label,
                     "eval_book": " + ".join(EVAL_BOOK),
                     "funded_book": " + ".join(fbook),
                     "eval_pct_per_sleeve": ep * 100,
                     "funded_pct_per_sleeve": fp * 100,
                     **res})
        print(label, {k: (round(v, 4) if isinstance(v, float) else v) for k, v in res.items()})

    df = pd.DataFrame(rows)

    # --- Payout cadence search -------------------------------------------
    import math as _math
    # The operator's constraint is time-to-cash, not only P(pass). Risk is
    # scaled with each stage's balance (pct x balance, floored at 0.01 lot),
    # so the same percentage gives a bigger dollar risk on every step. Sweep
    # the per-sleeve percentage and report the frontier in trading days and
    # approximate calendar months (252 trading days ~ 12 months).
    cad_pcts = [0.0015, 0.002, 0.0025, 0.003, 0.0035, 0.004, 0.005, 0.006, 0.007]
    cad_funded_pct = 0.0015
    # Label of the deployed book, kept in one place so the recommendation lookup
    # below cannot silently drift from the row it is supposed to select.
    REC_BOOK_LABEL = "Seven-sleeve diversified book"
    wide_book = [GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Flash ORB",
                 "Tokyo Coil", "Open Drive", "Overnight Bias ORB"]
    wide_paths = sample_joint(
        np.stack([rmat.loc[val, s].values for s in wide_book], axis=1), val, SEED + 91)
    wide_floors = np.array([floors[s] for s in wide_book])
    funded_paths, funded_floor_arr = sampled[tuple(FUNDED_NO_X9)]
    cadence = []
    for book_label, ev_paths, ev_floors in (
            (REC_BOOK_LABEL, wide_paths, wide_floors),
            ("Four-sleeve gold book", eval_paths, eval_floor_arr)):
        for pct in cad_pcts:
            res = simulate_stages(ev_paths, ev_floors, funded_paths,
                                  funded_floor_arr, pct, cad_funded_pct)
            days = res["median_days_to_payout"]
            cadence.append({
                "eval_book": book_label,
                "eval_pct_per_sleeve": pct * 100,
                "funded_pct_per_sleeve": cad_funded_pct * 100,
                "reach_funded": res["reach_funded_rate"],
                "eval_breach": res["evaluation_hard_breach_rate"],
                "payout": res["payout_rate_from_start"],
                "funded_breach": res["funded_hard_breach_conditional"],
                "median_days_to_payout": days,
                "median_months_to_payout": days / 21.7 if np.isfinite(days) else np.nan,
                "expected_first_payout_usd": res["expected_first_payout_usd"],
                "payout_count_mean": res["payout_count_mean"],
            })
    cad = pd.DataFrame(cadence)
    # The headline plan is pinned to the dial that is actually deployed, not to a
    # speed-first optimisation. An earlier version picked the shortest median payout
    # that held 75% payout / 25% breach, which selected 0.30%/sleeve while the live
    # book ran 0.15%; every README then quoted a plan nobody was trading. The sweep
    # above still prices every point of the frontier, so the trade-off stays visible.
    POLICY_EVAL_PCT = 0.15
    cand = cad[(cad["eval_book"] == REC_BOOK_LABEL)
               & np.isclose(cad["eval_pct_per_sleeve"], POLICY_EVAL_PCT)]
    if not len(cand):
        cand = cad[np.isclose(cad["eval_pct_per_sleeve"], POLICY_EVAL_PCT)]
    if not len(cand):
        raise SystemExit(f"policy dial {POLICY_EVAL_PCT}%/sleeve missing from the cadence sweep")
    rec = cand.iloc[0]
    rec_book = wide_book if rec["eval_book"].startswith("Seven") else EVAL_BOOK
    rec_pct = float(rec["eval_pct_per_sleeve"]) / 100.0
    fast2 = cad[cad["median_days_to_payout"] <= 43].sort_values("eval_breach")
    fast_note = (
        f"Reaching a two-month first payout (~43 trading days) needs "
        f"{fast2.iloc[0]['eval_pct_per_sleeve']:.2f}%/sleeve on the "
        f"{fast2.iloc[0]['eval_book'].lower()}: median "
        f"{fast2.iloc[0]['median_days_to_payout']:.0f} trading days, but evaluation breach "
        f"{fast2.iloc[0]['eval_breach']*100:.0f}% and only "
        f"{fast2.iloc[0]['payout']*100:.0f}% of paths ever pay. The price of the two-month"
        " cadence is paid in failure probability, not in the book."
        if len(fast2) else
        "No sweep point reaches a two-month median payout.")
    unit = {s: float(trades.loc[trades["strategy"] == s, "risk_unit"].iloc[0])
            for s in rmat.columns}
    schedule = []
    for stage_bal, stage_pct, stage_book in (
            (5000.0, rec_pct, rec_book),
            (10000.0, rec_pct, rec_book),
            (15000.0, rec_pct, rec_book),
            (20000.0, cad_funded_pct, FUNDED_APPROVED_BOOK)):
        per = max(stage_pct * stage_bal, 0.0)
        lots = {s: max(0.01, _math.floor(max(per, floors[s]) / unit[s] * 100.0 + 1e-9) / 100.0)
                for s in stage_book}
        if stage_book is FUNDED_APPROVED_BOOK:
            lots = dict(FUNDED_APPROVED_LOTS)
        risk = {s: lots[s] * unit[s] for s in stage_book}
        schedule.append({"stage_balance": stage_bal, "per_sleeve_usd": per,
                         "lots": ", ".join(f"{s} {lots[s]:.2f}" for s in stage_book),
                         "actual_risk_usd": round(float(sum(risk.values())), 2)})
    pd.DataFrame(cadence).to_csv(OUT / "cadence_plan.csv", index=False)
    print("cadence recommended", rec["eval_book"], rec["eval_pct_per_sleeve"],
          rec["payout"], rec["median_days_to_payout"])
    pair_rows = []
    for book in PAIRS:
        book = list(book)
        paths = sample_joint(np.stack([rmat.loc[val, s].values for s in book], axis=1), val, SEED + 31)
        fl = np.array([floors[s] for s in book])
        minlot = simulate_stages(paths, fl, paths, fl, 1e-5, 1e-5)
        eq = np.full(len(book), EQUAL_SPLIT_USD / len(book))
        equal = simulate_stages(paths, eq, paths, eq, 0.0, 0.0)
        bal = np.full(len(book), float(fl.max()))
        balanced = simulate_stages(paths, bal, paths, bal, 0.0, 0.0)
        pair_rows.append({
            "pair": " + ".join(book),
            "risk_0_01lot_sleeve_1": round(float(fl[0]), 2),
            "risk_0_01lot_sleeve_2": round(float(fl[1]), 2),
            "minlot_total_usd": round(float(fl.sum()), 2),
            "minlot_pct_of_5k": round(float(fl.sum()) / 5000.0 * 100, 2),
            "minlot_pct_of_20k": round(float(fl.sum()) / 20000.0 * 100, 3),
            "minlot_share_sleeve_1_pct": round(float(fl[0]) / float(fl.sum()) * 100, 1),
            "minlot_share_sleeve_2_pct": round(float(fl[1]) / float(fl.sum()) * 100, 1),
            "minlot_reach_funded": minlot["reach_funded_rate"],
            "minlot_eval_breach": minlot["evaluation_hard_breach_rate"],
            "minlot_payout": minlot["payout_rate_from_start"],
            "minlot_funded_breach": minlot["funded_hard_breach_conditional"],
            "minlot_days": minlot["median_days_to_payout"],
            "equal25_payout": equal["payout_rate_from_start"],
            "equal25_funded_breach": equal["funded_hard_breach_conditional"],
            "equal25_days": equal["median_days_to_payout"],
            "balanced_total_usd": round(float(bal.sum()), 2),
            "balanced_pct_of_5k": round(float(bal.sum()) / 5000.0 * 100, 2),
            "balanced_reach_funded": balanced["reach_funded_rate"],
            "balanced_payout": balanced["payout_rate_from_start"],
            "balanced_funded_breach": balanced["funded_hard_breach_conditional"],
            "balanced_days": balanced["median_days_to_payout"],
        })
        print("pair", " + ".join(book), pair_rows[-1]["minlot_total_usd"], round(pair_rows[-1]["minlot_payout"], 3))
    pd.DataFrame(pair_rows).to_csv(OUT / "pair_sizing.csv", index=False)

    # Whole-lot sizing to a target risk: the answer to "why pin them at 0.01 lot".
    import math as _math
    unit = {s: float(trades.loc[trades["strategy"] == s, "risk_unit"].iloc[0])
            for s in rmat.columns}
    book_rows = []
    for name, book in BOOKS.items():
        paths = sample_joint(np.stack([rmat.loc[val, s].values for s in book], axis=1),
                             val, SEED + 47 + len(book))
        for target in TARGETS:
            per = target / len(book)
            lots = {s: max(0.01, _math.floor(per / unit[s] * 100.0 + 1e-9) / 100.0) for s in book}
            risk = {s: lots[s] * unit[s] for s in book}
            fl = np.array([risk[s] for s in book])
            res = simulate_stages(paths, fl, paths, fl, 0.0, 0.0)
            book_rows.append({
                "book": name, "target_usd": target,
                "lots": ", ".join(f"{s} {lots[s]:.2f}" for s in book),
                "actual_risk_usd": round(float(fl.sum()), 2),
                "pct_of_5k": round(float(fl.sum()) / 5000.0 * 100, 2),
                "pct_of_20k": round(float(fl.sum()) / 20000.0 * 100, 2),
                "reach_funded": res["reach_funded_rate"],
                "eval_breach": res["evaluation_hard_breach_rate"],
                "payout": res["payout_rate_from_start"],
                "funded_breach": res["funded_hard_breach_conditional"],
                "days": res["median_days_to_payout"],
            })
            print("book", name, target, book_rows[-1]["actual_risk_usd"],
                  round(book_rows[-1]["payout"], 3))
    pd.DataFrame(book_rows).to_csv(OUT / "book_sizing.csv", index=False)

    def lots_for(target: float, book: list[str]) -> tuple[dict[str, float], float]:
        per = target / len(book)
        lots = {s: max(0.01, _math.floor(per / unit[s] * 100.0 + 1e-9) / 100.0) for s in book}
        return lots, float(sum(lots[s] * unit[s] for s in book))

    # The execution plan: the four-sleeve book sized to USD 50 through Steps
    # 1-3, then the funded switch to the no-gold book at USD 100. Both stages
    # are indexed from one joint matrix so the switch keeps same-day sleeve
    # correlation instead of multiplying two independent runs.
    plan_sleeves = list(dict.fromkeys(EVAL_BOOK + FUNDED_APPROVED_BOOK))
    plan_paths = sample_joint(
        np.stack([rmat.loc[val, s].values for s in plan_sleeves], axis=1), val, SEED + 73)
    column = {s: i for i, s in enumerate(plan_sleeves)}
    phase_lots, phase_risk = lots_for(50.0, EVAL_BOOK)
    funded_lots = dict(FUNDED_APPROVED_LOTS)
    funded_risk = float(sum(funded_lots[s] * unit[s] for s in FUNDED_APPROVED_BOOK))
    plan_res = simulate_stages(
        plan_paths[:, :, [column[s] for s in EVAL_BOOK]],
        np.array([phase_lots[s] * unit[s] for s in EVAL_BOOK]),
        plan_paths[:, :, [column[s] for s in FUNDED_APPROVED_BOOK]],
        np.array([funded_lots[s] * unit[s] for s in FUNDED_APPROVED_BOOK]),
        0.0, 0.0)
    plan = {
        "phase_book": " + ".join(EVAL_BOOK),
        "phase_target_usd": 50.0,
        "phase_lots": ", ".join(f"{s} {phase_lots[s]:.2f}" for s in EVAL_BOOK),
        "phase_risk_usd": round(phase_risk, 2),
        "funded_book": " + ".join(FUNDED_APPROVED_BOOK),
        "funded_target_usd": 100.0,
        "funded_lots": ", ".join(f"{s} {funded_lots[s]:.2f}" for s in FUNDED_APPROVED_BOOK),
        "funded_risk_usd": round(funded_risk, 2),
        **plan_res,
    }
    pd.DataFrame([plan]).to_csv(OUT / "plan_switch.csv", index=False)
    plan_row = (
        f"| {plan['phase_lots']} | ${plan['phase_risk_usd']:.2f} | {plan['funded_lots']} | "
        f"${plan['funded_risk_usd']:.2f} | "
        f"{plan['reach_funded_rate']*100:.1f}% | {plan['evaluation_hard_breach_rate']*100:.1f}% | "
        f"{plan['payout_rate_from_start']*100:.1f}% | {plan['funded_hard_breach_conditional']*100:.1f}% | "
        f"{plan['median_days_to_payout']:.0f} | ${plan['expected_first_payout_usd']:.0f} |"
    )
    print("plan switch", plan["reach_funded_rate"], plan["payout_rate_from_start"])

    # Gold X9 in the funded book. The funded sets hold fixed lots (FixedLots /
    # RiskMoney, about USD 30 per sleeve = 0.15% of USD 20,000), so the funded
    # branch is priced in fixed dollars from whole 0.01 lots instead of a
    # percentage of a moving balance. Same seeds and evaluation branch as the
    # deployed rows (eval seven-sleeve seed+91, funded seed+1).
    funded_per = 0.0015 * 20000.0
    unit_by_sleeve = {s: float(trades.loc[trades["strategy"] == s, "risk_unit"].iloc[0])
                      for s in rmat.columns}
    gold_candidates = [
        ("no-gold 4 (previous book)", FUNDED_NO_X9, None),
        ("no-gold 3 (OBR+Gotobi+Tokyo)", ["Overnight Bias ORB", "GotobiFix EURJPY", "Tokyo Coil"], None),
        ("gold + Flash + Gotobi + Tokyo", [GOLD_X9, "Flash ORB", "GotobiFix EURJPY", "Tokyo Coil"], None),
        ("gold 0.01 + Flash + Gotobi + Tokyo", [GOLD_X9, "Flash ORB", "GotobiFix EURJPY", "Tokyo Coil"], 0.01),
        ("gold + OBR + Gotobi + Tokyo", [GOLD_X9, "Overnight Bias ORB", "GotobiFix EURJPY", "Tokyo Coil"], None),
        ("gold 0.01 + OBR + Gotobi + Tokyo", [GOLD_X9, "Overnight Bias ORB", "GotobiFix EURJPY", "Tokyo Coil"], 0.01),
        ("gold 0.02 + OBR + Gotobi + Tokyo", [GOLD_X9, "Overnight Bias ORB", "GotobiFix EURJPY", "Tokyo Coil"], 0.02),
    ]
    funded_gold_rows = []
    for label, book, gold_lot in gold_candidates:
        lots = {s: max(0.01, _math.floor(max(funded_per, floors[s]) / unit_by_sleeve[s] * 100.0 + 1e-9) / 100.0)
                for s in book}
        if gold_lot is not None:
            lots[GOLD_X9] = gold_lot
        risk = {s: lots[s] * unit_by_sleeve[s] for s in book}
        r = np.stack([rmat.loc[val, s].values for s in book], axis=1)
        res = simulate_stages(wide_paths, wide_floors, sample_joint(r, val, SEED + 1),
                              np.array([risk[s] for s in book]), 0.0015, 0.0)
        funded_gold_rows.append({
            "book": label,
            "lots": ", ".join(f"{s} {lots[s]:.2f}" for s in book),
            "risk_usd": round(float(sum(risk.values())), 2),
            "gold_risk_usd": round(float(risk.get(GOLD_X9, 0.0)), 2),
            "payout": round(res["payout_rate_from_start"], 4),
            "funded_breach": round(res["funded_hard_breach_conditional"], 5),
            "funded_payout_conditional": round(res["funded_first_payout_conditional"], 4),
            "median_days": round(res["median_days_to_payout"], 1),
            "expected_first_payout_usd": round(res["expected_first_payout_usd"], 2),
        })
        print("funded gold", label, funded_gold_rows[-1]["risk_usd"],
              round(res["payout_rate_from_start"], 3),
              round(res["funded_hard_breach_conditional"], 4))
    pd.DataFrame(funded_gold_rows).to_csv(OUT / "funded_gold_books.csv", index=False, lineterminator="\n")
    funded_gold_lines = [
        "## Gold X9 in the funded book (fixed dollars, approved lots)",
        "",
        "The funded sets place fixed lots (`FixedLots` / `RiskMoney`, about USD 30 per",
        "sleeve = 0.15% of USD 20,000), so this table prices the funded branch in fixed",
        "dollars from whole 0.01 lots instead of a percentage of a moving balance. Same",
        "seed, blocks and evaluation branch (seven-sleeve, 0.15%/sleeve, seed+91) as the",
        "deployed row above; funded paths seed+1. Data: `funded_gold_books.csv`.",
        "",
        "| Funded book | Lots | Book 1R | First payout | Funded breach | Median days | Expected first payout |",
        "|---|---|---:|---:|---:|---:|---:|",
    ]
    for row in funded_gold_rows:
        funded_gold_lines.append(
            f"| {row['book']} | {row['lots']} | ${row['risk_usd']:.2f} | "
            f"{row['payout']*100:.1f}% | {row['funded_breach']*100:.2f}% | "
            f"{row['median_days']:.0f} | ${row['expected_first_payout_usd']:.0f} |")
    funded_gold_lines += [
        "",
        "Reading: at the deployed fixed-dollar funded sizing, Gold X9 earns its place.",
        "Gold at 0.01-0.02 lot with OBR + GotobiFix EURJPY + Tokyo Coil beats the previous",
        "no-gold book on payout, funded breach and time to payout, and the same book without",
        "gold loses most of the breach gain. Gold at 0.03 lot (what 0.15% of USD 20,000",
        "buys) keeps the payout and speed but raises the funded breach several-fold and",
        "roughly doubles the worst closed day — see the live decision note for the ladder",
        "floating-loss and daily-pause read.",
        "",
        "**Deployed funded book (owner decision 2026-12-20):** Gold X9 (Low) 0.02 +",
        "Overnight Bias ORB 0.49 + GotobiFix EURJPY 0.28 + Tokyo Coil 0.17 — book 1R",
        "USD 107.25, first payout 97.0%, funded breach 0.14%, median 103 days, expected",
        "first payout USD 265, worst closed day -USD 259 (43% of the USD 600 daily pause).",
        "",
    ]

    OUT.mkdir(parents=True, exist_ok=True)
    df.to_csv(OUT / "stage_sizing.csv", index=False)

    lines = [
        "# The5ers $20k Bootcamp — stage sizing with real lot floors",
        "",
        "The main prop engine sizes a book in continuous dollars. Real EAs size in",
        "whole lots, and 0.01 lot is the smallest position the broker allows, so each",
        "sleeve has a dollar risk floor. On a $5k step the floor, not the percentage,",
        "decides the risk. This report models `risk_i = max(pct x balance, 0.01-lot 1R_i)`",
        "per sleeve, with the evaluation book through Steps 1-3 and the funded book",
        "after funding (the real switch, not a product of two independent runs). A payout",
        "requires at least USD 300 gross (USD 150 net at the 50% split).",
        "",
        "## 0.01-lot 1R per sleeve (mean losing trade at 0.01 lot, from the export)",
        "",
        "| Sleeve | Instrument | 1R at 0.01 lot |",
        "|---|---|---:|",
    ]
    for sleeve in EVAL_BOOK + ["Flash ORB", "Tokyo Coil", "Overnight Bias ORB"]:
        lines.append(f"| {sleeve} | {INSTRUMENTS.get(sleeve, '')} | ${floors[sleeve]:.2f} |")
    lines += [
        "",
        f"Gold X9 is the binding floor: 0.01 lot is already ${floors[GOLD_X9]:.2f} of mean risk, "
        f"which is {floors[GOLD_X9] / 5000.0 * 100:.2f}% of a $5k step by itself. The FX and index "
        f"sleeves cost ${min(cheap):.2f}-${max(cheap):.2f} at the same minimum, so they cannot be "
        "scaled down to match a percentage either: the book is gold-heavy at minimum size.",
        "",
        "## Scenarios",
        "",
        "| Scenario | Stage 1 risk | Step 2 | Step 3 | Funded | Reach funded | Eval breach | First payout | Funded breach | Median payout days | Expected first payout |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for _, r in df.iterrows():
        lines.append(
            f"| {r['scenario']} | {r['realized_risk_pct_stage1']:.2f}% | "
            f"{r['realized_risk_pct_stage2']:.2f}% | {r['realized_risk_pct_stage3']:.2f}% | "
            f"{r['realized_risk_pct_funded']:.2f}% | {r['reach_funded_rate']*100:.1f}% | "
            f"{r['evaluation_hard_breach_rate']*100:.1f}% | "
            f"{r['payout_rate_from_start']*100:.1f}% | "
            f"{r['funded_hard_breach_conditional']*100:.1f}% | "
            f"{r['median_days_to_payout']:.0f} | ${r['expected_first_payout_usd']:.0f} |")
    lines += [
        "",
        "Realized risk is the average of (sum of sleeve dollar risk / start-of-day balance)",
        "over that stage's trading days, so it shows the minimum-lot distortion directly.",
        "\"Reach funded\" is the probability of passing all three steps; \"first payout\" includes",
        "the funded stage; \"funded breach\" is conditional on reaching the funded account.",
        "",
        "## Two-sleeve pairs",
        "",
        "Pairs are the only books where the minimum-lot split is visible: the cheap sleeve",
        "cannot be scaled down to match the expensive one, so the split is not 50/50.",
        "",
        "| Pair | 0.01-lot risk (sleeve 1 / 2) | Total | % of $5k step | Split (1 / 2) | Reach funded | Eval breach | Payout | Funded breach | Balanced risk | Balanced payout | Balanced breach |",
        "|---|---|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for r in pair_rows:
        lines.append(
            f"| {r['pair']} | ${r['risk_0_01lot_sleeve_1']:.2f} / ${r['risk_0_01lot_sleeve_2']:.2f} | "
            f"${r['minlot_total_usd']:.2f} | {r['minlot_pct_of_5k']:.2f}% | "
            f"{r['minlot_share_sleeve_1_pct']:.0f}% / {r['minlot_share_sleeve_2_pct']:.0f}% | "
            f"{r['minlot_reach_funded']*100:.1f}% | {r['minlot_eval_breach']*100:.1f}% | "
            f"{r['minlot_payout']*100:.1f}% | {r['minlot_funded_breach']*100:.1f}% | "
            f"${r['balanced_total_usd']:.2f} | {r['balanced_payout']*100:.1f}% | "
            f"{r['balanced_funded_breach']*100:.1f}% |")
    lines += [
        "",
        "\"Balanced\" sizes both sleeves to the larger one's 0.01-lot risk (a placeable",
        "whole-lot size for the cheap sleeve), so the book is no longer gold-dominated but",
        "the total risk roughly doubles. The minimum-lot column is the gold-dominated",
        "reality; the USD 25 equal-split model (12.50 per sleeve) is not placeable on Gold",
        "X9 or Gold ORB (RBE), which need more than that for one 0.01 lot.",
        "",
        "## Reading it",
        "",
        "- Scenarios B-E all start from the same stage-1 floor, so stage 1 is nearly",
        "  identical; the percentage only starts to bite on Steps 2-3 and funded.",
        "- Scaling the funded book with the balance is what breaks it: at 0.125%/sleeve",
        "  the funded book with Gold X9 breaches the 4% floor in more than half of paths.",
        "- The fix in the percentage sweep was to drop Gold X9 from the funded book",
        "  (F-G): at 0.125-0.25%/sleeve of a moving balance the gold book scales into",
        "  breach. At the deployed fixed-dollar funded lots the opposite holds - see",
        "  the funded-book section above.",
        "",
        "## Books sized to a target risk, in whole 0.01 lots",
        "",
        "0.01 lot is not a strategy choice, it is the broker floor. This table sizes each",
        "book to a target risk instead, rounds down to 0.01 lots, and never goes below the",
        "floor, so gold still overshoots its share.",
        "",
        "| Book | Target | Lots | Actual risk | % of $5k | % of $20k | Reach funded | Eval breach | Payout | Funded breach | Median days |",
        "|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for r in book_rows:
        lines.append(
            f"| {r['book']} | ${r['target_usd']:.0f} | {r['lots']} | ${r['actual_risk_usd']:.2f} | "
            f"{r['pct_of_5k']:.2f}% | {r['pct_of_20k']:.2f}% | {r['reach_funded']*100:.1f}% | "
            f"{r['eval_breach']*100:.1f}% | {r['payout']*100:.1f}% | {r['funded_breach']*100:.1f}% | "
            f"{r['days']:.0f} |")
    lines += [
        "",
        "Reading: the cheap books only work once they are sized up, and their limit is",
        "time, not risk. At USD 25 total the cheap pairs pass Step 1 in 96-99% of paths but",
        "cannot finish three steps inside 252 days; at USD 50 they complete. Gold still",
        "cannot be sized below 0.01 lot, so any gold book overshoots its target share.",
        "",
        "## Flat-risk comparison: fixed USD 50, then the funded switch",
        "",
        "For reference this places the four-sleeve gold book at a flat USD 50 target",
        "through Steps 1-3, then switches to the approved funded book (Gold X9 (Low) 0.02",
        "+ Overnight Bias ORB 0.49 + GotobiFix EURJPY 0.28 + Tokyo Coil 0.17, fixed lots).",
        "Both stages share one path matrix, so the switch is simulated, not multiplied.",
        "It is the comparison case, not the deployment: holding the dollar risk flat while",
        "each step target doubles is what stretches the evaluation to hundreds of days. The",
        "deployed plan is the stage-scaled seven-sleeve schedule below."
        "",
        "| Phase lots (USD 50) | Phase risk | Funded lots (USD 100) | Funded risk | Reach funded | Eval breach | First payout | Funded breach | Median payout days | Expected first payout |",
        "|---|---:|---|---:|---:|---:|---:|---:|---:|---:|",
        plan_row,
        "",
        "Conditional first payout after funding is "
        f"{plan['funded_first_payout_conditional']*100:.1f}%; median payout on successful paths is "
        f"$" f"{plan['median_payout_conditional_usd']:.0f}.",
        "",
        "",
    ]
    lines += funded_gold_lines
    lines += [
        "## Payout cadence: time is the price of safety",
        "",
        "The evaluation is three 6% steps. With percentage sizing the dollar risk grows",
        "with every stage balance, so Step 2 carries twice Step 1 and the funded account",
        "four times, instead of one fixed ladder held for months. The table sweeps the",
        "per-sleeve percentage and reports first-payout probability, breaches and median",
        "time to cash (252 trading days ~ 12 months).",
        "",
    ]
    lines += [
        "| Eval book | Eval %/sleeve | Reach funded | Eval breach | First payout | Funded breach | Median payout days | ~Months | Expected first payout |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for _, r in cad.sort_values(["eval_book", "eval_pct_per_sleeve"]).iterrows():
        lines.append(
            f"| {r['eval_book']} | {r['eval_pct_per_sleeve']:.2f}% | {r['reach_funded']*100:.1f}% | "
            f"{r['eval_breach']*100:.1f}% | {r['payout']*100:.1f}% | {r['funded_breach']*100:.1f}% | "
            f"{r['median_days_to_payout']:.0f} | {r['median_months_to_payout']:.1f} | "
            f"${r['expected_first_payout_usd']:.0f} |")
    lines += [
        "",
        f"**Recommended plan:** {rec['eval_book']} at {rec['eval_pct_per_sleeve']:.2f}%/sleeve",
        f"through Steps 1-3, then the funded book at {cad_funded_pct*100:.2f}%/sleeve"
        " (the sweep's funded branch is the previous no-gold book; the approved funded book",
        " is priced in the funded-book section above).",
        f"Reach funded {rec['reach_funded']*100:.1f}%, evaluation breach {rec['eval_breach']*100:.1f}%,",
        f"first payout {rec['payout']*100:.1f}% of all paths, funded breach {rec['funded_breach']*100:.1f}%,",
        f"median {rec['median_days_to_payout']:.0f} trading days (~{rec['median_months_to_payout']:.1f} months) to cash.",
        "",
        "Risk per sleeve by stage (whole 0.01 lots, floored at the broker minimum):",
        "",
        "| Stage balance | Target per sleeve | Lots placed | Actual book risk |",
        "|---:|---:|---|---:|",
    ]
    for s in schedule:
        lines.append(f"| ${s['stage_balance']:,.0f} | ${s['per_sleeve_usd']:.2f} | {s['lots']} | ${s['actual_risk_usd']:.2f} |")
    lines += [
        "",
        "The stage rule is mechanical: set each EA to the stage row above and change it",
        "when the account steps up, instead of pinning one dollar risk for the whole",
        "evaluation. Gold is still floored by 0.01 lot at every balance, so its realized",
        "risk sits under the percentage target; the non-gold sleeves bind from Step 2 on.",
        "",
        fast_note,
        "",
        "## How to place the stage schedule",
        "",
        "Only Open Drive (`RiskPercent`) and Tokyo Coil (`RiskPct`) size off the balance",
        "directly; the rest take fixed cash (`RiskMoney`) or fixed lots, so the stage scaling",
        "is applied by hand: at the start of a step set each sleeve to that step's row and",
        "leave the inputs untouched until the step closes.",
        "",
        "| EA (file) | Input to set | What to enter |",
        "|---|---|---|",
        "| Gold X9 (`1. X9/Gold_X9_v6_3.mq5`) | `Lotsizing_Method` / `Manual_Lotsize` | `Manual_Lotsize` at the lots in the stage table |",
        "| GotobiFix (`5. GotobiFix/GotobiFix.mq5`) | `Lots` per pair | the lots in the stage table |",
        "| Flash ORB, Overnight Bias ORB, Tokyo Coil, Open Drive | `RiskMoney` with fixed-size switches off | the target per sleeve for that stage |",
        "",
        "Gold X9's shipped `Tiered_Lotsizing` is not used: its per-trade budget at $5k is",
        "about $1.50 per strategy, below the 0.01-lot floor, so the EA min-lots anyway and",
        "manual lots make the schedule explicit. The only input change during the",
        "evaluation is the step-up between stages. At the switch to the funded book the",
        "deployed book is Gold X9 (Low) 0.02 + Overnight Bias ORB 0.49 + GotobiFix EURJPY",
        "0.28 + Tokyo Coil 0.17 (Flash ORB out) - owner decision 2026-12-20, see the",
        "funded-book section above.",
        "",
        "After funding the payout cycle is every 10 trading days with a $300 gross minimum.",
        f"With this plan the median path banks {rec['payout_count_mean']:.1f} payouts over the",
        "252-day horizon, a withdrawal roughly every two to three weeks, which is the",
        "cadence that matters once the account is funded.",
        "",
        "",
        "Model limits: closed-PnL only (no floating-loss breaches), no spread/slippage",
        "beyond the export, no evaluation fees, funded scale-up ladder not modeled.",
        "1R is a realized-loss proxy, not the initial stop.",
    ]
    with open(OUT / "stage_sizing.md", "w", encoding="utf-8", newline="\n") as fh:
        fh.write(chr(10).join(lines) + chr(10))
    print("wrote", OUT / "stage_sizing.csv")


if __name__ == "__main__":
    main()
