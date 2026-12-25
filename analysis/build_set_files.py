"""Build plug-and-play MT5 ``.set`` files per prop firm and per stage.

The research pipeline decides which sleeves form each stage's book and what
dollar risk the book carries. This script turns those decisions into MT5 preset
files, so a stage is loaded by attaching the EA to its chart and loading one
file. Sizing is written in whole lots, because the minimum-lot analysis showed
that percent/cash inputs do not survive the 0.01-lot floor.

Output (default: ``<repo>/set-files``; pass a directory as the first argument to
write elsewhere)::

    <firm>/<stage>/NN. <EA>.set
    <firm>/<stage>/manifest.csv
    <firm>/README.md
    README.md

Tradeify is futures/NT8 and has no ``.set`` files; its folder documents the
contract settings instead.
"""
from __future__ import annotations

import csv
import json
import math
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import analyze_the5ers_sizing as T5  # noqa: E402
import build_live_and_prop_reports as engine  # noqa: E402

DEFAULT_OUT = Path(__file__).resolve().parent.parent / "set-files"

# The exports behind the sizing were produced with the EAs' news guard inert (NewsGuardIsTester()
# returns true in the tester, which has no calendar feed). Every prop firm here, however, bans
# opening AND closing around high-impact releases, so the generated sets now pin the guard ON:
# 5 minutes before to 5 minutes after a red-folder release, position changes paused inside the
# window, no pre-news flatten (a position opened early may be held through the window), and
# pendings cancelled so nothing can fill inside the window. This is a deliberate live-vs-backtest
# divergence: the backtest never saw a blackout. Requires the terminal to allow WebRequest to
# https://nfs.faireconomy.media/.
NEWS_ON = {
    "News_Impact": "1",                # NEWS_RED_ONLY
    "News_Window": "10",               # 5 min before + 5 min after
    "News_Block_Modification": "true",
    "News_Flatten_Before": "false",
    "News_Cancel_Pending": "true",
}
INPUT_RE = re.compile(r"^\s*(?:input|sinput)\s+[\w:]+\s+(\w+)\s*(?:=|;)", re.M)

# stage -> (book, target risk per book trade in USD)
GOLD_X9 = T5.GOLD_X9
X9_FREQUENCY = {"Extremely low": 0, "Low": 1, "Moderate": 2, "High": 3, "Very high": 4}

# The5ers sizes each stage off that stage's starting balance: 0.15% per sleeve in the three
# evaluation steps and once funded. A step must earn 6% inside a static 5% floor, so the risk has
# to climb with the balance the step is actually traded on.
#
# 0.15% is the owner's chosen point on the seven-sleeve cadence frontier
# (reports/prop-firms/The5ers-20K-Bootcamp/reports/cadence_plan.csv): 97.0% reach funded, 3.0%
# evaluation breach, 96.1% payout, median 109 trading days. 0.30% was 76.4 / 23.6 / 75.9 / 68.
T5_BOOK = [GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Flash ORB", "Tokyo Coil",
           "Open Drive", "Overnight Bias ORB"]
# Owner decision 2026-12-20 (reports/prop-firms/The5ers-20K-Bootcamp/live/
# 2026-12-20-gold-x9-funded-decision.md): funded book keeps Gold X9 (Low) at 0.02 lot
# (0.10% of USD 20,000, below the 0.15% dial because The5ers has no per-symbol
# floating-loss cap for the 15-leg ladder), drops Flash ORB, and keeps the other three
# sleeves at the 0.15% lots. The lots live in analyze_the5ers_sizing.FUNDED_APPROVED_LOTS.
T5_FUNDED_BOOK = T5.FUNDED_APPROVED_BOOK
T5_FUNDED_LOTS = T5.FUNDED_APPROVED_LOTS
T5_EVAL_PCT = 0.15
T5_FUNDED_PCT = 0.15

THE5ERS = {
    "Phase-1": (T5_BOOK, 5000.0 * T5_EVAL_PCT / 100.0 * len(T5_BOOK),
                f"USD 5,000 step balance at {T5_EVAL_PCT:.2f}% per sleeve, "
                f"USD {5000.0 * T5_EVAL_PCT / 100.0:.2f} per sleeve"),
    "Phase-2": (T5_BOOK, 10000.0 * T5_EVAL_PCT / 100.0 * len(T5_BOOK),
                f"USD 10,000 step balance at {T5_EVAL_PCT:.2f}% per sleeve, "
                f"USD {10000.0 * T5_EVAL_PCT / 100.0:.2f} per sleeve"),
    "Phase-3": (T5_BOOK, 15000.0 * T5_EVAL_PCT / 100.0 * len(T5_BOOK),
                f"USD 15,000 step balance at {T5_EVAL_PCT:.2f}% per sleeve, "
                f"USD {15000.0 * T5_EVAL_PCT / 100.0:.2f} per sleeve"),
    "Funded": (T5_FUNDED_BOOK, 20000.0 * T5_FUNDED_PCT / 100.0 * len(T5_FUNDED_BOOK),
               f"USD 20,000 funded balance at {T5_FUNDED_PCT:.2f}% per sleeve, "
               f"USD {20000.0 * T5_FUNDED_PCT / 100.0:.2f} per sleeve "
               f"(Gold X9 (Low) pinned at 0.02 lot = USD 19.80)",
               dict(T5_FUNDED_LOTS)),
}

# ea label -> (source folder, file stem, symbol hint)
SOURCE = {
    "Gold X9": ("1. X9", "Gold_X9"),  # family fallback; presets map through _source()
    "Gold ORB (RBE)": ("2. RBE", "RangeBreakout"),
    "Tokyo Coil": ("3. TokyoCoil", "TokyoCoil"),
    "Vault Break": ("4. Index Book/1. VaultBreak", "VaultBreak"),
    "Overnight Bias ORB": ("4. Index Book/2. OvernightBiasRangeBreakout", "OvernightBiasRangeBreakout"),
    "Open Drive": ("4. Index Book/3. OpenDrive", "OpenDrive"),
    "NQ Precision": ("4. Index Book/4. NQPrecisionBot", "NQ Precision Bot"),
    "Opening-Shock": ("4. Index Book/5. OpeningShockContinuation", "OpeningShock"),
    "Sigma ORB": ("4. Index Book/6. SigmaBreakout", "SigmaBreakout"),
    "Flash ORB": ("4. Index Book/7. FlashTriggerORB", "FlashTriggerORB"),
    "Noise Band Momentum": ("4. Index Book/8. NoiseBandMomentum", "NoiseBandMomentum"),
    "Noise Band Momentum DE40": ("4. Index Book/8. NoiseBandMomentum", "NoiseBandMomentum"),
    "FVG Duo": ("4. Index Book/9. FVG_Duo", "FVG_Duo"),
    "GotobiFix EURJPY": ("5. GotobiFix", "GotobiFix"),
    "GotobiFix USDJPY": ("5. GotobiFix", "GotobiFix"),
    "GotobiFix GBPJPY": ("5. GotobiFix", "GotobiFix"),
}

