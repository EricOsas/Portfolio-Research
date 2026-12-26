"""Execute extracted clock-policy functions with deterministic terminal boundaries.

This is an offline code-path suite, NOT MetaTrader/VPS acceptance. MQL5 helpers are translated
mechanically to C# (arrays/references and API stubs); the policy bodies come from the canonical
files on every run. MetaEditor compilation is a separate gate.

    python test_live_refs.py
    python test_live_refs.py --mutation provisional  # must FAIL; mutation is in memory only
"""
from __future__ import annotations

import re
import subprocess
import sys
import tempfile
from pathlib import Path

STD = Path(__file__).resolve().parent.parent
FUNCTIONS = (
    'ClkHash', 'ClkIsClockRef', 'ClkIsOpenChart', 'ClkIsLoadedRef', 'ClkAddEvidenceRef',
    'ClkBuildEvidenceRefs', 'ClkEvidenceSymbolAt', 'ClkEvidenceFor', 'ClkRefBook', 'ClkRefNoteRead',
    'ClkLoanIndex', 'ClkReleaseRef', 'ClkReleaseRefs', 'ClkDropStaleLoans', 'ClkRefIsDead',
    'ClkRefMarkDead', 'ClkRefsKey', 'ClkProofInteger', 'ClkRefsFile', 'ClkRefsGivenUp',
    'ClkRefsGiveUp', 'ClkAnchorBase', 'ClkLiveOffset', 'ClkServerKey', 'ClkProfileFile',
    'ClkReadLine', 'ClkLearnedWrite', 'ClkVerifiedLiveProof', 'ClkReadLiveProof', 'ClkTryLiveFallback',
    'ClkBaseFromLive', 'ClkBaseFromAnchor', 'ClkBaseFromCloseAnchor',
)


def extract(text, name):
    match = re.search(r'^(?:bool|void|uint|int|string)\s+' + name + r'\(([^\n]*)\)\s*\{', text, re.M)
    if not match:
        return None
    start = text.index('{', match.start())
    depth, quote, escape = 0, '', False
    for i in range(start, len(text)):
        char = text[i]
        if quote:
            if escape: escape = False
            elif char == '\\': escape = True
            elif char == quote: quote = ''
        elif char in '\"\'': quote = char
        elif char == '{': depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[match.start():i + 1]
    raise AssertionError('Unterminated function: ' + name)


def arguments(text):
    parts, start, depth, quote, escape = [], 0, 0, '', False
    for i, char in enumerate(text):
        if quote:
            if escape: escape = False
            elif char == '\\': escape = True
            elif char == quote: quote = ''
        elif char in '\"\'': quote = char
        elif char in '([{': depth += 1
        elif char in ')]}': depth -= 1
        elif char == ',' and depth == 0:
            parts.append(text[start:i].strip()); start = i + 1
    parts.append(text[start:].strip())
    return parts if text.strip() else []


def rewrite_calls(body, refs):
    pattern = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|\b([A-Za-z_]\w*)\s*\(')
    out, cursor = [], 0
    while match := pattern.search(body, cursor):
        if not match.group(1):
            out.append(body[cursor:match.end()]); cursor = match.end(); continue
        opened = body.index('(', match.start())
        depth, quote, escape, closed = 1, '', False, opened
        for closed in range(opened + 1, len(body)):
            c = body[closed]
            if quote:
                if escape: escape = False
                elif c == '\\': escape = True
                elif c == quote: quote = ''
            elif c in '\"\'': quote = c
            elif c == '(': depth += 1
            elif c == ')':
                depth -= 1
                if depth == 0: break
        name = match.group(1)
        args = [rewrite_calls(a, refs) for a in arguments(body[opened + 1:closed])]
        for index in refs.get(name, []):
            if index < len(args): args[index] = 'ref ' + args[index]
        out.append(body[cursor:opened + 1] + ', '.join(args) + ')')
        cursor = closed + 1
    return ''.join(out) + body[cursor:]


def translate(function, refs):
    header, body = function.split('{', 1)
    header = re.sub(r'\bconst\s+', '', header)
    header = re.sub(r'\b(string|datetime|int|long|bool)\s+&(\w+)\[\]', r'ref \1[] \2', header)
    header = re.sub(r'\b(string|datetime|int|long|bool)\s+&(\w+)', r'ref \1 \2', header)
    body = re.sub(r'#ifdef CLK_TRACE_WRITER.*?#endif', '', body, flags=re.S)
    body = re.sub(r'\b(string|datetime|int|long|bool)\s+(\w+\[\](?:\s*,\s*\w+\[\])*)\s*;',
                  lambda m: ' '.join(f'{m[1]}[] {name.strip()[:-2]} = new {m[1]}[0];'
                                     for name in m[2].split(',')), body)
    body = re.sub(r'\b(string|datetime|int|long|bool)\s+(\w+)\[\]', r'\1[] \2', body)
    body = re.sub(r'\b(string|datetime|int|long|bool)\s+(\w+)\s*;', r'\1 \2 = default(\1);', body)
    body = rewrite_calls(body, refs)
    result = 'public static ' + header + '{' + body
    # Escape MQL identifiers that happen to be C# keywords, without changing string literals.
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|\b(base|out)\b',
                  lambda m: m[0] if m[0][0] in '\"\'' else '@' + m[0], result)


