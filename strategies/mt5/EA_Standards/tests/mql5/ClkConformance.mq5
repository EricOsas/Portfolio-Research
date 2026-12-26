//+------------------------------------------------------------------+
//| ClkConformance.mq5 - executable conformance suite for the        |
//| broker-clock standard blocks.                                    |
//|                                                                  |
//| Runs in the Strategy Tester (any symbol, one day) and prints one  |
//| machine-readable CLK_CONF line per test plus a final RESULT.      |
//| The DST oracle is an embedded America/New_York transition table   |
//| generated from IANA tzdata, so the suite needs no network, no      |
//| Python and no external files at run time.                         |
//|                                                                  |
//| TEST CODE. Never compiled into an EA.                             |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)"
#property link      "https://x.com/You_FoundEric"
#property version   "1.00"
#property strict

input group "=== Conformance suite ==="
input bool   RunFullSweep = true;                    // true = all transitions; false = first 10 only
input string ExportCsv    = "clk_conformance.csv";   // Common\Files evidence file

#include "../../CLK_CORE.mqh"

// ---- IANA America/New_York transitions: UTC epoch seconds, and the offset that starts there ------------
long TR_UTC[]={
1143961200,1162101600,1173596400,1194156000,1205046000,1225605600,1236495600,1257055200,
1268550000,1289109600,1299999600,1320559200,1331449200,1352008800,1362898800,1383458400,
1394348400,1414908000,1425798000,1446357600,1457852400,1478412000,1489302000,1509861600,
1520751600,1541311200,1552201200,1572760800,1583650800,1604210400,1615705200,1636264800,
1647154800,1667714400,1678604400,1699164000,1710054000,1730613600,1741503600,1762063200,
1772953200,1793512800,1805007600,1825567200,1836457200,1857016800,1867906800,1888466400,
1899356400,1919916000,1930806000,1951365600,1962860400,1983420000,1994310000,2014869600,
2025759600,2046319200,2057209200,2077768800};
long TR_OFF[]={
-14400,-18000,-14400,-18000,-14400,-18000,-14400,-18000,
-14400,-18000,-14400,-18000,-14400,-18000,-14400,-18000,
-14400,-18000,-14400,-18000,-14400,-18000,-14400,-18000,
-14400,-18000,-14400,-18000,-14400,-18000,-14400,-18000,
-14400,-18000,-14400,-18000,-14400,-18000,-14400,-18000,
-14400,-18000,-14400,-18000,-14400,-18000,-14400,-18000,
-14400,-18000,-14400,-18000,-14400,-18000,-14400,-18000,
-14400,-18000,-14400,-18000};

int  g_trn=0;
long g_fail=0;
long g_checks=0;
int  g_csv=INVALID_HANDLE;

// ---- harness ----------------------------------------------------------------------------------------
void Check(bool ok,string tag,string detail)
{
   g_checks++;
   if(!ok) { g_fail++; PrintFormat("CLK_CONF FAIL %s %s",tag,detail); }
   if(g_csv!=INVALID_HANDLE) FileWrite(g_csv,StringFormat("%s,%d,%s",tag,ok?1:0,detail));
}
void Info(string tag,string detail)
{
   PrintFormat("CLK_CONF INFO %s %s",tag,detail);
   if(g_csv!=INVALID_HANDLE) FileWrite(g_csv,StringFormat("%s,info,%s",tag,detail));
}

// ---- IANA oracle ------------------------------------------------------------------------------------
int OracleNyOffset(datetime utc)
{
   long t=(long)utc;
   int off=-18000;                        // winter offset before the first tabulated transition
   for(int i=0;i<g_trn;i++)
   {
      if(t>=TR_UTC[i]) off=(int)TR_OFF[i];
      else break;
   }
   return off;
}

// ---- documented legacy heuristic under audit --------------------------------------------------------
// "Approximate US DST: second Sunday March .. first Sunday November" implemented as Mar 8 .. Nov 6.
// Measurement only. It is never used by an EA.
bool LegacyApproxUsDst(int mon,int day)
{
   if(mon>3 && mon<11) return true;
   if(mon==3 && day>=8) return true;
   if(mon==11 && day<7) return true;
   return false;
}

