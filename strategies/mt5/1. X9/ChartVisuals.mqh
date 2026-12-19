//+------------------------------------------------------------------+
//|                                                 ChartVisuals.mqh |
//|        Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)      |
//|                                      https://x.com/You_FoundEric |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)"
#property link      "https://x.com/You_FoundEric"
#property strict

#include <Canvas\Canvas.mqh>
#include <Trade\PositionInfo.mqh>

extern CPositionInfo posinfo;

// Global Canvas
CCanvas g_gradientCanvas;
bool    g_panelCollapsed = false;       // the user's choice (toggle button)
bool    g_panelAutoCollapsed = false;   // set by the renderer when the chart is too small to show the panel
bool    g_panelRestack = false;
int     g_origObjectCreateEvent = -1;
int     g_origChartForeground = -1;
ulong   g_lastVisualRefreshMs = 0;
int     g_gradientWidth = 0;
int     g_gradientHeight = 0;
color   g_gradientColor = clrNONE;
string  g_spreadIndicatorObjName = "X9_SpreadInd";
double  g_panelPeakEquity = 0.0;

//+------------------------------------------------------------------+
//| Panel theme                                                      |
//| One input repaints every panel object. DARK is the sleeve default;|
//| LIGHT is the dim-light card: mid-grey, easy on the eyes at night. |
//+------------------------------------------------------------------+
// Panel theme: presentation only. It repaints the dashboard; it never changes a signal,
// an order or a risk value. Read by PanelThemeApply() right before every paint.
enum ENUM_PANEL_THEME {
   PANEL_THEME_DARK  = 0,   // Dark - charcoal card, pale text
   PANEL_THEME_LIGHT = 1    // Dim light - soft grey card, dark text
};
// Panel clock timezone: presentation only. The EA's own session logic stays on New York time.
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
input group " "
input group "Panel"
input ENUM_PANEL_THEME InpPanelTheme = PANEL_THEME_DARK; // Dashboard theme; display only, never affects signals
input ENUM_PANEL_TZ    InpPanelTimezone = PANEL_TZ_NY;   // Dashboard clock timezone; display only, never affects sessions or signals
const int X9_PANEL_FONT_PT = 8;   // panel body text size in points (fixed standard; not an input)

color CLR_PANEL_BG      = C'18,22,28';    // header band
color CLR_PANEL_CARD    = clrBlack;       // body card
color CLR_PANEL_BORDER  = C'52,68,92';
color CLR_SHADOW2       = C'6,6,6';
color CLR_SHADOW1       = C'12,12,12';
color CLR_TEXT_TITLE    = C'239,159,39';
color CLR_TEXT_BODY     = C'190,210,236';
color CLR_TEXT_MUTED    = C'140,158,185';
color CLR_TEXT_POS      = C'93,202,165';
color CLR_TEXT_NEG      = C'226,75,74';
color CLR_RULE          = C'30,38,52';    // section hairlines
color CLR_TRACK         = C'30,38,52';    // risk bar track
color CLR_TEXT_CELL     = C'196,206,222'; // strategy-table cells (one step below key values)
color CLR_BADGE_BG[3], CLR_BADGE_TX[3], CLR_BADGE_BD[3];   // 0 = red, 1 = amber, 2 = green

void PanelThemeApply() {
    bool light = (InpPanelTheme == PANEL_THEME_LIGHT);
    CLR_PANEL_CARD   = light ? C'174,182,196' : C'13,17,24';
    CLR_PANEL_BG     = light ? C'158,167,184' : C'21,27,38';
    CLR_PANEL_BORDER = light ? C'110,121,142' : C'40,50,68';
    CLR_SHADOW2      = light ? C'20,24,32' : C'6,6,6';
    CLR_SHADOW1      = light ? C'34,40,52' : C'12,12,12';
    CLR_TEXT_TITLE   = light ? C'96,56,0'    : C'240,180,41';
    CLR_TEXT_BODY    = light ? C'14,20,32'    : C'228,234,244';
    CLR_TEXT_MUTED   = light ? C'46,56,76' : C'122,135,156';
    CLR_TEXT_POS     = light ? C'6,80,40'   : C'61,220,132';
    CLR_TEXT_NEG     = light ? C'136,20,20'   : C'255,92,92';
    CLR_RULE         = light ? C'150,159,176' : C'30,38,52';
    CLR_TRACK        = light ? C'142,151,168' : C'30,38,52';
    CLR_TEXT_CELL    = light ? C'28,38,56'    : C'196,206,222';
    CLR_BADGE_BG[0]  = light ? C'222,178,178' : C'58,21,23';
    CLR_BADGE_TX[0]  = light ? C'120,18,18'   : C'255,122,122';
    CLR_BADGE_BD[0]  = light ? C'176,108,108' : C'107,34,38';
    CLR_BADGE_BG[1]  = light ? C'222,204,152' : C'52,40,12';
    CLR_BADGE_TX[1]  = light ? C'98,60,0'    : C'240,180,41';
    CLR_BADGE_BD[1]  = light ? C'170,140,70' : C'100,78,20';
    CLR_BADGE_BG[2]  = light ? C'178,210,190' : C'16,48,34';
    CLR_BADGE_TX[2]  = light ? C'6,78,40'   : C'61,220,132';
    CLR_BADGE_BD[2]  = light ? C'104,150,124' : C'30,90,60';
}

//+------------------------------------------------------------------+
//| Color Interpolation for Gradient Steps                           |
//+------------------------------------------------------------------+
uint ColorToXRGB(color clr) {
    uint r = (clr) & 0xFF;
    uint g = (clr >> 8) & 0xFF;
    uint b = (clr >> 16) & 0xFF;
    return (0xFF000000 | (r << 16) | (g << 8) | b);
}

color CalculateGradientColor(color colorStart, color colorEnd, int steps, int step) {
    if (steps <= 0 || step <= 0) return colorStart;
    if (step >= steps) return colorEnd;

    int r1 = colorStart & 0xFF, g1 = (colorStart >> 8) & 0xFF, b1 = (colorStart >> 16) & 0xFF;
    int r2 = colorEnd & 0xFF,   g2 = (colorEnd >> 8) & 0xFF,   b2 = (colorEnd >> 16) & 0xFF;

    int r = r1 + (int)((r2 - r1) * (double)step / steps);
    int g = g1 + (int)((g2 - g1) * (double)step / steps);
    int b = b1 + (int)((b2 - b1) * (double)step / steps);

    return (color)(r | (g << 8) | (b << 16));
}

//+------------------------------------------------------------------+
//| Draw Wayward-Style CCanvas Top-to-Bottom Background Gradient     |
//+------------------------------------------------------------------+
bool X9VisualMode() {
    return !(bool)MQLInfoInteger(MQL_TESTER) || (bool)MQLInfoInteger(MQL_VISUAL_MODE);
}

void DrawGradientBackground() {
    if (!ShowGradientBg || !X9VisualMode()) return;

    int chartWidth = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
    int chartHeight = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);

    if (chartWidth <= 0 || chartHeight <= 0) return;

    string canvasName = X9PFX() + "GradientBg";
    if (ObjectFind(0, canvasName) >= 0 && chartWidth == g_gradientWidth &&
        chartHeight == g_gradientHeight && GradientEndColor == g_gradientColor) return;
    if (ObjectFind(0, canvasName) < 0) {
        if (!g_gradientCanvas.CreateBitmapLabel(0, 0, canvasName, 0, 0, chartWidth, chartHeight, COLOR_FORMAT_XRGB_NOALPHA)) return;
        ObjectSetInteger(0, canvasName, OBJPROP_CORNER, CORNER_LEFT_UPPER);
        ObjectSetInteger(0, canvasName, OBJPROP_XDISTANCE, 0);
        ObjectSetInteger(0, canvasName, OBJPROP_YDISTANCE, 0);
        ObjectSetInteger(0, canvasName, OBJPROP_BACK, true);
        ObjectSetInteger(0, canvasName, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, canvasName, OBJPROP_HIDDEN, true);
    } else {
        if (!g_gradientCanvas.Resize(chartWidth, chartHeight)) return;
    }

    int steps = chartHeight;
    color startColor = clrBlack;

    for (int y = 0; y < chartHeight; y++) {
        color stepClr = CalculateGradientColor(GradientEndColor, startColor, steps, y);
        uint xrgb = ColorToXRGB(stepClr);
        g_gradientCanvas.LineHorizontal(0, chartWidth - 1, y, xrgb);
    }

    g_gradientCanvas.Update();
    g_gradientWidth = chartWidth;
    g_gradientHeight = chartHeight;
    g_gradientColor = GradientEndColor;
}