EA_TITLE = {
    "Gold X9": "Gold X9",
    "Gold ORB (RBE)": "Gold ORB RBE",
    "Tokyo Coil": "Tokyo Coil",
    "Vault Break": "Vault Break",
    "Overnight Bias ORB": "Overnight Bias ORB",
    "Open Drive": "Open Drive",
    "NQ Precision": "NQ Precision",
    "Opening-Shock": "Opening Shock",
    "Sigma ORB": "Sigma ORB",
    "Flash ORB": "Flash ORB",
    "Noise Band Momentum": "Noise Band Momentum",
    "Noise Band Momentum DE40": "Noise Band Momentum DE40",
    "FVG Duo": "FVG Duo",
    "GotobiFix EURJPY": "GotobiFix EURJPY",
    "GotobiFix USDJPY": "GotobiFix USDJPY",
    "GotobiFix GBPJPY": "GotobiFix GBPJPY",
}


def source_for(ea):
    if ea.startswith("Gold X9"):
        return SOURCE["Gold X9"]
    return SOURCE[ea]


def title_for(ea):
    if ea.startswith("Gold X9"):
        return ea.replace(" (", " ").replace(")", "")
    return EA_TITLE[ea]


def declared_inputs(ea):
    """Input names the EA source actually declares, read from the mirrored repo tree."""
    folder, _ = source_for(ea)
    base = Path(__file__).resolve().parent.parent / "strategies" / "mt5" / folder
    names = set()
    for path in list(base.glob("*.mq5")) + list(base.glob("*.mqh")):
        names.update(INPUT_RE.findall(path.read_text(encoding="utf-8", errors="replace")))
    return names


def news_guard(ea):
    declared = declared_inputs(ea)
    return {k: v for k, v in NEWS_ON.items() if k in declared}


def rows(ea, lots, risk_usd, magic, comment):
    """Return the input rows a given EA needs to reproduce the sized book."""
    common = {"EnableTrading": "true"}
    if ea.startswith("Gold X9"):
        label = ea.replace("Gold X9 (", "").rstrip(")") if "(" in ea else "Very high"
        return {
            "TradeFrequency": str(X9_FREQUENCY.get(label, 4)),
            "Lotsizing_Method": "0",          # Manual_Lotsize = fixed lots
            "FixedLots": f"{lots:.2f}",
            "SepLotSize": "false",            # one fixed lot for every strategy
            "RiskScaling": "1.0",
            "TieredLot": "30.0",
            "InpFixedBalance": "0.0",
            "InpMagic": str(magic),
            "TradeComment": comment,
            **news_guard(ea),
        }
    if ea == "Gold ORB (RBE)":
        return {"Risk_Money": f"{risk_usd:.2f}", "Magic": str(magic), **news_guard(ea)}
    if ea == "Tokyo Coil":
        return {"EnableC1": "true", "RiskPct": "0.0", "RiskMoney": f"{risk_usd:.2f}",
                "MagicC1": str(magic), **news_guard(ea)}
    if ea in ("Vault Break", "Overnight Bias ORB", "NQ Precision", "Sigma ORB",
              "Flash ORB", "Opening-Shock", "Open Drive"):
        out = {**common, "UseFixedSize": "true", "FixedLots": f"{lots:.2f}",
               "RiskMoney": f"{risk_usd:.2f}", **news_guard(ea)}
        if ea == "Open Drive":
            out = {**common, "UseFixedLots": "true", "FixedLots": f"{lots:.2f}",
                   "RiskPercent": "0.0", "RiskMoney": "0.0", "DailyLossLimitPct": "0.0",
                   "MagicNumber": str(magic), **news_guard(ea)}
        if ea == "Opening-Shock":
            out["EnforceFixedSizeRiskCap"] = "false"
        return out
    if ea in ("Noise Band Momentum", "Noise Band Momentum DE40"):
        return {"InpModel": "0" if ea == "Noise Band Momentum" else "1",
                "InpRiskPercent": "0.0", "InpAllowMinLotOverride": "true",
                "InpMagic": str(magic), **news_guard(ea)}
    if ea == "FVG Duo":
        return {"InpSizingMode": "0", "InpFixedLots": f"{lots:.2f}",
                "InpCashRisk": f"{risk_usd:.2f}", "InpMagic": str(magic), **news_guard(ea)}
    if ea.startswith("GotobiFix"):
        # Magic and JournalFile are per-chart: both sleeves share one chart dialog input
        # otherwise, so they collide on magic 26111701 and on one shared CSV (error 5004).
        out = {**common, "Lots": f"{lots:.2f}", "DisasterStopPips": "0.0",
               "MaxFloatingLossMoney": "0.0", "MaxEntrySpreadPips": "0.0",
               "Magic": str(magic), **news_guard(ea)}
        if "JournalFile" in declared_inputs(ea):
            out["JournalFile"] = f"gotobifix_{ea.split()[-1].lower()}"
        return out
    raise KeyError(f"No set-file mapping for {ea}")


def write_set(path, header, payload):
    body = [f"; {line}" for line in header] + [""]
    body += [f"{k}={v}" for k, v in payload.items()]
    path.write_text("\n".join(body) + "\n", encoding="utf-8", newline="\n")


SPEC_DIR = Path(__file__).resolve().parent.parent / "reports" / "prop-firms"