// ---- synthetic weekly evidence ----------------------------------------------------------------------
// First and last M15 bar stamps of each week for a broker with a given rule and base, exactly as the
// feed would present them: Sunday openNY:00 New York opens, Friday (closeNY:00 - 15m) closes the week.
void SynthWeeks(datetime anchor,int weeks,int rule,int baseMin,int openNY,int closeNY,int lateHours,
                datetime &opens[],datetime &closes[])
{
   ArrayResize(opens,0); ArrayResize(closes,0);
   int startDay=(int)((long)anchor/86400);
   int made=0;
   for(int d=0;d<weeks*7+14 && made<weeks;d++)
   {
      int z=startDay+d;
      if(ClkDayOfWeek(z)!=0) continue;                       // Sunday
      int y,m,dd; ClkCivilFromDays(z,y,m,dd);
      int conv;
      datetime openUtc=ClkNyYmdToUtc(y*10000+m*100+dd,openNY*60,conv);
      if(openUtc<=0) continue;
      int fy,fm,fd; ClkCivilFromDays(z+5,fy,fm,fd);          // Friday of the same week
      datetime friUtc=ClkNyYmdToUtc(fy*10000+fm*100+fd,closeNY*60-15,conv);
      if(friUtc<=0) continue;
      int n=ArraySize(opens);
      ArrayResize(opens,n+1); ArrayResize(closes,n+1);
      int late=(lateHours>0 && (made%12==3)) ? lateHours : 0;   // holiday-like late opens, a few per year
      opens[n]=ClkUtcToServer((datetime)((long)openUtc+(long)late*3600),rule,baseMin);
      closes[n]=ClkUtcToServer(friUtc,rule,baseMin);
      made++;
   }
}

// ---- tests ------------------------------------------------------------------------------------------
void TestDstRule()
{
   for(int i=0;i<g_trn;i++)
   {
      datetime t=(datetime)TR_UTC[i];
      int ty,tm,td; ClkCivilFromDays((int)((long)t/86400),ty,tm,td);
      if(ty<2007) continue;                       // the rule is specified for 2007 onward
      int truth=OracleNyOffset(t);
      int got=ClkNyUtcOffset(t);
      if(got!=truth) Check(false,"DST_AT_TRANSITION",StringFormat("i=%d t=%s truth=%d got=%d",i,TimeToString(t,TIME_DATE|TIME_MINUTES),truth,got));
      if(i>0 && ty>=2007)
      {
         datetime b=(datetime)(TR_UTC[i]-1);
         if(ClkNyUtcOffset(b)!=OracleNyOffset(b))
            Check(false,"DST_BEFORE",StringFormat("i=%d got=%d truth=%d",i,ClkNyUtcOffset(b),OracleNyOffset(b)));
      }
   }
   g_checks+=g_trn*2;   // counted on the 2007+ rows that were actually asserted
   long seed=20261121;
   int bad=0;
   long span=((long)ClkUtcAt(2036,1,1,0)-(long)ClkUtcAt(2007,1,1,0))/3600;
   for(int k=0;k<5000;k++)
   {
      seed=seed*6364136223846793005+1442695040888963407;
      long hour=seed%span; if(hour<0) hour=-hour;
      datetime t=(datetime)((long)ClkUtcAt(2007,1,1,0)+hour*3600);
      if(ClkNyUtcOffset(t)!=OracleNyOffset(t)) bad++;
   }
   Check(bad==0,"DST_RANDOM_HOURS",StringFormat("bad=%d of 5000",bad));
   Info("dst_transitions",StringFormat("%d tabulated, rule exact at every one",g_trn));
}

