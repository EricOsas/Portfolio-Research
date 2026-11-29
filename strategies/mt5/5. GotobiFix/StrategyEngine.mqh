#ifndef GF_STRATEGY_ENGINE
#define GF_STRATEGY_ENGINE
// StrategyEngine.mqh - Gotobi Fix
// Author: Osamwonyi Eric (@You_FoundEric)
// Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)
//
// Pure rule core: no market, file, chart or terminal-clock access. Same inputs, same outputs, tester or live.
//   1. Standard broker-clock core (CLK-CORE, identical in every EA; never edited here)
//   2. Japanese bank-day calendar and gotobi days (2007-2099)
//   3. Tokyo schedule, signal phase and leg deadlines, all in UTC
//
// Rules (Tokyo time, JST = UTC+9 all year):
//   Gotobi day  : 5/10/15/20/25/month-end, shifted back to the last Japanese bank day
//   Leg 1 LONG  : window 03:00-09:55, close at 09:55
//   Leg 2 SHORT : window 09:55-10:30, close at 10:30
//   No stop, no target: the clock is the exit.

// ===== CLK-CORE 1.3 BEGIN ===================================================================================
// STANDARD BLOCK - paste verbatim. Do not edit per EA. Changes happen only in the standard, then re-splice every EA.
//
// Broker clock core. PURE: every function depends only on its arguments. No terminal, file, chart or market access,
// no static caches, no hidden "now". Same inputs give the same outputs in tester and live, at any call time.
//
// Model:   server = UTC + baseMin*60 + dst(rule, utc)
//   baseMin  server-minus-UTC in STANDARD (non-DST) time, minutes, multiple of 15, within [-720, +840]
//   rule     CLK_RULE_NONE (fixed offset) | CLK_RULE_US (server follows US DST) | CLK_RULE_EU (server follows EU DST)
//   DST dates: US 2nd Sun Mar 07:00 UTC -> 1st Sun Nov 06:00 UTC; EU last Sun Mar 01:00 UTC -> last Sun Oct 01:00 UTC
//   (valid 2007 onward; earlier years need historical rules and are out of scope).
//
// A broker can change its server offset or its DST behaviour during a sample. One (rule, base) cannot describe
// that history, so the core also carries a DATED SCHEDULE: an ordered list of segments, each a (rule, base) in
// force from a UTC instant. A one-segment schedule is identical to the single model, so nothing is special-cased.
//
// Internal time domain is UTC. Server time exists only at the boundary: ticks, bar and position stamps in, chart
// objects and order expirations out. Convert once at the boundary, then compare and schedule in UTC.
//
// Server wall time -> UTC is not always one-to-one. It is resolved, never halted:
//   FOLD  (clock falls back, wall time occurs twice): the caller supplies lowerBoundUtc, a known lower bound on the true
//         instant (previous resolved UTC in a tick stream, or the PC clock). The smallest candidate >= lowerBoundUtc
//         is returned. With no bound (<=0) the FIRST occurrence is returned. conv reports which rule applied.
//   GAP   (clock jumps forward, wall time never occurs): the wall time is read with the pre-transition offset, which
//         shifts it forward by the gap, the usual convention. conv = CLK_CONV_GAP. Real server stamps never fall in a gap.
#define CLK_CORE_VERSION   "1.3"
#define CLK_BASE_INVALID   (-999999)
#define CLK_MIN_WEEKS      40
#define CLK_MIN_MARGIN     3
#define CLK_MAX_WEEKS      256

enum ENUM_CLK_RULE { CLK_RULE_NONE=0, CLK_RULE_US=1, CLK_RULE_EU=2 };
enum ENUM_CLK_MODE { CLK_MODE_AUTO=0, CLK_MODE_MANUAL=1 };
enum ENUM_CLK_CONV { CLK_CONV_EXACT=0, CLK_CONV_FOLD_BOUND=1, CLK_CONV_FOLD_FIRST=2, CLK_CONV_GAP=3 };
enum ENUM_CLK_ANCHOR { CLK_ANCHOR_OFF=0, CLK_ANCHOR_AUTO=1, CLK_ANCHOR_OPEN17=2, CLK_ANCHOR_OPEN18=3 };

