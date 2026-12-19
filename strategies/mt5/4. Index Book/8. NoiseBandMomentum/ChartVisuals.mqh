//+------------------------------------------------------------------+
//| ChartVisuals.mqh - Noise Band Momentum: dashboard, noise band,   |
//| checkpoint ladder and the last three sessions of executions.     |
//|                                                                  |
//|  Everything is derived from the model in force, so the panel and  |
//|  the drawings follow InpModel with no extra inputs beyond         |
//|  ShowVisuals. Only the current session and the two before it are  |
//|  drawn; older history belongs to the trade log, not the chart.    |
//+------------------------------------------------------------------+
#ifndef NBM_CHART_VISUALS
#define NBM_CHART_VISUALS

#define NBMV_ROW_H 16
#define NBMV_PAD_X 8
#define NBMV_PX    12
#define NBMV_PY    24
#define NBMV_PW    322
#define NBMV_HH    32
#define NBMV_ROWS  10

color NBMV_BG      = C'12,14,18';
color NBMV_EDGE    = C'52,68,92';
color NBMV_TITLE   = C'198,216,240';
color NBMV_MUTED   = C'142,160,186';
color NBMV_GOOD    = C'120,210,150';
color NBMV_BAD     = C'214,104,104';
color NBMV_WARN    = C'214,186,112';
color NBMV_INFO    = C'126,186,236';
color NBMV_BAND    = C'74,96,132';
color NBMV_BANDHI  = C'196,132,74';
color NBMV_REF     = C'118,128,148';
//+------------------------------------------------------------------+
//| Panel theme                                                      |
//| DARK is the sleeve default. LIGHT is the dim-light card for pale  |
//| chart backgrounds. One input repaints every panel object.         |
//+------------------------------------------------------------------+
// Panel theme: presentation only. It repaints the dashboard; it never changes a signal,
// an order or a risk value. Read by PanelThemeApply() right before every paint.
enum ENUM_PANEL_THEME {
   PANEL_THEME_DARK  = 0,   // Dark - charcoal card, pale text
   PANEL_THEME_LIGHT = 1    // Dim light - pale card, dark text
};
input group " "
input group "Panel"
input ENUM_PANEL_THEME InpPanelTheme = PANEL_THEME_DARK; // Dashboard theme; display only, never affects signals

color NBMV_SH2  = C'6,6,6';
color NBMV_SH1  = C'12,12,12';
color NBMV_HDR  = C'18,22,28';

void NBMVThemeApply()
{
   bool light = (InpPanelTheme == PANEL_THEME_LIGHT);
   NBMV_SH2   = light ? C'198,204,212' : C'6,6,6';
   NBMV_SH1   = light ? C'214,219,226' : C'12,12,12';
   NBMV_HDR   = light ? C'226,231,238' : C'18,22,28';
   NBMV_BG    = light ? C'246,248,251' : C'12,14,18';
   NBMV_EDGE  = light ? C'150,162,178' : C'52,68,92';
   NBMV_TITLE = light ? C'30,38,50'    : C'198,216,240';
   NBMV_MUTED = light ? C'104,116,134' : C'142,160,186';
   NBMV_GOOD  = light ? C'18,122,86'   : C'120,210,150';
   NBMV_BAD   = light ? C'178,44,44'   : C'214,104,104';
   NBMV_WARN  = light ? C'150,104,14'  : C'214,186,112';
   NBMV_INFO  = light ? C'24,92,150'   : C'126,186,236';
   NBMV_BAND  = light ? C'176,190,208' : C'74,96,132';
   NBMV_BANDHI= light ? C'200,132,74'  : C'196,132,74';
   NBMV_REF   = light ? C'150,160,176' : C'118,128,148';
}


string   nbmVPrefixCache = "";
bool     nbmVCollapsed   = false;
datetime nbmVLastPanel   = 0;
datetime nbmVLastBar     = 0;
bool     nbmVTradeDirty  = true;
ulong    nbmVLastPosId   = 0;           // live position the boxes describe
datetime nbmVLastPosTime = 0;           // ...and its entry time
bool     nbmVPendingDraw = false;       // first draw ran before bars/ATR were ready

string NBMVPrefix()
{
   if(nbmVPrefixCache == "")
      nbmVPrefixCache = "NBM_" + IntegerToString((long)InpMagic) + "_";
   return(nbmVPrefixCache);
}

bool NBMVisualEnabled()
{
   return(ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)));
}

// Panel geometry is measured: rows wrap, then the frame is sized to the text inside it.


// Wrap only when a row would leave the visible chart, never at a fixed column:
// the frame then takes exactly the width of the text that is actually drawn.
// MT5 lays a label out after it paints, so its real ink box only reads back on the next pass.
// Cache the painted size per object and fit the frame from it: the width then converges on what
// is actually drawn, and shrinking then re-expanding the chart returns to the same width.
int PanelPlotW()   // chart pixels the plot actually owns: the price scale is not ours
{
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   if(cw<=0) return(0);
   int res=56; if(_Digits>3) res+=(_Digits-3)*9;
   int pw=cw-res;
   return(pw>40?pw:40);
}
int PanelPlotH()   // chart pixels the plot actually owns: the time scale is not ours
{
   int ch=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS);
   if(ch<=0) return(0);
   int ph=ch-26;
   return(ph>40?ph:40);
}
long PanelInkW[128],PanelInkH[128];
int  PanelInkRight=0,PanelInkBottom=0;
int PanelInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void PanelInkSweep(const string prefix)
{
   PanelInkRight=0; PanelInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=PanelInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){PanelInkW[slot]=w;PanelInkH[slot]=h;} else {w=PanelInkW[slot];h=PanelInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>PanelInkRight) PanelInkRight=(int)(x+w);
      if(y+h>PanelInkBottom) PanelInkBottom=(int)(y+h);
   }
}
int PanelWrapLimit(const int left,const int pad)
{
   int pw=PanelPlotW();
   if(pw<=0) return(300);
   // 320 px caps a long line on a wide chart; on a narrow chart the wrap limit relaxes to the room
   // the plot actually gives the card, so the rows wrap less and never run under the price scale.
   int room=pw-left-6-2*pad;
   int limit=(int)MathMin(320,room);
   return(limit>40?limit:40);
}
int PanelFitWidth(const int left,const int content,const int pad,const int title)
{
   PanelInkSweep(nbmVPrefixCache);
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}
int    nbmVPanelW = 210, nbmVPanelH = 120, nbmVContentW = 0;
bool   nbmVMeasureOk = true;
string nbmVEmitted[];

