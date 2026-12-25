#ifndef GF_EXECUTION_RUNTIME
#define GF_EXECUTION_RUNTIME
// ExecutionRuntime.mqh - Gotobi Fix
// Author: Osamwonyi Eric (@You_FoundEric)
// Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)
//
// Market-access adapter. Everything that touches the terminal lives here: standard clock adapter (CLK-ADAPTER),
// ownership, sizing validation, order send/confirm, exact-position closes, recovery, journal.
// Requires the shell's inputs (declared in GotobiFix.mq5 before this include).
#include "StrategyEngine.mqh"

// ===== CLK-ADAPTER 1.14 BEGIN =================================================================================
// STANDARD BLOCK - paste verbatim below CLK-CORE. Do not edit per EA.
//
// ZERO CONFIGURATION. There are no clock inputs. The EA must not ask the operator what time it is, what
// the broker's offset is, or which DST rule the broker follows: it derives all of it from evidence it
// already has (the price series it trades, the server clock, and a learned per-server profile), and it
// never consults the PC clock for anything but a sanity bound.
//
//   no inputs, no files to edit, nothing to set in the tester or on a live chart.
//   an integrator who must pin a broker can #define CLK_FORCE_RULE / CLK_FORCE_BASE_MINUTES before this
//   block is included. That is a code decision recorded in the source, never a user-facing toggle.
//
// Public API (everything else is internal):
//   int      ClkInit()                    reset state, seed the compiled/scheduled clock if any  -> INIT_* code
//   void     ClkRefresh(datetime nowSrv)  call first on every tick/timer pass: resolves, cross-checks, sets flags
//   datetime ClkNowServer()               current server time (tester: TimeCurrent, live: TimeTradeServer)
//   datetime ClkNowUtc(datetime nowSrv)   current UTC; 0 only while unresolved
//   datetime ClkStampToUtc(datetime s)    UTC of a past server stamp (bar/position/deal); fold -> first occurrence
//   datetime ClkUtcToServerTime(datetime) server wall time of a UTC instant (chart objects, expirations)
//   bool     ClkOK()                      mapping is trustworthy. false = genuine conflict: flatten owned risk
//   bool     ClkEntryOK()                 new signals allowed (ClkOK and no transition-skew wait)
//   bool     ClkGaveUp()                  tester only: the clock can never resolve; the EA should ExpertRemove() (fail fast)
//   string   ClkText() / ClkNote() / ClkSource() / ClkAnchorAudit() / int ClkRule() / int ClkBase()  for panels and journals
//
// Resolution ladder (first hit wins; the source is always labelled; a resolved mapping is frozen, never re-sampled):
//   COMPILED  CLK_FORCE_RULE was defined in this EA's source: an explicit, dated code decision. Outranks everything.
//   LEARNED   a profile any standard EA wrote here: Common\Files\clock_profile_<hash>.txt (live/demo run on this server)
//   LIVE      live only: rule proven from weekly-open history, base from TimeTradeServer()-TimeGMT(), PC clock only as
//             a sanity bound. Thin history gives LIVE_PROVISIONAL, which needs no trading pause.
//   ANCHORED  tester: base from the weekly CLOSE constant, accepted only when the OPEN constant independently agrees.
//             Two labelled shapes: close 17:00 NY with open 17:00/18:00 NY (FX/US week), and close 16:00 NY with
//             open 18:00 NY (24/5 CFD index, last M15 bar 15:45). A source pin or learned live profile outranks both.
//   ANCHORED-REF tester: same anchor, but proved on a standard-hours series on the same server because the
//             traded symbol cannot prove it (European-hours index, early-close index, 24/7 crypto).
//             A labelled assumption; a profile outranks it.
//   SEGMENTED tester: the broker changed its clock during the sample, so no single constant fits. Weekly evidence is
//             grouped into dated (rule, base) segments; the absolute base still rests on the labelled open-hour
//             assumption, the CHANGES between segments are measured. Every segment needs >= CLK_SEG_MIN_WEEKS weeks.
//   none      unresolved: no entries, no default offset. The EA says why once, then refuses to guess.
//
// ANCHOR AUDIT. The tester's unprovable fact is the weekly close hour (17:00 or 16:00 NY). A live/demo run knows the
// broker's real offset, so every LIVE resolution also computes what the close anchor WOULD have produced and records
// the verdict (agree / DISAGREE / n/a) in the log and in the learned profile's 9th field. `tools/clk_audit_report.py`
// summarises the profiles: any DISAGREE broker needs one live/demo run, because its tester runs would be
// shifted. That turns "assumed" into "audited on N brokers" without asking anyone for anything.
//   SHARED-LIVE live only: a fresh, fully recorded LIVE/LIVE-REF proof from another instance on this server,
//             accepted only when its predicted current offset agrees with the observed live offset.
//   LIVE-REF  live only: another already-open/selected series proves the rule, with the base measured live.
//             No reference symbol is added to Market Watch; provisional results are never shared as proof.
#define CLK_ADAPTER_VERSION "1.14"

// ---- configuration, in code, not in the UI -------------------------------------------------------------
// Optional: #define CLK_FORCE_RULE CLK_RULE_US and CLK_FORCE_BASE_MINUTES 120 before this block to pin a
// broker in an EA's source. Left undefined, the adapter resolves by itself.
#ifdef CLK_FORCE_RULE
const int  ClkCfgForcedRule  = CLK_FORCE_RULE;
#ifndef CLK_FORCE_BASE_MINUTES
#define CLK_FORCE_BASE_MINUTES 0
#endif
const int  ClkCfgForcedBase  = CLK_FORCE_BASE_MINUTES;
const bool ClkCfgForced      = true;
#else
const int  ClkCfgForcedRule  = CLK_RULE_NONE;
const int  ClkCfgForcedBase  = CLK_BASE_INVALID;
const bool ClkCfgForced      = false;
#endif
// The mapping is never taken from the operator: AUTO mode, anchored in the tester, evidence symbol = the chart.
const int  ClkCfgMode        = CLK_MODE_AUTO;
const int  ClkCfgAnchor      = CLK_ANCHOR_AUTO;
#define CLK_BARS_LOOKBACK   40000          // M15 bars (~83 weeks) of history used as evidence
#define CLK_TOL_SEC         300
#define CLK_SKEW_HOURS      12

int      clkRule=CLK_RULE_NONE;
int      clkBase=0;
int      clkCandRule[];
int      clkCandBase[];
int      clkCandN=0;
bool     clkResolved=false;
bool     clkProvisional=false;
bool     clkOkFlag=false;
bool     clkSkew=false;
bool     clkIgnoreProfile=false;
bool     clkGaveUp=false;
string   clkSource="none";
string   clkNote="not resolved";
datetime clkRetry=0;
datetime clkLastUtc=0;
datetime clkLogAt=0;
string   clkLogLast="";
int      clkEvWeeks=0;
int      clkEvCloses=0;                         // completed-week observations recorded with a shared live proof
int      clkEvHits=0;
int      clkEvMargin=0;
long     clkFoldFirstCount=0;
long     clkGapCount=0;
datetime clkSegFrom[]; int clkSegRule[]; int clkSegBase[]; int clkSegWeeksArr[]; int clkSegN=0;

void ClkLog(string msg)
{
   datetime t=TimeLocal();
   if(msg==clkLogLast && t-clkLogAt<60) return;
   clkLogLast=msg; clkLogAt=t; Print(msg);
}
uint ClkHash(string s)
{
   uint h=2166136261;
   for(int i=0;i<StringLen(s);i++) h=(h^(uint)StringGetCharacter(s,i))*16777619;
   return h;
}
bool     ClkOK()      { return clkResolved && clkOkFlag; }
bool     ClkEntryOK() { return clkResolved && clkOkFlag && !clkSkew; }
bool     ClkGaveUp()  { return clkGaveUp; }
int      ClkRule()    { return clkRule; }
int      ClkBase()    { return clkBase; }
string   ClkSource()  { return clkSource; }
string   ClkNote()    { return clkNote; }
string   ClkText()
{
   if(!clkResolved) return "UNRESOLVED";
   string clkTxt=StringFormat("%s %+dm [%s]",clkRule==CLK_RULE_US?"US-DST":clkRule==CLK_RULE_EU?"EU-DST":"fixed",clkBase,clkSource);
   return (clkSegN>1) ? StringFormat("%s x%d",clkTxt,clkSegN) : clkTxt;
}
datetime ClkNowServer()
{
   if(MQLInfoInteger(MQL_TESTER)) return TimeCurrent();
   return (datetime)MathMax((long)TimeCurrent(),(long)TimeTradeServer());
}
int ClkInit()
{
   if(ClkCfgForced && (ClkCfgForcedBase<-720 || ClkCfgForcedBase>840 || (ClkCfgForcedBase%15)!=0 || ClkCfgForcedRule<0 || ClkCfgForcedRule>2))
   { Print("CLK_INIT_FAIL CLK_FORCE_BASE_MINUTES must be a multiple of 15 in [-720,840] and CLK_FORCE_RULE 0..2"); return INIT_PARAMETERS_INCORRECT; }
   clkGaveUp=false; clkResolved=false; clkProvisional=false; clkOkFlag=false; clkSkew=false; clkIgnoreProfile=false;
#ifdef CLK_TEST_IGNORE_PROFILE
   clkIgnoreProfile=true;                 // TEST BUILDS ONLY: isolate a rung that a learned profile would shadow
#endif
   clkSource="none"; clkNote="not resolved"; clkAnchorAudit=""; clkRetry=0; clkLastUtc=0; clkCandN=0;
   clkEvWeeks=0; clkEvCloses=0; clkEvHits=0; clkEvMargin=0; clkFoldFirstCount=0; clkGapCount=0; clkSegN=0;
   ArrayResize(clkEvidenceRefs,0); clkEvidenceRefsBuilt=false; clkRefPos=0;
   return INIT_SUCCEEDED;
}
string clkAnchorAudit="";                       // "agree" | "DISAGREE" | "n/a" | "" (not a live resolution)
string   ClkAnchorAudit() { return clkAnchorAudit; }

