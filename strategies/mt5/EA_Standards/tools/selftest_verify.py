"""Ban environment reads inside self-tests.

A self-test must prove arithmetic, never the machine it happens to run on. Reading the clock, the chart symbol
or the account inside a `*SelfTest` makes the test pass on one broker and fail on the next - which is exactly
what happened when seven EAs asserted this broker's US-DST offset.

Allowed: pure helpers that take their inputs as arguments (ClkUtcToServer, ClkDstDelta, ...).
Banned:  TimeCurrent TimeGMT TimeLocal TimeTradeServer MQLInfoInteger
         _Symbol _Period Symbol() Period() PeriodSeconds() ChartID() Digits() Point()
         SymbolInfo* AccountInfo* AccountCurrency() TerminalInfo*
         MathRand MathSrand

Usage:  python selftest_verify.py <file.mq5|file.mqh> [...]      exit 1 on any violation
"""
from __future__ import annotations

import re
import sys

BANNED = [
    r"\bTimeCurrent\s*\(", r"\bTimeGMT\s*\(", r"\bTimeLocal\s*\(", r"\bTimeTradeServer\s*\(",
    r"\b_Symbol\b", r"\b_Period\b", r"\bSymbol\s*\(", r"\bPeriod\s*\(", r"\bPeriodSeconds\s*\(",
    r"\bChartID\s*\(", r"\bDigits\s*\(", r"\bPoint\s*\(", r"\bSymbolInfo[A-Za-z]*\s*\(",
    r"\bAccountInfo[A-Za-z]*\s*\(", r"\bAccountCurrency\s*\(", r"\bTerminalInfo[A-Za-z]*\s*\(",
    r"\bMathRand\s*\(", r"\bMathSrand\s*\(", r"\bMQLInfoInteger\s*\(",
]
BANNED_RE = [re.compile(p) for p in BANNED]


def function_bodies(text: str, name_pattern: str):
    """Yield (name, body) for each function whose name matches, via brace counting."""
    for m in re.finditer(name_pattern, text):
        start = text.find("{", m.end())
        if start < 0:
            continue
        depth, i = 0, start
        while i < len(text):
            c = text[i]
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    yield m.group(0).split()[-1], text[start:i + 1], text[:m.start()].count("\n") + 1
                    break
            i += 1


def check(path: str) -> int:
    text = open(path, encoding="utf-8-sig", errors="ignore").read()
    bad = 0
    for name, body, line in function_bodies(text, r"\b(?:bool|void|int)\s+\w*SelfTest\w*\s*\("):
        for rx in BANNED_RE:
            for m in rx.finditer(body):
                bad += 1
                where = line + body[:m.start()].count("\n")
                print(f"BANNED READ {path}:{where} in {name}(): {m.group(0)}")
    return bad


def main(paths) -> int:
    total = 0
    for p in paths:
        total += check(p)
    print(f"self-test environment reads: {total}")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