bool NBMVChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail == "SHD2" || tail == "SHD1" || tail == "BG" || tail == "HDR" || tail == "HAIR" || tail == "TTL" || tail == "BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int NBMVTextWidth(string text, int fs)
{
   if(!nbmVMeasureOk) return -1;
   uint w = 0, h = 0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -fs * 10) || !TextGetSize(text, w, h) || w == 0)
   {
      nbmVMeasureOk = false;
      return -1;
   }
   return PanelDpi((int)w);
}
int NBMVWidth(string text, int fs)
{
   int w = NBMVTextWidth(text, fs);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));
}
string NBMVFitTitle(string full,int maxW)   // keep the header (title + toggle) inside the plot
{
   if(NBMVWidth(full,9)+44<=maxW) return(full);
   int avail=maxW-44;
   if(avail<24) return("");
   string s=full;
   while(StringLen(s)>1 && NBMVWidth(s+"...",9)>avail) s=StringSubstr(s,0,StringLen(s)-1);
   return(s+"...");
}
void NBMVPush(string &lines[], string text)
{
   int size = ArraySize(lines); ArrayResize(lines, size + 1); lines[size] = text;
}
int NBMVWrap(string text, int fs, string &lines[], int indent = 0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines, 0);
   int limit = PanelWrapLimit(NBMV_PX, NBMV_PAD_X) - indent;
   string words[];
   int n = StringSplit(text, (ushort)' ', words);
   if(n <= 0) { NBMVPush(lines, text); return 1; }
   string line = "";
   for(int i = 0; i < n; i++)
   {
      string candidate = (line == "") ? words[i] : line + " " + words[i];
      if(NBMVWidth(candidate, fs) <= limit) { line = candidate; continue; }
      if(line != "") { NBMVPush(lines, line); line = ""; }
      string rest = words[i];
      while(StringLen(rest) > 0)   // a single token wider than the frame is split, never clipped
      {
         int cut = StringLen(rest);
         while(cut > 1 && NBMVWidth(StringSubstr(rest, 0, cut), fs) > limit) cut--;
         NBMVPush(lines, StringSubstr(rest, 0, cut));
         rest = StringSubstr(rest, cut);
      }
   }
   if(line != "") NBMVPush(lines, line);
   if(ArraySize(lines) == 0) NBMVPush(lines, "");
   return ArraySize(lines);
}
int NBMVCapW(string caption, int fs)
{
   return(caption == "" ? 0 : NBMVWidth(caption + "  ", fs));
}
string NBMVFieldMeaning(string field)
{
   if(field=="Model")             return "Active Noise Band model name and chart timeframe.";
   if(field=="Session")           return "Current session window and timezone used by the model.";
   if(field=="Geometry")          return "Checkpoint schedule, bar length and band geometry settings.";
   if(field=="Checkpoint")        return "Current checkpoint clock and the next K-level to be evaluated.";
   if(field=="Levels")            return "Session reference close and current ATR used to build the bands.";
   if(field=="Band")              return "Next checkpoint band multiple in ATR and its upper and lower prices.";
   if(field=="Move")              return "Current session move from reference in ATR versus the next threshold.";
   if(field=="Position")          return "Open position side, volume, entry, stop and open R multiple, or flat state.";
   if(field=="Open PnL")          return "Live unrealized profit or loss on the open position in account currency.";
   if(field=="Risk")              return "Configured risk per trade as a percentage of current account balance.";
   if(field=="State")             return "Current strategy state or the latest entry-blocking reason.";
   if(field=="Hidden rows")       return "Detail rows omitted because the panel did not fit the chart height.";
   if(field=="Session reference") return "Reference price: close of the bar before the model session starts.";
   if(field=="Upper noise band")  return "Upper checkpoint band at reference plus the ATR threshold for this K level.";
   if(field=="Lower noise band")  return "Lower checkpoint band at reference minus the ATR threshold for this K level.";
   if(field=="Checkpoint divider")return "Vertical divider marking a model checkpoint time.";
   if(field=="Trade box")         return "Shaded open and closed trade span from entry to exit or current price.";
   if(field=="Entry line")        return "Trade entry level for the position.";
   if(field=="Fill marker")       return "Arrow marking the trade entry side, time and price.";
   if(field=="Initial stop line") return "Initial protective stop price recorded for the trade.";
   if(field=="Target line")       return "Take-profit price recorded for the trade.";
   return "Noise Band Momentum dashboard value. Current value is shown to the right.";
}
string NBMVFieldTip(string field,string value)
{
   return field + ": " + NBMVFieldMeaning(field) + "\nCurrent: " + value;
}
string NBMVTitleTip(bool collapsed)
{
   return "Noise Band Momentum dashboard: checkpoint clock, session bands, position and risk state.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string NBMVToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int NBMVRow(int x, int y, string key, string caption, string text, int fs, color ink, int step)
{
   int capW = NBMVCapW(caption, fs);
   string tip = NBMVFieldTip(caption, text);
   if(caption != "")
   {
      string cname = NBMVPrefix() + "PANEL_" + key + "_C";
      NBMVText(cname, x, y, caption, fs, NBMV_MUTED);
      ObjectSetString(0, cname, OBJPROP_TOOLTIP, tip);
      nbmVContentW = (int)MathMax(nbmVContentW, capW);
      NBMVPush(nbmVEmitted, cname);
   }
   string lines[];
   int count = NBMVWrap(text, fs, lines, capW);
   for(int i = 0; i < count; i++)
   {
      string name = NBMVPrefix() + "PANEL_" + key + "_" + IntegerToString(i);
      NBMVText(name, x + capW, y, lines[i], fs, ink);
      ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
      nbmVContentW = (int)MathMax(nbmVContentW, capW + NBMVWidth(lines[i], fs));
      NBMVPush(nbmVEmitted, name);
      y += step;
   }
   return y + 2;
}
void NBMVDropRows()
{
   string prefix = NBMVPrefix() + "PANEL_";
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, prefix) != 0 || NBMVChrome(StringSubstr(name, StringLen(prefix)))) continue;
      bool keep = false;
      for(int j = 0; j < ArraySize(nbmVEmitted); j++) if(nbmVEmitted[j] == name) { keep = true; break; }
      if(!keep) ObjectDelete(0, name);
   }
}

