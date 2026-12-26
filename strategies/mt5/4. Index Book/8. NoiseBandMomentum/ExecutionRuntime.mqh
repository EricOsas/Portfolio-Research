//+------------------------------------------------------------------+
//| ExecutionRuntime.mqh - Noise Band Momentum: order path and exit   |
//|                                                                  |
//|  Owns the CTrade object, the ownership test and every order call. |
//|  Behaviour is unchanged from the single-file build: same close    |
//|  rules, same trailing arithmetic, same failure logging.           |
//+------------------------------------------------------------------+
#ifndef NBM_EXECUTION_RUNTIME
#define NBM_EXECUTION_RUNTIME

#include <Trade/Trade.mqh>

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

CTrade trade;

//+------------------------------------------------------------------+
//| Runtime configuration, called once from NBMInit                  |
//+------------------------------------------------------------------+
void NBMConfigureTrade(const long magic, const int slippage)
{
   trade.SetExpertMagicNumber(magic);
   trade.SetDeviationInPoints(slippage);
}
bool   g_clockWarned = false;   // one-shot note when the session exits are waiting for the clock

//+------------------------------------------------------------------+
//| This EA's position on one symbol (selected on success)            |
//+------------------------------------------------------------------+
bool NBMHasPosition(const string sym)
{
   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == sym && PositionGetInteger(POSITION_MAGIC) == InpMagic)
         return(true);
   }
   return(false);
}

uint NBMLastRetcode()
{
   return(trade.ResultRetcode());
}

//+------------------------------------------------------------------+
//| Market entry with an initial stop and, when the model has one, a |
//| take profit in R. Volume, stop and target are computed by the    |
//| engine; this function only transports them.                      |
//+------------------------------------------------------------------+
bool NBMSendEntry(const int i, const int dir, const double lot, const double stopDist, const double entry)
{
   string sym    = g_sym[i];
   int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double sl     = NormalizeDouble(entry - dir * stopDist, digits);
   double tp     = (g_tpR > 0.0) ? NormalizeDouble(entry + dir * g_tpR * stopDist, digits) : 0.0;
   trade.SetTypeFillingBySymbol(sym);
   return(dir == 1 ? trade.Buy(lot, sym, 0.0, sl, tp, "NoiseBand")
                   : trade.Sell(lot, sym, 0.0, sl, tp, "NoiseBand"));
}

