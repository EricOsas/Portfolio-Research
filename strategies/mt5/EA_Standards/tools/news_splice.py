"""Embed the canonical news sources in existing EA root modules.

Never changes strategy logic. Existing standard blocks or compatibility includes
are replaced; for a first integration pass use --vocab-file and --core-file.
"""
from pathlib import Path
import argparse
import re

STD = Path(__file__).resolve().parent.parent

def embed(text, tag, source, include, first=False):
    block = f'// ===== {tag} BEGIN =====\n{source.rstrip()}\n// ===== {tag} END ====='
    pattern = rf'//[^\n]*{re.escape(tag)} BEGIN[^\n]*\n.*?\n//[^\n]*{re.escape(tag)} END[^\n]*'
    matches = re.findall(pattern, text, re.S)
    if matches:
        if len(matches) != 1: raise ValueError('duplicate ' + tag)
        return re.sub(pattern, lambda _: block, text, count=1, flags=re.S)
    pattern = rf'^\s*#include\s*[<"]{re.escape(include)}[>"][^\n]*'
    matches = re.findall(pattern, text, re.M)
    if matches:
        if len(matches) != 1: raise ValueError('duplicate include ' + include)
        return re.sub(pattern, lambda _: block, text, count=1, flags=re.M)
    if not first: return text
    if tag.startswith('NEWS-VOCABULARY'): return block + '\n' + text
    marker = re.search(r'^//[^\n]*CLK-ADAPTER[^\n]* END[^\n]*', text, re.M)
    if not marker: raise ValueError('clock adapter end not found')
    return text[:marker.end()] + '\n' + block + text[marker.end():]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('folder', type=Path)
    ap.add_argument('--vocab-file')
    ap.add_argument('--core-file')
    args = ap.parse_args()
    sources = [('NEWS-VOCABULARY 2.0','NEWS_FEED_STANDARD.mqh',args.vocab_file),
               ('NEWS-GUARD 2.0','NewsGuardCore.mqh',args.core_file)]
    paths = [p for p in args.folder.iterdir() if p.suffix in ('.mq5','.mqh') and p.name!='ADXPane.mq5']
    for tag, filename, selected in sources:
        count = 0
        for path in paths:
            text = path.read_text(encoding='utf-8-sig')
            result = embed(text, tag, (STD/filename).read_text(encoding='utf-8-sig'), filename,
                           first=path.name==selected)
            if result != text:
                path.write_text(result, encoding='utf-8', newline='\n')
                print('spliced', tag, path)
            count += len(re.findall(re.escape(tag)+' BEGIN',result))
        if count != 1: raise ValueError(f'{tag}: expected 1 embedded block, got {count}')
if __name__ == '__main__': main()
