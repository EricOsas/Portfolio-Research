"""Verify canonical embedded news blocks, applicable inputs and numbered headers.

Structural checks are not broker/live acceptance. Run NewsGuardConformance.mq5 for
runtime fixture semantics, and compile every EA separately.
"""
from __future__ import annotations
import argparse
import re
from pathlib import Path

ROOT = Path(r'C:/Users/Administrator/AppData/Roaming/MetaQuotes/Terminal/D0E8209F77C8CF37AD8BF550E51FF075/MQL5/Experts')
STANDARD = Path(__file__).resolve().parent.parent
OBSOLETE = re.compile(r'\b(?:InpNewsCacheInTester|HistoricalNewsCsv|CustomNewsMinutesBefore|'
                      r'CustomNewsMinutesAfter|EnableNewsFilter|News_Block_Entries|'
                      r'News_Cost_Covered_BE|NewsCurrencies)\b')

def read(path):
    return path.read_text(encoding='utf-8-sig').replace('\r\n', '\n')

def marked(text, tag):
    pattern = rf'//[^\n]*{re.escape(tag)} BEGIN[^\n]*\n(.*?)\n//[^\n]*{re.escape(tag)} END[^\n]*'
    return re.findall(pattern, text, re.S)

def functions_in(code):
    """Small conservative call graph for global MQL event/helper functions."""
    masked = re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', code)
    functions = {}
    for match in re.finditer(r'\b(?:void|bool|int|long|ulong|double|string|datetime)\s+'
                             r'(\w+)\s*\([^;{}]*\)\s*\{', masked):
        start, depth, end = match.end(), 1, match.end()
        while end < len(masked) and depth:
            depth += (masked[end] == '{') - (masked[end] == '}')
            end += 1
        functions[match[1]] = masked[start:end - 1]
    return functions

def poll_from_tick(code):
    functions = functions_in(code)
    queue = [('OnTick',)]
    seen = set()
    while queue:
        trail = queue.pop(0)
        name = trail[-1]
        if name in seen: continue
        seen.add(name)
        calls = set(re.findall(r'\b(\w+)\s*\(', functions.get(name, '')))
        if 'NewsGuardPoll' in calls: return ' -> '.join(trail + ('NewsGuardPoll',))
        queue.extend(trail + (call,) for call in sorted(calls) if call in functions and call not in seen)
    return None

def verify(folder):
    errors = []
    files = [p for p in sorted(folder.iterdir()) if p.suffix in ('.mq5', '.mqh') and p.name != 'ADXPane.mq5']
    texts = [read(p) for p in files]
    combined = '\n'.join(texts)
    for tag, filename in [('NEWS-GUARD 2.0', 'NewsGuardCore.mqh'),
                          ('NEWS-VOCABULARY 2.0', 'NEWS_FEED_STANDARD.mqh')]:
        blocks = marked(combined, tag)
        if len(blocks) != 1 or blocks[0].strip() != read(STANDARD / filename).strip():
            errors.append(f'{tag}: missing, duplicate or noncanonical block')
    outside = combined
    for tag in ('NEWS-GUARD 2.0', 'NEWS-VOCABULARY 2.0'):
        for block in marked(outside, tag): outside = outside.replace(block, '')
    code = re.sub(r'/\*.*?\*/|//[^\n]*', '', outside, flags=re.S)
    if 'WebRequest(' in code or 'CalendarValueHistory(' in code:
        errors.append('calendar fetch outside canonical engine')
    if re.search(r'#include\s*[<"](?:NewsGuardCore|NEWS_FEED_STANDARD)\.mqh', outside):
        errors.append('external project news include')
    if OBSOLETE.search(code): errors.append('obsolete news input/control')
    if 'clock_profiles.csv' in code or re.search(r'\bClkProfileLookup\s*\(', code):
        errors.append('external clock registry dependency')
    trail = poll_from_tick(code)
    if trail: errors.append('network polling reachable from tick: ' + trail)
    canon = {}
    for line in read(STANDARD / 'NEWS_FEED_STANDARD.mqh').splitlines():
        match = re.match(r'// (input .*?\b(News_\w+)\s*=.*)', line)
        if match: canon[match[2]] = match[1].strip()
    inputs = []
    groups = []
    for text in texts:
        for line in text.splitlines():
            match = re.match(r'\s*input\s+group\s+"(.*?)"', line)
            if match and match[1].strip(): groups.append(match[1])
            if re.match(r'\s*input(?:\s|\()', line) and 'News_' in line:
                name = re.search(r'\b(News_\w+)\s*=', line)
                if not name or name[1] not in canon or line.strip() != canon[name[1]]:
                    errors.append('noncanonical news input: ' + line.strip())
                if name: inputs.append(name[1])
    for name in ('News_Impact', 'News_Window', 'News_Flatten_Before'):
        if inputs.count(name) != 1: errors.append(name + ': expected exactly one input')
    if len(inputs) != len(set(inputs)): errors.append('duplicate news input')
    if inputs != [name for name in canon if name in inputs]: errors.append('noncanonical news input order')
    pending = folder.name in ('1. X9', '2. RBE', '3. TokyoCoil')
    amendments = folder.name not in ('5. GotobiFix', '1. VaultBreak', '8. NoiseBandMomentum',
                                    '4. NQPrecisionBot', '5. OpeningShockContinuation', '6. SigmaBreakout')
    if ('News_Cancel_Pending' in inputs) != pending: errors.append('pending input mismatches EA capability')
    if ('News_Block_Modification' in inputs) != amendments:
        errors.append('modification input mismatches reachable EA capability')
    numbered = []
    for group in groups:
        match = re.search(r'\b(\d+)([a-z]?)\s*-\s*', group)
        if not match: errors.append('unnumbered header: ' + group)
        elif not match[2]: numbered.append(int(match[1]))
    if numbered != list(range(1, len(numbered) + 1)):
        errors.append('nonsequential main sections: ' + str(numbered))
    if sum('News Guard' in g for g in groups) != 1: errors.append('expected one News Guard header')
    for api in ('NewsGuardConfigure(', 'NewsGuardEntryBlocked(', 'NewsGuardPoll('):
        if api not in outside: errors.append('integration missing ' + api)
    return errors

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('folders', nargs='*')
    args = ap.parse_args()
    folders = [Path(f) for f in args.folders] if args.folders else sorted({
        p.parent for p in ROOT.rglob('*.mq5')
        if p.name != 'ADXPane.mq5' and not any(part.startswith('_') for part in p.relative_to(ROOT).parts)
    })
    failures = 0
    for folder in folders:
        errors = verify(folder)
        print(('FAIL ' if errors else 'PASS ') + str(folder.relative_to(ROOT)))
        for error in errors: print('  ' + error)
        failures += len(errors)
    print(f'RESULT: {"FAIL" if failures else "PASS"} ({failures} failure(s), {len(folders)} EAs)')
    return bool(failures)

if __name__ == '__main__':
    raise SystemExit(main())