int NBMVPanelHeight() { return(nbmVCollapsed ? NBMV_HH : nbmVPanelH); }

void NBMVRectLabel(const string name, const int x, const int y, const int w, const int h,
                   const color bg, const color border)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, (long)bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)border);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 10000);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
}

void NBMVText(const string name, const int x, const int y, const string text,
              const int size, const color ink)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetString(0, name, OBJPROP_FONT, "Segoe UI Semibold");
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 10001);
   if(ObjectGetString(0, name, OBJPROP_TEXT) != text) ObjectSetString(0, name, OBJPROP_TEXT, text);
}

void NBMVLine(const string name, const datetime t0, const double p0,
              const datetime t1, const double p1, const color ink,
              const int width, const ENUM_LINE_STYLE style, const string tip)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_TREND, 0, t0, p0, t1, p1);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, name, 0, t0, p0);
   ObjectMove(0, name, 1, t1, p1);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}

void NBMVBox(const string name, const datetime t0, const double p0,
             const datetime t1, const double p1, const color ink, const string tip)
{
   datetime right = (t1 > t0 ? t1 : t0 + 60);
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, t0, p0, right, p1);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, name, 0, t0, p0);
   ObjectMove(0, name, 1, right, p1);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_FILL, false);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}

void NBMVArrow(const string name, const datetime t, const double p,
               const int code, const color ink, const string tip)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_ARROW, 0, t, p);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, name, 0, t, p);
   ObjectSetInteger(0, name, OBJPROP_ARROWCODE, code);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}

struct NBMVSession
{
   int      ymd;
   datetime start;
   datetime end;
   double   ref;
   double   atr;
   bool     valid;
};

// The scan walks model candles, so it is bounded in days as well as in bars: 20 model days is more
// than three sessions even across a long weekend, and the hard bar cap keeps a future fine-grained
// preset from turning one refresh into a full-history walk.
#define NBMV_SCAN_DAYS 20
#define NBMV_SCAN_BARS 3000

NBMVSession nbmVSessions[];           // newest first, at most three
bool        nbmVSessionsReady = false;

int NBMVStartMinute()
{
   int bar = MathMax(1, g_barMin);
   return((g_openMin / bar) * bar);
}

void NBMVInvalidateSessions()
{
   nbmVSessionsReady = false;
   ArrayResize(nbmVSessions, 0);
}

// The session start bar is the bar whose model-clock minute equals the open rounded down to the model
// candle grid (09:00 for the US H1 model, 09:00 for the DAX M30 model). The reference is the close of
// the bar before it, which is the candle the rule calls close(1 + K).
bool NBMVBuildSessions()
{
   ArrayResize(nbmVSessions, 0);
   int bars = Bars(_Symbol, g_tf);
   if(bars <= 2) return(false);                                        // series still loading
   if(ArraySize(g_atr) < 1 || g_atr[0] == INVALID_HANDLE) return(false);
   if(BarsCalculated(g_atr[0]) <= 0) return(false);                    // ATR still warming up
   if(ClkStampToUtc(TimeCurrent()) <= 0) return(false);                // broker clock not resolved yet
   int startMin = NBMVStartMinute();
   int closeMin = (g_closeMin > startMin ? g_closeMin : startMin + MathMax(1, g_barMin));
   int limit = MathMin(bars - 2, MathMin(NBMV_SCAN_DAYS * (1440 / MathMax(1, g_barMin)), NBMV_SCAN_BARS));
   for(int s = 0; s <= limit; s++)
   {
      datetime t = iTime(_Symbol, g_tf, s);
      if(t <= 0) break;
      datetime utc = ClkStampToUtc(t);
      if(utc <= 0) continue;
      if(NBMClockMinute(utc) != startMin) continue;
      int ymd = NBMClockYmd(utc);
      bool seen = false;
      for(int j = 0; j < ArraySize(nbmVSessions); j++) if(nbmVSessions[j].ymd == ymd) seen = true;
      if(seen) continue;
      NBMVSession ss;
      ss.ymd = ymd;
      ss.start = t;
      ss.end = t + (datetime)((closeMin - startMin) * 60);
      ss.ref = iClose(_Symbol, g_tf, s + 1);
      ss.atr = NBMAtr(0, s + 1);
      ss.valid = (ss.ref > 0.0 && ss.atr > 0.0);
      int size = ArraySize(nbmVSessions);
      ArrayResize(nbmVSessions, size + 1);
      nbmVSessions[size] = ss;
      if(ArraySize(nbmVSessions) >= 3) break;                          // current plus two prior sessions
   }
   return(true);
}

// One scan per candle, not per tick: the cache is invalidated on a new bar and retried only while the
// series or the ATR is still warming up.
int NBMVSessionCache()
{
   if(!nbmVSessionsReady && NBMVBuildSessions())
      nbmVSessionsReady = true;
   return(ArraySize(nbmVSessions));
}