//+------------------------------------------------------------------+
//| Exit rules for an open position (already selected)                |
//+------------------------------------------------------------------+
void NBMManage(const int i)
{
   string sym    = g_sym[i];
   ulong  ticket = (ulong)PositionGetInteger(POSITION_TICKET);
   long   type   = PositionGetInteger(POSITION_TYPE);
   double open   = PositionGetDouble(POSITION_PRICE_OPEN);
   double sl     = PositionGetDouble(POSITION_SL);
   int    dir    = (type == POSITION_TYPE_BUY) ? 1 : -1;
   double price  = (dir == 1) ? SymbolInfoDouble(sym, SYMBOL_BID) : SymbolInfoDouble(sym, SYMBOL_ASK);

   // A position this run did not open (restart): resume the saved state. Only when no state was
   // persisted (first run after an upgrade, or a deleted data folder) fall back to the position
   // itself - which re-arms trailing at the entry price, so it is the fallback, not the rule.
   if(g_entryTime[i] == 0)
   {
      if(!NBMStateRestore(i, open, sl))
      {
         datetime t = (datetime)PositionGetInteger(POSITION_TIME);
         g_entryTime[i] = iTime(sym, g_tf, iBarShift(sym, g_tf, t));
         g_stopDist[i]  = (sl > 0.0) ? MathAbs(open - sl) : 0.0;
         g_best[i]      = open;
         PrintFormat("%s: NBM_STATE_NEW no saved state; re-armed trailing at the entry price", sym);
      }
      NBMStateSave(i);
   }

   // 1. Intraday only: close at the session end or on a session-clock date change.
   //    Both are wall-clock facts of the model's clock, so a broker that shifts its own offset cannot move them.
   datetime nowUtc = ClkNowUtc(ClkNowServer());
   datetime entryUtc = ClkStampToUtc(g_entryTime[i]);
   bool sessionOver = false;
   if(nowUtc > 0 && entryUtc > 0)
      sessionOver = (NBMClockMinute(nowUtc) >= g_closeMin) || (NBMClockYmd(entryUtc) != NBMClockYmd(nowUtc));
   else if(!g_clockWarned)
   {
      Print("NBM_CLOCK_WAIT broker clock unresolved; session exits wait for it: ", ClkNote());
      g_clockWarned = true;
   }
   if(sessionOver)
   {
      if(NBMNewsClosePending()) return; // do not duplicate an unsettled owned news close
      bool closed = trade.PositionClose(ticket);
      uint retcode = trade.ResultRetcode();
      if(!closed || (retcode != TRADE_RETCODE_DONE && retcode != TRADE_RETCODE_DONE_PARTIAL))
         PrintFormat("%s: close failed ticket %I64u, retcode %u (%s)", sym, ticket, retcode, trade.ResultRetcodeDescription());
      return;
   }

   // 2. Maximum holding time.
   int held = Bars(sym, g_tf, g_entryTime[i], TimeCurrent()) - 1;
   if(g_maxBars > 0 && held >= g_maxBars)
   {
      if(NBMNewsClosePending()) return; // broker SL/TP remain active while acknowledgement waits
      bool closed = trade.PositionClose(ticket);
      uint retcode = trade.ResultRetcode();
      if(!closed || (retcode != TRADE_RETCODE_DONE && retcode != TRADE_RETCODE_DONE_PARTIAL))
         PrintFormat("%s: max-hold close failed ticket %I64u, retcode %u (%s)", sym, ticket, retcode, trade.ResultRetcodeDescription());
      return;
   }

   // 3. Trailing stop: follow the best price at `trail ATR` once the trade is `trail start R` in profit.
   //    A model whose trailing distance is 0 skips this whole block (the stop stays at the entry level).
   if(g_trailAtr <= 0.0 || g_stopDist[i] <= 0.0)
      return;
   double prevBest = g_best[i];
   g_best[i] = (dir == 1) ? MathMax(g_best[i], price) : MathMin(g_best[i], price);
   if(g_best[i] != prevBest)
      NBMStateSave(i);
   if(TimeCurrent() - g_lastTrail[i] < InpTrailSeconds)
      return;
   g_lastTrail[i] = TimeCurrent();
   if(dir * (g_best[i] - open) / g_stopDist[i] < g_trailStartR)
      return;
   double atr = NBMAtr(i, 1);
   if(atr <= 0.0)
      return;
   int    digits    = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double candidate = NormalizeDouble(g_best[i] - dir * g_trailAtr * atr, digits);
   if((dir == 1 && candidate > sl) || (dir == -1 && (sl == 0.0 || candidate < sl)))
   {
      bool modified = trade.PositionModify(ticket, candidate, PositionGetDouble(POSITION_TP));
      NBMStateSave(i);              // best price and stop distance survive a restart from here on
      uint retcode = trade.ResultRetcode();
      if(!modified || retcode != TRADE_RETCODE_DONE)
         PrintFormat("%s: trailing-stop modify failed ticket %I64u, stop %.*f, retcode %u (%s)", sym, ticket, digits, candidate, retcode, trade.ResultRetcodeDescription());
   }
}