BOUNDARIES = r'''
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text.RegularExpressions;
using datetime = System.Int64;
public static class ClockFixture {
public const int CLK_BASE_INVALID=-999999, CLK_MIN_WEEKS=40, CLK_MIN_MARGIN=3, CLK_MAX_WEEKS=256;
public const int CLK_TOL_SEC=300, CLK_BARS_LOOKBACK=40000, CLK_PROOF_WEEKS=60, CLK_REF_MAX_READS=200, CLK_NOPROOF_HOURS=12;
public const int CLK_SHARED_PROOF_SECONDS=86400;
public const int SYMBOL_SELECT=1, SYMBOL_PATH=2, SYMBOL_TRADE_CONTRACT_SIZE=3, SYMBOL_TRADE_CALC_MODE=4, SYMBOL_VISIBLE=5;
public const int SYMBOL_CALC_MODE_FOREX=0, ACCOUNT_SERVER=1, ACCOUNT_COMPANY=2, PERIOD_M15=15;
public const int INVALID_HANDLE=-1, FILE_READ=1, FILE_WRITE=2, FILE_TXT=4, FILE_ANSI=8, FILE_COMMON=16;
public const int MQL_TESTER=1, TERMINAL_CONNECTED=1;
public const string CLK_REF_PREF="EURUSD,USDJPY,GBPUSD,USDCHF,USDCAD,AUDUSD,NZDUSD", CLK_CLAIM="CLK_OWN_";
public static string _Symbol="USTECc", server="Fixture-Demo", clkSource="none", clkNote="", clkAnchorAudit="";
public static string clkRefsNote="";
public static string[] clkEvidenceRefs=new string[0], clkDeadRefs=new string[0], clkBorrowed=new string[0];
public static string[] clkRefSym=new string[0];
public static int[] clkRefTried=new int[0], clkRefWeeks=new int[0];
public static bool clkEvidenceRefsBuilt, clkRefPending, clkResolved, clkProvisional, clkOkFlag, clkIgnoreProfile, clkSkew;
public static int clkRefPos, clkRule, clkBase, clkCandN, clkEvWeeks, clkEvCloses, clkEvHits, clkEvMargin;
public static long now=1795600800, observation=7200;
public static bool tester, connected=true, failDeselect;
public static int reads, selections, deselections, writes, failures, cases, nextHandle;
public static List<string> logs=new List<string>(), charts=new List<string>(), historySymbols=new List<string>();
public sealed class SymbolRow { public string Name, Path; public bool Selected, Visible; public int Calc; }
public sealed class Frame { public int Status=0, Rule=0, Weeks=84, Closes=83, Hits=100, Margin=0, Open=10800, Close=7200; }
public sealed class Handle { public string Name; public int Cursor; public bool Write; }
public static List<SymbolRow> symbols=new List<SymbolRow>();
public static Dictionary<string,Frame> frames=new Dictionary<string,Frame>();
public static Dictionary<string,string> files=new Dictionary<string,string>();
public static Dictionary<int,Handle> handles=new Dictionary<int,Handle>();
public static Dictionary<string,double> claims=new Dictionary<string,double>();
public static string evidenceSymbol;
public static void Reset() {
 _Symbol="USTECc"; server="Fixture-Demo"; now=1795600800; observation=7200;
 clkSource="none"; clkNote=""; clkAnchorAudit=""; clkRefsNote="";
 clkEvidenceRefs=new string[0]; clkEvidenceRefsBuilt=false; clkDeadRefs=new string[0];
 clkBorrowed=new string[0]; clkRefSym=new string[0]; clkRefTried=new int[0]; clkRefWeeks=new int[0];
 clkRefPos=0; clkRefPending=false; clkResolved=false; clkProvisional=false; clkOkFlag=false; clkIgnoreProfile=false;
 clkSkew=false; clkCandN=0;
 clkEvWeeks=clkEvCloses=clkEvHits=clkEvMargin=0; clkRule=clkBase=0;
 tester=false; connected=true; failDeselect=false; reads=selections=deselections=writes=nextHandle=0;
 logs.Clear(); charts.Clear(); historySymbols.Clear(); symbols.Clear(); frames.Clear(); files.Clear(); handles.Clear(); claims.Clear();
 Add("EURUSDc",false,"Forex\\Majors",0); Add("USDJPYc",true,"Forex\\Majors",0);
 Add("EURJPYc",true,"Forex\\Crosses",0); Add("XAUUSDc",true,"Metals",1);
 Add("USTECc",true,"Indices",1); Add("BTCUSDc",true,"Crypto",0);
 charts.AddRange(new[]{"USTECc","USDJPYc","EURJPYc","XAUUSDc","BTCUSDc"});
}
public static void Add(string name,bool selected,string path,int calc,bool? visible=null) {
 symbols.Add(new SymbolRow{Name=name,Selected=selected,Visible=visible??selected,Path=path,Calc=calc}); frames[name]=new Frame();
}
public static void Check(string name,bool ok) {
 cases++; if(!ok) failures++;
 Console.WriteLine("CASE {0} {1}",name,ok?"PASS":"FAIL");
}
public static int SymbolsTotal(bool selected) { return symbols.Count(s=>!selected||s.Selected); }
public static string SymbolName(int i,bool selected) { return symbols.Where(s=>!selected||s.Selected).ElementAt(i).Name; }
public static long ChartFirst() { return charts.Count==0?-1:0; }
public static long ChartNext(long i) { return i+1<charts.Count?i+1:-1; }
public static string ChartSymbol(long i) { return charts[(int)i]; }
public static int SymbolInfoInteger(string s,int kind) {
 var row=symbols.First(x=>x.Name==s);
 if(kind==SYMBOL_SELECT) return row.Selected?1:0;
 if(kind==SYMBOL_VISIBLE) return row.Visible?1:0;
 return row.Calc;
}
public static double SymbolInfoDouble(string s,int kind) { return 100; }
public static string SymbolInfoString(string s,int kind) { return symbols.First(x=>x.Name==s).Path; }
public static bool SymbolSelect(string s,bool selected) {
 if(selected) selections++; else deselections++;
 if(!selected&&(failDeselect||charts.Contains(s))) return false;
 var row=symbols.First(x=>x.Name==s); row.Selected=selected; row.Visible=selected; return true;
}
public static string AccountInfoString(int id) { return id==ACCOUNT_SERVER?server:"Fixture Company"; }
public static bool MQLInfoInteger(int id) { return tester; }
public static bool TerminalInfoInteger(int id) { return connected; }
public static long TimeGMT() { return now; }
public static long TimeLocal() { return now; }
public static long TimeTradeServer() { return now+observation; }
public static int StringLen(string s) { return s.Length; }
public static int StringGetCharacter(string s,int i) { return s[i]; }
public static int StringFind(string s,string p) { return s.IndexOf(p,StringComparison.Ordinal); }
public static int StringCompare(string a,string b) { return String.CompareOrdinal(a,b); }
public static void StringToLower(ref string s) { s=s.ToLowerInvariant(); }
public static void StringToUpper(ref string s) { s=s.ToUpperInvariant(); }
public static void StringTrimLeft(ref string s) { s=s.TrimStart(); }
public static void StringTrimRight(ref string s) { s=s.TrimEnd(); }
public static int StringReplace(ref string s,string a,string b) { s=s.Replace(a,b); return 1; }
public static int StringSplit(string s,char c,ref string[] result) { result=s.Split(c); return result.Length; }
public static long StringToInteger(string s) { long n; return Int64.TryParse(s,out n)?n:0; }
public static string IntegerToString(long n) { return n.ToString(CultureInfo.InvariantCulture); }
public static int ArraySize<T>(T[] values) { return values.Length; }
public static int ArrayResize<T>(ref T[] values,int n) { Array.Resize(ref values,n); return n; }
public static int ArrayCopy<T>(ref T[] dest,T[] source) { dest=(T[])source.Clone(); return source.Length; }
public static double MathAbs(double n) { return Math.Abs(n); }
public static double MathRound(double n) { return Math.Round(n,MidpointRounding.AwayFromZero); }
public static int ClkDstDelta(long utc,int rule) { return 0; } // Winter fixture; calendar is tested separately.
public static void ResetLastError() {}
public static int GetLastError() { return 4302; }
public static bool GlobalVariableCheck(string key) { return claims.ContainsKey(key); }
public static double GlobalVariableGet(string key) { return claims[key]; }
public static bool GlobalVariableDel(string key) { return claims.Remove(key); }
public static void ClkLog(string message) { logs.Add(message); }
public static void PrintFormat(string format,params object[] values) { logs.Add(StringFormat(format,values)); }
public static string StringFormat(string format,params object[] values) {
 int index=0;
 return Regex.Replace(format,@"%(?:I64)?[+]?\d*(?:\.\d+)?[ds]",m=>Convert.ToString(values[index++],CultureInfo.InvariantCulture));
}
public static int FileOpen(string name,int flags) {
 bool write=(flags&FILE_WRITE)!=0;
 if(!write&&!files.ContainsKey(name)) return INVALID_HANDLE;
 if(write) { files[name]=""; writes++; }
 int h=++nextHandle; handles[h]=new Handle{Name=name,Write=write}; return h;
}
public static bool FileIsEnding(int h) { return handles[h].Cursor>=files[handles[h].Name].Length; }
public static string FileReadString(int h) {
 var f=handles[h]; string text=files[f.Name]; int end=text.IndexOf('\n',f.Cursor);
 if(end<0) end=text.Length;
 string line=text.Substring(f.Cursor,end-f.Cursor).TrimEnd('\r'); f.Cursor=Math.Min(end+1,text.Length); return line;
}
public static void FileClose(int h) { handles.Remove(h); }
public static int FileWriteString(int h,string text) { files[handles[h].Name]+=text; return text.Length; }
public static int CopyTime(string sym,int period,int start,int count,ref long[] data) {
 evidenceSymbol=sym; historySymbols.Add(sym);
 if(count>1) reads++;
 // Models the side effect we must prevent: asking for an unselected symbol can initiate a selection/sync.
 if(SymbolInfoInteger(sym,SYMBOL_SELECT)==0) SymbolSelect(sym,true);
 data=new long[count>1?4000:1]; return data.Length;
}
public static int ClkWeekOpens(ref long[] bars,int n,ref long[] result) {
 int count=frames[evidenceSymbol].Weeks; result=new long[count]; return count;
}
public static int ClkWeekCloses(ref long[] bars,int n,ref long[] result) {
 int count=frames[evidenceSymbol].Closes; result=new long[count]; return count;
}
public static int ClkInferRule(ref long[] o,int no,ref long[] c,int nc,ref int rule,ref int hits,ref int margin,ref int mo,ref int mc) {
 var f=frames[evidenceSymbol]; rule=f.Rule; hits=f.Hits; margin=f.Margin; mo=f.Open; mc=f.Close; return f.Status;
}
public static long ClkUtcToServer(long utc,int rule,int baseMinutes) { return utc+baseMinutes*60+ClkDstDelta(utc,rule); }
public static void ClkSetSingle(int rule,int baseMinutes,string source) {
 clkRule=rule; clkBase=baseMinutes; clkSource=source; clkResolved=true; clkOkFlag=true; clkProvisional=false; clkCandN=1;
}
public static void ClkSetCandidates(int n,ref int[] rules,ref int[] bases) {
 clkCandN=n; clkRule=rules[0]; clkBase=bases[0]; clkResolved=true;
}
public static void ClkJournal(string text) { logs.Add(text); }
public static string ClkText() { return clkSource; }
'''

