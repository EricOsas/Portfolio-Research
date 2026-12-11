//+------------------------------------------------------------------+
//|                                                 ChartVisuals.mqh |
//|                        OpenDrive — Visual Engine & HUD Dashboard |
//+------------------------------------------------------------------+
#ifndef OPENDRIVE_CHART_VISUALS
#define OPENDRIVE_CHART_VISUALS

const string ODPFX = "ODP_";
const int    OD_PX = 10, OD_PY = 20, OD_PW = 210, OD_PH = 220, OD_HH = 32;
// Panel geometry is measured: rows wrap, then the frame is sized to the text inside it.
const int    PANEL_PAD = 9;

// Wrap only when a row would leave the visible chart, never at a fixed column:
// the frame then takes exactly the width of the text that is actually drawn.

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

color CLR_SHADOW2      = C'6,6,6';
color CLR_SHADOW1      = C'12,12,12';
color CLR_PANEL_BG     = C'18,22,28';
color CLR_PANEL_CARD   = clrBlack;
color CLR_PANEL_BORDER = C'52,68,92';
color CLR_TEXT_TITLE   = C'239,159,39';
color CLR_TEXT_BODY    = C'190,210,236';
color CLR_TEXT_MUTED   = C'140,158,185';
color CLR_TEXT_POS     = C'93,202,165';
color CLR_TEXT_NEG     = C'226,75,74';
color CLR_TEXT_WARN    = C'214,186,112';
color CLR_TEXT_INFO    = C'126,186,236';

void PanelThemeApply()
{
   bool light = (InpPanelTheme == PANEL_THEME_LIGHT);
   CLR_SHADOW2      = light ? C'198,204,212' : C'6,6,6';
   CLR_SHADOW1      = light ? C'214,219,226' : C'12,12,12';
   CLR_PANEL_BG     = light ? C'226,231,238' : C'18,22,28';
   CLR_PANEL_CARD   = light ? C'246,248,251' : clrBlack;
   CLR_PANEL_BORDER = light ? C'150,162,178' : C'52,68,92';
   CLR_TEXT_TITLE   = light ? C'150,86,10'   : C'239,159,39';
   CLR_TEXT_BODY    = light ? C'38,46,58'    : C'190,210,236';
   CLR_TEXT_MUTED   = light ? C'104,116,134' : C'140,158,185';
   CLR_TEXT_POS     = light ? C'18,122,86'   : C'93,202,165';
   CLR_TEXT_NEG     = light ? C'178,44,44'   : C'226,75,74';
   CLR_TEXT_WARN    = light ? C'150,104,14'  : C'214,186,112';
   CLR_TEXT_INFO    = light ? C'24,92,150'   : C'126,186,236';
}
int PanelWrapLimit(const int left,const int pad)
{
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   if(cw<=0) return(300);
   // 60% of the chart keeps one long status line from stretching the panel over most of it.
   return((int)MathMax(200,(int)MathMin(cw*3/5,320)));
}
int PanelFitWidth(const int left,const int content,const int pad,const int title)
{
   int want=(int)MathMax(title,content+2*pad);
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   if(cw<=0) return(want);
   return((int)MathMax(160,(int)MathMin(want,(int)MathMin(cw-left-12,cw*3/5+2*pad))));
}

int    g_panelW = OD_PW, g_panelH = OD_PH, g_panelContentW = 0;
bool   g_panelMeasureOk = true;
string g_panelEmitted[];

bool g_panelCollapsed     = false;
bool g_panelRestack       = false;
bool g_chartConfigured    = false;
long g_origForeground     = 0;
long g_origObjectEvents   = 0;
string g_lastStatusText   = "waiting";

//+------------------------------------------------------------------+
//| Panel Primitive: Flat Rectangle Label                            |
//+------------------------------------------------------------------+
void OD_Rect(string name, int x, int y, int w, int h, color bg, color bdr)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
   }
   ObjectSetInteger(0, name, OBJPROP_ZORDER,       10000);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,    x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,    y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,        w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,        h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      (long)bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR,        (long)bdr);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE,  BORDER_FLAT);
}

//+------------------------------------------------------------------+
//| Panel Primitive: Typography Label                                |
//+------------------------------------------------------------------+
void OD_Lbl(string name, int x, int y, string text, int fs, color clr)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
      ObjectSetString(0,  name, OBJPROP_FONT,       "Segoe UI Semibold");
   }
   ObjectSetInteger(0, name, OBJPROP_ZORDER,       10001);
   if((int)ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x) ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if((int)ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y) ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if((int)ObjectGetInteger(0, name, OBJPROP_FONTSIZE)  != fs) ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fs);
   if(ObjectGetInteger(0, name, OBJPROP_COLOR) != (long)clr) ObjectSetInteger(0, name, OBJPROP_COLOR, (long)clr);
   if(ObjectGetString(0, name, OBJPROP_TEXT) != text) ObjectSetString(0, name, OBJPROP_TEXT, text);
}