// ---- civil date arithmetic (proleptic Gregorian, integers only; days since 1970-01-01; years >= 1970) -------------------
int ClkDaysFromCivil(int y,int m,int d)
{
   if(m<=2) y--;
   int era=y/400;
   int yoe=y-era*400;
   int doy=(153*(m>2?m-3:m+9)+2)/5+d-1;
   int doe=yoe*365+yoe/4-yoe/100+doy;
   return era*146097+doe-719468;
}
void ClkCivilFromDays(int z,int &y,int &m,int &d)
{
   z+=719468;
   int era=z/146097;
   int doe=z-era*146097;
   int yoe=(doe-doe/1460+doe/36524-doe/146096)/365;
   y=yoe+era*400;
   int doy=doe-(365*yoe+yoe/4-yoe/100);
   int mp=(5*doy+2)/153;
   d=doy-(153*mp+2)/5+1;
   m=mp<10?mp+3:mp-9;
   if(m<=2) y++;
}
int ClkDayOfWeek(int days) { return ((days%7)+7+4)%7; }          // 0=Sunday ... 6=Saturday
int ClkDow(int y,int m,int d) { return ClkDayOfWeek(ClkDaysFromCivil(y,m,d)); }
int ClkDaysInMonth(int y,int m)
{
   int ny=(m==12)?y+1:y, nm=(m==12)?1:m+1;
   return ClkDaysFromCivil(ny,nm,1)-ClkDaysFromCivil(y,m,1);
}
int ClkNthWeekday(int y,int m,int nth,int dow)                   // day of month of the nth given weekday (nth 1..5)
{
   int first=ClkDow(y,m,1);
   return 1+(dow-first+7)%7+7*(nth-1);
}
datetime ClkUtcAt(int y,int m,int d,int hour) { return (datetime)((long)ClkDaysFromCivil(y,m,d)*86400+hour*3600); }

// ---- DST rules -------------------------------------------------------------------------------------------------------
int ClkNyUtcOffset(datetime utc)                                  // America/New_York: -4h in US DST, else -5h
{
   int y,m,d; ClkCivilFromDays((int)(utc/86400),y,m,d);
   datetime start=ClkUtcAt(y,3,ClkNthWeekday(y,3,2,0),7);
   datetime end  =ClkUtcAt(y,11,ClkNthWeekday(y,11,1,0),6);
   return (utc>=start && utc<end) ? -4*3600 : -5*3600;
}
int ClkEuUtcOffset(datetime utc)                                  // EU summer-time delta: 3600 in EU DST, else 0
{
   int y,m,d; ClkCivilFromDays((int)(utc/86400),y,m,d);
   int ms=ClkNthWeekday(y,3,5,0);  if(ms>ClkDaysInMonth(y,3))  ms-=7;
   int os=ClkNthWeekday(y,10,5,0); if(os>ClkDaysInMonth(y,10)) os-=7;
   return (utc>=ClkUtcAt(y,3,ms,1) && utc<ClkUtcAt(y,10,os,1)) ? 3600 : 0;
}
int ClkDstDelta(datetime utc,int rule)                            // seconds the server clock is ahead of its standard time
{
   if(rule==CLK_RULE_US) return ClkNyUtcOffset(utc)==-4*3600 ? 3600 : 0;
   if(rule==CLK_RULE_EU) return ClkEuUtcOffset(utc);
   return 0;
}
bool ClkNearTransition(datetime utc,int rule,int hours)           // a DST change of this rule lies within +-hours of utc
{
   return ClkDstDelta(utc-hours*3600,rule)!=ClkDstDelta(utc+hours*3600,rule);
}

// ---- broker server clock <-> UTC ----------------------------------------------------------------------------------
datetime ClkUtcToServer(datetime utc,int rule,int baseMin) { return utc+baseMin*60+ClkDstDelta(utc,rule); }   // always unique
datetime ClkServerToUtc(datetime server,int rule,int baseMin,datetime lowerBoundUtc,int &conv)
{
   conv=CLK_CONV_EXACT;
   datetime a=server-baseMin*60;                                   // read as standard time (later instant in a fold)
   if(rule==CLK_RULE_NONE) return a;
   datetime b=a-3600;                                              // read as DST (earlier instant in a fold)
   bool va=(ClkUtcToServer(a,rule,baseMin)==server);
   bool vb=(ClkUtcToServer(b,rule,baseMin)==server);
   if(va && !vb) return a;
   if(vb && !va) return b;
   if(va && vb)                                                     // fold
   {
      if(lowerBoundUtc<=0) { conv=CLK_CONV_FOLD_FIRST; return b; }
      conv=CLK_CONV_FOLD_BOUND;
      return (b>=lowerBoundUtc) ? b : a;
   }
   conv=CLK_CONV_GAP;                                              // gap
   return a;
}