// Durable news-close desire plus a single bounded native close for the legacy executor.
// The want is written before any transport gate, survives the pre-release window, and is
// only cleared by a complete exclusive exit ledger plus its own request settlement.
string NBMNewsKey()
{
   string scope=IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN))+"/"+
      AccountInfoString(ACCOUNT_SERVER)+"/"+_Symbol+"/"+IntegerToString(InpMagic);
   uint hash=2166136261;
   for(int i=0;i<StringLen(scope);i++) hash=(hash^(uint)StringGetCharacter(scope,i))*16777619;
   return "NBMNG2_"+IntegerToString((long)hash)+"_";
}
bool NBMNewsPut(const string field,const double value)
{
   return GlobalVariableSet(NBMNewsKey()+field,value)!=0;
}
double NBMNewsHi(const ulong value){return (double)(value>>32);}
double NBMNewsLo(const ulong value){return (double)(value&0xffffffff);}
ulong NBMNewsJoin(const double hiPart,const double loPart){return ((ulong)hiPart<<32)|(ulong)loPart;}
bool NBMNewsCompleteExit(const ulong id,double &opened,double &exited,int &side)
{
   opened=0;exited=0;side=0;
   if(id==0 || !HistorySelectByPosition(id))return false;
   bool found=false;
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(step<=0)return false;
   for(int d=0;d<HistoryDealsTotal();d++)
   {
      ulong deal=HistoryDealGetTicket(d);
      if(deal==0)continue;
      if((ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=id)continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)return false;
      ENUM_DEAL_TYPE type=(ENUM_DEAL_TYPE)HistoryDealGetInteger(deal,DEAL_TYPE);
      if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL)continue;
      double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      if(!MathIsValidNumber(volume) || volume<=0)return false;
      ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_IN)
      {
         if(HistoryDealGetInteger(deal,DEAL_MAGIC)!=InpMagic)return false;
         int dealSide=type==DEAL_TYPE_BUY?1:-1;
         if(side==0)side=dealSide;
         else if(side!=dealSide)return false;
         ulong order=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
         if(order==0 || !HistoryOrderSelect(order))return false;
         if(HistoryOrderGetString(order,ORDER_SYMBOL)!=_Symbol)return false;
         if(HistoryOrderGetInteger(order,ORDER_MAGIC)!=InpMagic)return false;
         if((ulong)HistoryOrderGetInteger(order,ORDER_POSITION_ID)!=id)return false;
         if(HistoryOrderGetInteger(order,ORDER_STATE)!=ORDER_STATE_FILLED)return false;
         opened+=volume;found=true;
      }
      else if(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY) exited+=volume;
      else return false; // mixed/reversed ownership is never adopted
   }
   if(!found || opened<=0)return false;
   if(exited>opened+step*1e-6)return false;
   return true;
}
bool NBMNewsEvidence(const ulong id,double &opened,double &exited)
{
   int side=0;
   return NBMNewsCompleteExit(id,opened,exited,side);
}
bool NBMNewsAllOrdersSettled(const ulong id)
{
   for(int i=OrdersTotal()-1;i>=0;i--)
   {
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=_Symbol)continue;
      if((ulong)OrderGetInteger(ORDER_POSITION_ID)==id ||
         (ulong)OrderGetInteger(ORDER_MAGIC)==InpMagic)return false;
   }
   return true;
}
bool NBMNewsFill(const ulong order,const ulong id,double &filled)
{
   filled=0;
   if(order==0 || id==0 || !HistorySelectByPosition(id))return false;
   for(int d=0;d<HistoryDealsTotal();d++)
   {
      ulong deal=HistoryDealGetTicket(d);
      if(deal==0)continue;
      if((ulong)HistoryDealGetInteger(deal,DEAL_ORDER)!=order)continue;
      if((ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=id)continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)return false;
      ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry!=DEAL_ENTRY_OUT && entry!=DEAL_ENTRY_OUT_BY)return false;
      double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      if(!MathIsValidNumber(volume) || volume<=0)return false;
      filled+=volume;
   }
   return filled>0;
}
bool NBMNewsFindRequest(const ulong id,ulong &order)
{
   order=0;
   string key=NBMNewsKey();
   if(GlobalVariableCheck(key+"orderhi") && GlobalVariableCheck(key+"orderlo"))
   {
      ulong saved=NBMNewsJoin(GlobalVariableGet(key+"orderhi"),GlobalVariableGet(key+"orderlo"));
      if(saved>0){order=saved;return true;}
   }
   double tokenValue=GlobalVariableGet(key+"token");
   if(!MathIsValidNumber(tokenValue) || tokenValue<=0)return true;
   string token=IntegerToString((long)tokenValue);
   for(int i=HistoryOrdersTotal()-1;i>=0;i--)
   {
      ulong candidate=HistoryOrderGetTicket(i);
      if(candidate==0 || !HistoryOrderSelect(candidate))continue;
      if(HistoryOrderGetString(candidate,ORDER_COMMENT)!=token)continue;
      if(HistoryOrderGetString(candidate,ORDER_SYMBOL)!=_Symbol)continue;
      if((ulong)HistoryOrderGetInteger(candidate,ORDER_POSITION_ID)!=id)continue;
      order=candidate;return true;
   }
   for(int i=OrdersTotal()-1;i>=0;i--)
   {
      ulong candidate=OrderGetTicket(i);
      if(candidate==0)continue;
      if(OrderGetString(ORDER_COMMENT)!=token)continue;
      if(OrderGetString(ORDER_SYMBOL)!=_Symbol)continue;
      if((ulong)OrderGetInteger(ORDER_POSITION_ID)!=id)continue;
      order=candidate;return true;
   }
   return true;
}
bool NBMNewsPosition(const ulong id,ulong &ticket,double &quantity)
{
   ticket=0;quantity=0;
   for(int p=PositionsTotal()-1;p>=0;p--)
   {
      ulong candidate=PositionGetTicket(p);
      if(candidate==0)continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER)!=id)continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol)continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagic)continue;
      ticket=candidate;quantity=PositionGetDouble(POSITION_VOLUME);return true;
   }
   return false;
}
bool NBMNewsSettle(const ulong id)
{
   string key=NBMNewsKey();
   double savedOpened=GlobalVariableGet(key+"opened"),savedExited=GlobalVariableGet(key+"exited");
   double requested=GlobalVariableGet(key+"qty"),savedSide=GlobalVariableGet(key+"side");
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(step<=0 || !MathIsValidNumber(requested) || requested<=0)return false;
   ulong ticket=0;double live=0;
   bool present=NBMNewsPosition(id,ticket,live);
   double opened=0,exited=0;int side=0;
   if(!NBMNewsCompleteExit(id,opened,exited,side))return false;
   double eps=step*1e-6;
   if(side!=(int)savedSide || MathAbs(opened-savedOpened)>eps || exited<savedExited-eps)return false;
   if(present && MathAbs(live-(opened-exited))>eps)return false;
   if(!present && opened-exited>eps)return false;
   if(!NBMNewsAllOrdersSettled(id))return false;
   ulong order=0;
   if(!NBMNewsFindRequest(id,order))return false;
   if(order>0)
   {
      if(!HistoryOrderSelect(order))return false; // still working: never duplicate
      if(HistoryOrderGetString(order,ORDER_SYMBOL)!=_Symbol)return false;
      long orderPosition=HistoryOrderGetInteger(order,ORDER_POSITION_ID);
      if(orderPosition!=(long)id && orderPosition!=0)return false;
      long state=HistoryOrderGetInteger(order,ORDER_STATE);
      bool terminal=state==ORDER_STATE_FILLED || state==ORDER_STATE_CANCELED ||
         state==ORDER_STATE_EXPIRED || state==ORDER_STATE_REJECTED;
      if(!terminal)return false;
      double filled=0;
      if(!NBMNewsFill(order,id,filled) && state!=ORDER_STATE_CANCELED &&
         state!=ORDER_STATE_EXPIRED && state!=ORDER_STATE_REJECTED)return false;
      if(state==ORDER_STATE_FILLED)
      {
         if(!present && MathAbs(exited-opened)<=eps && MathAbs(filled-requested)<=eps)
         {
            NBMNewsPut("valid",0);GlobalVariablesFlush();
            Print("[NBM] NEWS_FLATTEN settled: complete matched exit");
            return true;
         }
         return false;
      }
      if(filled>eps)
      {
         if(present && MathAbs(live-(requested-filled))<=eps &&
            MathAbs((exited-savedExited)-filled)<=eps)
         {
            NBMNewsPut("valid",1);
            NBMNewsPut("qty",requested-filled); // only the verified remainder may be sent
            NBMNewsPut("exited",savedExited+filled);
            NBMNewsPut("retryafter",(double)(TimeCurrent()+5));
            GlobalVariablesFlush();
            Print("[NBM] NEWS_FLATTEN terminal partial; only the verified remainder is wanted");
            return true;
         }
         return false;
      }
      // Terminal zero fill: bounded retry of the unchanged full quantity.
      if(present && MathAbs(live-requested)<=eps)
      {
         NBMNewsPut("valid",1);
         NBMNewsPut("retryafter",(double)(TimeCurrent()+5));
         GlobalVariablesFlush();
         return true;
      }
      if(!present && MathAbs(exited-opened)<=eps)
      {
         NBMNewsPut("valid",0);GlobalVariablesFlush();
         Print("[NBM] NEWS_FLATTEN settled: position already flat with complete exits");
         return true;
      }
      return false;
   }
   if(present)return false; // unknown request while the position lives: wait
   NBMNewsPut("valid",0);GlobalVariablesFlush();
   Print("[NBM] NEWS_FLATTEN settled: complete matched exit and no own request");
   return true;
}
bool NBMNewsClosePending()
{
   if(NewsGuardIsTester())return false;
   string key=NBMNewsKey();
   if(!GlobalVariableCheck(key+"valid"))return false;
   double valid=GlobalVariableGet(key+"valid");
   if(valid==0)return false;
   if(valid!=1 && valid!=2)return true;
   if(!GlobalVariableCheck(key+"hi") || !GlobalVariableCheck(key+"lo"))return true;
   ulong id=NBMNewsJoin(GlobalVariableGet(key+"hi"),GlobalVariableGet(key+"lo"));
   if(id==0)return true;
   if(NBMNewsSettle(id))return false;
   return true;
}
void NBMNewsWantCapture()
{
   if(NewsGuardIsTester())return;
   string key=NBMNewsKey();
   if(GlobalVariableCheck(key+"valid") && GlobalVariableGet(key+"valid")!=0)return;
   if(!News_Flatten_Before || !NewsGuardPreRelease())return;
   ulong ticket=0;
   for(int p=PositionsTotal()-1;p>=0;p--)
   {
      ulong candidate=PositionGetTicket(p);
      if(candidate==0)continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol)continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagic)continue;
      ticket=candidate;break;
   }
   if(ticket==0)return;
   ulong id=0;double opened=0,exited=0,quantity=0;int side=0;
   id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   quantity=PositionGetDouble(POSITION_VOLUME);
   side=PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?1:-1;
   if(!NBMNewsCompleteExit(id,opened,exited,side))return;
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(step<=0 || quantity<=0 || MathAbs(opened-exited-quantity)>step*1e-6)return;
   bool ok=NBMNewsPut("valid",-1);
   ok=NBMNewsPut("hi",NBMNewsHi(id)) && ok;
   ok=NBMNewsPut("lo",NBMNewsLo(id)) && ok;
   ok=NBMNewsPut("thi",NBMNewsHi(ticket)) && ok;
   ok=NBMNewsPut("tlo",NBMNewsLo(ticket)) && ok;
   ok=NBMNewsPut("qty",quantity) && ok;
   ok=NBMNewsPut("opened",opened) && ok;
   ok=NBMNewsPut("exited",exited) && ok;
   ok=NBMNewsPut("side",(double)side) && ok;
   ok=NBMNewsPut("attempts",0) && ok;
   ok=NBMNewsPut("retryafter",0) && ok;
   ok=NBMNewsPut("token",0) && ok;
   ok=NBMNewsPut("orderhi",0) && ok;ok=NBMNewsPut("orderlo",0) && ok;
   ok=NBMNewsPut("dealhi",0) && ok;ok=NBMNewsPut("deallo",0) && ok;
   GlobalVariablesFlush();
   if(!ok){NBMNewsPut("valid",0);return;}
   if(!NBMNewsPut("valid",1))return;
   GlobalVariablesFlush();
   PrintFormat("[NBM] NEWS_FLATTEN durable want captured ticket=%I64u before transport",ticket);
}

