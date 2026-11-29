//+------------------------------------------------------------------+
//| RoboquantNoise.mq5 - Strategy 2, Noise-Band Intraday Momentum     |
//| 1:1 port of roboquant/strategies/noise_band.py (MNQ -> any sym)   |
//|                                                                   |
//| Clock: MqlTick time is broker server wall time.  ICMarketsSC runs  |
//|       7 h ahead of New York, so ET = TimeCurrent() - 7h.  Both     |
//|       clocks change DST on the same date, so the offset is fixed.  |
//| Bars:  MT5 M1 bars are open-labelled, the same convention the .rq  |
//|       source uses, so gates compare the bar's own open label.      |
//+------------------------------------------------------------------+
#property strict
#include <Trade\Trade.mqh>

input int    InpLookbackSessions = 60;      // sigma lookback (sessions)
input int    InpEntryStartHHMM   = 1000;
input int    InpEntryEndHHMM     = 1530;
input int    InpFlatHHMM         = 1555;
input int    InpCheckMinutes     = 30;      // signal grid
input double InpQty              = 50.0;    // lots
input double InpMaxLossUSD       = 900.0;   // USD hard stop (gross, per position)
input double InpTrailPts         = 6.0;
input double InpTrailTriggerPts  = 0.0;
input int    InpExitMode         = 2;
input bool   InpVwapFilter       = true;
input bool   InpAllowLong        = true;
input bool   InpAllowShort       = true;
input bool   InpExitAtSessionEnd = false;
input int    InpSkipDate1        = 20230106;
input int    InpSkipDate2        = 20230517;
input int    InpSkipDate3        = 0;
input string InpLogName          = "RoboquantNoise_trades.csv";

#define SERVER_MINUS_NY 7      // hours
#define SLOTS 1440

CTrade  trade;
int     g_slot_sigma = -99999999;   // ET date (yyyymmdd) the sigma table was built for
double  g_sigma[SLOTS];
bool    g_sigma_ok[SLOTS];
bool    g_sigma_ready = false;

int     g_day = 0;                  // ET date stamp of the open session
bool    g_opened = false;
bool    g_archived = false;
int     g_session = 0;
double  g_open_px = 0.0;
double  g_prior_close = 0.0;
double  g_pv = 0.0;
double  g_vol = 0.0;
int     g_last_slot = -1;
bool    g_traded_today = false;

int     g_pos_side = 0;             // 0 flat, +1 long, -1 short
double  g_pos_qty = 0.0;
double  g_entry_px = 0.0;
datetime g_entry_t = 0;
double  g_armed_stop = 0.0;
bool    g_trail_active = false;
double  g_trail_best = 0.0;
string  g_reason = "";

double  g_mult = 1.0;               // account currency per 1.0 price point per lot
double  g_tick = 0.01;
int     g_digits = 2;

//+------------------------------------------------------------------+
datetime EtNow()
  {
   return (TimeCurrent() - SERVER_MINUS_NY * 3600);
  }

int Hhmm(datetime et)
  {
   MqlDateTime s;
   TimeToStruct(et, s);
   return (s.hour * 100 + s.minute);
  }

int DayStamp(datetime et)
  {
   MqlDateTime s;
   TimeToStruct(et, s);
   return (s.year * 10000 + s.month * 100 + s.day);
  }

datetime DayStart(datetime et)
  {
   MqlDateTime s;
   TimeToStruct(et, s);
   s.hour = 0; s.min = 0; s.sec = 0;
   return (StructToTime(s));
  }

