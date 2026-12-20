"""USTEC 1m composite: IC Markets prefix + MetaQuotes-Demo suffix.

IC Markets canonical history (USTEC_1m_icmarkets.csv, decoded from the terminal
.hcc cache) starts 2012-08-05 and runs to 2026-12-18; MetaQuotes starts
2022-07-06T09:39Z.  The composite keeps every IC bar strictly before the first
MetaQuotes bar and every MetaQuotes bar from that instant onward, so the seam is
contiguous (no overlap, no gap).  Source files stay on disk untouched; each row's
``contract`` column carries its feed label (``USTEC_ICMarkets`` /
``USTEC_MetaQuotes``) so the boundary is reversible.

Usage:
    python engine/build_ustec_composite.py [--write]
"""
from __future__ import annotations
import argparse, json, os, sys, tempfile
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "engine"))
import marketdata as md

DIR = ROOT / "CFD data/OHLCV/USTEC"
IC_PATH = DIR / "USTEC_1m_icmarkets.csv"
MQ_PATH = DIR / "USTEC_1m_metaquotes.csv"
OUT = DIR / "USTEC_1m_composite.csv"
AUDIT = DIR / "USTEC_1m_composite.sources.json"
IC_LABEL, MQ_LABEL = "USTEC_ICMarkets", "USTEC_MetaQuotes"
HEADER = ",".join(md.SCHEMA)


def iter_lines(path: Path):
    with path.open("r", encoding="utf-8", newline="") as fh:
        head = fh.readline().rstrip("\r\n")
        if head != HEADER:
            raise ValueError(f"unexpected header in {path}: {head!r}")
        for line in fh:
            line = line.rstrip("\r\n")
            if line:
                yield line