// ---- candidate bookkeeping ----------------------------------------------------------------------------------------
void ClkSetCandidates(int n,int &rules[],int &bases[])
{
   clkSegN=0;
   ArrayResize(clkCandRule,n); ArrayResize(clkCandBase,n); clkCandN=n;
   for(int i=0;i<n;i++) { clkCandRule[i]=rules[i]; clkCandBase[i]=bases[i]; }
   clkRule=clkCandRule[0]; clkBase=clkCandBase[0]; clkResolved=true;
}
void ClkSetSingle(int rule,int base,string source)
{
   int r[]; int b[];
   ArrayResize(r,1); ArrayResize(b,1); r[0]=rule; b[0]=base;
   ClkSetCandidates(1,r,b);
   clkSource=source; clkProvisional=false; clkOkFlag=true; clkSkew=false;
}
// A dated schedule is the only resolution that can describe a broker whose clock changed mid-sample. The absolute base
// still rests on one labelled assumption (the feed's weekly open hour); the changes between segments are measured.
void ClkSetSegments(datetime &from[],int &rules[],int &bases[],int &weeks[],int n,int covered,int openNY)
{
   ArrayResize(clkSegFrom,n); ArrayResize(clkSegRule,n); ArrayResize(clkSegBase,n); ArrayResize(clkSegWeeksArr,n);
   for(int i=0;i<n;i++) { clkSegFrom[i]=from[i]; clkSegRule[i]=rules[i]; clkSegBase[i]=bases[i]; clkSegWeeksArr[i]=weeks[i]; }
   int rr[]; int bb[];
   ArrayResize(rr,1); ArrayResize(bb,1); rr[0]=rules[n-1]; bb[0]=bases[n-1];
   ClkSetCandidates(1,rr,bb);
   clkSegN=n;                                   // ClkSetCandidates clears the schedule; restore it
   clkSource="SEGMENTED"; clkProvisional=false; clkOkFlag=true; clkSkew=false;
   clkNote=StringFormat("%d dated segments (%d weeks); absolute base assumes the feed opens %02d:00 NY",n,covered,openNY);
   ClkJournal(StringFormat("CLK_ASSUMPTION %s; a learned live profile outranks this",ClkText()));
}
bool ClkTrySchedule(datetime &opens[],datetime &closes[])
{
   if(ArraySize(opens)<CLK_SEG_MIN_WEEKS*2) return false;
   datetime f[]; int r[]; int b[]; int w[]; int covered=0;
   int n=ClkScheduleFromEvidence(opens,ArraySize(opens),closes,ArraySize(closes),18,f,r,b,w,covered);
   int openNY=18;
   if(n<2)
   {
      n=ClkScheduleFromEvidence(opens,ArraySize(opens),closes,ArraySize(closes),17,f,r,b,w,covered);
      openNY=17;
   }
   if(n<2) return false;
   ClkSetSegments(f,r,b,w,n,covered,openNY);
   return true;
}
// ---- evidence ---------------------------------------------------------------------------------------------------
string clkEvSymbol="";                              // the series that proved the clock ("" = chart symbol)
string ClkEvidenceSymbolName() { return clkEvSymbol!="" ? clkEvSymbol : _Symbol; }
// References come only from open charts, never from the terminal's selected-symbol catalogue.
// SYMBOL_SELECT alone includes invisible conversion pairs; it is not evidence that the user loaded a symbol.
bool ClkIsOpenChart(string sym)
{
   for(long chart=ChartFirst();chart>=0;chart=ChartNext(chart))
      if(ChartSymbol(chart)==sym) return true;
   return false;
}
bool ClkIsLoadedRef(string sym)
{
   if(sym=="" || !ClkIsOpenChart(sym) || SymbolInfoInteger(sym,SYMBOL_SELECT)==0 ||
      SymbolInfoDouble(sym,SYMBOL_TRADE_CONTRACT_SIZE)<=0.0) return false;
   string path=SymbolInfoString(sym,SYMBOL_PATH); StringToLower(path);
   return path!="" && StringFind(path,"crypto")<0;
}
void ClkAddEvidenceRef(string sym,string &refs[])
{
   if(sym==_Symbol || ArraySize(refs)>=6 || !ClkIsLoadedRef(sym)) return;
   for(int i=0;i<ArraySize(refs);i++) if(refs[i]==sym) return;
   int n=ArraySize(refs); ArrayResize(refs,n+1); refs[n]=sym;
}
void ClkBuildEvidenceRefs(string &out[])
{
   ArrayResize(out,0);
   for(long chart=ChartFirst();chart>=0 && ArraySize(out)<6;chart=ChartNext(chart))
      ClkAddEvidenceRef(ChartSymbol(chart),out);
}
string clkEvidenceRefs[];
bool clkEvidenceRefsBuilt=false;
string ClkEvidenceSymbolAt(int attempt)
{
   if(attempt==0) return _Symbol;
   if(!clkEvidenceRefsBuilt) { ClkBuildEvidenceRefs(clkEvidenceRefs); clkEvidenceRefsBuilt=true; }
   int i=attempt-1;
   if(i<0 || i>=ArraySize(clkEvidenceRefs)) return "";
   string sym=clkEvidenceRefs[i];
   return ClkIsLoadedRef(sym) ? sym : "";                    // respect a symbol the user hid after the snapshot
}
int ClkEvidenceFor(string sym,int &rule,int &modeOpen,int &modeClose,datetime &opensOut[],datetime &closesOut[])
{
   datetime bars[];
   datetime opens[];
   datetime closes[];
   clkEvWeeks=0; clkEvCloses=0; clkEvHits=0; clkEvMargin=0; rule=-1; modeOpen=0; modeClose=0;
   ArrayResize(opensOut,0); ArrayResize(closesOut,0);
   // The user owns these selections. Never borrow, stamp or re-select a reference behind their back.
   if(sym!=_Symbol && (!ClkIsOpenChart(sym) || SymbolInfoInteger(sym,SYMBOL_SELECT)==0)) return -1;
   datetime touch[];
   CopyTime(sym,PERIOD_M15,0,1,touch);                       // queues the sync; the copy below may still be short
   int got=CopyTime(sym,PERIOD_M15,0,CLK_BARS_LOOKBACK,bars);
   if(got<4000) return -1;                                   // still downloading: try again on the next pass
   clkEvWeeks=ClkWeekOpens(bars,got,opens);
   int nClose=ClkWeekCloses(bars,got,closes);
   clkEvCloses=nClose;
   ArrayCopy(opensOut,opens);
   ArrayCopy(closesOut,closes);
   return ClkInferRule(opens,clkEvWeeks,closes,nClose,rule,clkEvHits,clkEvMargin,modeOpen,modeClose);
}
int ClkEvidence(int &rule,int &modeOpen,int &modeClose,datetime &opensOut[],datetime &closesOut[])
{
   return ClkEvidenceFor(ClkEvidenceSymbolName(),rule,modeOpen,modeClose,opensOut,closesOut);
}
int ClkEvidence(int &rule,int &modeOpen,int &modeClose) { datetime eo[],ec[]; return ClkEvidence(rule,modeOpen,modeClose,eo,ec); }