void DeleteGradientBackground() {
    g_gradientCanvas.Destroy();
    ObjectDelete(0, X9PFX() + "GradientBg");
    g_gradientWidth = 0;
    g_gradientHeight = 0;
    g_gradientColor = clrNONE;
}

//+------------------------------------------------------------------+
//| Part 4 dashboard data helpers (read-only; never touch orders)    |
//+------------------------------------------------------------------+
bool X9PanelMarketClosed() {
    if ((bool)MQLInfoInteger(MQL_TESTER)) return false;
    if (SymbolInfoInteger(TradeSym, SYMBOL_TRADE_MODE) == SYMBOL_TRADE_MODE_DISABLED) return true;
    return !X9MarketOpen();
}

string GetStatusText() {
    if (!(bool)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) return "Algo trading off (toolbar)";
    if (!(bool)MQLInfoInteger(MQL_TRADE_ALLOWED))           return "Algo trading off (EA settings)";
    if (!(bool)AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))   return "Trading disabled (account)";
    if (X9PanelMarketClosed())                              return "Market closed";
    return "Trading active";
}

string TradeFrequencyLabel() {
    switch (TradeFrequency) {
        case Extremely_Low:             return "Extremely Low";
        case Low:                       return "Low";
        case Moderate:                  return "Moderate";
        case High:                      return "High";
        case Very_High:                 return "Very High";
        case Manual_Strategy_Selection: return "Manual Strategy Selection";
    }
    return EnumToString(TradeFrequency);
}

string LotsizingMethodLabel() {
    switch (Lotsizing_Method) {
        case Manual_Lotsize:   return "Fixed Lots";
        case Tiered_Lotsizing: return "Tiered Lot Sizing";
        case RiskScaleFactor:  return "Risk Scaling Factor (%)";
    }
    return EnumToString(Lotsizing_Method);
}

string RiskRowLabel() {
    switch (Lotsizing_Method) {
        case Tiered_Lotsizing: return "Risk Meter";
        case RiskScaleFactor:  return "Risk Scaling";
    }
    return "Fixed Lots";
}

string RiskRowValue() {
    switch (Lotsizing_Method) {
        case Tiered_Lotsizing: return DoubleToString(TieredLotEff, 0) + " / 100";
        case RiskScaleFactor:  return DoubleToString(RiskScaling, 2) + "%";
    }
    return SepLotSize ? "Individually Defined" : DoubleToString(FixedLots, 2);
}

void UpdateSpreadIndicator() {
    double spreadPoints = (SymbolInfoDouble(TradeSym, SYMBOL_ASK) - SymbolInfoDouble(TradeSym, SYMBOL_BID)) / PipFactor;
    string text = "Spread " + DoubleToString(spreadPoints, 0);
    double textPrice = SymbolInfoDouble(TradeSym, SYMBOL_BID) - 10 * SymPoint;
    if (ObjectFind(0, g_spreadIndicatorObjName) < 0) {
        ObjectCreate(0, g_spreadIndicatorObjName, OBJ_TEXT, 0, 0, 0);
        ObjectSetInteger(0, g_spreadIndicatorObjName, OBJPROP_FONTSIZE, 10);
        ObjectSetString(0, g_spreadIndicatorObjName, OBJPROP_FONT, "Courier New");
        ObjectSetInteger(0, g_spreadIndicatorObjName, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, g_spreadIndicatorObjName, OBJPROP_COLOR, clrLavender);
    }
    ObjectMove(0, g_spreadIndicatorObjName, 0, iTime(TradeSym, PERIOD_CURRENT, 0) + PeriodSeconds(PERIOD_CURRENT), textPrice);
    ObjectSetString(0, g_spreadIndicatorObjName, OBJPROP_TEXT, text);
    ObjectSetString(0, g_spreadIndicatorObjName, OBJPROP_TOOLTIP,
        "Current spread: " + text + "\nBid-ask difference in points, shown at the latest bar price.");
}