def relabel(line: str, old: str, new: str) -> str:
    if not line.endswith("," + old):
        raise ValueError(f"unexpected contract column: {line[-40:]!r}")
    return line[: -len(old)] + new


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    args = ap.parse_args(argv)

    if not IC_PATH.exists() or not MQ_PATH.exists():
        raise SystemExit("missing IC or MetaQuotes source CSV")
    ic_sha, mq_sha = md.sha256(IC_PATH), md.sha256(MQ_PATH)

    mq_first = next(iter_lines(MQ_PATH)).split(",", 1)[0]
    if not mq_first.endswith("Z"):
        raise ValueError(f"bad MetaQuotes first stamp: {mq_first}")
    boundary = mq_first

    # Pass 1: count rows, validate prefix/suffix timestamps, measure overlap.
    ic_rows_total = ic_kept = 0
    prev_ts = None
    ic_first = ic_last_kept = None
    for line in iter_lines(IC_PATH):
        ic_rows_total += 1
        ts = line.split(",", 1)[0]
        if ic_first is None:
            ic_first = ts
        if prev_ts is not None and ts <= prev_ts:
            raise ValueError(f"IC timestamps unordered/duplicate at {ts}")
        prev_ts = ts
        if ts < boundary:
            ic_last_kept = ts
            ic_kept += 1
    ic_last_any = prev_ts
    if ic_last_kept is None:
        raise ValueError("no IC rows before MetaQuotes boundary")

    mq_rows = 0
    prev_ts = None
    for line in iter_lines(MQ_PATH):
        mq_rows += 1
        ts = line.split(",", 1)[0]
        if prev_ts is not None and ts <= prev_ts:
            raise ValueError(f"MetaQuotes timestamps unordered/duplicate at {ts}")
        prev_ts = ts
    mq_last = prev_ts

    seam_prev = pd.Timestamp(ic_last_kept)
    seam_next = pd.Timestamp(boundary)
    if seam_next - seam_prev != pd.Timedelta(minutes=1):
        raise ValueError(f"seam not contiguous: {ic_last_kept} -> {boundary}")

    # Overlap comparison (diagnostic only; discarded from the composite).
    ic_ov = []
    for chunk in pd.read_csv(IC_PATH, usecols=["ts_utc", "open", "high", "low", "close", "volume"], chunksize=500_000):
        ic_ov.append(chunk[chunk.ts_utc >= boundary])
    ic_ov = pd.concat(ic_ov, ignore_index=True)
    mq = pd.read_csv(MQ_PATH, usecols=["ts_utc", "open", "high", "low", "close", "volume"])
    m = mq.merge(ic_ov, on="ts_utc", suffixes=("_mq", "_ic"))
    overlap = dict(
        common_minutes=int(len(m)),
        ic_only_minutes=int(len(ic_ov) - len(m)),
        mq_only_minutes=int(len(mq) - len(m)),
        ts_ny_equal=True if len(m) else None,
    )
    if len(m):
        d = (m["close_mq"] - m["close_ic"]).abs().to_numpy()
        overlap.update(
            close_exact=int((d <= 1e-9).sum()),
            close_median_abs=float(np.median(d)),
            close_p95_abs=float(np.quantile(d, 0.95)),
            volume_exact=int((m.volume_mq == m.volume_ic).sum()),
        )
    del ic_ov, mq, m

    # Pass 2: stage composite.
    out = OUT
    fd, tmp = tempfile.mkstemp(dir=out.parent, suffix=".stage")
    os.close(fd)
    stage = Path(tmp)
    kept = 0
    try:
        with stage.open("w", encoding="utf-8", newline="") as fh:
            fh.write(HEADER + "\n")
            for line in iter_lines(IC_PATH):
                if line.split(",", 1)[0] < boundary:
                    fh.write(relabel(line, "USTEC", IC_LABEL) + "\n")
                    kept += 1
            for line in iter_lines(MQ_PATH):
                fh.write(relabel(line, "USTEC", MQ_LABEL) + "\n")
                kept += 1
        if kept != ic_kept + mq_rows:
            raise ValueError(f"row count mismatch: wrote {kept}")

        # Full chunked validation of the staged file.
        prev_last = None
        first = last = None
        for chunk in pd.read_csv(stage, chunksize=400_000, dtype={"ts_utc": str, "ts_ny": str}):
            md.validate(chunk, min_year=2012)
            if prev_last is not None and chunk.ts_utc.iloc[0] <= prev_last:
                raise ValueError("staged composite not strictly increasing across chunks")
            prev_last = chunk.ts_utc.iloc[-1]
            first = first or chunk.ts_utc.iloc[0]
            last = prev_last
            labels = set(chunk.contract.unique())
            if not labels <= {IC_LABEL, MQ_LABEL}:
                raise ValueError(f"unexpected contract labels: {labels}")
        sha = md.sha256(stage)

        audit = dict(
            symbol="USTEC",
            kind="cfd",
            composite_rule="IC Markets prefix (ts_utc < first MetaQuotes bar) + MetaQuotes-Demo suffix from that instant; no overlap, no gap, no price adjustment, no averaging",
            seam_last_ic_utc=ic_last_kept,
            seam_first_mq_utc=boundary,
            seam_contiguous=True,
            contract_labels={IC_LABEL: "ICMarketsSC-Demo 2012-08-05 -> seam", MQ_LABEL: "MetaQuotes-Demo seam -> tail"},
            ic_source=dict(path=str(IC_PATH.relative_to(ROOT)), sha256=ic_sha, rows_total=ic_rows_total, rows_kept=ic_kept),
            mq_source=dict(path=str(MQ_PATH.relative_to(ROOT)), sha256=mq_sha, rows=mq_rows, first_utc=boundary, last_utc=mq_last),
            discarded_overlap=overlap,
            rows=kept,
            first_utc=first,
            last_utc=last,
            sha256=sha,
            volume_note="CFD tick volume (provider tick count), not exchange-traded volume",
            built_utc=datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            reversal="drop suffix rows labelled USTEC_MetaQuotes (or prefix rows labelled USTEC_ICMarkets); both source CSVs remain unchanged on disk",
        )
        print(json.dumps({k: v for k, v in audit.items() if k != "discarded_overlap"}, indent=1))
        print("overlap:", json.dumps(overlap))
        if not args.write:
            print("dry run; staged:", stage)
            return 0

        backup = md.publish_staged(stage, out)
        if md.sha256(out) != sha:
            raise SystemExit("published hash mismatch")
        audit["predecessor_backup"] = backup
        md.atomic_json(AUDIT, audit)

        # Preserve MetaQuotes entry under its own key, register IC original, then
        # make USTEC the composite.
        index = json.loads(md.INDEX.read_text(encoding="utf-8"))
        datasets = index["datasets"]
        mq_entry = dict(datasets["USTEC"])
        mq_entry["symbol"] = "USTEC_MetaQuotes"
        datasets["USTEC_MetaQuotes"] = mq_entry
        ic_entry = dict(datasets["USTEC_ICMarkets"])
        ic_entry.update(rows=int(ic_rows_total), first_utc=ic_first, last_utc=ic_last_any)
        datasets["USTEC_ICMarkets"] = ic_entry
        md.atomic_json(md.INDEX, index)
        small = pd.DataFrame({"ts_utc": [first, last], "contract": [IC_LABEL, MQ_LABEL]})
        entry = md.register(
            "USTEC", out, source="ICMarketsSC-Demo+MetaQuotes-Demo", kind="cfd",
            origin="Composite: IC Markets 2012-08-05 -> 2022-07-06T09:38Z + MetaQuotes-Demo 2022-07-06T09:39Z -> tail; bid OHLC + tick volume",
            roll_rule="none (single CFD symbol; seam at first MetaQuotes bar)",
            rows=kept, frame=small, contracts=[IC_LABEL, MQ_LABEL],
            timezone_rule="true UTC per source (server wall = NY+7h); America/New_York derived",
            audit_path=str(AUDIT.relative_to(ROOT)), audit_sha256=md.sha256(AUDIT),
            seam_last_ic_utc=ic_last_kept, seam_first_mq_utc=boundary,
            source_files=dict(icmarkets=ic_sha, metaquotes=mq_sha),
            volume_note="CFD tick volume, not exchange-traded volume",
        )
        md.journal("build_ustec_composite", symbol="USTEC", rows=kept, first_utc=first, last_utc=last,
                   sha256=sha, path=str(out), seam_first_mq_utc=boundary, audit_path=str(AUDIT),
                   predecessor_backup=backup)
        print(json.dumps(entry, indent=1))
        return 0
    finally:
        stage.unlink(missing_ok=True)


if __name__ == "__main__":
    raise SystemExit(main())
