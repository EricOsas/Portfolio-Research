#!/usr/bin/env python3
"""ea_lint.py - find other-EA / broker / vendor identity leaking into an EA, in code AND user-facing text.

  python3 ea_lint.py <ea_dir> [--registry ea_registry.txt] [--own-name Name] [--own-prefix Px] [--allow Token ...]
                              [--strings] [--json]

Identity of the EA under scan: <ea_dir>/ea_identity.txt (lines  name=..  prefix=..  allow=..) or the .mq5 file stem.
Scans .mq5 .mqh .cs .set .md .txt .ini in the folder (CLK standard blocks are scanned for foreign names too).
Findings are classified: CODE (identifier), STRING (literal), COMMENT, FILE (file/folder name).
Also reports SUSPECT_PREFIX: identifier prefixes other than the EA's own that recur (>=3 uses) - the signature of pasted code.
--strings dumps every string literal reaching a user-facing or persistent sink (chart text, alerts, logs, files, globals) for review.
Exit code 1 when anything is found. Findings are leads for judgement, not verdicts: a shared CONCEPT (e.g. "range") is fine;
another EA's BRAND, ACRONYM or PREFIX is not."""
import os, re, sys, json, collections
args = sys.argv[1:]
if not args or args[0].startswith('-'): sys.exit(__doc__)
ea = args[0]; opt = {'registry': os.path.join(os.path.dirname(os.path.abspath(__file__)), 'ea_registry.txt'), 'own-name': None, 'own-prefix': None, 'allow': []}
i = 1; flags = set()
while i < len(args):
    a = args[i]
    if a in ('--strings', '--json'): flags.add(a); i += 1
    elif a in ('--registry', '--own-name', '--own-prefix'): opt[a[2:]] = args[i + 1]; i += 2
    elif a == '--allow': i += 1; 
    else: i += 1
    if a == '--allow':
        while i < len(args) and not args[i].startswith('--'): opt['allow'].append(args[i]); i += 1
EXT = ('.mq5', '.mqh', '.cs', '.set', '.md', '.txt', '.ini')
files = sorted(f for f in os.listdir(ea) if f.lower().endswith(EXT) and f not in ('ea_identity.txt',))
ident = {'name': opt['own-name'], 'prefix': opt['own-prefix'], 'allow': list(opt['allow'])}
idf = os.path.join(ea, 'ea_identity.txt')
if os.path.isfile(idf):
    for ln in open(idf, encoding='utf-8', errors='replace'):
        if '=' in ln and not ln.lstrip().startswith('#'):
            k, v = [x.strip() for x in ln.split('=', 1)]
            if k == 'allow': ident['allow'] += [t.strip() for t in v.split(',') if t.strip()]
            elif k in ('name', 'prefix') and not ident[k]: ident[k] = v
if not ident['name']:
    m = [f for f in files if f.endswith('.mq5')]; ident['name'] = os.path.splitext(m[0])[0] if m else os.path.basename(os.path.abspath(ea))
