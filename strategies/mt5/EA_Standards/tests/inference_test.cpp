// Rule inference + close anchor on synthetic broker feeds (US/EU/fixed, +60..+330, open at 17 or 18 NY, holiday late opens).
#include "std_stub.h"
struct Broker { const char*name; int rule,base,openNY,closeNY; };
static void split(const std::vector<long>&bars,long from,long to,MqlArr<datetime>&opens,MqlArr<datetime>&closes,int&nO,int&nC){
  MqlArr<datetime> hb; { auto lo=std::lower_bound(bars.begin(),bars.end(),from); auto hi=std::upper_bound(bars.begin(),bars.end(),to); hb.v.assign(lo,hi); }
  opens.v.clear(); closes.v.clear(); nO=ClkWeekOpens(hb,(int)hb.v.size(),opens); nC=ClkWeekCloses(hb,(int)hb.v.size(),closes); }
int main(){
  Broker bs[]={{"US +120 (open17)",CLK_RULE_US,120,17,17},{"US +180 (open18)",CLK_RULE_US,180,18,17},{"EU +120",CLK_RULE_EU,120,17,17},{"Fixed +0",CLK_RULE_NONE,0,17,17},
               {"Fixed +60 (open18)",CLK_RULE_NONE,60,18,17},{"Fixed +180",CLK_RULE_NONE,180,17,17},{"US -300 (open18)",CLK_RULE_US,-300,18,17},{"EU +60",CLK_RULE_EU,60,17,17}};
  const int NB=sizeof(bs)/sizeof(Broker);
  long wrong=0,total=0,res52=0,tot52=0,anchBad=0,anchN=0,idemBad=0,deriv=0;
  for(int bi=0;bi<NB;bi++){ const Broker&b=bs[bi]; makeHist(b.rule,b.base,b.openNY,2022,2028,b.closeNY); int refR=-9,refB=-9;
    for(int win : {30,45,52,60,110}) for(long nowDay=ClkDaysFromCivil(2024,1,7); nowDay<ClkDaysFromCivil(2027,12,1); nowDay+=7){
      long now=nowDay*86400+12*3600, from=now-(long)win*7*86400; MqlArr<datetime> o,c; int nO,nC; split(W.h1,from,now,o,c,nO,nC);
      int rule,hits,margin,mo,mc; int st=ClkInferRule(o,nO,c,nC,rule,hits,margin,mo,mc); total++;
      if(win==52){ tot52++; if(st==1) res52++; }
      if(st==1){ if(rule!=b.rule){ wrong++; if(wrong<5) printf("  WRONG %s win=%d now=%ld got=%d\n",b.name,win,now,rule); }
        int on; int ab=ClkBaseFromCloseAnchor(mo,mc,on); anchN++; if(ab!=b.base||on!=b.openNY) anchBad++;
        if(win==110){ int obs=(int)((long)ClkUtcToServer((datetime)now,b.rule,b.base)-now); int base=ClkBaseFromLive(obs,rule,(datetime)now); deriv++; if(refR==-9){refR=rule;refB=base;} if(rule!=refR||base!=refB||base!=b.base) idemBad++; } } } }
  printf("1. inference over %ld rolling windows: WRONGLY-RESOLVED=%ld ; 52-week windows (the realistic tester start) resolved %ld/%ld\n",total,wrong,res52,tot52); CHECK(wrong==0); CHECK(res52*100>=tot52*95);
  printf("2. close anchor on every resolved window (whole-hour bases, open 17 or 18 NY, close 17 NY): wrong or refused %ld of %ld\n",anchBad,anchN); CHECK(anchBad==0 && anchN>500);
  printf("3. idempotence: %ld live derivations at different times, inconsistent %ld\n",deriv,idemBad); CHECK(idemBad==0 && deriv>100);
  // 4. half-hour server: M15 stamps keep the :30, so the anchor is EXACT (no flooring bias)
  { makeHist(CLK_RULE_NONE,330,17,2022,2028,17); long now=ClkDaysFromCivil(2025,6,1)*86400; MqlArr<datetime> o,c; int nO,nC; split(W.h1,now-110L*7*86400,now,o,c,nO,nC); int rule,h,m,mo,mc; CHECK(ClkInferRule(o,nO,c,nC,rule,h,m,mo,mc)==1 && rule==CLK_RULE_NONE); int on; CHECK(ClkBaseFromCloseAnchor(mo,mc,on)==330); printf("4. +330 server anchors exactly (M15 evidence)\n"); }
  // 5. what the close assumption means: accepted shapes are (close 17 / open 17 or 18) and (close 16 / open 18); a feed whose close is at c NY is read as a server shifted by (c-closeNY)h.
  { long now=ClkDaysFromCivil(2025,6,1)*86400; MqlArr<datetime> o,c; int nO,nC; int rule,h,m,mo,mc,on;
    makeHist(CLK_RULE_NONE,60,17,2022,2028,19); split(W.h1,now-110L*7*86400,now,o,c,nO,nC); ClkInferRule(o,nO,c,nC,rule,h,m,mo,mc); CHECK(ClkBaseFromCloseAnchor(mo,mc,on)==CLK_BASE_INVALID); printf("5a. open 17 / close 19 NY (shape neither equal nor +1h): anchor refuses\n");
    makeHist(CLK_RULE_NONE,60,17,2022,2028,16); split(W.h1,now-110L*7*86400,now,o,c,nO,nC); ClkInferRule(o,nO,c,nC,rule,h,m,mo,mc); int ab=ClkBaseFromCloseAnchor(mo,mc,on);
    printf("5b. open 17 / close 16 NY: no labelled shape fits (close 16 needs open 18) -> refuses instead of guessing, got %+d\n",ab); CHECK(ab==CLK_BASE_INVALID);
    makeHist(CLK_RULE_NONE,60,18,2022,2028,18); split(W.h1,now-110L*7*86400,now,o,c,nO,nC); ClkInferRule(o,nO,c,nC,rule,h,m,mo,mc); ab=ClkBaseFromCloseAnchor(mo,mc,on);
    printf("5c. wholesale-shifted feed (open 18 AND close 18, true base +60): anchor returns %+d (same residual)\n",ab); CHECK(ab==120);
    makeHist(CLK_RULE_NONE,60,18,2022,2028,16); split(W.h1,now-110L*7*86400,now,o,c,nO,nC); ClkInferRule(o,nO,c,nC,rule,h,m,mo,mc); int cn=0; ab=ClkBaseFromCloseAnchor(mo,mc,on,cn);
    printf("5d. 24/5 CFD shape (close 16 / open 18 NY, true base +60): anchor returns %+d at close %d NY\n",ab,cn); CHECK(ab==60 && on==18 && cn==16); }
  printf(fails?"INFERENCE FAILURES: %d\n":"INFERENCE: ALL CHECKS PASSED\n",fails); return fails;
}
