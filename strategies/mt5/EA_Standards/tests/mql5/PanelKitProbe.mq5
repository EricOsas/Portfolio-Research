//+------------------------------------------------------------------+
//|                                                  PanelKitProbe.mq5|
//| Compile-only probe: proves PanelKit.mqh (v2) builds and that every|
//| primitive the standard requires is reachable. No trading logic.   |
//+------------------------------------------------------------------+
#property strict
#include "../../PanelKit.mqh"

int OnInit() {
   PkSetPrefix("PROBE_PANEL_");
   PkSetOrigin(15, 15);
   PkThemeApply(PANEL_THEME_DARK);
   PkSetBodyFont(PK_FONT_BODY);
   PkBegin("Probe Panel | SYMBOL", false);

   int cw = PkPlotW();
   int ch = PkPlotH();
   if(cw <= 0 || ch <= 0) return INIT_SUCCEEDED;

   int bodyFont = PkBodyFont();
   int rowH = PkDpi(PK_ROW_H);
   int x = 15, y = 15;
   string title = "Probe Panel | " + _Symbol;
   int titleW = PkTextWidthF(title, PK_FONT_TITLE, "Segoe UI Semibold") + 8 + 29 + 8;
   int panelW = MathMax(titleW, PkS(380));
   PkFrame(x, y, panelW, PkDpi(300));
   PkHeader(x, y, panelW, title, "Probe panel: compile-only reference object.",
            "Expand or collapse the probe panel.", false);

   // tooltip helpers
   string tip = PkTip("Balance", "USD 5,000.00");
   string cellTip = PkCellTip("Net", "Strategy S1 (Magic 760102)", "125.40");
   string badge = PkBadgeText("Algo trading off (toolbar)");
   string money = PkMoney(1234.5, true);
   int    bi = PkBadgeIndex(PK_TEXT_POS);

   // display clock
   string cap = "", val = "", clockTip = "";
   PkPanelClock(PANEL_TZ_NY, "", cap, val, clockTip);
   PkPanelClock(PANEL_TZ_LONDON, "12:30 NY", cap, val, clockTip);
   PkPanelClock(PANEL_TZ_LOCAL, "", cap, val, clockTip);

   // semantic rows, KV cells, badge and risk bar
   int leftX = x + PkS(PK_PAD_X);
   int rightX = x + panelW - PkS(PK_PAD_X);
   int rowH2 = rowH;
   int yb = y + PK_HDR_H + 1 + PkDpi(36) + PkDpi(8) + rowH2 - PkDpi(2);
   PkRectAt("badge", leftX, yb - PkDpi(20), PkTextWidthF(badge, bodyFont, PkMono()) + PkS(16),
            PkDpi(20), PK_BADGE_BG[bi], PK_BADGE_BD[bi], PkTip("Status", "Trading active"));
   PkLabelAt("badgeT", leftX + 20, yb - PkDpi(10), badge, bodyFont, PK_BADGE_TX[bi],
             ANCHOR_CENTER, PkTip("Status", "Trading active"));
   PkKV("a0", leftX, (rightX - leftX - PkS(PK_COL_GAP)) / 2, yb, "Balance",
        "5,000.00", PK_TEXT_BODY, bodyFont, bodyFont, "Balance", "USD 5,000.00");
   PkRectAt("ruleA", x + 1, yb + 4, panelW - 2, 1, PK_RULE, PK_RULE);
   PkRectAt("rbT", leftX, yb + 8, rightX - leftX, PkDpi(4), PK_TRACK, PK_TRACK);
   PkRectAt("rbF", leftX, yb + 8, (rightX - leftX) / 2, PkDpi(4), PK_TEXT_POS, PK_TEXT_POS);

   // table: six columns, drop priority, header + row anchors
   string heads[6] = {"#", "Magic", "Trades", "Win", "Net", "Lots"};
   bool   num[6]   = {false, true, true, true, true, true};
   PkTableDefine(heads, num, 6);
   string row[6] = {"S1", "760102", "4", "75%", "125.40", "0.10"};
   string total[6] = {"Total", "", "4", "75%", "125.40", "0.10"};
   for(int c = 0; c < 6; c++) { PkTableWiden(c, row[c]); PkTableWiden(c, total[c]); }
   PkTableDropTo(PkPlotW() - 2 * x);
   string headTips[6];
   for(int c = 0; c < 6; c++) headTips[c] = heads[c] + ": " + PkColMeaning(heads[c]);
   PkTableHeader(leftX, rightX, yb + rowH, headTips);
   PkTableLayout(leftX, rightX);
   int visible = PkTableVisibleCount();
   for(int k = 0; k < visible; k++) {
      int c = PkTableVisibleCol(k);
      PkLabelAt("c0_" + IntegerToString(c), PkTableAnchorX(k), yb + rowH * 2, row[c], bodyFont,
                PK_TEXT_CELL, (c == 0) ? ANCHOR_LEFT_LOWER : ANCHOR_RIGHT_LOWER,
                PkCellTip(heads[c], "Strategy S1 (Magic 760102)", row[c]));
   }
   string ref = tip + cellTip + money + cap + val + clockTip;

   // collapsed pass keeps the header fit path compiled
   PkAccLabel(PkName("Header"), 0, x, y);
   PkBegin("Probe Panel | SYMBOL", true);
   PkDeleteRows();
   PkFrame(x, y, titleW, PK_HDR_H);
   PkHeader(x, y, titleW, title, "Probe panel: compile-only reference object.",
            "Expand or collapse the probe panel.", true);
   if(ref == "") Print("probe");
   PkFinish();
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) { PkWipe(); }

void OnTick() {
   PkThemeApply(PANEL_THEME_LIGHT);
   PkSetBodyFont(PK_FONT_BODY);
   PkBegin("Probe Panel | " + _Symbol, pkCollapsed);
   int cw = PkPlotW();
   int ch = PkPlotH();
   if(cw <= 0 || ch <= 0) return;
   int x = 15, y = 15;
   string title = "Probe Panel | " + _Symbol;
   int titleW = PkTextWidthF(title, PK_FONT_TITLE, "Segoe UI Semibold") + 8 + 29 + 8;
   int panelW = MathMax(titleW, PkS(380));
   PkFrame(x, y, panelW, PK_HDR_H);
   PkHeader(x, y, panelW, title, "Probe panel: compile-only reference object.",
            "Expand or collapse the probe panel.", false);
   if(PkResized()) PkFinish();
}