//+------------------------------------------------------------------+
//| Render HUD Panel Shell & Collapse Toggle                         |
//+------------------------------------------------------------------+

bool OD_Chrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="SHD2" || tail=="SHD1" || tail=="BG" || tail=="HDR" || tail=="HAIR" || tail=="TTL" || tail=="BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int OD_TextWidth(string text, int fs)
{
   if(!g_panelMeasureOk) return -1;
   uint w = 0, h = 0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -fs * 10) || !TextGetSize(text, w, h) || w == 0)
   {
      g_panelMeasureOk = false;
      return -1;
   }
   return PanelDpi((int)w);
}
int OD_Width(string text, int fs)
{
   int w = OD_TextWidth(text, fs);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));
}
void OD_Push(string &lines[], string text)
{
   int size = ArraySize(lines);
   ArrayResize(lines, size + 1);
   lines[size] = text;
}
int OD_Wrap(string text, int fs, string &lines[])   // rows wrap instead of running past the frame
{
   ArrayResize(lines, 0);
   int limit=PanelWrapLimit(OD_PX,PANEL_PAD);
   string words[];
   int n = StringSplit(text, (ushort)' ', words);
   if(n <= 0) { OD_Push(lines, text); return 1; }
   string line = "";
   for(int i = 0; i < n; i++)
   {
      string candidate = line == "" ? words[i] : line + " " + words[i];
      if(OD_Width(candidate, fs) <= limit) { line = candidate; continue; }
      if(line != "") { OD_Push(lines, line); line = ""; }
      string rest = words[i];
      while(StringLen(rest) > 0)   // a single token wider than the frame is split, never clipped
      {
         int cut = StringLen(rest);
         while(cut > 1 && OD_Width(StringSubstr(rest, 0, cut), fs) > limit) cut--;
         OD_Push(lines, StringSubstr(rest, 0, cut));
         rest = StringSubstr(rest, cut);
      }
   }
   if(line != "") OD_Push(lines, line);
   if(ArraySize(lines) == 0) OD_Push(lines, "");
   return ArraySize(lines);
}
int OD_Row(string key, string text, int fs, color clr, int y)
{
   string lines[];
   int count = OD_Wrap(text, fs, lines);
   for(int i = 0; i < count; i++)
   {
      string name = ODPFX + key + "_" + IntegerToString(i);
      OD_Lbl(name, OD_PX + PANEL_PAD, y, lines[i], fs, clr);
      g_panelContentW = (int)MathMax(g_panelContentW, OD_Width(lines[i], fs));
      OD_Push(g_panelEmitted, name);
      y += PanelDpi(fs * 2 + 1);
   }
   ObjectSetString(0, ODPFX + key + "_0", OBJPROP_TOOLTIP, text);
   return y + 2;
}
void OD_DropRows()
{
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, ODPFX) != 0 || OD_Chrome(StringSubstr(name, StringLen(ODPFX)))) continue;
      bool keep = false;
      for(int j = 0; j < ArraySize(g_panelEmitted); j++) if(g_panelEmitted[j] == name) { keep = true; break; }
      if(!keep) ObjectDelete(0, name);
   }
}
void RenderHUDShell()
{
    PanelThemeApply();
   if(!ShowPanel) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   int height = g_panelCollapsed ? OD_HH : g_panelH;

   // Layered drop shadows and dark glass background
   OD_Rect(ODPFX+"SHD2", OD_PX+5, OD_PY+5, g_panelW, height, CLR_SHADOW2,    CLR_SHADOW2);
   OD_Rect(ODPFX+"SHD1", OD_PX+2, OD_PY+2, g_panelW, height, CLR_SHADOW1, CLR_SHADOW1);
   OD_Rect(ODPFX+"BG",   OD_PX,   OD_PY,   g_panelW, height, CLR_PANEL_CARD,    CLR_PANEL_BORDER);
   OD_Rect(ODPFX+"HDR",  OD_PX,   OD_PY,   g_panelW, OD_HH,  CLR_PANEL_BG, CLR_PANEL_BORDER);
   OD_Rect(ODPFX+"HAIR", OD_PX,   OD_PY+OD_HH, g_panelW, 1,  CLR_PANEL_BORDER, CLR_PANEL_BORDER);

   // Brand Title
   OD_Lbl(ODPFX+"TTL",   OD_PX+8, OD_PY+8, "OpenDrive — NQ 9:30", 9, CLR_TEXT_BODY);

   // Collapse / Expand Button
   string btnName = ODPFX + "BTN";
   if(ObjectFind(0, btnName) < 0)
   {
      ObjectCreate(0, btnName, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, btnName, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, btnName, OBJPROP_HIDDEN, true);
      ObjectSetString(0,  btnName, OBJPROP_FONT,   "Segoe UI Semibold");
   }
   ObjectSetInteger(0, btnName, OBJPROP_XDISTANCE, OD_PX + g_panelW - 29);
   ObjectSetInteger(0, btnName, OBJPROP_YDISTANCE, OD_PY + 5);
   ObjectSetInteger(0, btnName, OBJPROP_XSIZE,     22);
   ObjectSetInteger(0, btnName, OBJPROP_YSIZE,     22);
   ObjectSetInteger(0, btnName, OBJPROP_FONTSIZE,  12);
   ObjectSetInteger(0, btnName, OBJPROP_COLOR,     (long)CLR_TEXT_BODY);
   ObjectSetInteger(0, btnName, OBJPROP_BGCOLOR,   (long)CLR_PANEL_BG);
   ObjectSetInteger(0, btnName, OBJPROP_BORDER_COLOR, (long)CLR_PANEL_BORDER);
   ObjectSetInteger(0, btnName, OBJPROP_STATE,     false);
   ObjectSetInteger(0, btnName, OBJPROP_ZORDER,    10002);
   ObjectSetString(0,  btnName, OBJPROP_TEXT,      g_panelCollapsed ? "+" : "-");

   if(g_panelCollapsed)
   {
      ArrayResize(g_panelEmitted, 0);
      OD_DropRows();
   }
}

