//+------------------------------------------------------------------+
//|                                                      PanelKit.mqh |
//|        Reference implementation of PANEL_STANDARD.md (v2)         |
//|                                                                  |
//| Drop-in primitives for an EA info panel that is idempotent:       |
//| semantic Row_<key> object names, theme-invariant geometry,        |
//| Status-badge / KV / risk-bar / table blocks, and a sweep that     |
//| removes every Row_ object a pass did not draw.                    |
//+------------------------------------------------------------------+
#ifndef PANEL_KIT_MQH
#define PANEL_KIT_MQH

//--- metrics, in 96-DPI pixels; PkDpi()/PkS() scale them for the terminal
#define PK_HDR_H       32   // header band height
#define PK_ROW_H       20   // fixed vertical row pitch (never scales with font)
#define PK_PAD_X       12   // horizontal side padding (PanelS-scaled)
#define PK_PAD_Y       8    // vertical section padding (fixed)
#define PK_COL_GAP     20   // gap between two cells of a grid (PanelS-scaled)
#define PK_KV_GAP      8    // caption-to-value gap inside a KV cell (PanelS-scaled)
#define PK_FONT_TITLE  9    // header text, points (Segoe UI Semibold)
#define PK_FONT_BODY   8    // body text, points (Consolas)
#define PK_BTN_W       22
#define PK_BTN_H       22
#define PK_BTN_INSET   8
#define PK_HDR_GAP     10   // title ink to toggle gap
#define PK_PLOT_RIGHT  56   // price-scale reserve on the right of the plot
#define PK_PLOT_BOTTOM 26   // time-scale reserve at the bottom of the plot
#define PK_PLOT_MARGIN 6    // edge margin kept inside the plot area
#define PK_MAX_ROWS    96

//--- palette (v2), rewritten by PkThemeApply before each paint (§2 of the standard)
enum ENUM_PANEL_THEME {
   PANEL_THEME_DARK  = 0,   // Dark - charcoal card, pale text
   PANEL_THEME_LIGHT = 1    // Dim light - soft grey card, dark text
};

// Panel clock timezone: presentation only. Session/signal logic stays on New York time.
enum ENUM_PANEL_TZ {
   PANEL_TZ_NY        = 0,   // New York (EST/EDT) - default
   PANEL_TZ_LAGOS     = 1,   // Lagos (WAT, UTC+1)
   PANEL_TZ_LOCAL     = 2,   // Local / PC time
   PANEL_TZ_LONDON    = 3,   // London (GMT/BST)
   PANEL_TZ_FRANKFURT = 4,   // Frankfurt (CET/CEST)
   PANEL_TZ_DUBAI     = 5,   // Dubai (GST, UTC+4)
   PANEL_TZ_KOLKATA   = 6,   // Kolkata (IST, UTC+5:30)
   PANEL_TZ_SHANGHAI  = 7,   // Shanghai (CST, UTC+8)
   PANEL_TZ_TOKYO     = 8,   // Tokyo (JST, UTC+9)
   PANEL_TZ_SYDNEY    = 9    // Sydney (AEST/AEDT)
};

color PK_PANEL_CARD   = C'13,17,24';
color PK_PANEL_BG     = C'21,27,38';
color PK_PANEL_BORDER = C'40,50,68';
color PK_SHADOW2      = C'6,6,6';
color PK_SHADOW1      = C'12,12,12';
color PK_TEXT_TITLE   = C'240,180,41';
color PK_TEXT_BODY    = C'228,234,244';
color PK_TEXT_MUTED   = C'122,135,156';
color PK_TEXT_POS     = C'61,220,132';
color PK_TEXT_NEG     = C'255,92,92';
color PK_RULE         = C'30,38,52';
color PK_TRACK        = C'30,38,52';
color PK_TEXT_CELL    = C'196,206,222';
color PK_BADGE_BG[3], PK_BADGE_TX[3], PK_BADGE_BD[3];   // 0 red, 1 amber, 2 green

