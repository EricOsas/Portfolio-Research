// ===== NEWS-VOCABULARY 2.0 BEGIN =====
//+------------------------------------------------------------------+
//|                                           NEWS_FEED_STANDARD.mqh |
//|        Canonical News Guard vocabulary shared by every EA.        |
//|  Only the enums live here; the engine is NewsGuardCore.mqh.       |
//|  Input text is fixed: copy it verbatim so every EA reads the same.|
//+------------------------------------------------------------------+
#ifndef NEWS_FEED_STANDARD_MQH
#define NEWS_FEED_STANDARD_MQH

enum ENUM_NEWS_IMPACT
{
   NEWS_DISABLED   = 0, // Off
   NEWS_RED_ONLY   = 1, // High impact only
   NEWS_RED_YELLOW = 2, // High and medium impact
   NEWS_ALL        = 3  // Every impact level
};

enum ENUM_NEWS_WINDOW
{
   NEWS_WINDOW_5  = 5,  // 5 minutes total (2m30s before / 2m30s after)
   NEWS_WINDOW_10 = 10, // 10 minutes total (5m before / 5m after)
   NEWS_WINDOW_14 = 14, // 14 minutes total (7m before / 7m after)
   NEWS_WINDOW_20 = 20  // 20 minutes total (10m before / 10m after)
};

// Canonical input block. Copy verbatim, in this order, under
// input group "=== News Guard ===":
//
// input ENUM_NEWS_IMPACT News_Impact             = NEWS_RED_ONLY;   // Minimum impact that blocks new entries
// input ENUM_NEWS_WINDOW News_Window             = NEWS_WINDOW_10;  // Blackout around a release in total minutes (half before, half after)
// input bool             News_Block_Modification = true;            // Pause stop and target changes during the blackout
// input bool             News_Flatten_Before     = false;           // Close the position before the release
// input bool             News_Cancel_Pending     = false;           // Cancel pending orders during the blackout
//
// News_Cancel_Pending exists only where the EA places pending orders.
// There is never an enable/disable-entries toggle: NEWS_DISABLED is the only off switch.

#endif // NEWS_FEED_STANDARD_MQH
// ===== NEWS-VOCABULARY 2.0 END =====
// GotobiFix.mq5 - strategy information
#property copyright "Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)"
#property link "https://x.com/You_FoundEric"
#property version "1.00"
#property description "Gotobi Fix: long JPY-cross into the 09:55 Tokyo fix, short 09:55-10:30 Tokyo, on Japanese gotobi settlement days."
#property description "USDJPY / EURJPY / GBPJPY, one chart per pair. Clock-only exits, fixed lots, no stop or target by rule."
#property description "Developed by Osamwonyi Eric (@You_FoundEric)."
#property description "Unauthorized redistribution prohibited."
#property strict

#include "StrategyEngine.mqh"

input group "1 - Trading"
input bool   EnableTrading   = true;  // Enable new entries (open trades stay managed when off)
input group " "
input group "2 - Legs & Size"
enum GF_LEGS
  {
   GF_LEGS_BOTH  = 0,   // Both legs
   GF_LEGS_LONG  = 1,   // Long only
   GF_LEGS_SHORT = 2    // Short only
  };
input GF_LEGS Legs            = GF_LEGS_BOTH;  // Tradeable legs
input double Lots            = 0.10;           // Lots per leg
input group " "
input group "3 - Calendar"
input string ExtraHolidays   = "";  // Extra bank holidays, YYYYMMDD list
input group " "
input group "4 - Protection & Guards (0 = off, rule parity)"
input double DisasterStopPips     = 0.0;  // Broker-side catastrophe stop in pips; 0 = none
input double MaxFloatingLossMoney = 0.0;  // Close and stand down for the day beyond this floating loss; 0 = off
input double MaxEntrySpreadPips   = 0.0;  // Skip entries above this spread; 0 = off
input int    MaxLateEntrySec      = 0;    // Skip a leg that starts later than this; 0 = off
input group " "
input group "5 - News Guard"
input ENUM_NEWS_IMPACT News_Impact             = NEWS_RED_ONLY;   // Minimum impact that blocks new entries
input ENUM_NEWS_WINDOW News_Window             = NEWS_WINDOW_10;  // Blackout around a release in total minutes (half before, half after)
input bool             News_Flatten_Before     = false;           // Close the position before the release
input group " "
input group "6 - Execution & Logging"
input long   Magic           = 26111701;            // Magic number (unique per chart and pair)
input int    DeviationPts    = 30;                  // Allowed slippage per side, in points
input string JournalFile     = "gotobifix_trades";  // Journal CSV in Common Files
input bool   AllowOtherSymbols = false;             // Allow symbols outside USDJPY, EURJPY and GBPJPY
input group " "
input group "7 - Display"
input bool   ShowPanel       = true;  // Show the info panel