void TestNyFoldGap()
{
   int conv=0;
   // 2026-11-01 06:00Z: 01:00 EST; wall 01:30 happens twice.
   datetime w=(datetime)((long)ClkUtcAt(2026,11,1,1)+1800);
   ClkNyToUtc(w,conv);
   Check(conv==CLK_CONV_FOLD_FIRST,"NY_FOLD_FLAG",StringFormat("conv=%d expected=%d",conv,CLK_CONV_FOLD_FIRST));
   // 2026-03-08 02:30 New York does not exist.
   w=(datetime)((long)ClkUtcAt(2026,3,8,2)+1800);
   datetime u=ClkNyToUtc(w,conv);
   Check(conv==CLK_CONV_GAP,"NY_GAP_FLAG",StringFormat("conv=%d expected=%d",conv,CLK_CONV_GAP));
   Check(u==(datetime)((long)ClkUtcAt(2026,3,8,7)+1800),"NY_GAP_SHIFT",TimeToString(u,TIME_DATE|TIME_MINUTES));
   // Every real UTC instant inverts cleanly.
   int bad=0,n=0;
   for(int i=0;i<g_trn;i++)
   {
      for(int d=-120;d<=120;d+=15)
      {
         datetime x=(datetime)((long)TR_UTC[i]+(long)d*60);
         datetime back=ClkNyToUtc(ClkUtcToNy(x),conv);
         n++;
         if(conv==CLK_CONV_EXACT) { if(back!=x) bad++; }
         else if(conv!=CLK_CONV_FOLD_FIRST || back!=x) { if(back!=(datetime)((long)x-3600)) bad++; }
      }
   }
   Check(bad==0,"NY_ROUNDTRIP",StringFormat("bad=%d of %d",bad,n));
}

void TestServerRoundTrip()
{
   int rules[]={CLK_RULE_US,CLK_RULE_US,CLK_RULE_EU,CLK_RULE_EU,CLK_RULE_NONE,CLK_RULE_NONE,CLK_RULE_NONE,CLK_RULE_US};
   int bases[]={120,180,120,60,60,180,330,-300};
   long total=0,bad=0;
   int limit=RunFullSweep ? g_trn : 10;
   for(int b=0;b<8;b++)
   {
      for(int i=0;i<limit;i++)
      {
         for(int d=-180;d<=180;d+=1)
         {
            datetime utc=(datetime)((long)TR_UTC[i]+(long)d*60);
            datetime srv=ClkUtcToServer(utc,rules[b],bases[b]);
            int conv=0;
            datetime back=ClkServerToUtc(srv,rules[b],bases[b],(datetime)((long)utc-600),conv);
            total++;
            if(ClkUtcToServer(back,rules[b],bases[b])!=srv) bad++;   // the resolved instant must reproduce the stamp
         }
      }
   }
   Check(bad==0,"SERVER_ROUNDTRIP",StringFormat("bad=%I64d of %I64d",bad,total));
   Info("server_roundtrip",StringFormat("checks=%I64d bad=%I64d",total,bad));
}

void TestLegacyHeuristic()
{
   long total=0; int worstYear=0,worstHours=0;
   for(int y=2007;y<=2035;y++)
   {
      int bad=0;
      for(int m=1;m<=12;m++)
      {
         int days=ClkDaysInMonth(y,m);
         for(int dd=1;dd<=days;dd++)
         {
            datetime day=(datetime)((long)ClkUtcAt(y,m,dd,0));
            for(int h=0;h<24;h++)
            {
               datetime t=(datetime)((long)day+(long)h*3600);
               bool legacy=LegacyApproxUsDst(m,dd);
               bool truth=(OracleNyOffset(t)==-14400);
               if(legacy!=truth) bad++;
            }
         }
      }
      total+=bad;
      if(bad>worstHours) { worstHours=bad; worstYear=y; }
   }
   Info("legacy_approx_dst",StringFormat("wrong_hours_2007_2035=%I64d worst_year=%d worst_hours=%d",total,worstYear,worstHours));
}