//+------------------------------------------------------------------+
//| sigma[slot] = mean over the prior N sessions of                  |
//|   |bar open - session open| / session open                       |
//+------------------------------------------------------------------+
bool BuildSigma(datetime etSessionDay)
  {
   int key = DayStamp(etSessionDay);
   if(g_slot_sigma == key && g_sigma_ready)
      return (true);
   ArrayInitialize(g_sigma, 0.0);
   ArrayInitialize(g_sigma_ok, false);
   double sum[];
   int    cnt[];
   ArrayResize(sum, SLOTS);
   ArrayResize(cnt, SLOTS);
   ArrayInitialize(sum, 0.0);
   ArrayInitialize(cnt, 0);

   int used = 0;
   datetime probe = DayStart(etSessionDay) - 86400;
   int guard = 0;
   MqlRates r[];
   while(used < InpLookbackSessions && guard < 200)
     {
      guard++;
      MqlDateTime s;
      TimeToStruct(probe, s);
      int dow = s.day_of_week;
      if(dow == 0 || dow == 6)
        {
         probe -= 86400;
         continue;
        }
      datetime d0 = probe;
      datetime d1 = probe + 86400 - 1;
      int n = CopyRates(_Symbol, PERIOD_M1, d0, d1, r);
      if(n > 0)
        {
         // first bar stamped at/after 09:30
         int first = -1;
         for(int i = 0; i < n; i++)
           {
            MqlDateTime b;
            TimeToStruct(r[i].time, b);
            if(b.hour * 60 + b.min >= 570)
              {
               first = i;
               break;
              }
           }
         if(first >= 0)
           {
            double session_open = r[first].open;
            if(session_open > 0.0)
              {
               for(int i = first; i < n; i++)
                 {
                  MqlDateTime b;
                  TimeToStruct(r[i].time, b);
                  int mins = b.hour * 60 + b.min;
                  if(mins >= 960)
                     break;
                  double v = MathAbs(r[i].open - session_open) / session_open;
                  sum[mins] += v;
                  cnt[mins] += 1;
                 }
               used++;
              }
           }
        }
      probe -= 86400;
     }
   for(int m = 0; m < SLOTS; m++)
     {
      if(cnt[m] > 0)
        {
         g_sigma[m] = sum[m] / (double)cnt[m];
         g_sigma_ok[m] = true;
        }
     }
   g_slot_sigma = key;
   g_sigma_ready = (used > 0);
   return (g_sigma_ready);
  }

//+------------------------------------------------------------------+
double PriorClose(datetime etSessionDay)
  {
   // close of the M1 bar whose open label is 09:28 (prior_lag_min = 2)
   datetime t = DayStart(etSessionDay) + 9 * 3600 + 28 * 60;
   MqlRates r[];
   if(CopyRates(_Symbol, PERIOD_M1, t, t, r) == 1)
      return (r[0].close);
   return (0.0);
  }

//+------------------------------------------------------------------+
void LogTrade(string side, double qty, datetime et_in, double in_px,
              datetime et_out, double out_px, double pnl, string reason)
  {
   int h = FileOpen(InpLogName, FILE_WRITE | FILE_READ | FILE_CSV | FILE_ANSI, ',');
   if(h == INVALID_HANDLE)
      return;
   FileSeek(h, 0, SEEK_END);
   if(FileTell(h) == 0)
      FileWrite(h, "side", "qty", "entry_et", "entry_px", "exit_et", "exit_px",
                "pnl", "reason");
   FileWrite(h, side, DoubleToString(qty, 2), TimeToString(et_in, TIME_DATE | TIME_SECONDS),
             DoubleToString(in_px, g_digits), TimeToString(et_out, TIME_DATE | TIME_SECONDS),
             DoubleToString(out_px, g_digits), DoubleToString(pnl, 2), reason);
   FileClose(h);
  }

//+------------------------------------------------------------------+
void ResetSession()
  {
   g_opened = false;
   g_archived = false;
   g_traded_today = false;
   g_pv = 0.0;
   g_vol = 0.0;
   g_last_slot = -1;
   g_armed_stop = 0.0;
   g_trail_active = false;
   g_trail_best = 0.0;
  }