#include "ExecutionRuntime.mqh"
#include "ChartVisuals.mqh"

int OnInit()
{
   // The chart opens on the timeframe the model is defined on. It is set once, never again:
   // while it differs the terminal reloads the EA, so the second pass falls through.
   if(!MQLInfoInteger(MQL_TESTER) && Period()!=PERIOD_M15) ChartSetSymbolPeriod(0,_Symbol,PERIOD_M15);
   int r=GfRuntimeInit();
   if(r!=INIT_SUCCEEDED) { GfLeaseRelease(); return r; }
   ResetLastError();
   if(!EventSetTimer(1)) { PrintFormat("GF_INIT_FAIL timer error=%d",GetLastError()); GfLeaseRelease(); return INIT_FAILED; }
   GfPanelStart(); GfPanelRefresh();
   return INIT_SUCCEEDED;
}
bool GfClockFatal()                              // tester only: a clock that can never resolve ends the run with one clear message
{
   if(!ClkGaveUp()) return false;
   Print("GF_STOPPED the broker clock cannot be resolved in the tester (",ClkNote(),"). See the CLK_GIVE_UP line above for the fix.");
   ExpertRemove();
   return true;
}
void OnTick()
{
   GfProcess();
   if(GfClockFatal()) return;
   GfPanelRefresh();
}
void OnTimer()
{
   NewsGuardPoll();
   if(!MQLInfoInteger(MQL_TESTER))
   {
      // Timer manages exits, recovery and unprocessed fresh quotes; cached/offline prices never create entries (GfQuoteFresh).
      GfProcess();
   }
   if(GfClockFatal()) return;
   GfPanelRefresh();
}
void OnTradeTransaction(const MqlTradeTransaction &transaction,const MqlTradeRequest &request,const MqlTradeResult &result)
{
   // Mark history dirty first: HistorySelect may fail or lag behind the transaction.
   if(transaction.symbol==_Symbol || transaction.type==TRADE_TRANSACTION_HISTORY_ADD || transaction.type==TRADE_TRANSACTION_DEAL_ADD)
   { gfTxDirty=true; gfPanelDirty=true; }
}
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,gfPanelPrefix)!=0)
   { gfPanelRestack=true; return; }
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==GfPanelPrefix()+"Row_PanelToggle")
   {
      ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
      if(gfPanelCollapsed){ gfPanelCollapsed=false; gfPanelAutoCollapsed=false; }
      else if(gfPanelAutoCollapsed) return;
      else gfPanelCollapsed=true;
      gfPanelDirty=true; GfPanelRefresh(); ChartRedraw(0); return;
   }
   // A resize re-fits in the same event instead of waiting for the next timer tick.
   if(id==CHARTEVENT_CHART_CHANGE)
   { gfPanelDirty=true; GfPanelRefresh(); ChartRedraw(0); }
}
double OnTester()
{
   PrintFormat("GF_RESEARCH_RESULT trades=%.0f profit=%.2f pf=%.6f equity_dd_pct=%.6f clock=%s",
               TesterStatistics(STAT_TRADES),TesterStatistics(STAT_PROFIT),TesterStatistics(STAT_PROFIT_FACTOR),
               TesterStatistics(STAT_EQUITY_DDREL_PERCENT),ClkText());
   return TesterStatistics(STAT_PROFIT);
}
void OnDeinit(const int reason)
{
   EventKillTimer();
   GfPanelStop();
   GfLeaseRelease();
}
