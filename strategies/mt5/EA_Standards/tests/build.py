import re,os,sys
# Transform MQL5 sources so g++ can compile them against mock/mql_mock.h. NOT a MetaEditor compile.
here=os.path.dirname(os.path.abspath(__file__)); std=os.path.join(here,'..'); ea=os.environ.get('EA_DIR','')
dst=os.path.join(here,'build'); os.makedirs(dst,exist_ok=True)
files=[os.path.join(std,'CLK_CORE.mqh'),os.path.join(std,'CLK_ADAPTER.mqh')]
if ea: files+= [os.path.join(ea,f) for f in os.listdir(ea) if f.endswith(('.mq5','.mqh'))]
for p in files:
    s=open(p).read()
    s=re.sub(r'^\s*#property.*$','',s,flags=re.M)
    s=re.sub(r'^\s*input group .*$','',s,flags=re.M)
    s=re.sub(r"\b(ulong|string|GfTrack|int|long|datetime|double)\s+(\w+)\[\]",r"MqlArr<\1> \2",s)
    s=re.sub(r"\b(int|long|datetime)\s+&(\w+)\[\]",r"MqlArr<\1> &\2",s)
    s=re.sub(r"C'(\d+),(\d+),(\d+)'",r"C(\1,\2,\3)",s)
    open(os.path.join(dst,os.path.basename(p)),'w').write(s)
print('built',len(files))