//+------------------------------------------------------------------+
void SyncPosition()
  {
   if(!PositionSelect(_Symbol))
     {
      if(g_pos_side != 0)
        {
         g_pos_side = 0;
         g_pos_qty = 0.0;
         g_armed_stop = 0.0;
         g_trail_active = false;
         g_trail_best = 0.0;
        }
      return;
     }
  }

//+------------------------------------------------------------------+
void OpenTrade(int side, double price)
  {
   double lots = InpQty;
   if(lots <= 0.0)
      return;
   bool ok = (side > 0) ? trade.Buy(lots, _Symbol) : trade.Sell(lots, _Symbol);
   if(!ok)
     {
      Print("order failed ", trade.ResultRetcode(), " ", trade.ResultRetcodeDescription());
      return;
     }
   g_pos_side = side;
   g_pos_qty = lots;
   g_entry_px = price;
   g_entry_t = EtNow();
   g_traded_today = true;
   double cap = (InpMaxLossUSD > 0.0)
                ? (InpMaxLossUSD / MathMax(1.0, lots)) / MathMax(g_mult, 1e-9) : 0.0;
   g_armed_stop = (side > 0) ? (price - cap) : (price + cap);
   if(cap <= 0.0)
      g_armed_stop = 0.0;
   g_trail_active = false;
   g_trail_best = 0.0;
   g_reason = "signal";
  }

