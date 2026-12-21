"""Regenerate the prop-firm ``.set`` files and publish them to every destination.

``build_set_files.py`` writes one output directory. The repo copy
(``set-files/``) is always written; a machine-local folder the terminals load
from is added when ``PROP_SET_FILES_DIR`` is set in the environment or ``--out
DIR`` is passed. Doing that by hand is how the copies drifted before.

Usage::

    python analysis/sync_set_files.py           # regenerate + publish
    python analysis/sync_set_files.py --check   # compare only, exit 1 on drift
    python analysis/sync_set_files.py --out DIR # publish to one extra directory

The generator runs into a temporary directory first, so a failed run never
leaves a half-written set folder behind.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
GENERATOR = HERE / "build_set_files.py"
DESTINATIONS = [REPO / "set-files"]
if os.environ.get("PROP_SET_FILES_DIR"):
    DESTINATIONS.append(Path(os.environ["PROP_SET_FILES_DIR"]))
# Only files the generator owns may be deleted from a destination. A hand-built
# deploy zip or a note sitting in the same folder must survive a sync.
GENERATED_NAMES = {"manifest.csv", "README.md", "DEPLOY-VPS.md"}
GENERATED_SUFFIXES = {".set"}


def is_generated(name: str) -> bool:
    return Path(name).name in GENERATED_NAMES or Path(name).suffix in GENERATED_SUFFIXES


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def scan(root: Path) -> dict[str, str]:
    return {
        p.relative_to(root).as_posix(): digest(p)
        for p in root.rglob("*")
        if p.is_file()
    }


def generate(target: Path) -> None:
    result = subprocess.run(
        [sys.executable, str(GENERATOR), str(target)],
        cwd=str(REPO),
        capture_output=True,
        text=True,
    )
    if result.returncode:
        sys.stderr.write(result.stdout + result.stderr)
        raise SystemExit(f"generator failed with {result.returncode}")


def publish(fresh: Path, destination: Path) -> tuple[list[str], list[str], list[str]]:
    """Mirror ``fresh`` into ``destination``; return (added, changed, removed)."""
    src = scan(fresh)
    dst = scan(destination) if destination.is_dir() else {}
    added = sorted(set(src) - set(dst))
    changed = sorted(r for r in set(src) & set(dst) if src[r] != dst[r])
    removed = sorted(r for r in set(dst) - set(src) if is_generated(r))
    for name in removed:
        (destination / name).unlink()
    for name in added + changed:
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(fresh / name, target)
    return added, changed, removed


def bundle(firm: str, root: Path) -> Path | None:
    """Zip a firm's stages plus the .ex5 its Phase-1 manifest names, ready for a VPS copy.

    ``root`` is the folder that holds ``<firm>/``; the zip is written beside it.
    """
    firm_dir = root / firm
    manifest = firm_dir / "Phase-1" / "manifest.csv"
    if not manifest.exists():
        return None
    import csv

    rows = list(csv.DictReader(manifest.open(encoding="utf-8")))
    stages = sorted(p.name for p in firm_dir.iterdir() if p.is_dir())
    out = root / f"{firm}-VPS.zip"
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        seen: set[str] = set()
        for row in rows:
            source = REPO / (row["source"] + ".ex5")
            if not source.exists() or row["source"] in seen:
                continue
            seen.add(row["source"])
            rel = Path(row["source"]).relative_to("strategies/mt5").as_posix()
            z.write(source, f"MQL5/Experts/{rel}.ex5")
        for f in sorted(firm_dir.iterdir()):
            if f.is_file():
                z.write(f, f"Set-Files/{firm}/{f.name}")
        for stage in stages:
            for f in sorted((firm_dir / stage).rglob("*")):
                if f.is_file():
                    rel = f.relative_to(firm_dir).as_posix()
                    z.write(f, f"Set-Files/{firm}/{rel}")
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="report drift, publish nothing")
    ap.add_argument("--out", action="append", type=Path, default=[],
                    help="extra destination to publish to")
    args = ap.parse_args(argv)

    destinations = DESTINATIONS + args.out
    drift = False
    with tempfile.TemporaryDirectory(prefix="setfiles-") as tmp:
        fresh = Path(tmp)
        generate(fresh)
        total = len(scan(fresh))
        for destination in destinations:
            src, dst = scan(fresh), (scan(destination) if destination.is_dir() else {})
            moved = [r for r in set(src) | set(dst)
                     if src.get(r) != dst.get(r) and (r in src or is_generated(r))]
            if not moved:
                print(f"in sync: {total} files -> {destination}")
                continue
            drift = True
            print(f"{len(moved)} differ -> {destination}")
            for name in sorted(moved):
                print(f"  {name}")
            if not args.check:
                added, changed, removed = publish(fresh, destination)
                print(f"  published: {len(added)} added, {len(changed)} changed, "
                      f"{len(removed)} removed")
    if not args.check:
        # Rebuild the deploy zip every publish, not only when a set changed: the
        # .ex5 it carries move independently of the sets.
        zip_path = bundle("The5ers-20K-Bootcamp", DESTINATIONS[1])
        if zip_path:
            print(f"bundle: {zip_path} ({zip_path.stat().st_size} bytes)")
    if args.check and drift:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