//+------------------------------------------------------------------+
//| VaultBreak-Style Label & Rect Helpers                            |
//+------------------------------------------------------------------+
void CreatePanelRect(string name, int x, int y, int w, int h, color bg, color bdr) {
    if (ObjectFind(0, name) < 0) {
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
}

void CreatePanelLabel(string name, int x, int y, string text, int fontSize, color clr) {
    if (ObjectFind(0, name) < 0) {
        ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
        ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
        ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
        ObjectSetInteger(0, name, OBJPROP_BACK, false);
        ObjectSetString(0, name, OBJPROP_FONT, "Segoe UI Semibold");
    }
    ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
    ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
    ObjectSetString(0, name, OBJPROP_TEXT, text);
    ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
    ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
    ObjectSetString(0, name, OBJPROP_TOOLTIP, text);   // a narrow cell is still readable on hover
}

// Single source of truth for this EA's object namespace.
string X9PFX() { return "GoldX9_"; }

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
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int PanelTextWidth(string text, int fontSize) {
    uint width = 0;
    uint height = 0;
    // TextSetFont wants tenths of a point as a negative size; a positive value is read as a
    // height in pixels and measures roughly half the run OBJPROP_FONTSIZE actually paints.
    if (!TextSetFont("Segoe UI Semibold", -fontSize * 10) || !TextGetSize(text, width, height) || width == 0)
        return PanelDpi(StringLen(text) * fontSize);
    return PanelDpi((int)width) + 2;   // TextGetSize is exact now; 2 px covers glyph overhang only
}

// Labels report OBJPROP_XSIZE only after MT5 has laid the text out, which happens after the
// frame is built, so each pass caches what it learned and the next pass fits from that.
void PanelAccLabel(string name, int slot, int &right, int &bottom) {
    static long wCache[80], hCache[80];
    if (slot < 0 || slot >= 80) return;
    long w = ObjectGetInteger(0, name, OBJPROP_XSIZE);
    long h = ObjectGetInteger(0, name, OBJPROP_YSIZE);
    if (w > 0 && h > 0) { wCache[slot] = w; hCache[slot] = h; }
    else { w = wCache[slot]; h = hCache[slot]; }
    if (w <= 0 || h <= 0) return;
    long lx = ObjectGetInteger(0, name, OBJPROP_XDISTANCE);
    long ly = ObjectGetInteger(0, name, OBJPROP_YDISTANCE);
    if (lx + w > right)  right  = (int)(lx + w);
    if (ly + h > bottom) bottom = (int)(ly + h);
}

string X9FieldMeaning(string field) {
    if (field == "Status")                  return "EA state: whether new entries are currently allowed.";
    if (field == "New York")                return "Current New York time used by the EA session clock.";
    if (field == "Panel clock")             return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use New York time.";
    if (field == "Trading Frequency")       return "Active trading frequency or manual strategy selection.";
    if (field == "Lotsizing Method")        return "Position sizing mode used for new trades.";
    if (field == "Risk Meter")              return "Current risk setting for the active sizing mode.";
    if (field == "Fixed Lots")              return "Fixed lot size used when manual sizing is selected.";
    if (field == "Risk Scaling")            return "Risk percentage applied to the balance when risk scaling is selected.";
    if (field == "Balance")                 return "Account balance in the account currency.";
    if (field == "Equity")                  return "Account equity including floating profit and loss.";
    if (field == "Max allowed DD")          return "Configured daily and total drawdown limits; Disabled means no limit.";
    if (field == "Current DD (Equity)")     return "Current equity drawdown from the panel equity peak.";
    if (field == "Open P/L")                return "Floating profit or loss on this EA's open trades.";
    if (field == "Realized P/L")            return "Closed net profit or loss including commission and swap.";
    if (field == "Total Trades")            return "Sum of closed trades across all strategies.";
    if (field == "Total Win")               return "Winning percentage across all closed trades.";
    if (field == "Total Net")               return "Realized net profit or loss for all strategies including costs.";
    if (field == "Total Lots")              return "Sum of configured lots for enabled strategies.";
    return "Panel value shown on the Gold X9 dashboard.";
}

string X9Tip(string field, string value) {
    return field + ": " + X9FieldMeaning(field) + "\nCurrent: " + value;
}

string X9ColumnMeaning(string field) {
    if (field == "#")      return "Strategy slot number in the portfolio.";
    if (field == "Magic")  return "Broker magic number that tags the strategy's orders and deals.";
    if (field == "Trades") return "Number of closed trades counted for the strategy.";
    if (field == "Win")    return "Percentage of closed trades that were profitable.";
    if (field == "Net")    return "Realized net profit or loss including commission and swap.";
    if (field == "Lots")   return "Current lot size allocated to the strategy.";
    return X9FieldMeaning(field);
}

string X9CellTip(string field, string strategy, string value) {
    return field + " for " + strategy + ": " + X9ColumnMeaning(field) + "\nCurrent: " + value;
}

void CreatePanelButton(string name, int x, int y, int w, int h, string text) {
    if (ObjectFind(0, name) < 0) {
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
    ObjectSetInteger(0, name, OBJPROP_COLOR, CLR_TEXT_BODY);
    ObjectSetInteger(0, name, OBJPROP_BGCOLOR, CLR_PANEL_BG);
    ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, CLR_PANEL_BG);   // flat: no visible box, just the +/- glyph
    ObjectSetString(0, name, OBJPROP_TEXT, text);
}

void ToggleX9PanelCollapsed() {
    g_lastVisualRefreshMs = 0; // Force immediate redraw
    if (g_panelCollapsed) {            // user expands; the renderer decides again whether it fits
        g_panelCollapsed = false;
        g_panelAutoCollapsed = false;
    } else if (g_panelAutoCollapsed) { // chart too small: nothing to expand into, keep it collapsed
        return;
    } else {
        g_panelCollapsed = true;
    }
}

void PollX9PanelButton() {
    // Visual Tester does not reliably deliver EA OnChartEvent callbacks. In the live terminal
    // the click event is reliable; polling there can consume a press before the queued click
    // event arrives, toggling twice and leaving the panel expanded on the first tap.
    if (!(bool)MQLInfoInteger(MQL_TESTER)) return;
    if (ObjectGetInteger(0, X9PFX() + "PanelToggle", OBJPROP_STATE) != 0) {
        ObjectSetInteger(0, X9PFX() + "PanelToggle", OBJPROP_STATE, false);
        ToggleX9PanelCollapsed();
    }
}

//+------------------------------------------------------------------+
//| Paint-order layering                                              |
//| MT5 paints chart objects in creation order, so executions and other|
//| objects created after the panel render on top of it. Recreating    |
//| only the X9 panel objects after a non-panel object appears puts    |
//| them back on top without touching foreign or native objects.       |
//+------------------------------------------------------------------+
void EnablePanelLayering() {
    if (g_origObjectCreateEvent < 0) {
        g_origObjectCreateEvent = (int)ChartGetInteger(0, CHART_EVENT_OBJECT_CREATE);
        g_origChartForeground = (int)ChartGetInteger(0, CHART_FOREGROUND);
    }
    if (g_origObjectCreateEvent == 0) ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, true);
    if (g_origChartForeground != 0) ChartSetInteger(0, CHART_FOREGROUND, false);
}

void RestorePanelLayering() {
    if (g_origObjectCreateEvent < 0) return;
    ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, g_origObjectCreateEvent != 0);
    ChartSetInteger(0, CHART_FOREGROUND, g_origChartForeground != 0);
    g_origObjectCreateEvent = -1;
    g_origChartForeground = -1;
}

void RestackPanelObjects() {
    ObjectsDeleteAll(0, X9PFX() + "Row_");
    ObjectDelete(0, X9PFX() + "Rule");
    ObjectDelete(0, X9PFX() + "SHD2");
    ObjectDelete(0, X9PFX() + "SHD1");
    ObjectDelete(0, X9PFX() + "BG");
    ObjectDelete(0, X9PFX() + "HDR");
    ObjectDelete(0, X9PFX() + "HAIR");
    ObjectDelete(0, X9PFX() + "Header");
    ObjectDelete(0, X9PFX() + "PanelToggle");
    g_panelRestack = false;
}

//+------------------------------------------------------------------+
//| Panel chrome: shadow pair, black card, header band, hairline      |
//| Same construction the other sleeves draw, so all 15 panels match. |
//+------------------------------------------------------------------+
void X9PanelFrame(int x, int y, int w, int h) {
    CreatePanelRect(X9PFX() + "SHD2", x + 5, y + 5, w, h, CLR_SHADOW2, CLR_SHADOW2);
    CreatePanelRect(X9PFX() + "SHD1", x + 2, y + 2, w, h, CLR_SHADOW1, CLR_SHADOW1);
    CreatePanelRect(X9PFX() + "BG",   x,     y,     w, h, CLR_PANEL_CARD, CLR_PANEL_BORDER);
    CreatePanelRect(X9PFX() + "HDR",  x,     y,     w, 32, CLR_PANEL_BG, CLR_PANEL_BORDER);
    CreatePanelRect(X9PFX() + "HAIR", x,     y + 32, w, 1, CLR_PANEL_BORDER, CLR_PANEL_BORDER);
}

void X9PanelTitle(int x, int y, int w, string text) {
    string hdr = X9PFX() + "Header";
    string btn = X9PFX() + "PanelToggle";
    CreatePanelLabel(hdr, x + 8, y + 8, text, 9, CLR_TEXT_BODY);
    ObjectSetString(0, hdr, OBJPROP_TOOLTIP,
        "Gold X9 panel for " + _Symbol + ": live EA state, account risk and strategy results.\n"
        "Use the minus/plus button to collapse or expand.");
    bool shownCollapsed = (g_panelCollapsed || g_panelAutoCollapsed);
    CreatePanelButton(btn, x + w - 29, y + 5, 22, 22, shownCollapsed ? "+" : "-");
    ObjectSetString(0, btn, OBJPROP_TOOLTIP,
        (g_panelAutoCollapsed && !g_panelCollapsed)
            ? "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it."
            : (g_panelCollapsed
                ? "Expand panel: show account metrics and the strategy grid."
                : "Collapse panel: hide account metrics and the strategy grid."));
}