string NBMVClockName() { return(g_clock == NBM_SESSION_EU ? "CET" : "NY"); }

string NBMVHhMm(const int minute) { return(StringFormat("%02d:%02d", minute / 60, minute % 60)); }

void NBMVBand()
{
   int n = NBMVSessionCache();
   datetime now = TimeCurrent();
   int barSec = PeriodSeconds(g_tf);
   if(barSec <= 0) barSec = MathMax(1, g_barMin) * 60;
   for(int i = 0; i < n; i++)
   {
      if(!nbmVSessions[i].valid) continue;
      string tag = IntegerToString(nbmVSessions[i].ymd);
      datetime drawEnd = nbmVSessions[i].end;
      if(drawEnd > now) drawEnd = now;
      if(drawEnd <= nbmVSessions[i].start) continue;
      NBMVLine(NBMVPrefix() + "REF_" + tag, nbmVSessions[i].start, nbmVSessions[i].ref,
               drawEnd, nbmVSessions[i].ref, NBMV_REF, 1, STYLE_DOT,
               NBMVFieldTip("Session reference", StringFormat("close of the bar before %s | %s", NBMVHhMm(NBMVStartMinute()),
                            DoubleToString(nbmVSessions[i].ref, _Digits))));
      for(int k = g_firstK; k <= g_lastK; k++)
      {
         datetime t0 = nbmVSessions[i].start + (datetime)((k - 1) * barSec);
         datetime t1 = nbmVSessions[i].start + (datetime)(k * barSec);
         if(t1 > nbmVSessions[i].end) t1 = nbmVSessions[i].end;
         if(t1 > now) t1 = now;
         if(t1 <= t0) continue;
         double thr = NBMThreshold(k) * nbmVSessions[i].atr;
         double up = nbmVSessions[i].ref + thr;
         double dn = nbmVSessions[i].ref - thr;
         color  ink = (k == g_lastK ? NBMV_BANDHI : NBMV_BAND);
         NBMVLine(NBMVPrefix() + "UP_" + tag + "_" + IntegerToString(k), t0, up, t1, up, ink, 1,
                  STYLE_SOLID, NBMVFieldTip("Upper noise band", StringFormat("K%d | %.2f ATR | %s", k, NBMThreshold(k), DoubleToString(up, _Digits))));
         NBMVLine(NBMVPrefix() + "DN_" + tag + "_" + IntegerToString(k), t0, dn, t1, dn, ink, 1,
                  STYLE_SOLID, NBMVFieldTip("Lower noise band", StringFormat("K%d | %.2f ATR | %s", k, NBMThreshold(k), DoubleToString(dn, _Digits))));
      }
   }
}

void NBMVCheckpoints()
{
   int n = NBMVSessionCache();
   datetime now = TimeCurrent();
   for(int i = 0; i < n; i++)
   {
      if(!nbmVSessions[i].valid) continue;
      string tag = IntegerToString(nbmVSessions[i].ymd);
      for(int k = g_firstK; k <= g_lastK; k++)
      {
         datetime tk = nbmVSessions[i].start + (datetime)(k * g_barMin * 60);
         if(tk > now || tk > nbmVSessions[i].end) continue;
         string ck = NBMVPrefix() + "CK_" + tag + "_" + IntegerToString(k);
         if(ObjectFind(0, ck) < 0)
         {
            ObjectCreate(0, ck, OBJ_VLINE, 0, tk, 0);
            ObjectSetInteger(0, ck, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, ck, OBJPROP_HIDDEN, true);
         }
         ObjectMove(0, ck, 0, tk, 0);
         ObjectSetInteger(0, ck, OBJPROP_COLOR, (long)C'46,56,74');
         ObjectSetInteger(0, ck, OBJPROP_STYLE, STYLE_DOT);
         ObjectSetInteger(0, ck, OBJPROP_WIDTH, 1);
         ObjectSetInteger(0, ck, OBJPROP_BACK, true);
         ObjectSetInteger(0, ck, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
         ObjectSetString(0, ck, OBJPROP_TOOLTIP,
                          NBMVFieldTip("Checkpoint divider", StringFormat("K%d | %s | band %.2f ATR", k,
                                       NBMVHhMm((NBMVStartMinute() + k * g_barMin) % 1440), NBMThreshold(k))));
      }
   }
}

struct NBMVTrade
{
   ulong    id;
   int      side;
   datetime tin;
   datetime tout;
   double   pin;
   double   pout;
   double   sl;
   double   tp;
   double   vol;
   bool     open;
};

int NBMVTradeIndex(NBMVTrade &list[], const ulong id)
{
   for(int i = 0; i < ArraySize(list); i++) if(list[i].id == id) return(i);
   return(-1);
}

int NBMVCollectTrades(NBMVTrade &out[], const datetime floorTime)
{
   ArrayResize(out, 0);
   datetime now = TimeCurrent();
   if(!HistorySelect(floorTime, now + 60)) return(0);   // nothing outside the three-session window
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0) continue;
      if((long)HistoryDealGetInteger(ticket, DEAL_MAGIC) != InpMagic) continue;
      if(HistoryDealGetString(ticket, DEAL_SYMBOL) != _Symbol) continue;
      ulong  id    = (ulong)HistoryDealGetInteger(ticket, DEAL_POSITION_ID);
      long   entry = HistoryDealGetInteger(ticket, DEAL_ENTRY);
      double price = HistoryDealGetDouble(ticket, DEAL_PRICE);
      double vol   = HistoryDealGetDouble(ticket, DEAL_VOLUME);
      datetime t   = (datetime)HistoryDealGetInteger(ticket, DEAL_TIME);
      int side = (HistoryDealGetInteger(ticket, DEAL_TYPE) == DEAL_TYPE_BUY) ? 1 : -1;
      int idx = NBMVTradeIndex(out, id);
      if(entry == DEAL_ENTRY_IN)
      {
         if(idx >= 0) continue;
         NBMVTrade tr;
         tr.id = id; tr.side = side; tr.tin = t; tr.tout = 0;
         tr.pin = price; tr.pout = 0.0; tr.vol = vol; tr.open = true;
         tr.sl = HistoryDealGetDouble(ticket, DEAL_SL);
         tr.tp = HistoryDealGetDouble(ticket, DEAL_TP);
         int size = ArraySize(out);
         ArrayResize(out, size + 1);
         out[size] = tr;
      }
      else if(idx >= 0)
      {
         if(t >= out[idx].tout) { out[idx].tout = t; out[idx].pout = price; }
         out[idx].open = false;
      }
   }
   // Live positions are not in history yet: they are the same structure, still open.
   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0) continue;
      if(!PositionSelectByTicket(ticket)) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      ulong id = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      int idx = NBMVTradeIndex(out, id);
      if(idx >= 0)
      {
         out[idx].open = true;
         out[idx].sl = PositionGetDouble(POSITION_SL);
         out[idx].tp = PositionGetDouble(POSITION_TP);
         continue;
      }
      NBMVTrade tr;
      tr.id = id;
      tr.side = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
      tr.tin = (datetime)PositionGetInteger(POSITION_TIME);
      tr.tout = 0;
      tr.pin = PositionGetDouble(POSITION_PRICE_OPEN);
      tr.pout = 0.0;
      tr.vol = PositionGetDouble(POSITION_VOLUME);
      tr.sl = PositionGetDouble(POSITION_SL);
      tr.tp = PositionGetDouble(POSITION_TP);
      tr.open = true;
      int size = ArraySize(out);
      ArrayResize(out, size + 1);
      out[size] = tr;
   }
   return(ArraySize(out));
}

