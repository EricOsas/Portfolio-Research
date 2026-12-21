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

 // Commission is learned only from a fully closed, owned broker position.
 // Tester fees are simulation settings, never evidence of a broker schedule.
 double NQPEntryChargesPerLot(ulong positionId)
 {
    if(!HistorySelectByPosition(positionId)) return 0;
    double volume=0,charges=0;
    for(int i=0;i<HistoryDealsTotal();i++)
    {
       ulong d=HistoryDealGetTicket(i);
       if(HistoryDealGetInteger(d,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
       volume+=HistoryDealGetDouble(d,DEAL_VOLUME);
       charges-=HistoryDealGetDouble(d,DEAL_COMMISSION)+HistoryDealGetDouble(d,DEAL_FEE);
    }
    return volume>0 ? MathMax(0,charges/volume) : 0;
 }
 double NQPCommissionEstimate()
 {
    if(MQLInfoInteger(MQL_TESTER)) return CommissionRTPerLot;
    static datetime checked=0;static double observed=0;static bool known=false;
    static long login=0;static string server="";
    if(login!=AccountInfoInteger(ACCOUNT_LOGIN) || server!=AccountInfoString(ACCOUNT_SERVER))
    {login=AccountInfoInteger(ACCOUNT_LOGIN);server=AccountInfoString(ACCOUNT_SERVER);checked=0;known=false;observed=0;}
    datetime now=TimeCurrent();
    if(checked>0 && now-checked<60) return known ? observed : CommissionRTPerLot;
    checked=now;
    if(!HistorySelect(0,now+1)) return known ? observed : CommissionRTPerLot;
    ulong candidates[];int n=0;
    for(int i=HistoryDealsTotal()-1;i>=0 && n<128;i--)
    {
       ulong d=HistoryDealGetTicket(i);
       long direction=HistoryDealGetInteger(d,DEAL_ENTRY);
       if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol || (ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic ||
          (direction!=DEAL_ENTRY_OUT && direction!=DEAL_ENTRY_OUT_BY)) continue;
       ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);bool duplicate=false;
       for(int j=0;j<n;j++) if(candidates[j]==id){duplicate=true;break;}
       if(!duplicate){ArrayResize(candidates,n+1);candidates[n++]=id;}
    }
    for(int j=0;j<n;j++)
    {
       if(!HistorySelectByPosition(candidates[j])) continue;
       double opened=0,closed=0,charges=0;bool valid=true;
       for(int i=0;i<HistoryDealsTotal();i++)
       {
          ulong d=HistoryDealGetTicket(i);long direction=HistoryDealGetInteger(d,DEAL_ENTRY);
          if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol || (ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic){valid=false;break;}
          if(direction==DEAL_ENTRY_IN) opened+=HistoryDealGetDouble(d,DEAL_VOLUME);
          else if(direction==DEAL_ENTRY_OUT || direction==DEAL_ENTRY_OUT_BY) closed+=HistoryDealGetDouble(d,DEAL_VOLUME);
          else {valid=false;break;}
          charges-=HistoryDealGetDouble(d,DEAL_COMMISSION)+HistoryDealGetDouble(d,DEAL_FEE);
       }
       if(!valid || opened<=0 || MathAbs(opened-closed)>1e-8 || !MathIsValidNumber(charges)) continue;
       double rate=MathMax(0,charges/opened);
       if(!known || MathAbs(rate-observed)>1e-8)
          PrintFormat("NQP_COMMISSION_SOURCE broker completedPosition=%I64u roundTripPerLot=%.8f",candidates[j],rate);
       known=true;observed=rate;break; // Zero is a valid observed schedule.
    }
    return known ? observed : CommissionRTPerLot;
 }
 bool NQPCostCoveredPrice(int side,double entry,double commission,double &price)
 {
    double tick=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE),cash=0,slip=0;
    ENUM_ORDER_TYPE type=side==1 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
    if(tick<=0 || !OrderCalcProfit(type,_Symbol,1.0,entry,entry+side*tick,cash) ||
       !OrderCalcProfit(type,_Symbol,1.0,entry,entry-side*SlipPrice,slip) ||
       cash<=0 || !MathIsValidNumber(cash) || commission<0 || !MathIsValidNumber(commission)) return false;
    double raw=entry+side*(commission+MathAbs(slip))*tick/cash;
    price=NormalizeDouble((side==1 ? MathCeil(raw/tick-1e-9) : MathFloor(raw/tick+1e-9))*tick,_Digits);
    return MathIsValidNumber(price);
 }