long NBMCloseRejectTickMsc=0;   // tick of the last definitive close rejection
bool NBMQuoteFresh(MqlTick &q)
{
   if(!SymbolInfoTick(_Symbol,q) || q.bid<=0 || q.ask<q.bid || q.time<=0) return false;
   if(MQLInfoInteger(MQL_TESTER)) return true;
   datetime now=TimeTradeServer();
   return now>=q.time && now-q.time<=15;
}
void NBMNewsDrive()
{
   if(NewsGuardIsTester())return;
   string key=NBMNewsKey();
   if(!GlobalVariableCheck(key+"valid"))return;
   double valid=GlobalVariableGet(key+"valid");
   if(valid==0)return;
   if(valid==-1)return; // torn want payload: wait/fault, never adopt
   ulong id=NBMNewsJoin(GlobalVariableGet(key+"hi"),GlobalVariableGet(key+"lo"));
   if(id==0)return;
   if(valid==2)
   {
      NBMNewsSettle(id);
      return;
   }
   ulong ticket=0;double live=0;
   if(!NBMNewsPosition(id,ticket,live))
   {
      double opened=0,exited=0;int side=0;
      if(NBMNewsCompleteExit(id,opened,exited,side) &&
         MathAbs(opened-exited)<=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP)*1e-6)
      {
         NBMNewsPut("valid",0);GlobalVariablesFlush();
         Print("[NBM] NEWS_FLATTEN want cleared: complete matched exit");
      }
      return;
   }
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))return;
   double attempts=GlobalVariableGet(key+"attempts");
   if(attempts>=3)return;
   if(TimeCurrent()<(datetime)GlobalVariableGet(key+"retryafter"))return;
   MqlTick quote;
   if(!NBMQuoteFresh(quote))return;                       // market shut: no news close off a frozen tick
   if(quote.time_msc<=NBMCloseRejectTickMsc)return;       // wait for a newer tick before retrying
   double opened=0,exited=0;int side=0;
   if(!NBMNewsCompleteExit(id,opened,exited,side))return;
   if(!NBMNewsAllOrdersSettled(id))return; // another helper's close is still working
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double requested=GlobalVariableGet(key+"qty");
   if(step<=0 || !MathIsValidNumber(requested) || requested<=0 ||
      MathAbs(opened-exited-requested)>step*1e-6 || MathAbs(live-requested)>step*1e-6)return;
   ulong token=(ulong)((long)TimeCurrent()*1000)+GetTickCount64()%1000;
   ulong ticketNow=ticket;
   if(!PositionSelectByTicket(ticketNow))return;
   bool ok=NBMNewsPut("attempts",attempts+1);
   ok=NBMNewsPut("token",(double)token) && ok;
   ok=NBMNewsPut("orderhi",0) && ok;ok=NBMNewsPut("orderlo",0) && ok;
   ok=NBMNewsPut("dealhi",0) && ok;ok=NBMNewsPut("deallo",0) && ok;
   GlobalVariablesFlush(); // complete payload is durable before the active commit
   if(!ok)return;
   if(!NBMNewsPut("valid",2))return;
   GlobalVariablesFlush(); // active commit immediately before the single bounded send
   MqlTradeRequest request;MqlTradeResult result;
   ZeroMemory(request);ZeroMemory(result);
   long type=PositionGetInteger(POSITION_TYPE);
   request.action=TRADE_ACTION_DEAL;
   request.position=ticketNow;
   request.symbol=_Symbol;
   request.volume=requested;
   request.type=type==POSITION_TYPE_BUY?ORDER_TYPE_SELL:ORDER_TYPE_BUY;
   request.price=SymbolInfoDouble(_Symbol,type==POSITION_TYPE_BUY?SYMBOL_BID:SYMBOL_ASK);
   request.deviation=InpSlippage;
   request.magic=InpMagic;
   request.comment=IntegerToString((long)token);
   long filling=SymbolInfoInteger(_Symbol,SYMBOL_FILLING_MODE);
   if((filling&SYMBOL_FILLING_FOK)!=0)request.type_filling=ORDER_FILLING_FOK;
   else if((filling&SYMBOL_FILLING_IOC)!=0)request.type_filling=ORDER_FILLING_IOC;
   else request.type_filling=ORDER_FILLING_RETURN;
   if(!OrderSend(request,result) && result.retcode==0)result.retcode=TRADE_RETCODE_CONNECTION;
   uint ret=result.retcode; // a refusal still carries the decisive retcode even when sent is false
   ulong order=result.order,deal=result.deal;
   if(order>0)
   {
      NBMNewsPut("orderhi",NBMNewsHi(order));
      NBMNewsPut("orderlo",NBMNewsLo(order));
      GlobalVariablesFlush();
   }
   if(deal>0)
   {
      NBMNewsPut("dealhi",NBMNewsHi(deal));
      NBMNewsPut("deallo",NBMNewsLo(deal));
      GlobalVariablesFlush();
   }
   if(order>0 || deal>0){NBMNewsPut("ack",1);GlobalVariablesFlush();}
   bool refused=ret==10004 || ret==10006 || ret==10007 || (ret>=10013 && ret<=10022) ||
      ret==10024 || ret==10026 || ret==10027 || ret==10029 || ret==10030 || ret==10032 ||
      ret==10033 || ret==10034 || ret==10035 || ret==10038 || ret==10040;
   if(refused && order==0 && deal==0)
   {
      NBMCloseRejectTickMsc=quote.time_msc; // definitive: retry only on a newer tick
      NBMNewsPut("valid",1); // keep the durable want; bounded retry only
      NBMNewsPut("retryafter",(double)(TimeCurrent()+5));
      GlobalVariablesFlush();
      PrintFormat("[NBM] NEWS_FLATTEN definite refusal retcode=%u; durable want retained",ret);
      return;
   }
   PrintFormat("[NBM] NEWS_FLATTEN ticket=%I64u retcode=%u order=%I64u deal=%I64u; ownership/protection retained",
      ticketNow,ret,order,deal);
   NBMNewsSettle(id);
}
void NBMEvaluateNewsControls()
{
   if(NewsGuardIsTester())return;
   NBMNewsWantCapture(); // before any transport gate, even with zero attempts
   NBMNewsDrive();       // tick and timer drive the same durable want
}
#endif // NBM_EXECUTION_RUNTIME