string NBMVTradeTip(const NBMVTrade &tr, string kind = "Trade box")
{
   string side = (tr.side > 0 ? "LONG" : "SHORT");
   string text = StringFormat("%s %.2f lots @ %s", side, tr.vol, DoubleToString(tr.pin, _Digits));
   if(!tr.open)
   {
      double risk = (tr.sl > 0.0 ? MathAbs(tr.pin - tr.sl) : 0.0);
      double r = (risk > 0.0 ? (tr.pout - tr.pin) * tr.side / risk : 0.0);   // no risk distance, no R
      text += StringFormat(" -> %s | %+.2fR", DoubleToString(tr.pout, _Digits), r);
   }
   else text += " | open";
   return NBMVFieldTip(kind, text);
}

void NBMVTrades()
{
   int sessions = NBMVSessionCache();
   if(sessions <= 0) return;
   datetime floorTime = nbmVSessions[sessions - 1].start;   // oldest of the three sessions drawn
   NBMVTrade list[];
   int n = NBMVCollectTrades(list, floorTime);
   datetime now = TimeCurrent();
   for(int i = 0; i < n; i++)
   {
      if(list[i].tin < floorTime) continue;
      string id = IntegerToString((long)list[i].id);
      color  ink = (list[i].open ? NBMV_INFO : (list[i].pout >= list[i].pin ? NBMV_GOOD : NBMV_BAD));
      datetime tout = (list[i].open ? now : list[i].tout);
      double   pout = (list[i].open ? SymbolInfoDouble(_Symbol, list[i].side > 0 ? SYMBOL_BID : SYMBOL_ASK) : list[i].pout);
      if(pout <= 0.0) pout = list[i].pin;
      NBMVBox(NBMVPrefix() + "BOX_" + id, list[i].tin, list[i].pin, tout, pout, ink, NBMVTradeTip(list[i], "Trade box"));
      NBMVLine(NBMVPrefix() + "EL_" + id, list[i].tin, list[i].pin, tout, list[i].pin, ink, 1, STYLE_DOT,
               NBMVTradeTip(list[i], "Entry line"));
      if(list[i].sl > 0.0)
         NBMVLine(NBMVPrefix() + "SL_" + id, list[i].tin, list[i].sl, tout, list[i].sl, NBMV_BAD, 1, STYLE_DOT,
                  NBMVFieldTip("Initial stop line", DoubleToString(list[i].sl, _Digits)));
      if(list[i].tp > 0.0)
         NBMVLine(NBMVPrefix() + "TP_" + id, list[i].tin, list[i].tp, tout, list[i].tp, NBMV_GOOD, 1, STYLE_DOT,
                  NBMVFieldTip("Target line", DoubleToString(list[i].tp, _Digits)));
      NBMVArrow(NBMVPrefix() + "AR_" + id, list[i].tin, list[i].pin, list[i].side > 0 ? 233 : 234, ink,
                NBMVTradeTip(list[i], "Fill marker"));
   }
}

string NBMVModelTag()
{
   string tf = StringSubstr(EnumToString(g_tf), 7);
   return(g_modelName + " | " + tf);
}

string NBMVSessionTag()
{
   return(StringFormat("%s %s-%s | %dm bars | K%d-K%d", NBMVClockName(), NBMVHhMm(g_openMin), NBMVHhMm(g_closeMin),
                       g_barMin, g_firstK, g_lastK));
}

string NBMVGeometryTag()
{
   string tail = (g_tpR > 0.0 ? StringFormat("TP %.1fR", g_tpR) : "no TP");
   if(g_trailAtr > 0.0) tail += StringFormat(" | trail %.1f AT from %.1fR", g_trailAtr, g_trailStartR);
   if(g_maxBars > 0)    tail += StringFormat(" | %d bars", g_maxBars);
   return(StringFormat("k %.2f | ATR %d | stop %.1f AT | %s", g_k, g_atrPeriod, g_stopAtr, tail));
}