// ---- America/New_York wall time <-> UTC (for strategies defined in New York time) -------------------------------------
datetime ClkUtcToNy(datetime utc) { return utc+ClkNyUtcOffset(utc); }
// nyWall = New York wall clock encoded as a datetime (as if UTC). Fold -> first occurrence. Gap -> shifted forward.
datetime ClkNyToUtc(datetime nyWall,int &conv)
{
   conv=CLK_CONV_EXACT;
   datetime d=nyWall+4*3600, s=nyWall+5*3600;                      // EDT reading is the earlier instant
   bool vd=(ClkNyUtcOffset(d)==-4*3600), vs=(ClkNyUtcOffset(s)==-5*3600);
   if(vd && !vs) return d;
   if(vs && !vd) return s;
   if(vd && vs) { conv=CLK_CONV_FOLD_FIRST; return d; }
   conv=CLK_CONV_GAP;
   return s;
}

int ClkNyYmd(datetime utc)                                         // New York calendar date of a UTC instant, YYYYMMDD
{
   int y,m,d; ClkCivilFromDays((int)(ClkUtcToNy(utc)/86400),y,m,d);
   return y*10000+m*100+d;
}
int ClkNyMinute(datetime utc) { return (int)((ClkUtcToNy(utc)%86400)/60); }          // New York minute-of-day 0..1439
// UTC instant of "minuteOfDay on New York date ymd" (e.g. 09:30 -> 570). Fold -> first occurrence, gap -> shifted forward.
datetime ClkNyYmdToUtc(int ymd,int minuteOfDay,int &conv)
{
   return ClkNyToUtc((datetime)((long)ClkDaysFromCivil(ymd/10000,(ymd/100)%100,ymd%100)*86400+minuteOfDay*60),conv);
}

