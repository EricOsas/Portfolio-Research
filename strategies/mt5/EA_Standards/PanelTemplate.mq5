//+------------------------------------------------------------------+
//|                                                PanelTemplate.mq5 |
//|        Reference EA for PANEL_STANDARD.md (v2)                   |
//|                                                                  |
//| Copy this file and PanelKit.mqh to start a new panel, or read it |
//| next to PANEL_TEMPLATE.md for the rules it demonstrates:         |
//| theme + display-timezone inputs, Consolas anchored KV cells,      |
//| status badge, account grid, risk bar, six-column strategy table,  |
//| semantic Row_ keys with per-pass sweep, explanatory tooltips,     |
//| canonical toggle click contract and immediate resize refit.       |
//+------------------------------------------------------------------+
#property copyright "DeepAI Code"
#property version   "2.00"
#property strict

#include "PanelKit.mqh"

input group " "
input group "Panel"
input ENUM_PANEL_THEME InpPanelTheme = PANEL_THEME_DARK; // Dashboard theme; display only, never affects signals
input ENUM_PANEL_TZ    InpPanelTimezone = PANEL_TZ_NY;   // Dashboard clock timezone; display only, never affects sessions or signals

datetime tplLastSecond = 0;

string TplPrefix() { return "TPLT_PANEL_"; }

int OnInit()
{
   PkSetPrefix(TplPrefix());
   PkSetOrigin(15, 15);
   EventSetTimer(1);
   ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, true);
   RenderPanel();
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   PkWipe();
}

void OnTimer()
{
   datetime now = TimeTradeServer();
   if(now <= 0) now = TimeCurrent();
   // Resize is part of the cache key: PkResized() reads the plot dimensions before the
   // same-second early return, so a shrunk-then-expanded chart refits on the next tick too.
   if(PkResized() || now != tplLastSecond)
   {
      tplLastSecond = now;
      RenderPanel();
   }
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == PkName("PanelToggle"))
   {
      // Canonical toggle contract: clear the latched state, flip once, redraw/refit.
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      pkCollapsed = !pkCollapsed;
      RenderPanel();
      ChartRedraw(0);
      return;
   }
   if(id == CHARTEVENT_CHART_CHANGE)
   {
      RenderPanel();   // refit in the same resize event, not on the next timer tick
      ChartRedraw(0);
      return;
   }
   if(id == CHARTEVENT_OBJECT_CREATE && StringFind(sparam, TplPrefix()) != 0)
   {
      ObjectsDeleteAll(0, TplPrefix());   // restack only our own objects
      RenderPanel();
      ChartRedraw(0);
   }
}

