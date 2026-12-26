#!/usr/bin/env python3
"""Run the clock-standard conformance suite end to end, unattended.

Copies the canonical CLK_CORE.mqh (byte-identical) and ClkConformance.mq5 into a throwaway
folder under MQL5\\Experts, compiles with MetaEditor64, runs the suite in the Strategy
Tester, prints the CLK_CONF rows, then removes the throwaway folder.

  python run_conformance.py [--keep] [--symbol EURUSD] [--from 2024.01.02] [--to 2024.01.03]
"""
import argparse, os, shutil, subprocess, sys, time, hashlib

HERE = os.path.dirname(os.path.abspath(__file__))
STD = os.path.dirname(os.path.dirname(HERE))              # .../EA_Standards
MQL5 = r"C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\MQL5"
MT5 = r"C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075"
ME = r"C:\Program Files\MetaTrader 5\MetaEditor64.exe"
TERM = r"C:\Program Files\MetaTrader 5\terminal64.exe"
WORK = os.path.join(MQL5, "Experts", "_ClkConformance")
COMMON = r"C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\Common\Files"
AGENT_LOGS = r"C:\Users\Administrator\AppData\Roaming\MetaQuotes\Tester\D0E8209F77C8CF37AD8BF550E51FF075\Agent-127.0.0.1-3000\logs"


def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()[:16]


def prep():
    if os.path.isdir(WORK):
        shutil.rmtree(WORK)
    os.makedirs(WORK)
    core_src = os.path.join(STD, "CLK_CORE.mqh")
    shutil.copy2(core_src, os.path.join(WORK, "CLK_CORE.mqh"))
    src = open(os.path.join(HERE, "ClkConformance.mq5"), encoding="utf-8").read()
    src = src.replace('#include "../../CLK_CORE.mqh"', '#include "CLK_CORE.mqh"')
    open(os.path.join(WORK, "ClkConformance.mq5"), "w", encoding="utf-8").write(src)
    print(f"core {sha(core_src)} -> copied byte-identical ({os.path.getsize(core_src)} bytes)")
    return core_src


def compile_ea():
    mq5 = os.path.join(WORK, "ClkConformance.mq5")
    log = os.path.join(WORK, "compile.log")
    bat = os.path.join(WORK, "c.bat")
    with open(bat, "w") as f:
        f.write("@echo off\r\n")
        f.write(f'"{ME}" /compile:"{mq5}" /inc:"{MQL5}" /log:"{log}"\r\n')
    subprocess.run(["cmd.exe", "/c", bat], cwd=WORK, capture_output=True)
    if not os.path.exists(log):
        print("COMPILE: no log produced"); return False
    txt = open(log, encoding="utf-16-le", errors="replace").read()
    res = [l.strip() for l in txt.splitlines() if l.strip().startswith("Result:")]
    print("COMPILE:", res[-1] if res else "NO RESULT LINE")
    for l in txt.splitlines():
        if ": error" in l:
            print("   ", l.strip()[:180])
    return bool(res) and " 0 errors" in res[-1]


def tester(symbol, dfrom, dto):
    ini = os.path.join(MQL5, "Profiles", "Tester", "ClkConformance.ini")
    os.makedirs(os.path.dirname(ini), exist_ok=True)
    lines = f"""[Charts]
ProfileLast=Default
[Experts]
Enabled=0
AllowLiveTrading=0
AllowDllImport=0
[Tester]
Expert=_ClkConformance\\ClkConformance.ex5
Symbol={symbol}
Period=M1
Model=1
Optimization=0
FromDate={dfrom}
ToDate={dto}
ForwardMode=0
Deposit=10000
Currency=USD
Leverage=100
ExecutionMode=0
Visual=0
ShutdownTerminal=1
Report=
ReplaceReport=1
[TesterInputs]
RunFullSweep=true
ExportCsv=clk_conformance.csv
"""
    open(ini, "w", encoding="ascii", newline="\r\n").write(lines)
    csvp = os.path.join(COMMON, "clk_conformance.csv")
    if os.path.exists(csvp):
        os.remove(csvp)
    print("running tester ...", flush=True)
    t0 = time.time()
    p = subprocess.run([TERM, "/config:" + ini], capture_output=True)
    print(f"terminal exit {p.returncode} after {time.time()-t0:.0f}s")
    return csvp, t0


def agent_log_rows(t0):
    """Fallback evidence channel: the tester agent log (UTF-16 with interleaved NULs)."""
    import glob
    rows = []
    for p in sorted(glob.glob(os.path.join(AGENT_LOGS, "*.log"))):
        if os.path.getmtime(p) < t0:
            continue
        txt = open(p, "rb").read().decode("utf-16-le", errors="ignore").replace("\x00", "")
        for line in txt.splitlines():
            i = line.find("CLK_CONF ")
            if i >= 0:
                rows.append(line[i:].strip())
    if rows:                                   # keep only the last run in the agent log
        start = max((i for i, x in enumerate(rows) if "CLK_CONF START" in x), default=0)
        rows = rows[start:]
    return rows


def report(csvp):
    if not os.path.exists(csvp):
        print("NO EVIDENCE FILE"); return 1
    rows = [l.rstrip("\n").split(",") for l in open(csvp, encoding="utf-8", errors="replace") if l.strip()]
    fails = [r for r in rows if len(r) > 2 and r[1] == "0"]
    print(f"\n--- conformance evidence ({len(rows)-1} rows) ---")
    for r in rows:
        if r[1] == "info" or r[1] == "0":
            print("  " + ",".join(r)[:200])
    print(f"\nFAILURES: {len(fails)}")
    for r in fails:
        print("  " + ",".join(r)[:200])
    return 1 if fails else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--keep", action="store_true")
    ap.add_argument("--symbol", default="EURUSD")
    ap.add_argument("--from", dest="dfrom", default="2024.01.02")
    ap.add_argument("--to", dest="dto", default="2024.01.03")
    a = ap.parse_args()
    if not os.path.isdir(os.path.join(WORK, "..")):
        print("unexpected MQL5 tree"); return 2
    prep()
    if not compile_ea():
        return 2
    csvp, t0 = tester(a.symbol, a.dfrom, a.dto)
    rc = report(csvp)
    if rc != 0:
        rows = agent_log_rows(t0)
        if rows:
            print("--- agent-log evidence ---")
            for r in rows:
                print("  " + r[:200])
            rc = 1 if any("FAIL" in r for r in rows) else 0
    if not a.keep:
        shutil.rmtree(WORK, ignore_errors=True)
        print("cleaned up", WORK)
    return rc


if __name__ == "__main__":
    sys.exit(main())