def norm(s): return re.sub(r'[^a-z0-9]', '', s.lower())
own_norm = {norm(ident['name'])} | {norm(t) for t in ident['allow']}
_BUILTIN = re.compile(r'^(SYMBOL|ORDER|POSITION|DEAL|TRADE|ENUM|PERIOD|ACCOUNT|TERMINAL|MQL|OBJ|OBJPROP|CHART|FILE|INIT|STAT|SERIES|TIME|CORNER|BORDER|SEEK|MODE|CHARTEVENT|SUBWINDOW|DRAW|PRICE|STO|ANCHOR|ALIGN|COLOR|WHOLE|GV|HISTORY|TICK|DBL|INT|LONG|UINT|CLK|NULL|EMPTY|INVALID|REASON|DEINIT|CLR|TRUE|FALSE)$')
def _prescan():
    c = collections.Counter(); seen = collections.defaultdict(set)
    for f in files:
        if not f.endswith(('.mq5', '.mqh')): continue
        t = open(os.path.join(ea, f), encoding='utf-8', errors='replace').read()
        t = re.sub(r'// ===== CLK-(CORE|ADAPTER) [0-9.]+ BEGIN.*?// ===== CLK-\1 [0-9.]+ END[^\n]*\n', '', t, flags=re.S)
        t = re.sub(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"', '', t, flags=re.S)
        for idn in re.findall(r'\b[A-Za-z_][A-Za-z0-9_]*\b', t):
            m = re.match(r'^([A-Z][a-z]{1,3}(?=[A-Z_0-9])|[A-Z]{2,5}(?=_))', idn)
            if m and not _BUILTIN.match(m.group(1)): c[m.group(1)] += 1; seen[m.group(1)].add(idn)
    global _distinct; _distinct = seen
    return c
COMMON = set('Max Min Mql On Time Math String Symbol Position Order History Account Terminal File Print Global Object Chart Copy Series Period Event Deal Trade Init Deinit Stat Show Use Enable Allow Is Get Set Has Tick Bar Ask Bid Lot Pip Stop Take Risk Magic Journal Panel Fixed Manual Extra Legs Disaster Late Entry Exit Daily Weekly Risk Spread Slip Dev Last Next Open Close Long Short Buy Sell Draw Text Font Color Back Hide Free Margin Volume Step Tester Clock Base Rule Evidence Net Mode Json Base Day Hour Min Sec Num Int Str Dbl Bool Ptr Ref Arr Tmp Cur Prev Old New Std Def Opt Cfg Err Warn Info Dbg Log'.split())
_pc = _prescan()
_cand = [(len(_distinct[p]), p) for p in _pc if p not in COMMON and len(_distinct[p]) >= 3]
if not ident['prefix'] and _cand: ident['prefix'] = max(_cand)[1]
# ---- registry -> matchers
reg = []
for ln in open(opt['registry'], encoding='utf-8'):
    ln = ln.strip()
    if not ln or ln.startswith('#'): continue
    kind, match, tok = [x.strip() for x in ln.split(',', 2)]
    reg.append((kind, match, tok))
def chunks(tok): return [c for c in re.findall(r'[A-Z]+(?![a-z])|[A-Z]?[a-z]+|\d+', tok.replace('-', ' '))]
matchers = []
for kind, match, tok in reg:
    if norm(tok) in own_norm or (match == 'prefix' and ident['prefix'] and tok.lower() == ident['prefix'].lower()): continue
    if any(norm(tok) == n for n in own_norm): continue
    if match == 'name':
        cs = chunks(tok); pat = r'[ _\-]?'.join(re.escape(c) for c in cs) if len(cs) > 1 else re.escape(tok)
        matchers.append((kind, tok, re.compile(r'(?<![A-Za-z0-9])' + pat + r'(?![a-z])' if len(norm(tok)) <= 4 else pat, re.I)))
    elif match == 'acronym': matchers.append((kind, tok, re.compile(r'(?<![A-Za-z])' + re.escape(tok) + r'(?![a-z])')))
    elif match == 'prefix': matchers.append((kind, tok, re.compile(r'(?<![A-Za-z0-9])' + re.escape(tok) + r'(?=[A-Z_0-9])')))
# ---- lexer: split source into (kind, text, line)
def lex(src):
    out = []; i = 0; n = len(src); line = 1; buf = ''; bl = 1
    def flush(kind):
        nonlocal buf
        if buf: out.append((kind, buf, bl)); buf = ''
    while i < n:
        c = src[i]
        if src.startswith('//', i):
            flush('CODE'); j = src.find('\n', i); j = n if j < 0 else j; out.append(('COMMENT', src[i:j], line)); i = j; continue
        if src.startswith('/*', i):
            flush('CODE'); j = src.find('*/', i + 2); j = n if j < 0 else j + 2; seg = src[i:j]; out.append(('COMMENT', seg, line)); line += seg.count('\n'); i = j; bl = line; continue
        if c == '"':
            flush('CODE'); j = i + 1
            while j < n and src[j] != '"':
                j += 2 if src[j] == '\\' else 1
            out.append(('STRING', src[i:j + 1], line)); i = j + 1; bl = line; continue
        if c == '\n':
            buf += c; line += 1; i += 1; continue
        if not buf: bl = line
        buf += c; i += 1
    flush('CODE'); return out
BLOCK = re.compile(r'// ===== CLK-(CORE|ADAPTER) [0-9.]+ BEGIN.*?// ===== CLK-\1 [0-9.]+ END[^\n]*\n', re.S)
findings = []; pref = collections.Counter(); dist = collections.defaultdict(set); strings = []
SINK = re.compile(r'\b(ObjectSetString|ObjectCreate|Comment|Alert|Print|PrintFormat|FileOpen|FileWrite|GlobalVariable\w*|SendNotification|MessageBox|StringFormat|#property\s+description|input)\b')
BUILTIN = re.compile(r'^(SYMBOL|ORDER|POSITION|DEAL|TRADE|ENUM|PERIOD|ACCOUNT|TERMINAL|MQL|OBJ|OBJPROP|CHART|FILE|INIT|STAT|SERIES|TIME|CORNER|BORDER|SEEK|MODE|CHARTEVENT|SUBWINDOW|DRAW|PRICE|STO|ANCHOR|ALIGN|COLOR|WHOLE|GV|HISTORY|TICK|DBL|INT|LONG|UINT|CLK|NULL|EMPTY|INVALID|REASON|DEINIT|CLR|TRUE|FALSE)$')
for f in files:
    raw = open(os.path.join(ea, f), encoding='utf-8', errors='replace').read()
    src = BLOCK.sub(lambda m: '\n' * m.group(0).count('\n'), raw) if f.endswith(('.mq5', '.mqh')) else raw   # standard blocks: checked by clk_verify
    for kind, text, line in lex(src):
        for k, tok, rx in matchers:
            for m in rx.finditer(text):
                s = max(0, m.start() - 30); findings.append({'file': f, 'line': line + text[:m.start()].count('\n'), 'class': kind, 'category': k, 'token': tok, 'hit': m.group(0), 'context': text[s:m.end() + 30].replace('\n', ' ').strip()})
        if kind == 'CODE':
            for idn in re.findall(r'\b[A-Za-z_][A-Za-z0-9_]*\b', text):
                m = re.match(r'^([A-Z][a-z]{1,3}(?=[A-Z_0-9])|[A-Z]{2,5}(?=_))', idn)
                if m and not BUILTIN.match(m.group(1)): pref[m.group(1)] += 1; dist[m.group(1)].add(idn)
        if kind == 'STRING' and f.endswith(('.mq5', '.mqh')):
            ctx = raw.splitlines()[line - 1] if line - 1 < len(raw.splitlines()) else ''
            sm = SINK.search(ctx); strings.append((f, line, sm.group(1) if sm else '-', text))
for f in files + [os.path.basename(os.path.abspath(ea))]:
    for k, tok, rx in matchers:
        if rx.search(f): findings.append({'file': f, 'line': 0, 'class': 'FILE', 'category': k, 'token': tok, 'hit': tok, 'context': 'file or folder name'})
# own prefix = most common prefix in definitions; others recurring = suspects
own_pref = ident['prefix'] or ''
for p, c in pref.most_common():
    if len(dist[p]) >= 6 and p not in COMMON and p.lower() != own_pref.lower() and p != 'Clk':
        findings.append({'file': '*', 'line': 0, 'class': 'CODE', 'category': 'SUSPECT_PREFIX', 'token': p, 'hit': p, 'context': f'{len(dist[p])} distinct identifiers start with "{p}" but this EA\'s prefix is "{own_pref}"'})
if '--json' in flags: print(json.dumps({'ea': ident, 'own_prefix': own_pref, 'findings': findings, 'strings': strings if '--strings' in flags else []}, indent=1)); sys.exit(1 if findings else 0)
print(f'EA under scan: {ident["name"]}   own prefix: {own_pref or "?"}   allowed externals: {ident["allow"] or "-"}   files: {len(files)}')
by = collections.Counter((x['category'], x['token']) for x in findings)
for x in findings: print(f'{x["category"]:14s} {x["class"]:7s} {x["file"]}:{x["line"]}  [{x["token"]}] {x["context"][:100]}')
if '--strings' in flags:
    print('\n-- string literals by sink (review for foreign names, stale descriptions, wrong-strategy wording) --')
    for f, l, s, t in strings: print(f'{s:22s} {f}:{l}  {t[:110]}')
print('\nSUMMARY:', 'CLEAN' if not findings else f'{len(findings)} finding(s): ' + ', '.join(f'{k}/{t} x{c}' for (k, t), c in by.most_common(12)))
sys.exit(1 if findings else 0)