// Call as the first statement of every paint pass, before PkFrame draws any chrome.
void PkThemeApply(ENUM_PANEL_THEME theme) {
   bool l = (theme == PANEL_THEME_LIGHT);
   PK_PANEL_CARD   = l ? C'174,182,196' : C'13,17,24';
   PK_PANEL_BG     = l ? C'158,167,184' : C'21,27,38';
   PK_PANEL_BORDER = l ? C'110,121,142' : C'40,50,68';
   PK_SHADOW2      = l ? C'20,24,32' : C'6,6,6';
   PK_SHADOW1      = l ? C'34,40,52' : C'12,12,12';
   PK_TEXT_TITLE   = l ? C'96,56,0'    : C'240,180,41';
   PK_TEXT_BODY    = l ? C'14,20,32'    : C'228,234,244';
   PK_TEXT_MUTED   = l ? C'46,56,76' : C'122,135,156';
   PK_TEXT_POS     = l ? C'6,80,40'   : C'61,220,132';
   PK_TEXT_NEG     = l ? C'136,20,20'   : C'255,92,92';
   PK_RULE         = l ? C'150,159,176' : C'30,38,52';
   PK_TRACK        = l ? C'142,151,168' : C'30,38,52';
   PK_TEXT_CELL    = l ? C'28,38,56'    : C'196,206,222';
   PK_BADGE_BG[0]  = l ? C'222,178,178' : C'58,21,23';
   PK_BADGE_TX[0]  = l ? C'120,18,18'   : C'255,122,122';
   PK_BADGE_BD[0]  = l ? C'176,108,108' : C'107,34,38';
   PK_BADGE_BG[1]  = l ? C'222,204,152' : C'52,40,12';
   PK_BADGE_TX[1]  = l ? C'98,60,0'    : C'240,180,41';
   PK_BADGE_BD[1]  = l ? C'170,140,70' : C'100,78,20';
   PK_BADGE_BG[2]  = l ? C'178,210,190' : C'16,48,34';
   PK_BADGE_TX[2]  = l ? C'6,78,40'   : C'61,220,132';
   PK_BADGE_BD[2]  = l ? C'104,150,124' : C'30,90,60';
}

//--- state, one panel per EA (an EA that needs two panels nests a prefix)
string pkPrefix    = "EA_";
string pkTitle     = "";
int    pkX = 15, pkY = 15;
bool   pkCollapsed = false;
int    pkWidth = 0, pkHeight = 0;
int    pkBodyFont = PK_FONT_BODY;
double pkScale = PK_FONT_BODY / 9.0;   // horizontal spacing scale: body font / design size 9 pt
string pkSeen[];
int    pkSeenN = 0;

//--- table state
int    pkCols = 0;
string pkColHead[8];
bool   pkColNum[8];
int    pkColW[8];
bool   pkColDrop[8];
int    pkVisCol[8];
int    pkVisN = 0;
int    pkColLeft[8];