def firm_specs(firm):
    """Deployed broker specs for the firm (``reports/prop-firms/<firm>/reports/symbol_specs.json``).

    The ledger's ``risk_unit`` is USD per lot on the ledger instrument's contract. A broker that
    serves the same symbol at another contract (US100 contract 20 vs ledger USTEC contract 1) moves
    20x the cash per point for the same lot, so the multiplier is read from the captured spec and
    never typed by hand. 2026-12-21: a hand-assumed 1x put 0.09 US100 lots on a USD 5,000 account
    and lost USD 253.98 in one trade, breach.
    """
    path = SPEC_DIR / firm / "reports" / "symbol_specs.json"
    if not path.exists():
        raise SystemExit(f"{firm}: missing {path} - capture the live symbol spec before sizing")
    return json.loads(path.read_text(encoding="utf-8"))


def spec_scale(spec, firm, symbol):
    if symbol not in spec:
        raise SystemExit(f"{firm}: no symbol spec for {symbol!r} - add it to symbol_specs.json")
    s = spec[symbol]
    base = float(s.get("ledger_contract") or 0.0)
    deployed = float(s.get("contract") or 0.0)
    if base <= 0 or deployed <= 0:
        raise SystemExit(f"{firm}/{symbol}: bad contract in symbol_specs.json (contract={deployed}, ledger_contract={base})")
    return deployed / base


def risk_ceiling(firm):
    """The hard per-day loss limit from account_rules.json (USD), the ceiling one trade may not cross."""
    path = SPEC_DIR / firm / "reports" / "account_rules.json"
    if not path.exists():
        return None
    rules = json.loads(path.read_text(encoding="utf-8"))
    for key in ("daily_loss_usd", "funded_daily_pause_usd", "evaluation_daily_loss_limit_usd",
                "funded_daily_loss_limit_usd"):
        if rules.get(key):
            return float(rules[key])
    return None


def worst_loss_per_lot(trades, strategy):
    """Worst measured losing trade for the strategy, USD per 1.0 lot (ledger contract)."""
    t = trades[trades["strategy"] == strategy]
    per_lot = t["native_pnl"] / t["quantity"].abs()
    return float(per_lot.min())


def check_sleeve_risk(firm, stage, lots, unit_scale, trades):
    """Refuse to write a set whose worst measured trades at the deployed size can breach the daily limit.

    The check is on the ledger's own worst losing trade per sleeve, scaled to the deployed contract;
    a book whose sleeves' worst days sum past the daily loss limit is an over-sized book whatever
    the sizing path thought. 2026-12-21: the 0.09-lot FTM book summed to USD 400+ against a USD 200
    daily limit and lost USD 253.98 in one trade before anyone saw it.
    """
    ceiling = risk_ceiling(firm)
    if ceiling is None:
        return
    worst_usd = {}
    for ea, lots_i in lots.items():
        worst_usd[ea] = -worst_loss_per_lot(trades, ea) * float(unit_scale.get(ea, 1.0)) * lots_i
    over = {ea: v for ea, v in worst_usd.items() if v > ceiling}
    if over:
        raise SystemExit(
            f"{firm} {stage}: single sleeve worst measured trade over the USD {ceiling:.0f} daily limit: "
            + ", ".join(f"{ea} USD {v:.2f} at {lots[ea]:.2f} lots" for ea, v in over.items()))
    book = sum(worst_usd.values())
    if book > ceiling:
        raise SystemExit(
            f"{firm} {stage}: worst measured trade per sleeve sums to USD {book:.2f}, over the "
            f"USD {ceiling:.0f} daily limit (" + ", ".join(f"{ea} {v:.2f}" for ea, v in worst_usd.items()) + ")")


def unit_for(trades, strategy, unit_scale=None):
    """1R per lot, corrected for the deployed symbol's contract size (see ``spec_scale``)."""
    unit = float(trades.loc[trades["strategy"] == strategy, "risk_unit"].iloc[0])
    return unit * float((unit_scale or {}).get(strategy, 1.0))


def alloc(trades, book, target, unit_scale=None):
    unit = {s: unit_for(trades, s, unit_scale) for s in book}
    per = target / len(book)
    lots = {s: max(0.01, math.floor(per / unit[s] * 100.0 + 1e-9) / 100.0) for s in book}
    return lots, {s: lots[s] * unit[s] for s in book}


def stage_alloc(trades, spec, unit_scale=None):
    """alloc() plus the optional explicit lots in spec[3] (fixed lots for a stage)."""
    lots, risk = alloc(trades, spec[0], spec[1], unit_scale)
    if len(spec) > 3 and spec[3]:
        unit = {s: unit_for(trades, s, unit_scale) for s in spec[3]}
        for s, l in spec[3].items():
            lots[s] = l
            risk[s] = l * unit[s]
    return lots, risk

def symbol_for(trades, strategy):
    t = trades[trades["strategy"] == strategy]
    if not len(t):
        return ""
    symbols = t["instrument"].dropna().astype(str)
    return symbols.mode().iloc[0] if len(symbols) else ""


