"""MT5 runner: headless compile and Strategy Tester launch, plus report parsing.

The rule this module encodes (learned the hard way): the process exit code is not evidence.
A compile is proven by the `Result:` line of the MetaEditor log; a backtest is proven by the
tester agent log and the EA's own export, never by the HTML report summary alone.
"""

from __future__ import annotations

import configparser
import glob
import hashlib
import os
from pathlib import Path
import re
import subprocess
import time

ME = r"C:\Program Files\MetaTrader 5\MetaEditor64.exe"
TERMINAL = r"C:\Program Files\MetaTrader 5\terminal64.exe"


def _strip_nul(text: str) -> str:
    return text.replace("\x00", "")


def compile_ea(source, *, mql5_root, log_path, metaeditor=ME, timeout=600):
    """Compile one .mq5. Returns {'ok': bool, 'result': str, 'errors': [...], 'warnings': [...]}."""
    if os.path.exists(log_path):
        os.remove(log_path)
    bat = os.path.join(os.path.dirname(log_path), "_mt5_compile.bat")
    with open(bat, "w", encoding="ascii") as fh:
        fh.write("@echo off\r\n")
        fh.write(f'"{metaeditor}" /compile:"{source}" /inc:"{mql5_root}" /log:"{log_path}"\r\n')
    subprocess.run(["cmd.exe", "/c", bat], capture_output=True, timeout=timeout)
    if not os.path.exists(log_path):
        return {"ok": False, "result": "NO LOG", "errors": [], "warnings": []}
    raw = open(log_path, "rb").read()
    try:
        text = raw.decode("utf-16-le")
    except UnicodeDecodeError:
        text = raw.decode("utf-8", errors="replace")
    text = _strip_nul(text)
    result = next((l.strip() for l in text.splitlines() if l.strip().startswith("Result:")), "NO RESULT LINE")
    errors = [l.strip() for l in text.splitlines() if ": error" in l]
    warnings = [l.strip() for l in text.splitlines() if ": warning" in l]
    return {"ok": " 0 errors" in result, "result": result, "errors": errors, "warnings": warnings}


def write_ini(path, *, expert, symbol, period="M1", model=1, date_from, date_to, inputs=None,
              deposit=10000, visual=0, shutdown=True, tester_profiles=None):
    """Write a tester config. Pass explicit inputs and the portable Profiles/Tester directory for reproducible runs.

    MT5 ignores [TesterInputs] on file launches and may load the last-used <EA>.set instead.
    An explicit, content-addressed preset avoids both that fallback and overwriting saved presets.
    With inputs=None MT5 uses its normal interactive/default input selection.
    """
    cp = configparser.ConfigParser()
    cp.optionxform = str
    cp["Charts"] = {"ProfileLast": "Default"}
    cp["Experts"] = {"Enabled": "0", "AllowLiveTrading": "0", "AllowDllImport": "0"}
    cp["Tester"] = {
        "Expert": expert, "Symbol": symbol, "Period": period, "Model": str(model),
        "Optimization": "0", "FromDate": date_from, "ToDate": date_to, "ForwardMode": "0",
        "Deposit": str(deposit), "Currency": "USD", "Leverage": "100", "ExecutionMode": "0",
        "Visual": str(visual), "ShutdownTerminal": "1" if shutdown else "0",
        "Report": "", "ReplaceReport": "1",
    }
    if inputs is not None:
        if not inputs or tester_profiles is None:
            raise ValueError("explicit inputs require a non-empty mapping and a tester_profiles directory")
        values = []
        for key, value in sorted(inputs.items()):
            value = str(value).lower() if isinstance(value, bool) else str(value)
            if not re.fullmatch(r"[A-Za-z_]\w*", key, re.ASCII) or any(c in value for c in "\r\n\0") or "||" in value:
                raise ValueError(f"invalid tester input: {key!r}")
            values.append(f"{key}={value}\r\n")
        content = "".join(values).encode("utf-16")  # MT5 .set files are UTF-16LE with a BOM.
        digest = hashlib.sha256(expert.encode("utf-8") + b"\0" + content).hexdigest()[:20]
        preset = Path(tester_profiles) / f"mt5_run_{digest}.set"
        try:
            with preset.open("xb") as f:
                f.write(content)
        except FileExistsError:
            if preset.read_bytes() != content:
                raise ValueError(f"tester preset content does not match its name: {preset}") from None
        cp["Tester"]["ExpertParameters"] = preset.name
    with open(path, "w", encoding="ascii", newline="") as fh:
        for section in cp.sections():
            fh.write(f"[{section}]\r\n")
            for k, v in cp[section].items():
                fh.write(f"{k}={v}\r\n")
    return path


def run_tester(ini, *, terminal=TERMINAL, timeout=3600):
    """Run the terminal unattended. The terminal must not already be running."""
    t0 = time.time()
    proc = subprocess.run([terminal, "/config:" + ini], capture_output=True, timeout=timeout)
    return {"exit": proc.returncode, "seconds": round(time.time() - t0, 1)}


def agent_log_lines(tester_root, *, since, prefixes=("CLK_", "PARITY", "LEDGER")):
    """Read the tester agent log written after `since` (epoch seconds), NUL-safe, last run only."""
    rows = []
    for path in sorted(glob.glob(os.path.join(tester_root, "*", "Agent-*", "logs", "*.log"))):
        if os.path.getmtime(path) < since:
            continue
        text = _strip_nul(open(path, "rb").read().decode("utf-16-le", errors="ignore"))
        for line in text.splitlines():
            for p in prefixes:
                i = line.find(p)
                if i >= 0:
                    rows.append(line[i:].strip())
                    break
    return rows


_NUM = re.compile(r"[-+]?\d[\d\s.,]*")


def parse_report_number(html, label):
    """Pull one statistic out of an MT5 HTML report. Presentation only: the EA export is the ledger."""
    m = re.search(re.escape(label) + r"</td>\s*<td[^>]*>\s*([^<]+)", html)
    if not m:
        return None
    raw = m.group(1).strip().replace("\xa0", " ")
    digits = re.sub(r"[^\d,.\-]", "", raw).replace(" ", "")
    if not digits:
        return None
    if "," in digits and "." in digits:
        digits = digits.replace(",", "")
    else:
        digits = digits.replace(",", ".")
    try:
        return float(digits)
    except ValueError:
        return None