//+------------------------------------------------------------------+
int PkDpi(int px) {
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

// Horizontal spacing only scales with the body font; vertical rhythm stays fixed.
int PkS(int px) { return PkDpi((int)MathRound(px * pkScale)); }

string PkMono() { return "Consolas"; }

void PkSetPrefix(string prefix) { pkPrefix = prefix; }
string PkPrefix() { return pkPrefix; }
string PkName(string key) { return pkPrefix + key; }
void PkSetOrigin(int x, int y) { pkX = x; pkY = y; }

int  PkBodyFont() { return pkBodyFont; }
void PkSetBodyFont(int pt) {
   if(pt < 6) pt = 6;
   if(pt > 12) pt = 12;
   pkBodyFont = pt;
   pkScale = (double)pt / 9.0;
}

// TextSetFont wants tenths of a point as a NEGATIVE size. A positive value is read as a pixel
// height and measures roughly half of what OBJPROP_FONTSIZE paints, which under-sizes the panel.
int PkTextWidthF(string text, int fontSize, string font) {
   uint w = 0, h = 0;
   if(!TextSetFont(font, -fontSize * 10) || !TextGetSize(text, w, h) || w == 0)
      return PkDpi((int)(StringLen(text) * fontSize * 0.75));
   return PkDpi((int)w) + 2;   // TextGetSize is exact; 2 px covers glyph overhang only
}
int PkTextWidth(string text, int fontSize) { return PkTextWidthF(text, fontSize, PkMono()); }
int PkTextH(int fontSize) { return PkDpi((int)MathRound(fontSize * 1.75)); }

// Chart pixels the plot actually owns: the price scale and time scale are not ours.
int PkPlotW() {
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   if(cw <= 0) return 0;
   int res = PK_PLOT_RIGHT; if(_Digits > 3) res += (_Digits - 3) * 9;
   int pw = cw - res;
   return (pw > 40 ? pw : 40);
}
int PkPlotH() {
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   if(ch <= 0) return 0;
   int ph = ch - PK_PLOT_BOTTOM;
   return (ph > 40 ? ph : 40);
}
// Resize belongs in the refresh cache key: true when the plot dimensions changed since the last call.
bool PkResized() {
   static int lw = -1, lh = -1;
   int w = PkPlotW(), h = PkPlotH();
   if(w == lw && h == lh) return false;
   lw = w; lh = h;
   return true;
}

// MT5 lays a label out after it paints, so its real ink box only reads back on the next pass.
// Cache painted sizes per slot so the collapsed/expanded header fit uses drawn extents.
void PkAccLabel(string name, int slot, int &right, int &bottom) {
   static long wCache[PK_MAX_ROWS], hCache[PK_MAX_ROWS];
   if(slot < 0 || slot >= PK_MAX_ROWS) return;
   long w = ObjectGetInteger(0, name, OBJPROP_XSIZE);
   long h = ObjectGetInteger(0, name, OBJPROP_YSIZE);
   if(w > 0 && h > 0) { wCache[slot] = w; hCache[slot] = h; }
   else { w = wCache[slot]; h = hCache[slot]; }
   if(w <= 0 || h <= 0) return;
   long lx = ObjectGetInteger(0, name, OBJPROP_XDISTANCE);
   long ly = ObjectGetInteger(0, name, OBJPROP_YDISTANCE);
   if(lx + w > right)  right  = (int)(lx + w);
   if(ly + h > bottom) bottom = (int)(ly + h);
}

//+------------------------------------------------------------------+
//| Explanatory tooltip helpers                                       |
//+------------------------------------------------------------------+
string PkMeaning(string field) {
   if(field == "Status")                  return "EA state: whether new entries are currently allowed.";
   if(field == "New York")                return "Current New York time used by the EA session clock.";
   if(field == "Panel clock")             return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use New York time.";
   if(field == "Trading Frequency")       return "Active trading frequency or manual strategy selection.";
   if(field == "Lotsizing Method")        return "Position sizing mode used for new trades.";
   if(field == "Risk Meter")              return "Current risk setting for the active sizing mode.";
   if(field == "Fixed Lots")              return "Fixed lot size used when manual sizing is selected.";
   if(field == "Risk Scaling")            return "Risk percentage applied to the balance when risk scaling is selected.";
   if(field == "Balance")                 return "Account balance in the account currency.";
   if(field == "Equity")                  return "Account equity including floating profit and loss.";
   if(field == "Max allowed DD")          return "Configured daily and total drawdown limits; Disabled means no limit.";
   if(field == "Current DD (Equity)")     return "Current equity drawdown from the panel equity peak.";
   if(field == "Open P/L")                return "Floating profit or loss on this EA's open trades.";
   if(field == "Realized P/L")            return "Closed net profit or loss including commission and swap.";
   if(field == "Total Trades")            return "Sum of closed trades across all strategies.";
   if(field == "Total Win")               return "Winning percentage across all closed trades.";
   if(field == "Total Net")               return "Realized net profit or loss for all strategies including costs.";
   if(field == "Total Lots")              return "Sum of configured lots for enabled strategies.";
   return "Panel value shown on the dashboard.";
}
string PkTip(string field, string value) {
   return field + ": " + PkMeaning(field) + "\nCurrent: " + value;
}
string PkColMeaning(string field) {
   if(field == "#")      return "Strategy slot number in the portfolio.";
   if(field == "Magic")  return "Broker magic number that tags the strategy's orders and deals.";
   if(field == "Trades") return "Number of closed trades counted for the strategy.";
   if(field == "Win")    return "Percentage of closed trades that were profitable.";
   if(field == "Net")    return "Realized net profit or loss including commission and swap.";
   if(field == "Lots")   return "Current lot size allocated to the strategy.";
   return PkMeaning(field);
}
string PkCellTip(string field, string strategy, string value) {
   return field + " for " + strategy + ": " + PkColMeaning(field) + "\nCurrent: " + value;
}

//--- number formatting: thousands separators, no currency prefix; sign=true adds '+' on positives
string PkMoney(double v, bool sign) {
   bool isNeg = (v <= -0.005);
   bool isPos = (v >=  0.005);
   string s   = DoubleToString(MathAbs(v), 2);
   int dot    = StringFind(s, ".");
   string ip  = (dot >= 0) ? StringSubstr(s, 0, dot) : s;
   string fp  = (dot >= 0) ? StringSubstr(s, dot)    : "";
   string out = "";
   int n = StringLen(ip);
   for(int i = 0; i < n; i++) {
      if(i > 0 && (n - i) % 3 == 0) out += ",";
      out += StringSubstr(ip, i, 1);
   }
   return (isNeg ? "-" : ((sign && isPos) ? "+" : "")) + out + fp;
}

//--- status badge text (exact v2 mapping) and badge set index
string PkBadgeText(string s) {
   string d = ShortToString(183);   // middle dot
   if(s == "Algo trading off (toolbar)")     return "ALGO OFF " + d + " toolbar";
   if(s == "Algo trading off (EA settings)") return "ALGO OFF " + d + " EA settings";
   if(s == "Trading disabled (account)")     return "DISABLED " + d + " account";
   if(s == "Market closed")                  return "MARKET CLOSED";
   if(s == "Trading active")                 return "ACTIVE";
   return s;   // breach / news states are already upper case
}
int PkBadgeIndex(color statusClr) {
   if(statusClr == PK_TEXT_POS) return 2;
   if(statusClr == PK_TEXT_TITLE) return 1;
   return 0;
}

//+------------------------------------------------------------------+
//| Panel clock (display only): hard-coded DST rules per v2 §8       |
//+------------------------------------------------------------------+
datetime PkSundayOfMonth(int year, int month, int nth) {
   MqlDateTime d;
   ZeroMemory(d);
   if(nth > 0) {
      d.year = year; d.mon = month; d.day = 1;
      datetime first = StructToTime(d);
      TimeToStruct(first, d);
      int add = (7 - d.day_of_week) % 7;   // day_of_week: 0 = Sunday
      return first + (datetime)((add + (nth - 1) * 7) * 86400);
   }
   d.year = (month == 12) ? year + 1 : year;
   d.mon  = (month == 12) ? 1 : month + 1;
   d.day  = 1;
   datetime lastDay = StructToTime(d) - 86400;
   TimeToStruct(lastDay, d);
   return lastDay - (datetime)(d.day_of_week * 86400);
}
bool PkEuDstActive(datetime utc) {
   MqlDateTime d; TimeToStruct(utc, d);
   datetime start = PkSundayOfMonth(d.year, 3, -1) + 3600;
   datetime end   = PkSundayOfMonth(d.year, 10, -1) + 3600;
   return (utc >= start && utc < end);
}
bool PkUsDstActive(datetime utc) {
   MqlDateTime d; TimeToStruct(utc, d);
   datetime start = PkSundayOfMonth(d.year, 3, 2) + 7 * 3600;   // 2nd Sunday Mar 02:00 EST
   datetime end   = PkSundayOfMonth(d.year, 11, 1) + 6 * 3600;  // 1st Sunday Nov 02:00 EDT
   return (utc >= start && utc < end);
}
bool PkSydneyDstActive(datetime utc) {
   datetime stdLocal = utc + 10 * 3600;
   MqlDateTime d; TimeToStruct(stdLocal, d);
   datetime endApr   = PkSundayOfMonth(d.year, 4, 1) + 2 * 3600;
   datetime startOct = PkSundayOfMonth(d.year, 10, 1) + 2 * 3600;
   return (stdLocal < endApr || stdLocal >= startOct);
}
string PkTzName(ENUM_PANEL_TZ tz) {
   switch(tz) {
      case PANEL_TZ_LAGOS:     return "Lagos";
      case PANEL_TZ_LOCAL:     return "Local";
      case PANEL_TZ_LONDON:    return "London";
      case PANEL_TZ_FRANKFURT: return "Frankfurt";
      case PANEL_TZ_DUBAI:     return "Dubai";
      case PANEL_TZ_KOLKATA:   return "Kolkata";
      case PANEL_TZ_SHANGHAI:  return "Shanghai";
      case PANEL_TZ_TOKYO:     return "Tokyo";
      case PANEL_TZ_SYDNEY:    return "Sydney";
   }
   return "New York";
}
bool PkZoneNow(ENUM_PANEL_TZ tz, datetime utc, int &offSec, string &tag) {
   bool dst = false;
   switch(tz) {
      case PANEL_TZ_NY:
         dst = PkUsDstActive(utc);
         offSec = dst ? -14400 : -18000;
         tag = dst ? "EDT, UTC-4" : "EST, UTC-5";
         return true;
      case PANEL_TZ_LAGOS:     offSec = 3600;  tag = "WAT, UTC+1";   return true;
      case PANEL_TZ_DUBAI:     offSec = 14400; tag = "GST, UTC+4";   return true;
      case PANEL_TZ_KOLKATA:   offSec = 19800; tag = "IST, UTC+5:30"; return true;
      case PANEL_TZ_SHANGHAI:  offSec = 28800; tag = "CST, UTC+8";   return true;
      case PANEL_TZ_TOKYO:     offSec = 32400; tag = "JST, UTC+9";   return true;
      case PANEL_TZ_LONDON:
         dst = PkEuDstActive(utc);
         offSec = dst ? 3600 : 0;
         tag = dst ? "BST, UTC+1" : "GMT, UTC+0";
         return true;
      case PANEL_TZ_FRANKFURT:
         dst = PkEuDstActive(utc);
         offSec = dst ? 7200 : 3600;
         tag = dst ? "CEST, UTC+2" : "CET, UTC+1";
         return true;
      case PANEL_TZ_SYDNEY:
         dst = PkSydneyDstActive(utc);
         offSec = dst ? 39600 : 36000;
         tag = dst ? "AEDT, UTC+11" : "AEST, UTC+10";
         return true;
   }
   return false;
}
// Current display time "HH:MM" for the chosen zone, or "clock unresolved".
string PkClockValue(ENUM_PANEL_TZ tz) {
   if(tz == PANEL_TZ_LOCAL) return TimeToString(TimeLocal(), TIME_MINUTES);
   datetime utc = TimeGMT();
   if(utc <= 0) return "clock unresolved";
   int off = 0; string tag = "";
   if(!PkZoneNow(tz, utc, off, tag)) return "clock unresolved";
   return TimeToString(utc + off, TIME_MINUTES);
}
// Caption, clock text and explanatory tooltip. Callers with a resolved EA New York clock can
// pass it as nyVal (trailing " NY" is stripped); an empty nyVal uses the kit's own US DST clock.
void PkPanelClock(ENUM_PANEL_TZ tz, string nyVal, string &cap, string &val, string &tip) {
   cap = PkTzName(tz);
   if(tz == PANEL_TZ_NY) {
      string v = nyVal;
      if(v == "") {
         v = PkClockValue(PANEL_TZ_NY);
         if(v != "clock unresolved") v += " NY";
      }
      int n = StringLen(v);
      if(n > 3 && StringSubstr(v, n - 3) == " NY") v = StringSubstr(v, 0, n - 3);
      val = v;
      tip = PkTip("New York", val);
      return;
   }
   if(tz == PANEL_TZ_LOCAL) {
      val = PkClockValue(tz);
      tip = PkTip("Panel clock", "Local / PC time " + val);
      return;
   }
   datetime utc = TimeGMT();
   int off = 0; string tag = "";
   if(utc <= 0 || !PkZoneNow(tz, utc, off, tag)) {
      val = "clock unresolved";
      tip = PkTip("Panel clock", cap + ": " + val);
      return;
   }
   val = PkClockValue(tz);
   tip = PkTip("Panel clock", cap + " " + val + " (" + tag + ")");
}

//+------------------------------------------------------------------+
//| Object primitives: create once, then update every call            |
//+------------------------------------------------------------------+
void PkCreateRectRaw(string name, int x, int y, int w, int h, color bg, color bdr, string tip) {
   if(w <= 0 || h <= 0) return;
   if(ObjectFind(0, name) < 0) {
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR, bdr);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}
void PkCreateLabelRaw(string name, int x, int y, string text, int fontSize, color clr,
                      string font, ENUM_ANCHOR_POINT anchor, string tip) {
   if(text == "") return;   // an empty OBJ_LABEL paints the word "Label"
   if(ObjectFind(0, name) < 0) {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
   }
   ObjectSetString(0, name, OBJPROP_FONT, font);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, (tip == "") ? text : tip);
}

