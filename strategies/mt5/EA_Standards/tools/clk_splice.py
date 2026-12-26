#!/usr/bin/env python3
"""Insert or refresh the standard clock blocks in an EA folder.

  python3 clk_splice.py <ea_dir>

  <ea_dir>/StrategyEngine.mqh     gets CLK-CORE    (replaces the block between its BEGIN/END markers, or replaces the line `// CLK-CORE-SLOT`)
  <ea_dir>/ExecutionRuntime.mqh   gets CLK-ADAPTER (same, slot line `// CLK-ADAPTER-SLOT`)

The blocks are copied byte-for-byte from CLK_CORE.mqh / CLK_ADAPTER.mqh next to this tools/ folder. Nothing else in the
EA is touched. Exit code 0 on success, 2 if a slot/marker is missing (the message says what to add)."""
import os, re, sys
std = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
def block(name, tag):
    s = open(os.path.join(std, name), encoding='utf-8').read().rstrip('\n') + '\n'
    assert re.search(r'===== ' + re.escape(tag) + r' [0-9.]+ BEGIN', s) and re.search(r'===== ' + re.escape(tag) + r' [0-9.]+ END', s), f'{name} is missing its markers'
    return s
jobs = [('StrategyEngine.mqh', 'CLK_CORE.mqh', 'CLK-CORE', '// CLK-CORE-SLOT'),
        ('ExecutionRuntime.mqh', 'CLK_ADAPTER.mqh', 'CLK-ADAPTER', '// CLK-ADAPTER-SLOT')]
if len(sys.argv) != 2: sys.exit(__doc__)
ea = sys.argv[1]; rc = 0
for fname, canon, tag, slot in jobs:
    p = os.path.join(ea, fname)
    if not os.path.isfile(p): print(f'MISSING  {p}'); rc = 2; continue
    src = open(p, encoding='utf-8').read(); blk = block(canon, tag)
    pat = re.compile(r'// ===== ' + re.escape(tag) + r' [0-9.]+ BEGIN.*?// ===== ' + re.escape(tag) + r' [0-9.]+ END[^\n]*\n', re.S)
    if pat.search(src): new = pat.sub(lambda m: blk, src, count=1); how = 'refreshed'
    elif slot in src: new = src.replace(slot + '\n', blk, 1) if (slot + '\n') in src else src.replace(slot, blk.rstrip('\n'), 1); how = 'inserted'
    else: print(f'NO SLOT  {fname}: add a line "{slot}" where the {tag} block belongs, then re-run'); rc = 2; continue
    if new != src: open(p, 'w', encoding='utf-8', newline='').write(new)
    print(f'{how:9s}{fname}  <- {canon}')
sys.exit(rc)