// Clamped checkpoint index for the panel: the next one to be judged, or the last one once the
// window has passed. NBMVWindowOver() tells the two cases apart.
int NBMVNextCheckpoint(const int minute)
{
   int barMin = MathMax(1, g_barMin);
   if(minute < NBMVStartMinute()) return(g_firstK);
   int k = (minute - NBMVStartMinute()) / barMin + 1;
   if(k < g_firstK) k = g_firstK;
   if(k > g_lastK) k = g_lastK;
   return(k);
}

bool NBMVWindowOver(const int minute)
{
   if(minute < NBMVStartMinute()) return(false);
   int k = (minute - NBMVStartMinute()) / MathMax(1, g_barMin) + 1;
   return(k > g_lastK);
}

void NBMVPanel()
{
   NBMVThemeApply();
   string p = NBMVPrefix() + "PANEL_";
   ArrayResize(nbmVEmitted, 0);
   nbmVContentW = 0;
   // Collapsed the card is the title plus the toggle, so its width is the title's. Expanded it
   // starts from the width the previous pass fitted and is re-fitted once the rows are measured.
   int maxW = PanelPlotW();
   maxW = (maxW > 0 ? maxW - NBMV_PX - 6 : 100000);
   string title = NBMVFitTitle("Noise Band Momentum", maxW);
   if(title == "") title = "NBM";
   int titleW = NBMVWidth(title, 9) + 44;
   if(nbmVCollapsed) nbmVPanelW = titleW;
   int height = NBMVPanelHeight();
   NBMVRectLabel(p + "SHD2", NBMV_PX + 5, NBMV_PY + 5, nbmVPanelW, height, NBMV_SH2, NBMV_SH2);
   NBMVRectLabel(p + "SHD1", NBMV_PX + 2, NBMV_PY + 2, nbmVPanelW, height, NBMV_SH1, NBMV_SH1);
   NBMVRectLabel(p + "BG", NBMV_PX, NBMV_PY, nbmVPanelW, height, NBMV_BG, NBMV_EDGE);
   NBMVRectLabel(p + "HDR", NBMV_PX, NBMV_PY, nbmVPanelW, NBMV_HH, NBMV_HDR, NBMV_EDGE);
   NBMVRectLabel(p + "HAIR", NBMV_PX, NBMV_PY + NBMV_HH, nbmVPanelW, 1, NBMV_EDGE, NBMV_EDGE);
   NBMVText(p + "TTL", NBMV_PX + NBMV_PAD_X, NBMV_PY + 7, title, 9, NBMV_TITLE);
   ObjectSetString(0, p + "TTL", OBJPROP_TOOLTIP, NBMVTitleTip(nbmVCollapsed));

   string button = p + "BTN";
   if(ObjectFind(0, button) < 0)
   {
      ObjectCreate(0, button, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, button, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, button, OBJPROP_HIDDEN, true);
      ObjectSetString(0, button, OBJPROP_FONT, "Segoe UI Semibold");
   }
   ObjectSetInteger(0, button, OBJPROP_XDISTANCE, NBMV_PX + nbmVPanelW - 28);
   ObjectSetInteger(0, button, OBJPROP_YDISTANCE, NBMV_PY + 4);
   ObjectSetInteger(0, button, OBJPROP_XSIZE, 22);
   ObjectSetInteger(0, button, OBJPROP_YSIZE, 18);
   ObjectSetInteger(0, button, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, button, OBJPROP_COLOR, (long)NBMV_TITLE);
   ObjectSetInteger(0, button, OBJPROP_BGCOLOR, (long)NBMV_HDR);
   ObjectSetInteger(0, button, OBJPROP_BORDER_COLOR, (long)NBMV_EDGE);
   ObjectSetInteger(0, button, OBJPROP_ZORDER, 10002);
   ObjectSetString(0, button, OBJPROP_TEXT, nbmVCollapsed ? "+" : "-");
   ObjectSetString(0, button, OBJPROP_TOOLTIP, NBMVToggleTip(nbmVCollapsed));
   if(nbmVCollapsed)
   {
      NBMVDropRows();
      return;
   }

   datetime now = TimeCurrent();
   datetime utc = ClkStampToUtc(now);
   int minute = (utc > 0 ? NBMClockMinute(utc) : -1);
   int ymd    = (utc > 0 ? NBMClockYmd(utc) : 0);
   int nextK  = NBMVNextCheckpoint(minute);

   int sessions = NBMVSessionCache();
   double ref = 0.0, atr = 0.0;
   if(sessions > 0 && nbmVSessions[0].valid) { ref = nbmVSessions[0].ref; atr = nbmVSessions[0].atr; }
   double close = iClose(_Symbol, g_tf, 0);
   if(close <= 0.0) close = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double move = (atr > 0.0 && ref > 0.0 ? (close - ref) / atr : 0.0);
   double thr  = (atr > 0.0 ? NBMThreshold(nextK) * atr : 0.0);

   string dayKey = NBMStateKey(_Symbol, "day");
   bool tradedToday = (ymd > 0 && GlobalVariableCheck(dayKey) && (int)GlobalVariableGet(dayKey) == ymd);
   bool inTrade = false;
   double livePnl = 0.0, liveEntry = 0.0, liveSl = 0.0, liveVol = 0.0;
   int    liveSide = 0;
   if(PositionSelect(_Symbol) && PositionGetInteger(POSITION_MAGIC) == InpMagic)
   {
      inTrade  = true;
      livePnl  = PositionGetDouble(POSITION_PROFIT);
      liveEntry= PositionGetDouble(POSITION_PRICE_OPEN);
      liveSl   = PositionGetDouble(POSITION_SL);
      liveVol  = PositionGetDouble(POSITION_VOLUME);
      liveSide = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   }

   string state = "WAITING";
   color  stateInk = NBMV_MUTED;
   if(inTrade)                                   { state = "IN TRADE";            stateInk = NBMV_INFO; }
   else if(NewsGuardEntryBlocked())              { state = "NEWS BLACKOUT";       stateInk = NBMV_WARN; }
   else if(tradedToday)                          { state = "DONE FOR TODAY";      stateInk = NBMV_MUTED; }
   else if(minute < NBMVStartMinute())           { state = "PRE-SESSION";         stateInk = NBMV_MUTED; }
   else if(minute >= g_closeMin)                 { state = "SESSION CLOSED";      stateInk = NBMV_MUTED; }
   else if(NBMVWindowOver(minute))                { state = "WINDOW OVER";         stateInk = NBMV_MUTED; }
   else if(nextK >= g_firstK && nextK <= g_lastK){ state = "ARMED FOR K" + IntegerToString(nextK); stateInk = NBMV_GOOD; }

   string caps[NBMV_ROWS];
   string rows[NBMV_ROWS];
   color  inks[NBMV_ROWS];
   caps[0] = "Model"; rows[0] = NBMVModelTag();
   inks[0] = NBMV_TITLE;
   caps[1] = "Session"; rows[1] = NBMVSessionTag();
   inks[1] = NBMV_MUTED;
   caps[2] = "Geometry"; rows[2] = NBMVGeometryTag();
   inks[2] = NBMV_MUTED;
   caps[3] = "Checkpoint";
   rows[3] = (minute < 0 ? "Clock unavailable"
              : (NBMVWindowOver(minute) ? StringFormat("%s %s | window over", NBMVClockName(), NBMVHhMm(minute))
                                        : StringFormat("%s %s | next K%d at %s", NBMVClockName(), NBMVHhMm(minute),
                                                       nextK, NBMVHhMm((NBMVStartMinute() + nextK * g_barMin) % 1440))));
   inks[3] = NBMV_INFO;
   caps[4] = "Levels";
   rows[4] = StringFormat("Ref %s | ATR %s", (ref > 0.0 ? DoubleToString(ref, _Digits) : "--"),
                          (atr > 0.0 ? DoubleToString(atr, _Digits) : "--"));
   inks[4] = NBMV_MUTED;
   caps[5] = "Band";
   rows[5] = (thr > 0.0 ? StringFormat("K%d %.2f AT | %s / %s", nextK, NBMThreshold(nextK),
                                      DoubleToString(ref + thr, _Digits), DoubleToString(ref - thr, _Digits)) : "Not built yet");
   inks[5] = NBMV_BANDHI;
   caps[6] = "Move";
   rows[6] = (atr > 0.0 ? StringFormat("%+.2f ATR | K%d threshold %.2f ATR", move, nextK, NBMThreshold(nextK)) : "N/A");
   inks[6] = (atr > 0.0 && MathAbs(move) > NBMThreshold(nextK) ? NBMV_WARN : NBMV_MUTED);

   string posText = "Flat | no position";
   color  posInk = NBMV_MUTED;
   if(inTrade)
   {
      double liveRisk = (liveSl > 0.0 ? MathAbs(liveEntry - liveSl) : 0.0);
      double openR = (liveRisk > 0.0 ? (close - liveEntry) * liveSide / liveRisk : 0.0);
      posText = StringFormat("%s %.2f @ %s | SL %s | %+.2fR", (liveSide > 0 ? "LONG" : "SHORT"), liveVol,
                             DoubleToString(liveEntry, _Digits),
                             (liveSl > 0.0 ? DoubleToString(liveSl, _Digits) : "--"), openR);
      posInk = (livePnl >= 0.0 ? NBMV_GOOD : NBMV_BAD);
   }
   caps[7] = "Position";
   rows[7] = posText;
   inks[7] = posInk;
   caps[8] = (inTrade ? "Open PnL" : "Risk");
   rows[8] = (inTrade
              ? StringFormat("%+.2f %s", livePnl, AccountInfoString(ACCOUNT_CURRENCY))
              : StringFormat("%.2f%% of %s %s", InpRiskPercent,
                             DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2), AccountInfoString(ACCOUNT_CURRENCY)));
   inks[8] = (inTrade ? posInk : NBMV_MUTED);
   caps[9] = "State";
   rows[9] = state;
   inks[9] = stateInk;

   int step = PanelDpi(17), floorStep = PanelDpi(11);
   int plotH = PanelPlotH();
   int maxH = (plotH > 0 ? plotH - NBMV_PY - 6 : 0);
   int pri[NBMV_ROWS] = {3,4,2,9,7,8,6,10,9,10};
   int rc = NBMV_ROWS, dropped = 0;
   string hidden = "";
   while(rc > 0)
   {
      int lines = 0;
      for(int r = 0; r < rc; r++) { string tmp[]; lines += NBMVWrap(rows[r], 8, tmp, NBMVCapW(caps[r], 8)); }
      if(dropped > 0) lines++;
      int need = 38 + lines * step + (rc + (dropped > 0 ? 1 : 0)) * 2;
      if(maxH <= 0 || need <= maxH) break;
      if(step > floorStep) { step--; continue; }
      int lo = 0;
      for(int r = 1; r < rc; r++) if(pri[r] < pri[lo]) lo = r;
      hidden += (hidden == "" ? "" : "; ") + caps[lo] + " " + rows[lo];
      for(int r = lo; r < rc - 1; r++) { caps[r] = caps[r+1]; rows[r] = rows[r+1]; inks[r] = inks[r+1]; pri[r] = pri[r+1]; }
      rc--; dropped++;
   }
   int y = NBMV_PY + NBMV_HH + 4;
   for(int r = 0; r < rc; r++)
      y = NBMVRow(NBMV_PX + NBMV_PAD_X, y, "R" + IntegerToString(r), caps[r], rows[r], 8, inks[r], step);
   if(dropped > 0)
   {
      y = NBMVRow(NBMV_PX + NBMV_PAD_X, y, "MORE", "", StringFormat("... +%d hidden", dropped), 8, NBMV_MUTED, step);
      if(ObjectFind(0, p + "PANEL_MORE_0") >= 0) ObjectSetString(0, p + "PANEL_MORE_0", OBJPROP_TOOLTIP,
         NBMVFieldTip("Hidden rows", IntegerToString(dropped) + " rows | " + hidden));
   }
   nbmVPanelH = (rc == 0 ? NBMV_HH : y - NBMV_PY + 2);
   nbmVPanelW = (int)PanelFitWidth(NBMV_PX, nbmVContentW, NBMV_PAD_X, titleW);
   // Frame last: the rects must carry the size the wrapped text just asked for.
   int finalH = NBMVPanelHeight();
   int plotB = PanelPlotH() - 4;
   if(plotB > 0 && NBMV_PY + finalH > plotB) finalH = plotB - NBMV_PY;
   if(finalH < NBMV_HH) finalH = NBMV_HH;
   NBMVRectLabel(p + "SHD2", NBMV_PX + 5, NBMV_PY + 5, nbmVPanelW, finalH, NBMV_SH2, NBMV_SH2);
   NBMVRectLabel(p + "SHD1", NBMV_PX + 2, NBMV_PY + 2, nbmVPanelW, finalH, NBMV_SH1, NBMV_SH1);
   NBMVRectLabel(p + "BG", NBMV_PX, NBMV_PY, nbmVPanelW, finalH, NBMV_BG, NBMV_EDGE);
   NBMVRectLabel(p + "HDR", NBMV_PX, NBMV_PY, nbmVPanelW, NBMV_HH, NBMV_HDR, NBMV_EDGE);
   NBMVRectLabel(p + "HAIR", NBMV_PX, NBMV_PY + NBMV_HH, nbmVPanelW, 1, NBMV_EDGE, NBMV_EDGE);
   ObjectSetInteger(0, button, OBJPROP_XDISTANCE, NBMV_PX + nbmVPanelW - 28);
   NBMVDropRows();
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(!NBMVisualEnabled()) return;
   if(id == CHARTEVENT_CHART_CHANGE)
   {
      nbmVLastPanel = 0;
      NBMVPanel();
      ChartRedraw(0);
      return;
   }
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == NBMVPrefix() + "PANEL_BTN")
   {
      ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
      nbmVCollapsed = !nbmVCollapsed;
      NBMVPanel();
      ChartRedraw(0);
   }
}