CASES = r'''
public static string Proof(string source="LIVE",string broker="Fixture-Demo",long age=60,
                           string rule="0",string baseMinutes="120",string weeks="84",string hits="165",
                           string margin="12",string closes="83") {
 return broker+","+rule+","+baseMinutes+","+source+","+(now-age)+","+weeks+","+hits+","+margin+",agree,"+closes;
}
public static void Cache(string line) { files[ClkProfileFile()]=line+"\r\n"; }
public static int Run() {
 Reset(); string[] refs=new string[0]; ClkBuildEvidenceRefs(ref refs);
 Check("candidates_are_open_charts_only",!refs.Contains("EURUSDc")&&refs.All(s=>charts.Contains(s)));
 Check("loaded_gold_is_candidate",refs.Contains("XAUUSDc"));
 Check("loaded_chart_precedes_watch_only",refs.Length>0&&refs[0]=="USDJPYc");
 Check("crypto_is_not_clock_reference",!refs.Contains("BTCUSDc"));
 Reset(); _Symbol="USDJPYc"; ClkBuildEvidenceRefs(ref refs);
 Check("own_symbol_not_duplicated",!refs.Contains("USDJPYc")&&refs.Distinct().Count()==refs.Length);
 Reset(); Cache(Proof()); bool shared=ClkTryLiveFallback();
 Check("verified_same_server_reused",shared&&clkSource=="SHARED-LIVE"&&clkRule==0&&clkBase==120);
 Check("shared_proof_needs_no_history_or_write",shared&&reads==0&&writes==0&&selections==0);
 string[] bad={Proof(source:"LIVE_PROVISIONAL"),Proof(source:"SHARED-LIVE"),Proof(broker:"Other-Demo"),
               Proof(age:86401),Proof(age:-1),Proof(weeks:"39"),Proof(hits:"1"),Proof(margin:"2"),
               Proof(closes:"0"),Proof(baseMinutes:"121"),Proof(rule:"3"),Proof(rule:"x"),Proof(baseMinutes:"bad"),
               "Fixture-Demo,0,120,LIVE,"+(now-60)+",84,165,12,agree"};
 string[] labels={"provisional","consumer","other_server","stale","future","thin","weak_hits","ambiguous",
                  "no_closes","bad_grid","bad_rule","malformed_rule","malformed_base","legacy_unverified"};
 for(int i=0;i<bad.Length;i++) {
  Reset(); Cache(bad[i]); bool accepted=ClkTryLiveFallback();
  Check("reject_"+labels[i],!accepted&&!clkResolved&&selections==0);
 }
 Reset(); Cache(Proof()); observation=10800;
 Check("reject_live_offset_conflict",!ClkTryLiveFallback()&&!clkResolved&&selections==0);
 Reset(); frames["XAUUSDc"]=new Frame{Status=1,Hits=165,Margin=12};
 bool gold=ClkTryLiveFallback();
 Check("loaded_gold_can_prove_for_fx",gold&&clkSource=="LIVE-REF"&&clkBase==120&&selections==0);
 Check("local_proof_published_with_evidence",gold&&files.ContainsKey(ClkProfileFile())&&files[ClkProfileFile()].Trim().Split(',').Length==10);
 if(gold) {
  reads=0; writes=0; clkResolved=false; clkSource="none";
  Check("another_instance_reuses_local_proof",ClkTryLiveFallback()&&clkSource=="SHARED-LIVE"&&reads==0&&writes==0);
 } else Check("another_instance_reuses_local_proof",false);
 Reset(); frames["XAUUSDc"]=new Frame{Status=1,Hits=165,Margin=12}; observation=10800;
 Check("loaded_17ny_alternative_is_valid",ClkTryLiveFallback()&&clkSource=="LIVE-REF"&&clkBase==180);
 Reset(); frames["XAUUSDc"]=new Frame{Status=1,Hits=165,Margin=12}; observation=14400;
 Check("loaded_history_must_fit_live_offset",!ClkTryLiveFallback()&&!clkResolved&&selections==0);
 Reset(); Check("moneta_like_all_unproven_stays_unresolved",!ClkTryLiveFallback()&&!clkResolved&&selections==0);
 Reset(); tester=true; Cache(Proof());
 Check("tester_does_not_use_live_fallback",!ClkTryLiveFallback()&&reads==0&&selections==0&&!clkResolved);
 Reset(); ClkRefMarkDead("EURJPYc");
 Check("quiet_per_reference_failure",logs.Count==0);
 Reset(); ClkRefsGiveUp();
 Check("quiet_exhaustion_bookkeeping",logs.Count==0);
 Reset(); claims[CLK_CLAIM+"USDJPYc"]=now-301; ClkDropStaleLoans();
 Check("old_claim_cannot_remove_open_chart",SymbolInfoInteger("USDJPYc",SYMBOL_SELECT)==1&&deselections==0);
 Reset(); charts.Remove("EURJPYc"); claims[CLK_CLAIM+"EURJPYc"]=now-301; ClkDropStaleLoans();
 Check("legacy_cleanup_success_quiet",SymbolInfoInteger("EURJPYc",SYMBOL_SELECT)==0&&logs.Count==0);
 Reset(); charts.Remove("EURJPYc"); claims[CLK_CLAIM+"EURJPYc"]=now-301; failDeselect=true; ClkDropStaleLoans();
 Check("legacy_cleanup_failure_actionable",claims.ContainsKey(CLK_CLAIM+"EURJPYc")&&logs.Any(s=>s.Contains("CLK_REF_CLEANUP_FAILED")));
 Reset(); ClkBuildEvidenceRefs(ref clkEvidenceRefs); clkEvidenceRefsBuilt=true;
 symbols.First(s=>s.Name=="USDJPYc").Selected=false;
 Check("hidden_after_snapshot_not_returned",ClkEvidenceSymbolAt(1)==""&&selections==0);
 int rr=-1,mo=0,mc=0; long[] openRows=new long[0],closeRows=new long[0];
 Check("hidden_direct_read_is_not_requested",ClkEvidenceFor("USDJPYc",ref rr,ref mo,ref mc,ref openRows,ref closeRows)<0&&reads==0&&selections==0);
 Reset(); ClkBuildEvidenceRefs(ref clkEvidenceRefs); clkEvidenceRefsBuilt=true; ClkRefsGiveUp();
 Check("scoped_memo_is_read",ClkRefsGivenUp());
 Array.Reverse(clkEvidenceRefs);
 Check("memo_ignores_candidate_order",ClkRefsGivenUp());
 charts.Remove("XAUUSDc"); ClkBuildEvidenceRefs(ref clkEvidenceRefs);
 Check("closed_chart_invalidates_memo",!ClkRefsGivenUp());
 Reset(); ClkBuildEvidenceRefs(ref clkEvidenceRefs); clkEvidenceRefsBuilt=true; ClkRefsGiveUp();
 Add("CADJPYc",true,"Forex\\Crosses",0); charts.Add("CADJPYc"); ClkBuildEvidenceRefs(ref clkEvidenceRefs);
 Check("new_loaded_symbol_invalidates_memo",!ClkRefsGivenUp());
 Reset(); ClkTryLiveFallback(); now+=43200; frames["XAUUSDc"]=new Frame{Status=1,Hits=165,Margin=12};
 Check("memo_expiry_rechecks_failed_series",ClkTryLiveFallback()&&clkSource=="LIVE-REF");
 Reset(); frames["USDJPYc"]=new Frame{Status=-1,Weeks=20,Closes=19};
 Check("pending_loaded_history_not_memoized",!ClkTryLiveFallback()&&clkRefPending&&!files.ContainsKey(ClkRefsFile()));
 Reset(); Cache(Proof(age:86400));
 Check("shared_age_boundary_is_accepted",ClkTryLiveFallback()&&clkSource=="SHARED-LIVE");
 Reset(); Cache(Proof()); clkIgnoreProfile=true;
 Check("ignored_profile_cannot_be_reused",!ClkTryLiveFallback()&&!clkResolved);
 Reset(); Cache(Proof());
 ResolveLive(0,0,0,0);
 Check("live_resolver_uses_shared_rung",clkSource=="SHARED-LIVE"&&clkResolved&&reads==0&&selections==0);
 Reset(); Cache(Proof(rule:"2")); clkEvWeeks=84; clkEvCloses=83; clkEvHits=165; clkEvMargin=12;
 ResolveLive(1,0,10800,7200);
 Check("own_proof_precedes_other_instance",clkSource=="LIVE"&&clkRule==0&&reads==0);
 Reset(); Cache(Proof(source:"LIVE_PROVISIONAL"));
 ResolveLive(0,0,0,0);
 Check("unproven_live_resolver_remains_provisional",clkSource=="LIVE_PROVISIONAL"&&clkResolved&&clkProvisional&&clkCandN==3&&clkBase==120&&selections==0);
 Reset(); Cache(Proof()); clkResolved=true; clkProvisional=true; clkSource="LIVE_PROVISIONAL";
 ResolveLive(0,0,0,0);
 Check("provisional_promotion_announced",clkSource=="SHARED-LIVE"&&logs.Any(s=>s.Contains("CLK_CONFIRMED")));
 int announcements=logs.Count; ResolveLive(0,0,0,0);
 Check("proof_announcement_not_repeated",logs.Count==announcements);
 Reset(); string[] extras={"USDCHF","USDCAD","AUDUSD"};
 foreach(string sym in extras) Add(sym,true,"Forex\\Majors",0,visible:false);
 ClkBuildEvidenceRefs(ref refs);
 Check("auto_selected_invisible_pairs_excluded",!refs.Any(s=>extras.Contains(s)));
 ClkTryLiveFallback();
 Check("auto_selected_invisible_pairs_not_read",!historySymbols.Any(s=>extras.Contains(s))&&selections==0);
 rr=-1; mo=mc=0; openRows=new long[0]; closeRows=new long[0]; reads=0; historySymbols.Clear();
 Check("internal_selection_not_read_permission",ClkEvidenceFor("USDCHF",ref rr,ref mo,ref mc,ref openRows,ref closeRows)<0&&reads==0&&historySymbols.Count==0);
 Reset(); Add("GBPUSDc",true,"Forex\\Majors",0,visible:true); ClkBuildEvidenceRefs(ref refs);
 Check("watch_only_pair_is_not_reference",!refs.Contains("GBPUSDc"));
 Reset(); Add("USDCHF",true,"Forex\\Majors",0,visible:false); frames["USDCHF"]=new Frame{Status=1,Hits=165,Margin=12};
 Check("unopened_pair_cannot_supply_proof",!ClkTryLiveFallback()&&!clkResolved&&!historySymbols.Contains("USDCHF"));
 Reset(); ClkBuildEvidenceRefs(ref clkEvidenceRefs); clkEvidenceRefsBuilt=true; charts.Remove("USDJPYc");
 Check("closed_but_selected_chart_not_returned",ClkEvidenceSymbolAt(1)=="");
 rr=-1; mo=mc=0; openRows=new long[0]; closeRows=new long[0];
 Check("closed_but_selected_chart_not_read",ClkEvidenceFor("USDJPYc",ref rr,ref mo,ref mc,ref openRows,ref closeRows)<0&&reads==0);
 Console.WriteLine("RESULT cases={0} failures={1}",cases,failures); return failures==0?0:1;
}
}
'''