//+------------------------------------------------------------------+
void CloseTrade(double price, string reason)
  {
   if(g_pos_side == 0)
      return;
   if(!trade.PositionClose(_Symbol))
     {
      Print("close failed ", trade.ResultRetcode(), " ", trade.ResultRetcodeDescription());
      return;
     }
   double pnl = (price - g_entry_px) * (double)g_pos_side * g_pos_qty * g_mult;
   LogTrade((g_pos_side > 0 ? "LONG" : "SHORT"), g_pos_qty, g_entry_t, g_entry_px,
            EtNow(), price, pnl, reason);
   g_pos_side = 0;
   g_pos_qty = 0.0;
   g_armed_stop = 0.0;
   g_trail_active = false;
   g_trail_best = 0.0;
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   g_mult   = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   if(g_mult <= 0.0)
      g_mult = 1.0;
   g_tick   = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   g_digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   if(g_tick <= 0.0)
      g_tick = MathPow(10, -g_digits);
   trade.SetExpertMagicNumber(20260101);
   trade.SetDeviationInPoints(50);
   trade.SetTypeFillingBySymbol(_Symbol);
   g_sigma_ready = false;
   g_slot_sigma = -99999999;
   return (INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   if(g_pos_side != 0)
      CloseTrade(SymbolInfoDouble(_Symbol, g_pos_side > 0 ? SYMBOL_BID : SYMBOL_ASK),
                 "deinit");
  }

//+------------------------------------------------------------------+
void OnTick()
  {
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      return;
   datetime et = EtNow();
   int hhmm = Hhmm(et);
   int day  = DayStamp(et);
   double price = (g_pos_side < 0) ? tick.ask : tick.bid;   // exit side aware
   if(g_pos_side == 0)
      price = (tick.bid + tick.ask) / 2.0;                   // mid for signals

   SyncPosition();

   if(g_opened && !g_archived && hhmm >= 1600)
     {
      g_session++;
      g_archived = true;
     }

   if(hhmm >= 930 && hhmm < 1600 && (day != g_day || !g_opened))
     {
      g_day = day;
      ResetSession();
      g_open_px = price;
      g_prior_close = PriorClose(et);
      if(g_prior_close <= 0.0)
         g_prior_close = price;
      BuildSigma(et);
      g_opened = true;
     }

   if(!g_opened || g_archived)
     {
      if(hhmm >= InpFlatHHMM && InpExitAtSessionEnd && g_pos_side != 0)
         CloseTrade(price, "session_flat");
      return;
     }

   bool skip_day = (day == InpSkipDate1 || day == InpSkipDate2 || day == InpSkipDate3);

   double size = (double)tick.volume;
   if(size <= 0.0)
      size = 1.0;
   g_pv += price * size;
   g_vol += size;
   if(g_vol <= 0.0)
      return;
   double vwap = g_pv / g_vol;

   // ---- trail (exit_mode 2) -------------------------------------
   if(InpExitMode == 2 && g_pos_side != 0)
     {
      double trig = MathMax(0.0, InpTrailTriggerPts);
      double dist = MathMax(0.01, InpTrailPts);
      double ep = g_entry_px;
      if(g_pos_side > 0)
        {
         if(!g_trail_active)
           {
            if(price >= ep + trig)
              {
               g_trail_active = true;
               g_trail_best = price;
               g_armed_stop = price - dist;
              }
           }
         else
           {
            if(price > g_trail_best)
               g_trail_best = price;
            double lvl = g_trail_best - dist;
            if(g_armed_stop <= 0.0)
               g_armed_stop = lvl;
            else if(lvl > g_armed_stop)
               g_armed_stop = lvl;
            double cap = ep - (InpMaxLossUSD / MathMax(1.0, g_pos_qty)) / MathMax(g_mult, 1e-9);
            if(InpMaxLossUSD > 0.0 && cap > 0.0 && g_armed_stop < cap)
               g_armed_stop = cap;
           }
        }
      else
        {
         if(!g_trail_active)
           {
            if(price <= ep - trig)
              {
               g_trail_active = true;
               g_trail_best = price;
               g_armed_stop = price + dist;
              }
           }
         else
           {
            if(price < g_trail_best)
               g_trail_best = price;
            double lvl = g_trail_best + dist;
            if(g_armed_stop <= 0.0)
               g_armed_stop = lvl;
            else if(lvl < g_armed_stop)
               g_armed_stop = lvl;
            double cap = ep + (InpMaxLossUSD / MathMax(1.0, g_pos_qty)) / MathMax(g_mult, 1e-9);
            if(InpMaxLossUSD > 0.0 && cap > 0.0 && g_armed_stop > cap)
               g_armed_stop = cap;
           }
        }
     }

   // ---- stop ----------------------------------------------------
   if(g_pos_side != 0 && g_armed_stop > 0.0)
     {
      bool hit = (g_pos_side > 0) ? (price <= g_armed_stop) : (price >= g_armed_stop);
      if(hit)
        {
         CloseTrade(price, "stop");
         return;
        }
     }

   // ---- session-end flat ----------------------------------------
   if(hhmm >= InpFlatHHMM && InpExitAtSessionEnd)
     {
      if(g_pos_side != 0)
         CloseTrade(price, "flat");
      return;
     }

   // ---- signal --------------------------------------------------
   int mins = (hhmm / 100) * 60 + (hhmm % 100);
   if(mins >= SLOTS || mins == g_last_slot)
      return;
   g_last_slot = mins;

   int slot = mins;
   if(!g_sigma_ok[slot])
      return;
   double sigma = g_sigma[slot];
   if(!MathIsValidNumber(sigma) || sigma <= 0.0)
      return;

   double band_up = MathMax(g_open_px, g_prior_close) * (1.0 + sigma);
   double band_dn = MathMin(g_open_px, g_prior_close) * (1.0 - sigma);

   bool in_window = (hhmm >= InpEntryStartHHMM && hhmm <= InpEntryEndHHMM);
   bool on_grid   = ((hhmm % 100) % MathMax(1, InpCheckMinutes)) == 0;
   if(!(in_window && on_grid) || g_pos_side != 0 || g_traded_today || skip_day)
      return;

   bool long_ok  = (price > band_up) && (!InpVwapFilter || price > vwap);
   bool short_ok = (price < band_dn) && (!InpVwapFilter || price < vwap);
   if(!InpAllowLong)
      long_ok = false;
   if(!InpAllowShort)
      short_ok = false;

   if(long_ok)
      OpenTrade(1, price);
   else if(short_ok)
      OpenTrade(-1, price);
  }
//+------------------------------------------------------------------+