def build_firm(out, firm, stages, trades, base_magic, firm_title, notes, symbol_map=None,
               unit_scale=None):
    sym_label = symbol_map or {}
    broker = firm_specs(firm)
    # The multiplier comes from the captured broker spec, per strategy's deployed symbol.
    unit_scale = {ea: spec_scale(broker, firm, sym_label.get(ea) or symbol_for(trades, ea))
                  for spec in stages.values() for ea in spec[0]}
    phase_rows = []
    for phase_no, (stage, spec) in enumerate(stages.items(), start=1):
        book, target = spec[0], spec[1]
        lots, risk = stage_alloc(trades, spec, unit_scale)
        check_sleeve_risk(firm, stage, lots, unit_scale, trades)
        folder = out / firm / stage
        folder.mkdir(parents=True, exist_ok=True)
        for stale in folder.glob("*.set"):
            stale.unlink()
        if (folder / "manifest.csv").exists():
            (folder / "manifest.csv").unlink()
        for i, (ea, lots_i) in enumerate(lots.items(), start=1):
            magic = base_magic + phase_no * 100 + i
            comment = f"{firm.split('-')[0]}-{stage}-{i}"
            src_folder, stem = source_for(ea)
            title = title_for(ea)
            fname = f"{i:02d}. {title}.set"
            payload = rows(ea, lots_i, risk[ea], magic, comment)
            # A .set only overrides the inputs it names; anything missing keeps whatever the
            # chart dialog already holds. Refuse to emit a key the EA does not declare.
            undeclared = set(payload) - declared_inputs(ea)
            if undeclared:
                raise KeyError(f"{ea}: set file names inputs the EA does not declare: {sorted(undeclared)}")
            header = [f"{firm_title} | {stage} | {title}"]
            if len(spec) > 2:
                header.append(spec[2])
            # The sleeve figure is 1R (mean losing trade), not a cap. Say so, and put the book's
            # realised 1R next to the target so a 91%-of-target book cannot be misread as a cap.
            pct = ""
            if len(spec) > 2:
                found = re.search(r"at ([\d.]+)% per sleeve", spec[2])
                if found:
                    pct = f" at {float(found.group(1)):.2f}%/sleeve"
            header += [
                # Sum the same rounded figures the manifest and README carry, so the header, the
                # manifest and the README cannot disagree by a cent.
                f"Book 1R at plan lots = USD {sum(round(v, 2) for v in risk.values()):.2f} "
                f"(target USD {target:.2f}{pct}); this sleeve USD {risk[ea]:.2f} "
                f"({lots_i:.2f} lots, 0.01-lot 1R = USD {risk[ea] / lots_i * 0.01:.2f}) = 1R per trade, not a max loss",
                "Generated by analysis/build_set_files.py from the validated book allocation.",
            ]
            write_set(folder / fname, header, payload)
            phase_rows.append({
                "stage": stage, "file": f"{stage}/{fname}", "ea": ea,
                "source": (Path("strategies") / "mt5" / src_folder / stem).as_posix(),
                "symbol": sym_label.get(ea, symbol_for(trades, ea)), "lots": f"{lots_i:.2f}",
                "risk_usd": f"{risk[ea]:.2f}", "magic": magic,
                "trade_comment": comment,
            })
        with (folder / "manifest.csv").open("w", newline="\n", encoding="utf-8") as fh:
            w = csv.DictWriter(fh, fieldnames=list(phase_rows[0]), lineterminator="\n")
            w.writeheader()
            w.writerows([r for r in phase_rows if r["stage"] == stage])

    readme = [f"# {firm_title} â€” EA set files", "",
              "Load one file per chart. The `.set` files override the sizing, magic and",
              "enable inputs only; every other strategy input keeps its shipped default.",
              "They also pin the news guard on (`News_Impact=1` red folder, `News_Window=10`",
              "= 5 minutes before + 5 minutes after, position changes paused in the window,",
              "no pre-news flatten, pendings cancelled) because every firm modelled here",
              "bans opening and closing around high-impact releases. The terminal must allow",
              "WebRequest to `https://nfs.faireconomy.media/` or entries stay blocked.", ""]
    for stage_index, (stage, spec) in enumerate(stages.items(), start=1):
        book, target = spec[0], spec[1]
        lots, risk = stage_alloc(trades, spec, unit_scale)
        readme += [f"## {stage}", ""]
        if len(spec) > 2:
            readme += [spec[2], ""]
        readme += [f"Book target USD {target:.2f} per trade "
                   f"(actual USD {sum(risk.values()):.2f}, "
                   f"{sum(risk.values()) / target * 100:.0f}% of target).", "",
                   "| # | EA | Symbol | Lots | Risk USD | Magic |", "|---|---|---|---:|---:|---:|"]
        for i, (ea, lots_i) in enumerate(lots.items(), start=1):
            readme.append(f"| {i} | {title_for(ea)} | {sym_label.get(ea, symbol_for(trades, ea))} | {lots_i:.2f} | "
                          f"{risk[ea]:.2f} | {base_magic + stage_index * 100 + i} |")
        readme.append("")
    readme += notes
    (out / firm / "README.md").write_text("\n".join(readme) + "\n", encoding="utf-8", newline="\n")

    # Deploy sheet: read straight out of the rows above, so it can never disagree with the sets.
    deploy = [f"# {firm_title} - VPS deploy sheet", "",
              "Generated by `analysis/build_set_files.py` from the same allocation that wrote the",
              "`.set` files. Copy this folder to the VPS and follow it top to bottom.", "",
              "## 0. Chart templates - before any EA is attached", "",
              "Every chart must carry a chart template **before** its EA goes on. Copy the whole",
              "`MQL5\\Profiles\\Templates` folder from any existing terminal on the VPS into this",
              "terminal's `MQL5\\Profiles\\Templates` and apply the template that matches the symbol:",
              "",
              "| Symbol class | Template |",
              "|---|---|",
              "| Gold (XAUUSD) | `EricWhite-Orange.tpl` (fallback `EricWhite-Blue.tpl` if missing) |",
              "| NAS / DE40 (index) | `EricWhite-Blue.tpl` |",
              "| XXXJPY (any JPY pair) | `EricWhite-Black.tpl` |",
              "| any other asset | `EricWhite-Blue.tpl` |",
              "",
              "In the chart: `Right click > Templates > Load` (or drag the `.tpl` in), then attach",
              "the EA. A chart with the wrong colours is a chart that skipped the template step.", "",
              "## 0b. Fresh install: the login only survives through the start file", "",
              "A brand-new MT5 install ignores `[Common] Login/Server/Password` in `common.ini`,",
              "the `/login:` switch and a `/config:` that only carries `[Common]`: it opens the",
              "\"Open an Account\" wizard and never authorizes. Authorize once through that wizard",
              "(script it with Win32 in the interactive desktop session if you are on SSH), then",
              "put a `[Common] Login/Server/Password` start file on disk and launch with",
              "`/config:<path>` from the start script. The `accounts.dat` the wizard writes does",
              "not keep the password unless `Save password` was ticked, so a plain launch starts",
              "unauthorized and every EA aborts at init (`connected=0`, account mode reads 0).",
              "Keep that start file restricted to SYSTEM + Administrators.", "",
              "## 1. Upload the experts (once per build)", "",
              "Copy each `.ex5` from the repo tree to the same relative path under",
              "`MQL5\\Experts` on the VPS, then restart the terminal. The sources and the compiled",
              "binaries sit side by side in `strategies/mt5`, so the upload is a folder copy.", "",
              "| EA | file to upload | goes to |", "|---|---|---|"]
    seen = {}
    for r in phase_rows:
        src = r["source"]
        if src in seen:
            continue
        seen[src] = True
        folder_part, stem = src.rsplit("/", 1)
        deploy.append(f"| {title_for(r['ea'])} | `{folder_part}/{stem}.ex5` | "
                      f"`MQL5\\Experts\\{folder_part[15:].replace('/', chr(92))}\\{stem}.ex5` |")
    deploy += ["", "Every EA sets its own chart period at init "
                  "(`ChartSetSymbolPeriod`), so attach it to the right **symbol** on any",
               "timeframe and let it switch. The chart reloads once, about 60-70 s, and the panel",
               "is blank until it does. Do not re-drag the EA while that is happening.", "",
               "## 2. Load one stage, one account", "",
               "One stage folder per account. Never mix folders, and never load a second account",
               "while experts are attached - the terminal disables automated trading and reloads",
               "inputs when the login changes.", ""]
    for stage in stages:
        rows_s = [r for r in phase_rows if r["stage"] == stage]
        deploy += [f"### {stage}", "",
                   "| # | EA | load this file | symbol | lots | magic | comment |",
                   "|---|---|---|---|---:|---:|---|"]
        for n, r in enumerate(rows_s, start=1):
            deploy.append(f"| {n} | {title_for(r['ea'])} | "
                          f"`{Path(r['file']).name}` | {r['symbol']} | {r['lots']} | "
                          f"{r['magic']} | `{r['trade_comment']}` |")
        deploy.append("")
    deploy += ["## 3. Verify before enabling trading", "",
               "**Stop:** verify every execution symbol against the Stage 5b sizing spec on the",
               "exact target account/server. Log the evidence in the firm deployment record.",
               "Missing, stale or mismatched evidence blocks deployment/rearm. See the",
               "[contract spec checklist](../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md).", "",
               "1. Every EA is on its own chart, right symbol, and the panel is drawn.",
               "2. The lot in the panel matches the table above. Tokyo Coil sizes by `RiskMoney`,",
               "   so its lot moves with the stop; every other sleeve is a fixed lot.",
               "3. `Tools > Options > Expert Advisors`: automated trading on, and the account is",
               "   the one you think it is.",
               "4. Screenshot each panel and keep it with the stage. It is the only record of what",
               "   was armed when a trade was taken.", "",
               "## 4. Daily, five minutes", "",
               "- Balance against the firm's static floor. Stop trading and reset well before it;",
               "  the broker does not enforce a daily limit for you.",
               "- Any sleeve with no trade for two sessions: open its panel and check it is alive.",
               "- A lot that is not in the table above means a stale set is attached. Fix it before",
               "  it trades.",
               "- Two pending orders from the same sleeve is a reload artifact: remove the EA and",
               "  attach it once more.", "",
               "## 5. After any restart", "",
               "Terminal restart, VPS reboot, recompile and account change all re-read inputs. Recheck",
               "the panel against the table above; do not assume the previous session survived.", ""]
    (out / firm / "DEPLOY-VPS.md").write_text("\n".join(deploy) + "\n", encoding="utf-8", newline="\n")


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_OUT
    trades, _ = engine.load_platform_trades("MT5")
    trades = T5.calibrate(trades)
    unit = {s: float(trades.loc[trades["strategy"] == s, "risk_unit"].iloc[0]) for s in trades["strategy"].unique()}

    common_notes = [
        "## How to load a stage", "",
        "0. Apply the chart template **first** - no EA goes on a chart that has none. Gold =",
        "   `EricWhite-Orange.tpl` (fallback `EricWhite-Blue.tpl`), NAS/DE40 = `EricWhite-Blue.tpl`,",
        "   any XXXJPY = `EricWhite-Black.tpl`, anything else = `EricWhite-Blue.tpl`. The templates",
        "   live in `MQL5\\Profiles\\Templates`; copy that folder from an existing terminal when",
        "   deploying a fresh one.",
        "1. Open one chart per row in the table and attach that EA.",
        "2. `Right click > Load` the matching `.set` from this folder (or drag it onto the chart).",
        "3. Confirm the size shown in the EA panel before enabling trading.",
        "4. Keep the listed magic numbers: they separate stages in the report exports.",
        "",
        "Sizing is written as whole lots because the broker minimum (0.01 lot) is the binding",
        f"constraint: on XAUUSD one 0.01 lot already risks USD {0.01 * unit.get(GOLD_X9, 0):.2f}",
        "at the model's 1R, so the gold sleeve always runs at that floor. Any percent or cash",
        "input under the floor silently becomes 0.01 lot anyway.",
        "",
        "### Before going live", "",
        "- Complete the [contract spec checklist](../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md)",
        "  for every planned execution symbol before book sizing and again before deployment.",
        "- Confirm the chart timeframes each EA expects (see its `MODEL.md`).",
        "- Run one day on demo to compare the risk the EA reports against the table above.",
    ]

    # Per-stage plan lots, quoted in the README checklist so the panel can be read against them.
    t5_lots = {stage: stage_alloc(trades, spec)[0] for stage, spec in THE5ERS.items()}

    def lot_line(stage):
        return ", ".join(f"{title_for(ea)} {lots_i:.2f}" for ea, lots_i in t5_lots[stage].items())

    build_firm(out, "The5ers-20K-Bootcamp", THE5ERS, trades, 760000,
               "The5ers $20,000 Bootcamp", common_notes + [
                   "", "### Stage notes", "",
                   f"- Risk is a share of the balance each step is actually traded on: "
                   f"{T5_EVAL_PCT:.2f}% per sleeve on all three steps "
                   f"(USD {5000.0 * T5_EVAL_PCT / 100:.2f} / {10000.0 * T5_EVAL_PCT / 100:.2f} / "
                   f"{15000.0 * T5_EVAL_PCT / 100:.2f}) and {T5_FUNDED_PCT:.2f}% once funded "
                   f"(USD {20000.0 * T5_FUNDED_PCT / 100:.2f}). Lot counts rise with the stage balance; "
                   "do not carry Phase-1 lots into Phase 2.",
                   "- Gold X9 (Low) is floored by the 0.01-lot minimum, which already risks about USD 9.90 at",
                   "  Step 1. That is 0.20% of USD 5,000, above the 0.15% target, so the realised book 1R is a",
                   "  little over target in Phase 1 and lands on it from Phase 3 onward.",
                   "- The seven-sleeve evaluation book is Gold X9 (Low) + GotobiFix EURJPY + GotobiFix USDJPY +",
                   "  Flash ORB + Tokyo Coil + Open Drive + Overnight Bias ORB. Each step needs 6% inside a",
                   "  static 5% floor, so the book is diversified rather than concentrated.",
                   "- The funded stage runs Gold X9 (Low) 0.02 + Overnight Bias ORB 0.49 + GotobiFix EURJPY",
                   "  0.28 + Tokyo Coil 0.17 (Flash ORB and Open Drive dropped). Owner decision 2026-12-20;",
                   "  evidence in `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-20-gold-x9-funded-decision.md`.",
                   "  Gold is pinned at 0.02 lot (USD 19.80 1R, 0.10% of USD 20,000) rather than the 0.15% dial:",
                   "  The5ers has no per-symbol floating-loss cap, and X9 opens up to 15 same-side XAUUSD legs",
                   "  (11 legs = USD 218 open 1R at 0.02, 15 legs = USD 297, vs the USD 600 3% daily pause).",
                   "  Modelled: 97.0% first payout, 0.14% funded breach, median 103 trading days, worst closed",
                   "  validation day -USD 259 (43% of the pause). Gold at 0.03 lot raises the funded breach to",
                   "  0.76% and the worst closed day to -USD 383 (64% of the pause), so it is not deployed.",
                   "- Modelled outcome at this setting (seven-sleeve book, cadence_plan.csv): 97.0% reach the",
                   "  funded stage, 3.0% breach during a step, 96.1% of those funded take a payout, median",
                   "  109 trading days to the first payout, ~USD 236 per payout cycle.",
                   "- The 0.30%/sleeve pack this replaces was 76.4% / 23.6% / 75.9% at a 68-day median. That is",
                   "  ~23 days faster and 1 account in 4 lost during evaluation; the owner chose the 97% dial.",
                   "- The magic numbers differ per stage so an export can attribute a pass to the stage that",
                   "  earned it.",
                   "",
                   "## What `risk_usd` means", "",
                   "`risk_usd` is **1R per trade** â€” the mean losing trade of that sleeve at those",
                   "lots, measured on the repo exports â€” **not** a cap, not a stop and not the",
                   "maximum loss the sleeve can take in a day. The set files size positions; they do",
                   "not bound them.", "",
                   "Consequences, observed on live account 26899008 (2026.11.30-12.04, at the",
                   "0.30%/sleeve pack this one replaces):", "",
                   "- Open Drive traded 0.39 lots and lost **USD 107.17** on 2026.12.04, against a",
                   "  stated 1R of USD 14.80 (7.2x). Its structural stop is 274.5 points, and the",
                   "  preset ships `RiskMoney=0.0`, `DailyLossLimitPct=0.0`, so nothing truncates it.",
                   "- Worst in-sample day of the Phase-1 book at **these** lots is **-USD 111.2**, i.e.",
                   "  44.5 % of the USD 250 static Step-1 max loss (the evaluation has **no daily loss",
                   "  limit**, so a day like that is legal and untruncated). The same measurement on",
                   "  the retired 0.30 % pack was -USD 224.6, 89.8 % of the floor. The tail lives in",
                   "  the sleeves' full structural stops, not in the 1R figures.",
                   "- The book's 1R is the sum of the column, and it is not exactly the target because",
                   "  Gold X9 sits on the 0.01-lot floor: Phase-1 **USD 52.78** vs USD 52.50 target,",
                   "  Phase-2 USD 96.03 vs 105.00, Phase-3 USD 151.49 vs 157.50, Funded USD 107.25 vs",
                   "  120.00 (Gold X9 pinned at 0.02 lot).", "",
                   "Keep the fixed lots. Each stage's lot set is exactly what its cadence-frontier row",
                   "and the exported trade lists were fitted on. Adding `RiskMoney` or a daily guard to",
                   "a sleeve makes the live book a **different** configuration and voids its",
                   "97.0 % reach-funded / 3.0 % breach frontier row until it is re-simulated.", "",
                   "## VPS load checklist (one folder per stage)", "",
                   "The week-1 account ran two books because a partial load went unnoticed: the",
                   "plan lots (Gotobi 0.12, OpenDrive 0.32) on 11.30-12.02, then the Phase-1 set lots",
                   "(0.14 / 0.39) from 12.01-12.03. Load a stage as a unit and verify before",
                   "enabling trading.", "",
                   "1. **One stage at a time.** Load every `.set` from a single stage folder",
                   "   (`Phase-1`, `Phase-2`, `Phase-3`, `Funded`). Never mix folders on one account.",
                   "2. **Match the magic range to the stage.** 760101-760107, 760201-760207,",
                   "   760301-760307, 760401-760404. A magic outside the stage range means a stale",
                   "   set is still attached.",
                   "3. **Check the comment prefix.** Entries must read `The5ers-Phase-1-x`,",
                   "   `The5ers-Phase-2-x`, `The5ers-Phase-3-x` or `The5ers-Funded-x`. A missing or",
                   "   foreign prefix = wrong set.",
                   "4. **Read the lot in the EA panel** against the table above before enabling",
                   "   trading.**",
                   f"   Phase-1: {lot_line('Phase-1')}.",
                   f"   Phase-2: {lot_line('Phase-2')}.",
                   f"   Phase-3: {lot_line('Phase-3')}.",
                   f"   Funded: {lot_line('Funded')}.",
                   "   Tokyo Coil sizes by `RiskMoney`, so its lot moves with the stop and can differ from",
                   "   the plan lot - that is expected. The others are fixed lots and must match exactly.",
                   "5. **Snapshot the Expert Advisor panel** (right-click > Save, or screenshot)",
                   "   after loading and keep it with the stage. That is the only record of what was",
                   "   actually attached when a trade was taken.",
                   "6. **Re-check after any restart.** Terminal restart, VPS reboot and recompile all",
                   "   re-read inputs. Compare the panel again; do not assume the previous session's",
                   "   inputs survived.",
               ])

    moneta_alloc = engine.PROP_ROOT / "Moneta-2Step-10K" / "reports" / "ea_allocation.json"
    if moneta_alloc.exists():
        a = json.loads(moneta_alloc.read_text(encoding="utf-8"))
        stages = {}
        labels = {"phase_1": "Phase-1", "phase_2": "Phase-2", "funded": "Funded"}
        for key, label in labels.items():
            s = a[key]
            stages[label] = ([k for k in s["sleeves"]], float(s["target_usd"]))
        build_firm(out, "Moneta-2Step-10K", stages, trades, 770000,
                   "Moneta Funded $10,000 2-Step Standard", common_notes + [
                       "", "### Stage notes", "",
                       "- Phase 1 (target 5%) and Phase 2 (target 10%) run the same book and the same lots; the",
                       "  binding constraint is Phase 2, which needs twice the R in the same 8% static budget.",
                       "- The funded stage keeps Gold X9 (Low) and adds GotobiFix EURJPY + Tokyo Coil;",
                       "  Overnight Bias ORB stays. Flash ORB is dropped: it is the weakest sleeve and it",
                       "  trades USTEC, the same symbol as OBR. Owner decision 2026-12-20, evidence in",
                       "  `reports/prop-firms/Moneta-2Step-10K/live/2026-12-20-gold-x9-decision.md`.",
                       "- Funded rule risk: Moneta auto-closes at a 2% same-symbol floating loss",
                       "  (USD 200 on USD 10,000). Gold X9 (Low) ran up to 15 same-side XAUUSD legs;",
                       "  11 legs at 0.02 lots is USD 218 open risk. Watch the ladder count, and drop gold",
                       "  to 0.01 lot (USD 148 peak) if the trigger is ever hit.",
                       "- News: no new or held exposure from 5 minutes before to 5 minutes after high-impact",
                       "  releases, in evaluation and funded. The sets enable the EAs' news guard",
                       "  (`News_Impact=1`, `News_Window=10`, modifications paused, pendings cancelled).",
                       "- Incidental opposing positions from independent EAs on the same account are allowed.",
                       "  Do not run opposing exposure deliberately across accounts.",
                   ])
    else:
        print("Moneta allocation missing; run analysis/analyze_moneta_sizing.py first")

    # Funded Trader Markets $5,000 2-Step Plus: same seven-sleeve book and lots in both
    # evaluation phases and once funded (reports/prop-firms/FundedTraderMarkets-5K-2Step/
    # reports/book_recommendations.md, addon_comparison.csv row "7-strategy" target 25).
    ftm_book = [T5.GOLD_X9, "GotobiFix EURJPY", "GotobiFix USDJPY", "Flash ORB",
                "Tokyo Coil", "Open Drive", "Overnight Bias ORB"]
    # US100 on this broker is contract 20 (USD 20/point/lot) against a ledger USTEC contract 1;
    # the multiplier is derived from reports/prop-firms/<firm>/reports/symbol_specs.json and the
    # worst-trade ceiling check refuses a stage that can breach the USD 200 daily limit.
    ftm_note = ("USD 5,000 account, seven-sleeve book sized at a USD 25.00 book 1R target "
                "(index sleeves on the 0.01-lot floor, Gold X9 (Low) on USD 9.90 1R). "
                "Same book and lots in Phase 1, Phase 2 and Funded.")
    build_firm(out, "FundedTraderMarkets-5K-2Step",
               {stage: (ftm_book, 25.0, ftm_note)
                for stage in ("Phase-1", "Phase-2", "Funded")},
               trades, 780000, "Funded Trader Markets $5,000 2-Step Plus", common_notes + [
                   "", "### Stage notes", "",
                   "- One book, three stages: Phase 1 (target 8% = USD 400), Phase 2 (target 5% = USD 250 from",
                   "  the phase-2 start) and Funded all run the same seven sleeves at the same lots. Only the",
                   "  magic range and the trade comment change with the stage.",
                   "- Book 1R at plan lots is USD 52.32 (1.05% of USD 5,000): Gold X9 (Low) 0.01 lot =",
                   "  USD 9.90, the three index sleeves on the 0.01-lot floor = USD 13.07 (Flash ORB),",
                   "  USD 7.59 (Open Drive) and USD 12.23 (Overnight Bias ORB), the rest USD 3.1-3.3.",
                   "- Index sleeves are 0.01 lots, not the 0.05/0.09 the USTEC contract sizes to:",
                   "  US100 here is `contract=20, tickvalue=0.20` = USD 20 per point per lot, 20x the",
                   "  USTEC ledger unit (USD 1). Open Drive 0.09 lots with a 137.5-point stop lost",
                   "  USD 247.6 on 2026-12-21 and killed the USD 5,000 account - 4.95% in one trade.",
                   "  The 0.01 floor is now the binding lot: the USD 25 target is unreachable on this",
                   "  broker, and the book cannot be raised in lots without breaking the daily loss rule.",
                   "- Funded Trader Markets rules (verified 2026-12-20, see",
                   "  `reports/prop-firms/FundedTraderMarkets-5K-2Step/reports/account_rules.json`): daily",
                   "  loss 4% = USD 200 from max(balance, equity) at the 17:00 ET (22:00 UTC) snapshot;",
                   "  static 10% = USD 500 floor at USD 4,500; no consistency rule; 3 profit days per",
                   "  evaluation phase and 5 per funded payout cycle (only days >= 0.5% = USD 25 count);",
                   "  on-demand payouts; 30-day inactivity breach.",
                   "- Shield Risk Protocol: combined floating loss limited to 1% = USD 50, monitored in real",
                   "  time; on breach the firm auto-closes all positions and the split steps 70/30 -> 50/50",
                   "  -> 40/60 -> 30/70 -> permanently 20/80. It is always active when funded. The 90%",
                   "  add-on extends it into evaluation and is deliberately NOT taken: the evaluation Shield",
                   "  hard-fail breached 64.8% of modelled paths at these lots.",
                   "- The USD -172.36 worst historical combined floating loss (2024-02-23..2026-11-27,",
                   "  22 breach days, 19 of them Gold X9 (Low)) was measured at the pre-2026-12-21 lots.",
                   "  At the 0.01-lot index floor a full book 1R is USD 52.32, above the USD 50 Shield",
                   "  trigger, so the Shield can fire on funded before the daily loss limit; that is a",
                   "  split cut, not an account closure. Re-run the floating-loss model before relying",
                   "  on a number for this book.",
                   "- Magic ranges: Phase-1 780101-780107, Phase-2 780201-780207, Funded 780301-780307.",
                   "  A magic outside the stage range means a stale set is still attached.",
                   "- Chart templates must be loaded before any EA attaches: Gold `EricWhite-Orange.tpl`",
                   "  (fallback `EricWhite-Blue.tpl`), index `EricWhite-Blue.tpl`, USDJPY/EURJPY",
                   "  `EricWhite-Black.tpl`.",
                   "- Index symbol on the Funded Trader Markets server is `US100` (`US Tech 100 Index CFD`),",
                   "  not the `USTEC` label used for The5ers/Moneta. `ND100m` is in the symbol list but",
                   "  serves no history (three EAs stall on `symbol is not in the Market Watch`).",
               ],
               symbol_map={ea: "US100" for ea in ("Flash ORB", "Open Drive", "Overnight Bias ORB")})

    tradeify = out / "Tradeify-50K-Growth"
    tradeify.mkdir(parents=True, exist_ok=True)
    (tradeify / "README.md").write_text("""# Tradeify $50,000 Growth â€” strategy settings

Tradeify is a futures account, so these are NinjaTrader strategy parameters, not
MT5 `.set` files. NinjaTrader has no portable preset file; set the values below in
the strategy dialog and save a workspace.

Complete the [contract spec checklist](../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md)
for each exact futures contract before book sizing and again on the target account
before deployment/rearm. Record the result in the firm deployment log.

| Stage | Sleeves | Contracts |
|---|---|---|
| Challenge | FVG Duo, Flash ORB, Gold ORB (RBE), Sigma ORB | 1 micro each (MNQ/MGC) |
| Funded | Flash ORB, Gold ORB (RBE), Opening-Shock, Sigma ORB | 1 micro each |
| Lower risk | Flash ORB + Overnight Bias ORB | 1 micro each |

Required parameter changes:

- `UseFixedContracts = true` and `FixedContracts = 1` on every sleeve.
- Keep `UseFixedContracts = true` on every ported sleeve (Flash, FVG Duo, Gold
  ORB, Sigma, Opening-Shock) so a `RiskPercent` input cannot scale the book.
  Open Drive has no futures port and is not part of this book.
- Do not raise any sleeve above one micro: the four-mini cap does not bind, but
  the USD 2,000 trailing drawdown does, and above one micro the simulator's
  USD 1,250 daily-loss clip starts hiding losses.

One micro per sleeve is already about 1% of the $50k account. See
`reports/prop-firms/Tradeify-50K-Growth-Futures/reports/stage_sizing.md` in the research
repository for the per-sleeve 1R values and pass/payout odds.
""", encoding="utf-8", newline="\n")

    (out / "README.md").write_text("""# Plug-and-play set files

Pre-configured MT5 preset files, one folder per stage, for each prop firm the
research models. Load the file that matches the stage you are trading; the rest
of each EA's inputs stay at their shipped defaults.

Before book sizing and before enabling trading, complete the
[contract spec checklist](../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md)
for every planned execution instrument on each target firm/account.

| Firm | Account | Stages | Files |
|---|---|---|---|
| [Funded Trader Markets](FundedTraderMarkets-5K-2Step/README.md) | USD 5,000 2-Step Plus | Phase-1, Phase-2, Funded | MT5 `.set` |
| [Moneta](Moneta-2Step-10K/README.md) | USD 10,000 2-Step Standard | Phase 1, Phase 2, Funded | MT5 `.set` |
| [The5ers](The5ers-20K-Bootcamp/README.md) | USD 20,000 Bootcamp | Phase 1, Phase 2, Phase 3, Funded | MT5 `.set` |
| [Tradeify](Tradeify-50K-Growth/README.md) | USD 50,000 Growth futures | Challenge, Funded | NinjaTrader settings |

Each stage folder also contains `manifest.csv` (EA, symbol, lots, dollar risk,
magic number) and the firm README repeats it as a table. The5ers sizes every
stage off that stage's own balance (0.15% per sleeve in Phase 1-3, and once
funded with Gold X9 (Low) pinned at 0.02 lot), so the lot table changes between
steps; Moneta and Funded Trader Markets run one fixed book per stage. On the
Funded Trader Markets server the index sleeves trade `US100` (`US Tech 100 Index
CFD`), not the `USTEC` label used for The5ers/Moneta.

Every MT5 set pins the news guard on (`News_Impact=1` red folder, `News_Window=10`
= 5 minutes before + 5 minutes after, `News_Block_Modification=true`,
`News_Flatten_Before=false`, `News_Cancel_Pending=true`, where the EA declares
them). The exports were produced in the Strategy Tester, where
`NewsGuardIsTester()` makes the guard inert, so the backtest never saw a
blackout: live results will differ around red-folder releases, by design, because
Moneta and The5ers both ban opening and closing there. The terminal must allow
WebRequest to `https://nfs.faireconomy.media/` or the guard blocks entries. The
generator reads each mirrored `.mq5`/`.mqh` and emits only inputs that EA
declares, so a set cannot fail to load on an unknown input.

Noise Band Momentum is not a sleeve in any modelled book; its two presets live
beside the EA in `strategies/mt5/4. Index Book/8. NoiseBandMomentum/docs/sets/`.
Neither preset is a prop-firm set: they are the DAX (`InpModel=1`, magic
260602) and NASDAQ (`InpModel=0`) instances, sized by `InpRiskPercent`.

Regenerate after any research change:

```
python analysis/analyze_moneta_sizing.py
python analysis/build_set_files.py
```

The sizing in these files is the minimum-lot analysis, not a percentage of
balance: on XAUUSD the broker minimum is 0.01 lot and that alone risks more than
a small percentage would allow. Treat the dollar column as the expected 1R, not a
guaranteed stop loss.
""", encoding="utf-8", newline="\n")
    print("wrote", out)


if __name__ == "__main__":
    main()