//+------------------------------------------------------------------+
//| Update HUD Metrics Content                                       |
//+------------------------------------------------------------------+
void UpdateHUD(datetime serverTime, datetime nyTime, double emaValue, double currentATR)
{
   if(!ShowPanel) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   ArrayResize(g_panelEmitted, 0);
   g_panelContentW = 0;
   if(!g_panelCollapsed)
   {
      int y = OD_PY + 40;

      // Row 1: NY Clock
      string nyClockStr = "NY: " + TimeToString(nyTime, TIME_MINUTES|TIME_SECONDS) + " [" + TimeToString(serverTime, TIME_MINUTES|TIME_SECONDS) + " srv]";
      y = OD_Row("SRV", nyClockStr, 8, CLR_TEXT_MUTED, y);

      // Row 2: EMA Level
      string emaStr = StringFormat("EMA %d: %s", EmaPeriod, emaValue > 0.0 ? DoubleToString(emaValue, _Digits) : "--");
      y = OD_Row("EMA", emaStr, 8, CLR_TEXT_POS, y);

      // Row 3: Signal Conviction / Risk Tier
      string strTier;
      if(g_lastSigDist >= 0.0)
      {
         string modeName = (RiskMode == RISK_DYNAMIC_VOLATILITY) ? "Dyn" : "Fix";
         strTier = StringFormat("Conviction: %.2f ATR -> %.2f%% (%s)", g_lastSigDist, g_lastRiskPct, modeName);
      }
      else
      {
         strTier = (RiskMode == RISK_DYNAMIC_VOLATILITY) ? "Sizing: Dynamic (Prop Firm)" : "Sizing: Static (Live)";
      }
      y = OD_Row("STR", strTier, 8, CLR_TEXT_NEG, y);

      // Row 4: ATR and Stop Size
      string atrStr = StringFormat("ATR(%d): %s (SL x%.1f)", AtrPeriod, currentATR > 0.0 ? DoubleToString(currentATR, _Digits) : "--", StopATR);
      y = OD_Row("ATR", atrStr, 8, CLR_TEXT_MUTED, y);

      // Row 5: Daily Trades
      y = OD_Row("TRD", StringFormat("Trades Today: Long %d | Short %d", g_dayBuyCount, g_daySellCount), 8, CLR_TEXT_MUTED, y);

      // Row 6: Position & R-Multiple
      string posText;
      ulong tk = 0;
      ENUM_POSITION_TYPE pType;
      double sl = 0.0;
      if(OwnPosition(tk, pType, sl))
      {
         double curPrice = (pType == POSITION_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
         double rMult = (g_openRisk > 0.0) ? ((curPrice - g_openPrice) * g_openDir / g_openRisk) : 0.0;
         posText = StringFormat("Open: %s @ %s (%+.2fR)", g_openDir == 1 ? "LONG" : "SHORT", DoubleToString(g_openPrice, _Digits), rMult);
      }
      else
      {
         posText = "Status: " + (g_recoveryReason != "" ? g_recoveryReason : g_lastStatusText);
      }
      y = OD_Row("STAT", posText, 8, CLR_TEXT_INFO, y);

      // Row 7: Trailing Stop Status
      string trailStr;
      if(g_openTicket > 0)
      {
         trailStr = g_trailActive ? "Trail: ACTIVE (Chandelier 3.0 ATR)" : StringFormat("Trail: Arm at +%.2f ATR", ActivateATR);
      }
      else
      {
         trailStr = StringFormat("Trail: 3.0 ATR after +%.2f ATR", ActivateATR);
      }
      y = OD_Row("TRL", trailStr, 8, CLR_TEXT_WARN, y);

      // Row 8: Current Stop Loss distance in points / %
      string slStr = "--";
      if(g_openTicket > 0 && g_openSL > 0.0)
      {
         double pts = MathAbs(g_openPrice - g_openSL) / _Point;
         double pct = (g_openPrice > 0.0) ? (MathAbs(g_openPrice - g_openSL) / g_openPrice * 100.0) : 0.0;
         slStr = StringFormat("SL: -%.0f pts (-%.2f%%)", pts, pct);
      }
      else if(currentATR > 0.0)
      {
         double pts = (StopATR * currentATR) / _Point;
         slStr = StringFormat("Planned SL: -%.0f pts", pts);
      }
      y = OD_Row("SL", slStr, 8, CLR_TEXT_NEG, y);

      // Row 9: canonical news status (no legacy BE or per-EA feed state).
      string newsStr = "News: " + NewsGuardStatus();
      color newsColor = NewsGuardEntryBlocked() ? CLR_TEXT_NEG : CLR_TEXT_MUTED;
      y = OD_Row("NEWS", newsStr, 8, newsColor, y);

      g_panelH = y - OD_PY + 2;
   }
   int titleW = OD_Width("OpenDrive NQ 9:30", 9) + 44;
   g_panelW=(int)(g_panelCollapsed ? titleW : PanelFitWidth(OD_PX,g_panelContentW,PANEL_PAD,titleW));
   RenderHUDShell();
   OD_DropRows();
}
void PruneVisualObjects(const string prefix, int keepDays)
{
   datetime cutoff = TimeCurrent() - keepDays * 86400;
   for(int i = ObjectsTotal(0, 0, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, 0, -1);
      if(StringFind(name, prefix) != 0) continue;
      datetime objTime = (datetime)ObjectGetInteger(0, name, OBJPROP_TIME);
      if(objTime > 0 && objTime < cutoff) ObjectDelete(0, name);
   }
}

//+------------------------------------------------------------------+
//| Draw Session Time Lines (09:30 NY Open & 16:00 NY Flat Exit)     |
//+------------------------------------------------------------------+
void DrawSessionLine(const string name, datetime t, color c, const string desc)
{
   if(!ShowVisuals) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_VLINE, 0, t, 0);
      ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_BACK,  true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectSetInteger(0, name, OBJPROP_TIME, t);
   ObjectSetInteger(0, name, OBJPROP_COLOR, c);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP, desc);
}