//+------------------------------------------------------------------+
//| Lifecycle                                                        |
//+------------------------------------------------------------------+
// The owned position opened or closed between two candles. Only this symbol and magic are watched,
// so another EA's fills never trigger a history query here.
bool NBMVTradeSignatureChanged()
{
   ulong posId = 0;
   datetime posTime = 0;
   if(PositionSelect(_Symbol) && PositionGetInteger(POSITION_MAGIC) == InpMagic)
   {
      posId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      posTime = (datetime)PositionGetInteger(POSITION_TIME);
   }
   bool changed = (posId != nbmVLastPosId || posTime != nbmVLastPosTime);
   nbmVLastPosId = posId;
   nbmVLastPosTime = posTime;
   return(changed);
}

// A new candle re-derives everything and rebuilds every object from scratch, so a session that has
// just left the three-session window cannot leave its band, checkpoints or trade boxes behind.
void NBMVRedraw()
{
   ObjectsDeleteAll(0, NBMVPrefix());
   NBMVBand();
   NBMVCheckpoints();
   NBMVTrades();
}

void NBMVisualInit()
{
   nbmVCollapsed = false;
   nbmVLastBar = 0;
   nbmVLastPanel = 0;
   nbmVTradeDirty = true;
   nbmVLastPosId = 0;
   nbmVLastPosTime = 0;
   NBMVInvalidateSessions();
   ObjectsDeleteAll(0, NBMVPrefix());   // a crashed earlier run may have left objects behind
   if(!NBMVisualEnabled()) return;
   NBMVBand();
   NBMVCheckpoints();
   NBMVTrades();
   NBMVPanel();
   nbmVPendingDraw = !nbmVSessionsReady;   // history still loading: try again on the next second
   ChartRedraw(0);
}

