//+------------------------------------------------------------------+
//|                                        NoiseBandMomentum.mq5     |
//|                                                                  |
//|  Noise Band Momentum - intraday momentum on index CFDs.          |
//|                                                                  |
//|  Idea (Zarattini, Aziz & Barbon 2024; Chuk 2026): after the New  |
//|  York open, price moves randomly inside a "noise band". When it  |
//|  breaks out of that band, the move tends to continue into the    |
//|  close. The band grows with the square root of time, like noise. |
//|                                                                  |
//|  Rule (candles of the preset, session = the asset's own clock):  |
//|   1. Reference = close of the candle before the session open.    |
//|   2. At the end of each half hour from the open (K checkpoint):  |
//|      move = (close - reference) / ATR                            |
//|   3. move >  k*sqrt(K)  -> buy,  move < -k*sqrt(K) -> sell       |
//|   4. ATR stop, then the model's trailing, time stop and target.  |
//|   5. Close everything at the session close - nothing overnight.  |
//|                                                                  |
//|  InpModel picks the validated configuration for the asset: the   |
//|  clock, candle size, session and geometry all come with it.      |
//|                                                                  |
//|  Trades the chart it is attached to, one position.                |
//|  It selects nothing, so Market Watch stays exactly as you set it. |
//|                                                                  |
//|  Shell only: properties, inputs, event handlers. The rule lives   |
//|  in StrategyEngine.mqh, the order path in ExecutionRuntime.mqh.   |
//|                                                                  |
//|  Educational code. Backtest it on your own broker before using   |
//|  it with real money. No guarantee of future results.             |
//+------------------------------------------------------------------+
#property copyright "Noise Band Momentum - free release"
#property version   "1.16"
#property strict

// The session is a wall clock, and which wall clock is part of the model, not a setting: the US
// indices open at 09:30 New York and the DAX at 09:00 Central European. Both are DST rules of their
// own, so neither drifts in the weeks when the two regions change clocks on different dates.
enum ENUM_NBM_SESSION_CLOCK
{
   NBM_SESSION_NY = 0,   // New York wall clock
   NBM_SESSION_EU = 1    // Central European wall clock
};

// A model preset is the validated configuration for one asset: clock, candle size, session,
// checkpoint window, band width, ATR period, stop geometry, trailing, target, time stop and the
// one-entry-per-day rule. Picking the asset is the whole setup; there is no tuning input.
enum ENUM_NBM_MODEL
{
   NBM_MODEL_NASDAQ_NY = 0,   // NASDAQ (US index - 09:30-16:00 New York, H1 candles, 2 R target)
   NBM_MODEL_DAX_CET    = 1    // DAX 40 (Xetra - 09:00-17:30 Central European, M30 candles)
};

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

input group "1 - Model"
input ENUM_NBM_MODEL InpModel = NBM_MODEL_NASDAQ_NY;  // Symbol preset (NASDAQ by default)

input group " "
input group "2 - Risk"
input double InpRiskPercent  = 1.0;          // Risk per trade as % of balance
input bool   InpAllowMinLotOverride = true;  // Use the broker minimum lot when the budget is smaller
input long   InpMagic        = 260601;       // Magic number (unique per chart and pair)
input int    InpSlippage     = 30;           // Allowed slippage per side, in points
input int    InpTrailSeconds = 300;          // Minimum seconds between trail updates

input group " "
input group "3 - News Guard"
input ENUM_NEWS_IMPACT News_Impact             = NEWS_RED_ONLY;   // Minimum impact that blocks new entries
input ENUM_NEWS_WINDOW News_Window             = NEWS_WINDOW_10;  // Blackout around a release in total minutes (half before, half after)
input bool             News_Flatten_Before     = false;           // Close the position before the release

input group " "
input group "4 - Visuals"
input bool ShowVisuals = true;              // Draw the dashboard, the noise band and the last three sessions of trades

#include "StrategyEngine.mqh"


#include "ExecutionRuntime.mqh"

#include "ChartVisuals.mqh"

//+------------------------------------------------------------------+
int OnInit()
{
   // The chart opens on the timeframe the model is defined on. It is set once, never again:
   // while it differs the terminal reloads the EA, so the second pass falls through.
   if(!MQLInfoInteger(MQL_TESTER) && Period()!=PERIOD_M30) ChartSetSymbolPeriod(0,_Symbol,PERIOD_M30);
   int code = NBMInit();
   if(code == INIT_SUCCEEDED)
      NBMVisualInit();
   return(code);
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   NBMVisualDeinit();
   NBMDeinit();
}

//+------------------------------------------------------------------+
void OnTick()
{
   NBMTick();
   NBMVisualTick();
}

void OnTimer()
{
   NBMTimer();
   NBMVisualTick();
}
//+------------------------------------------------------------------+