//+------------------------------------------------------------------+
//| Draw Signal Box on 09:30 NY Candle                               |
//+------------------------------------------------------------------+
void DrawSignalCandleBox(const MqlRates &candle, int dir, const string text)
{
   if(!ShowVisuals || !ShowExtras) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   string name = "OD_SIG_" + TimeToString(candle.time, TIME_DATE|TIME_MINUTES);
   color c = (dir == 1) ? clrLime : (dir == -1) ? clrRed : clrGray;

   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, candle.time, candle.high, candle.time + 300, candle.low);
      ObjectSetInteger(0, name, OBJPROP_FILL, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectSetInteger(0, name, OBJPROP_COLOR, c);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP, text);
}

//+------------------------------------------------------------------+
//| Draw Trade Execution Arrow                                       |
//+------------------------------------------------------------------+
void DrawExecutionMarker(int dir, datetime t, double price, const string desc)
{
   if(!ShowVisuals || !ShowExtras) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   string name = "OD_EXEC_" + TimeToString(t, TIME_DATE|TIME_MINUTES);
   ENUM_OBJECT arrowType = (dir == 1) ? OBJ_ARROW_BUY : OBJ_ARROW_SELL;
   color c = (dir == 1) ? clrLime : clrRed;

   ObjectCreate(0, name, arrowType, 0, t, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, c);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP, desc);
}

//+------------------------------------------------------------------+
//| Cleanup Visuals on Deinit                                        |
//+------------------------------------------------------------------+
void CleanupVisuals()
{
   ObjectsDeleteAll(0, ODPFX);
   ObjectsDeleteAll(0, "OD_SIG_");
   ObjectsDeleteAll(0, "OD_EXEC_");
   ObjectsDeleteAll(0, "OD_LINE_");

   if(g_chartConfigured)
   {
      ChartSetInteger(0, CHART_FOREGROUND, g_origForeground);
      ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, g_origObjectEvents);
   }
   ChartRedraw(0);
}

#endif // OPENDRIVE_CHART_VISUALS