// ---- weekly open/close evidence: infer a broker's DST rule (and, under one stated assumption, its base) ----------------
// The FX week opens and closes at fixed New York times, so the SERVER stamps of the first and last M15 bar of each week
// reveal how the server clock moves against New York. With r_w = Sunday 17:00 NY (opens) or Friday 16:45 NY (start of the
// last M15 bar before the 17:00 NY close), in UTC, and a hypothesised rule R:
//      dev_w(R) = stamp_w - r_w - dst(R, r_w)
// is constant across weeks iff R is the true rule. The constant is base plus the feed's convention; late holiday opens
// only add sporadic positive noise; a wrong rule leaves +-1h steps. Opens and closes are scored together (twice the
// evidence in the same history). The RULE is therefore provable from history alone.
// The absolute BASE is not: a feed shifted by one hour looks identical to a server shifted by one hour. Sources of the
// base, strongest first: live observation (TimeTradeServer-TimeGMT), a registry or learned profile, then - tester only -
// the CLOSE ANCHOR below, which rests on ONE stated assumption: the weekly close is Friday 17:00 NY (last M15 bar 16:45 NY).
// Use symbols that follow the global FX week (FX pairs, metals, US-hours indices); others fail the quality gates.
datetime ClkWeekRefUtc(datetime stamp)                            // Sunday 17:00 New York, UTC
{
   int z=(int)(stamp/86400), dw=ClkDayOfWeek(z);
   int sun=(dw>=4)?z+(7-dw):z-dw;
   datetime approx=(datetime)((long)sun*86400+22*3600);
   return (datetime)((long)sun*86400+17*3600-ClkNyUtcOffset(approx));
}
datetime ClkWeekCloseRefUtc(datetime stamp)                       // Friday 16:45 New York, UTC (start of the last M15 bar of the week)
{
   int z=(int)(stamp/86400), dw=ClkDayOfWeek(z);
   int fri=(dw==6)?z-1:z;
   datetime approx=(datetime)((long)fri*86400+21*3600);
   return (datetime)((long)fri*86400+16*3600+45*60-ClkNyUtcOffset(approx));
}
// First/last-bar-of-week stamps from ascending M15 bar stamps: a >=40h hole, last bar before on Fri/Sat, first after on Sun/Mon.
int ClkWeekOpens(datetime &bars[],int n,datetime &opens[])
{
   int c=0;
   for(int i=1;i<n;i++)
   {
      if(bars[i]-bars[i-1]<40*3600) continue;
      int dp=ClkDayOfWeek((int)(bars[i-1]/86400)), dn=ClkDayOfWeek((int)(bars[i]/86400));
      if((dp!=5 && dp!=6) || (dn!=0 && dn!=1)) continue;
      ArrayResize(opens,c+1); opens[c++]=bars[i];
   }
   return c;
}
int ClkWeekCloses(datetime &bars[],int n,datetime &closes[])
{
   int c=0;
   for(int i=1;i<n;i++)
   {
      if(bars[i]-bars[i-1]<40*3600) continue;
      int dp=ClkDayOfWeek((int)(bars[i-1]/86400)), dn=ClkDayOfWeek((int)(bars[i]/86400));
      if((dp!=5 && dp!=6) || (dn!=0 && dn!=1)) continue;
      ArrayResize(closes,c+1); closes[c++]=bars[i-1];
   }
   return c;
}
// How many weeks of one series sit on a single constant under rule r (tolerance 15 min); mode = that constant (seconds).
int ClkSeriesHits(datetime &st[],int n,int rule,bool isClose,long &mode)
{
   mode=0;
   if(n<=0) return 0;
   if(n>CLK_MAX_WEEKS) n=CLK_MAX_WEEKS;
   long dev[CLK_MAX_WEEKS];
   for(int w=0;w<n;w++)
   {
      datetime ref=isClose ? ClkWeekCloseRefUtc(st[w]) : ClkWeekRefUtc(st[w]);
      dev[w]=(long)st[w]-(long)ref-ClkDstDelta(ref,rule);
   }
   int h=0;
   for(int w=0;w<n;w++)
   {
      int c=0;
      for(int j=0;j<n;j++) if(MathAbs(dev[j]-dev[w])<=900) c++;
      if(c>h) { h=c; mode=dev[w]; }
   }
   return h;
}
// status: 1 resolved | 0 ambiguous | -1 insufficient history (<40 weekly opens). Resolved needs >=85% of all open+close
// observations on one constant per series, and the winner beating the runner-up by >=3 observations.
// nClose may be 0 (opens only). modeOpen/modeClose are the winning rule's constants in seconds.
int ClkInferRule(datetime &opens[],int nOpen,datetime &closes[],int nClose,int &rule,int &hits,int &margin,int &modeOpen,int &modeClose)
{
   rule=-1; hits=0; margin=0; modeOpen=0; modeClose=0;
   if(nOpen<CLK_MIN_WEEKS) return -1;
   if(nOpen>CLK_MAX_WEEKS) nOpen=CLK_MAX_WEEKS;
   if(nClose>CLK_MAX_WEEKS) nClose=CLK_MAX_WEEKS;
   int bestH=-1, secondH=-1, bestR=0; long bestMO=0, bestMC=0;
   for(int r=0;r<3;r++)
   {
      long mo=0, mc=0;
      int h=ClkSeriesHits(opens,nOpen,r,false,mo)+ClkSeriesHits(closes,nClose,r,true,mc);
      if(h>bestH) { secondH=bestH; bestH=h; bestR=r; bestMO=mo; bestMC=mc; }
      else if(h>secondH) secondH=h;
   }
   int total=nOpen+nClose;
   rule=bestR; hits=bestH; margin=bestH-(secondH<0?0:secondH); modeOpen=(int)bestMO; modeClose=(int)bestMC;
   return (bestH*100>=total*85 && margin>=CLK_MIN_MARGIN) ? 1 : 0;
}
// Base (minutes) implied by a live server-minus-UTC observation (seconds, rounded to 15 min) under a rule.
int ClkBaseFromLive(int observedSec,int rule,datetime utcNow)
{
   int adj=observedSec-ClkDstDelta(utcNow,rule);
   if(adj%900!=0) return CLK_BASE_INVALID;
   int m=adj/60;
   return (m<-720 || m>840) ? CLK_BASE_INVALID : m;
}
// Base from a weekly-open constant ONLY under an assumed feed open hour (17 or 18 NY). An assumption, not a proof.
int ClkBaseFromAnchor(int modeSec,int openNYHour)
{
   int adj=modeSec-(openNYHour-17)*3600;
   int r=(adj>=0) ? ((adj+450)/900)*900 : ((adj-450)/900)*900;
   if(MathAbs(adj-r)>300) return CLK_BASE_INVALID;
   int m=r/60;
   return (m<-720 || m>840) ? CLK_BASE_INVALID : m;
}
// CLOSE ANCHOR (tester): base from the weekly-close constant. Two feed shapes are accepted, each ONLY when the OPEN
// constant independently agrees under a whole-hour NY open (that agreement is the consistency check) and the base is on
// the 15-minute grid:
//   close 17:00 NY with open 17:00 or 18:00 NY  - the FX/US week shape (accepted shapes open=close and open=close+1h);
//   close 16:00 NY with open 18:00 NY           - the 24/5 CFD index shape (last M15 bar 15:45, open Sunday 18:00).
// closeNY returns 17 or 16, openNY returns 17 or 18. Only the close hour is assumed: a feed whose close is at c NY is
// read as a server shifted by (c-closeNY)h. A labelled assumption; a source pin or a learned live profile outranks it.
int ClkBaseFromCloseAnchor(int modeOpenSec,int modeCloseSec,int &openNY,int &closeNY)
{
   openNY=0; closeNY=0;
   int bc=ClkBaseFromAnchor(modeCloseSec,17);
   if(bc!=CLK_BASE_INVALID)
   {
      if(bc==ClkBaseFromAnchor(modeOpenSec,17)) { openNY=17; closeNY=17; return bc; }
      if(bc==ClkBaseFromAnchor(modeOpenSec,18)) { openNY=18; closeNY=17; return bc; }
   }
   // 24/5 CFD shape: weekly close Friday 16:00 NY (last M15 bar 15:45), weekly open Sunday 18:00 NY.
   bc=ClkBaseFromAnchor(modeCloseSec,16);
   if(bc!=CLK_BASE_INVALID && bc==ClkBaseFromAnchor(modeOpenSec,18)) { openNY=18; closeNY=16; return bc; }
   return CLK_BASE_INVALID;
}
// Three-argument form for callers that only need the open hour (schedule fitting, legacy call sites).
int ClkBaseFromCloseAnchor(int modeOpenSec,int modeCloseSec,int &openNY)
{ int closeNY=0; return ClkBaseFromCloseAnchor(modeOpenSec,modeCloseSec,openNY,closeNY); }

