#!/usr/bin/env python3
"""Verify an EA folder uses the standard clock and only the standard clock.

  python clk_verify.py <ea_dir>

Checks (every failure is printed with file:line; exit code 1 if any):
  1. StrategyEngine.mqh carries CLK-CORE and ExecutionRuntime.mqh carries CLK-ADAPTER, byte-identical to the canonical files.
  2. ZERO CONFIGURATION: the EA exposes no clock input at all. ClockMode, ManualDstRule, ManualBaseMinutes,
     TesterClockAnchor and ClockEvidenceSymbol must not appear as inputs anywhere in the EA's sources.
  3. No legacy clock engine remains outside the blocks (see LEGACY below; extend the list when you meet a new variant).
  4. No second clock arithmetic: raw hour constants applied to TimeGMT/TimeCurrent/TimeTradeServer, own DST tables,
     StructToTime NY math, etc. These are reported as SUSPECT for human/agent review (heuristic, not proof)."""
import os, re, sys

std = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
if len(sys.argv) != 2:
    sys.exit(__doc__)
ea = sys.argv[1]
bad = 0


def canon(name):
    return open(os.path.join(std, name), encoding='utf-8').read().rstrip('\n') + '\n'


def blk(src, tag):
    m = re.search(r'// ===== ' + tag + r' [0-9.]+ BEGIN.*?// ===== ' + tag + r' [0-9.]+ END[^\n]*\n', src, re.S)
    return m


files = {f: open(os.path.join(ea, f), encoding='utf-8', errors='replace').read()
         for f in os.listdir(ea) if f.endswith(('.mq5', '.mqh'))}

for fname, canon_name, tag in [('StrategyEngine.mqh', 'CLK_CORE.mqh', 'CLK-CORE'),
                               ('ExecutionRuntime.mqh', 'CLK_ADAPTER.mqh', 'CLK-ADAPTER')]:
    src = files.get(fname)
    if src is None:
        print(f'FAIL  {fname} not found'); bad += 1; continue
    m = blk(src, tag)
    if not m:
        print(f'FAIL  {fname}: {tag} block missing'); bad += 1
    elif m.group(0) != canon(canon_name):
        print(f'FAIL  {fname}: {tag} block differs from {canon_name} (re-run clk_splice.py; never hand-edit the block)'); bad += 1
    else:
        print(f'ok    {fname}: {tag} identical to standard')
    if fname == 'ExecutionRuntime.mqh' and m:
        # Regression: the chart symbol cannot be marked dead, even when it also appears in the FX list.
        # Counting it here keeps live > 0 forever and prevents the server-wide exhaustion memo.
        count = re.search(r'int\s+cands\s*=\s*0\s*,\s*live\s*=\s*0\s*;(.*?)if\s*\(\s*cands',
                          m.group(0), re.S)
        before_increment = count.group(1).split('cands++', 1)[0] if count else ''
        skip_chart = re.search(r'if\s*\([^;{}]*\bc\s*==\s*_Symbol[^;{}]*\)\s*continue\s*;',
                               before_increment)
        if not count or not skip_chart:
            print('FAIL  ExecutionRuntime.mqh: reference exhaustion counts the traded symbol; '
                  'exclude _Symbol before incrementing cands/live')
            bad += 1
        if re.search(r'\bSymbolSelect\s*\([^,\n]+,\s*true\s*\)', m.group(0)):
            print('FAIL  ExecutionRuntime.mqh: clock adapter selects an extra Market Watch symbol')
            bad += 1
        builder = re.search(r'void ClkBuildEvidenceRefs\([^\n]*\)\s*\{(.*?)\n\}', m.group(0), re.S)
        if not builder or re.search(r'\b(SymbolsTotal|SymbolName)\s*\(', builder.group(1)):
            print('FAIL  ExecutionRuntime.mqh: clock reference builder enumerates a symbol catalogue')
            bad += 1

CLOCK_INPUTS = ('ClockMode', 'ManualDstRule', 'ManualBaseMinutes', 'TesterClockAnchor', 'ClockEvidenceSymbol')
for fname in sorted(files):
    for i, line in enumerate(files[fname].splitlines(), 1):
        if re.search(r'\binput\b', line) and any(re.search(r'\b' + n + r'\b', line) for n in CLOCK_INPUTS):
            print(f'FAIL  {fname}:{i}: user-facing clock input (the clock configures itself): {line.strip()[:110]}')
            bad += 1

LEGACY = [r'\bServerToNY\b', r'\bNYLocalToServer\b', r'\bServerNYOffsetSec\b', r'\bNYUTCOffsetSec\b', r'\bTesterWeekAnchor\w*', r'\bORB_TESTER_DEFAULT\w*',
          r'\bTc(Clock|Server|NY|UTC|Broker|UTCToServer)\w*', r'\bTC_(IC|FIXED|NY)\w*', r'\bFixedBrokerUTCMinutes\b', r'\bBrokerClock\b', r'\bBrokerOffset\w*',
          r'\bServerOffset\w*', r'\bGmtOffset\w*', r'\bUseDST\b', r'\bDSTAuto\w*', r'\bIsDST\w*', r'\b\w*(Dst|DST)(Start|End|Begin)\w*']
SUSPECT = [r'\bTimeGMT\s*\(', r'\bTimeGMTOffset\s*\(', r'\bTimeDaylightSavings\s*\(', r'\bTimeToStruct\b.*\bhour\b', r'(3600|60\s*\*\s*60)\s*\*\s*\d+', r'\b\d+\s*\*\s*(3600|60\s*\*\s*60)\b',
           r'\bNewYork\b|\bNY_?(OFFSET|TIME)\w*', r'\bUTC\s*[+-]\s*\d', r'\bGMT\s*[+-]\s*\d']
for fname, src in files.items():
    body = src
    for tag in ('CLK-CORE', 'CLK-ADAPTER'):
        m = blk(body, tag)
        if m:
            body = body.replace(m.group(0), '\n' * m.group(0).count('\n'))   # blank the block, keep line numbers
    for i, line in enumerate(body.splitlines(), 1):
        code = line.split('//')[0]
        for pat in LEGACY:
            if re.search(pat, code):
                print(f'FAIL  {fname}:{i}: legacy clock engine: {line.strip()[:110]}'); bad += 1; break
        else:
            for pat in SUSPECT:
                if re.search(pat, code):
                    print(f'SUSPECT {fname}:{i}: {line.strip()[:110]}'); break
# The machine-wide journal slot means only ONE EA prints the clock per decision; an EA's own log still has to
# be able to prove which clock it used, so every copy of the adapter must carry the per-EA announcement line.
for fname, src in files.items():
    if fname == 'ExecutionRuntime.mqh' and 'CLK_EA' not in src:
        print("FAIL  ExecutionRuntime.mqh: adapter has no CLK_EA line - an EA log could not prove its clock"); bad += 1

print('RESULT:', 'FAIL' if bad else 'PASS', f'({bad} failure(s); SUSPECT lines need review)')
sys.exit(1 if bad else 0)