// Live fallback over already-loaded series. The chart's own history was tested by ClkResolve first.
int clkRefPos=0;
bool clkRefPending=false;
string clkDeadRefs[];       // failed during this walk; a scoped, expiring memo avoids needless repeat walks
string clkRefSym[];         // per reference: the series name
int    clkRefTried[];       // per reference: reads since it last showed progress
int    clkRefWeeks[];       // per reference: weeks of weekly opens seen on the last read
string clkRefsNote="";      // the walk was skipped or given up: the reason, said once in the EA's own note
#define CLK_PROOF_WEEKS   60    // a reference is judged useless only once it holds this many weeks of opens
#define CLK_REF_MAX_READS 200   // ...but a feed that never reaches them is given up on instead of read forever
#define CLK_CLAIM         "CLK_OWN_"   // "this selection is ours": survives a terminal closed mid-read
int ClkRefBook(const string sym)
{
   for(int i=0;i<ArraySize(clkRefSym);i++) if(clkRefSym[i]==sym) return i;
   int n=ArraySize(clkRefSym);
   ArrayResize(clkRefSym,n+1); ArrayResize(clkRefTried,n+1); ArrayResize(clkRefWeeks,n+1);
   clkRefSym[n]=sym; clkRefTried[n]=0; clkRefWeeks[n]=-1;
   return n;
}
// One read of a reference. More weeks than last time means the download is alive, so the read counter restarts.
int ClkRefNoteRead(const string sym)
{
   int i=ClkRefBook(sym);
   if(clkEvWeeks>clkRefWeeks[i]) { clkRefWeeks[i]=clkEvWeeks; clkRefTried[i]=0; }
   return ++clkRefTried[i];
}
// Retire stale selections left by OLD builds only. New builds never create selection claims.
// An open chart takes ownership of its symbol: clear the old claim without touching that selection.
void ClkDropStaleLoans()
{
   for(int i=SymbolsTotal(true)-1;i>=0;i--)
   {
      string sym=SymbolName(i,true);
      if(sym=="") continue;
      string claim=CLK_CLAIM+sym;
      if(!GlobalVariableCheck(claim)) continue;
      if(TimeLocal()-(datetime)GlobalVariableGet(claim)<300) continue;
      if(ClkIsOpenChart(sym)) { GlobalVariableDel(claim); continue; }
      ResetLastError();
      if(!SymbolSelect(sym,false))
      {
         ClkLog(StringFormat("CLK_REF_CLEANUP_FAILED %s remains selected; terminal error=%d",sym,GetLastError()));
         continue;                                         // failed cleanup keeps its claim for a later retry
      }
      GlobalVariableDel(claim);                             // successful housekeeping is silent
   }
}
bool ClkRefIsDead(string sym)
{
   for(int i=0;i<ArraySize(clkDeadRefs);i++) if(clkDeadRefs[i]==sym) return true;
   return false;
}
void ClkRefMarkDead(string sym)
{
   if(sym==_Symbol || ClkRefIsDead(sym)) return;
   int n=ArraySize(clkDeadRefs); ArrayResize(clkDeadRefs,n+1); clkDeadRefs[n]=sym;
}
// ---- expiring negative memo, scoped to the exact loaded candidate set -----------------------------------
#define CLK_NOPROOF_HOURS 12
string ClkRefsFile() { return "clock_refs_"+IntegerToString(ClkHash(AccountInfoString(ACCOUNT_SERVER)))+".txt"; }
bool ClkProofInteger(string text,long &value)
{
   StringTrimLeft(text); StringTrimRight(text);
   if(text=="" || StringLen(text)>20) return false;
   value=StringToInteger(text);
   return IntegerToString(value)==text;                    // no partial parse, leading junk or silent zero
}
string ClkRefsKey()
{
   string refs[]; ArrayCopy(refs,clkEvidenceRefs);
   for(int i=0;i<ArraySize(refs);i++)
      for(int j=i+1;j<ArraySize(refs);j++)
         if(StringCompare(refs[i],refs[j])>0) { string tmp=refs[i]; refs[i]=refs[j]; refs[j]=tmp; }
   string key="";
   for(int i=0;i<ArraySize(refs);i++)
      if(ClkIsLoadedRef(refs[i])) key+=IntegerToString(StringLen(refs[i]))+":"+refs[i]+"|";
   return key;
}
bool ClkRefsGivenUp()
{
   string key=ClkRefsKey();
   if(key=="") return false;
   int h=FileOpen(ClkRefsFile(),FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE) return false;
   string version="",server="",stamp="",savedKey="";
   if(!FileIsEnding(h)) version=FileReadString(h);
   if(!FileIsEnding(h)) server=FileReadString(h);
   if(!FileIsEnding(h)) stamp=FileReadString(h);
   if(!FileIsEnding(h)) savedKey=FileReadString(h);
   FileClose(h);
   long written=0;
   if(version!="loaded-1" || server!=AccountInfoString(ACCOUNT_SERVER) || savedKey!=key ||
      !ClkProofInteger(stamp,written)) return false;         // old catalogue-wide memos are not applicable
   return written>0 && TimeGMT()>=written && TimeGMT()-written<CLK_NOPROOF_HOURS*3600;
}
void ClkRefsGiveUp()
{
   string key=ClkRefsKey();
   if(key=="") return;
   int h=FileOpen(ClkRefsFile(),FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE) return;
   FileWriteString(h,"loaded-1\r\n"+AccountInfoString(ACCOUNT_SERVER)+"\r\n"+
                     IntegerToString((long)TimeGMT())+"\r\n"+key+"\r\n");
   FileClose(h);
}
int ClkAnchorBase(int &rule,int &modeOpen,int &modeClose,int &openNY,string &usedSym)
{
   openNY=0; usedSym=""; clkRefPending=false; clkRefsNote="";
   if(MQLInfoInteger(MQL_TESTER)) return CLK_BASE_INVALID;   // tester never synchronises foreign symbols
   int observed=0;
   if(!ClkLiveOffset(observed)) return CLK_BASE_INVALID;
   datetime utc=TimeGMT();
   ClkBuildEvidenceRefs(clkEvidenceRefs); clkEvidenceRefsBuilt=true;
   if(ClkRefsGivenUp())
   { clkRefsNote="DST rule unproven from loaded history; current live offset is used"; return CLK_BASE_INVALID; }
   ArrayResize(clkDeadRefs,0);                               // changed inventory or expired memo permits new evidence
   bool anyHistory=false, triedAny=false;
   for(int tried=0;tried<8;tried++)
   {
      string sym=ClkEvidenceSymbolAt(clkRefPos);
      clkRefPos=(clkRefPos+1)%8;
      if(sym=="" || sym==_Symbol || ClkRefIsDead(sym)) continue;
      triedAny=true;
      datetime eo[],ec[];
      int st=ClkEvidenceFor(sym,rule,modeOpen,modeClose,eo,ec);
      int reads=ClkRefNoteRead(sym);
      if(st<0) { clkRefPending=true; continue; }
      anyHistory=true;
      int b=st==1 ? ClkBaseFromLive(observed,rule,utc) : CLK_BASE_INVALID;
      int b17=ClkBaseFromAnchor(modeOpen,17), b18=ClkBaseFromAnchor(modeOpen,18);
      if(st==1 && b!=CLK_BASE_INVALID && (b==b17 || b==b18))
      {
         openNY=b==b17 ? 17 : 18;
         usedSym=sym; clkRefPending=false;
         return b;                                         // identical live/open-anchor guard to the own-series rung
      }
      if(clkEvWeeks<CLK_PROOF_WEEKS && reads<=CLK_REF_MAX_READS)
      { clkRefPending=true; continue; }
      ClkRefMarkDead(sym);
   }
   if(!anyHistory && triedAny) clkRefPending=true;
   int cands=0,live=0;
   for(int i=0;i<8;i++)
   {
      string c=ClkEvidenceSymbolAt(i);
      if(c=="" || c==_Symbol) continue;
      cands++;
      if(!ClkRefIsDead(c)) live++;
   }
   if(cands>0 && live==0)
   {
      clkRefsNote="DST rule unproven from loaded history; current live offset is used";
      ClkRefsGiveUp();
   }
   return CLK_BASE_INVALID;
}
bool ClkLiveOffset(int &obsSec)                    // server-minus-UTC on the 15-minute grid, with a PC-clock sanity bound
{
   if(MQLInfoInteger(MQL_TESTER) || !TerminalInfoInteger(TERMINAL_CONNECTED)) return false;
   datetime ts=TimeTradeServer(), gmt=TimeGMT();
   if(ts<=0 || gmt<=0) return false;
   long raw=(long)(ts-gmt);
   long r=(long)MathRound((double)raw/900.0)*900;
   if(MathAbs(raw-r)>CLK_TOL_SEC)
   { clkNote=StringFormat("PC clock is %d s off the server's 15-minute grid: fix PC time/timezone",(int)(raw-r)); return false; }
   obsSec=(int)r;
   return true;
}
// ---- data files -------------------------------------------------------------------------------------------------
string ClkServerKey()
{
   string s=AccountInfoString(ACCOUNT_SERVER);
   StringReplace(s,",",";");
   return s;
}
string ClkProfileFile() { return "clock_profile_"+IntegerToString(ClkHash(AccountInfoString(ACCOUNT_SERVER)))+".txt"; }
// ---- one journal slot per machine ---------------------------------------------------------------------
// The clock belongs to the server, so its announcement belongs to the server too. The first EA to resolve a
// decision claims the slot; every other EA on the same server is silent about that same decision.
string ClkJournalFile() { return "clock_journal_"+IntegerToString(ClkHash(AccountInfoString(ACCOUNT_SERVER)))+".txt"; }
bool ClkJournalClaim(string decision)
{
   string want=decision+","+TimeToString(TimeGMT(),TIME_DATE);
   int h=FileOpen(ClkJournalFile(),FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h!=INVALID_HANDLE)
   {
      string line="";
      if(!FileIsEnding(h)) line=FileReadString(h);
      FileClose(h);
      StringTrimLeft(line); StringTrimRight(line);
      if(line==want) return false;                       // another EA already announced this decision today
   }
   h=FileOpen(ClkJournalFile(),FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE) return true;                    // cannot claim: speak rather than hide a decision
   FileWriteString(h,want+"\r\n");
   FileClose(h);
   return true;
}
void ClkJournal(string text) { if(ClkJournalClaim(ClkText())) Print(text); }
void ClkJournalFmt(string fmt) { if(ClkJournalClaim(ClkText())) Print(fmt); }
bool ClkReadLine(int h,string &line)
{
   while(!FileIsEnding(h))
   {
      line=FileReadString(h);
      StringTrimLeft(line); StringTrimRight(line);
      if(line!="" && StringGetCharacter(line,0)!='#') return true;
   }
   return false;
}
void ClkLearnedWrite()                              // live: hand the verified clock to the tester (shared by every EA on this machine)
{
#ifdef CLK_TRACE_WRITER
   PrintFormat("CLK_WRITE tester=%d prog=%s symbol=%s base=%d src=%s",MQLInfoInteger(MQL_TESTER),MQLInfoString(MQL_PROGRAM_NAME),_Symbol,clkBase,clkSource);
#endif
   int h=FileOpen(ClkProfileFile(),FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE) return;
   FileWriteString(h,StringFormat("%s,%d,%d,%s,%I64d,%d,%d,%d,%s,%d\r\n",ClkServerKey(),clkRule,clkBase,
                                clkSource,(long)TimeGMT(),clkEvWeeks,clkEvHits,clkEvMargin,clkAnchorAudit,clkEvCloses));
   FileClose(h);
}
bool ClkLearnedRead(int &rule,int &base)
{
   int h=FileOpen(ClkProfileFile(),FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE) return false;
   string line; bool ok=false;
   if(ClkReadLine(h,line))
   {
      string f[];
      if(StringSplit(line,',',f)>=3 && f[0]==ClkServerKey())
      {
         int rr=(int)StringToInteger(f[1]); int bb=(int)StringToInteger(f[2]);
         int nf=StringSplit(line,',',f);
         long written=(nf>=5) ? (long)StringToInteger(f[4]) : 0;          // when the live proof was written
         bool stale=(written>0 && (long)TimeGMT()-written>180*86400);
         if(stale) ClkLog("CLK_PROFILE_STALE the learned profile is older than 180 days; ignoring it for this run");
         else if(rr>=0 && rr<=2 && bb>=-720 && bb<=840 && (bb%15)==0) { rule=rr; base=bb; ok=true; }
      }
   }
   FileClose(h);
   return ok;
}
// Shared LIVE proofs expire independently of tester profiles. Readers never refresh their evidence timestamp.
#define CLK_SHARED_PROOF_SECONDS 86400
bool ClkVerifiedLiveProof(string line,int observedSec,datetime utc,int &rule,int &base)
{
   string f[];
   if(StringSplit(line,',',f)!=10 || f[0]!=ClkServerKey() ||
      (f[3]!="LIVE" && f[3]!="LIVE-REF")) return false;
   long r=0,b=0,written=0,weeks=0,hits=0,margin=0,closes=0;
   if(!ClkProofInteger(f[1],r) || !ClkProofInteger(f[2],b) || !ClkProofInteger(f[4],written) ||
      !ClkProofInteger(f[5],weeks) || !ClkProofInteger(f[6],hits) || !ClkProofInteger(f[7],margin) ||
      !ClkProofInteger(f[9],closes)) return false;
   if(r<0 || r>2 || b<-720 || b>840 || b%15!=0 || written<=0 || utc<written ||
      utc-written>CLK_SHARED_PROOF_SECONDS) return false;
   if(weeks<CLK_MIN_WEEKS || weeks>CLK_MAX_WEEKS || closes<CLK_MIN_WEEKS-1 || closes>CLK_MAX_WEEKS ||
      MathAbs(weeks-closes)>1 || hits<0 || hits>weeks+closes || margin<CLK_MIN_MARGIN || margin>hits ||
      hits*100<(weeks+closes)*85) return false;
   if(f[8]!="agree" && f[8]!="DISAGREE" && f[8]!="n/a") return false;
   long expected=(long)ClkUtcToServer(utc,(int)r,(int)b)-(long)utc;
   if(MathAbs(expected-observedSec)>CLK_TOL_SEC) return false;
   rule=(int)r; base=(int)b;
   return true;
}
bool ClkReadLiveProof(int observedSec,datetime utc,int &rule,int &base)
{
   int h=FileOpen(ClkProfileFile(),FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE) return false;
   string line="";
   bool read=ClkReadLine(h,line);
   FileClose(h);
   return read && ClkVerifiedLiveProof(line,observedSec,utc,rule,base);
}
bool ClkTryLiveFallback()
{
   if(MQLInfoInteger(MQL_TESTER)) return false;
   int observed=0;
   if(!ClkLiveOffset(observed)) return false;
   datetime utc=TimeGMT();
   bool confirming=clkResolved && clkProvisional;
   int rule=-1,base=CLK_BASE_INVALID;
   if(!clkIgnoreProfile && ClkReadLiveProof(observed,utc,rule,base))
   {
      ClkSetSingle(rule,base,"SHARED-LIVE");
      clkNote="fresh verified live proof from another instance on this server";
      if(confirming) ClkJournal("CLK_CONFIRMED "+ClkText()+" from verified same-server evidence");
      return true;                                         // no history requests or evidence refresh/write
   }
   int mo=0,mc=0,on=0; string used="";
   base=ClkAnchorBase(rule,mo,mc,on,used);
   if(base==CLK_BASE_INVALID || used=="") return false;
   ClkSetSingle(rule,base,"LIVE-REF");
   clkNote=StringFormat("clock verified from already-loaded history (%d weekly opens)",clkEvWeeks);
   int anchorOpen=0,anchorBase=ClkBaseFromCloseAnchor(mo,mc,anchorOpen);
   clkAnchorAudit=anchorBase==CLK_BASE_INVALID ? "n/a" : (anchorBase==base ? "agree" : "DISAGREE");
   ClkLearnedWrite();                                       // only newly proven history can publish a shared proof
   if(confirming) ClkJournal("CLK_CONFIRMED "+ClkText()+" from already-loaded history");
   return true;
}
// ---- resolution ---------------------------------------------------------------------------------------------------
void ClkResolve(datetime nowSrv)
{
   if((clkResolved && !clkProvisional) || nowSrv<clkRetry) return;
   clkRetry=nowSrv+(clkProvisional?300:30);
   bool tester=(MQLInfoInteger(MQL_TESTER)!=0);
   if(ClkCfgForced) { ClkSetSingle(ClkCfgForcedRule,ClkCfgForcedBase,"COMPILED"); clkNote="pinned in source (CLK_FORCE_RULE)"; return; }
   int rule=-1, mo=0, mc=0;
   datetime evOpen[], evClose[];
   int st=ClkEvidence(rule,mo,mc,evOpen,evClose);
   if(tester)
   {
      int lrule=0, lbase=0;
      if(!clkIgnoreProfile && ClkLearnedRead(lrule,lbase))   // a stale learned profile must be ignorable too
      {
         if(st==1 && rule!=lrule) { clkNote="LEARNED_CONFLICT: learned profile disagrees with tester history; delete "+ClkProfileFile(); ClkLog("CLK "+clkNote); return; }
         ClkSetSingle(lrule,lbase,"LEARNED"); clkNote="profile learned by a live run";
         ClkJournal(StringFormat("CLK_LEARNED %s from a profile written by an earlier run on this server",ClkText()));
         return;
      }
      {
         if(st!=1)
         {
            // No single constant fits: either the history is still thin, or the broker changed its clock mid-sample.
            // A dated schedule resolves the second case; short history still just waits.
            if(ClkTrySchedule(evOpen,evClose)) return;
            clkNote=StringFormat("waiting for weekly history to prove the DST rule (%d weeks, status %d)",clkEvWeeks,st);
            return;
         }
         int ab=CLK_BASE_INVALID, on=0, cn=0; string used="";
         ab=ClkBaseFromCloseAnchor(mo,mc,on,cn);
         if(ab!=CLK_BASE_INVALID) used=_Symbol;
         if(ab==CLK_BASE_INVALID) ab=ClkAnchorBase(rule,mo,mc,on,used);   // a standard-hours series on this server
         string src=(used!="" && used!=_Symbol) ? "ANCHORED-REF" : "ANCHORED";
         if(ab==CLK_BASE_INVALID && clkRefPending)
         {
            clkNote="waiting for a reference series to synchronise (the traded feed cannot prove the clock)";
            return;
         }
         if(ab==CLK_BASE_INVALID)
         {
            clkNote="tester clock anchor failed (see Experts log)"; clkGaveUp=true;
            ClkLog(StringFormat("CLK_GIVE_UP tester history does not fit an accepted weekly shape "
                                "(close base %+dm @17NY/%+dm @16NY, open base %+dm @18NY). Only the traded feed is used; "
                                "a same-server profile from a verified live run can supply the mapping.",
                                ClkBaseFromAnchor(mc,17),ClkBaseFromAnchor(mc,16),ClkBaseFromAnchor(mo,18)));
            return;
         }
         ClkSetSingle(rule,ab,src);
         clkNote=(used==_Symbol)
            ? StringFormat("ASSUMPTION: weekly close %d:00 NY, feed opens %d:00 NY; confirm with a live profile",cn,on)
            : StringFormat("ASSUMPTION: proved on %s (standard hours on this server), traded feed cannot prove it",used);
         ClkJournal(StringFormat("CLK_ASSUMPTION %s base %+dm; a learned live profile outranks this",ClkText(),ab));
         return;
      }
   }
   // Own-series inference has priority. Otherwise reuse verified same-server evidence or test loaded series.
   // Merely copying another provisional offset would not establish a DST rule.
   if(st!=1 && ClkTryLiveFallback()) return;
   int obs=0;
   if(!ClkLiveOffset(obs)) { if(clkNote=="" || clkNote=="not resolved") clkNote="live server offset not observable yet"; return; }
   datetime gmt=TimeGMT();
   if(st==1)
   {
      int base=ClkBaseFromLive(obs,rule,gmt);
      if(base==CLK_BASE_INVALID) { clkNote="observed offset does not fit the inferred rule on a 15-minute grid"; return; }
      int b17=ClkBaseFromAnchor(mo,17), b18=ClkBaseFromAnchor(mo,18);       // independent guard against a wrong PC timezone
      if(base!=b17 && base!=b18)
      { clkNote=StringFormat("live base %+dm contradicts the weekly-open anchor (%+dm @17NY, %+dm @18NY): check PC timezone",base,b17,b18); ClkLog("CLK "+clkNote); return; }
      ClkSetSingle(rule,base,"LIVE"); clkNote=StringFormat("rule inferred from %d weekly opens",clkEvWeeks);
      // Audit the tester's assumption against reality, on this broker, for free.
      { int anOpen=0; int anBase=ClkBaseFromCloseAnchor(mo,mc,anOpen);
        clkAnchorAudit=(anBase==CLK_BASE_INVALID) ? "n/a" : (anBase==base ? "agree" : "DISAGREE");
        ClkJournal(StringFormat("CLK_ANCHOR_AUDIT live=%+dm anchor=%s verdict=%s",base,
                    (anBase==CLK_BASE_INVALID)?"n/a":StringFormat("%+dm",anBase),clkAnchorAudit)); }
      ClkLearnedWrite();
      ClkJournal(StringFormat("CLK_RESOLVED %s weeks=%d hits=%d margin=%d",ClkText(),clkEvWeeks,clkEvHits,clkEvMargin));
      return;
   }
   if(clkResolved) return;                                  // provisional stays as learned; only resolved evidence replaces it
   int rs[]; int bs[];
   ArrayResize(rs,3); ArrayResize(bs,3);
   for(int i=0;i<3;i++)
   {
      rs[i]=i; bs[i]=ClkBaseFromLive(obs,i,gmt);
      if(bs[i]==CLK_BASE_INVALID) { clkNote="observed offset not on a 15-minute grid"; return; }
   }
   ClkSetCandidates(3,rs,bs);
   clkSource="LIVE_PROVISIONAL"; clkProvisional=true; clkOkFlag=true; clkSkew=false;
   clkNote=StringFormat("rule not yet proven (%d weeks, status %d): live offset narrows candidates",clkEvWeeks,st);
   if(clkRefsNote!="") clkNote=clkRefsNote;                   // the walk was skipped or gave up: say which, once
   ClkLog("CLK "+clkNote);
}
// Call first on every pass. Resolves, then (live) cross-checks the model against the observed server-minus-UTC offset.
//   consistent                       -> ok
//   inconsistent by exactly +-1h within 12h of the rule's DST change (broker switched at a different instant than the rule):
//                                       transition-skew wait: entries paused, nothing flattened, clears itself
//   inconsistent otherwise           -> genuine conflict: ClkOK()=false (EA flattens owned risk and stops entries)
bool clkAnnounced=false;
void ClkRefresh(datetime nowSrv)
{
   static bool swept=false;
   if(!swept && !MQLInfoInteger(MQL_TESTER)) { ClkDropStaleLoans(); swept=true; }
   ClkResolve(nowSrv);
   if(!clkResolved) { clkOkFlag=false; clkSkew=false; return; }
   if(!clkAnnounced)                     // one line per EA process: an EA's own log can always prove its clock
   {
      clkAnnounced=true;
      PrintFormat("CLK_EA %s symbol=%s clock=%s source=%s server=%s adapter=%s",
                  MQLInfoString(MQL_PROGRAM_NAME),_Symbol,ClkText(),clkSource,
                  AccountInfoString(ACCOUNT_SERVER),CLK_ADAPTER_VERSION);
   }
   if(MQLInfoInteger(MQL_TESTER) || !TerminalInfoInteger(TERMINAL_CONNECTED)) return;       // tester: nothing to observe; offline: keep verdict
   datetime ts=TimeTradeServer(), gmt=TimeGMT();
   if(ts<=0 || gmt<=0) return;
   long observed=(long)(ts-gmt);
   int kr[]; int kb[];
   ArrayResize(kr,3); ArrayResize(kb,3);
   int keep=0;
   for(int i=0;i<clkCandN && i<3;i++)
   {
      long diff=observed-(long)(ClkUtcToServer(gmt,clkCandRule[i],clkCandBase[i])-gmt);
      if(diff>=-CLK_TOL_SEC && diff<=CLK_TOL_SEC) { kr[keep]=clkCandRule[i]; kb[keep]=clkCandBase[i]; keep++; }
   }
   if(keep>0)
   {
      clkOkFlag=true; clkSkew=false;
      if(keep<clkCandN || kr[0]!=clkRule || kb[0]!=clkBase)
      {
         ClkSetCandidates(keep,kr,kb);
         clkProvisional=(keep>1);
         ClkJournal(StringFormat("CLK_NARROWED live offset leaves %d candidate(s): %s",keep,ClkText()));
      }
      return;
   }
   long dprim=observed-(long)(ClkUtcToServer(gmt,clkRule,clkBase)-gmt);
   long adprim=(dprim<0)?-dprim:dprim;
   if(adprim>=3600-CLK_TOL_SEC && adprim<=3600+CLK_TOL_SEC && ClkNearTransition(gmt,clkRule,CLK_SKEW_HOURS))
   {
      clkOkFlag=true; clkSkew=true;
      clkNote="transition skew: broker switched DST at a different instant than the rule; entries paused until the offset matches";
      ClkLog("CLK_SKEW "+clkNote);
      return;
   }
   clkOkFlag=false; clkSkew=false;
   clkNote=StringFormat("live offset %+dm matches no candidate clock (%s)",(int)(observed/60),ClkText());
   ClkLog("CLK_MISMATCH "+clkNote);
   if(clkSource=="LIVE" || clkSource=="LIVE-REF" || clkSource=="SHARED-LIVE" || clkProvisional)
   { clkResolved=false; clkProvisional=false; clkRetry=nowSrv+30; }
}
// ---- conversions ---------------------------------------------------------------------------------------------------
// Current UTC from the current server time. Fold hour: resolved with a lower bound (tester: previous resolved UTC;
// live: PC clock minus 2 min). Gap hour: deterministic and flagged. Never halts.
datetime ClkNowUtc(datetime nowSrv)
{
   if(!clkResolved || nowSrv<=0) return 0;
   datetime lb=MQLInfoInteger(MQL_TESTER) ? clkLastUtc : (datetime)(TimeGMT()-120);
   int conv;
   datetime u=(clkSegN>1) ? ClkServerToUtcSeg(nowSrv,clkSegFrom,clkSegRule,clkSegBase,clkSegN,lb,conv)
                          : ClkServerToUtc(nowSrv,clkRule,clkBase,lb,conv);
   if(conv==CLK_CONV_GAP) { clkGapCount++; ClkLog("CLK_GAP server time does not exist under the model; read with the pre-transition offset"); }
   else if(conv==CLK_CONV_FOLD_FIRST) clkFoldFirstCount++;
   clkLastUtc=u;
   return u;
}
// UTC of a PAST server stamp (position open time, bar time, deal time). A stamp inside a fold hour is ambiguous in
// principle; the first occurrence is returned (documented, deterministic).
datetime ClkStampToUtc(datetime stamp)
{
   if(!clkResolved || stamp<=0) return 0;
   int conv;
   if(clkSegN>1) return ClkServerToUtcSeg(stamp,clkSegFrom,clkSegRule,clkSegBase,clkSegN,0,conv);
   return ClkServerToUtc(stamp,clkRule,clkBase,0,conv);
}
datetime ClkUtcToServerTime(datetime utc)
{
   if(!clkResolved || utc<=0) return 0;
   if(clkSegN>1) return ClkUtcToServerSeg(utc,clkSegFrom,clkSegRule,clkSegBase,clkSegN);
   return ClkUtcToServer(utc,clkRule,clkBase);
}
// ===== CLK-ADAPTER 1.14 END ==================================================================================
// ===== NEWS-GUARD 2.0 BEGIN =====
//+------------------------------------------------------------------+
//|                                              NewsGuardCore.mqh   |
//|  Shared news blackout engine. One source for every EA.           |
//|                                                                  |
//|  The EA declares the inputs (same names, same comments, in the   |
//|  same order) and calls:                                          |
//|     NewsGuardConfigure(News_Impact, News_Window, "USD");          |
//|     NewsGuardPoll();                    // init and timer         |
//|     NewsGuardEntryBlocked()             // gate every entry       |
//|     NewsGuardBlackout()                 // cancel pendings        |
//|     NewsGuardModifyPaused(News_Block_Modification)  // trail/SL  |
//|     NewsGuardPreRelease()               // flatten lead           |
//|                                                                  |
//|  The tester is inert: no calendar exists for historical dates, so |
//|  the guard never changes a backtest. Live, an enabled guard that  |
//|  cannot read a usable calendar fails closed for entries only.     |
//+------------------------------------------------------------------+
#ifndef NEWS_GUARD_CORE_MQH
#define NEWS_GUARD_CORE_MQH