// OPEN ANCHOR (tester): base from the weekly-open constant under an assumed feed open hour. Same class of assumption,
// independent of the close. Used when the close geometry does not validate, so a feed whose close is not 17:00 NY
// resolves with a labelled assumption instead of refusing to run.
int ClkBaseFromOpenAnchor(int modeOpenSec,int openNYHour) { return ClkBaseFromAnchor(modeOpenSec,openNYHour); }

// ---- dated schedule: (fromUtc, rule, baseMin) segments --------------------------------------------------------------
// A one-segment schedule reproduces the single model exactly. Segments are ordered by fromUtc and cover all instants:
// the first segment applies to everything before fromUtc[1].
#define CLK_SEG_MAX        64
#define CLK_SEG_MIN_WEEKS  8
int ClkSegIndex(datetime utc,datetime &from[],int n)
{
   if(n<=0) return -1;
   int i=n-1;
   while(i>0 && utc<from[i]) i--;
   return i;
}
datetime ClkUtcToServerSeg(datetime utc,datetime &from[],int &rule[],int &baseMin[],int n)
{
   int i=ClkSegIndex(utc,from,n);
   if(i<0) return 0;
   return ClkUtcToServer(utc,rule[i],baseMin[i]);
}
// Server stamp -> UTC against a schedule. The reading must be self-consistent: the instant it produces has to fall in
// the same segment that produced it, otherwise the next older segment is tried. Deterministic, no state.
datetime ClkServerToUtcSeg(datetime server,datetime &from[],int &rule[],int &baseMin[],int n,datetime lowerBoundUtc,int &conv)
{
   conv=CLK_CONV_EXACT;
   if(n<=0) return 0;
   for(int i=n-1;i>=0;i--)
   {
      int c;
      datetime u=ClkServerToUtc(server,rule[i],baseMin[i],lowerBoundUtc,c);
      if(ClkSegIndex(u,from,n)!=i) continue;
      if(ClkUtcToServerSeg(u,from,rule,baseMin,n)!=server) continue;
      conv=c;
      return u;
   }
   return 0;
}
// Per-range fit: does ONE (rule, base) describe this slice of weeks, proven by ClkInferRule?
// The base comes from the close anchor when that anchor validates, otherwise from the labelled open-hour assumption.
bool ClkFitRange(datetime &opens[],int oStart,int count,datetime &closes[],int openNYHour,
                 int &rule,int &baseMin,int &hits)
{
   if(count<CLK_SEG_MIN_WEEKS) return false;
   datetime o[CLK_MAX_WEEKS]; datetime c[CLK_MAX_WEEKS];
   int nc=(count<=CLK_MAX_WEEKS)?count:CLK_MAX_WEEKS;
   for(int i=0;i<nc;i++) { o[i]=opens[oStart+i]; c[i]=closes[oStart+i]; }
   int margin=0, mo=0, mc=0;
   if(ClkInferRule(o,nc,c,nc,rule,hits,margin,mo,mc)!=1) return false;
   int on=0;
   int b=ClkBaseFromCloseAnchor(mo,mc,on);
   if(b==CLK_BASE_INVALID) b=ClkBaseFromAnchor(mo,openNYHour);
   if(b==CLK_BASE_INVALID) return false;
   baseMin=b;
   return true;
}
// Recursive dated schedule. A range that one (rule, base) explains becomes one segment; otherwise the split that lets
// both halves be proven independently wins. Depth is bounded, so a pathological history returns 0 segments instead of
// inventing many.
int ClkSchedRange(datetime &opens[],int oStart,int count,datetime &closes[],int openNYHour,int depth,
                  datetime &from[],int &rule[],int &baseMin[],int &segWeeks[],int &covered)
{
   int r=0,h=0,b=0;
   if(ClkFitRange(opens,oStart,count,closes,openNYHour,r,b,h))
   {
      int n=ArraySize(from);
      ArrayResize(from,n+1); ArrayResize(rule,n+1); ArrayResize(baseMin,n+1); ArrayResize(segWeeks,n+1);
      from[n]=(n==0) ? 0 : ClkWeekRefUtc(opens[oStart]);
      rule[n]=r; baseMin[n]=b; segWeeks[n]=count;
      covered+=count;
      return n+1;
   }
   if(depth<=0 || count<2*CLK_SEG_MIN_WEEKS) return 0;
   int bestK=0,bestScore=-1;
   for(int k=CLK_SEG_MIN_WEEKS;k<=count-CLK_SEG_MIN_WEEKS;k++)
   {
      int r1=0,h1=0,b1=0,r2=0,h2=0,b2=0;
      if(!ClkFitRange(opens,oStart,k,closes,openNYHour,r1,b1,h1)) continue;
      if(!ClkFitRange(opens,oStart+k,count-k,closes,openNYHour,r2,b2,h2)) continue;
      if(b1==b2 && r1==r2) continue;                        // same clock on both sides: not a change point
      int score=h1+h2-(count-(h1+h2))*4;                    // prefer splits where both halves fit well
      if(score>bestScore) { bestScore=score; bestK=k; }
   }
   if(bestK==0) return 0;
   int a=ClkSchedRange(opens,oStart,bestK,closes,openNYHour,depth-1,from,rule,baseMin,segWeeks,covered);
   if(a<=0) return 0;
   int c2=ClkSchedRange(opens,oStart+bestK,count-bestK,closes,openNYHour,depth-1,from,rule,baseMin,segWeeks,covered);
   if(c2<=a) return 0;
   return c2;
}
// Build a dated schedule from weekly open/close evidence. openNYHour is the assumed feed open hour (17 or 18).
// The RULE and every CHANGE are proven by the same weekly-constant test the single model uses; only the absolute base
// rests on the labelled feed-geometry assumption. covered reports how many weeks the schedule actually explains.
int ClkScheduleFromEvidence(datetime &opens[],int nOpen,datetime &closes[],int nClose,int openNYHour,
                            datetime &from[],int &rule[],int &baseMin[],int &segWeeks[],int &covered)
{
   covered=0;
   ArrayResize(from,0); ArrayResize(rule,0); ArrayResize(baseMin,0); ArrayResize(segWeeks,0);
   if(nOpen<CLK_SEG_MIN_WEEKS) return 0;
   if(nClose<nOpen) nOpen=nClose;                      // opens and closes are produced in parallel
   if(nOpen>CLK_MAX_WEEKS) nOpen=CLK_MAX_WEEKS;
   int n=ClkSchedRange(opens,0,nOpen,closes,openNYHour,3,from,rule,baseMin,segWeeks,covered);
   if(n<=0) return 0;
   if(n>CLK_SEG_MAX) return 0;
   from[0]=0;                                          // the first segment covers the whole earlier history
   return n;
}
// ===== CLK-CORE 1.3 END =====================================================================================
// ===== Part 1: calendar ====================================================================================
// Supported years 2007-2099. Outside that range GfCalendarSupported() is false and the caller disables new signals.
// Equinox days use the standard 1980-2099 approximation; GfExtraHol[] carries official additions/corrections.
#define GF_CAL_FIRST_YEAR 2007
#define GF_CAL_LAST_YEAR  2099
#define GF_EXTRA_MAX      64

