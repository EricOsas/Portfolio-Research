// Stand-in for an EA shell: declares the five standard inputs as globals, then includes the canonical blocks.
#include "mock/mql_mock.h"
std::vector<std::string> g_printed; World W; bool g_expertRemoved=false; std::map<int,int> g_ftxt; std::map<int,FILE*> g_files; std::map<int,std::string> g_fname; int g_fh=0;
#include "build/CLK_CORE.mqh"
ENUM_CLK_MODE ClockMode=CLK_MODE_AUTO; ENUM_CLK_RULE ManualDstRule=CLK_RULE_US; int ManualBaseMinutes=120; ENUM_CLK_ANCHOR TesterClockAnchor=CLK_ANCHOR_AUTO; std::string ClockEvidenceSymbol="";
#include "build/CLK_ADAPTER.mqh"
#include <unordered_map>
static int fails=0;
#define CHECK(c) do{ if(!(c)){printf("  FAIL line %d: %s\n",__LINE__,#c);fails++;} }while(0)
typedef long dt;
// ---- shared helpers for adapter tests ----
#include <functional>
int g_trueRule=CLK_RULE_US, g_trueBase=120;
std::function<long(long)> g_trueMap;                        // broker's REAL clock (the code under test never sees it)
long trueServer(long u){ return g_trueMap ? g_trueMap(u) : (long)ClkUtcToServer((datetime)u,g_trueRule,g_trueBase); }
bool printed(const char*frag){ for(auto&s:g_printed) if(s.find(frag)!=std::string::npos) return true; return false; }
void makeHist(int rule,int base,int openNY,int fromY=2023,int toY=2028,int closeNY=17){
  W.h1.clear(); srand(42);
  long z0=ClkDaysFromCivil(fromY,1,1), z1=ClkDaysFromCivil(toY,1,1), sun0=z0+((7-ClkDayOfWeek((int)z0))%7);
  for(long sun=sun0;sun<z1;sun+=7){
    long open=sun*86400+openNY*3600-ClkNyUtcOffset((datetime)(sun*86400+22*3600)), close=(sun+5)*86400+closeNY*3600-ClkNyUtcOffset((datetime)((sun+5)*86400+22*3600));
    int y,m,d; ClkCivilFromDays((int)sun,y,m,d); long late=0; if((m==12&&d>=22)||(m==1&&d<=2)) late=(2+rand()%3)*3600; else if(rand()%100<6) late=(1+rand()%3)*3600;
    for(long t=open+late;t<close;t+=900){ long s=ClkUtcToServer((datetime)t,rule,base); s-=s%900; if(W.h1.empty()||s>W.h1.back()) W.h1.push_back(s); }
  }
}
void setTime(long utc){ W.true_utc=utc; W.server_now=trueServer(utc); }
void resetStd(bool tester){
  W=World(); W.tester=tester; g_printed.clear(); g_trueRule=CLK_RULE_US; g_trueBase=120; g_trueMap=nullptr;
  system("rm -rf out; mkdir -p out");
  ClockMode=CLK_MODE_AUTO; ManualDstRule=CLK_RULE_US; ManualBaseMinutes=120; TesterClockAnchor=CLK_ANCHOR_AUTO; ClockEvidenceSymbol="";
  W.server="TestServer-Live"; W.company="Test Company"; ClkInit();
}
// one EA pass: advance true time, refresh, return the resolved UTC
long pass(long utc){ setTime(utc); datetime ns=ClkNowServer(); ClkRefresh(ns); return (long)ClkNowUtc(ns); }