#define NG_URL        "https://nfs.faireconomy.media/ff_calendar_thisweek.json"
#define NG_BODY       "NewsFeed_ff_weekly.json"
#define NG_META       "NewsFeed_ff_weekly.meta"
#define NG_TTL        3600
#define NG_RETRY      300
#define NG_STALE_MAX  604800

struct NGEvent
{
   datetime timeUTC;
   string   title;
   string   impact;
};

NGEvent  g_ngEvents[];
int      g_ngImpact        = 0;      // 0 = off
int      g_ngWindowMinutes = 10;
string   g_ngCurrencies    = "USD";
datetime g_ngWeek          = 0;
datetime g_ngFetchedUtc    = 0;
ulong    g_ngSuccessMs     = 0;
ulong    g_ngAttemptMs     = 0;
int      g_ngStatus        = 0;
bool     g_ngReady         = false;
bool     g_ngLogged        = false;

void NewsGuardConfigure(const int impact, const int windowMinutes, const string currencies)
{
   g_ngImpact        = impact;
   g_ngWindowMinutes = (windowMinutes > 0) ? windowMinutes : 10;
   g_ngCurrencies    = currencies;
   StringToUpper(g_ngCurrencies);
   ArrayResize(g_ngEvents, 0);
   g_ngReady = false;
   g_ngWeek = 0;
   g_ngFetchedUtc = 0;
   g_ngAttemptMs = 0;
   g_ngLogged = false;
   g_ngStatus = 0;
}

bool NewsGuardIsTester()
{
   return((bool)MQLInfoInteger(MQL_TESTER) || (bool)MQLInfoInteger(MQL_OPTIMIZATION));
}

datetime NewsGuardWeek(datetime ny)
{
   MqlDateTime d;
   TimeToStruct(ny, d);
   return((datetime)((long)ny / 86400 * 86400) - d.day_of_week * 86400);
}

string NewsGuardField(const string row, const string key)
{
   int p = StringFind(row, "\"" + key + "\"");
   if(p < 0) return("");
   p = StringFind(row, ":", p + StringLen(key) + 2);
   if(p < 0) return("");
   p++;
   while(p < StringLen(row) && StringGetCharacter(row, p) <= 32) p++;
   if(StringGetCharacter(row, p) != '\"') return("");
   string value = "";
   bool escape = false;
   for(int i = p + 1; i < StringLen(row); i++)
   {
      ushort c = StringGetCharacter(row, i);
      if(escape) { value += ShortToString(c); escape = false; continue; }
      if(c == '\\') { escape = true; continue; }
      if(c == '\"') return(value);
      value += ShortToString(c);
   }
   return("");
}

bool NewsGuardIso(const string stamp, datetime &utc)
{
   int n = StringLen(stamp);
   if((n != 25 && n != 20) || StringSubstr(stamp, 4, 1) != "-" || StringSubstr(stamp, 7, 1) != "-"
      || StringSubstr(stamp, 10, 1) != "T" || StringSubstr(stamp, 13, 1) != ":" || StringSubstr(stamp, 16, 1) != ":") return(false);
   for(int i = 0; i < 19; i++)
   {
      if(i == 4 || i == 7 || i == 10 || i == 13 || i == 16) continue;
      ushort c = StringGetCharacter(stamp, i);
      if(c < '0' || c > '9') return(false);
   }
   MqlDateTime d = {};
   d.year = (int)StringToInteger(StringSubstr(stamp, 0, 4));
   d.mon  = (int)StringToInteger(StringSubstr(stamp, 5, 2));
   d.day  = (int)StringToInteger(StringSubstr(stamp, 8, 2));
   d.hour = (int)StringToInteger(StringSubstr(stamp, 11, 2));
   d.min  = (int)StringToInteger(StringSubstr(stamp, 14, 2));
   d.sec  = (int)StringToInteger(StringSubstr(stamp, 17, 2));
   if(d.year < 2000 || d.mon < 1 || d.mon > 12 || d.day < 1 || d.day > 31 || d.hour > 23 || d.min > 59 || d.sec > 59) return(false);
   datetime local = StructToTime(d);
   MqlDateTime checked = {};
   TimeToStruct(local, checked);
   if(checked.year != d.year || checked.mon != d.mon || checked.day != d.day) return(false);
   int offset = 0;
   if(n == 20)
   {
      if(StringSubstr(stamp, 19, 1) != "Z") return(false);
   }
   else
   {
      ushort sign = StringGetCharacter(stamp, 19);
      if((sign != '+' && sign != '-') || StringSubstr(stamp, 22, 1) != ":") return(false);
      for(int i = 20; i < 25; i++)
      {
         if(i == 22) continue;
         ushort digit = StringGetCharacter(stamp, i);
         if(digit < '0' || digit > '9') return(false);
      }
      int h = (int)StringToInteger(StringSubstr(stamp, 20, 2));
      int m = (int)StringToInteger(StringSubstr(stamp, 23, 2));
      if(h > 14 || m > 59 || (h == 14 && m != 0)) return(false);
      offset = (h * 60 + m) * 60 * (sign == '+' ? 1 : -1);
   }
   utc = local - offset;
   return(true);
}

