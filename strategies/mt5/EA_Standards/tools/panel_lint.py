#!/usr/bin/env python3
"""panel_lint.py - gate a ChartVisuals.mqh against PANEL_STANDARD.md.

Usage:
    python panel_lint.py <ChartVisuals.mqh ...>
    python panel_lint.py --all "C:/path/to/MQL5/Experts"

Checks are text-level on purpose: they catch the regressions that actually shipped
(positive TextSetFont size, percentage width margin, missing chrome, namespace-wide
deletes, two-line record stacking), not style preferences.
Exit code 0 = every file PASS, 1 = at least one FAIL.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

RULES = [
    # (id, severity, description, predicate(text) -> bool)
    ("PK-01", "FAIL", "TextSetFont must pass tenths of a point as a negative size",
     lambda t: all(arg.lstrip().startswith("-") for arg in re.findall(r"TextSetFont\([^,]+,\s*([^,)]+)", t))),
    ("PK-02", "FAIL", "no percentage width margin (* 108/100 style)",
     lambda t: not re.search(r"\*\s*1[0-9]\s*/\s*100", t)),
    ("PK-03", "WARN", "measured width uses +2 px glyph-overhang allowance",
     lambda t: "+ 2" in t or "+2" in t),
    ("PK-04", "FAIL", "chrome present: SHD2 SHD1 HDR HAIR",
     lambda t: all(k in t for k in ('"SHD2"', '"SHD1"', '"HDR"', '"HAIR"'))
     or all(k in t for k in ("SHD2", "SHD1", "HDR", "HAIR"))),
    ("PK-05", "WARN", "header band height 32 px",
     lambda t: re.search(r"\b32\b", t) is not None),
    ("PK-06", "FAIL", "labels carry OBJPROP_TOOLTIP",
     lambda t: "OBJPROP_TOOLTIP" in t),
    ("PK-07", "FAIL", "stale rows deleted by prefix (ObjectsDeleteAll with a namespace)",
     lambda t: re.search(r'ObjectsDeleteAll\([^,]+,\s*(?:"[^"]+"|[A-Za-z_]\w*\(?\)?)', t) is not None),
    ("PK-08", "FAIL", "no namespace-wide object sweep",
     lambda t: re.search(r'ObjectsDeleteAll\(\s*0\s*,\s*""\s*\)', t) is None
     and re.search(r"ObjectsDeleteAll\(\s*0\s*\)", t) is None),
    ("PK-09", "WARN", "records are not stacked as two prose lines",
     lambda t: '" | Magic "' not in t and '| Win: ' not in t),
    ("PK-10", "FAIL", "one prefix function drives object names",
     lambda t: re.search(r"(?i)(?:const\s+)?(?:string|#define)\s+\w*(?:pfx|prefix)\w*\s*[=\(\s]", t) is not None
     or re.search(r"\b[A-Z]+PFX\b", t) is not None),
    ("PK-11", "FAIL", "plot-aware helpers present (PanelPlotW/PanelPlotH or GfPlotW/GfPlotH)",
     lambda t: re.search(r"(?:Panel|Gf)PlotW\s*\(", t) is not None
     and re.search(r"(?:Panel|Gf)PlotH\s*\(", t) is not None),
    ("PK-12", "FAIL", "painted label extents drive width (OBJPROP_XSIZE + OBJPROP_YSIZE sweep)",
     lambda t: "OBJPROP_XSIZE" in t and "OBJPROP_YSIZE" in t),
    ("PK-14", "FAIL", "second-based panel cache keys on plot dimensions (lastPW + lastPH)",
     lambda t: re.search(r"(?:Second|LastPanel)\s*==\s*(?:now|TimeCurrent\(\)|TimeTradeServer\(\))", t) is None
     or ("lastPW" in t and "lastPH" in t)),
    ("PK-15", "FAIL", "explanatory tooltips carry 'Current:' value (PANEL_STANDARD v2 §5.6)",
     lambda t: "Current:" in t),
    ("PK-16", "WARN", "v2 Row_<key> panels sweep unseen rows (seen list / sweep helper)",
     lambda t: "Row_" not in t
     or re.search(r"(?i)seen|sweep", t) is not None),
]

def dir_handles_resize(path: Path) -> bool:
    """PK-13: CHARTEVENT_CHART_CHANGE may live in ChartVisuals.mqh or a sibling engine file."""
    return dir_contains(path, "CHARTEVENT_CHART_CHANGE")


def dir_handles_toggle(path: Path) -> bool:
    """PK-17: canonical toggle click handler clears OBJPROP_STATE in the EA directory."""
    return (dir_contains(path, "CHARTEVENT_OBJECT_CLICK")
            and dir_contains(path, "OBJPROP_STATE", r",\s*false"))


def dir_contains(path: Path, needle: str, pattern: str = "") -> bool:
    for p in path.parent.iterdir():
        if p.is_file() and p.suffix.lower() in (".mq5", ".mqh"):
            try:
                t = p.read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            if needle in t and (not pattern or re.search(pattern, t)):
                return True
    return False


def lint(path: Path) -> list[tuple[str, str, str]]:
    text = path.read_text(encoding="utf-8", errors="replace")
    out = []
    for rid, sev, desc, pred in RULES:
        try:
            ok = bool(pred(text))
        except Exception as exc:  # noqa: BLE001 - report, never crash the gate
            out.append((rid, "WARN", f"{desc} (check errored: {exc})"))
            continue
        if not ok:
            out.append((rid, sev, desc))
    if not dir_handles_resize(path):
        out.append(("PK-13", "FAIL", "CHARTEVENT_CHART_CHANGE refit handler present in the EA directory"))
    if not dir_handles_toggle(path):
        out.append(("PK-17", "FAIL", "canonical toggle click handler clearing OBJPROP_STATE present in the EA directory"))
    return out


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="*")
    ap.add_argument("--all", metavar="ROOT", help="scan every ChartVisuals.mqh under ROOT")
    args = ap.parse_args(argv)

    paths: list[Path] = [Path(f) for f in args.files]
    if args.all:
        paths += sorted(Path(args.all).rglob("ChartVisuals.mqh"))
    if not paths:
        ap.error("no files given")

    failed = 0
    for path in paths:
        findings = lint(path)
        fails = [f for f in findings if f[1] == "FAIL"]
        warns = [f for f in findings if f[1] == "WARN"]
        status = "FAIL" if fails else "PASS"
        print(f"{status}  {path}")
        for rid, sev, desc in fails + warns:
            print(f"        {sev} {rid}  {desc}")
        if fails:
            failed += 1
    print(f"\n{len(paths) - failed}/{len(paths)} files PASS")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
