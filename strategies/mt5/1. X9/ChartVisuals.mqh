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
bool    g_panelCollapsed = false;
bool    g_panelRestack = false;
int     g_origObjectCreateEvent = -1;
int     g_origChartForeground = -1;
ulong   g_lastVisualRefreshMs = 0;
int     g_gradientWidth = 0;
int     g_gradientHeight = 0;
color   g_gradientColor = clrNONE;

//+------------------------------------------------------------------+
//| Panel theme                                                      |
//| One input repaints every panel object. DARK is the sleeve default;|
//| LIGHT is the dim-light card used on pale chart backgrounds.       |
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

void PanelThemeApply() {
    bool light = (InpPanelTheme == PANEL_THEME_LIGHT);
    CLR_PANEL_CARD   = light ? C'246,248,251' : clrBlack;
    CLR_PANEL_BG     = light ? C'226,231,238' : C'18,22,28';
    CLR_PANEL_BORDER = light ? C'150,162,178' : C'52,68,92';
    CLR_SHADOW2      = light ? C'198,204,212' : C'6,6,6';
    CLR_SHADOW1      = light ? C'214,219,226' : C'12,12,12';
    CLR_TEXT_TITLE   = light ? C'150,86,10'   : C'239,159,39';
    CLR_TEXT_BODY    = light ? C'38,46,58'    : C'190,210,236';
    CLR_TEXT_MUTED   = light ? C'104,116,134' : C'140,158,185';
    CLR_TEXT_POS     = light ? C'18,122,86'   : C'93,202,165';
    CLR_TEXT_NEG     = light ? C'178,44,44'   : C'226,75,74';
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
    ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, CLR_PANEL_BORDER);
    ObjectSetString(0, name, OBJPROP_TEXT, text);
}