// Chrome objects are not swept per pass; they keep their fixed names under the prefix.
void PkChromeRect(string key, int x, int y, int w, int h, color bg, color bdr) {
   PkCreateRectRaw(PkName(key), x, y, w, h, bg, bdr, "\n");
}
void PkFrame(int x, int y, int w, int h) {
   PkChromeRect("SHD2", x + 5, y + 5, w, h, PK_SHADOW2, PK_SHADOW2);
   PkChromeRect("SHD1", x + 2, y + 2, w, h, PK_SHADOW1, PK_SHADOW1);
   PkChromeRect("BG",   x,     y,     w, h, PK_PANEL_CARD, PK_PANEL_BORDER);
   PkChromeRect("HDR",  x,     y,     w, PK_HDR_H, PK_PANEL_BG, PK_PANEL_BORDER);
   PkChromeRect("HAIR", x,     y + PK_HDR_H, w, 1, PK_PANEL_BORDER, PK_PANEL_BORDER);
}
void PkButton(string key, int x, int y, int w, int h, string text, string tip) {
   string name = PkName(key);
   if(ObjectFind(0, name) < 0) {
      ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetInteger(0, name, OBJPROP_STATE, false);
      ObjectSetInteger(0, name, OBJPROP_ZORDER, 1000);
      ObjectSetString(0, name, OBJPROP_FONT, "Segoe UI");
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 12);
   ObjectSetInteger(0, name, OBJPROP_COLOR, PK_TEXT_BODY);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, PK_PANEL_BG);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, PK_PANEL_BG);   // flat: glyph only, no box
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}
void PkHeader(int x, int y, int w, string text, string titleTip, string toggleTip, bool collapsed) {
   PkCreateLabelRaw(PkName("Header"), x + 8, y + 8, text, PK_FONT_TITLE, PK_TEXT_BODY,
                    "Segoe UI Semibold", ANCHOR_LEFT_UPPER, titleTip);
   PkButton("PanelToggle", x + w - (PK_BTN_W + PK_BTN_INSET + 1),
            y + (PK_HDR_H - PK_BTN_H) / 2, PK_BTN_W, PK_BTN_H,
            collapsed ? "+" : "-", toggleTip);
}