#ifndef NQP_STRATEGY_TRADE_EXPORT
#define NQP_STRATEGY_TRADE_EXPORT
datetime NQPServerUTC(datetime server)
{
   return NQPClockUTC(server);
}
bool NQPExportTrades(string path)
{
   datetime begin=0,end=TimeCurrent()+1;
   string stage="TESTER";
   if(!HistorySelect(begin,end-1)) return false;
   int f=FileOpen(path,FILE_COMMON|FILE_WRITE|FILE_CSV|FILE_ANSI,',');
   if(f==INVALID_HANDLE) return false;
   FileWrite(f,"model","variant","feed","stage","run_id","position_id","exit_deal","entry_server","exit_server","entry_utc","exit_utc","central_date","side","volume","entry_price","exit_price","original_sl","original_tp","broker_net","modeled_cost","adjusted_net","risk_budget_cash","net_over_budget","real_entry_ordinal","model_attempt","exit_reason");
   string variant=SyntheticFirst ? "synthetic_first" : Management==M1RStep ? "M1_Rstep_TP"+DoubleToString(TargetR,1) : "nqp_fixed_bracket";
   datetime entryTime=0,previousDay=0;double entryPrice=0,entryVolume=0,sl=0,tp=0,costLot=0;
   long positionId=0;int side=0,ordinal=0,exits=0;double reconstructed=0;
   bool ok=true;
   for(int i=0;i<HistoryDealsTotal();i++)
   {
      ulong deal=HistoryDealGetTicket(i);
      if((ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic || HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol) continue;
      long direction=HistoryDealGetInteger(deal,DEAL_ENTRY);
      datetime t=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
      double qty=HistoryDealGetDouble(deal,DEAL_VOLUME),price=HistoryDealGetDouble(deal,DEAL_PRICE);
      if(direction==DEAL_ENTRY_IN)
      {
         if(entryVolume>1e-8){ok=false;break;}
         entryTime=t;entryPrice=price;entryVolume=qty;
         positionId=HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         side=HistoryDealGetInteger(deal,DEAL_TYPE)==DEAL_TYPE_BUY ? 1 : -1;
         ulong order=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
         sl=HistoryOrderGetDouble(order,ORDER_SL);tp=HistoryOrderGetDouble(order,ORDER_TP);
         double slipLoss=0;
         if(!OrderCalcProfit(ORDER_TYPE_BUY,_Symbol,1.0,price,price-2*SlipPrice,slipLoss)){ok=false;break;}
         costLot=CommissionRTPerLot+MathAbs(slipLoss);
         datetime d=NQPDay(t);if(d!=previousDay){ordinal=0;previousDay=d;}ordinal++;
      }
      else if(direction==DEAL_ENTRY_OUT || direction==DEAL_ENTRY_OUT_BY)
      {
         if(entryVolume<=0 || HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=positionId || qty>entryVolume+1e-8 || NQPDay(t)!=NQPDay(entryTime)){ok=false;break;}
         double broker=HistoryDealGetDouble(deal,DEAL_PROFIT)+HistoryDealGetDouble(deal,DEAL_COMMISSION)+HistoryDealGetDouble(deal,DEAL_SWAP)+HistoryDealGetDouble(deal,DEAL_FEE);
         double entryCharge=NQPEntryChargesPerLot((ulong)positionId)*qty;
         // The history helper changes selection: restore the full export window.
         HistorySelect(begin,end-1);
         double exitCharge=HistoryDealGetDouble(deal,DEAL_COMMISSION)+HistoryDealGetDouble(deal,DEAL_FEE);
         double nativeCommission=MathMax(0,entryCharge-exitCharge);
         double cost=costLot*qty-MathMin(CommissionRTPerLot*qty,nativeCommission),net=broker-entryCharge-cost;
         FileWrite(f,NQPOutputFamily,variant,_Symbol,stage,RunId,positionId,deal,
            TimeToString(entryTime,TIME_DATE|TIME_SECONDS),TimeToString(t,TIME_DATE|TIME_SECONDS),
            TimeToString(NQPServerUTC(entryTime),TIME_DATE|TIME_SECONDS),TimeToString(NQPServerUTC(t),TIME_DATE|TIME_SECONDS),
            TimeToString(NQPDay(t),TIME_DATE),side==1 ? "LONG" : "SHORT",qty,entryPrice,price,sl,tp,
            broker,cost,net,UseFixedSize ? 0 : RiskCash,UseFixedSize ? 0 : net/RiskCash,ordinal,ordinal+(SyntheticFirst ? 1 : 0),(int)HistoryDealGetInteger(deal,DEAL_REASON));
         entryVolume-=qty;exits++;reconstructed+=net;
      }
   }
   FileClose(f);
   double expected=TesterStatistics(STAT_PROFIT)-totalCost;
   ok=ok && entryVolume<1e-8 && exits==(int)TesterStatistics(STAT_TRADES) && MathAbs(reconstructed-expected)<.01;
   PrintFormat("NQP_TRADE_EXPORT_%s rows=%d net=%.2f expected=%.2f",ok ? "PASS" : "FAIL",exits,reconstructed,expected);
   return ok;
}
#endif

#ifndef NQP_STRATEGY_RUNTIME
#define NQP_STRATEGY_RUNTIME
// Owned-position lifecycle for production EAs and archived research fixtures.
bool runtimeBlocked=false;
bool runtimeRecoveryHold=false;
bool runtimeEntryPending=false;
datetime runtimeIntentTime=0;
ulong runtimeIntentNonce=0;
double runtimeIntentStop=0,runtimeIntentTarget=0;
bool NQPRecoveryIntentMatches(bool pending,datetime sent,datetime filled,double plannedStop,double plannedTarget,double brokerStop,double brokerTarget,double tick)
{
   return pending && sent>0 && filled>=sent && filled<=sent+60 && tick>0
      && plannedStop>0 && plannedTarget>0 && MathIsValidNumber(plannedStop) && MathIsValidNumber(plannedTarget)
      && MathAbs(plannedStop-brokerStop)<tick*1e-6 && MathAbs(plannedTarget-brokerTarget)<tick*1e-6;
}
bool NQPRecoveryPositionMatches(double hi,double lo,ulong actual,datetime savedTime,datetime actualTime,double risk)
{
   return MathIsValidNumber(hi) && MathIsValidNumber(lo) && hi>=0 && hi<=4294967295.0 && lo>=0 && lo<=4294967295.0
      && hi==MathFloor(hi) && lo==MathFloor(lo) && actual>0 && (((ulong)hi<<32)|(ulong)lo)==actual
      && savedTime>0 && savedTime==actualTime && MathIsValidNumber(risk) && risk>0;
}
bool runtimeJournalOK=true;
bool runtimeJournalTesting=false;
long runtimeAccountId=0;
long runtimeAccountMode=0;
string runtimeAccountServer="";
string runtimeAccountKey="";
int runtimeLockFile=INVALID_HANDLE;
datetime runtimeInitialSource=0;
bool runtimeHistoryReady=false;
string NQPStateKey(){return runtimeJournalTesting ? "NQP.fixture."+RunId+"." : runtimeAccountKey;}
// Pre-rename builds locked "VaultBreakLocks/<key>lock". Honour that lock so an old and a new build cannot trade the same account.
bool NQPLegacyLockHeld()
{
   string legacy="VaultBreakLocks/"+NQPStateKey()+"lock";
   if(!FileIsExist(legacy,FILE_COMMON)) return false;
   int h=FileOpen(legacy,FILE_COMMON|FILE_BIN|FILE_READ|FILE_WRITE);
   if(h==INVALID_HANDLE) return true;
   FileClose(h);
   return false;
}
// Order/position comments: "NQP#" is written now; "VB#" is still recognised for orders sent by the pre-rename build.
bool NQPCommentMatches(const string comment,const long nonce)
{
   string id=IntegerToString(nonce);
   return comment=="NQP#"+id || comment=="VB#"+id;
}
bool nqBrokerRestriction=false;
bool nqRecoveryEvidencePending=false;
ulong nqRecoveryNextTick=0;
bool NQRestrictionResult(uint ret,string comment)
{
   string text=comment;StringToLower(text);
   return ret==10017 || ret==10026 || ret==10027 || ret==10042 || ret==10043 || ret==10044
      || StringFind(text,"liquidation")>=0 || StringFind(text,"liquidate only")>=0
      || StringFind(text,"account restricted")>=0 || StringFind(text,"account is restricted")>=0
      || StringFind(text,"permission")>=0 || StringFind(text,"not authorized")>=0
      || StringFind(text,"trading disabled")>=0 || StringFind(text,"trading is disabled")>=0;
}
bool NQBrokerRestricted()
{
   if(!MQLInfoInteger(MQL_TESTER))
   {
      string key=NQPStateKey();
      if(key=="")return true;
      if(GlobalVariableCheck(key+"restricted") && GlobalVariableGet(key+"restricted")!=0)nqBrokerRestriction=true;
   }
   if(nqBrokerRestriction)runtimeBlocked=true;
   return nqBrokerRestriction;
}
void NQObserveBrokerResult(uint ret,string comment)
{
   if(!NQRestrictionResult(ret,comment))return;
   nqBrokerRestriction=true;runtimeBlocked=true;
   // Independent of the daily checkpoint: a reset cannot clear the broker pause.
   if(!MQLInfoInteger(MQL_TESTER))
   {
      if(NQPStateKey()=="" || GlobalVariableSet(NQPStateKey()+"restricted",(double)(ret>0 ? ret : 1))==0)
      {runtimeRecoveryHold=true;Print("NQ RESTRICTION JOURNAL FAILED: requests paused; broker protection retained");return;}
      GlobalVariablesFlush();
   }
   PrintFormat("NQ BROKER RESTRICTED ret=%u %s; requests paused, existing broker protection retained",ret,comment);
}

bool NQRestoreTimeContract(string key)
{
   string fields[]={"nqtimevalid","nqtimeenabled","nqminutes","nqdeadline"};
   for(int i=0;i<ArraySize(fields);i++)if(!GlobalVariableCheck(key+fields[i]))return false;
   double enabled=GlobalVariableGet(key+"nqtimeenabled"),minutes=GlobalVariableGet(key+"nqminutes"),deadline=GlobalVariableGet(key+"nqdeadline");
   if(GlobalVariableGet(key+"nqtimevalid")!=1 || (enabled!=0 && enabled!=1)
      || !MathIsValidNumber(minutes) || minutes<1 || minutes>1440 || minutes!=MathFloor(minutes)
      || !MathIsValidNumber(deadline) || deadline<0 || deadline!=MathFloor(deadline))return false;
   nqTimeContractKnown=true;nqTimeEnabled=enabled==1;nqTimeMinutes=(int)minutes;nqTradeDeadlineMsc=(long)deadline;
   return true;
}
bool NQSelectedOwned(ulong ticket)
{
   if(!PositionSelectByTicket(ticket) || PositionGetString(POSITION_SYMBOL)!=_Symbol
      || (ulong)PositionGetInteger(POSITION_MAGIC)!=Magic)return false;
   if(MQLInfoInteger(MQL_TESTER))return true;
   return NQPRuntimeAccountContextValid() && !runtimeRecoveryHold && nqVerifiedPositionId>0
      && (ulong)PositionGetInteger(POSITION_IDENTIFIER)==nqVerifiedPositionId
      && PositionGetInteger(POSITION_TIME)==nqVerifiedOpenTime;
}
bool NQBindEntryReceipt()
{
   if(!OwnPosition())return false;
   ulong position=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   long opened=PositionGetInteger(POSITION_TIME);
   ulong receipt=trade.ResultDeal(),order=trade.ResultOrder();bool verified=false;
   if(receipt>0 && HistoryDealSelect(receipt))
      verified=HistoryDealGetString(receipt,DEAL_SYMBOL)==_Symbol
         && (ulong)HistoryDealGetInteger(receipt,DEAL_MAGIC)==Magic
         && HistoryDealGetInteger(receipt,DEAL_ENTRY)==DEAL_ENTRY_IN
         && (ulong)HistoryDealGetInteger(receipt,DEAL_POSITION_ID)==position;
   if(!verified && order>0 && HistoryOrderSelect(order))
      verified=HistoryOrderGetString(order,ORDER_SYMBOL)==_Symbol
         && (ulong)HistoryOrderGetInteger(order,ORDER_MAGIC)==Magic
         && (ulong)HistoryOrderGetInteger(order,ORDER_POSITION_ID)==position;
   if(!verified || position==0 || opened<=0)return false;
   nqVerifiedPositionId=position;nqVerifiedOpenTime=opened;return true;
}
string NQPRuntimeOwnershipKey(long login,string server,long mode,string symbol,ulong magic)
{
   string identity=StringFormat("%I64d|%s|%I64d|%s|%I64u",login,server,mode,symbol,magic);
   ulong hash=14695981039346656037;
   for(int i=0;i<StringLen(identity);i++){hash^=(ulong)StringGetCharacter(identity,i);hash*=1099511628211;}
   return "NQP."+StringFormat("%I64u",hash)+".";
}
void NQPStatePut(string k,double value)
{
   if(GlobalVariableSet(k,value)==0){runtimeJournalOK=false;runtimeBlocked=true;Print("NQP JOURNAL WRITE FAILED: entries blocked");}
}
// BEGIN SELF-CONTAINED CLOSE RECOVERY
#ifndef NQ_CLOSE_RECOVERY
#define NQ_CLOSE_RECOVERY
// Exact-position close intents are separate from the original-risk checkpoint:
// a damaged risk journal must not erase an unacknowledged broker request.
// valid: 0 none, -1 payload being written, 1 complete but never committed, 2 request active.
// A restart that finds 1 or 2 treats the request as unresolved: wait/fault, never replay.
bool runtimeClosePending=false,runtimeCloseAttention=false;
bool runtimeCloseRejected=false;
bool RecoveryClosePut(string key,double value)
{
   if(GlobalVariableSet(key,value)>0)return true;
   runtimeBlocked=true;runtimeCloseAttention=true;
   Print("RECOVERY ATTENTION: close-intent journal write failed; no unjournaled close request");
   return false;
}
double RecoveryCloseHi(ulong value){return (double)(value>>32);}
double RecoveryCloseLo(ulong value){return (double)(value&0xffffffff);}
ulong RecoveryCloseJoin(double hiPart,double loPart){return ((ulong)hiPart<<32)|(ulong)loPart;}
bool RecoveryCloseU32(string key)
{
   if(!GlobalVariableCheck(key))return false;
   double value=GlobalVariableGet(key);
   return MathIsValidNumber(value) && value>=0 && value<=4294967295.0 && value==MathFloor(value);
}
// Complete exclusive opening ledger: same position id, symbol, magic and side; every
// opening deal is backed by its terminal filled order; no foreign IN and no INOUT.
bool RecoveryCloseLedger(ulong id,double &opened,double &exited,int &side)
{
   opened=0;exited=0;side=0;
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(id==0 || step<=0 || !HistorySelectByPosition(id))return false;
   int total=HistoryDealsTotal();
   if(total<=0)return false;
   bool sawOpen=false;
   for(int i=0;i<total;i++)
   {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0)continue;
      if((ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=id)continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)return false;
      long type=HistoryDealGetInteger(deal,DEAL_TYPE);
      if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL)continue;
      double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      if(!MathIsValidNumber(volume) || volume<=0)return false;
      long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_IN)
      {
         if((ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic)return false;
         int dealSide=type==DEAL_TYPE_BUY?1:-1;
         if(side==0)side=dealSide;
         else if(side!=dealSide)return false;
         ulong order=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
         if(order==0 || !HistoryOrderSelect(order))return false;
         if(HistoryOrderGetString(order,ORDER_SYMBOL)!=_Symbol)return false;
         if((ulong)HistoryOrderGetInteger(order,ORDER_MAGIC)!=Magic)return false;
         if((ulong)HistoryOrderGetInteger(order,ORDER_POSITION_ID)!=id)return false;
         if(HistoryOrderGetInteger(order,ORDER_STATE)!=ORDER_STATE_FILLED)return false;
         opened+=volume;sawOpen=true;
      }
      else if(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY)exited+=volume;
      else return false;
   }
   if(!sawOpen || opened<=0)return false;
   if(exited>opened+step*1e-6)return false;
   return true;
}
bool RecoveryCloseAllOrdersSettled(ulong id)
{
   for(int i=OrdersTotal()-1;i>=0;i--)
   {
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=_Symbol)continue;
      if((ulong)OrderGetInteger(ORDER_POSITION_ID)==id || (ulong)OrderGetInteger(ORDER_MAGIC)==Magic)
         return false;
   }
   return true;
}
// Filled volume of one close order, matched by order, position and symbol.
bool RecoveryCloseOrderFill(ulong order,ulong id,double &filled)
{
   filled=0;
   if(order==0 || id==0 || !HistorySelectByPosition(id))return false;
   int total=HistoryDealsTotal();
   for(int i=0;i<total;i++)
   {
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0)continue;
      if((ulong)HistoryDealGetInteger(deal,DEAL_ORDER)!=order)continue;
      if((ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID)!=id)continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)return false;
      long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry!=DEAL_ENTRY_OUT && entry!=DEAL_ENTRY_OUT_BY)return false;
      double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
      if(!MathIsValidNumber(volume) || volume<=0)return false;
      filled+=volume;
   }
   return filled>0;
}
// The saved acknowledgement, else this request's exact token. No time/volume inference.
bool RecoveryCloseFindRequest(string k,ulong id,ulong &order)
{
   order=0;
   if(RecoveryCloseU32(k+"orderhi") && RecoveryCloseU32(k+"orderlo"))
   {
      ulong saved=RecoveryCloseJoin(GlobalVariableGet(k+"orderhi"),GlobalVariableGet(k+"orderlo"));
      if(saved>0){order=saved;return true;}
   }
   double tokenValue=GlobalVariableGet(k+"token");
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
bool RecoveryCloseReconcile(string stateKey)
{
   if(MQLInfoInteger(MQL_TESTER))return true;
   string k=stateKey+"close.";
   runtimeCloseRejected=GlobalVariableCheck(k+"retryafter") && GlobalVariableGet(k+"retryafter")>TimeCurrent();
   if(!GlobalVariableCheck(k+"valid") || GlobalVariableGet(k+"valid")==0)
   {runtimeClosePending=false;runtimeCloseAttention=false;return true;}
   runtimeClosePending=true;
   double valid=GlobalVariableGet(k+"valid");
   if(valid!=1 && valid!=2){runtimeCloseAttention=true;return false;}
   string fields[]={"hi","lo","qty","opened","exited","time","side","orderhi","orderlo","dealhi","deallo"};
   for(int i=0;i<ArraySize(fields);i++)
      if(!GlobalVariableCheck(k+fields[i])){runtimeCloseAttention=true;return false;}
   for(int i=0;i<ArraySize(fields);i++)
   {
      double value=GlobalVariableGet(k+fields[i]);
      if(!MathIsValidNumber(value)){runtimeCloseAttention=true;return false;}
   }
   if(!RecoveryCloseU32(k+"hi") || !RecoveryCloseU32(k+"lo") ||
      !RecoveryCloseU32(k+"orderhi") || !RecoveryCloseU32(k+"orderlo") ||
      !RecoveryCloseU32(k+"dealhi") || !RecoveryCloseU32(k+"deallo"))
   {runtimeCloseAttention=true;return false;}
   ulong id=RecoveryCloseJoin(GlobalVariableGet(k+"hi"),GlobalVariableGet(k+"lo"));
   ulong order=RecoveryCloseJoin(GlobalVariableGet(k+"orderhi"),GlobalVariableGet(k+"orderlo"));
   double requested=GlobalVariableGet(k+"qty"),savedOpened=GlobalVariableGet(k+"opened");
   double savedExited=GlobalVariableGet(k+"exited");
   double savedSide=GlobalVariableGet(k+"side"),stamped=GlobalVariableGet(k+"time");
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(id==0 || step<=0 || requested<=0 || savedOpened<=0 || savedExited<0 || stamped<=0 ||
      (savedSide!=1 && savedSide!=-1))
   {runtimeCloseAttention=true;return false;}
   bool present=false;double live=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0)continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER)!=id)continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC)!=Magic)return false;
      present=true;live=PositionGetDouble(POSITION_VOLUME);break;
   }
   double opened=0,exited=0;int side=0;
   if(!RecoveryCloseLedger(id,opened,exited,side))
   {
      if(!runtimeCloseAttention)
         Print("RECOVERY ATTENTION: pending close waits for the complete opening/exit ledger");
      runtimeCloseAttention=true;return false;
   }
   double eps=step*1e-6;
   if(side!=(int)savedSide || MathAbs(opened-savedOpened)>eps || exited< savedExited-eps)
   {runtimeCloseAttention=true;return false;}
   double ledgerRemaining=opened-exited;
   if(ledgerRemaining<-eps){runtimeCloseAttention=true;return false;}
   if(present && MathAbs(live-ledgerRemaining)>eps){runtimeCloseAttention=true;return false;}
   if(!present && ledgerRemaining>eps)
   {
      // Missing position with volume left in history is partial history, not a close.
      runtimeCloseAttention=true;return false;
   }
   if(!RecoveryCloseAllOrdersSettled(id)){runtimeCloseAttention=true;return false;}
   bool needRetry=false,settled=false;
   ulong found=order;
   if(!RecoveryCloseFindRequest(k,id,found)){runtimeCloseAttention=true;return false;}
   if(found>0)
   {
      if(!HistoryOrderSelect(found))
      {
         runtimeCloseAttention=true;return false; // still working: never duplicate
      }
      if(HistoryOrderGetString(found,ORDER_SYMBOL)!=_Symbol){runtimeCloseAttention=true;return false;}
      long orderPosition=HistoryOrderGetInteger(found,ORDER_POSITION_ID);
      if(orderPosition!=(long)id && orderPosition!=0){runtimeCloseAttention=true;return false;}
      long state=HistoryOrderGetInteger(found,ORDER_STATE);
      bool terminal=state==ORDER_STATE_FILLED || state==ORDER_STATE_CANCELED ||
         state==ORDER_STATE_EXPIRED || state==ORDER_STATE_REJECTED;
      if(!terminal){runtimeCloseAttention=true;return false;}
      double filled=0;
      if(!RecoveryCloseOrderFill(found,id,filled))
      {
         if(state!=ORDER_STATE_CANCELED && state!=ORDER_STATE_EXPIRED && state!=ORDER_STATE_REJECTED)
         {runtimeCloseAttention=true;return false;}
      }
      if(filled>requested+eps){runtimeCloseAttention=true;return false;}
      if(exited-savedExited+eps<filled){runtimeCloseAttention=true;return false;}
      if(state==ORDER_STATE_FILLED)
      {
         if(MathAbs(filled-requested)>eps){runtimeCloseAttention=true;return false;}
         settled=!present && MathAbs(exited-opened)<=eps;
      }
      else if(filled>eps)
      {
         // Terminal partial: only the verified remainder may be requested again.
         if(present && MathAbs(live-(requested-filled))>eps){runtimeCloseAttention=true;return false;}
         if(!present && MathAbs(exited-opened)>eps){runtimeCloseAttention=true;return false;}
         needRetry=present;settled=true;
      }
      else
      {
         // Terminal zero fill: position must be unchanged and bounded retry is allowed.
         if(present && MathAbs(live-requested)>eps){runtimeCloseAttention=true;return false;}
         needRetry=present;settled=true;
      }
   }
   else
   {
      // No own request is discoverable: only a complete matched full exit may settle.
      settled=!present && MathAbs(exited-opened)<=eps;
   }
   if(!settled){runtimeCloseAttention=true;return false;}
   double retries=GlobalVariableCheck(k+"retries")?GlobalVariableGet(k+"retries"):0;
   if(needRetry && retries<3)
   {
      RecoveryClosePut(k+"retries",retries+1);
      RecoveryClosePut(k+"retryafter",(double)(TimeCurrent()+5));
   }
   if(!RecoveryClosePut(k+"valid",0))return false;
   RecoveryClosePut(k+"retries",needRetry?retries+1:0);
   GlobalVariablesFlush();
   runtimeClosePending=false;runtimeCloseAttention=false;
   if(needRetry)
   {
      runtimeCloseRejected=true;
      Print("RECOVERY: terminal close order settled; only the verified remainder may be requested");
   }
   return true;
}
bool RecoveryCloseBegin(string stateKey,ulong ticket)
{
   if(MQLInfoInteger(MQL_TESTER))return true;
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))return false;
   if(!RecoveryCloseReconcile(stateKey))return false;
   if(runtimeCloseRejected)return false;
   if(!PositionSelectByTicket(ticket))return false;
   if(PositionGetString(POSITION_SYMBOL)!=_Symbol ||
      (ulong)PositionGetInteger(POSITION_MAGIC)!=Magic)return false;
   ulong id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   double quantity=PositionGetDouble(POSITION_VOLUME);
   int side=PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?1:-1;
   double opened=0,exited=0;int ledgerSide=0;
   if(!RecoveryCloseLedger(id,opened,exited,ledgerSide))return false;
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(step<=0 || ledgerSide!=side || quantity<=0 ||
      MathAbs(opened-exited-quantity)>step*1e-6)return false;
   if(!RecoveryCloseAllOrdersSettled(id))return false;
   string k=stateKey+"close.";
   double retries=GlobalVariableCheck(k+"retries")?GlobalVariableGet(k+"retries"):0;
   if(retries>=3){runtimeCloseAttention=true;return false;}
   ulong token=(ulong)((long)TimeCurrent()*1000)+GetTickCount64()%1000;
   bool ok=RecoveryClosePut(k+"valid",-1);
   ok=RecoveryClosePut(k+"hi",RecoveryCloseHi(id)) && ok;
   ok=RecoveryClosePut(k+"lo",RecoveryCloseLo(id)) && ok;
   ok=RecoveryClosePut(k+"qty",quantity) && ok;
   ok=RecoveryClosePut(k+"opened",opened) && ok;
   ok=RecoveryClosePut(k+"exited",exited) && ok;
   ok=RecoveryClosePut(k+"time",(double)TimeCurrent()) && ok;
   ok=RecoveryClosePut(k+"side",(double)side) && ok;
   ok=RecoveryClosePut(k+"token",(double)token) && ok;
   ok=RecoveryClosePut(k+"attempts",retries+1) && ok;
   ok=RecoveryClosePut(k+"orderhi",0) && ok;ok=RecoveryClosePut(k+"orderlo",0) && ok;
   ok=RecoveryClosePut(k+"dealhi",0) && ok;ok=RecoveryClosePut(k+"deallo",0) && ok;
   ok=RecoveryClosePut(k+"ack",0) && ok;
   GlobalVariablesFlush(); // complete payload is durable before the active commit
   if(!ok)return false;
   if(!RecoveryClosePut(k+"valid",2))return false;
   GlobalVariablesFlush(); // active commit immediately before the single bounded send
   runtimeClosePending=true;runtimeCloseAttention=false;runtimeCloseRejected=false;
   return true;
}
void RecoveryCloseResult(string stateKey,uint ret,ulong order,ulong deal)
{
   if(MQLInfoInteger(MQL_TESTER))return;
   string k=stateKey+"close.";
   // Acknowledgement halves are flushed before the acknowledgement commit.
   if(order>0)
   {
      RecoveryClosePut(k+"orderhi",RecoveryCloseHi(order));
      RecoveryClosePut(k+"orderlo",RecoveryCloseLo(order));
      GlobalVariablesFlush();
   }
   if(deal>0)
   {
      RecoveryClosePut(k+"dealhi",RecoveryCloseHi(deal));
      RecoveryClosePut(k+"deallo",RecoveryCloseLo(deal));
      GlobalVariablesFlush();
   }
   if(order>0 || deal>0){RecoveryClosePut(k+"ack",1);GlobalVariablesFlush();}
   // Only a definite refusal with no order and no deal retires the request.
   bool refused=ret==10004 || ret==10006 || ret==10007 || (ret>=10013 && ret<=10022)
      || ret==10024 || ret==10026 || ret==10027 || ret==10029 || ret==10030
      || ret==10032 || ret==10033 || ret==10034 || ret==10035 || ret==10038 || ret==10040;
   if(refused && order==0 && deal==0)
   {
      double retries=GlobalVariableCheck(k+"retries")?GlobalVariableGet(k+"retries"):0;
      if(RecoveryClosePut(k+"retries",retries+1) &&
         RecoveryClosePut(k+"retryafter",(double)(TimeCurrent()+5)) &&
         RecoveryClosePut(k+"valid",0))
      {
         GlobalVariablesFlush();
         runtimeClosePending=false;runtimeCloseAttention=false;runtimeCloseRejected=true;
         Print("CLOSE REJECTED: definite no-fill refusal; protection retained; bounded retry allowed");
      }
      return;
   }
   RecoveryCloseReconcile(stateKey);
}
bool RecoveryCloseExecute(string stateKey,ulong ticket,uint &ret,ulong &order,ulong &deal)
{
   ret=0;order=0;deal=0;
   if(MQLInfoInteger(MQL_TESTER))return false;
   if(!RecoveryCloseBegin(stateKey,ticket))return false;
   string k=stateKey+"close.";
   if(!PositionSelectByTicket(ticket)){runtimeCloseAttention=true;return true;}
   double quantity=GlobalVariableGet(k+"qty");
   double live=PositionGetDouble(POSITION_VOLUME);
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(step<=0 || MathAbs(live-quantity)>step*1e-6){runtimeCloseAttention=true;return true;}
   long type=PositionGetInteger(POSITION_TYPE);
   MqlTradeRequest request;MqlTradeResult result;
   ZeroMemory(request);ZeroMemory(result);
   request.action=TRADE_ACTION_DEAL;
   request.position=ticket;
   request.symbol=_Symbol;
   request.volume=quantity;
   request.type=type==POSITION_TYPE_BUY?ORDER_TYPE_SELL:ORDER_TYPE_BUY;
   request.price=SymbolInfoDouble(_Symbol,type==POSITION_TYPE_BUY?SYMBOL_BID:SYMBOL_ASK);
   request.deviation=30;
   request.magic=Magic;
   request.comment=IntegerToString((long)GlobalVariableGet(k+"token"));
   long filling=SymbolInfoInteger(_Symbol,SYMBOL_FILLING_MODE);
   if((filling&SYMBOL_FILLING_FOK)!=0)request.type_filling=ORDER_FILLING_FOK;
   else if((filling&SYMBOL_FILLING_IOC)!=0)request.type_filling=ORDER_FILLING_IOC;
   else request.type_filling=ORDER_FILLING_RETURN;
   if(!OrderSend(request,result) && result.retcode==0)result.retcode=TRADE_RETCODE_CONNECTION;
   ret=result.retcode; // a refusal still carries the decisive retcode even when sent is false
   order=result.order;deal=result.deal;
   NQObserveBrokerResult(ret,result.comment); // NQ: keep broker-restriction observation at the send site
   RecoveryCloseResult(stateKey,ret,order,deal);
   return true;
}
// Verified ownership snapshot used by a durable news-close want (no transport).
bool RecoveryCloseOwnProof(ulong ticket,ulong &id,double &opened,double &quantity,int &side)
{
   id=0;opened=0;quantity=0;side=0;
   if(ticket==0 || !PositionSelectByTicket(ticket))return false;
   if(PositionGetString(POSITION_SYMBOL)!=_Symbol ||
      (ulong)PositionGetInteger(POSITION_MAGIC)!=Magic)return false;
   id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   quantity=PositionGetDouble(POSITION_VOLUME);
   side=PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?1:-1;
   double exited=0;int ledgerSide=0;
   if(!RecoveryCloseLedger(id,opened,exited,ledgerSide))return false;
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(step<=0 || ledgerSide!=side || MathAbs(opened-exited-quantity)>step*1e-6)return false;
   return true;
}
#endif
// END SELF-CONTAINED CLOSE RECOVERY
// Durable news-close desire: captured before any transport gate, kept outside the
// pre-release window until the complete exit ledger proves the position is closed.
bool NQPNewsWantLive()
{
   if(StringLen(NQPStateKey())<3)return false;
   string k=NQPStateKey()+"newswant.";
   return GlobalVariableCheck(k+"valid") && GlobalVariableGet(k+"valid")!=0;
}
bool NQPNewsWantCapture()
{
   if(MQLInfoInteger(MQL_TESTER))return false;
   string k=NQPStateKey()+"newswant.";
   if(StringLen(NQPStateKey())<3)return false;
   if(NQPNewsWantLive())return true;
   if(!News_Flatten_Before || !NewsGuardPreRelease())return false;
   ulong ticket=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong candidate=PositionGetTicket(i);
      if(candidate==0)continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol)continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=Magic)continue;
      ticket=candidate;break;
   }
   if(ticket==0)return false;
   ulong id=0;double opened=0,quantity=0;int side=0;
   if(!RecoveryCloseOwnProof(ticket,id,opened,quantity,side))return false;
   bool ok=RecoveryClosePut(k+"valid",-1);
   ok=RecoveryClosePut(k+"idhi",RecoveryCloseHi(id)) && ok;
   ok=RecoveryClosePut(k+"idlo",RecoveryCloseLo(id)) && ok;
   ok=RecoveryClosePut(k+"tickhi",RecoveryCloseHi(ticket)) && ok;
   ok=RecoveryClosePut(k+"ticklo",RecoveryCloseLo(ticket)) && ok;
   ok=RecoveryClosePut(k+"qty",quantity) && ok;
   ok=RecoveryClosePut(k+"opened",opened) && ok;
   ok=RecoveryClosePut(k+"side",(double)side) && ok;
   GlobalVariablesFlush();
   if(!ok){RecoveryClosePut(k+"valid",0);return false;}
   if(!RecoveryClosePut(k+"valid",1))return false;
   GlobalVariablesFlush();
   Print("[NQP] NEWS_FLATTEN durable want captured before transport");
   return true;
}
void NQPNewsWantClear()
{
   if(StringLen(NQPStateKey())<3)return;
   string k=NQPStateKey()+"newswant.";
   if(!GlobalVariableCheck(k+"valid"))return;
   RecoveryClosePut(k+"valid",0);
   GlobalVariablesFlush();
   Print("[NQP] NEWS_FLATTEN want cleared after complete exit ledger");
}
void NQPNewsWantDrive()
{
   if(MQLInfoInteger(MQL_TESTER))return;
   if(StringLen(NQPStateKey())<3)return;
   string k=NQPStateKey()+"newswant.";
   if(!GlobalVariableCheck(k+"valid"))return;
   double valid=GlobalVariableGet(k+"valid");
   if(valid==0)return;
   if(valid!=1){runtimeCloseAttention=true;return;}
   if(!RecoveryCloseU32(k+"idhi") || !RecoveryCloseU32(k+"idlo")){runtimeCloseAttention=true;return;}
   ulong id=RecoveryCloseJoin(GlobalVariableGet(k+"idhi"),GlobalVariableGet(k+"idlo"));
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(id==0 || step<=0){runtimeCloseAttention=true;return;}
   bool present=false;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      if(PositionGetTicket(i)==0)continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER)!=id)continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol)continue;
      present=true;break;
   }
   if(!present)
   {
      double opened=0,exited=0;int side=0;
      if(RecoveryCloseLedger(id,opened,exited,side) && MathAbs(opened-exited)<=step*1e-6)
         NQPNewsWantClear();
      return; // missing position alone never clears the want
   }
   if(!NQPRuntimeAccountContextValid() || !TerminalInfoInteger(TERMINAL_CONNECTED))return;
   if(!RecoveryCloseReconcile(NQPStateKey()) || runtimeCloseRejected)return;
   ulong ticket=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong candidate=PositionGetTicket(i);
      if(candidate==0)continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER)!=id)continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol)continue;
      ticket=candidate;break;
   }
   if(ticket==0)return;
   ulong proofId=0;double opened=0,quantity=0;int side=0;
   if(!RecoveryCloseOwnProof(ticket,proofId,opened,quantity,side) || proofId!=id)return;
   double wanted=GlobalVariableGet(k+"qty");
   if(!MathIsValidNumber(wanted) || wanted<=0 || MathAbs(quantity-wanted)>step*1e-6)
   {runtimeCloseAttention=true;return;}
   CloseOwned("NEWS_FLATTEN");
}