void NBMVisualDeinit()
{
   ObjectsDeleteAll(0, NBMVPrefix());
   NBMVInvalidateSessions();
   nbmVTradeDirty = true;
   ChartRedraw(0);
}

void NBMVisualTick()
{
   if(!NBMVisualEnabled()) return;
   if(ArraySize(g_atr) < 1 || g_atr[0] == INVALID_HANDLE) return;
   datetime now = TimeCurrent();
   static int lastPW=-1,lastPH=-1;
   int pw=PanelPlotW(),ph=PanelPlotH();
   if(pw!=lastPW || ph!=lastPH){lastPW=pw;lastPH=ph;nbmVLastPanel=0;}
   if(now == nbmVLastPanel) return;         // the panel moves once a second, not on every tick
   nbmVLastPanel = now;
   bool posChanged = NBMVTradeSignatureChanged();
   datetime bar = iTime(_Symbol, g_tf, 0);
   if(bar > 0 && bar != nbmVLastBar)        // 0 = the model series is not loaded yet; pending draw retries
   {
      nbmVLastBar = bar;
      NBMVInvalidateSessions();             // one session scan per candle
      nbmVTradeDirty = true;
      NBMVRedraw();
      nbmVTradeDirty = false;
      nbmVPendingDraw = !nbmVSessionsReady;
   }
   else if(posChanged || nbmVTradeDirty)
   {
      NBMVTrades();                        // the only place HistorySelect runs, and only on a change
      nbmVTradeDirty = false;
   }
   if(nbmVPendingDraw && NBMVSessionCache() > 0)
   {
      nbmVPendingDraw = false;
      NBMVRedraw();
      nbmVTradeDirty = false;
   }
   NBMVPanel();
   ChartRedraw(0);
}

#endif // NBM_CHART_VISUALS