//+------------------------------------------------------------------+
//| Semantic Row_<key> objects: every call registers the name;         |
//| PkSweepRows() deletes every Row_ object this pass did not draw.   |
//+------------------------------------------------------------------+
string PkRowName(string key) {
   string n = pkPrefix + "Row_" + key;
   if(pkSeenN >= ArraySize(pkSeen)) ArrayResize(pkSeen, pkSeenN + 64);
   pkSeen[pkSeenN++] = n;
   return n;
}
void PkLabelAt(string key, int x, int y, string text, int fontSize, color clr,
               ENUM_ANCHOR_POINT anchor, string tip = "") {
   if(text == "") return;   // skip before registering: an empty label paints "Label"
   string name = PkRowName(key);
   PkCreateLabelRaw(name, x, y, text, fontSize, clr, PkMono(), anchor, (tip == "") ? text : tip);
}
void PkRectAt(string key, int x, int y, int w, int h, color bg, color bdr, string tip = "\n") {
   if(w <= 0 || h <= 0) return;
   string name = PkRowName(key);
   PkCreateRectRaw(name, x, y, w, h, bg, bdr, tip);
}
// Caption on the left edge of its cell, value on the right edge, same bottom line.
void PkKV(string key, int cellX, int cellW, int yBottom, string cap, string val, color valClr,
          int capFont, int valFont, string tipField, string tipVal) {
   string tip = PkTip(tipField, tipVal);
   PkLabelAt(key + "k", cellX,          yBottom, cap, capFont, PK_TEXT_MUTED, ANCHOR_LEFT_LOWER,  tip);
   PkLabelAt(key + "v", cellX + cellW,  yBottom, val, valFont, valClr,       ANCHOR_RIGHT_LOWER, tip);
}
void PkDeleteRows() {
   ObjectsDeleteAll(0, pkPrefix + "Row_");
   pkSeenN = 0;
}
void PkSweepRows() {
   string pfx = pkPrefix + "Row_";
   for(int oi = ObjectsTotal(0, 0, -1) - 1; oi >= 0; oi--) {
      string nm = ObjectName(0, oi, 0, -1);
      if(StringFind(nm, pfx) != 0) continue;
      bool keep = false;
      for(int s = 0; s < pkSeenN; s++) if(pkSeen[s] == nm) { keep = true; break; }
      if(!keep) ObjectDelete(0, nm);
   }
}
void PkWipe() {
   ObjectsDeleteAll(0, pkPrefix);
   pkSeenN = 0;
}