// Title bar only: used for the user's collapse and for the automatic collapse on small charts.
void X9DrawCollapsedPanel(int x, int y, string headerText, int titleWidth) {
    ObjectsDeleteAll(0, X9PFX() + "Row_");
    ObjectDelete(0, X9PFX() + "Rule");
    X9PanelFrame(x, y, titleWidth, 32);
    X9PanelTitle(x, y, titleWidth, headerText);
    // The drawn header is wider than the measured one on scaled screens; the label's own
    // extent is authoritative, so re-fit the frame and slide the toggle clear of it.
    int cr = 0, cb = 0;
    PanelAccLabel(X9PFX() + "Header", 0, cr, cb);
    if (cr > 0) {
        titleWidth = MathMax(titleWidth, (cr - x - 8) + 8 + 29 + 8);
        X9PanelFrame(x, y, titleWidth, 32);
        X9PanelTitle(x, y, titleWidth, headerText);
    }
    ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Panel layout helpers: grid-aligned header, risk bar, status pill  |
//| Every dynamic object is named GoldX9_Row_<key>. Objects that were  |
//| not drawn in the current pass are swept at the end of the pass.    |
//+------------------------------------------------------------------+
string g_x9Seen[];
int    g_x9SeenN = 0;

// ---- Panel clock (display only) ------------------------------------------------------------
// nth = 1..4 for the nth Sunday of the month, -1 for the last Sunday. Returns 00:00 of that day.
datetime X9SundayOfMonth(int year, int month, int nth) {
    MqlDateTime d;
    ZeroMemory(d);
    if (nth > 0) {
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

// European summer time: last Sunday of March 01:00 UTC to last Sunday of October 01:00 UTC.
bool X9EuDstActive(datetime utc) {
    MqlDateTime d;
    TimeToStruct(utc, d);
    datetime start = X9SundayOfMonth(d.year, 3, -1) + 3600;
    datetime end   = X9SundayOfMonth(d.year, 10, -1) + 3600;
    return (utc >= start && utc < end);
}

// Sydney summer time: first Sunday of October 02:00 AEST to first Sunday of April 03:00 AEDT (= 02:00 AEST).
bool X9SydneyDstActive(datetime utc) {
    datetime stdLocal = utc + 10 * 3600;
    MqlDateTime d;
    TimeToStruct(stdLocal, d);
    datetime endApr   = X9SundayOfMonth(d.year, 4, 1) + 2 * 3600;
    datetime startOct = X9SundayOfMonth(d.year, 10, 1) + 2 * 3600;
    return (stdLocal < endApr || stdLocal >= startOct);
}

string X9PanelTzName(ENUM_PANEL_TZ tz) {
    switch (tz) {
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

// UTC offset and zone tag right now. Returns false for zones handled elsewhere (New York, Local).
bool X9PanelZoneNow(ENUM_PANEL_TZ tz, datetime utc, int &offSec, string &tag) {
    bool dst = false;
    switch (tz) {
        case PANEL_TZ_LAGOS:     offSec = 3600;  tag = "WAT, UTC+1";   return true;
        case PANEL_TZ_DUBAI:     offSec = 14400; tag = "GST, UTC+4";   return true;
        case PANEL_TZ_KOLKATA:   offSec = 19800; tag = "IST, UTC+5:30"; return true;
        case PANEL_TZ_SHANGHAI:  offSec = 28800; tag = "CST, UTC+8";   return true;
        case PANEL_TZ_TOKYO:     offSec = 32400; tag = "JST, UTC+9";   return true;
        case PANEL_TZ_LONDON:
            dst = X9EuDstActive(utc);
            offSec = dst ? 3600 : 0;
            tag = dst ? "BST, UTC+1" : "GMT, UTC+0";
            return true;
        case PANEL_TZ_FRANKFURT:
            dst = X9EuDstActive(utc);
            offSec = dst ? 7200 : 3600;
            tag = dst ? "CEST, UTC+2" : "CET, UTC+1";
            return true;
        case PANEL_TZ_SYDNEY:
            dst = X9SydneyDstActive(utc);
            offSec = dst ? 39600 : 36000;
            tag = dst ? "AEDT, UTC+11" : "AEST, UTC+10";
            return true;
    }
    return false;
}

// Caption, time text ("HH:MM" or "clock unresolved") and tooltip for the chosen display zone.
// New York keeps using the EA's own clock string so the default looks exactly as before.
void X9PanelClock(string &cap, string &val, string &tip) {
    ENUM_PANEL_TZ tz = InpPanelTimezone;
    cap = X9PanelTzName(tz);
    if (tz == PANEL_TZ_NY) {
        val = GetNYTimeString();
        int n = StringLen(val);
        if (n > 3 && StringSubstr(val, n - 3) == " NY") val = StringSubstr(val, 0, n - 3);
        tip = X9Tip("New York", val);
        return;
    }
    if (tz == PANEL_TZ_LOCAL) {
        val = TimeToString(TimeLocal(), TIME_MINUTES);
        tip = X9Tip("Panel clock", "Local / PC time " + val);
        return;
    }
    datetime utc = TimeGMT();
    int off = 0;
    string tag = "";
    if (utc <= 0 || !X9PanelZoneNow(tz, utc, off, tag)) {
        val = "clock unresolved";
        tip = X9Tip("Panel clock", cap + ": " + val);
        return;
    }
    val = TimeToString(utc + off, TIME_MINUTES);
    tip = X9Tip("Panel clock", cap + " " + val + " (" + tag + ")");
}

string X9Mono() { return "Consolas"; }

double g_x9Scale = 1.0;   // spacing scale: panel text size / 9 pt (the design size)
int PanelS(int px) { return PanelDpi((int)MathRound(px * g_x9Scale)); }

string X9RowName(string key) {
    string n = X9PFX() + "Row_" + key;
    if (g_x9SeenN >= ArraySize(g_x9Seen)) ArrayResize(g_x9Seen, g_x9SeenN + 64);
    g_x9Seen[g_x9SeenN++] = n;
    return n;
}

int PanelTextWidthF(string text, int fontSize, string font) {
    uint w = 0, h = 0;
    if (!TextSetFont(font, -fontSize * 10) || !TextGetSize(text, w, h) || w == 0)
        return PanelDpi((int)(StringLen(text) * fontSize * 0.75));
    return PanelDpi((int)w) + 2;
}

int PanelTextH(int fontSize) { return PanelDpi((int)MathRound(fontSize * 1.75)); }

void PanelLabelAt(string key, int x, int y, string text, int fontSize, color clr,
                  ENUM_ANCHOR_POINT anchor, string tip = "") {
    if (text == "") return;                      // an empty OBJ_LABEL paints the word "Label"
    string name = X9RowName(key);
    if (ObjectFind(0, name) < 0) {
        ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
        ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
        ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
        ObjectSetInteger(0, name, OBJPROP_BACK, false);
    }
    ObjectSetString(0, name, OBJPROP_FONT, X9Mono());
    ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
    ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
    ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
    ObjectSetString(0, name, OBJPROP_TEXT, text);
    ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
    ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
    ObjectSetString(0, name, OBJPROP_TOOLTIP, (tip == "") ? text : tip);
}

void PanelRectAt(string key, int x, int y, int w, int h, color bg, color bdr, string tip = "\n") {
    if (w <= 0 || h <= 0) return;
    string name = X9RowName(key);
    CreatePanelRect(name, x, y, w, h, bg, bdr);
    ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);   // "\n" = no hover tooltip
}

// Caption on the left edge of its cell, value on the right edge, same bottom line.
void PanelKV(string key, int cellX, int cellW, int yBottom, string cap, string val, color valClr,
             int capFont, int valFont, string tipField, string tipVal) {
    string tip = X9Tip(tipField, tipVal);
    PanelLabelAt(key + "k", cellX,         yBottom, cap, capFont, CLR_TEXT_MUTED, ANCHOR_LEFT_LOWER,  tip);
    PanelLabelAt(key + "v", cellX + cellW, yBottom, val, valFont, valClr,         ANCHOR_RIGHT_LOWER, tip);
}

// 1234.5 -> "1,234.50"; sign=true adds "+" to positives. A value that rounds to 0.00 has no sign.
string X9Money(double v, bool sign) {
    bool isNeg = (v <= -0.005);
    bool isPos = (v >=  0.005);
    string s   = DoubleToString(MathAbs(v), 2);
    int dot    = StringFind(s, ".");
    string ip  = (dot >= 0) ? StringSubstr(s, 0, dot) : s;
    string fp  = (dot >= 0) ? StringSubstr(s, dot)    : "";
    string out = "";
    int n = StringLen(ip);
    for (int i = 0; i < n; i++) {
        if (i > 0 && (n - i) % 3 == 0) out += ",";
        out += StringSubstr(ip, i, 1);
    }
    return (isNeg ? "-" : ((sign && isPos) ? "+" : "")) + out + fp;
}

string X9BadgeText(string s) {
    string d = ShortToString(183);   // middle dot
    if (s == "Algo trading off (toolbar)")     return "ALGO OFF " + d + " toolbar";
    if (s == "Algo trading off (EA settings)") return "ALGO OFF " + d + " EA settings";
    if (s == "Trading disabled (account)")     return "DISABLED " + d + " account";
    if (s == "Market closed")                  return "MARKET CLOSED";
    if (s == "Trading active")                 return "ACTIVE";
    return s;   // breach / news states are already upper case
}

string X9FreqShort() {
    switch (TradeFrequency) {
        case Extremely_Low:             return "Extremely low";
        case Low:                       return "Low";
        case Moderate:                  return "Moderate";
        case High:                      return "High";
        case Very_High:                 return "Very high";
        case Manual_Strategy_Selection: return "Manual";
    }
    return EnumToString(TradeFrequency);
}

string X9LotShort() {
    switch (Lotsizing_Method) {
        case Manual_Lotsize:   return "Fixed lots";
        case Tiered_Lotsizing: return "Tiered";
        case RiskScaleFactor:  return "Risk scaling";
    }
    return EnumToString(Lotsizing_Method);
}

string X9RiskCap() {
    switch (Lotsizing_Method) {
        case Tiered_Lotsizing: return "Risk meter";
        case RiskScaleFactor:  return "Risk scaling";
    }
    return "Fixed lots";
}

string X9RiskTipField() {
    switch (Lotsizing_Method) {
        case Tiered_Lotsizing: return "Risk Meter";
        case RiskScaleFactor:  return "Risk Scaling";
    }
    return "Fixed Lots";
}

//+------------------------------------------------------------------+
//| Render VaultBreak-Style Segoe UI Collapsible Info Panel           |
//+------------------------------------------------------------------+
void RenderInfoPanel() {
    if (!ShowInfoPanel || !X9VisualMode()) return;
    PanelThemeApply();
    PollX9PanelButton();
    EnablePanelLayering();

    ulong tick = GetTickCount64();
    bool restack = g_panelRestack;
    if (!restack && g_lastVisualRefreshMs > 0 && tick - g_lastVisualRefreshMs < 1000) return;

    int chartWidth = PanelPlotW();
    int chartHeight = PanelPlotH();
    if (chartWidth <= 0 || chartHeight <= 0) return;
    double equityNow = AccountInfoDouble(ACCOUNT_EQUITY);
    if (g_panelPeakEquity <= 0.0 || equityNow > g_panelPeakEquity) g_panelPeakEquity = equityNow;
    g_lastVisualRefreshMs = tick;
    if (restack) RestackPanelObjects();
    int x = 15, y = 15;
    int bodyFont = X9_PANEL_FONT_PT;
    if (chartWidth < 500) bodyFont = MathMin(bodyFont, 8);
    int rowHeight = PanelDpi(bodyFont * 2 + 2);

    // Collapsed the frame is exactly the title plus the toggle; expanded it grows to the widest
    // body line and no further, so it never sits wider than its own contents.
    string headerText = "Gold X9 | " + _Symbol;
    int titleWidth = PanelTextWidth(headerText, 9) + 8 + 29 + 8;
    int panelWidth = titleWidth;

    if (g_panelCollapsed) {
        g_panelAutoCollapsed = false;
        X9DrawCollapsedPanel(x, y, headerText, titleWidth);
        return;
    }

    // Read Account & P/L Metrics
    double balance = AccountInfoDouble(ACCOUNT_BALANCE);
    double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
    string accountCurrency = AccountInfoString(ACCOUNT_CURRENCY);
    if (accountCurrency == "") accountCurrency = "USD";

    double openPL = 0.0;
    for (int p = PositionsTotal() - 1; p >= 0; p--) {
        if (posinfo.SelectByIndex(p)) {
            if (posinfo.Magic() >= InpMagic && posinfo.Magic() <= InpMagic + 20 && posinfo.Symbol() == TradeSym) {
                openPL += posinfo.Profit() + posinfo.Swap();
            }
        }
    }

    double totalRealizedPL = 0.0;
    int stratTrades[9] = {0}, stratWins[9] = {0};
    double stratPL[9] = {0.0};

    if (HistorySelect(0, TimeCurrent() + 86400)) {
        int totalDeals = HistoryDealsTotal();
        for (int d = 0; d < totalDeals; d++) {
            ulong ticket = HistoryDealGetTicket(d);
            if (ticket == 0) continue;

            long magic = HistoryDealGetInteger(ticket, DEAL_MAGIC);
            if (magic < InpMagic || magic > InpMagic + 20) continue;
            if (HistoryDealGetString(ticket, DEAL_SYMBOL) != TradeSym) continue;

            ENUM_DEAL_ENTRY entry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(ticket, DEAL_ENTRY);
            if (entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_INOUT) {
                double p = HistoryDealGetDouble(ticket, DEAL_PROFIT);
                double comm = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
                double swap = HistoryDealGetDouble(ticket, DEAL_SWAP);
                double netP = p + comm + swap;

                totalRealizedPL += netP;

                int sIdx = (int)(magic - InpMagic - 1);
                if (sIdx >= 0 && sIdx < 9) {
                    stratTrades[sIdx]++;
                    if (netP >= 0.0) stratWins[sIdx]++;
                    stratPL[sIdx] += netP;
                }
            }
        }
    }

    double maxAllowedDD = 0.0;
    string maxDDText = "Disabled";
    if (MaxDailyDDPercent > 0.0 && MaxTotalDDPercent > 0.0) {
        maxDDText = DoubleToString(MaxDailyDDPercent, 1) + "% daily / " + DoubleToString(MaxTotalDDPercent, 1) + "% total";
        maxAllowedDD = MaxTotalDDPercent;
    } else if (MaxTotalDDPercent > 0.0) {
        maxDDText = DoubleToString(MaxTotalDDPercent, 1) + "%";
        maxAllowedDD = MaxTotalDDPercent;
    } else if (MaxDailyDDPercent > 0.0) {
        maxDDText = DoubleToString(MaxDailyDDPercent, 1) + "%";
        maxAllowedDD = MaxDailyDDPercent;
    }
    color maxDDColor = (maxAllowedDD > 0.0) ? CLR_TEXT_TITLE : CLR_TEXT_MUTED;
    double currentDD = (g_panelPeakEquity > 0.0) ? (g_panelPeakEquity - equity) / g_panelPeakEquity * 100.0 : 0.0;
    if (currentDD < 0.0) currentDD = 0.0;
    color ddClr = (maxAllowedDD <= 0.0) ? CLR_TEXT_MUTED
                : ((currentDD > maxAllowedDD * 0.66) ? CLR_TEXT_NEG : CLR_TEXT_POS);

    string statusStr = GetStatusText();
    color statusClr = (statusStr == "Trading active") ? CLR_TEXT_POS : CLR_TEXT_NEG;

    if (g_totalBreached)     { statusStr = "TOTAL DD BREACH"; statusClr = CLR_TEXT_NEG; }
    else if (g_dailyBreached){ statusStr = "DAILY DD BREACH"; statusClr = CLR_TEXT_NEG; }
    else if (News_Impact != NEWS_DISABLED && !NewsGuardIsTester() && !NewsGuardFeedOK()) { statusStr = "NEWS UNAVAILABLE"; statusClr = CLR_TEXT_TITLE; }
    else if (News_Flatten_Before && NewsGuardPreRelease()) { statusStr = "PRE-NEWS FLATTEN"; statusClr = CLR_TEXT_TITLE; }
    else if (NewsGuardBlackout())  { statusStr = "NEWS BLACKOUT"; statusClr = CLR_TEXT_TITLE; }


    // ------------------------------------------------------------------
    // Layout: status row | account grid | risk block | strategy table
    // ------------------------------------------------------------------
    g_x9SeenN = 0;
    g_x9Scale = bodyFont / 9.0;
    color  clrRule  = CLR_RULE;
    color  clrTrack = CLR_TRACK;
    color  clrCell  = CLR_TEXT_CELL;
    int    capFont  = bodyFont;
    int    valFont  = bodyFont;
    int    padX     = PanelS(12);
    int    pad      = PanelDpi(8);
    int    colGap   = PanelS(20);
    int    kvGap    = PanelS(8);
    int    rowH     = PanelDpi(20);   // fixed row pitch: vertical rhythm does not shrink with the font
    int    thV      = PanelTextH(valFont);
    string dotStr   = ShortToString(183);
    int    headH    = 33;   // header band (32) + hairline (1), drawn by X9PanelFrame

    // ---- status badge colours (red = off/breach, amber = warning, green = active)
    int   bi  = (statusClr == CLR_TEXT_POS) ? 2 : ((statusClr == CLR_TEXT_TITLE) ? 1 : 0);
    color bBg = CLR_BADGE_BG[bi], bTx = CLR_BADGE_TX[bi], bBd = CLR_BADGE_BD[bi];
    string badgeText = X9BadgeText(statusStr);

    // ---- session clock (value is amber only while the clock is unresolved)
    string sessK = "", nyVal = "", sessTip = "";
    X9PanelClock(sessK, nyVal, sessTip);
    string sessV   = dotStr + " " + nyVal;
    color  sessClr = (StringFind(nyVal, "unresolved") >= 0) ? CLR_TEXT_TITLE : CLR_TEXT_MUTED;

    // ---- account grid (row-major: Balance | Open P/L, Equity | Realized P/L)
    color openClr = (openPL > 0.005) ? CLR_TEXT_POS : ((openPL < -0.005) ? CLR_TEXT_NEG : CLR_TEXT_BODY);
    color realClr = (totalRealizedPL > 0.005) ? CLR_TEXT_POS : ((totalRealizedPL < -0.005) ? CLR_TEXT_NEG : CLR_TEXT_BODY);
    string acK[4], acV[4], acTipField[4], acTipVal[4];
    color  acC[4];
    acK[0] = "Balance";      acV[0] = X9Money(balance, false);         acC[0] = CLR_TEXT_BODY; acTipField[0] = "Balance";
    acK[1] = "Open P/L";     acV[1] = X9Money(openPL, true);           acC[1] = openClr;       acTipField[1] = "Open P/L";
    acK[2] = "Equity";       acV[2] = X9Money(equity, false);          acC[2] = CLR_TEXT_BODY; acTipField[2] = "Equity";
    acK[3] = "Realized P/L"; acV[3] = X9Money(totalRealizedPL, true);  acC[3] = realClr;       acTipField[3] = "Realized P/L";
    for (int i = 0; i < 4; i++) acTipVal[i] = accountCurrency + " " + acV[i];

    // ---- risk block
    bool   tiered   = (Lotsizing_Method == Tiered_Lotsizing);
    string rkCap    = X9RiskCap();
    string rkVal    = RiskRowValue();
    double rkPct    = MathMax(0.0, MathMin(100.0, TieredLotEff));
    string maxDDShort = maxDDText;
    if (MaxDailyDDPercent > 0.0 && MaxTotalDDPercent > 0.0)
        maxDDShort = DoubleToString(MaxDailyDDPercent, 1) + "% / " + DoubleToString(MaxTotalDDPercent, 1) + "%";
    string gK[4], gV[4], gTipField[4], gTipVal[4];
    color  gC[4];
    gK[0] = "Max allowed DD"; gV[0] = maxDDShort;                              gC[0] = maxDDColor;
    gTipField[0] = "Max allowed DD"; gTipVal[0] = maxDDText;
    gK[1] = "Current DD";     gV[1] = DoubleToString(currentDD, 1) + "%";      gC[1] = (maxAllowedDD <= 0.0) ? CLR_TEXT_BODY : ddClr;
    gTipField[1] = "Current DD (Equity)"; gTipVal[1] = gV[1];
    gK[2] = "Frequency";      gV[2] = X9FreqShort();                           gC[2] = CLR_TEXT_BODY;
    gTipField[2] = "Trading Frequency"; gTipVal[2] = TradeFrequencyLabel();
    gK[3] = "Lot sizing";     gV[3] = X9LotShort();                            gC[3] = CLR_TEXT_BODY;
    gTipField[3] = "Lotsizing Method"; gTipVal[3] = LotsizingMethodLabel();

    // ---- strategy table data
    string headings[6] = {"#", "Magic", "Trades", "Win", "Net", "Lots"};
    string cells[54];
    string totalCells[6];
    int    totalTrades = 0, totalWins = 0;
    double totalPL = 0.0, totalLots = 0.0;
    for (int i = 0; i < 9; i++) {
        bool traded  = (stratTrades[i] > 0);
        bool enabled = StratEnabled[i];
        totalTrades += stratTrades[i];
        totalWins   += stratWins[i];
        totalPL     += stratPL[i];
        if (enabled) totalLots += StrategyLots[i];
        cells[i * 6 + 0] = "S" + IntegerToString(i + 1);
        cells[i * 6 + 1] = IntegerToString(InpMagic + i + 1);
        cells[i * 6 + 2] = IntegerToString(stratTrades[i]);
        cells[i * 6 + 3] = traded ? StringFormat("%.0f%%", (double)stratWins[i] / stratTrades[i] * 100.0) : "-";
        cells[i * 6 + 4] = traded ? X9Money(stratPL[i], false) : "-";
        cells[i * 6 + 5] = enabled ? DoubleToString(StrategyLots[i], 2) : "-";
    }
    totalCells[0] = "Total";
    totalCells[1] = "";
    totalCells[2] = IntegerToString(totalTrades);
    totalCells[3] = (totalTrades > 0) ? StringFormat("%.0f%%", (double)totalWins / totalTrades * 100.0) : "-";
    totalCells[4] = X9Money(totalPL, false);
    totalCells[5] = DoubleToString(totalLots, 2);

    // ---- fit to the chart: normal layout, then tighter spacing, then a 7 pt font, then single-column cells.
    // The first tier whose widest block fits the available width wins; wide charts always get tier 0.
    int  columnWidths[6];
    bool dropped[6];
    int  dropOrder[6] = {1, 3, 2, 5, 0, 4};
    int  tableWidth = 0, visibleColumns = 0;
    int  kvNeed = 0, badgeW = 0, sessVW = 0, sessKW = 0, bdgPad = 0, need = 0;
    int  hdrRight = 0, hdrBottom = 0;
    bool stacked = false;
    int  fitTier = 3;
    int  availW  = chartWidth - 2 * x;
    PanelAccLabel(X9PFX() + "Header", 0, hdrRight, hdrBottom);
    for (int tier = 0; tier < 4; tier++) {
        valFont   = (tier >= 2) ? MathMin(bodyFont, 7) : bodyFont;
        capFont   = valFont;
        g_x9Scale = valFont / 9.0;
        padX      = (tier == 0) ? PanelS(12) : PanelS(8);
        colGap    = (tier == 0) ? PanelS(20) : PanelS(10);
        kvGap     = (tier == 0) ? PanelS(8)  : PanelS(6);
        bdgPad    = (tier == 0) ? PanelS(16) : PanelS(10);
        stacked   = (tier >= 3);
        thV       = PanelTextH(valFont);

        for (int c = 0; c < 6; c++) columnWidths[c] = PanelTextWidthF(headings[c], capFont, X9Mono());
        for (int i = 0; i < 9; i++)
            for (int c = 0; c < 6; c++)
                columnWidths[c] = MathMax(columnWidths[c], PanelTextWidthF(cells[i * 6 + c], valFont, X9Mono()));
        for (int c = 0; c < 6; c++)
            columnWidths[c] = MathMax(columnWidths[c], PanelTextWidthF(totalCells[c], valFont, X9Mono()));

        // Narrow chart: drop whole table columns by priority (Magic, Win, Trades, Lots, #, Net), keep at least three
        ArrayInitialize(dropped, false);
        for (int pass = 0; pass < 6; pass++) {
            tableWidth = 0; visibleColumns = 0;
            for (int c = 0; c < 6; c++) if (!dropped[c]) { tableWidth += columnWidths[c]; visibleColumns++; }
            tableWidth += (visibleColumns - 1) * 10;
            if (tableWidth <= availW - 2 * padX || visibleColumns <= 3) break;
            int victim = dropOrder[pass];
            if (!dropped[victim]) dropped[victim] = true;
        }

        kvNeed = 0;
        for (int i = 0; i < 4; i++) {
            kvNeed = MathMax(kvNeed, PanelTextWidthF(acK[i], capFont, X9Mono()) + kvGap + PanelTextWidthF(acV[i], valFont, X9Mono()));
            kvNeed = MathMax(kvNeed, PanelTextWidthF(gK[i],  capFont, X9Mono()) + kvGap + PanelTextWidthF(gV[i],  valFont, X9Mono()));
        }
        badgeW = PanelTextWidthF(badgeText, capFont, X9Mono()) + bdgPad;
        sessVW = PanelTextWidthF(sessV, valFont, X9Mono());
        sessKW = PanelTextWidthF(sessK, valFont, X9Mono());
        int widthA  = stacked ? (2 * padX + MathMax(badgeW, sessKW + kvGap + PanelTextWidthF(nyVal, valFont, X9Mono())))
                              : (2 * padX + badgeW + bdgPad + sessKW + PanelS(6) + sessVW);
        int widthKV = stacked ? (2 * padX + kvNeed) : (2 * padX + 2 * kvNeed + colGap);
        int widthRk = 2 * padX + PanelTextWidthF(rkCap, capFont, X9Mono()) + kvGap + PanelTextWidthF(rkVal, valFont, X9Mono());
        need = MathMax(widthA, MathMax(widthKV, widthRk));
        need = MathMax(need, tableWidth + 2 * padX);
        need = MathMax(need, titleWidth);
        if (hdrRight > 0) need = MathMax(need, (hdrRight - x) + 8 + 29 + 8);
        if (need <= availW) { fitTier = tier; break; }
    }
    panelWidth = need;
    if (fitTier == 0) panelWidth = MathMax(panelWidth, PanelS(380));   // 380 px design width when there is room
    if (panelWidth > availW) panelWidth = availW;


    // ---- section heights (computed first so the frame is created before any row object)
    int bandA    = PanelDpi(36);
    int gridRows = stacked ? 4 : 2;
    int secA = bandA + (stacked ? rowH : 0);   // stacked: the clock gets its own row under the badge
    int secB = 2 * pad + gridRows * rowH;
    int secC = tiered ? (pad + rowH + PanelDpi(2) + PanelDpi(4) + PanelDpi(8) + gridRows * rowH + pad)
                      : (pad + rowH + PanelDpi(4) + gridRows * rowH + pad);
    int tableH = rowH + 1 + PanelDpi(2) + 9 * rowH + PanelDpi(2) + 1 + PanelDpi(2) + rowH + PanelDpi(8);
    int panelHeight = headH + secA + secB + secC + tableH;

    // ---- not enough chart left for even the smallest layout: collapse outright. The same test runs every
    // pass (timer and chart-change events), so the panel expands again the moment it fits. The panel's own size
    // does not change the plot size, so there is no feedback loop and no margin is needed.
    bool fitsW = (need <= availW);
    bool fitsH = (y + panelHeight + PanelDpi(10) <= chartHeight);
    g_panelAutoCollapsed = !(fitsW && fitsH);
    if (g_panelAutoCollapsed) {
        X9DrawCollapsedPanel(x, y, headerText, titleWidth);
        return;
    }

    X9PanelFrame(x, y, panelWidth, panelHeight);
    X9PanelTitle(x, y, panelWidth, headerText);

    int innerW = panelWidth - 2 * padX;
    int cellW  = (innerW - colGap) / 2;
    int leftX  = x + padX;
    int rightX = x + padX + cellW + colGap;
    int edgeR  = x + panelWidth - padX;

    // ---- A: status badge (left) and session clock (right)
    int secTop = y + headH;
    int badgeH = PanelDpi(20);
    int badgeY = secTop + (bandA - badgeH) / 2;
    PanelRectAt("badge", leftX, badgeY, badgeW, badgeH, bBg, bBd, X9Tip("Status", statusStr));
    PanelLabelAt("badgeT", leftX + badgeW / 2, badgeY + badgeH / 2, badgeText, capFont, bTx, ANCHOR_CENTER, X9Tip("Status", statusStr));
    if (!stacked) {
        int sessYb = secTop + (secA + thV) / 2;
        PanelLabelAt("sessV", edgeR, sessYb, sessV, valFont, sessClr, ANCHOR_RIGHT_LOWER, sessTip);
        PanelLabelAt("sessK", edgeR - sessVW - PanelS(6), sessYb, sessK, valFont, CLR_TEXT_BODY, ANCHOR_RIGHT_LOWER, sessTip);
    } else {
        int sessYb = secTop + bandA + rowH - PanelDpi(2);
        PanelLabelAt("sessK", leftX, sessYb, sessK, valFont, CLR_TEXT_BODY, ANCHOR_LEFT_LOWER, sessTip);
        PanelLabelAt("sessV", edgeR, sessYb, nyVal, valFont, sessClr, ANCHOR_RIGHT_LOWER, sessTip);
    }
    PanelRectAt("ruleA", x + 1, secTop + secA - 1, panelWidth - 2, 1, clrRule, clrRule);

    // ---- B: account grid
    int topB = secTop + secA;
    int ordB[4] = {0, 1, 2, 3};
    if (stacked) { ordB[1] = 2; ordB[2] = 1; }   // single column reads Balance, Equity, Open P/L, Realized P/L
    for (int k = 0; k < 4; k++) {
        int idx = ordB[k];
        int row = stacked ? k : k / 2;
        int cx  = (stacked || (k % 2 == 0)) ? leftX : rightX;
        int cw  = stacked ? innerW : cellW;
        int yb  = topB + pad + row * rowH + rowH - PanelDpi(2);
        PanelKV("a" + IntegerToString(idx), cx, cw, yb, acK[idx], acV[idx], acC[idx], capFont, valFont, acTipField[idx], acTipVal[idx]);
    }
    PanelRectAt("ruleB", x + 1, topB + secB - 1, panelWidth - 2, 1, clrRule, clrRule);

    // ---- C: risk row, bar (tiered sizing only), drawdown / settings grid
    int topC   = topB + secB;
    int rkTop  = topC + pad;
    int rkYb   = rkTop + rowH - PanelDpi(2);
    PanelKV("rk", leftX, innerW, rkYb, rkCap, rkVal, CLR_TEXT_BODY, capFont, valFont, X9RiskTipField(), rkVal);
    int gridTop;
    if (tiered) {
        int barY = rkTop + rowH + PanelDpi(2);
        int barH = PanelDpi(4);
        string barTip = X9Tip("Risk Meter", rkVal);
        PanelRectAt("rbT", leftX, barY, innerW, barH, clrTrack, clrTrack, barTip);
        int fillW = (int)MathRound(innerW * rkPct / 100.0);
        PanelRectAt("rbF", leftX, barY, fillW, barH, CLR_TEXT_POS, CLR_TEXT_POS, barTip);
        gridTop = barY + barH + PanelDpi(8);
    } else {
        gridTop = rkTop + rowH + PanelDpi(4);
    }
    for (int k = 0; k < 4; k++) {
        int row = stacked ? k : k / 2;
        int cx  = (stacked || (k % 2 == 0)) ? leftX : rightX;
        int cw  = stacked ? innerW : cellW;
        int yb  = gridTop + row * rowH + rowH - PanelDpi(2);
        PanelKV("g" + IntegerToString(k), cx, cw, yb, gK[k], gV[k], gC[k], capFont, valFont, gTipField[k], gTipVal[k]);
    }
    PanelRectAt("ruleC", x + 1, topC + secC - 1, panelWidth - 2, 1, clrRule, clrRule);

    // ---- D: strategy table. Columns spread evenly, first column left, the rest right-aligned.
    int visCol[6], colLeft[6], visible = 0;
    for (int c = 0; c < 6; c++) {
        if (dropped[c]) continue;
        visCol[visible++] = c;
    }
    int visibleSumW = 0;
    for (int k = 0; k < visible; k++) visibleSumW += columnWidths[visCol[k]];
    int gapPx = 10;
    if (visible > 1) gapPx = MathMax(10, (innerW - visibleSumW) / (visible - 1));
    int cursor = leftX;
    for (int k = 0; k < visible; k++) {
        colLeft[k] = cursor;
        cursor += columnWidths[visCol[k]] + gapPx;
    }
    if (visible > 0) colLeft[visible - 1] = edgeR - columnWidths[visCol[visible - 1]];

    int tblTop = topC + secC;
    int hdrYb  = tblTop + rowH - PanelDpi(2);
    for (int k = 0; k < visible; k++) {
        int c = visCol[k];
        int ax = (c == 0) ? colLeft[k] : colLeft[k] + columnWidths[c];
        PanelLabelAt("h" + IntegerToString(c), ax, hdrYb, headings[c], capFont, CLR_TEXT_TITLE,
                     (c == 0) ? ANCHOR_LEFT_LOWER : ANCHOR_RIGHT_LOWER,
                     headings[c] + ": " + X9ColumnMeaning(headings[c]));
    }
    PanelRectAt("ruleH", x + 1, tblTop + rowH, panelWidth - 2, 1, clrRule, clrRule);

    int rowsTop = tblTop + rowH + 1 + PanelDpi(2);
    for (int i = 0; i < 9; i++) {
        bool traded = (stratTrades[i] > 0);
        color netClr = !traded ? CLR_TEXT_MUTED
                     : (stratPL[i] > 0.0 ? CLR_TEXT_POS : (stratPL[i] < 0.0 ? CLR_TEXT_NEG : CLR_TEXT_BODY));
        string stratName = "Strategy " + cells[i * 6 + 0] + " (Magic " + cells[i * 6 + 1] + ")";
        int yb = rowsTop + i * rowH + rowH - PanelDpi(2);
        for (int k = 0; k < visible; k++) {
            int c = visCol[k];
            string txt = cells[i * 6 + c];
            color cellClr = (c == 4) ? netClr : ((txt == "-") ? CLR_TEXT_MUTED : clrCell);
            int ax = (c == 0) ? colLeft[k] : colLeft[k] + columnWidths[c];
            PanelLabelAt("c" + IntegerToString(i) + "_" + IntegerToString(c), ax, yb, txt, valFont, cellClr,
                         (c == 0) ? ANCHOR_LEFT_LOWER : ANCHOR_RIGHT_LOWER,
                         X9CellTip(headings[c], stratName, txt));
        }
    }

    int totRuleY = rowsTop + 9 * rowH + PanelDpi(2);
    PanelRectAt("ruleT", x + 1, totRuleY, panelWidth - 2, 1, clrRule, clrRule);
    int totYb = totRuleY + 1 + PanelDpi(2) + rowH - PanelDpi(2);
    color totalNetClr = (totalPL > 0.0) ? CLR_TEXT_POS : (totalPL < 0.0 ? CLR_TEXT_NEG : CLR_TEXT_BODY);
    for (int k = 0; k < visible; k++) {
        int c = visCol[k];
        if (totalCells[c] == "") continue;   // Magic column stays blank on the Total row
        int ax = (c == 0) ? colLeft[k] : colLeft[k] + columnWidths[c];
        string tip = (c == 0) ? "Total: Aggregated metrics for all nine strategies."
                   : (c == 2) ? X9Tip("Total Trades", totalCells[c])
                   : (c == 3) ? X9Tip("Total Win", totalCells[c])
                   : (c == 4) ? X9Tip("Total Net", totalCells[c])
                   :            X9Tip("Total Lots", totalCells[c]);
        PanelLabelAt("t" + IntegerToString(c), ax, totYb, totalCells[c], valFont,
                     (c == 4) ? totalNetClr : clrCell,
                     (c == 0) ? ANCHOR_LEFT_LOWER : ANCHOR_RIGHT_LOWER, tip);
    }

    // Sweep: remove every old Row_ object that this pass did not draw (previous layout, dropped
    // columns, the bar when sizing is not tiered), plus the retired "Rule" object.
    ObjectDelete(0, X9PFX() + "Rule");
    string pfxRow = X9PFX() + "Row_";
    for (int oi = ObjectsTotal(0, 0, -1) - 1; oi >= 0; oi--) {
        string objName = ObjectName(0, oi, 0, -1);
        if (StringFind(objName, pfxRow) != 0) continue;
        bool keep = false;
        for (int s = 0; s < g_x9SeenN; s++) if (g_x9Seen[s] == objName) { keep = true; break; }
        if (!keep) ObjectDelete(0, objName);
    }
    ChartRedraw(0);
}

void DeleteInfoPanel() {
    ObjectsDeleteAll(0, X9PFX() + "Row_");
    ObjectDelete(0, X9PFX() + "Rule");
    ObjectDelete(0, X9PFX() + "SHD2");
    ObjectDelete(0, X9PFX() + "SHD1");
    ObjectDelete(0, X9PFX() + "BG");
    ObjectDelete(0, X9PFX() + "HDR");
    ObjectDelete(0, X9PFX() + "HAIR");
    ObjectDelete(0, X9PFX() + "Header");
    ObjectDelete(0, X9PFX() + "PanelToggle");
    g_panelAutoCollapsed = false;
    g_panelRestack = false;
    RestorePanelLayering();
}

//+------------------------------------------------------------------+
//| Chart Event Handler for Panel Collapse Toggle                    |
//+------------------------------------------------------------------+
void ProcessVisualChartEvent(const int id, const long& lparam, const double& dparam, const string& sparam) {
    if (id == CHARTEVENT_OBJECT_CLICK) {
        if (sparam == X9PFX() + "PanelToggle") {
            // Only a still-pending press toggles here; the Visual Tester poll may have
            // already consumed it and cleared the button state.
            if (ObjectGetInteger(0, X9PFX() + "PanelToggle", OBJPROP_STATE) != 0) {
                ObjectSetInteger(0, X9PFX() + "PanelToggle", OBJPROP_STATE, false);
                ToggleX9PanelCollapsed();
            }
            g_lastVisualRefreshMs = 0;
            RenderInfoPanel();
        }
    } else if (id == CHARTEVENT_CHART_CHANGE) {
        DrawGradientBackground();
        if (ShowSpreadIndicator) UpdateSpreadIndicator();
        g_lastVisualRefreshMs = 0;
        RenderInfoPanel();
    } else if (id == CHARTEVENT_OBJECT_CREATE) {
        // Anything drawn after the panel paints above it; queue a panel rebuild.
        if (StringFind(sparam, X9PFX() + "") != 0) {
            g_panelRestack = true;
            g_lastVisualRefreshMs = 0;
            RenderInfoPanel();
        }
    }
}