int GfExtraHol[GF_EXTRA_MAX];   // official additions as YYYYMMDD; counted by GfExtraCount
int GfExtraCount=0;

bool GfCalendarSupported(int year) { return year>=GF_CAL_FIRST_YEAR && year<=GF_CAL_LAST_YEAR; }

// ---- civil date arithmetic (proleptic Gregorian; days since 1970-01-01) ----------------------------
int GfVernalEquinoxDay(int y) { return (int)(20.8431+0.242194*(y-1980))-(y-1980)/4; }
int GfAutumnalEquinoxDay(int y) { return (int)(23.2488+0.242194*(y-1980))-(y-1980)/4; }

// ---- national holidays (before substitute / citizens' / bank-holiday layers) ------------------------
bool GfRawHoliday(int y,int m,int d)
{
   if(!GfCalendarSupported(y)) return false;
   int ymd=y*10000+m*100+d;
   if(ymd==20190430 || ymd==20190501 || ymd==20191022) return true;      // 2019 accession/enthronement specials
   if(m==1)  return d==1 || d==ClkNthWeekday(y,1,2,1);                     // New Year; Coming of Age (2nd Mon)
   if(m==2)  return d==11 || (y>=2020 && d==23);                          // Foundation Day; Emperor's Birthday (2020+)
   if(m==3)  return d==GfVernalEquinoxDay(y);
   if(m==4)  return d==29;                                                // Showa Day
   if(m==5)  return d==3 || d==4 || d==5;                                 // Constitution, Greenery (2007+), Children's
   if(m==7)
   {
      if(y==2020) return d==23 || d==24;                                  // Olympic reshuffle: Marine Day, Sports Day
      if(y==2021) return d==22 || d==23;
      return d==ClkNthWeekday(y,7,3,1);                                    // Marine Day (3rd Mon)
   }
   if(m==8)
   {
      if(y==2020) return d==10;                                           // Mountain Day moved
      if(y==2021) return d==8;                                            // Sunday -> substitute Mon 9 Aug (layer below)
      return y>=2016 && d==11;                                            // Mountain Day (2016+)
   }
   if(m==9)  return d==ClkNthWeekday(y,9,3,1) || d==GfAutumnalEquinoxDay(y);
   if(m==10) return (y==2020 || y==2021) ? false : d==ClkNthWeekday(y,10,2,1);   // Sports Day (2nd Mon)
   if(m==11) return d==3 || d==23;
   if(m==12) return y<=2018 && d==23;                                     // Emperor's Birthday until 2018
   return false;
}
bool GfRawHolidayDays(int days)
{
   int y,m,d; ClkCivilFromDays(days,y,m,d);
   return GfRawHoliday(y,m,d);
}
bool GfIsExtraHoliday(int ymd)
{
   for(int i=0;i<GfExtraCount && i<GF_EXTRA_MAX;i++) if(GfExtraHol[i]==ymd) return true;
   return false;
}
// Bank-closed weekday or weekend date. Layers: national holiday, substitute holiday (a Sunday holiday
// pushes to the next non-holiday day), citizens' holiday (a day between two holidays), Banking Act
// closures (31 Dec, 1-3 Jan) and official additions.
bool GfIsHoliday(int y,int m,int d)
{
   if(GfRawHoliday(y,m,d)) return true;
   if((m==12 && d==31) || (m==1 && (d==2 || d==3))) return true;
   if(GfIsExtraHoliday(y*10000+m*100+d)) return true;
   int z=ClkDaysFromCivil(y,m,d);
   for(int k=1;k<=7;k++)                                                  // substitute holiday
   {
      if(!GfRawHolidayDays(z-k)) break;
      if(ClkDayOfWeek(z-k)==0) return true;
   }
   if(ClkDayOfWeek(z)!=0 && GfRawHolidayDays(z-1) && GfRawHolidayDays(z+1)) return true;   // citizens' holiday
   return false;
}
bool GfIsBankDay(int y,int m,int d)
{
   int dow=ClkDow(y,m,d);
   if(dow==0 || dow==6) return false;
   return !GfIsHoliday(y,m,d);
}
// Walk a nominal settlement date back to the last bank day on or before it.
int GfShiftBackDays(int y,int m,int d)
{
   int z=ClkDaysFromCivil(y,m,d);
   for(int i=0;i<15;i++)
   {
      int yy,mm,dd; ClkCivilFromDays(z,yy,mm,dd);
      if(GfIsBankDay(yy,mm,dd)) return z;
      z--;
   }
   return z;
}
// Gotobi day: 5, 10, 15, 20, 25 or the last day of a month, shifted back to a bank day. A shift can cross
// a month boundary (5 May 2027 -> 30 Apr), so the current and next month are both examined.
bool GfIsGotobi(int y,int m,int d)
{
   if(!GfCalendarSupported(y) || !GfIsBankDay(y,m,d)) return false;
   int z=ClkDaysFromCivil(y,m,d);
   for(int k=0;k<2;k++)
   {
      int yy=(m+k>12)?y+1:y, mm=(m+k>12)?1:m+k;
      int nominal[6];
      nominal[0]=5; nominal[1]=10; nominal[2]=15; nominal[3]=20; nominal[4]=25; nominal[5]=ClkDaysInMonth(yy,mm);
      for(int i=0;i<6;i++) if(GfShiftBackDays(yy,mm,nominal[i])==z) return true;
   }
   return false;
}
// Next gotobi date on or after the given date; false when none is found within 45 days or the year is unsupported.
bool GfNextGotobi(int y,int m,int d,int &ny,int &nm,int &nd)
{
   int z=ClkDaysFromCivil(y,m,d);
   for(int i=0;i<45;i++)
   {
      ClkCivilFromDays(z+i,ny,nm,nd);
      if(GfIsGotobi(ny,nm,nd)) return true;
   }
   return false;
}

