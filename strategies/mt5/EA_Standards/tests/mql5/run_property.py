#!/usr/bin/env python3
"""Run the clock property / mutation / journal / rung tests unattended.

Copies the canonical CLK_CORE.mqh and CLK_ADAPTER.mqh plus ClkProperty.mq5 into a throwaway folder under
MQL5\\Experts, compiles, runs one short tester pass, prints the CASE rows, then builds a second variant with
CLK_TEST_IGNORE_PROFILE to prove the profile rung is what answered in the first one.

Safety rules learned the hard way:
  * refuses to start while any terminal64.exe is running (two instances corrupt config\\accounts.dat);
  * backs up and restores Common\\Files\\clock_profile_*.txt and clock_journal_*.txt, because the test plants
    and deletes state that live EAs share;
  * watches every tester agent log, not just Agent-...-3000.

  python run_property.py [--keep]
"""
import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
STD = os.path.dirname(os.path.dirname(HERE))
MQL5 = r"C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\MQL5"
TESTER = os.path.join(MQL5, "Profiles", "Tester")
AGENTS = r"C:\Users\Administrator\AppData\Roaming\MetaQuotes\Tester\D0E8209F77C8CF37AD8BF550E51FF075"
ME = r"C:\Program Files\MetaTrader 5\MetaEditor64.exe"
TERM = r"C:\Program Files\MetaTrader 5\terminal64.exe"
WORK = os.path.join(MQL5, "Experts", "_ClkProperty")
COMMON = r"C:\Users\Administrator\AppData\Roaming\MetaQuotes\Terminal\Common\Files"
BACKUP = os.path.join(os.path.dirname(HERE), "_state_backup")

INI = """[Tester]
Expert=_ClkProperty\\ClkProperty.ex5
Symbol={symbol}
Period=M15
Optimization=0
Model=2
FromDate=2024.01.02
ToDate=2024.01.10
ForwardMode=0
Deposit=10000
Currency=USD
ProfitInPips=0
Leverage=100
ExecutionMode=0
Visual=0
ShutdownTerminal=1
Report=clk_property.htm
ReplaceReport=1

"""


def terminals_running():
    out = subprocess.run(["tasklist", "/FI", "IMAGENAME eq terminal64.exe"], capture_output=True, text=True).stdout
    return max(0, out.count("terminal64.exe") - 1)


def agent_logs():
    return sorted(glob.glob(os.path.join(AGENTS, "Agent-*", "logs", "*.log")))


def prep(define=None):
    if os.path.isdir(WORK):
        shutil.rmtree(WORK)
    os.makedirs(WORK)
    for name in ("CLK_CORE.mqh", "CLK_ADAPTER.mqh"):
        shutil.copy2(os.path.join(STD, name), os.path.join(WORK, name))
    src = open(os.path.join(HERE, "ClkProperty.mq5"), encoding="utf-8").read()
    src = src.replace('#include "../../CLK_CORE.mqh"', '#include "CLK_CORE.mqh"')
    src = src.replace('#include "../../CLK_ADAPTER.mqh"', '#include "CLK_ADAPTER.mqh"')
    if define:
        src = define + "\n" + src
    open(os.path.join(WORK, "ClkProperty.mq5"), "w", encoding="utf-8").write(src)


def compile_ea():
    log = os.path.join(WORK, "compile.log")
    src = os.path.join(WORK, "ClkProperty.mq5")
    subprocess.run([ME, "/compile:" + src, "/inc:" + MQL5, "/log:" + log], capture_output=True, timeout=1200)
    text = open(log, "rb").read().decode("utf-16-le", errors="ignore")
    for line in text.splitlines():
        if "Result:" in line or "error" in line.lower():
            print("   " + line.strip()[:140])
    return "0 errors" in text


def backup_state():
    os.makedirs(BACKUP, exist_ok=True)
    saved = []
    for pat in ("clock_profile_*.txt", "clock_journal_*.txt"):
        for f in glob.glob(os.path.join(COMMON, pat)):
            dst = os.path.join(BACKUP, os.path.basename(f))
            shutil.copy2(f, dst)
            saved.append(dst)
    return saved


def restore_state(saved):
    for f in glob.glob(os.path.join(COMMON, "clock_profile_*.txt")) + glob.glob(os.path.join(COMMON, "clock_journal_*.txt")):
        os.remove(f)
    for f in saved:
        shutil.copy2(f, os.path.join(COMMON, os.path.basename(f)))
    shutil.rmtree(BACKUP, ignore_errors=True)


def run_once(symbol):
    ini = os.path.join(TESTER, "CLK_PROPERTY.ini")
    open(ini, "w", encoding="utf-8", newline="").write(INI.format(symbol=symbol))
    before = {f: os.path.getsize(f) for f in agent_logs()}
    subprocess.run([TERM, "/config:" + ini], capture_output=True, timeout=3600)
    time.sleep(8)
    seen, text = set(), ""
    for f in agent_logs():
        raw = open(f, "rb").read()[before.get(f, 0):]
        if not raw or raw in seen:
            continue
        seen.add(raw)
        text += raw.decode("utf-16-le", errors="ignore").replace("\x00", "")
    return text


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--keep", action="store_true")
    ap.add_argument("--symbol", default="XAUUSD")
    args = ap.parse_args()

    running = terminals_running()
    if running:
        print(f"REFUSED {running} terminal64.exe running; two instances corrupt accounts.dat")
        return 3

    saved = backup_state()
    failures = 0
    try:
        sources = {}
        for variant, define in (("DEFAULT", None), ("IGNORE_PROFILE", "#define CLK_TEST_IGNORE_PROFILE")):
            print(f"== variant {variant}")
            prep(define)
            if not compile_ea():
                print("   COMPILE FAILED")
                failures += 1
                continue
            text = run_once(args.symbol)
            for line in text.splitlines():
                if re.search(r"CASE \w+|RESULT tests_failed|CLK_PROPERTY|CLK_EA |CLK_LEARNED|CLK_GAVE_UP|CLK_GIVE_UP", line):
                    print("   " + line.split("\t")[-1].strip()[:150])
            m = re.findall(r"RESULT tests_failed=(\d+)", text)
            if m and int(m[-1]):
                failures += int(m[-1])
            src = re.findall(r"CLK_EA \S+ symbol=\S+ clock=[^\n]*?source=(\S+)", text)
            sources[variant] = src[-1] if src else "?"
        print(f"== sources {sources}")
        if sources.get("DEFAULT") == sources.get("IGNORE_PROFILE"):
            print("   RUNG CASE FAIL: disabling the profile rung did not change the resolved source")
            failures += 1
        else:
            print("   RUNG CASE PASS: the profile rung is load-bearing")
    finally:
        restore_state(saved)
        if not args.keep:
            shutil.rmtree(WORK, ignore_errors=True)
    print(f"TOTAL FAILURES: {failures}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