void RenderPanel()
{
   PkThemeApply(InpPanelTheme);   // first statement: no literal colour may survive a theme switch

   int chartW = PkPlotW();
   int chartH = PkPlotH();
   if(chartW <= 0 || chartH <= 0) return;

   int bodyFont = PK_FONT_BODY;
   if(chartW < 500) bodyFont = MathMin(bodyFont, 8);   // fixed 8 pt standard; narrow never enlarges
   PkSetBodyFont(bodyFont);

   int x = 15, y = 15;
   string headerText = "Panel Template | " + _Symbol;
   int titleWidth = PkTextWidthF(headerText, PK_FONT_TITLE, "Segoe UI Semibold") + 8 + 29 + 8;

   if(pkCollapsed)
   {
      PkDeleteRows();
      ObjectDelete(0, PkName("Rule"));   // retired v1 separator key
      PkFrame(x, y, titleWidth, PK_HDR_H);
      PkHeader(x, y, titleWidth, headerText,
               "Panel Template dashboard: live EA state, account risk and strategy results.\nUse the minus/plus button to collapse or expand.",
               "Expand panel: show account metrics and the strategy grid.", pkCollapsed);
      // The drawn header is wider than the measured one on scaled screens; fit the frame
      // from the cached label extent and slide the toggle clear of it.
      int cr = 0, cb = 0;
      PkAccLabel(PkName("Header"), 0, cr, cb);
      if(cr > 0)
      {
         int fitW = MathMax(titleWidth, (cr - x - 8) + 8 + 29 + 8);
         if(fitW != titleWidth)
         {
            titleWidth = fitW;
            PkFrame(x, y, titleWidth, PK_HDR_H);
            PkHeader(x, y, titleWidth, headerText,
                     "Panel Template dashboard: live EA state, account risk and strategy results.\nUse the minus/plus button to collapse or expand.",
                     "Expand panel: show account metrics and the strategy grid.", pkCollapsed);
         }
      }
      PkFinish();
      return;
   }

   // ------------------------------------------------------------------
   // Demo data (the template never trades; replace with the EA's state)
   // ------------------------------------------------------------------
   string accountCurrency = AccountInfoString(ACCOUNT_CURRENCY);
   if(accountCurrency == "") accountCurrency = "USD";
   double balance = 5000.00, equity = 5012.50;
   double openPL = equity - balance;
   double realizedPL = 5.04;
   double maxDailyDD = 2.0, maxTotalDD = 5.0;
   double currentDD = 1.2;
   double maxAllowedDD = MathMax(maxDailyDD, maxTotalDD);

   string statusStr = "Trading active";
   color  statusClr = PK_TEXT_POS;
   string badgeText = PkBadgeText(statusStr);
   int    bi = PkBadgeIndex(statusClr);
   color  bBg = PK_BADGE_BG[bi], bTx = PK_BADGE_TX[bi], bBd = PK_BADGE_BD[bi];

   string sessK = "", nyVal = "", sessTip = "";
   PkPanelClock(InpPanelTimezone, "", sessK, nyVal, sessTip);
   string dotStr = ShortToString(183);
   string sessV = dotStr + " " + nyVal;
   color  sessClr = (StringFind(nyVal, "unresolved") >= 0) ? PK_TEXT_TITLE : PK_TEXT_MUTED;

   string maxDDText = DoubleToString(maxDailyDD, 1) + "% daily / " + DoubleToString(maxTotalDD, 1) + "% total";
   string maxDDShort = DoubleToString(maxDailyDD, 1) + "% / " + DoubleToString(maxTotalDD, 1) + "%";
   color maxDDColor = (maxAllowedDD > 0.0) ? PK_TEXT_TITLE : PK_TEXT_MUTED;
   color ddClr = (maxAllowedDD <= 0.0) ? PK_TEXT_BODY
               : ((currentDD > maxAllowedDD * 0.66) ? PK_TEXT_NEG : PK_TEXT_POS);

   color openClr = (openPL > 0.005) ? PK_TEXT_POS : ((openPL < -0.005) ? PK_TEXT_NEG : PK_TEXT_BODY);
   color realClr = (realizedPL > 0.005) ? PK_TEXT_POS : ((realizedPL < -0.005) ? PK_TEXT_NEG : PK_TEXT_BODY);

   string acK[4], acV[4], acTipField[4], acTipVal[4];
   color  acC[4];
   acK[0] = "Balance";      acV[0] = PkMoney(balance, false);    acC[0] = PK_TEXT_BODY;
   acK[1] = "Open P/L";     acV[1] = PkMoney(openPL, true);      acC[1] = openClr;
   acK[2] = "Equity";       acV[2] = PkMoney(equity, false);     acC[2] = PK_TEXT_BODY;
   acK[3] = "Realized P/L"; acV[3] = PkMoney(realizedPL, true);  acC[3] = realClr;
   acTipField[0] = "Balance";      acTipField[1] = "Open P/L";
   acTipField[2] = "Equity";       acTipField[3] = "Realized P/L";
   for(int i = 0; i < 4; i++) acTipVal[i] = accountCurrency + " " + acV[i];

   bool   tiered = true;   // demo: Tiered_Lotsizing shows the risk bar
   string rkCap = "Risk meter";
   string rkVal = "0.75%";
   double rkPct = 62.0;

   string gK[4], gV[4], gTipField[4], gTipVal[4];
   color  gC[4];
   gK[0] = "Max allowed DD"; gV[0] = maxDDShort; gC[0] = maxDDColor;
   gTipField[0] = "Max allowed DD"; gTipVal[0] = maxDDText;
   gK[1] = "Current DD"; gV[1] = DoubleToString(currentDD, 1) + "%"; gC[1] = ddClr;
   gTipField[1] = "Current DD (Equity)"; gTipVal[1] = gV[1];
   gK[2] = "Frequency"; gV[2] = "High"; gC[2] = PK_TEXT_BODY;
   gTipField[2] = "Trading Frequency"; gTipVal[2] = "High";
   gK[3] = "Lot sizing"; gV[3] = "Tiered"; gC[3] = PK_TEXT_BODY;
   gTipField[3] = "Lotsizing Method"; gTipVal[3] = "Tiered";

   // ---- strategy table demo data (three rows; adapt the count per EA)
   int rowCount = 3;
   string headings[6] = {"#", "Magic", "Trades", "Win", "Net", "Lots"};
   bool   numeric[6] = {false, true, true, true, true, true};
   string cells[18];
   string totalCells[6];
   double stratNet[3] = {125.40, -18.20, 0.00};
   int    stratTrades[3] = {4, 2, 0};
   int    stratWins[3] = {3, 0, 0};
   double stratLots[3] = {0.10, 0.20, 0.00};
   bool   stratEnabled[3] = {true, true, false};
   int totalTrades = 0, totalWins = 0;
   double totalPL = 0.0, totalLots = 0.0;
   for(int i = 0; i < rowCount; i++)
   {
      bool traded = (stratTrades[i] > 0);
      totalTrades += stratTrades[i];
      totalWins   += stratWins[i];
      totalPL     += stratNet[i];
      if(stratEnabled[i]) totalLots += stratLots[i];
      cells[i * 6 + 0] = "S" + IntegerToString(i + 1);
      cells[i * 6 + 1] = IntegerToString(760102 + i);
      cells[i * 6 + 2] = IntegerToString(stratTrades[i]);
      cells[i * 6 + 3] = traded ? StringFormat("%.0f%%", (double)stratWins[i] / stratTrades[i] * 100.0) : "-";
      cells[i * 6 + 4] = traded ? PkMoney(stratNet[i], false) : "-";
      cells[i * 6 + 5] = stratEnabled[i] ? DoubleToString(stratLots[i], 2) : "-";
   }
   totalCells[0] = "Total";
   totalCells[1] = "";   // Magic stays blank on the total row and must be skipped, never drawn
   totalCells[2] = IntegerToString(totalTrades);
   totalCells[3] = (totalTrades > 0) ? StringFormat("%.0f%%", (double)totalWins / totalTrades * 100.0) : "-";
   totalCells[4] = PkMoney(totalPL, false);
   totalCells[5] = DoubleToString(totalLots, 2);

   // ---- geometry
   int padX   = PkS(PK_PAD_X);
   int pad    = PkDpi(PK_PAD_Y);
   int colGap = PkS(PK_COL_GAP);
   int kvGap  = PkS(PK_KV_GAP);
   int rowH   = PkDpi(PK_ROW_H);   // fixed vertical rhythm
   int headH  = PK_HDR_H + 1;
   int thV    = PkTextH(bodyFont);

   // Table widths: every heading, every cell and the total row contribute before column drops.
   PkTableDefine(headings, numeric, 6);
   for(int i = 0; i < rowCount; i++)
      for(int c = 0; c < 6; c++) PkTableWiden(c, cells[i * 6 + c]);
   for(int c = 0; c < 6; c++) PkTableWiden(c, totalCells[c]);
   PkTableDropTo(chartW - 2 * x - 2 * padX);
   int tableWidth = PkTableVisibleWidth(10);

   // ---- panel width: title, 380 px design minimum, status row, grids, risk row, table
   int kvNeed = 0;
   for(int i = 0; i < 4; i++)
   {
      kvNeed = MathMax(kvNeed, PkTextWidthF(acK[i], bodyFont, PkMono()) + kvGap + PkTextWidthF(acV[i], bodyFont, PkMono()));
      kvNeed = MathMax(kvNeed, PkTextWidthF(gK[i],  bodyFont, PkMono()) + kvGap + PkTextWidthF(gV[i],  bodyFont, PkMono()));
   }
   int badgeW = PkTextWidthF(badgeText, bodyFont, PkMono()) + PkS(16);
   int sessVW = PkTextWidthF(sessV, bodyFont, PkMono());
   int sessKW = PkTextWidthF(sessK, bodyFont, PkMono());
   int widthA = 2 * padX + badgeW + PkS(16) + sessKW + PkS(6) + sessVW;
   int widthKV = 2 * padX + 2 * kvNeed + colGap;
   int widthRk = 2 * padX + PkTextWidthF(rkCap, bodyFont, PkMono()) + kvGap + PkTextWidthF(rkVal, bodyFont, PkMono());
   int hdrRight = 0, hdrBottom = 0;
   PkAccLabel(PkName("Header"), 0, hdrRight, hdrBottom);

   int panelWidth = MathMax(titleWidth, PkS(380));
   panelWidth = MathMax(panelWidth, MathMax(widthA, MathMax(widthKV, widthRk)));
   panelWidth = MathMax(panelWidth, tableWidth + 2 * padX);
   if(hdrRight > 0) panelWidth = MathMax(panelWidth, (hdrRight - x) + 8 + 29 + 8);
   if(panelWidth > chartW - 2 * x) panelWidth = chartW - 2 * x;

   // ---- section heights (frame first, then rows)
   int secA = PkDpi(36);
   int secB = 2 * pad + 2 * rowH;
   int secC = tiered ? (pad + rowH + PkDpi(2) + PkDpi(4) + PkDpi(8) + 2 * rowH + pad)
                     : (pad + rowH + PkDpi(4) + 2 * rowH + pad);
   int tableH = rowH + 1 + PkDpi(2) + rowCount * rowH + PkDpi(2) + 1 + PkDpi(2) + rowH + PkDpi(8);
   int panelHeight = headH + secA + secB + secC + tableH;

   PkFrame(x, y, panelWidth, panelHeight);
   PkHeader(x, y, panelWidth, headerText,
            "Panel Template dashboard: live EA state, account risk and strategy results.\nUse the minus/plus button to collapse or expand.",
            "Collapse panel: hide account metrics and the strategy grid.", pkCollapsed);

   int innerW = panelWidth - 2 * padX;
   int cellW = (innerW - colGap) / 2;
   int leftX = x + padX;
   int rightX = x + padX + cellW + colGap;
   int edgeR = x + panelWidth - padX;

   // ---- A: status badge (left) and display clock (right)
   int secTop = y + headH;
   int badgeH = PkDpi(20);
   int badgeY = secTop + (secA - badgeH) / 2;
   string statusTip = PkTip("Status", statusStr);
   PkRectAt("badge", leftX, badgeY, badgeW, badgeH, bBg, bBd, statusTip);
   PkLabelAt("badgeT", leftX + badgeW / 2, badgeY + badgeH / 2, badgeText, bodyFont, bTx,
             ANCHOR_CENTER, statusTip);
   int sessYb = secTop + (secA + thV) / 2;
   PkLabelAt("sessV", edgeR, sessYb, sessV, bodyFont, sessClr, ANCHOR_RIGHT_LOWER, sessTip);
   PkLabelAt("sessK", edgeR - sessVW - PkS(6), sessYb, sessK, bodyFont, PK_TEXT_BODY,
             ANCHOR_RIGHT_LOWER, sessTip);
   PkRectAt("ruleA", x + 1, secTop + secA - 1, panelWidth - 2, 1, PK_RULE, PK_RULE);

   // ---- B: account grid (row-major: Balance | Open P/L, Equity | Realized P/L)
   int topB = secTop + secA;
   for(int r = 0; r < 2; r++)
   {
      int yb = topB + pad + r * rowH + rowH - PkDpi(2);
      int li = r * 2, ri = r * 2 + 1;
      PkKV("a" + IntegerToString(li), leftX, cellW, yb, acK[li], acV[li], acC[li],
           bodyFont, bodyFont, acTipField[li], acTipVal[li]);
      PkKV("a" + IntegerToString(ri), rightX, cellW, yb, acK[ri], acV[ri], acC[ri],
           bodyFont, bodyFont, acTipField[ri], acTipVal[ri]);
   }
   PkRectAt("ruleB", x + 1, topB + secB - 1, panelWidth - 2, 1, PK_RULE, PK_RULE);

   // ---- C: risk row, bar (Tiered sizing only), then drawdown / setting grid
   int topC = topB + secB;
   int rkTop = topC + pad;
   int rkYb = rkTop + rowH - PkDpi(2);
   PkKV("rk", leftX, innerW, rkYb, rkCap, rkVal, PK_TEXT_BODY, bodyFont, bodyFont,
        tiered ? "Risk Meter" : "Fixed Lots", rkVal);
   int gridTop;
   if(tiered)
   {
      int barY = rkTop + rowH + PkDpi(2);
      int barH = PkDpi(4);
      string barTip = PkTip("Risk Meter", rkVal);
      PkRectAt("rbT", leftX, barY, innerW, barH, PK_TRACK, PK_TRACK, barTip);
      int fillW = (int)MathRound(innerW * rkPct / 100.0);
      PkRectAt("rbF", leftX, barY, fillW, barH, PK_TEXT_POS, PK_TEXT_POS, barTip);
      gridTop = barY + barH + PkDpi(8);
   }
   else gridTop = rkTop + rowH + PkDpi(4);
   for(int r = 0; r < 2; r++)
   {
      int yb = gridTop + r * rowH + rowH - PkDpi(2);
      int li = r * 2, ri = r * 2 + 1;
      PkKV("g" + IntegerToString(li), leftX, cellW, yb, gK[li], gV[li], gC[li],
           bodyFont, bodyFont, gTipField[li], gTipVal[li]);
      PkKV("g" + IntegerToString(ri), rightX, cellW, yb, gK[ri], gV[ri], gC[ri],
           bodyFont, bodyFont, gTipField[ri], gTipVal[ri]);
   }
   PkRectAt("ruleC", x + 1, topC + secC - 1, panelWidth - 2, 1, PK_RULE, PK_RULE);

   // ---- D: strategy table with total row (blank Magic cell skipped)
   int tblTop = topC + secC;
   int hdrYb = tblTop + rowH - PkDpi(2);
   string headTips[6];
   for(int c = 0; c < 6; c++) headTips[c] = headings[c] + ": " + PkColMeaning(headings[c]);
   PkTableHeader(leftX, edgeR, hdrYb, headTips);
   PkRectAt("ruleH", x + 1, tblTop + rowH, panelWidth - 2, 1, PK_RULE, PK_RULE);

   int rowsTop = tblTop + rowH + 1 + PkDpi(2);
   int visible = PkTableVisibleCount();
   for(int i = 0; i < rowCount; i++)
   {
      bool traded = (stratTrades[i] > 0);
      color netClr = !traded ? PK_TEXT_MUTED
                   : (stratNet[i] > 0.0 ? PK_TEXT_POS : (stratNet[i] < 0.0 ? PK_TEXT_NEG : PK_TEXT_BODY));
      string stratName = "Strategy " + cells[i * 6 + 0] + " (Magic " + cells[i * 6 + 1] + ")";
      int yb = rowsTop + i * rowH + rowH - PkDpi(2);
      for(int k = 0; k < visible; k++)
      {
         int c = PkTableVisibleCol(k);
         string txt = cells[i * 6 + c];
         color cellClr = (c == 4) ? netClr : ((txt == "-") ? PK_TEXT_MUTED : PK_TEXT_CELL);
         PkLabelAt("c" + IntegerToString(i) + "_" + IntegerToString(c), PkTableAnchorX(k), yb,
                   txt, bodyFont, cellClr, (c == 0) ? ANCHOR_LEFT_LOWER : ANCHOR_RIGHT_LOWER,
                   PkCellTip(headings[c], stratName, txt));
      }
   }

   int totRuleY = rowsTop + rowCount * rowH + PkDpi(2);
   PkRectAt("ruleT", x + 1, totRuleY, panelWidth - 2, 1, PK_RULE, PK_RULE);
   int totYb = totRuleY + 1 + PkDpi(2) + rowH - PkDpi(2);
   color totalNetClr = (totalPL > 0.0) ? PK_TEXT_POS : ((totalPL < 0.0) ? PK_TEXT_NEG : PK_TEXT_BODY);
   for(int k = 0; k < visible; k++)
   {
      int c = PkTableVisibleCol(k);
      if(totalCells[c] == "") continue;   // Magic column stays blank on the Total row
      string tip = (c == 0) ? "Total: Aggregated metrics for all strategies."
                 : (c == 2) ? PkTip("Total Trades", totalCells[c])
                 : (c == 3) ? PkTip("Total Win", totalCells[c])
                 : (c == 4) ? PkTip("Total Net", totalCells[c])
                 :            PkTip("Total Lots", totalCells[c]);
      PkLabelAt("t" + IntegerToString(c), PkTableAnchorX(k), totYb, totalCells[c], bodyFont,
                (c == 4) ? totalNetClr : PK_TEXT_CELL,
                (c == 0) ? ANCHOR_LEFT_LOWER : ANCHOR_RIGHT_LOWER, tip);
   }

   ObjectDelete(0, PkName("Rule"));   // retired v1 separator key
   PkFinish();   // sweep every Row_ object not drawn in this pass, then ChartRedraw
}