bool NewsGuardCurrency(const string currency)
{
   string list = "," + g_ngCurrencies + ",";
   string c = currency;
   StringToUpper(c);
   return(StringFind(list, "," + c + ",") >= 0);
}

bool NewsGuardImpactAllowed(const string name, string impact)
{
   string title = name;
   StringToUpper(title);
   StringToUpper(impact);
   if(StringFind(title, "NEW HOME SALES") >= 0 || StringFind(title, "EXISTING HOME SALES") >= 0
      || StringFind(title, "PENDING HOME SALES") >= 0 || StringFind(title, "CRUDE OIL") >= 0
      || (StringFind(title, "EIA") >= 0 && StringFind(title, "STOCK") >= 0)
      || StringFind(title, "OIL STOCK") >= 0) impact = "MEDIUM";
   if(g_ngImpact == 1) return(impact == "HIGH");
   if(g_ngImpact == 2) return(impact == "HIGH" || impact == "MEDIUM");
   if(g_ngImpact == 3) return(impact == "HIGH" || impact == "MEDIUM" || impact == "LOW");
   return(false);
}

bool NewsGuardParse(const string json, const datetime week, NGEvent &items[])
{
   ArrayResize(items, 0);
   string text = json;
   StringTrimLeft(text);
   StringTrimRight(text);
   int size = StringLen(text);
   if(size < 2 || StringGetCharacter(text, 0) != '[' || StringGetCharacter(text, size - 1) != ']') return(false);
   int start = -1, dated = 0;
   bool quoted = false, escape = false;
   for(int i = 1; i < size - 1; i++)
   {
      ushort c = StringGetCharacter(text, i);
      if(quoted)
      {
         if(escape) escape = false;
         else if(c == '\\') escape = true;
         else if(c == '\"') quoted = false;
         continue;
      }
      if(c == '\"') { quoted = true; continue; }
      if(c == '{') { if(start >= 0) return(false); start = i; continue; }
      if(c != '}') continue;
      if(start < 0) return(false);
      string row = StringSubstr(text, start, i - start + 1);
      start = -1;
      string currency = NewsGuardField(row, "country");
      string impact   = NewsGuardField(row, "impact");
      string stamp    = NewsGuardField(row, "date");
      string title    = NewsGuardField(row, "title");
      if(currency == "" || impact == "" || stamp == "" || title == "") return(false);
      datetime utc = 0;
      if(!NewsGuardIso(stamp, utc) || NewsGuardWeek(ClkUtcToNy(utc)) != week) return(false);
      dated++;
      if(NewsGuardCurrency(currency) && NewsGuardImpactAllowed(title, impact))
      {
         int n = ArraySize(items);
         ArrayResize(items, n + 1);
         items[n].timeUTC = utc;
         items[n].title   = title;
         items[n].impact  = impact;
      }
   }
   return(dated > 0 && start < 0 && !quoted);
}

bool NewsGuardReadCache(string &json, datetime &fetchedUtc)
{
   json = "";
   fetchedUtc = 0;
   int meta = FileOpen(NG_META, FILE_READ | FILE_TXT | FILE_COMMON);
   if(meta != INVALID_HANDLE)
   {
      string line = FileReadString(meta);
      FileClose(meta);
      long stamp = (long)StringToInteger(line);
      if(stamp > 0) fetchedUtc = (datetime)stamp;
   }
   int body = FileOpen(NG_BODY, FILE_READ | FILE_BIN | FILE_COMMON);
   if(body != INVALID_HANDLE)
   {
      ulong size = FileSize(body);
      if(size > 8 && size < 4000000)
      {
         uchar raw[];
         ArrayResize(raw, (int)size);
         if(FileReadArray(body, raw, 0, (int)size) == (int)size)
            json = CharArrayToString(raw, 0, (int)size, CP_UTF8);
      }
      FileClose(body);
   }
   if(StringLen(json) < 8) { json = ""; return(false); }
   return(fetchedUtc > 0 && TimeGMT() >= fetchedUtc && TimeGMT() - fetchedUtc <= NG_STALE_MAX);
}