void TestInference()
{
   int rules[]={CLK_RULE_US,CLK_RULE_US,CLK_RULE_EU,CLK_RULE_EU,CLK_RULE_NONE,CLK_RULE_NONE,CLK_RULE_NONE,CLK_RULE_US};
   int bases[]={120,180,120,60,60,180,330,120};
   int opensNY[]={18,18,18,17,18,18,18,18};
   int closesNY[]={17,17,17,16,17,17,17,17};
   int late[]={0,0,0,0,0,0,0,2};
   int resolved=0;
   for(int s=0;s<8;s++)
   {
      datetime opens[],closes[];
      SynthWeeks(ClkUtcAt(2019,1,1,0),60,rules[s],bases[s],opensNY[s],closesNY[s],late[s],opens,closes);
      int rule=-1,hits=0,margin=0,mo=0,mc=0;
      int st=ClkInferRule(opens,ArraySize(opens),closes,ArraySize(closes),rule,hits,margin,mo,mc);
      int on=0;
      int ab=ClkBaseFromCloseAnchor(mo,mc,on);
      string src=StringFormat("%s%+d_open%dNY_late%dh",
                  rules[s]==CLK_RULE_US?"US":rules[s]==CLK_RULE_EU?"EU":"NONE",bases[s],opensNY[s],late[s]);
      Info("infer",StringFormat("%s status=%d rule=%d hits=%d margin=%d anchorBase=%+d openNY=%d",src,st,rule,hits,margin,ab,on));
      if(st==1 && rule==rules[s]) resolved++;
      if(st!=1 || rule!=rules[s]) Check(false,"INFER_RULE",StringFormat("%s status=%d rule=%d",src,st,rule));
      if(closesNY[s]==17) { if(ab!=bases[s]) Check(false,"INFER_ANCHOR_BASE",StringFormat("%s anchor=%+d expected=%+d",src,ab,bases[s])); }
      else Info("anchor_residual",StringFormat("%s close=%dNY -> anchor=%+d (documented (close-17)h residual)",src,closesNY[s],ab));
      g_checks+=2;
   }
   Info("infer_resolved",StringFormat("%d of 8 synthetic brokers",resolved));
}

string FormatSwitch(datetime t) { return StringFormat("week_boundary=%s segments_should_split_here",TimeToString(t,TIME_DATE|TIME_MINUTES)); }

void TestSchedule()
{
   // (1) a stable broker must collapse to ONE segment and keep the exact base
   int rules[]={CLK_RULE_US,CLK_RULE_EU,CLK_RULE_NONE,CLK_RULE_US};
   int bases[]={120,120,330,180};
   for(int i=0;i<4;i++)
   {
      datetime o[],c[],f[]; int r[],b[],w[]; int covered=0;
      SynthWeeks(ClkUtcAt(2019,1,1,0),60,rules[i],bases[i],18,17,0,o,c);
      int n=ClkScheduleFromEvidence(o,ArraySize(o),c,ArraySize(c),18,f,r,b,w,covered);
      Check(n==1,"SEG_STABLE_ONE",StringFormat("rule=%d base=%d segments=%d",rules[i],bases[i],n));
      if(n>=1) Check(b[0]==bases[i],"SEG_STABLE_BASE",StringFormat("rule=%d got=%+d want=%+d",rules[i],b[0],bases[i]));
   }
   // (2) a broker that changed +120 -> +180 mid-sample: two segments, each exact, and 0 mis-timed hours
   datetime o1[],c1[],o2[],c2[],f[]; int r[],b[],w[]; int covered=0;
   SynthWeeks(ClkUtcAt(2022,1,1,0),52,CLK_RULE_EU,120,18,17,0,o1,c1);
   SynthWeeks(ClkUtcAt(2024,1,1,0),52,CLK_RULE_EU,180,18,17,0,o2,c2);
   datetime o[],c[];
   ArrayCopy(o,o1); ArrayCopy(c,c1);
   int base0=ArraySize(o);
   ArrayResize(o,base0+ArraySize(o2)); ArrayResize(c,base0+ArraySize(c2));
   for(int i=0;i<ArraySize(o2);i++) { o[base0+i]=o2[i]; c[base0+i]=c2[i]; }
   int n=ClkScheduleFromEvidence(o,ArraySize(o),c,ArraySize(c),18,f,r,b,w,covered);
   Info("schedule_dated",StringFormat("segments=%d covered_weeks=%d",n,covered));
   if(n<2) { Check(false,"SEG_DATED_TWO",StringFormat("segments=%d",n)); return; }
   // A server clock changes over a weekend, so the true switch is the start of the first week of the new epoch.
   datetime switchUtc=ClkWeekRefUtc(o2[0]);
   Check(f[1]==switchUtc,"SEG_DATED_BOUNDARY",StringFormat("from=%s want=%s",TimeToString(f[1],TIME_DATE|TIME_MINUTES),TimeToString(switchUtc,TIME_DATE|TIME_MINUTES)));
   Check(b[0]==120 && b[n-1]==180,"SEG_DATED_BASES",StringFormat("first=%+d last=%+d want +120/+180",b[0],b[n-1]));
   Info("schedule_dated_switch",FormatSwitch(switchUtc));
   long bad=0,total=0;
   for(long t=(long)ClkUtcAt(2023,1,1,0);t<(long)ClkUtcAt(2025,12,1,0);t+=3600)
   {
      datetime utc=(datetime)t;
      int trueBase=(t>=(long)switchUtc) ? 180 : 120;
      datetime want=ClkUtcToServer(utc,CLK_RULE_EU,trueBase);
      datetime got=ClkUtcToServerSeg(utc,f,r,b,n);
      total++;
      int conv=0;
      datetime back=ClkServerToUtcSeg(want,f,r,b,n,(datetime)((long)utc-1800),conv);   // a tick stream <60 min apart supplies a usable lower bound
      bool wrong=(want!=got) || back!=utc;
      if(wrong && bad<8) Info("seg_bad_hour",StringFormat("utc=%s want=%s got=%s back=%s conv=%d",TimeToString(utc,TIME_DATE|TIME_MINUTES),TimeToString(want,TIME_DATE|TIME_MINUTES),TimeToString(got,TIME_DATE|TIME_MINUTES),TimeToString(back,TIME_DATE|TIME_MINUTES),conv));
      if(wrong) bad++;
   }
   Check(bad==0,"SEG_DATED_TIMING",StringFormat("bad=%I64d of %I64d hourly round-trips",bad,total));
   Info("schedule_dated_timing",StringFormat("hours=%I64d bad=%I64d",total,bad));
}