//+------------------------------------------------------------------+
//| Table: columns are laid out evenly across the inner width;        |
//| narrow charts drop whole columns in v2 priority order.            |
//+------------------------------------------------------------------+
void PkBegin(string title, int collapsed) {
   pkTitle = title;
   pkCollapsed = (collapsed != 0);
   pkSeenN = 0;
   pkWidth = 0; pkHeight = 0;
   pkCols = 0; pkVisN = 0;
}
void PkTableDefine(string &heads[], bool &num[], int cols) {
   pkCols = MathMin(cols, 8);
   for(int c = 0; c < pkCols; c++) {
      pkColHead[c] = heads[c];
      pkColNum[c]  = num[c];
      pkColW[c]    = PkTextWidthF(heads[c], pkBodyFont, PkMono());
      pkColDrop[c] = false;
   }
}
void PkTableWiden(int col, string cell) {
   if(col < 0 || col >= pkCols) return;
   int w = PkTextWidthF(cell, pkBodyFont, PkMono());
   if(w > pkColW[col]) pkColW[col] = w;
}
int PkTableVisibleN() {
   int n = 0;
   for(int c = 0; c < pkCols; c++) if(!pkColDrop[c]) n++;
   return n;
}
int PkTableVisibleWidth(int gap) {
   int n = 0, w = 0;
   for(int c = 0; c < pkCols; c++) {
      if(pkColDrop[c]) continue;
      w += pkColW[c];
      n++;
   }
   if(n > 1) w += (n - 1) * gap;
   return w;
}
// Drop order {Magic, Win, Trades, Lots, #, Net}; never drops below three columns.
void PkTableDropTo(int availW) {
   for(int c = 0; c < pkCols; c++) pkColDrop[c] = false;
   int dropOrder[6] = {1, 3, 2, 5, 0, 4};
   for(int pass = 0; pass < 6; pass++) {
      int vis = PkTableVisibleN();
      int w   = PkTableVisibleWidth(10);
      if(vis <= 3 || w <= availW) break;
      int victim = dropOrder[pass];
      if(victim < pkCols && !pkColDrop[victim]) pkColDrop[victim] = true;
   }
}
void PkTableLayout(int leftX, int rightX) {
   pkVisN = 0;
   int sumW = 0;
   for(int c = 0; c < pkCols; c++) {
      if(pkColDrop[c]) continue;
      pkVisCol[pkVisN++] = c;
      sumW += pkColW[c];
   }
   int innerW = rightX - leftX;
   int gapPx = 10;
   if(pkVisN > 1) gapPx = MathMax(10, (innerW - sumW) / (pkVisN - 1));
   int cursor = leftX;
   for(int k = 0; k < pkVisN; k++) {
      pkColLeft[k] = cursor;
      cursor += pkColW[pkVisCol[k]] + gapPx;
   }
   if(pkVisN > 0) pkColLeft[pkVisN - 1] = rightX - pkColW[pkVisCol[pkVisN - 1]];
}
int PkTableVisibleCol(int k) {
   if(k < 0 || k >= pkVisN) return -1;
   return pkVisCol[k];
}
int PkTableVisibleCount() { return pkVisN; }
// Left edge for column 0 (#), right anchor edge for every other column.
int PkTableAnchorX(int k) {
   if(k < 0 || k >= pkVisN) return 0;
   int c = pkVisCol[k];
   return (c == 0) ? pkColLeft[k] : (pkColLeft[k] + pkColW[c]);
}
void PkTableHeader(int leftX, int rightX, int yBottom, string &headTips[]) {
   PkTableLayout(leftX, rightX);
   for(int k = 0; k < pkVisN; k++) {
      int c = pkVisCol[k];
      string tip = (c < ArraySize(headTips)) ? headTips[c] : pkColHead[c];
      PkLabelAt("h" + IntegerToString(c), PkTableAnchorX(k), yBottom, pkColHead[c],
                pkBodyFont, PK_TEXT_TITLE,
                (c == 0) ? ANCHOR_LEFT_LOWER : ANCHOR_RIGHT_LOWER, tip);
   }
}

void PkFinish() {
   PkSweepRows();
   ChartRedraw(0);
}

#endif
