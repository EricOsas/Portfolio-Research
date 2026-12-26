// CLK-ADAPTER: resolution ladder, live cross-check, skew, conflicts, fold/gap through the real adapter (tester + live).
#include "std_stub.h"
static long U(int y,int m,int d,int h,int mi){return ClkUtcAt(y,m,d,h)+mi*60;}
void writeFile(const char*name,const char*txt){ FILE*f=fopen((std::string("out/")+name).c_str(),"w"); fputs(txt,f); fclose(f); }
int main(){
  printf("A1 manual (tester)\n"); resetStd(true); ClockMode=CLK_MODE_MANUAL; ManualDstRule=CLK_RULE_EU; ManualBaseMinutes=120; g_trueRule=CLK_RULE_EU; ClkInit();
  CHECK(pass(U(2025,7,1,12,0))==U(2025,7,1,12,0) && ClkSource()=="MANUAL" && ClkEntryOK());
  printf("A1b invalid manual inputs refused\n"); ManualBaseMinutes=125; CHECK(ClkInit()==INIT_PARAMETERS_INCORRECT); ManualBaseMinutes=120;

  printf("A2 registry line (data, tester)\n"); resetStd(true); g_trueRule=CLK_RULE_US; g_trueBase=180; W.server="Acme-Demo"; W.company="Acme Ltd";
  writeFile("clock_profiles.csv","# pattern,rule,baseMinutes\nother,NONE,0\nacme,US,180\n");
  CHECK(pass(U(2025,7,1,12,0))==U(2025,7,1,12,0) && ClkSource()=="PROFILE");
  printf("A3 registry contradicted by history is refused\n"); resetStd(true); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18); W.server="Acme-Demo";
  writeFile("clock_profiles.csv","acme,US,180\n"); setTime(U(2025,5,22,12,0)); ClkRefresh(ClkNowServer()); CHECK(!ClkOK() && ClkNote().find("PROFILE_CONFLICT")!=std::string::npos);

  printf("A4 live inference, learned file, tester reuse\n"); resetStd(false); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18); setTime(U(2025,5,22,12,0));
  ClkRefresh(ClkNowServer()); CHECK(ClkSource()=="LIVE" && ClkRule()==CLK_RULE_NONE && ClkBase()==60 && ClkOK()); CHECK(printed("CLK_RESOLVED"));
  W.tester=true; ClkInit(); setTime(U(2025,5,22,12,0)); ClkRefresh(ClkNowServer()); CHECK(ClkSource()=="LEARNED" && ClkBase()==60 && ClkRule()==CLK_RULE_NONE);
  printf("A5 tester + unknown broker, nothing supplied: weekly-close anchor resolves it (labelled)\n"); resetStd(true); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18); setTime(U(2025,5,22,12,0));
  ClkRefresh(ClkNowServer()); CHECK(ClkOK() && ClkSource()=="ANCHORED" && ClkRule()==CLK_RULE_NONE && ClkBase()==60 && printed("CLK_ASSUMPTION") && !ClkGaveUp());
  CHECK(pass(U(2025,5,22,12,30))==U(2025,5,22,12,30));
  printf("A5b anchor OFF: refuses and gives up (fail fast)\n"); resetStd(true); TesterClockAnchor=CLK_ANCHOR_OFF; g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18); setTime(U(2025,5,22,12,0));
  ClkRefresh(ClkNowServer()); CHECK(!ClkOK() && ClkGaveUp() && ClkNowUtc(ClkNowServer())==0 && printed("CLK_GIVE_UP"));
  printf("A5c feed shape the anchor cannot read (open 17 / close 19): refuses and gives up\n"); resetStd(true); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,17,2023,2028,19); setTime(U(2025,5,22,12,0));
  ClkRefresh(ClkNowServer()); CHECK(!ClkOK() && ClkGaveUp());
  printf("A5d history still too short: waits, does not give up\n"); resetStd(true); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18,2025,2028); setTime(U(2025,3,1,12,0));
  ClkRefresh(ClkNowServer()); CHECK(!ClkOK() && !ClkGaveUp() && ClkNote().find("waiting")!=std::string::npos);
  printf("A6 explicit open assumptions are labelled (1h wrong when 17 is assumed on an 18 feed)\n"); resetStd(true); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18);
  TesterClockAnchor=CLK_ANCHOR_OPEN18; ClkInit(); setTime(U(2025,5,22,12,0)); ClkRefresh(ClkNowServer()); CHECK(ClkSource()=="ASSUMED18" && ClkBase()==60);
  TesterClockAnchor=CLK_ANCHOR_OPEN17; ClkInit(); clkRetry=0; setTime(U(2025,5,22,12,0)); ClkRefresh(ClkNowServer()); CHECK(ClkSource()=="ASSUMED17" && ClkBase()==120);

  printf("A7 provisional (thin history) narrows by live offset after a DST change; no pause\n"); resetStd(false); g_trueRule=CLK_RULE_US; g_trueBase=120; makeHist(CLK_RULE_US,120,17,2024,2028);
  { setTime(U(2026,1,20,12,0)); W.h1.erase(W.h1.begin(),std::lower_bound(W.h1.begin(),W.h1.end(),W.server_now-30L*7*86400)); }
  ClkRefresh(ClkNowServer()); CHECK(ClkSource()=="LIVE_PROVISIONAL" && clkCandN==3);
  CHECK(pass(U(2026,3,7,12,0))==U(2026,3,7,12,0) && ClkEntryOK());                 // day before US DST: still trading, no horizon pause
  CHECK(pass(U(2026,3,9,12,0))==U(2026,3,9,12,0) && clkCandN==1 && ClkRule()==CLK_RULE_US && ClkEntryOK()); CHECK(printed("CLK_NARROWED"));

  printf("A8 transition skew: broker switches DST 3h before the rule -> entries pause, nothing flattens, clears itself\n");
  resetStd(false); ClockMode=CLK_MODE_MANUAL; ManualDstRule=CLK_RULE_US; ManualBaseMinutes=120; ClkInit();
  { long T=U(2026,3,8,7,0); g_trueMap=[T](long u){ long s=ClkUtcToServer((datetime)u,CLK_RULE_US,120); if(u>=T-3*3600 && u<T) s+=3600; return s; };
    CHECK(pass(T-6*3600)==T-6*3600 && ClkEntryOK());
    pass(T-2*3600); CHECK(ClkOK() && !ClkEntryOK() && printed("CLK_SKEW"));
    pass(T+1*3600); CHECK(ClkOK() && ClkEntryOK()); }
  printf("A9 genuine conflict (2h off, nowhere near a DST change) -> ClkOK false\n"); resetStd(false); ClockMode=CLK_MODE_MANUAL; ManualDstRule=CLK_RULE_NONE; ManualBaseMinutes=0; ClkInit();
  g_trueMap=[](long u){ return u+2*3600; }; pass(U(2025,6,10,12,0)); CHECK(!ClkOK() && !ClkEntryOK() && printed("CLK_MISMATCH"));
  printf("A10 registry entry contradicted by the live offset is overridden by live evidence\n"); resetStd(false); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18,2025,2028);
  { setTime(U(2025,9,1,12,0)); W.h1.erase(W.h1.begin(),std::lower_bound(W.h1.begin(),W.h1.end(),W.server_now-20L*7*86400)); }
  W.server="Acme-Demo"; W.company="Acme"; writeFile("clock_profiles.csv","acme,US,180\n");
  ClkRefresh(ClkNowServer()); CHECK(ClkSource()=="PROFILE");                                   // thin history: cannot contradict the entry yet
  pass(U(2025,9,1,12,5)); CHECK(printed("CLK_PROFILE_OVERRIDDEN")); pass(U(2025,9,1,12,10)); pass(U(2025,9,1,12,20));
  CHECK(ClkOK() && ClkSource()!="PROFILE" && ClkNowUtc(ClkNowServer())==U(2025,9,1,12,20));
  printf("A11 wrong PC timezone cannot poison live inference\n"); resetStd(false); g_trueRule=CLK_RULE_NONE; g_trueBase=60; makeHist(CLK_RULE_NONE,60,18);
  setTime(U(2025,5,22,12,0)); W.true_utc+=3600; ClkRefresh(ClkNowServer()); CHECK(!ClkOK() && ClkNote().find("contradicts the weekly-open anchor")!=std::string::npos);

  // ---- fold and gap THROUGH THE ADAPTER, tester and live, both rules ----
  struct Case{ const char*nm; int rule,base; long T; } cases[]={
    {"US fold 2025-11-02",CLK_RULE_US,120,U(2025,11,2,6,0)},{"US fold 2026-11-01",CLK_RULE_US,180,U(2026,11,1,6,0)},
    {"EU fold 2025-10-26",CLK_RULE_EU,120,U(2025,10,26,1,0)},{"EU fold 2027-10-31",CLK_RULE_EU,60,U(2027,10,31,1,0)}};
  for(auto&c:cases) for(int live=0;live<2;live++){
    printf("A12 %s (%s)\n",c.nm,live?"live":"tester"); resetStd(live!=0); ClockMode=CLK_MODE_MANUAL; ManualDstRule=(ENUM_CLK_RULE)c.rule; ManualBaseMinutes=c.base; ClkInit(); g_trueRule=c.rule; g_trueBase=c.base;
    long wrong=0,notok=0,n=0; for(long u=c.T-3*3600; u<=c.T+3*3600; u+=60){ long r=pass(u); n++; if(r!=u) wrong++; if(!ClkEntryOK()) notok++; }
    CHECK(wrong==0 && notok==0); }
  printf("A13 live start INSIDE the second occurrence of a fold resolves via the PC clock\n"); resetStd(true); resetStd(false); ClockMode=CLK_MODE_MANUAL; ManualDstRule=CLK_RULE_US; ManualBaseMinutes=120; ClkInit();
  { long T=U(2025,11,2,6,0); long u=T+25*60;                    // 25 min into the repeated hour (second occurrence)
    CHECK(pass(u)==u); }
  printf("A14 tester start inside the fold defaults to the first occurrence (documented)\n"); resetStd(true); ClockMode=CLK_MODE_MANUAL; ManualDstRule=CLK_RULE_US; ManualBaseMinutes=120; ClkInit();
  { long T=U(2025,11,2,6,0); long u=T+25*60; long r=pass(u); CHECK(r==u-3600); CHECK(clkFoldFirstCount>=1); }
  printf("A15 gap: no halt, deterministic, flagged\n"); resetStd(true); ClockMode=CLK_MODE_MANUAL; ManualDstRule=CLK_RULE_US; ManualBaseMinutes=120; ClkInit();
  { long T=U(2026,3,8,7,0); setTime(T-3600); ClkRefresh(ClkNowServer()); long wall=T+120*60+30*60;       // nonexistent server wall time 02:30 NY-equivalent
    datetime r=ClkStampToUtc((datetime)wall); CHECK(ClkUtcToServerTime(r)==wall+3600); W.server_now=wall; datetime nu=ClkNowUtc(wall); CHECK(nu==r && clkGapCount>=1 && ClkEntryOK() && printed("CLK_GAP")); }
  printf("A16 UTC domain round trip and NY schedule helper agree on a 09:30 NY session across DST\n");
  { for(int y=2024;y<=2027;y++) for(int md : {101,201,310,315,401,1101,1105,1201}){ int m=md/100,d=md%100; int c; datetime u=ClkNyToUtc((datetime)((long)ClkDaysFromCivil(y,m,d)*86400+9*3600+30*60),c);
      int off=ClkNyUtcOffset(u); CHECK(((u+off)%86400)==(9*3600+30*60)); } }
  printf(fails?"ADAPTER FAILURES: %d\n":"ADAPTER: ALL CHECKS PASSED\n",fails); return fails;
}