def main():
    adapter=(STD/'CLK_ADAPTER.mqh').read_text(encoding='utf-8')
    core=(STD/'CLK_CORE.mqh').read_text(encoding='utf-8')
    mutations={
        'provisional': ('(f[3]!="LIVE" && f[3]!="LIVE-REF")', 'false'),
        'server': ('f[0]!=ClkServerKey() ||', ''),
        'visibility': ('if(sym!=_Symbol && (!ClkIsOpenChart(sym) || SymbolInfoInteger(sym,SYMBOL_SELECT)==0)) return -1;', ''),
        'priority': ('if(st!=1 && ClkTryLiveFallback()) return;', 'if(ClkTryLiveFallback()) return;'),
        'expiry': ('TimeGMT()-written<CLK_NOPROOF_HOURS*3600', 'true'),
    }
    if len(sys.argv)>1:
        assert len(sys.argv)==3 and sys.argv[1]=='--mutation', 'Use --mutation provisional|server|visibility|priority|expiry'
        old,new=mutations[sys.argv[2]]
        assert adapter.count(old)==1, 'Mutation target missing or ambiguous'
        adapter=adapter.replace(old,new,1)
    combined = adapter + '\n' + core
    tokens = r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|//[^\n]*|/\*.*?\*/'
    combined = re.sub(tokens, lambda m: '\n' * m[0].count('\n') if m[0].startswith(('//', '/*')) else m[0],
                      combined, flags=re.S)
    functions={name: f for name in FUNCTIONS if (f := extract(combined,name))}
    # Before the feature exists, the positive fallback cases fail normally rather than failing compilation.
    complete='ClkTryLiveFallback' in functions
    if not complete:
        keep={'ClkHash','ClkIsClockRef','ClkBuildEvidenceRefs','ClkIsOpenChart','ClkIsLoadedRef','ClkAddEvidenceRef',
              'ClkLoanIndex','ClkReleaseRef','ClkReleaseRefs','ClkDropStaleLoans','ClkRefIsDead','ClkRefMarkDead',
              'ClkRefsFile','ClkRefsGivenUp','ClkRefsGiveUp','ClkServerKey','ClkProfileFile'}
        functions={n:f for n,f in functions.items() if n in keep}
    refs={'ArrayResize':[0],'ArrayCopy':[0],'StringToLower':[0],'StringToUpper':[0],
          'StringTrimLeft':[0],'StringTrimRight':[0],'StringReplace':[0],'StringSplit':[2],'CopyTime':[4],
          'ClkWeekOpens':[0,2],'ClkWeekCloses':[0,2],'ClkInferRule':[0,2,4,5,6,7,8],
          'ClkSetCandidates':[1,2]}
    for name,function in functions.items():
        header=function.split('{',1)[0]
        params=arguments(header[header.index('(')+1:header.rindex(')')])
        refs[name]=[i for i,p in enumerate(params) if '&' in p]
    source=BOUNDARIES+'\n'+'\n'.join(translate(f,refs) for f in functions.values())
    if complete:
        resolver=extract(combined,'ClkResolve')
        start=re.search(r'^   if\([^\n]*ClkTryLiveFallback\(\)[^\n]*\) return;',resolver,re.M)
        assert start, 'Live-stage entry not found'
        tail=resolver[start.start():]
        source+=translate('void ResolveLive(int st,int rule,int mo,int mc)\n{\n'+tail,refs)
    else:
        source+='\npublic static bool ClkTryLiveFallback() { return false; }\n'
        source+='public static string ClkEvidenceSymbolAt(int attempt) { return ""; }\n'
        source+='public static int ClkEvidenceFor(string s,ref int r,ref int mo,ref int mc,ref long[] o,ref long[] c) { return -1; }\n'
        source+='public static void ResolveLive(int st,int r,int mo,int mc) {}\n'
    source+=CASES
    # Explicit absolute temp path keeps Git Bash and file tools on the same Windows directory.
    temp_root=Path('C:/Users/ADMINI~1/AppData/Local/Temp')
    with tempfile.TemporaryDirectory(prefix='clk_live_refs_',dir=temp_root) as tmp:
        path=Path(tmp)/'fixture.cs'; path.write_text(source,encoding='utf-8')
        command="$ErrorActionPreference='Stop'; Add-Type -Path '"+str(path)+"'; exit [ClockFixture]::Run()"
        result=subprocess.run(['powershell.exe','-NoProfile','-Command',command],capture_output=True,text=True,timeout=120)
        print(result.stdout.strip())
        if result.stderr: print(result.stderr.strip())
        if not re.search(r'RESULT cases=\d+ failures=\d+',result.stdout):
            raise RuntimeError('Fixture did not execute; compile/setup failure is not a regression result')
        return result.returncode


if __name__=='__main__':
    raise SystemExit(main())