void PollX9PanelButton() {
    // Visual Tester does not reliably deliver EA OnChartEvent callbacks.
    if (ObjectGetInteger(0, X9PFX() + "PanelToggle", OBJPROP_STATE) != 0) {
        ObjectSetInteger(0, X9PFX() + "PanelToggle", OBJPROP_STATE, false);
        g_panelCollapsed = !g_panelCollapsed;
        g_lastVisualRefreshMs = 0;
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
    CreatePanelLabel(X9PFX() + "Header", x + 8, y + 8, text, 9, CLR_TEXT_BODY);
    CreatePanelButton(X9PFX() + "PanelToggle", x + w - 29, y + 5, 22, 22, g_panelCollapsed ? "+" : "-");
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
    g_lastVisualRefreshMs = tick;
    if (restack) RestackPanelObjects();
    int x = 15, y = 15;
    int bodyFont = (chartWidth < 500) ? 8 : 9;
    int rowHeight = PanelDpi(bodyFont * 2 + 2);

    // Collapsed the frame is exactly the title plus the toggle; expanded it grows to the widest
    // body line and no further, so it never sits wider than its own contents.
    string headerText = "Gold X9 | " + _Symbol;
    int titleWidth = PanelTextWidth(headerText, 9) + 8 + 29 + 8;
    int panelWidth = titleWidth;

    if (g_panelCollapsed) {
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

    string statusStr = "NORMAL";
    color statusClr = CLR_TEXT_POS;

    if (g_totalBreached)     { statusStr = "TOTAL DD BREACH"; statusClr = CLR_TEXT_NEG; }
    else if (g_dailyBreached){ statusStr = "DAILY DD BREACH"; statusClr = CLR_TEXT_NEG; }
    else if (News_Impact != NEWS_DISABLED && !NewsGuardIsTester() && !NewsGuardFeedOK()) { statusStr = "NEWS UNAVAILABLE"; statusClr = CLR_TEXT_TITLE; }
    else if (News_Flatten_Before && NewsGuardPreRelease()) { statusStr = "PRE-NEWS FLATTEN"; statusClr = CLR_TEXT_TITLE; }
    else if (NewsGuardBlackout())  { statusStr = "NEWS BLACKOUT"; statusClr = CLR_TEXT_TITLE; }

    string rowCaps[6] = {"Status", "New York", "Balance", "Equity", "Open P/L", "Realized P/L"};
    string rowVals[6];
    color rowColors[6];
    rowVals[0] = statusStr; rowColors[0] = statusClr;
    rowVals[1] = GetNYTimeString(); rowColors[1] = CLR_TEXT_MUTED;
    rowVals[2] = StringFormat("%s%.2f", accountCurrency, balance); rowColors[2] = CLR_TEXT_BODY;
    rowVals[3] = StringFormat("%s%.2f", accountCurrency, equity); rowColors[3] = CLR_TEXT_BODY;
    rowVals[4] = StringFormat("%s%.2f", accountCurrency, openPL);
    rowColors[4] = (openPL < 0.0 || totalRealizedPL < 0.0) ? CLR_TEXT_BODY : CLR_TEXT_POS;
    rowVals[5] = StringFormat("%s%.2f", accountCurrency, totalRealizedPL); rowColors[5] = rowColors[4];
    int lineCount = ArraySize(rowVals);
    for (int i = 0; i < lineCount; i++) {
        int capW = PanelTextWidth(rowCaps[i] + "  ", bodyFont);
        panelWidth = MathMax(panelWidth, capW + PanelTextWidth(rowVals[i], bodyFont) + 16);
    }

    // Strategy grid: one row per strategy. A narrow chart drops whole columns by priority
    // instead of splitting every record across two lines. The Magic column stays: it is how
    // the user tells which strategy is actually trading on the account.
    string headings[5]   = {"#", "Magic", "Trades", "Win", "Net"};
    bool   rightAlign[5] = {false, true, true, true, true};
    string cells[45];
    for (int i = 0; i < 9; i++) {
        bool traded = (stratTrades[i] > 0);
        cells[i * 5 + 0] = "S" + IntegerToString(i + 1);
        cells[i * 5 + 1] = IntegerToString(InpMagic + i + 1);
        cells[i * 5 + 2] = IntegerToString(stratTrades[i]);
        cells[i * 5 + 3] = traded ? StringFormat("%.0f%%", (double)stratWins[i] / stratTrades[i] * 100.0) : "-";
        cells[i * 5 + 4] = traded ? StringFormat("%s%.2f", accountCurrency, stratPL[i]) : "-";
    }
    int columnWidths[5] = {0};
    for (int c = 0; c < 5; c++) columnWidths[c] = PanelTextWidth(headings[c], bodyFont);
    for (int i = 0; i < 9; i++)
        for (int c = 0; c < 5; c++)
            columnWidths[c] = MathMax(columnWidths[c], PanelTextWidth(cells[i * 5 + c], bodyFont));

    // Drop order: Magic, Trades, Win, index. Net P/L and the index survive last.
    int dropOrder[5] = {1, 2, 3, 0, 4};
    bool dropped[5];
    ArrayInitialize(dropped, false);
    int tableWidth = 0, visibleColumns = 0;
    for (int pass = 0; pass < 5; pass++) {
        tableWidth = 0; visibleColumns = 0;
        for (int c = 0; c < 5; c++) if (!dropped[c]) { tableWidth += columnWidths[c]; visibleColumns++; }
        tableWidth += (visibleColumns - 1) * 10;
        if (tableWidth <= chartWidth - 2 * x - 16 || visibleColumns <= 3) break;
        int victim = dropOrder[pass];
        if (!dropped[victim]) dropped[victim] = true;
    }
    panelWidth = MathMax(panelWidth, tableWidth + 16);

    panelWidth = MathMax(panelWidth, titleWidth);
    if (panelWidth > chartWidth - 2 * x) panelWidth = chartWidth - 2 * x;
    int gridGap = 10;
    int panelHeight = 40 + lineCount * rowHeight + gridGap + 10 * rowHeight + 8;
    X9PanelFrame(x, y, panelWidth, panelHeight);
    X9PanelTitle(x, y, panelWidth, headerText);
    int currY = y + 40;
    int row = 0;
    for (int i = 0; i < lineCount; i++) {
        int capW = PanelTextWidth(rowCaps[i] + "  ", bodyFont);
        CreatePanelLabel(X9PFX() + "Row_" + IntegerToString(row++), x + 8, currY, rowCaps[i], bodyFont, CLR_TEXT_MUTED);
        string vname = X9PFX() + "Row_" + IntegerToString(row++);
        CreatePanelLabel(vname, x + 8 + capW, currY, rowVals[i], bodyFont, rowColors[i]);
        ObjectSetString(0, vname, OBJPROP_TOOLTIP, rowCaps[i] + " " + rowVals[i]);
        currY += rowHeight;
    }

    // Fit the frame to what the account lines actually paint. PanelTextWidth under-reports on a
    // scaled display, so the drawn label extents decide the outer width and height. The grid is
    // laid out afterwards against that finished width.
    int fitRight = 0, fitBottom = 0, hdrRight = 0, hdrBottom = 0;
    PanelAccLabel(X9PFX() + "Header", 0, hdrRight, hdrBottom);
    for (int i = 0; i < row; i++) PanelAccLabel(X9PFX() + "Row_" + IntegerToString(i), i + 1, fitRight, fitBottom);
    if (fitRight > 0 && fitBottom > 0) {
        panelWidth  = MathMax(panelWidth,  (fitRight - x) + 8);
        panelWidth  = MathMax(panelWidth,  (hdrRight - x) + 8 + 29 + 8);
        panelHeight = MathMax(panelHeight, (fitBottom - y) + 8);
        if (panelWidth > chartWidth - 2 * x) panelWidth = chartWidth - 2 * x;
        X9PanelFrame(x, y, panelWidth, panelHeight);
        X9PanelTitle(x, y, panelWidth, headerText);
    }

    // Grid: quiet header and neutral activity columns keep strategy identity and Net P/L
    // as the two strongest scan targets. Columns stretch to the panel's inner right edge.
    int visCol[5], colLeft[5], visible = 0;
    for (int c = 0; c < 5; c++) {
        if (dropped[c]) continue;
        visCol[visible++] = c;
    }
    // Two groups. Identity (strategy + magic) hugs the left edge, the metric block
    // (trades, win%, net) hugs the right edge, and the slack collapses into one gutter
    // between them. A row then reads as a single record instead of four scattered pieces.
    int gapPx = 10;
    int idCount = 0, mCount = 0, idWidth = 0, mWidth = 0;
    for (int k = 0; k < visible; k++) {
        int c = visCol[k];
        if (c <= 1) { idCount++; idWidth += columnWidths[c]; }
        else        { mCount++;  mWidth  += columnWidths[c]; }
    }
    int rightEdge = x + panelWidth - 8;
    int metricLeft = rightEdge - mWidth - (mCount - 1) * gapPx;
    int idEnd = x + 8 + idWidth + (idCount > 0 ? (idCount - 1) * gapPx : 0);
    int gutter = MathMax(gapPx, metricLeft - idEnd);
    int cursor = x + 8;
    for (int k = 0; k < visible; k++) {
        int c = visCol[k];
        if (c > 1 && (k == 0 || visCol[k - 1] <= 1)) cursor = idEnd + gutter;
        colLeft[k] = cursor;
        cursor += columnWidths[c] + gapPx;
    }
    currY += gridGap;
    for (int k = 0; k < visible; k++) {
        int c = visCol[k];
        int hw = PanelTextWidth(headings[c], bodyFont);
        int hx = (c == 0 || !rightAlign[c]) ? colLeft[k] : colLeft[k] + columnWidths[c] - hw;
        CreatePanelLabel(X9PFX() + "Row_" + IntegerToString(row++), hx, currY, headings[c], bodyFont, CLR_TEXT_TITLE);
    }
    currY += rowHeight;
    for (int i = 0; i < 9; i++) {
        bool active = (stratTrades[i] > 0);
        color netClr = !active ? CLR_TEXT_MUTED
                      : (stratPL[i] > 0.0 ? CLR_TEXT_POS : (stratPL[i] < 0.0 ? CLR_TEXT_NEG : CLR_TEXT_BODY));
        for (int k = 0; k < visible; k++) {
            int c = visCol[k];
            int index = i * 5 + c;
            int cw = PanelTextWidth(cells[index], bodyFont);
            int px = (c == 0 || !rightAlign[c]) ? colLeft[k] : colLeft[k] + columnWidths[c] - cw;
            color cellClr = (c == 0) ? CLR_TEXT_BODY : ((c == 4) ? netClr : (active ? CLR_TEXT_BODY : CLR_TEXT_MUTED));
            CreatePanelLabel(X9PFX() + "Row_" + IntegerToString(row++), px, currY, cells[index], bodyFont, cellClr);
        }
        currY += rowHeight;
    }
    for (int i = row; i < 64; i++) ObjectDelete(0, X9PFX() + "Row_" + IntegerToString(i));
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
    g_panelRestack = false;
    RestorePanelLayering();
}

//+------------------------------------------------------------------+
//| Chart Event Handler for Panel Collapse Toggle                    |
//+------------------------------------------------------------------+
void ProcessVisualChartEvent(const int id, const long& lparam, const double& dparam, const string& sparam) {
    if (id == CHARTEVENT_OBJECT_CLICK) {
        if (sparam == X9PFX() + "PanelToggle") {
            ObjectSetInteger(0, X9PFX() + "PanelToggle", OBJPROP_STATE, false);
            g_panelCollapsed = !g_panelCollapsed;
            g_lastVisualRefreshMs = 0; // Force immediate redraw
            RenderInfoPanel();
        }
    } else if (id == CHARTEVENT_CHART_CHANGE) {
        DrawGradientBackground();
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