// ===== 3. Tokyo schedule (UTC domain) ===========================================================================
#define GF_JST_SEC    32400    // UTC+9
#define GF_LONG_MIN   180      // 03:00 Tokyo
#define GF_FIX_MIN    595      // 09:55 Tokyo
#define GF_FLAT_MIN   630      // 10:30 Tokyo
enum GF_PHASE { GF_PHASE_UNKNOWN=-1, GF_PHASE_IDLE=0, GF_PHASE_LONG=1, GF_PHASE_SHORT=2 };
int GfTokyoYmd(datetime utc)
{
   int y,m,d; ClkCivilFromDays((int)((utc+GF_JST_SEC)/86400),y,m,d);
   return y*10000+m*100+d;
}
int GfTokyoMinute(datetime utc) { return (int)(((utc+GF_JST_SEC)%86400)/60); }
datetime GfTokyoToUtc(int ymd,int minute)
{
   return (datetime)((long)ClkDaysFromCivil(ymd/10000,(ymd/100)%100,ymd%100)*86400+minute*60-GF_JST_SEC);
}
bool GfIsGotobiUtc(datetime utc)
{
   int ymd=GfTokyoYmd(utc);
   return GfIsGotobi(ymd/10000,(ymd/100)%100,ymd%100);
}
// Which leg window (if any) the UTC instant is in. UNKNOWN when the calendar year is unsupported.
int GfSignalPhase(datetime utc,int &tokyoYmd)
{
   tokyoYmd=GfTokyoYmd(utc);
   int y=tokyoYmd/10000,m=(tokyoYmd/100)%100,d=tokyoYmd%100;
   if(!GfCalendarSupported(y)) return GF_PHASE_UNKNOWN;
   if(!GfIsGotobi(y,m,d)) return GF_PHASE_IDLE;
   int mn=GfTokyoMinute(utc);
   if(mn>=GF_LONG_MIN && mn<GF_FIX_MIN) return GF_PHASE_LONG;
   if(mn>=GF_FIX_MIN  && mn<GF_FLAT_MIN) return GF_PHASE_SHORT;
   return GF_PHASE_IDLE;
}
// Exit instant of a leg: the opening Tokyo date owns it (09:55 for the long, 10:30 for the short).
datetime GfLegDeadlineUtc(datetime openUtc,bool isLong)
{
   return GfTokyoToUtc(GfTokyoYmd(openUtc),isLong?GF_FIX_MIN:GF_FLAT_MIN);
}
#endif
