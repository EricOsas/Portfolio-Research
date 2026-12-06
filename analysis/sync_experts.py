"""Mirror the MetaTrader ``MQL5\\Experts`` tree into ``strategies/mt5``.

The terminal is where the EAs are edited and compiled; the repo is where they are
versioned. Nothing else keeps the two in step, so they drift the moment a session
touches the terminal tree. This script makes the copy mechanical and repeatable.

Usage::

    python analysis/sync_experts.py            # copy terminal -> repo
    python analysis/sync_experts.py --check    # report drift, change nothing

``mt5_mcp_config.txt`` is never copied: it carries the terminal MCP bearer token
and is ignored by the repo.

The mirror is exact: files that exist in the repo but not in the terminal tree are
deleted, so a rename in the terminal (``9. FVG_Duo`` -> ``9. FVG Duo``) does not
leave a stale copy behind.

Line endings are left as the terminal writes them. ``.gitattributes`` normalises
text to LF on commit, so the committed bytes stay stable across syncs.
"""
from __future__ import annotations

import argparse
import hashlib
import shutil
import sys
from pathlib import Path

DEFAULT_SRC = Path(
    r"C:/Users/Administrator/AppData/Roaming/MetaQuotes/Terminal/"
    r"D0E8209F77C8CF37AD8BF550E51FF075/MQL5/Experts"
)
DEFAULT_DST = Path(__file__).resolve().parent.parent / "strategies" / "mt5"
EXCLUDE = {"mt5_mcp_config.txt"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def scan(root: Path) -> dict[str, Path]:
    return {
        p.relative_to(root).as_posix(): p
        for p in root.rglob("*")
        if p.is_file() and p.name not in EXCLUDE
    }


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--src", type=Path, default=DEFAULT_SRC)
    ap.add_argument("--dst", type=Path, default=DEFAULT_DST)
    ap.add_argument("--check", action="store_true", help="report drift only")
    args = ap.parse_args(argv)

    if not args.src.is_dir():
        print(f"source tree not found: {args.src}", file=sys.stderr)
        return 2

    src, dst = scan(args.src), scan(args.dst) if args.dst.is_dir() else {}
    removed = sorted(set(dst) - set(src))
    added = sorted(set(src) - set(dst))
    changed = sorted(r for r in set(src) & set(dst) if digest(src[r]) != digest(dst[r]))

    if not (removed or added or changed):
        print(f"in sync: {len(src)} files")
        return 0

    print(f"{len(added)} new, {len(changed)} changed, {len(removed)} removed")
    for label, names in (("new", added), ("changed", changed), ("removed", removed)):
        for name in names:
            print(f"  {label:>8}  {name}")

    if args.check:
        return 1

    for name in removed:
        dst[name].unlink()
    for name in added + changed:
        target = args.dst / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src[name], target)
    print(f"mirrored {len(src)} files into {args.dst}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