void NewsGuardWriteCache(const string json, const datetime fetchedUtc)
{
   if(StringLen(json) < 8) return;
   int body = FileOpen(NG_BODY, FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(body == INVALID_HANDLE) return;
   uchar raw[];
   int len = StringToCharArray(json, raw, 0, -1, CP_UTF8);
   if(len > 1) FileWriteArray(body, raw, 0, len - 1);
   FileClose(body);
   int meta = FileOpen(NG_META, FILE_WRITE | FILE_TXT | FILE_COMMON);
   if(meta == INVALID_HANDLE) return;
   FileWriteString(meta, IntegerToString((long)fetchedUtc));
   FileClose(meta);
}

int NewsGuardFetch(string &json, datetime &fetchedUtc)
{
   json = "";
   int status = 0;
   datetime now = TimeGMT();
   bool haveCache = NewsGuardReadCache(json, fetchedUtc);
   if(haveCache && now >= fetchedUtc && now - fetchedUtc < NG_TTL) return(200);
   if(!(bool)TerminalInfoInteger(TERMINAL_CONNECTED)) return(haveCache ? 200 : 0);
   char request[], response[];
   string headers;
   ResetLastError();
   status = WebRequest("GET", NG_URL, "User-Agent: Mozilla/5.0\r\nAccept: application/json\r\n", 5000, request, response, headers);
   int error = GetLastError();
   if(status == 200 && ArraySize(response) > 8)
   {
      string payload = CharArrayToString(response, 0, -1, CP_UTF8);
      NGEvent validated[];
      if(StringLen(payload) > 8
         && NewsGuardParse(payload, NewsGuardWeek(ClkUtcToNy(now)), validated))
      {
         json = payload;
         fetchedUtc = TimeGMT();
         NewsGuardWriteCache(payload, fetchedUtc);
         return(200);
      }
      status = -3; // Invalid responses never overwrite a last-good snapshot.
   }
   if(haveCache) return(200);
   return(status > 0 ? status : -error);
}

bool NewsGuardFeedOK()
{
   datetime now = TimeGMT();
   return(g_ngReady && g_ngWeek == NewsGuardWeek(ClkUtcToNy(now))
          && g_ngFetchedUtc > 0 && now >= g_ngFetchedUtc && now - g_ngFetchedUtc <= NG_STALE_MAX);
}

void NewsGuardPoll()
{
   if(g_ngImpact == 0 || NewsGuardIsTester()) return;
   ulong tick = GetTickCount64();
   if(g_ngAttemptMs > 0 && tick - g_ngAttemptMs < (ulong)(NewsGuardFeedOK() ? 1800000 : 300000)) return;
   g_ngAttemptMs = tick;
   string payload;
   datetime fetched = 0;
   int status = NewsGuardFetch(payload, fetched);
   if(status != 200)
   {
      g_ngStatus = status;
      if(!g_ngLogged)
      {
         PrintFormat("NEWS_UNAVAILABLE ForexFactory calendar status %d; new entries stay blocked until it is readable", status);
         g_ngLogged = true;
      }
      return;
   }
   datetime week = NewsGuardWeek(ClkUtcToNy(TimeGMT()));
   NGEvent found[];
   if(!NewsGuardParse(payload, week, found))
   {
      g_ngReady = false;
      g_ngStatus = -3;
      if(!g_ngLogged)
      {
         Print("NEWS_UNAVAILABLE ForexFactory payload invalid or for another week; new entries stay blocked");
         g_ngLogged = true;
      }
      return;
   }
   ArrayResize(g_ngEvents, ArraySize(found));
   for(int k = 0; k < ArraySize(found); k++) g_ngEvents[k] = found[k];
   g_ngReady = true;
   g_ngWeek = week;
   g_ngFetchedUtc = fetched;
   g_ngSuccessMs = GetTickCount64();
   g_ngStatus = 200;
   if(!g_ngLogged)
   {
      PrintFormat("NEWS_READY ForexFactory calendar: %d %s release(s) this week", ArraySize(g_ngEvents), g_ngCurrencies);
      g_ngLogged = true;
   }
}

int NewsGuardHalfWindow()
{
   return(g_ngWindowMinutes * 30);
}

bool NewsGuardBlackout()
{
   if(g_ngImpact == 0 || NewsGuardIsTester() || !NewsGuardFeedOK()) return(false);
   datetime nowUtc = TimeGMT();
   int half = NewsGuardHalfWindow();
   for(int i = 0; i < ArraySize(g_ngEvents); i++)
   {
      datetime eventUtc = g_ngEvents[i].timeUTC;
      if(nowUtc >= eventUtc - half && nowUtc <= eventUtc + half) return(true);
   }
   return(false);
}

bool NewsGuardPreRelease()
{
   if(g_ngImpact == 0 || NewsGuardIsTester() || !NewsGuardFeedOK()) return(false);
   datetime nowUtc = TimeGMT();
   int half = NewsGuardHalfWindow();
   for(int i = 0; i < ArraySize(g_ngEvents); i++)
   {
      datetime eventUtc = g_ngEvents[i].timeUTC;
      if(nowUtc >= eventUtc - half && nowUtc < eventUtc) return(true);
   }
   return(false);
}

bool NewsGuardEntryBlocked()
{
   if(g_ngImpact == 0 || NewsGuardIsTester()) return(false);
   if(!NewsGuardFeedOK()) return(true);
   return(NewsGuardBlackout());
}

bool NewsGuardModifyPaused(const bool userSetting)
{
   return(userSetting && NewsGuardBlackout());
}

string NewsGuardStatus()
{
   if(g_ngImpact == 0) return("off");
   if(NewsGuardIsTester()) return("tester inert");
   if(!NewsGuardFeedOK()) return(StringFormat("calendar unavailable (%d)", g_ngStatus));
   return(StringFormat("%d events, %s, %dm", ArraySize(g_ngEvents), g_ngCurrencies, g_ngWindowMinutes));
}

#endif // NEWS_GUARD_CORE_MQH
// ===== NEWS-GUARD 2.0 END =====

// ---- state --------------------------------------------------------------------------------------------
int      gfLease=INVALID_HANDLE;
bool     gfRecoveryReady=false;
datetime gfRecoveryRetry=0;
long     gfCloseRejectTickMsc=0;   // tick-driven retry: skip until a newer tick arrives
bool     gfTxDirty=true;
bool     gfStorageFault=false;
string   gfNote="";                     // last status for the panel
datetime gfLogAt=0; string gfLogLast="";

int      gfLegYmd[2];                   // Tokyo gotobi date each leg state belongs to
int      gfLegState[2];                 // 0 idle, 1 request in flight/unresolved, 2 filled, 9 blocked for the day
datetime gfLegTime[2];                  // server time of the last request
int      gfLegAttempts[2];
datetime gfLegNextTry[2];
int      gfFixLogYmd=0;

ulong    gfOwned[];                     // owned position tickets on this symbol
int      gfOwnedN=0;
double   gfOwnedVol=0;
bool     gfScanOK=true;

struct GfTrack
{
   ulong    ticket;  ulong id;  int leg;  int ymd;
   datetime sentServer;  double model;  double spreadPts;  int lateSec;
   string   reason;  int slTries;
};
GfTrack gfTrk[];
struct GfSend { bool valid; int leg; int ymd; datetime sentServer; double model; double spreadPts; int lateSec; };
GfSend gfLastSend[2];

// ---- small helpers ---------------------------------------------------------------------------------------
void GfLog(string msg)                       // de-duplicated journal line
{
   datetime t=TimeLocal();
   if(msg==gfLogLast && t-gfLogAt<60) return;
   gfLogLast=msg; gfLogAt=t; Print(msg);
}
uint GfHash(string s)
{ uint h=2166136261; for(int i=0;i<StringLen(s);i++) h=(h^(uint)StringGetCharacter(s,i))*16777619; return h; }
string GfScope()
{
   return "GF."+IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN))+"."+
          IntegerToString(GfHash(AccountInfoString(ACCOUNT_SERVER)+"|"+_Symbol))+"."+IntegerToString(Magic);
}
bool GfPersist(string key,double value)
{
   if(GlobalVariableSet(key,value)==0){ gfStorageFault=true; GfLog("GF_STORAGE_FAILED key="+key); return false; }
   return true;
}
double GfPipSize() { return (_Digits==3 || _Digits==5) ? 10.0*_Point : _Point; }
double GfSnap(double price,int dir)          // dir +1 up, -1 down, 0 nearest; snaps to the trade tick grid
{
   double ts=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   if(ts<=0) return 0;
   double n=price/ts;
   n = dir>0 ? MathCeil(n-1e-9) : dir<0 ? MathFloor(n+1e-9) : MathRound(n);
   return NormalizeDouble(n*ts,_Digits);
}
bool GfQuoteFresh(MqlTick &q)
{
   if(!SymbolInfoTick(_Symbol,q) || q.bid<=0 || q.ask<q.bid || q.time<=0) return false;
   if(MQLInfoInteger(MQL_TESTER)) return true;
   datetime now=TimeTradeServer();
   return now>=q.time && now-q.time<=15;
}
bool GfSymbolMetaOK()
{
   return SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE)>0 && SymbolInfoDouble(_Symbol,SYMBOL_POINT)>0 &&
          SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)>0 && SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN)>0 &&
          SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX)>0 && _Digits>0;
}
// Fixed lots must be finite, positive, inside min/max and exactly on the volume grid. Never rounded.
bool GfLotsValid(double lots)
{
   if(!MathIsValidNumber(lots) || lots<=0 || !GfSymbolMetaOK()) return false;
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double mn=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN), mx=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   if(lots<mn-1e-12 || lots>mx+1e-12) return false;
   double k=(lots-mn)/step;
   return MathAbs(k-MathRound(k))<1e-6;
}
bool GfDefinitiveReject(uint rc)
{
   return rc==TRADE_RETCODE_REQUOTE || rc==TRADE_RETCODE_REJECT || rc==TRADE_RETCODE_CANCEL || rc==TRADE_RETCODE_PRICE_CHANGED ||
          rc==TRADE_RETCODE_PRICE_OFF || rc==TRADE_RETCODE_INVALID || rc==TRADE_RETCODE_INVALID_VOLUME ||
          rc==TRADE_RETCODE_INVALID_PRICE || rc==TRADE_RETCODE_INVALID_STOPS || rc==TRADE_RETCODE_TRADE_DISABLED ||
          rc==TRADE_RETCODE_MARKET_CLOSED || rc==TRADE_RETCODE_NO_MONEY || rc==TRADE_RETCODE_TOO_MANY_REQUESTS ||
          rc==TRADE_RETCODE_INVALID_FILL || rc==TRADE_RETCODE_CLOSE_ONLY || rc==TRADE_RETCODE_LIMIT_ORDERS ||
          rc==TRADE_RETCODE_LIMIT_VOLUME || rc==TRADE_RETCODE_FROZEN || rc==TRADE_RETCODE_INVALID_EXPIRATION;
}
bool GfCheckOK(MqlTradeCheckResult &ck) { return ck.retcode==0 || ck.retcode==TRADE_RETCODE_DONE; }
// Choose a filling mode the symbol supports AND that OrderCheck accepts for this exact request.
bool GfPickFilling(MqlTradeRequest &rq,bool mustPass)
{
   int fm=(int)SymbolInfoInteger(_Symbol,SYMBOL_FILLING_MODE);
   long exe=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_EXEMODE);
   ENUM_ORDER_TYPE_FILLING cand[3]; int n=0;
   if((fm & SYMBOL_FILLING_FOK)!=0) cand[n++]=ORDER_FILLING_FOK;
   if((fm & SYMBOL_FILLING_IOC)!=0) cand[n++]=ORDER_FILLING_IOC;
   if(exe!=SYMBOL_TRADE_EXECUTION_MARKET && n<3) cand[n++]=ORDER_FILLING_RETURN;
   if(n==0) return false;
   for(int i=0;i<n;i++)
   {
      rq.type_filling=cand[i];
      MqlTradeCheckResult ck; ZeroMemory(ck);
      if(OrderCheck(rq,ck) && GfCheckOK(ck)) return true;
   }
   if(!mustPass) { rq.type_filling=cand[0]; return true; }   // closes: always attempt with a supported mode
   return false;
}
// ---- ownership ----------------------------------------------------------------------------------------------------
// Hedging accounts only (enforced at init): every position is its own ticket, so ownership is exact: this symbol +
// our magic. Other EAs' positions on the same symbol are independent and never touched.
void GfScan()
{
   ArrayResize(gfOwned,0); gfOwnedN=0; gfOwnedVol=0; gfScanOK=true;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong t=PositionGetTicket(i);
      if(t==0) { gfScanOK=false; continue; }
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol || (ulong)PositionGetInteger(POSITION_MAGIC)!=(ulong)Magic) continue;
      ArrayResize(gfOwned,gfOwnedN+1); gfOwned[gfOwnedN++]=t; gfOwnedVol+=PositionGetDouble(POSITION_VOLUME);
   }
}
int GfFindTrack(ulong ticket)
{
   for(int i=0;i<ArraySize(gfTrk);i++) if(gfTrk[i].ticket==ticket) return i;
   return -1;
}
void GfSetReason(ulong ticket,string why)
{
   int k=GfFindTrack(ticket);
   if(k>=0 && gfTrk[k].reason=="") gfTrk[k].reason=why;
}
// Start tracking owned positions we have not seen (fresh fills, or positions found after a restart).
void GfAdopt()
{
   for(int i=0;i<gfOwnedN;i++)
   {
      ulong t=gfOwned[i];
      if(GfFindTrack(t)>=0 || !PositionSelectByTicket(t)) continue;
      GfTrack k;
      k.ticket=t; k.id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      k.leg=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY)?0:1;
      datetime opened=(datetime)PositionGetInteger(POSITION_TIME);
      datetime u=ClkStampToUtc(opened);
      k.ymd=u>0?GfTokyoYmd(u):0;
      k.reason=""; k.slTries=0; k.model=0; k.spreadPts=0; k.lateSec=-1; k.sentServer=0;
      if(gfLastSend[k.leg].valid && gfLastSend[k.leg].ymd==k.ymd && opened>=gfLastSend[k.leg].sentServer-2)
      {
         k.model=gfLastSend[k.leg].model; k.spreadPts=gfLastSend[k.leg].spreadPts;
         k.lateSec=gfLastSend[k.leg].lateSec; k.sentServer=gfLastSend[k.leg].sentServer;
      }
      int n=ArraySize(gfTrk); ArrayResize(gfTrk,n+1); gfTrk[n]=k;
      PrintFormat("GF_ADOPT ticket=%I64u id=%I64u leg=%s tokyo=%d volume=%.2f",t,k.id,k.leg==0?"LONG":"SHORT",k.ymd,PositionGetDouble(POSITION_VOLUME));
   }
}
// ---- leg state (persisted) -----------------------------------------------------------------------------------
string GfLegKey(int leg) { return GfScope()+".leg"+IntegerToString(leg); }
void GfLegSave(int leg)
{
   GfPersist(GfLegKey(leg),(double)gfLegYmd[leg]*10.0+gfLegState[leg]);
   GfPersist(GfLegKey(leg)+".t",(double)gfLegTime[leg]);
   GlobalVariablesFlush();
}
void GfLegLoad()
{
   for(int l=0;l<2;l++)
   {
      gfLegYmd[l]=0; gfLegState[l]=0; gfLegTime[l]=0; gfLegAttempts[l]=0; gfLegNextTry[l]=0; gfLastSend[l].valid=false;
      if(GlobalVariableCheck(GfLegKey(l)))
      {
         double v=GlobalVariableGet(GfLegKey(l));
         gfLegYmd[l]=(int)MathFloor(v/10.0); gfLegState[l]=(int)MathRound(v-gfLegYmd[l]*10.0);
         gfLegTime[l]=(datetime)GlobalVariableGet(GfLegKey(l)+".t");
      }
   }
}
void GfLegRollover(int ymd)                  // a new Tokyo gotobi date starts both legs clean
{
   for(int l=0;l<2;l++)
      if(gfLegYmd[l]!=ymd) { gfLegYmd[l]=ymd; gfLegState[l]=0; gfLegAttempts[l]=0; gfLegNextTry[l]=0; gfLegTime[l]=0; GfLegSave(l); }
}
// ---- exact-position close with persisted intent ------------------------------------------------------------------
// A timeout or missing acknowledgement never authorises a second close request: the position stays "in flight"
// until history proves the close order settled.
string GfCloseKey(ulong id) { return GfScope()+".C"+IntegerToString((long)id); }
bool GfCloseSettled(string key,double vol,ulong id)
{
   ulong order=((ulong)(uint)GlobalVariableGet(key+".hi")<<32)|(ulong)(uint)GlobalVariableGet(key+".lo");
   if(!HistorySelectByPosition(id)) return false;
   if(order==0)
   {
      long since=(long)GlobalVariableGet(key+".time");
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         long kind=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if((kind!=DEAL_ENTRY_OUT && kind!=DEAL_ENTRY_OUT_BY) || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=(ulong)Magic ||
            HistoryDealGetInteger(deal,DEAL_TIME_MSC)<since) continue;
         ulong found=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
         if(order!=0 && order!=found) return false;
         order=found;
      }
      if(order>0) { GfPersist(key+".hi",(double)(uint)(order>>32)); GfPersist(key+".lo",(double)(uint)order); GlobalVariablesFlush(); }
   }
   if(order==0 || OrderSelect(order) || !HistoryOrderSelect(order)) return false;
   if(HistoryOrderGetString(order,ORDER_SYMBOL)!=_Symbol || (ulong)HistoryOrderGetInteger(order,ORDER_MAGIC)!=(ulong)Magic ||
      (ulong)HistoryOrderGetInteger(order,ORDER_POSITION_ID)!=id) return false;
   long st=HistoryOrderGetInteger(order,ORDER_STATE);
   if(st!=ORDER_STATE_FILLED && st!=ORDER_STATE_CANCELED && st!=ORDER_STATE_REJECTED && st!=ORDER_STATE_EXPIRED) return false;
   double filled=HistoryOrderGetDouble(order,ORDER_VOLUME_INITIAL)-HistoryOrderGetDouble(order,ORDER_VOLUME_CURRENT);
   return vol<=GlobalVariableGet(key+".volume")-filled+SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)*0.5;
}
void GfClose(ulong ticket,string why)
{
   if(gfStorageFault) { GfLog("GF_CLOSE_BLOCKED durable storage fault; manual flatten required"); return; }
   if(!PositionSelectByTicket(ticket)) return;
   ulong id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   double vol=PositionGetDouble(POSITION_VOLUME);
   long ptype=PositionGetInteger(POSITION_TYPE);
   string key=GfCloseKey(id);
   if(GlobalVariableCheck(key+".active"))
   {
      if(!GfCloseSettled(key,vol,id))
      { GfLog(StringFormat("GF_CLOSE_UNRESOLVED position=%I64u awaiting proof of prior close request; NO duplicate sent",id)); return; }
      GlobalVariableDel(key+".active"); GlobalVariablesFlush();
   }
   MqlTick q;
   if(!GfQuoteFresh(q)) return;                  // live quotes only: no attempts while the market is closed
   if(q.time_msc<=gfCloseRejectTickMsc) return;  // wait for a newer tick before retrying a refused close
   MqlTradeRequest rq; MqlTradeResult rs; ZeroMemory(rq); ZeroMemory(rs);
   rq.action=TRADE_ACTION_DEAL; rq.symbol=_Symbol; rq.volume=vol; rq.position=ticket; rq.magic=(ulong)Magic;
   rq.type=(ptype==POSITION_TYPE_BUY)?ORDER_TYPE_SELL:ORDER_TYPE_BUY;
   rq.price=(ptype==POSITION_TYPE_BUY)?q.bid:q.ask;
   rq.deviation=(ulong)DeviationPts; rq.comment="GF close "+why;
   GfPickFilling(rq,false);
   GfSetReason(ticket,why);
   if(!GfPersist(key+".time",(double)q.time_msc) || !GfPersist(key+".volume",vol) || !GfPersist(key+".hi",0) ||
      !GfPersist(key+".lo",0) || !GfPersist(key+".active",1)) return;
   GlobalVariablesFlush();                      // intent precedes submission
   bool sent=OrderSend(rq,rs);
   uint rc=rs.retcode;
   if(rs.order>0) { GfPersist(key+".hi",(double)(uint)(rs.order>>32)); GfPersist(key+".lo",(double)(uint)rs.order); }
   bool done=(rc==TRADE_RETCODE_DONE || rc==TRADE_RETCODE_DONE_PARTIAL);
   bool ambiguous=(rc==0 || rc==TRADE_RETCODE_TIMEOUT || rc==TRADE_RETCODE_CONNECTION || rc==TRADE_RETCODE_PLACED || rc==TRADE_RETCODE_ERROR);
   if(!done && !ambiguous) { GlobalVariableDel(key+".active"); gfCloseRejectTickMsc=q.time_msc; }   // definitive failure: retry only on a newer tick
   GlobalVariablesFlush();
   if(!MQLInfoInteger(MQL_TESTER) || !(sent && done))
      PrintFormat("GF_CLOSE_%s position=%I64u reason=%s retcode=%u detail=%s",(sent&&done)?"REQUEST":"RETRY",id,why,rc,rs.comment);
}
// ---- exits ---------------------------------------------------------------------------------------------------
// Optional broker-side catastrophic stop (DisasterStopPips>0). The strategy itself has no stop: this exists only
// so an EA/VPS outage cannot leave an unbounded position. Verified by readback; unattachable -> flatten.
bool GfDisasterStopFor(bool isLong,double ref,double &sl)
{
   double dist=DisasterStopPips*GfPipSize();
   sl=isLong?GfSnap(ref-dist,-1):GfSnap(ref+dist,+1);
   return sl>0;
}
void GfEnsureProtection(ulong ticket)
{
   if(DisasterStopPips<=0 || !PositionSelectByTicket(ticket)) return;
   MqlTick gq;
   if(!GfQuoteFresh(gq)) return;                 // tick-gated: only with live quotes
   double cur=PositionGetDouble(POSITION_SL);
   if(cur>0) return;
   bool isLong=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
   double sl; if(!GfDisasterStopFor(isLong,PositionGetDouble(POSITION_PRICE_OPEN),sl)) return;
   int k=GfFindTrack(ticket);
   if(k>=0 && gfTrk[k].slTries>=3) { GfClose(ticket,"protect_fail"); return; }   // explicit fail-safe: no protection -> flat
   MqlTradeRequest rq; MqlTradeResult rs; ZeroMemory(rq); ZeroMemory(rs);
   rq.action=TRADE_ACTION_SLTP; rq.symbol=_Symbol; rq.position=ticket; rq.sl=sl; rq.tp=PositionGetDouble(POSITION_TP); rq.magic=(ulong)Magic;
   bool sent=OrderSend(rq,rs);
   if(k>=0) gfTrk[k].slTries++;
   PrintFormat("GF_PROTECT ticket=%I64u sl=%.5f sent=%d retcode=%u",ticket,sl,sent,rs.retcode);
}
void GfManageExits(datetime nowS,datetime nowUtc)
{
   for(int i=0;i<gfOwnedN;i++)
   {
      ulong t=gfOwned[i];
      if(!PositionSelectByTicket(t)) continue;
      bool isLong=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      datetime openUtc=ClkStampToUtc((datetime)PositionGetInteger(POSITION_TIME));
      string why="";
      if(!ClkOK() || nowUtc<=0 || openUtc<=0)      why="clock_unverified";            // genuine clock conflict: flat is the fail-safe
      else if(!GfIsGotobiUtc(openUtc))              why="orphan";
      else if(nowUtc>=GfLegDeadlineUtc(openUtc,isLong)) why=isLong?"fix_0955":"flat_1030";
      else if(MaxFloatingLossMoney>0 && PositionGetDouble(POSITION_PROFIT)+PositionGetDouble(POSITION_SWAP)<=-MaxFloatingLossMoney)
                                                    why="risk_cap";
      string newsIntent = GfScope()+".N"+IntegerToString((long)PositionGetInteger(POSITION_IDENTIFIER));
      if(why == "" && (GlobalVariableCheck(newsIntent)
         || (News_Flatten_Before && NewsGuardPreRelease())))
      {
         if(!GlobalVariableCheck(newsIntent))
         {
            if(!GfPersist(newsIntent, 1)) continue;
            GlobalVariablesFlush();
         }
         // Durable desire outlives the release window; transport uses the existing close reconciler.
         static datetime lastNewsAttempt = 0;
         if(nowS <= lastNewsAttempt) continue;
         lastNewsAttempt = nowS;
         why = "news";
      }
      if(why!="")
      {
         if(why=="risk_cap") { for(int l=0;l<2;l++) { gfLegState[l]=9; GfLegSave(l); } GfLog("GF_RISK_CAP floating loss cap hit; both legs blocked for the day"); }
         GfClose(t,why);
      }
      else GfEnsureProtection(t);
   }
}
// ---- leg reconciliation -------------------------------------------------------------------------------------------
void GfReconcileLegs(datetime nowS)
{
   for(int l=0;l<2;l++)
   {
      if(gfLegState[l]!=1) continue;
      bool found=false;
      for(int i=0;i<gfOwnedN && !found;i++)
         if(PositionSelectByTicket(gfOwned[i]) && (PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY)==(l==0) &&
            (datetime)PositionGetInteger(POSITION_TIME)>=gfLegTime[l]-5) found=true;
      if(!found && nowS-gfLegTime[l]>=90 && HistorySelect(gfLegTime[l]-60,nowS+3600))
         for(int i=0;i<HistoryDealsTotal() && !found;i++)
         {
            ulong d=HistoryDealGetTicket(i);
            if(d==0 || HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol || (ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=(ulong)Magic ||
               HistoryDealGetInteger(d,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
            long ty=HistoryDealGetInteger(d,DEAL_TYPE);
            if((l==0 && ty==DEAL_TYPE_BUY) || (l==1 && ty==DEAL_TYPE_SELL)) found=true;
         }
      if(found) { gfLegState[l]=2; GfLegSave(l); }
      else if(nowS-gfLegTime[l]>=90 && gfScanOK)
      {
         gfLegState[l]=9; GfLegSave(l);
         GfLog(StringFormat("GF_LEG_UNRESOLVED leg=%s no fill evidence 90s after request; blocked for this gotobi day (no duplicate)",l==0?"LONG":"SHORT"));
      }
   }
}
// ---- entries -------------------------------------------------------------------------------------------------------
bool GfTradingAllowed()
{
   if(!EnableTrading) { gfNote="trading disabled by input"; return false; }
   if(!MQLInfoInteger(MQL_TESTER))
   {
      if(!TerminalInfoInteger(TERMINAL_CONNECTED)) { gfNote="terminal disconnected"; return false; }
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)) { gfNote="algo trading off"; return false; }
      if(!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) || !AccountInfoInteger(ACCOUNT_TRADE_EXPERT)) { gfNote="account/expert trading not allowed"; return false; }
   }
   if(SymbolInfoInteger(_Symbol,SYMBOL_TRADE_MODE)!=SYMBOL_TRADE_MODE_FULL) { gfNote="symbol not fully tradable"; return false; }
   if(!GfSymbolMetaOK()) { gfNote="symbol metadata invalid"; return false; }
   return true;
}
bool GfEnter(int leg,int ymd,datetime nowS,datetime windowStartUtc,datetime nowUtc)
{
   if(NewsGuardEntryBlocked()) { gfNote=NewsGuardStatus(); return false; }
   bool isLong=(leg==0);
   MqlTick q;
   if(!GfQuoteFresh(q)) { gfNote="no fresh quote"; return false; }
   if(!GfLotsValid(Lots)) { gfNote="Lots invalid for symbol grid"; GfLog("GF_ENTRY_SKIP Lots not on the volume grid/min/max"); return false; }
   int lateSec=(int)(nowUtc-windowStartUtc);
   if(MaxLateEntrySec>0 && lateSec>MaxLateEntrySec) { gfNote="late-entry cap"; return false; }
   double spreadPts=(q.ask-q.bid)/_Point;
   if(MaxEntrySpreadPips>0 && spreadPts>MaxEntrySpreadPips*GfPipSize()/_Point) { gfNote="spread above cap"; return false; }
   MqlTradeRequest rq; MqlTradeResult rs; ZeroMemory(rq); ZeroMemory(rs);
   rq.action=TRADE_ACTION_DEAL; rq.symbol=_Symbol; rq.volume=Lots; rq.magic=(ulong)Magic;
   rq.type=isLong?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   rq.price=isLong?q.ask:q.bid; rq.deviation=(ulong)DeviationPts;
   rq.comment=StringFormat("GF %s %d",isLong?"L":"S",ymd);
   if(DisasterStopPips>0)
   {
      double sl; if(!GfDisasterStopFor(isLong,rq.price,sl)) { gfNote="stop calc failed"; return false; }
      double lvl=(double)SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL)*_Point, frz=(double)SymbolInfoInteger(_Symbol,SYMBOL_TRADE_FREEZE_LEVEL)*_Point;
      double dist=isLong?(q.bid-sl):(sl-q.ask);
      if(dist<MathMax(lvl,frz)) { gfNote="disaster stop inside broker stops level"; GfLog("GF_ENTRY_SKIP DisasterStopPips violates stops/freeze level; not widened"); return false; }
      rq.sl=sl;
   }
   double margin=0;
   if(!OrderCalcMargin(rq.type,_Symbol,Lots,rq.price,margin) || margin<=0) { gfNote="margin calc unavailable"; gfLegNextTry[leg]=nowS+5; return false; }
   if(margin>AccountInfoDouble(ACCOUNT_MARGIN_FREE)) { gfNote="insufficient free margin"; GfLog("GF_ENTRY_SKIP free margin below required margin"); gfLegNextTry[leg]=nowS+5; return false; }
   if(!GfPickFilling(rq,true)) { gfNote="OrderCheck rejected request"; gfLegNextTry[leg]=nowS+5; return false; }

   gfLegYmd[leg]=ymd; gfLegState[leg]=1; gfLegTime[leg]=nowS; GfLegSave(leg);      // intent precedes submission
   gfLastSend[leg].valid=true; gfLastSend[leg].leg=leg; gfLastSend[leg].ymd=ymd; gfLastSend[leg].sentServer=nowS;
   gfLastSend[leg].model=rq.price; gfLastSend[leg].spreadPts=spreadPts; gfLastSend[leg].lateSec=lateSec;
   bool sent=OrderSend(rq,rs);
   uint rc=rs.retcode;
   PrintFormat("GF_ENTRY_%s leg=%s tokyo=%d lots=%.2f price=%.5f spreadPts=%.1f lateSec=%d retcode=%u detail=%s",
               (sent&&(rc==TRADE_RETCODE_DONE||rc==TRADE_RETCODE_DONE_PARTIAL))?"FILLED":"RESULT",isLong?"LONG":"SHORT",ymd,Lots,rq.price,spreadPts,lateSec,rc,rs.comment);
   if(rc==TRADE_RETCODE_DONE || rc==TRADE_RETCODE_DONE_PARTIAL) { gfLegState[leg]=2; GfLegSave(leg); return true; }
   if(GfDefinitiveReject(rc))
   {
      gfLegState[leg]=0; gfLegAttempts[leg]++; gfLegNextTry[leg]=nowS+2;
      if(gfLegAttempts[leg]>=3) { gfLegState[leg]=9; GfLog("GF_LEG_BLOCKED max definitive rejections; blocked for the day"); }
      GfLegSave(leg); return false;
   }
   return true;                                  // PLACED / timeout / unknown: stays in flight (state 1) until history proves it
}
void GfEntries(datetime nowS,datetime nowUtc)
{
   if(!ClkEntryOK() || nowUtc<=0) { gfNote=ClkNote(); return; }
   int ymd=0; int phase=GfSignalPhase(nowUtc,ymd);
   if(phase==GF_PHASE_UNKNOWN) { gfNote="calendar year unsupported"; GfLog("GF_CALENDAR_UNSUPPORTED year outside 2007-2099; entries disabled"); return; }
   GfLegRollover(ymd);
   if(phase==GF_PHASE_IDLE) { gfNote="idle"; return; }
   if(phase==GF_PHASE_SHORT && gfFixLogYmd!=ymd)
   {
      gfFixLogYmd=ymd; MqlTick qs;
      if(SymbolInfoTick(_Symbol,qs)) PrintFormat("GF_FIX_SPREAD tokyo=%d spreadPts=%.1f server=%s",ymd,(qs.ask-qs.bid)/_Point,TimeToString(nowS,TIME_DATE|TIME_SECONDS));
   }
   if(!gfRecoveryReady) { gfNote="recovery: waiting for owned history"; return; }
   if(!GfTradingAllowed()) return;
   if(!gfScanOK) { gfNote="position scan incomplete"; return; }
   if(gfStorageFault) { gfNote="durable storage fault"; return; }
   int leg=(phase==GF_PHASE_LONG)?0:1;
   if(leg==0 && Legs==GF_LEGS_SHORT) { gfNote="long leg disabled"; return; }
   if(leg==1 && Legs==GF_LEGS_LONG)  { gfNote="short leg disabled"; return; }
   if(gfLegState[leg]!=0) { gfNote=StringFormat("%s leg state %d",leg==0?"LONG":"SHORT",gfLegState[leg]); return; }
   if(nowS<gfLegNextTry[leg]) return;
   if(leg==1 && gfOwnedN>0) { gfNote="waiting for long to close before short"; return; }   // never flip into a net position
   if(leg==0 && gfOwnedN>0) { gfNote="owned exposure already open"; return; }
   datetime start=GfTokyoToUtc(ymd,leg==0?GF_LONG_MIN:GF_FIX_MIN);
   GfEnter(leg,ymd,nowS,start,nowUtc);
}
// ---- journal -------------------------------------------------------------------------------------------------------
string GfPx(double v) { return DoubleToString(v,_Digits); }
string GfSrvStr(datetime server) { return TimeToString(server,TIME_DATE|TIME_SECONDS); }
string GfUtcStr(datetime server)
{ datetime u=ClkStampToUtc(server); return u>0?TimeToString(u,TIME_DATE|TIME_SECONDS):"unresolved"; }
string GfTokyoStr(datetime server)
{ datetime u=ClkStampToUtc(server); return u>0?TimeToString(u+GF_JST_SEC,TIME_DATE|TIME_SECONDS):"unresolved"; }
string GfJournalName() { return JournalFile+(MQLInfoInteger(MQL_TESTER)?".tester":"")+".csv"; }
void GfJournalWrite(GfTrack &k,datetime openT,datetime closeT,double vol,double openPx,double closePx,double profit,double comm,double swap)
{
   int h=FileOpen(GfJournalName(),FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_COMMON|FILE_SHARE_READ,',');
   if(h==INVALID_HANDLE) { PrintFormat("GF_JOURNAL_FAILED error=%d",GetLastError()); return; }
   if(FileSize(h)==0)
      FileWrite(h,"version","symbol","magic","clock_rule","clock_base_min","clock_source","tokyo_gotobi_date","leg","position_id","open_server","open_utc","open_tokyo",
                "close_server","close_utc","close_tokyo","volume","model_open","fill_open","fill_close","spread_pts_at_send","late_entry_sec",
                "exit_reason","commission","swap","gross_profit","net_profit","account_ccy");
   FileSeek(h,0,SEEK_END);
   FileWrite(h,"1.00",_Symbol,Magic,ClkRule(),ClkBase(),ClkSource(),k.ymd,k.leg==0?"LONG":"SHORT",(long)k.id,GfSrvStr(openT),GfUtcStr(openT),GfTokyoStr(openT),GfSrvStr(closeT),GfUtcStr(closeT),GfTokyoStr(closeT),
             DoubleToString(vol,2),k.model>0?GfPx(k.model):"",GfPx(openPx),GfPx(closePx),DoubleToString(k.spreadPts,1),
             k.lateSec,k.reason==""?"unrecorded":k.reason,DoubleToString(comm,2),DoubleToString(swap,2),DoubleToString(profit,2),
             DoubleToString(profit+comm+swap,2),AccountInfoString(ACCOUNT_CURRENCY));
   FileClose(h);
}
// Position gone from the terminal: write one row once history shows full entry AND exit volume. History lag keeps
// the record pending, never drops it.
void GfJournalPass()
{
   for(int i=ArraySize(gfTrk)-1;i>=0;i--)
   {
      if(PositionSelectByTicket(gfTrk[i].ticket) && (ulong)PositionGetInteger(POSITION_IDENTIFIER)==gfTrk[i].id) continue;
      if(!HistorySelectByPosition(gfTrk[i].id)) { gfTxDirty=true; continue; }
      double vin=0,vout=0,pin=0,pout=0,profit=0,comm=0,swap=0; datetime tin=0,tout=0;
      for(int j=0;j<HistoryDealsTotal();j++)
      {
         ulong d=HistoryDealGetTicket(j);
         if(d==0) continue;
         long kind=HistoryDealGetInteger(d,DEAL_ENTRY); double v=HistoryDealGetDouble(d,DEAL_VOLUME),p=HistoryDealGetDouble(d,DEAL_PRICE);
         profit+=HistoryDealGetDouble(d,DEAL_PROFIT); comm+=HistoryDealGetDouble(d,DEAL_COMMISSION); swap+=HistoryDealGetDouble(d,DEAL_SWAP);
         if(kind==DEAL_ENTRY_IN) { pin+=p*v; vin+=v; if(tin==0) tin=(datetime)HistoryDealGetInteger(d,DEAL_TIME); }
         else if(kind==DEAL_ENTRY_OUT || kind==DEAL_ENTRY_OUT_BY) { pout+=p*v; vout+=v; tout=(datetime)HistoryDealGetInteger(d,DEAL_TIME); }
      }
      double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
      if(vin<=0 || tout<=0 || MathAbs(vin-vout)>step*0.5) { gfTxDirty=true; continue; }
      GfJournalWrite(gfTrk[i],tin,tout,vin,pin/vin,pout/vout,profit,comm,swap);
      string key=GfCloseKey(gfTrk[i].id);
      GlobalVariableDel(GfScope()+".N"+IntegerToString((long)gfTrk[i].id));
      GlobalVariableDel(key+".active"); GlobalVariableDel(key+".time"); GlobalVariableDel(key+".volume"); GlobalVariableDel(key+".hi"); GlobalVariableDel(key+".lo");
      for(int m=i;m<ArraySize(gfTrk)-1;m++) gfTrk[m]=gfTrk[m+1];
      ArrayResize(gfTrk,ArraySize(gfTrk)-1);
   }
}
// ---- startup / recovery ---------------------------------------------------------------------------------------------
bool GfLeaseAcquire()
{
   if(MQLInfoInteger(MQL_TESTER)) return true;
   gfLease=FileOpen(GfScope()+".lock",FILE_COMMON|FILE_READ|FILE_WRITE|FILE_BIN);
   if(gfLease==INVALID_HANDLE) { Print("GF executor already active (or ownership lease unavailable) for this account/symbol/magic"); return false; }
   return true;
}
void GfLeaseRelease() { if(gfLease!=INVALID_HANDLE) { FileClose(gfLease); gfLease=INVALID_HANDLE; } }
// Owned history must be readable, the position scan complete, and any stray pending orders of ours removed before
// the first entry. Owned positions are managed (and flattened on deadline) throughout.
void GfRecoveryStep(datetime nowS)
{
   if(gfRecoveryReady) return;
   if(MQLInfoInteger(MQL_TESTER)) { gfRecoveryReady=true; return; }
   if(!TerminalInfoInteger(TERMINAL_CONNECTED) || nowS<gfRecoveryRetry) return;
   gfRecoveryRetry=nowS+30;
   MqlTick rq;
   if(!GfQuoteFresh(rq)) return;                 // tick-gated: only with live quotes
   if(!HistorySelect(0,TimeCurrent()+86400)) { GfLog("GF_RECOVERY history not available yet"); return; }
   GfScan();
   if(!gfScanOK) { GfLog("GF_RECOVERY position scan incomplete"); return; }
   for(int i=OrdersTotal()-1;i>=0;i--)          // this strategy never rests orders: remove ours, leave foreign orders alone
   {
      ulong o=OrderGetTicket(i);
      if(o==0 || OrderGetString(ORDER_SYMBOL)!=_Symbol || (ulong)OrderGetInteger(ORDER_MAGIC)!=(ulong)Magic) continue;
      MqlTradeRequest rq; MqlTradeResult rs; ZeroMemory(rq); ZeroMemory(rs);
      rq.action=TRADE_ACTION_REMOVE; rq.order=o;
      bool sent=OrderSend(rq,rs);
      if(!sent || rs.retcode!=TRADE_RETCODE_DONE)
         PrintFormat("GF_RECOVERY could not remove stray pending order %I64u retcode=%u",o,rs.retcode);
      else
         PrintFormat("GF_RECOVERY removed stray pending order %I64u retcode=%u",o,rs.retcode);
   }
   gfRecoveryReady=true;
   PrintFormat("GF_RECOVERY_READY owned=%d volume=%.2f",gfOwnedN,gfOwnedVol);
}
void GfParseExtraHolidays()
{
   GfExtraCount=0;
   string parts[]; int n=StringSplit(ExtraHolidays,',',parts);
   for(int i=0;i<n && GfExtraCount<GF_EXTRA_MAX;i++)
   {
      string s=parts[i]; StringTrimLeft(s); StringTrimRight(s);
      if(StringLen(s)!=8) continue;
      int v=(int)StringToInteger(s);
      if(v>=20070101 && v<=20991231) GfExtraHol[GfExtraCount++]=v;
   }
}
int GfRuntimeInit()
{
   if(!GfSymbolMetaOK()) { Print("GF_INIT_FAIL symbol metadata missing or invalid"); return INIT_FAILED; }
   if(!AllowOtherSymbols && StringFind(_Symbol,"USDJPY")<0 && StringFind(_Symbol,"EURJPY")<0 && StringFind(_Symbol,"GBPJPY")<0)
   { Print("GF_INIT_FAIL strategy is specified for USDJPY, EURJPY, GBPJPY only (AllowOtherSymbols=false)"); return INIT_PARAMETERS_INCORRECT; }
   if(!GfLotsValid(Lots)) { Print("GF_INIT_FAIL Lots is not on this symbol's volume grid/min/max (never rounded)"); return INIT_PARAMETERS_INCORRECT; }
   // Exposure needs no cap input: GfEntries only reaches an entry when nothing is owned, so the
   // maximum exposure is exactly one leg of Lots. Margin availability is checked per order instead.
   if(DisasterStopPips<0 || MaxFloatingLossMoney<0 || MaxEntrySpreadPips<0 || MaxLateEntrySec<0) return INIT_PARAMETERS_INCORRECT;
   int ck=ClkInit(); if(ck!=INIT_SUCCEEDED) return ck;
   if(DisasterStopPips>0)
   {
      double lvl=(double)MathMax(SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL),SymbolInfoInteger(_Symbol,SYMBOL_TRADE_FREEZE_LEVEL))*_Point;
      if(DisasterStopPips*GfPipSize()<=lvl) { Print("GF_INIT_FAIL DisasterStopPips inside broker stops/freeze level"); return INIT_PARAMETERS_INCORRECT; }
   }
   if(!MQLInfoInteger(MQL_TESTER))
   {
      // Terminal start: account info is not synchronized yet, so ACCOUNT_MARGIN_MODE still reads 0
      // (netting) even on a hedging account. Wait for real account data before refusing to run.
      for(int wait=0; wait<240 && (!TerminalInfoInteger(TERMINAL_CONNECTED) || AccountInfoInteger(ACCOUNT_LOGIN)==0); wait++)
         Sleep(250);
   }
   if((ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE)!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   { Print("GF_INIT_FAIL account is not a hedging account: GotobiFix keeps a long and a short as separate tickets and requires hedging"); return INIT_FAILED; }
   GfParseExtraHolidays();
   if(!GfLeaseAcquire()) return INIT_FAILED;
   GfLegLoad();
   ArrayResize(gfTrk,0);
   ClkRefresh(ClkNowServer());
   string newsCurrencies = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_BASE)+","
                           +SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
   NewsGuardConfigure((int)News_Impact, (int)News_Window, newsCurrencies);
   NewsGuardPoll();
   if(ClkGaveUp()) { Print("GF_INIT_FAIL the broker clock cannot be resolved in the tester: ",ClkNote()); return INIT_FAILED; }
   PrintFormat("GF_INIT symbol=%s account=%s hedging clock=%s (%s) lots=%.2f legs=%d disasterStopPips=%.1f tester=%d",
               _Symbol,AccountInfoString(ACCOUNT_SERVER),ClkText(),ClkNote(),Lots,(int)Legs,DisasterStopPips,MQLInfoInteger(MQL_TESTER));
   int ny,nm,nd; datetime nowS=ClkNowServer(); datetime u=ClkNowUtc(nowS);
   if(u>0) { int ymd=GfTokyoYmd(u); if(GfNextGotobi(ymd/10000,(ymd/100)%100,ymd%100,ny,nm,nd)) PrintFormat("GF_NEXT_GOTOBI %04d-%02d-%02d (Tokyo)",ny,nm,nd); }
   return INIT_SUCCEEDED;
}
// One pass: used by OnTick and by the live timer.
void GfProcess()
{
   datetime nowS=ClkNowServer();
   ClkRefresh(nowS);
   datetime nowUtc=ClkNowUtc(nowS);
   GfScan();
   GfRecoveryStep(nowS);
   GfAdopt();
   GfManageExits(nowS,nowUtc);
   GfScan();
   GfAdopt();
   GfReconcileLegs(nowS);
   if(gfTxDirty || ArraySize(gfTrk)>0) { gfTxDirty=false; GfJournalPass(); }
   GfEntries(nowS,nowUtc);
}
#endif