void NQPStateSave(int reserved=-1)
{
   if(runtimeRecoveryHold) return;
   if((MQLInfoInteger(MQL_TESTER) && !runtimeJournalTesting) || day==0) return;
   if(!runtimeJournalTesting && !NQPRuntimeAccountContextValid()) return;
   string k=NQPStateKey();
   runtimeJournalOK=true;
   NQPStatePut(k+"valid",0);
   NQPStatePut(k+"day",(double)day);
   NQPStatePut(k+"revision",NQPStateRevision);
   NQPStatePut(k+"entries",reserved>=0 ? reserved : entries);
   NQPStatePut(k+"signal",(double)lastSignal);
   NQPStatePut(k+"nqday",nqDecisionDay);
   NQPStatePut(k+"nqtimevalid",nqTimeContractKnown ? 1 : 0);
   NQPStatePut(k+"nqtimeenabled",nqTimeEnabled ? 1 : 0);
   NQPStatePut(k+"nqminutes",nqTimeMinutes);
   NQPStatePut(k+"nqdeadline",(double)nqTradeDeadlineMsc);
   NQPStatePut(k+"virtual",virtualActive ? 1 : 0);
   NQPStatePut(k+"vstart",(double)virtualStart);
   NQPStatePut(k+"vlast",(double)virtualLastBar);
   NQPStatePut(k+"vsl",virtualStop);NQPStatePut(k+"vtp",virtualTarget);
   NQPStatePut(k+"risk",initialRisk);NQPStatePut(k+"peak",barPeakR);
   NQPStatePut(k+"costlot",modelCostPerLot);
   NQPStatePut(k+"commlot",entryCommissionPerLot);
   NQPStatePut(k+"entrytime",(double)ownedEntryTime);
   ulong position=(!runtimeEntryPending && OwnPosition()) ? (ulong)PositionGetInteger(POSITION_IDENTIFIER) : 0;
   NQPStatePut(k+"poshi",(double)(position>>32));NQPStatePut(k+"poslo",(double)(position&0xffffffff));
   NQPStatePut(k+"pending",runtimeEntryPending ? 1 : 0);
   NQPStatePut(k+"intenttime",(double)runtimeIntentTime);NQPStatePut(k+"intentsl",runtimeIntentStop);NQPStatePut(k+"intenttp",runtimeIntentTarget);
   NQPStatePut(k+"intentnonce",(double)runtimeIntentNonce);
   NQPStatePut(k+"blocked",runtimeBlocked ? 1 : 0);
   NQPStatePut(k+"valid",runtimeJournalOK ? 1 : 0);GlobalVariablesFlush();
}
int NQPHistoryEntries(datetime now)
{
   if(!HistorySelect(NQPSessionTime(NQPDay(now)),now)) return -1;
   ulong seen[];int n=0;
   for(int i=0;i<HistoryDealsTotal();i++)
   {
      ulong deal=HistoryDealGetTicket(i);
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic || HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
      ulong order=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);bool found=false;
      for(int j=0;j<n;j++) if(seen[j]==order){found=true;break;}
      if(!found){ArrayResize(seen,n+1);seen[n++]=order;}
   }
   return n;
}
int NQPRecoveredFundedEntries(int saved,int actual,bool legacySynthetic)
{
   // A legacy count included its synthetic first attempt. Keep any reserved
   // funded attempt even when broker history has not recorded an execution.
   return MathMax(actual,MathMax(0,saved-(legacySynthetic ? 1 : 0)));
}
bool NQPLegacyPositionRiskVerified()
{
   if(initialRisk<=0 || ownedEntryTime!=(datetime)PositionGetInteger(POSITION_TIME)) return false;
   ulong position=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   double entry=PositionGetDouble(POSITION_PRICE_OPEN),tick=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   if(tick<=0 || !HistorySelectByPosition(position)) return false;
   for(int i=0;i<HistoryDealsTotal();i++)
   {
      ulong deal=HistoryDealGetTicket(i);
      if(HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN || HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol
         || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic) continue;
      ulong order=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
      double stop=HistoryOrderGetDouble(order,ORDER_SL);
      return stop>0 && MathAbs(MathAbs(entry-stop)-initialRisk)<tick*1e-6;
   }
   return false;
}
void NQPStateRestore(datetime now)
{
   if(MQLInfoInteger(MQL_TESTER) && !runtimeJournalTesting) return;
   nqVerifiedPositionId=0;nqVerifiedOpenTime=0;
   RecoveryCloseReconcile(NQPStateKey());
   string k=NQPStateKey();int actual=NQPHistoryEntries(now);
   nqDecisionDay=GlobalVariableCheck(k+"nqday") ? (int)GlobalVariableGet(k+"nqday") : 0;
   nqTimeContractKnown=NQRestoreTimeContract(k);
   if(OwnPosition() && !nqTimeContractKnown)
   {runtimeBlocked=true;runtimeRecoveryHold=true;Note("RECOVERY_BLOCK","Original time-close contract missing; broker protection retained");return;}
   if(actual<0){nqRecoveryEvidencePending=true;runtimeBlocked=true;runtimeRecoveryHold=true;initialRisk=0;Note("RECOVERY_BLOCK","History unavailable; broker protection retained");return;}
   bool same=GlobalVariableCheck(k+"day") && (datetime)GlobalVariableGet(k+"day")==day;
   if(same)
   {
      string fields[]={"valid","entries","signal","virtual","vstart","vlast","vsl","vtp","risk","peak","costlot","entrytime","blocked"};
      for(int i=0;i<ArraySize(fields);i++)
         if(!GlobalVariableCheck(k+fields[i]))
         {runtimeBlocked=true;runtimeRecoveryHold=true;initialRisk=0;Note("RECOVERY_BLOCK","Missing journal field; broker protection retained");return;}
   }
   if(same && GlobalVariableGet(k+"valid")!=1)
   {runtimeBlocked=true;runtimeRecoveryHold=true;initialRisk=0;entries=1;Note("RECOVERY_BLOCK","Incomplete state commit; broker protection retained");return;}
   bool legacy=same && !GlobalVariableCheck(k+"revision");
   if(same && !legacy && GlobalVariableGet(k+"revision")!=NQPStateRevision)
   {runtimeBlocked=true;runtimeRecoveryHold=true;initialRisk=0;Note("RECOVERY_BLOCK","Unsupported journal revision; broker protection retained");return;}
   if(same)
   {
      entries=(int)GlobalVariableGet(k+"entries");
      lastSignal=(datetime)GlobalVariableGet(k+"signal");
      virtualActive=GlobalVariableGet(k+"virtual")==1;
      virtualStart=(datetime)GlobalVariableGet(k+"vstart");
      virtualLastBar=(datetime)GlobalVariableGet(k+"vlast");
      virtualStop=GlobalVariableGet(k+"vsl");virtualTarget=GlobalVariableGet(k+"vtp");
      initialRisk=GlobalVariableGet(k+"risk");barPeakR=GlobalVariableGet(k+"peak");
      modelCostPerLot=GlobalVariableGet(k+"costlot");
      entryCommissionPerLot=GlobalVariableCheck(k+"commlot") ? GlobalVariableGet(k+"commlot") : CommissionRTPerLot;
      ownedEntryTime=(datetime)GlobalVariableGet(k+"entrytime");
      runtimeBlocked=GlobalVariableGet(k+"blocked")==1;
      if(legacy)
      {
         int saved=entries;
         entries=NQPRecoveredFundedEntries(saved,actual,true);
         Note("RECOVERY_MODEL_MIGRATION",StringFormat("legacyAttempts=%d fundedAttempts=%d brokerEntries=%d blocked=%d",saved,entries,actual,runtimeBlocked));
      }
   }
   else
   {
      runtimeBlocked=false;entries=actual;
      if(SyntheticFirst && actual>0) entries++;
   }
   entries=MathMax(entries,actual+(SyntheticFirst && actual>0 ? 1 : 0));
   if(!SyntheticFirst)
   {
      // Retire only the synthetic state. Existing owned SL/TP, original risk,
      // entry time, costs and blocked status remain those of the actual trade.
      virtualActive=false;virtualStart=0;virtualLastBar=0;
      virtualStop=0;virtualTarget=0;nqpVirtualExitTime=0;
   }
   // Attachment cannot replay an old signal, even when no journal exists.
   lastSignal=MathMax(lastSignal,runtimeInitialSource);
   if(same && !OwnPosition() && GlobalVariableCheck(k+"pending") && GlobalVariableGet(k+"pending")==1 && actual<entries)
   {nqRecoveryEvidencePending=true;runtimeBlocked=true;runtimeRecoveryHold=true;Note("RECOVERY_BLOCK","Unresolved pre-send entry reservation; no replacement order");}
   if(OwnPosition())
   {
      ulong position=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      if(same && !GlobalVariableCheck(k+"poshi") && !GlobalVariableCheck(k+"poslo") && NQPLegacyPositionRiskVerified())
      {NQPStateSave();Note("RECOVERY_LEGACY_VERIFIED","Entry-order stop verifies original risk; bound broker position identity");}
      bool pending=GlobalVariableCheck(k+"pending") && GlobalVariableGet(k+"pending")==1;
      if(same && pending && GlobalVariableCheck(k+"intentnonce") && NQPCommentMatches(PositionGetString(POSITION_COMMENT),(long)GlobalVariableGet(k+"intentnonce"))
         && GlobalVariableCheck(k+"intenttime") && GlobalVariableCheck(k+"intentsl") && GlobalVariableCheck(k+"intenttp")
         && NQPRecoveryIntentMatches(pending,(datetime)GlobalVariableGet(k+"intenttime"),(datetime)PositionGetInteger(POSITION_TIME),
            GlobalVariableGet(k+"intentsl"),GlobalVariableGet(k+"intenttp"),PositionGetDouble(POSITION_SL),PositionGetDouble(POSITION_TP),SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE)))
      {
         initialRisk=MathAbs(PositionGetDouble(POSITION_PRICE_OPEN)-PositionGetDouble(POSITION_SL));
         ownedEntryTime=(datetime)PositionGetInteger(POSITION_TIME);barPeakR=0;runtimeEntryPending=false;
         NQPStateSave();Note("RECOVERY_FILLED_INTENT","Broker bracket matches pre-send reservation");
      }
      bool bound=same && GlobalVariableCheck(k+"poshi") && GlobalVariableCheck(k+"poslo")
         && NQPRecoveryPositionMatches(GlobalVariableGet(k+"poshi"),GlobalVariableGet(k+"poslo"),position,
            ownedEntryTime,(datetime)PositionGetInteger(POSITION_TIME),initialRisk);
      if(!bound || !MathIsValidNumber(modelCostPerLot) || modelCostPerLot<0
         || !MathIsValidNumber(entryCommissionPerLot) || entryCommissionPerLot<0 || initialRisk<=0 || !MathIsValidNumber(initialRisk)
         || ownedEntryTime!=(datetime)PositionGetInteger(POSITION_TIME))
      {runtimeBlocked=true;runtimeRecoveryHold=true;initialRisk=0;Note("RECOVERY_BLOCK","Original-risk journal cannot identify owned position; broker protection retained");}
      else
      {nqVerifiedPositionId=position;nqVerifiedOpenTime=PositionGetInteger(POSITION_TIME);}
   }
   NQBrokerRestricted();
   NQPStateSave();
}
void NQReconcileState(datetime now)
{
   if(MQLInfoInteger(MQL_TESTER) || !runtimeHistoryReady || !NQPRuntimeAccountContextValid())return;
   if(nqRestored && !nqRecoveryEvidencePending)return;
   ulong clock=GetTickCount64();if(clock<nqRecoveryNextTick)return;
   nqRecoveryNextTick=clock+1000;
   // Retry only missing broker/history evidence; corruption/restrictions stay held.
   if(nqRecoveryEvidencePending)runtimeRecoveryHold=false;
   nqRecoveryEvidencePending=false;
   NQPStateRestore(now);nqRestored=true;
}
datetime NQPDate(int year,int month,int date)
{
   MqlDateTime p={};p.year=year;p.mon=month;p.day=date;return StructToTime(p);
}
int NQPWeekday(datetime t){MqlDateTime p;TimeToStruct(t,p);return p.day_of_week;}
datetime NQPNthSunday(int year,int month,int n)
{
   datetime first=NQPDate(year,month,1);
   return first+((7-NQPWeekday(first))%7+7*(n-1))*86400;
}
bool NQPBrokerClockValid()
{
   return NQPClockRefresh(MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer());
}
bool NQPRuntimeInit()
{
   if(MQLInfoInteger(MQL_TESTER)) return true;
   // Terminal start: account info is not synchronized yet, so ACCOUNT_MARGIN_MODE still reads 0
   // (netting) even on a hedging account. Wait for real account data before refusing to run.
   for(int wait=0; wait<240 && (!TerminalInfoInteger(TERMINAL_CONNECTED) || AccountInfoInteger(ACCOUNT_LOGIN)==0); wait++)
      Sleep(250);
   if(AccountInfoInteger(ACCOUNT_MARGIN_MODE)!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {Print("NQP EA BLOCK: hedging account required for independent USTEC sleeves");return false;}
   if(Magic==0 || Management==CostCoveredBE || Management==ATRTrail)
   {Print("NQP EA BLOCK: invalid model identity or unsupported management rule");return false;}
   if(!NQPBrokerClockValid()) Print("NQP CLOCK_WAIT: requesting history for automatic weekly-opening clock detection");
   runtimeAccountId=AccountInfoInteger(ACCOUNT_LOGIN);
   runtimeAccountMode=AccountInfoInteger(ACCOUNT_TRADE_MODE);
   runtimeAccountServer=AccountInfoString(ACCOUNT_SERVER);
   runtimeAccountKey=NQPRuntimeOwnershipKey(runtimeAccountId,runtimeAccountServer,runtimeAccountMode,_Symbol,Magic);
   FolderCreate("NQPrecisionLocks",FILE_COMMON);
   if(NQPLegacyLockHeld()){Print("NQP EA BLOCK: duplicate instance or exclusive ownership lock unavailable");return false;}
   runtimeLockFile=FileOpen("NQPrecisionLocks/"+NQPStateKey()+"lock",FILE_COMMON|FILE_BIN|FILE_READ|FILE_WRITE);
   if(runtimeLockFile==INVALID_HANDLE){Print("NQP EA BLOCK: duplicate instance or exclusive ownership lock unavailable");return false;}
   // Indicator calculations/history load asynchronously after handles are created.
   // Keep the EA attached; the entry path waits without disabling recovery/timer protection.
   NQPRuntimeHistoryReady();
   EventSetTimer(1);
   return true;
}
bool NQPRuntimeHistoryReady()
{
   if(MQLInfoInteger(MQL_TESTER)) return true;
   static string runtimeWaitReason="";
   if(!TerminalInfoInteger(TERMINAL_CONNECTED) || (runtimeHistoryReady && !SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED)))
   {
      dayWaiting=true;
      string reason=TerminalInfoInteger(TERMINAL_CONNECTED) ? "M1_SYNC_WAIT" : "CONNECTION_WAIT";
      dataWaitReason=reason;
      if(runtimeWaitReason!=reason)
      {runtimeWaitReason=reason;Print("NQP DATA_WAIT: "+reason+"; new entries paused, broker protection retained");}
      return false;
   }
   if(!NQPBrokerClockValid()) return false;
   if(runtimeHistoryReady)
   {
      if(runtimeWaitReason!="")
      {
         runtimeWaitReason="";Print("NQP DATA_READY: connection and M1 synchronization restored");
         if(dataWaitReason=="M1_SYNC_WAIT" || dataWaitReason=="CONNECTION_WAIT" || dataWaitReason=="M1_HISTORY_WAIT")
         {lastSignal=MathMax(lastSignal,iTime(_Symbol,sourceTF,1));dayWaiting=false;dataWaitReason="";}
      }
      return true;
   }
   datetime source=iTime(_Symbol,sourceTF,1);
   MqlRates warm[];
   datetime from=NQPSessionTime(NQPDay(TimeCurrent()))-NQPWarmupLeadSeconds;
   int minutes=CopyRates(_Symbol,PERIOD_M1,from,TimeCurrent(),warm);
   bool ready=source>0 && minutes>0 && SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED)
      && nqIndicatorsReady;
   double atr[],adx[];
   double sessionMean=0;
   if(ready) ready=nqIndicatorsReady;
   
   if(!ready)
   {
      static bool announced=false;
      if(!announced){Print("NQP HISTORY_WAIT: loading M1/source/daily indicators; new entries blocked, protection active");announced=true;}
      return false;
   }
   runtimeInitialSource=source;
   lastSignal=MathMax(lastSignal,source); // Do not replay a candle that closed during attachment/loading.
   runtimeHistoryReady=true;
   runtimeWaitReason="";
   Print("NQP HISTORY_READY: data loaded; waiting for a fresh completed-bar signal");
   return true;
}
bool NQPRuntimeAccountAllowed(long mode,long margin,bool enabled)
{
   // The toggle controls new entries, not initialization/recovery or account type.
   return margin==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING;
}
bool NQPRuntimeAccountContextValid()
{
   if(AccountInfoInteger(ACCOUNT_LOGIN)!=runtimeAccountId) return false;
   return AccountInfoInteger(ACCOUNT_TRADE_MODE)==runtimeAccountMode
      && AccountInfoString(ACCOUNT_SERVER)==runtimeAccountServer
      && AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING;
}
bool NQPRuntimeSelfTest()
{
   string owner=NQPRuntimeOwnershipKey(1,"server-a",ACCOUNT_TRADE_MODE_DEMO,"USTEC",Magic);
   if(owner==NQPRuntimeOwnershipKey(1,"server-b",ACCOUNT_TRADE_MODE_DEMO,"USTEC",Magic)
      || owner==NQPRuntimeOwnershipKey(1,"server-a",ACCOUNT_TRADE_MODE_REAL,"USTEC",Magic)
      || owner==NQPRuntimeOwnershipKey(2,"server-a",ACCOUNT_TRADE_MODE_DEMO,"USTEC",Magic)
      || owner==NQPRuntimeOwnershipKey(1,"server-a",ACCOUNT_TRADE_MODE_DEMO,"USTEC",Magic+1)) return false;
   if(!NQPRuntimeAccountAllowed(ACCOUNT_TRADE_MODE_REAL,ACCOUNT_MARGIN_MODE_RETAIL_HEDGING,true)
      || !NQPRuntimeAccountAllowed(ACCOUNT_TRADE_MODE_DEMO,ACCOUNT_MARGIN_MODE_RETAIL_HEDGING,false)
      || NQPRuntimeAccountAllowed(ACCOUNT_TRADE_MODE_REAL,ACCOUNT_MARGIN_MODE_RETAIL_NETTING,true)) return false;
   datetime oldDay=day,oldSignal=lastSignal,oldStart=virtualStart,oldLast=virtualLastBar,oldEntry=ownedEntryTime;
   int oldEntries=entries;bool oldVirtual=virtualActive;
   double oldStop=virtualStop,oldTarget=virtualTarget,oldRisk=initialRisk,oldPeak=barPeakR;
   bool oldHold=runtimeRecoveryHold,oldPending=runtimeEntryPending;
   runtimeJournalTesting=true;runtimeBlocked=false;
   day=D'2022.01.24';entries=2;lastSignal=day+18*3600;
   virtualActive=SyntheticFirst;virtualStart=lastSignal;virtualLastBar=lastSignal;
   virtualStop=100;virtualTarget=210;initialRisk=70;barPeakR=1.5;ownedEntryTime=0;
   string key=NQPStateKey();NQPStateSave();
   entries=0;lastSignal=0;virtualActive=false;initialRisk=0;barPeakR=0;
   NQPStateRestore(day+19*3600);
   bool ok=runtimeJournalOK && !runtimeBlocked && entries==2 && lastSignal==day+18*3600
      && virtualActive==SyntheticFirst && (!SyntheticFirst || (virtualStop==100 && virtualTarget==210)) && initialRisk==70 && barPeakR==1.5;
   GlobalVariableSet(key+"valid",0);runtimeBlocked=false;NQPStateRestore(day+19*3600);
   ok=ok && runtimeBlocked;
   GlobalVariableSet(key+"valid",1);GlobalVariableDel(key+"risk");runtimeBlocked=false;NQPStateRestore(day+19*3600);
   ok=ok && runtimeBlocked;
   GlobalVariablesDeleteAll(key);
   FolderCreate("NQPrecisionLocks",FILE_COMMON);
   string lock="NQPrecisionLocks/fixture_"+RunId+".lock";
   int first=FileOpen(lock,FILE_COMMON|FILE_BIN|FILE_READ|FILE_WRITE);
   int second=FileOpen(lock,FILE_COMMON|FILE_BIN|FILE_READ|FILE_WRITE);
   ok=ok && first!=INVALID_HANDLE && second==INVALID_HANDLE;
   if(second!=INVALID_HANDLE) FileClose(second);
   if(first!=INVALID_HANDLE) FileClose(first);
   FileDelete(lock,FILE_COMMON);
   day=oldDay;entries=oldEntries;lastSignal=oldSignal;virtualActive=oldVirtual;
   virtualStart=oldStart;virtualLastBar=oldLast;ownedEntryTime=oldEntry;
   virtualStop=oldStop;virtualTarget=oldTarget;initialRisk=oldRisk;barPeakR=oldPeak;
   runtimeBlocked=false;runtimeJournalTesting=false;runtimeRecoveryHold=oldHold;runtimeEntryPending=oldPending;
   Print(ok ? "NQP_RUNTIME_SELFTEST_PASS account guard / restart / corruption / exclusive ownership" : "NQP_RUNTIME_SELFTEST_FAILED");
   return ok;
}
// Visible-position/pending-order guard for the same account and contract. Same-direction sleeves coexist.
// This is a broker snapshot, not an atomic registry shared by other EAs/terminals.
bool NQIndexSymbol(string symbol)
{
   StringToUpper(symbol);
   string tags[]={"NASDAQ","USTEC","US100","US 100","NAS100","S&P","US500","US 500","US30","US 30","DOW","DAX","DE40","GER40"};
   for(int i=0;i<ArraySize(tags);i++)if(StringFind(symbol,tags[i])>=0)return true;
   return symbol=="NQ" || symbol=="MNQ" || symbol=="NNQ" || symbol=="ES" || symbol=="MES" || symbol=="YM" || symbol=="MYM";
}
bool NQOpposingExposure(const int side)
{
   bool index=BlockOpposingExposure && NQIndexSymbol(_Symbol);
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      if(PositionGetTicket(i)==0)continue;
      string symbol=PositionGetString(POSITION_SYMBOL);
      if(symbol!=_Symbol && !(index && NQIndexSymbol(symbol)))continue;
      if((PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY ? 1 : -1)!=side)return true;
   }
   for(int i=OrdersTotal()-1;i>=0;i--)
   {
      if(OrderGetTicket(i)==0)continue;
      string symbol=OrderGetString(ORDER_SYMBOL);
      if(symbol!=_Symbol && !(index && NQIndexSymbol(symbol)))continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool buy=type==ORDER_TYPE_BUY || type==ORDER_TYPE_BUY_LIMIT || type==ORDER_TYPE_BUY_STOP || type==ORDER_TYPE_BUY_STOP_LIMIT;
      bool sell=type==ORDER_TYPE_SELL || type==ORDER_TYPE_SELL_LIMIT || type==ORDER_TYPE_SELL_STOP || type==ORDER_TYPE_SELL_STOP_LIMIT;
      if((side>0 && sell) || (side<0 && buy))return true;
   }
   return false;
}
bool NQPRuntimeEntryAllowed(double entry,double stop,double target,double volume,int side)
{
   if(NQBrokerRestricted())return false;
   if(!EnableTrading) return false;
   if(NewsGuardEntryBlocked()) return false;
   if(MQLInfoInteger(MQL_TESTER)) return true;
   if(runtimeBlocked || !NQPRuntimeAccountContextValid() || !NQPBrokerClockValid() || !RecoveryCloseReconcile(NQPStateKey())) return false;
   if(!TerminalInfoInteger(TERMINAL_CONNECTED) || !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED) || !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)) return false;
   MqlTick q;if(!SymbolInfoTick(_Symbol,q) || TimeCurrent()-q.time>30) return false;
   double reference=side==1 ? q.bid : q.ask;
   double bound=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL)*_Point;
   if(side*(reference-stop)<bound || side*(target-reference)<bound) return false;
   double margin=0;
   if(!OrderCalcMargin(side==1 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL,_Symbol,volume,entry,margin) || margin>AccountInfoDouble(ACCOUNT_MARGIN_FREE)) return false;
   if(NQOpposingExposure(side)){Note("ENTRY_BLOCK","Opposing visible position or pending entry; independent same-direction sleeves allowed");return false;}
   // Reserve the attempt before submission: interrupted requests cannot be replayed.
   runtimeEntryPending=true;runtimeIntentTime=TimeCurrent();runtimeIntentNonce=(ulong)runtimeIntentTime*1000+GetTickCount()%1000;
   runtimeIntentStop=stop;runtimeIntentTarget=target;NQPStateSave(entries+1);
   return !runtimeBlocked && runtimeJournalOK;
}
void NQPRuntimeFilled(int side,double stop,double friction)
{
   if(MQLInfoInteger(MQL_TESTER)) return;
   if(!NQBindEntryReceipt())
   {nqRecoveryEvidencePending=true;runtimeBlocked=true;runtimeRecoveryHold=true;Note("FILL_BLOCK","Entry receipt cannot identify owned position; no guessed close or modification");return;}
   if(!OwnPosition()){runtimeBlocked=true;Note("FILL_BLOCK","Accepted request has no owned position");NQPStateSave();return;}
   double volume=PositionGetDouble(POSITION_VOLUME),price=PositionGetDouble(POSITION_PRICE_OPEN),loss=0;
   initialRisk=MathAbs(price-stop);ownedEntryTime=(datetime)PositionGetInteger(POSITION_TIME);
   long opened=PositionGetInteger(POSITION_TIME_MSC);
   if(nqTimeContractKnown && nqTimeEnabled && opened>0)nqTradeDeadlineMsc=opened+(long)nqTimeMinutes*60000;
   runtimeEntryPending=false;
   bool valid=PositionGetDouble(POSITION_SL)>0 && PositionGetDouble(POSITION_TP)>0
      && OrderCalcProfit(side==1 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL,_Symbol,volume,price,stop,loss)
      && (UseFixedSize || MathAbs(loss)+friction*volume<=RiskCash+0.01);
   if(!valid){runtimeBlocked=true;CloseOwned("FILLED_RISK_OR_PROTECTION");Note("FILL_BLOCK","Actual fill breached planned budget or protection");}
   NQPStateSave();
}
void OnTimer()
{
   if(MQLInfoInteger(MQL_TESTER)) return;
   // Objects created before the chart window is live never paint; recreate the panel once.
   static bool panelFirstPaint=false;
   if(!panelFirstPaint){panelFirstPaint=true;ObjectsDeleteAll(0,NQPPanelPrefix());}
   NewsGuardPoll();
   // Record a verified pre-release flatten desire before any transport/UI gate.
   NQPNewsWantCapture();
   if(!NQPRuntimeAccountContextValid()){NQPDraw();return;}
   RecoveryCloseReconcile(NQPStateKey());
   datetime now=TimeTradeServer();
   if(OwnPosition() && (PositionGetDouble(POSITION_SL)<=0 || PositionGetDouble(POSITION_TP)<=0))
   {runtimeBlocked=true;CloseOwned("PROTECTION_MISSING");NQPStateSave();}
   NQPRuntimeCutoffCheck(now);
   NQPNewsWantDrive();          // timer drives the durable want even when ticks are absent
   NQPRuntimeHistoryReady();
   NQReconcileState(now);
   NQPRefreshLiveVisuals(now);
   NQPDraw();
}
void NQPRuntimeCutoffCheck(datetime now)
{NQManageTimeClose(now);}
#ifdef NQP_LIFECYCLE_PROBE
bool nqvLifecycleDone=false;
bool NQPNativeLifecycleProbe()
{
   if(!MQLInfoInteger(MQL_TESTER)) return false;
   if(nqvLifecycleDone || NQPMinute(TimeCurrent())<600 || NQPMinute(TimeCurrent())>=870) return false;
   nqvLifecycleDone=true;bool ok=AccountInfoInteger(ACCOUNT_MARGIN_MODE)==ACCOUNT_MARGIN_MODE_RETAIL_HEDGING;
   MqlTick q;ok=SymbolInfoTick(_Symbol,q) && ok;
   double minlot=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   CTrade foreign;foreign.SetExpertMagicNumber(Magic+999);
   foreign.SetTypeFillingBySymbol(_Symbol);
   ok=foreign.Buy(minlot,_Symbol,0,RoundPrice(q.ask-StopPoints),RoundPrice(q.ask+TargetPoints),"NQP fixture foreign") && ok;
   ulong foreignTicket=0;double foreignStop=0,foreignTarget=0,foreignVolume=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong ticket=PositionGetTicket(i);
      if((ulong)PositionGetInteger(POSITION_MAGIC)==Magic+999)
      {foreignTicket=ticket;foreignStop=PositionGetDouble(POSITION_SL);foreignTarget=PositionGetDouble(POSITION_TP);foreignVolume=PositionGetDouble(POSITION_VOLUME);}
   }
   ok=foreignTicket>0 && !OwnPosition() && ok;
   ok=Open(1,RoundPrice(q.ask-StopPoints),RoundPrice(q.ask+TargetPoints),0) && ok;
   ok=OwnPosition() && PositionGetDouble(POSITION_SL)>0 && PositionGetDouble(POSITION_TP)>0 && ok;
   ulong ownTicket=(ulong)PositionGetInteger(POSITION_TICKET);
   day=NQPDay(TimeCurrent());lastSignal=iTime(_Symbol,sourceTF,1);
   runtimeJournalTesting=true;runtimeBlocked=false;string journal=NQPStateKey();NQPStateSave();
   initialRisk=0;ownedEntryTime=0;entries=0;
   NQPStateRestore(TimeCurrent());
   ok=!runtimeBlocked && initialRisk>0 && ownedEntryTime>0 && OwnPosition()
      && (ulong)PositionGetInteger(POSITION_TICKET)==ownTicket && ok;
   bool rejected=!trade.Buy(0,_Symbol,0,0,0,"NQP invalid-volume fixture");
   bool budgetBlocked=!Open(1,SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE),q.ask+TargetPoints,0);
   ok=rejected && budgetBlocked && OwnPosition() && ok;
   double ownedVolume=PositionGetDouble(POSITION_VOLUME);
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double partial=MathFloor(ownedVolume/2/step)*step;
   if(partial>=minlot && ownedVolume-partial>=minlot)
   {
      ok=trade.PositionClosePartial(ownTicket,partial) && OwnPosition()
         && MathAbs(PositionGetDouble(POSITION_VOLUME)-(ownedVolume-partial))<1e-8
         && PositionGetDouble(POSITION_SL)>0 && PositionGetDouble(POSITION_TP)>0 && ok;
   }
   else ok=false;
   NQPRuntimeCutoffCheck(NQPSessionTime(day)+870*60);
   ok=!OwnPosition() && PositionSelectByTicket(foreignTicket)
      && PositionGetDouble(POSITION_VOLUME)==foreignVolume
      && PositionGetDouble(POSITION_SL)==foreignStop && PositionGetDouble(POSITION_TP)==foreignTarget && ok;
   GlobalVariablesDeleteAll(journal);runtimeJournalTesting=false;
   // Only this fixture's own deliberately foreign-tagged position is cleaned up here.
   if(foreignTicket>0) ok=foreign.PositionClose(foreignTicket) && ok;
   int f=FileOpen(NQPOutputRoot+"/native_lifecycle_"+RunId+".txt",FILE_COMMON|FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(f!=INVALID_HANDLE)
   {FileWriteString(f,ok ? "PASS: native hedging ownership, staged SL/TP, original-risk restart, invalid-volume rejection, minimum-risk refusal, partial close protection, timer cutoff and foreign protection preserved." : "FAIL: native lifecycle fixture");FileClose(f);}
   Print(ok ? "NQP_NATIVE_LIFECYCLE_PASS" : "NQP_NATIVE_LIFECYCLE_FAILED");
   TesterStop();return true;
}
#endif
#endif
