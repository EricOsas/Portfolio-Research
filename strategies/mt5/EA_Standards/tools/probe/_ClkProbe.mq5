//+------------------------------------------------------------------+
//|  _ClkProbe.mq5 - evidence probe (throwaway tool, not an EA)      |
//|                                                                  |
//|  Run it on any symbol in the Strategy Tester. It prints:          |
//|    CLK_SCAN  ... the European/crypto symbol names this server     |
//|                  actually offers, so the probe never guesses      |
//|    CLK_PROBE ... the weekly shape and the clock verdict for the   |
//|                  chart symbol                                     |
//+------------------------------------------------------------------+
#property strict
#property description "CLK evidence probe: symbol inventory + one weekly-shape line. No trading."

#include "CLK_CORE.mqh"
#include "CLK_ADAPTER.mqh"

int OnInit()
{
   // ---- 1. inventory: which of the feeds we care about exist here ----
   int total=SymbolsTotal(false);
   for(int i=0;i<total;i++)
   {
      string n=SymbolName(i,false);
      string u=n; StringToUpper(u);
      if(StringFind(u,"GER")>=0 || StringFind(u,"DE40")>=0 || StringFind(u,"DAX")>=0 ||
         StringFind(u,"UK100")>=0 || StringFind(u,"FTSE")>=0 || StringFind(u,"BTC")>=0 ||
         StringFind(u,"US30")>=0 || StringFind(u,"USTEC")>=0)
         PrintFormat("CLK_SCAN sym=%s chart=%d select=%d path=%s", n, n==_Symbol, SymbolSelect(n,true), SymbolInfoString(n,SYMBOL_PATH));
   }
   PrintFormat("CLK_SCAN total=%d (server %s)", total, AccountInfoString(ACCOUNT_SERVER));

   // ---- 2. weekly shape + clock verdict for the chart symbol ----
   MqlRates bars[];
   ArraySetAsSeries(bars,false);
   datetime from=(datetime)(TimeCurrent()-600*86400);
   int n=CopyRates(_Symbol,PERIOD_M15,from,TimeCurrent(),bars);
   if(n<=0) { Print("CLK_PROBE ", _Symbol, " no M15 history"); return INIT_SUCCEEDED; }
   datetime stamps[];
   ArrayResize(stamps,n);
   for(int i=0;i<n;i++) stamps[i]=bars[i].time;
   datetime opens[], closes[];
   int nO=ClkWeekOpens(stamps,n,opens);
   int nC=ClkWeekCloses(stamps,n,closes);
   int rule=-1, hits=0, margin=0, mo=0, mc=0;
   int st=ClkInferRule(opens,nO,closes,nC,rule,hits,margin,mo,mc);
   int openNY=0;
   int base=ClkBaseFromCloseAnchor(mo,mc,openNY);
   // ---- 3. what adapter 1.5 does when the traded feed cannot prove the clock: try a standard-hours
   //          reference series on the same server. Emulated here so the verdict is measured, not asserted.
   {
      static string refs[]={"EURUSD","USDJPY","XAUUSD","USTEC","US30"};
      for(int a=0;a<ArraySize(refs);a++)
      {
         MqlRates rb[]; ArraySetAsSeries(rb,false);
         int nr=CopyRates(refs[a],PERIOD_M15,from,TimeCurrent(),rb);
         if(nr<4000) { PrintFormat("CLK_REF cand=%s no history",refs[a]); continue; }
         datetime rs[]; ArrayResize(rs,nr); for(int i=0;i<nr;i++) rs[i]=rb[i].time;
         datetime ro[],rc[]; int roN=ClkWeekOpens(rs,nr,ro), rcN=ClkWeekCloses(rs,nr,rc);
         int rr=-1,rh=0,rm=0,rmo=0,rmc=0;
         int rst=ClkInferRule(ro,roN,rc,rcN,rr,rh,rm,rmo,rmc);
         int rOpen=0, rBase=ClkBaseFromCloseAnchor(rmo,rmc,rOpen);
         PrintFormat("CLK_REF cand=%s weeks=%d status=%d hits=%d margin=%d base=%d openNY=%d",refs[a],roN,rst,rh,rm,rBase,rOpen);
      }
   }
   // ---- 4. the real adapter ladder (1.9): can this symbol be anchored from a reference series?
   {
      int aRule=0,aOpen=0,aClose=0,aOpenNY=0; string aSym="";
      int aBase=ClkAnchorBase(aRule,aOpen,aClose,aOpenNY,aSym);
      PrintFormat("CLK_ANCHOR sym=%s base=%d rule=%d openNY=%d reference=%s",_Symbol,aBase,aRule,aOpenNY,
                  (aSym==""?(string)"none":aSym));
   }
   PrintFormat("CLK_PROBE sym=%s weeks=%d/%d status=%d rule=%d hits=%d margin=%d anchorBase=%d anchorOpenNY=%d modeOpenNY=%d modeCloseNY=%d",
               _Symbol,nO,nC,st,rule,hits,margin,base,openNY,
               (mo-ClkNyUtcOffset(TimeCurrent())+86400)%86400/60, (mc-ClkNyUtcOffset(TimeCurrent())+86400)%86400/60);
   return INIT_SUCCEEDED;
}
