// CLK-CORE: exhaustive property tests against IANA tzdata. Pure functions only.
#include "std_stub.h"
int main(){
  std::unordered_map<long,std::pair<int,int>> truth; long n=0,bad=0;
  { FILE*f=fopen("dst_truth.txt","r"); long u; int ny,eu; while(fscanf(f,"%ld %d %d",&u,&ny,&eu)==3){ truth[u]={ny,eu}; n++; if(ClkNyUtcOffset((datetime)u)!=ny||ClkEuUtcOffset((datetime)u)!=eu) bad++; } fclose(f); }
  printf("1. DST vs tzdata: %ld hourly instants 2007-2035, mismatches %ld\n",n,bad); CHECK(bad==0);

  // 2. every transition 2008-2033, every rule, many bases: minute-by-minute tick stream (+-3h) resolves EXACTLY with a monotone lower bound
  int bases[]={-300,0,60,120,180,330,-720,840}; long streams=0,steps=0,wrong=0,gapSeen=0,foldSeen=0;
  for(int rule=1;rule<=2;rule++) for(int base: bases) for(int y=2008;y<=2033;y++) {
    long T[2]; // two transitions per year of this rule (utc instants)
    if(rule==CLK_RULE_US){ T[0]=ClkUtcAt(y,3,ClkNthWeekday(y,3,2,0),7); T[1]=ClkUtcAt(y,11,ClkNthWeekday(y,11,1,0),6); }
    else { int ms=ClkNthWeekday(y,3,5,0); if(ms>31) ms-=7; int os=ClkNthWeekday(y,10,5,0); if(os>31) os-=7; T[0]=ClkUtcAt(y,3,ms,1); T[1]=ClkUtcAt(y,10,os,1); }
    for(int k=0;k<2;k++){ streams++; datetime last=0;
      for(long u=T[k]-3*3600; u<=T[k]+3*3600; u+=60){
        datetime s=ClkUtcToServer((datetime)u,rule,base); int conv; datetime r=ClkServerToUtc(s,rule,base,last,conv); steps++;
        if(r!=u) wrong++; if(conv==CLK_CONV_FOLD_BOUND) foldSeen++; if(conv==CLK_CONV_GAP) gapSeen++; last=r; } }
  }
  printf("2. tick streams across %ld transitions (%ld minute steps): mis-resolved %ld, fold hours resolved by bound %ld, gap hits %ld\n",streams,steps,wrong,foldSeen,gapSeen);
  CHECK(wrong==0); CHECK(gapSeen==0); CHECK(foldSeen>0);
  // 2b. sparse streams: any spacing < 60 min stays exact; spacing > 60 min can mis-resolve a second-occurrence stamp (documented limit)
  { long w59=0,w50=0,w61=0,tot=0; for(int y=2008;y<=2033;y++){ long T=ClkUtcAt(y,11,ClkNthWeekday(y,11,1,0),6);   // US fall-back, server follows US
      for(int sp : {59*60,50*60,61*60}){ datetime last=0; for(long u=T-5*3600; u<=T+5*3600; u+=sp){ datetime s=ClkUtcToServer((datetime)u,CLK_RULE_US,120); int c; datetime r=ClkServerToUtc(s,CLK_RULE_US,120,last,c); if(r!=u){ if(sp==59*60)w59++; else if(sp==50*60)w50++; else w61++; } last=r; tot++; } } }
    printf("2b. sparse tick spacing: 50min wrong=%ld, 59min wrong=%ld, 61min wrong=%ld (limit: consecutive ticks must be <60 min apart across a fold; live uses the PC clock bound instead)\n",w50,w59,w61); CHECK(w50==0 && w59==0); }
  // 3. gap: every nonexistent wall minute -> GAP flag, shifted forward exactly 1h; no real stamp is ever flagged
  { long gaps=0,gbad=0; for(int rule=1;rule<=2;rule++) for(int base: bases) for(int y=2008;y<=2033;y++){ long T= rule==CLK_RULE_US ? ClkUtcAt(y,3,ClkNthWeekday(y,3,2,0),7) : ClkUtcAt(y,3,(ClkNthWeekday(y,3,5,0)>31?ClkNthWeekday(y,3,5,0)-7:ClkNthWeekday(y,3,5,0)),1);
        long wall0=T+base*60;                                      // first nonexistent server wall minute = utc transition read with standard offset
        for(long w=wall0; w<wall0+3600; w+=60){ int c; datetime r=ClkServerToUtc((datetime)w,rule,base,0,c); gaps++; if(c!=CLK_CONV_GAP || ClkUtcToServer(r,rule,base)!=w+3600) gbad++; } }
    printf("3. gap wall minutes tested %ld, bad %ld\n",gaps,gbad); CHECK(gbad==0); }
  // 4. fixed rule never folds or gaps
  { long bad4=0; for(long u=ClkUtcAt(2024,1,1,0); u<ClkUtcAt(2026,1,1,0); u+=1800){ datetime s=ClkUtcToServer((datetime)u,CLK_RULE_NONE,330); int c; if(ClkServerToUtc(s,CLK_RULE_NONE,330,0,c)!=u||c!=CLK_CONV_EXACT) bad4++; } printf("4. fixed rule exactness: bad %ld\n",bad4); CHECK(bad4==0); }
  // 5. New York helpers vs tzdata: every hour+minute 2008-2033 round trip; fold -> first occurrence; gap -> forward 1h
  { long bad5=0,tot5=0,fold5=0; for(long u=ClkUtcAt(2008,1,1,0); u<ClkUtcAt(2034,1,1,0); u+=1800){ auto it=truth.find(u-u%3600); datetime ny=ClkUtcToNy((datetime)u); if((long)ny-u!=it->second.first) bad5++;
        int c; datetime back=ClkNyToUtc(ny,c); tot5++;
        if(c==CLK_CONV_FOLD_FIRST){ fold5++; if(back!=u && back!=u-3600) bad5++; if(back==u-3600 && ClkUtcToNy(back)!=ny) bad5++; } else if(back!=u||c!=CLK_CONV_EXACT) bad5++; }
    long gbad5=0,g5=0; for(int y=2008;y<=2033;y++){ int d=ClkNthWeekday(y,3,2,0); for(int mn=0;mn<60;mn+=5){ datetime wall=(datetime)((long)ClkDaysFromCivil(y,3,d)*86400+2*3600+mn*60); int c; datetime r=ClkNyToUtc(wall,c); g5++; if(c!=CLK_CONV_GAP||ClkUtcToNy(r)!=wall+3600) gbad5++; } }
    printf("5. NY helpers: %ld instants, bad %ld (fold instants %ld); gap cases %ld bad %ld\n",tot5,bad5,fold5,g5,gbad5); CHECK(bad5==0 && gbad5==0); }
  // 6. determinism / purity: repeated calls with identical arguments give identical results regardless of call order
  { long bad6=0; for(int i=0;i<20000;i++){ long u=ClkUtcAt(2025,1,1,0)+(long)i*1777; int c1,c2; datetime s=ClkUtcToServer((datetime)u,CLK_RULE_EU,120); datetime a=ClkServerToUtc(s,CLK_RULE_EU,120,0,c1); ClkServerToUtc((datetime)(s+999),CLK_RULE_US,60,5,c2); datetime b=ClkServerToUtc(s,CLK_RULE_EU,120,0,c2); if(a!=b||c1!=c2) bad6++; } CHECK(bad6==0); printf("6. purity: bad %ld\n",bad6); }
  // 7. NY date/minute helpers: every 15-minute instant 2008-2033 round-trips through (ymd, minute) and agrees with tzdata offsets
  { long bad7=0,tot7=0; for(long u=ClkUtcAt(2008,1,1,0); u<ClkUtcAt(2034,1,1,0); u+=900){ auto it=truth.find(u-u%3600); datetime w=(datetime)(u+it->second.first); int ymd=ClkNyYmd((datetime)u), mn=ClkNyMinute((datetime)u);
        int y,m,d; ClkCivilFromDays((int)(w/86400),y,m,d); if(ymd!=y*10000+m*100+d || mn!=(int)((w%86400)/60)) bad7++; int c; datetime back=ClkNyYmdToUtc(ymd,mn,c); tot7++; if(back!=u && !(c==CLK_CONV_FOLD_FIRST && back==u-3600)) bad7++; }
    printf("7. NY ymd/minute helpers: %ld instants, bad %ld\n",tot7,bad7); CHECK(bad7==0); }
  printf(fails?"CORE FAILURES: %d\n":"CORE: ALL CHECKS PASSED\n",fails); return fails;
}