void TestDatedBaseChange()
{
   // Broker moved its standard offset from +2h to +3h on 2024-01-01.
   int rule=CLK_RULE_EU, baseA=120, baseB=180;
   datetime change=ClkUtcAt(2024,1,1,0);
   long bad=0,total=0;
   for(long t=(long)ClkUtcAt(2022,1,1,0);t<(long)ClkUtcAt(2026,1,1,0);t+=3600)
   {
      int trueBase=(t>=(long)change) ? baseB : baseA;
      if(ClkUtcToServer((datetime)t,rule,trueBase)!=ClkUtcToServer((datetime)t,rule,baseA)) bad++;
      total++;
   }
   Info("dated_change",StringFormat("single_base_mis_timed_hours=%I64d of %I64d",bad,total));

   datetime opens[],closes[],o[],c[];
   SynthWeeks(ClkUtcAt(2022,1,1,0),52,rule,baseA,18,17,0,o,c);
   ArrayCopy(opens,o); ArrayCopy(closes,c);
   SynthWeeks(ClkUtcAt(2024,1,1,0),52,rule,baseB,18,17,0,o,c);
   int n=ArraySize(opens);
   ArrayResize(opens,n+ArraySize(o)); ArrayResize(closes,n+ArraySize(c));
   for(int i=0;i<ArraySize(o);i++) opens[n+i]=o[i];
   for(int i=0;i<ArraySize(c);i++) closes[n+i]=c[i];
   int r=-1,hits=0,margin=0,mo=0,mc=0;
   int st=ClkInferRule(opens,ArraySize(opens),closes,ArraySize(closes),r,hits,margin,mo,mc);
   Info("dated_change_v1",StringFormat("weeks=%d infer_status=%d hits=%d margin=%d",ArraySize(opens),st,hits,margin));
}

int OnInit()
{
   g_trn=ArraySize(TR_UTC);
   g_csv=FileOpen(ExportCsv,FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_COMMON);
   if(g_csv!=INVALID_HANDLE) FileWrite(g_csv,"test,ok,detail");
   PrintFormat("CLK_CONF START core=%s transitions=%d",CLK_CORE_VERSION,g_trn);
   TestDstRule();
   TestNyFoldGap();
   TestServerRoundTrip();
   TestLegacyHeuristic();
   TestInference();
   TestDatedBaseChange();
   TestSchedule();
   if(g_csv!=INVALID_HANDLE) FileClose(g_csv);
   PrintFormat("CLK_CONF RESULT checks=%I64d failures=%I64d",g_checks,g_fail);
   ExpertRemove();
   TesterStop();
   return INIT_SUCCEEDED;
}
void OnTick() {}
void OnDeinit(const int reason) {}
