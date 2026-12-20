#ifndef RBE_CHART_VISUALS
#define RBE_CHART_VISUALS
void RBEPoint(string name,int point,datetime time,double price)
{
    if((datetime)ObjectGetInteger(0,name,OBJPROP_TIME,point)!=time) ObjectSetInteger(0,name,OBJPROP_TIME,point,time);
    if(ObjectGetDouble(0,name,OBJPROP_PRICE,point)!=price) ObjectSetDouble(0,name,OBJPROP_PRICE,point,price);
}
void RBETip(string name,string description)
{
    if(ObjectFind(0,name)>=0 && ObjectGetString(0,name,OBJPROP_TOOLTIP)!=description)
        ObjectSetString(0,name,OBJPROP_TOOLTIP,description);
}
bool RBEOrderInSession(datetime placed,datetime rangeLock,datetime cutoff)
{
    return placed>=rangeLock && placed<cutoff;
}
void RBEOverlayBroker(datetime now)
{
    datetime first=g_view[0].open>0 ? g_view[0].open : (g_view[1].open>0 ? g_view[1].open : g_view[2].open);
    if(first<=0 || !HistorySelect(first,now)) return;
    int count=HistoryDealsTotal();
    for(int slot=0;slot<3;slot++)
    for(int side=0;side<2;side++)
    {
        if(g_view[slot].open<=0) continue;
        ulong position=0;
        double inLots=0,outLots=0,inValue=0,outValue=0;
        datetime entryTime=0,exitTime=0;
        double originalSL=0;
        bool stopped=false;
        for(int i=0;i<count;i++)
        {
            ulong deal=HistoryDealGetTicket(i);
            if(HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic || HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol) continue;
            datetime time=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
            ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
            ENUM_DEAL_ENTRY type=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
            bool buy=(ENUM_DEAL_TYPE)HistoryDealGetInteger(deal,DEAL_TYPE)==DEAL_TYPE_BUY;
            double lots=HistoryDealGetDouble(deal,DEAL_VOLUME),price=HistoryDealGetDouble(deal,DEAL_PRICE);
            ulong entryOrder=(ulong)HistoryDealGetInteger(deal,DEAL_ORDER);
            datetime placed=(datetime)HistoryOrderGetInteger(entryOrder,ORDER_TIME_SETUP);
            // Session ownership follows the pending order's creation, not a
            // late broker fill. A stale prior-day stop must never replace this
            // day's independent synthetic range trade.
            if(type==DEAL_ENTRY_IN && buy==(side==0) && RBEOrderInSession(placed,g_view[slot].lock,g_view[slot].cutoff))
            {
                if(position!=0 && position!=id) continue;
                position=id; if(entryTime==0) entryTime=time;
                if(originalSL<=0) originalSL=HistoryOrderGetDouble(entryOrder,ORDER_SL);
                inLots+=lots; inValue+=lots*price;
            }
            else if(position!=0 && id==position && (type==DEAL_ENTRY_OUT || type==DEAL_ENTRY_OUT_BY))
            {
                outLots+=lots; outValue+=lots*price; exitTime=time;
                stopped=(ENUM_DEAL_REASON)HistoryDealGetInteger(deal,DEAL_REASON)==DEAL_REASON_SL;
            }
        }
        if(inLots<=0) continue;
        RBEViewTrade t;
        ZeroMemory(t);
        t.actual=true; t.filled=true; t.buy=(side==0); t.entry=inValue/inLots; t.fillTime=entryTime;
        t.initialSL=originalSL>0 ? originalSL : NormalizeDouble(t.entry+(t.buy ? -g_view[slot].high : g_view[slot].low)*Stop_Value/100,_Digits);
        t.stop=t.initialSL;
        if(outLots+1e-8>=inLots)
        {
            t.resolved=true; t.exitTime=exitTime; t.exitPrice=outValue/outLots;
            if(!stopped && exitTime>=g_view[slot].cutoff && exitTime<g_view[slot].cutoff+60)
            {
                MqlRates close[];
                if(now>=g_view[slot].cutoff+60 && CopyRates(_Symbol,PERIOD_M1,g_view[slot].cutoff,g_view[slot].cutoff,close)==1)
                { t.exitTime=g_view[slot].cutoff+59; t.exitPrice=close[0].close; }
                else t.resolved=false; // Await the timed-exit candle's final close.
            }
        }
        else
        {
            t.resolved=false;
            for(int p=0;p<PositionsTotal();p++)
            {
                if(PositionGetTicket(p)==0 || (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=position) continue;
                t.stop=PositionGetDouble(POSITION_SL);
            }
        }
        if(side==0) g_view[slot].buy=t; else g_view[slot].sell=t;
    }
}
void RBEBox(string name,datetime left,datetime right,double a,double b,color shade,bool filled=true)
{
    if(right<=left || a==b) return;
    if(ObjectFind(0,name)<0)
    {
        ObjectCreate(0,name,OBJ_RECTANGLE,0,left,a,right,b);
        ObjectSetInteger(0,name,OBJPROP_BACK,true);
        ObjectSetInteger(0,name,OBJPROP_FILL,filled);
        ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
        ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
        ObjectSetInteger(0,name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
    }
    RBEPoint(name,0,left,a); RBEPoint(name,1,right,b);
    if((color)ObjectGetInteger(0,name,OBJPROP_COLOR)!=shade) ObjectSetInteger(0,name,OBJPROP_COLOR,shade);
    if((bool)ObjectGetInteger(0,name,OBJPROP_FILL)!=filled) ObjectSetInteger(0,name,OBJPROP_FILL,filled);
}
void RBEVisualTrade(string tag,const RBEViewTrade &t,datetime now,double level)
{
    if(!t.filled) return;
    int sec=PeriodSeconds(); if(sec<=0) sec=60;
    // Entry + three bars; then two complete bars ahead of the live bar.
    datetime minimum=RBEBarStart(t.fillTime)+3*sec-1;
    datetime live=RBEBarStart(now)+3*sec-1;
    datetime right=t.resolved ? t.exitTime : MathMax(minimum,live);
    double stop=t.initialSL;
    double result=t.buy ? t.exitPrice-t.entry : t.entry-t.exitPrice;
    if(t.resolved && result<=0) stop=t.exitPrice;
    RBEBox(tag+"_SL",t.fillTime,right,t.entry,stop,C'55,57,68',false);
    HLine(tag+"_ENTRY",t.entry,C'214,218,224',t.actual ? STYLE_SOLID : STYLE_DASH,1,t.fillTime,right);
    string side=t.buy ? "BUY" : "SELL";
    string origin=t.actual ? "Broker execution" : "Synthetic chart touch (no broker order)";
    string entry=DoubleToString(t.entry,_Digits),limit=DoubleToString(level,_Digits);
    string anchor=TimeToString(t.fillTime,TIME_MINUTES);
    RBETip(tag+"_ENTRY",RBEFieldTip("Entry line",origin+" | "+side+" entry "+entry+" at "+anchor+
           " | range "+(t.buy ? "high " : "low ")+limit));
    RBETip(tag+"_SL",RBEFieldTip("Stop-loss zone",origin+" | "+side+" initial stop "+DoubleToString(t.initialSL,_Digits)+
           (t.resolved && result<=0 ? " | loss area ends at actual exit "+DoubleToString(t.exitPrice,_Digits)
                                   : " | projected risk area from entry "+entry)));
    if(t.resolved && result>0) RBEBox(tag+"_TP",t.fillTime,right,t.entry,t.exitPrice,C'22,55,120',false);
    else ObjectDelete(0,tag+"_TP");
    if(t.resolved && result>0) RBETip(tag+"_TP",RBEFieldTip("Take-profit zone",origin+" | "+side+" profit area | entry "+entry+
                                       " | exit "+DoubleToString(t.exitPrice,_Digits)));
    if(t.trailing) HLine(tag+"_TRAIL",t.stop,C'162,138,88',STYLE_DOT,1,t.trailTime,right);
    if(t.trailing) RBETip(tag+"_TRAIL",RBEFieldTip("Trailing stop line",origin+" | latest trailing stop "+DoubleToString(t.stop,_Digits)));
    string marker=tag+"_FILL";
    if(ObjectFind(0,marker)<0)
    {
        ObjectCreate(0,marker,t.buy ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,t.fillTime,t.entry);
        ObjectSetInteger(0,marker,OBJPROP_COLOR,t.actual ? clrWhite : clrSlateGray);
        ObjectSetInteger(0,marker,OBJPROP_SELECTABLE,false);
    }
    RBEPoint(marker,0,t.fillTime,t.entry);
    color markerColor=t.actual ? clrWhite : clrSlateGray;
    if((color)ObjectGetInteger(0,marker,OBJPROP_COLOR)!=markerColor)
    {
        ObjectSetInteger(0,marker,OBJPROP_COLOR,markerColor);
    }
    RBETip(marker,RBEFieldTip("Fill marker",origin+" | "+side+" at "+entry+" on "+anchor+
           " | range "+(t.buy ? "high " : "low ")+limit+
           " | difference "+DoubleToString(t.entry-level,_Digits)));
}
void RBERender(datetime now)
{
    if(!CanDraw()) return;
    string keep[3];
    for(int slot=0;slot<3;slot++)
    {
        keep[slot]=PFX+IntegerToString((long)g_view[slot].day)+"_";
        if(g_view[slot].high<=g_view[slot].low) continue;
        datetime right=g_view[slot].locked ? g_view[slot].lock+59 : RBEAnchorBarEnd(now);
        RBEBox(keep[slot]+"BOX",g_view[slot].open,right,g_view[slot].high,g_view[slot].low,Range_Color);
        RBETip(keep[slot]+"BOX",RBEFieldTip("Range box","NY range "+TimeToString(ServerToNewYork(g_view[slot].open),TIME_MINUTES)+
               " to "+TimeToString(ServerToNewYork(g_view[slot].lock),TIME_MINUTES)+
               " | broker "+TimeToString(g_view[slot].open,TIME_MINUTES)+
               " to "+TimeToString(g_view[slot].lock,TIME_MINUTES)+" | high "+DoubleToString(g_view[slot].high,_Digits)+
               " | low "+DoubleToString(g_view[slot].low,_Digits)));
        bool expired=now>=g_view[slot].cutoff;
        if(Max_Buy>0 && (!expired || g_view[slot].buy.filled))
        {
            HLine(keep[slot]+"HI",g_view[slot].high,C'214,218,224',g_view[slot].buy.filled ? STYLE_SOLID : STYLE_DASH,1,
                  RBEBarStart(g_view[slot].highTime),g_view[slot].buy.filled ? (datetime)((long)g_view[slot].buy.fillTime/60*60+59) : RBEBarStart(now)+2*PeriodSeconds()-1);
            RBETip(keep[slot]+"HI",RBEFieldTip("Buy trigger line","Buy-side range high "+DoubleToString(g_view[slot].high,_Digits)+
                   (g_view[slot].buy.filled ? " | first touch "+TimeToString(g_view[slot].buy.fillTime,TIME_MINUTES)
                                            : " | not touched in replay")));
        }
        else ObjectDelete(0,keep[slot]+"HI");
        if(Max_Sell>0 && (!expired || g_view[slot].sell.filled))
        {
            HLine(keep[slot]+"LO",g_view[slot].low,C'214,218,224',g_view[slot].sell.filled ? STYLE_SOLID : STYLE_DASH,1,
                  RBEBarStart(g_view[slot].lowTime),g_view[slot].sell.filled ? (datetime)((long)g_view[slot].sell.fillTime/60*60+59) : RBEBarStart(now)+2*PeriodSeconds()-1);
            RBETip(keep[slot]+"LO",RBEFieldTip("Sell trigger line","Sell-side range low "+DoubleToString(g_view[slot].low,_Digits)+
                    (g_view[slot].sell.filled ? " | first touch "+TimeToString(g_view[slot].sell.fillTime,TIME_MINUTES)
                                             : " | not touched in replay")));
        }
        else ObjectDelete(0,keep[slot]+"LO");
        RBEVisualTrade(keep[slot]+"BUY",g_view[slot].buy,now,g_view[slot].high);
        RBEVisualTrade(keep[slot]+"SELL",g_view[slot].sell,now,g_view[slot].low);
    }
    for(int i=ObjectsTotal(0)-1;i>=0;i--)
    {
        string name=ObjectName(0,i);
        if(StringFind(name,PFX)!=0) continue;
        bool retained=false;
        for(int slot=0;slot<3;slot++) if(StringFind(name,keep[slot])==0) retained=true;
        if(!retained) ObjectDelete(0,name);
    }
}

//+------------------------------------------------------------------+
//| Visuals                                                          |
//+------------------------------------------------------------------+
datetime RBEBarStart(datetime t)
{
    int sec = PeriodSeconds();
    if(sec <= 0 || t <= 0) return t;
    return (datetime)(((long)t / sec) * sec);
}

datetime RBEAnchorBarEnd(datetime t)
{
    int sec = PeriodSeconds();
    if(sec <= 1 || t <= 0) return t;
    return RBEBarStart(t) + sec - 1;
}

bool CanDraw()  { return Show_Visuals && !((bool)MQLInfoInteger(MQL_TESTER) && !(bool)MQLInfoInteger(MQL_VISUAL_MODE)); }
bool CanPanel() { return Show_Panel  && !((bool)MQLInfoInteger(MQL_TESTER) && !(bool)MQLInfoInteger(MQL_VISUAL_MODE)); }



void HLine(string name,double price,color clr,ENUM_LINE_STYLE sty,int w,datetime t0,datetime t1)
{
    if(!CanDraw() || t1<t0) return;
    if(ObjectFind(0,name)<0)
    {
        ObjectCreate(0,name,OBJ_TREND,0,t0,price,t1,price);
        ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false); ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
        ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
        ObjectSetInteger(0,name,OBJPROP_BACK,true); ObjectSetInteger(0,name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
    }
    RBEPoint(name,0,t0,price); RBEPoint(name,1,t1,price);
    if((color)ObjectGetInteger(0,name,OBJPROP_COLOR)!=clr) ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
    if((ENUM_LINE_STYLE)ObjectGetInteger(0,name,OBJPROP_STYLE)!=sty) ObjectSetInteger(0,name,OBJPROP_STYLE,sty);
    if(ObjectGetInteger(0,name,OBJPROP_WIDTH)!=w) ObjectSetInteger(0,name,OBJPROP_WIDTH,w);
}

void PxText(string name, double price, datetime t, string text)
{
    if(!CanDraw()) return;
    if(ObjectFind(0, name) < 0)
    {
        ObjectCreate(0, name, OBJ_TEXT, 0, t, price);
        ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
        ObjectSetString(0,  name, OBJPROP_FONT,       "Segoe UI Semibold");
        ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   7);
        ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
    }
    ObjectSetInteger(0, name, OBJPROP_TIME,  0, (long)t);
    ObjectSetDouble(0,  name, OBJPROP_PRICE, 0, price);
    ObjectSetString(0,  name, OBJPROP_TEXT,  text);
    ObjectSetInteger(0, name, OBJPROP_COLOR, (long)CLR_TEXT_BODY);
}

//+------------------------------------------------------------------+
//| Panel — opaque black bg, blocks candles, Rene-style rows         |
//+------------------------------------------------------------------+
void Rect(string name, int x, int y, int w, int h, color bg, color bdr)
{
   // never paint over the price/time axes: the frame stops at the visible plot edge
   int __pb=PanelPlotH()-4;
   if(__pb>0 && y+w>__pb){ w=__pb-y; if(w<1) w=1; }
    if(ObjectFind(0, name) < 0)
    {
        ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
        ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
        ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
        ObjectSetInteger(0, name, OBJPROP_BACK,       false);  // foreground — blocks chart
        ObjectSetInteger(0, name, OBJPROP_ZORDER,     10000);
        ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
    }
    // Only write what changed: each ObjectSetInteger repaints the object.
    if((int)ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x) ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
    if((int)ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y) ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
    if((int)ObjectGetInteger(0, name, OBJPROP_XSIZE)     != w) ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
    if((int)ObjectGetInteger(0, name, OBJPROP_YSIZE)     != h) ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
    if(ObjectGetInteger(0, name, OBJPROP_BGCOLOR) != (long)bg)  ObjectSetInteger(0, name, OBJPROP_BGCOLOR, (long)bg);
    if(ObjectGetInteger(0, name, OBJPROP_COLOR)   != (long)bdr) ObjectSetInteger(0, name, OBJPROP_COLOR,   (long)bdr);
}

void Lbl(string name, int x, int y, string text, int fs, color clr)
{
   // rows that would sit on the time scale are dropped, never clipped by it
   int __lb=PanelPlotH()-4;
   if(__lb>0 && y+PanelDpi(fs*2)>__lb){ ObjectDelete(0,name); return; }
    if(ObjectFind(0, name) < 0)
    {
        ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
        ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
        ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
        ObjectSetInteger(0, name, OBJPROP_BACK,       false);
        ObjectSetString(0,  name, OBJPROP_FONT,       "Segoe UI Semibold");
    }
    ObjectSetInteger(0, name, OBJPROP_ZORDER,     10001);
    if((int)ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x) ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
    if((int)ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y) ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
    if((int)ObjectGetInteger(0, name, OBJPROP_FONTSIZE)  != fs) ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fs);
    if(ObjectGetInteger(0, name, OBJPROP_COLOR) != (long)clr) ObjectSetInteger(0, name, OBJPROP_COLOR, (long)clr);
    if(ObjectGetString(0, name, OBJPROP_TEXT) != text) ObjectSetString(0, name, OBJPROP_TEXT, text);
}

//+------------------------------------------------------------------+
//| Panel theme, display clock and measurement                        |
//| Presentation only: never changes a signal, an order or a risk.    |
//+------------------------------------------------------------------+
enum ENUM_PANEL_THEME {
   PANEL_THEME_DARK  = 0,   // Dark - charcoal card, pale text
   PANEL_THEME_LIGHT = 1    // Dim light - soft grey card, dark text
};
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

color CLR_SHADOW2      = C'6,6,6';
color CLR_SHADOW1      = C'12,12,12';
color CLR_PANEL_BG     = C'21,27,38';
color CLR_PANEL_CARD   = C'13,17,24';
color CLR_PANEL_BORDER = C'40,50,68';
color CLR_TEXT_TITLE   = C'240,180,41';
color CLR_TEXT_BODY    = C'228,234,244';
color CLR_TEXT_MUTED   = C'122,135,156';
color CLR_TEXT_POS     = C'61,220,132';
color CLR_TEXT_NEG     = C'255,92,92';
color CLR_TEXT_WARN    = C'240,180,41';
color CLR_TEXT_INFO    = C'196,206,222';
color CLR_RULE         = C'30,38,52';
color CLR_TRACK        = C'30,38,52';
color CLR_TEXT_CELL    = C'196,206,222';
color CLR_BADGE_BG[3], CLR_BADGE_TX[3], CLR_BADGE_BD[3];   // 0 = red, 1 = amber, 2 = green

void PanelThemeApply()
{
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
   CLR_TEXT_WARN    = light ? C'96,56,0'    : C'240,180,41';
   CLR_TEXT_INFO    = light ? C'28,38,56'    : C'196,206,222';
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
long RBInkW[128],RBInkH[128];
int  RBInkRight=0,RBInkBottom=0;
int RBInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void RBInkSweep(const string prefix)
{
   RBInkRight=0; RBInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=RBInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){RBInkW[slot]=w;RBInkH[slot]=h;} else {w=RBInkW[slot];h=RBInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>RBInkRight) RBInkRight=(int)(x+w);
      if(y+h>RBInkBottom) RBInkBottom=(int)(y+h);
   }
}
int RBPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=RBInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){RBInkW[slot]=w;RBInkH[slot]=h;} else {w=RBInkW[slot];h=RBInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string RBEMono(){return "Consolas";}
double rbPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int RBES(int px){return PanelDpi((int)MathRound(px*rbPanelScale));}
int RBETextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int RBEPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <prefix>Row_<key>         |
//+------------------------------------------------------------------+
string RBSeen[];
int rbSeenN=0;
string RBERowName(string key)
{
   string n=PPFX+"Row_"+key;
   if(rbSeenN>=ArraySize(RBSeen)) ArrayResize(RBSeen,rbSeenN+64);
   RBSeen[rbSeenN++]=n;
   return n;
}
void RBLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=RBERowName(key);
   if(ObjectFind(0,name)<0)
   {
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
   }
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10001);
   ObjectSetString(0,name,OBJPROP_FONT,font);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,anchor);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,fs);
   ObjectSetInteger(0,name,OBJPROP_COLOR,ink);
   ObjectSetString(0,name,OBJPROP_TOOLTIP,(tip==""?text:tip));
}
void RBRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=RBERowName(key);
   if(ObjectFind(0,name)<0)
   {
      ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   }
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10000);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,bg);
   ObjectSetInteger(0,name,OBJPROP_COLOR,border);
   ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetString(0,name,OBJPROP_TOOLTIP,tip);   // "\n" = no hover tooltip
}
void RBSweepRows()
{
   string pfxRow=PPFX+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<rbSeenN;s++) if(RBSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay NY time)   |
//+------------------------------------------------------------------+
datetime RBESundayOfMonth(int year,int month,int nth)
{
   MqlDateTime d; ZeroMemory(d);
   if(nth>0)
   {
      d.year=year; d.mon=month; d.day=1;
      datetime first=StructToTime(d); TimeToStruct(first,d);
      int add=(7-d.day_of_week)%7;
      return first+(datetime)((add+(nth-1)*7)*86400);
   }
   d.year=(month==12)?year+1:year; d.mon=(month==12)?1:month+1; d.day=1;
   datetime lastDay=StructToTime(d)-86400; TimeToStruct(lastDay,d);
   return lastDay-(datetime)(d.day_of_week*86400);
}
bool RBEEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=RBESundayOfMonth(d.year,3,-1)+3600;
   datetime end=RBESundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool RBESydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=RBESundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=RBESundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string RBEPanelTzName(ENUM_PANEL_TZ tz)
{
   switch(tz)
   {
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
bool RBEPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
{
   bool dst=false;
   switch(tz)
   {
      case PANEL_TZ_LAGOS:     offSec=3600;  tag="WAT, UTC+1";    return true;
      case PANEL_TZ_DUBAI:     offSec=14400; tag="GST, UTC+4";    return true;
      case PANEL_TZ_KOLKATA:   offSec=19800; tag="IST, UTC+5:30"; return true;
      case PANEL_TZ_SHANGHAI:  offSec=28800; tag="CST, UTC+8";    return true;
      case PANEL_TZ_TOKYO:     offSec=32400; tag="JST, UTC+9";    return true;
      case PANEL_TZ_LONDON:
         dst=RBEEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=RBEEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=RBESydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string RBENYClock(datetime serverNow)
{
   if(false)   // the standard clock always has an answer; kept as a guard so the branch stays obvious
      return "Waiting for NY clock history";
   return TimeToString(ServerToNewYork(serverNow),TIME_SECONDS);
}
void RBEPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=RBEPanelTzName(tz);
   if(tz==PANEL_TZ_NY)
   {
      val=(ClkStampToUtc(serverNow)>0 ? TimeToString(ServerToNewYork(serverNow),TIME_MINUTES) : "clock unresolved");
      tip=RBEFieldTip("Panel clock",cap+": "+val);
      return;
   }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=RBEFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !RBEPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=RBEFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=RBEFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Panel status and badge                                            |
//+------------------------------------------------------------------+
string RBEPanelStatus()
{
   if(!g_terminalConnected) return "DISCONNECTED";
   if(RBEAccountRestricted()) return "ACCOUNT RESTRICTED";
   if(News_Impact!=NEWS_DISABLED && !NewsGuardIsTester() && !NewsGuardFeedOK()) return "NEWS UNAVAILABLE";
   if(NewsGuardBlackout()) return "NEWS BLACKOUT";
   if(!g_replayReady) return "WAITING FOR HISTORY";
   if(!g_rangeReady) return "WAITING FOR RANGE";
   return "LIVE";
}
int RBEBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0 || StringFind(u,"RESTRICTED")>=0 || StringFind(u,"FAILED")>=0 ||
      StringFind(u,"MISSING")>=0) return 0;
   if(StringFind(u,"LIVE")==0) return 2;
   return 1;
}
string RBEBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0)                 return "DISCONNECTED";
   if(StringFind(u,"ACCOUNT RESTRICTED")>=0)           return "RESTRICTED";
   if(StringFind(u,"NEWS UNAVAILABLE")==0)             return "NEWS UNAVAILABLE";
   if(StringFind(u,"NEWS BLACKOUT")==0)                return "NEWS BLACKOUT";
   if(StringFind(u,"WAITING FOR HISTORY")==0)          return "NO HISTORY";
   if(StringFind(u,"WAITING FOR RANGE")==0)            return "WAITING FOR RANGE";
   if(StringFind(u,"LIVE")==0)                         return "LIVE";
   return u;
}

//+------------------------------------------------------------------+
//| Tooltips: meaning plus current value on every label               |
//+------------------------------------------------------------------+
string RBEFieldMeaning(string field)
{
   if(field=="Server")            return "Broker server clock time used for session timestamps.";
   if(field=="New York")          return "Current New York time used to define the opening range session.";
   if(field=="Panel clock")       return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use New York time.";
   if(field=="Range high")        return "High of the New York opening range used as the buy breakout trigger.";
   if(field=="Range low")         return "Low of the New York opening range used as the sell breakout trigger.";
   if(field=="Range size")        return "Opening range height in price and as a percentage of the range high.";
   if(field=="Buy trades")        return "Number of buy breakout trades taken today.";
   if(field=="Sell trades")       return "Number of sell breakout trades taken today.";
   if(field=="Cost/lot")          return "Estimated or observed commission per lot used for break-even and trailing decisions.";
   if(field=="BE/Trail")          return "Whether break-even and trailing stops are adjusted to cover trading costs.";
   if(field=="Stop")              return "Stop-loss distance in points and as a percentage of the range high.";
   if(field=="Status")            return "Current trading state or the latest entry-blocking reason.";
   if(field=="Range box")         return "New York opening-range box between the session high and low; breakouts trigger outside it.";
   if(field=="Buy trigger line")  return "Range high line: buy breakout trigger; solid once touched, dashed while untouched.";
   if(field=="Sell trigger line") return "Range low line: sell breakout trigger; solid once touched, dashed while untouched.";
   if(field=="Entry line")        return "Trade entry level: actual broker fill or synthetic chart-touch price for the breakout side.";
   if(field=="Stop-loss zone")    return "Initial risk area between entry and the original stop, shaded until the trade resolves.";
   if(field=="Take-profit zone")  return "Realized profit area between entry and the profitable exit price.";
   if(field=="Trailing stop line")return "Latest trailed stop level recorded for this trade.";
   if(field=="Fill marker")       return "Entry marker showing breakout side, fill time and fill price.";
   return "Range Breakout EA value. Current value is shown to the right.";
}
string RBEFieldTip(string field,string value)
{
   return field + ": " + RBEFieldMeaning(field) + "\nCurrent: " + value;
}
string RBETitleTip(bool collapsed)
{
   return "Range Breakout EA dashboard: New York opening range, daily trade counts and cost settings.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string RBEToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Money formatting (account currency, thousands separators)         |
//+------------------------------------------------------------------+
string RBEMoney(double v,bool sign)
{
   bool isNeg=(v<=-0.005),isPos=(v>=0.005);
   string s=DoubleToString(MathAbs(v),2);
   int dot=StringFind(s,".");
   string ip=(dot>=0)?StringSubstr(s,0,dot):s;
   string fp=(dot>=0)?StringSubstr(s,dot):"";
   string out="";
   int n=StringLen(ip);
   for(int i=0;i<n;i++)
   {
      if(i>0 && (n-i)%3==0) out+=",";
      out+=StringSubstr(ip,i,1);
   }
   return (isNeg ? "-" : ((sign && isPos) ? "+" : "")) + out + fp;
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool rbPanelAutoCollapsed=false;
void RBEChromeFrame(int x,int y,int w,int h)
{
   RBRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   RBRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   RBRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   RBRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   RBRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void RBEChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=PPFX+"Row_PanelToggle";
   RBLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,RBETitleTip(shownCollapsed));
   if(ObjectFind(0,btn)<0)
   {
      ObjectCreate(0,btn,OBJ_BUTTON,0,0,0);
      ObjectSetInteger(0,btn,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,btn,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,btn,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,btn,OBJPROP_BACK,false);
      ObjectSetInteger(0,btn,OBJPROP_ZORDER,10002);
      ObjectSetString(0,btn,OBJPROP_FONT,"Segoe UI Semibold");
   }
   ObjectSetInteger(0,btn,OBJPROP_XDISTANCE,x+w-29);
   ObjectSetInteger(0,btn,OBJPROP_YDISTANCE,y+5);
   ObjectSetInteger(0,btn,OBJPROP_XSIZE,22);
   ObjectSetInteger(0,btn,OBJPROP_YSIZE,22);
   ObjectSetInteger(0,btn,OBJPROP_FONTSIZE,12);
   ObjectSetInteger(0,btn,OBJPROP_COLOR,CLR_TEXT_BODY);
   ObjectSetInteger(0,btn,OBJPROP_BGCOLOR,CLR_PANEL_BG);
   ObjectSetInteger(0,btn,OBJPROP_BORDER_COLOR,CLR_PANEL_BG);   // flat: only the +/- glyph shows
   ObjectSetInteger(0,btn,OBJPROP_STATE,false);
   ObjectSetString(0,btn,OBJPROP_TEXT,shownCollapsed?"+":"-");
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,RBEToggleTip(shownCollapsed,rbPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(rbSeenN>=ArraySize(RBSeen)) ArrayResize(RBSeen,rbSeenN+64);
   RBSeen[rbSeenN++]=btn;
}
void RBEDrawCollapsed(int x,int y,string header,int titleW)
{
   RBEChromeFrame(x,y,titleW,HH);
   RBEChromeTitle(x,y,titleW,header,true);
   RBInkSweep(PPFX);
   int painted=RBPaintedW(PPFX+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         RBEChromeFrame(x,y,titleW,HH);
         RBEChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void DrawPanel()
{
   if(CanPanel()) UpdatePanel(TimeTradeServer());
}
void RBERestackPanel(datetime now)
{
   if(!g_panelRestack || !CanPanel()) return;
   g_panelRestack=false;
   ObjectsDeleteAll(0,PPFX);
   UpdatePanel(now);
   ChartRedraw(0);
}
void UpdatePanel(datetime now)
{
   if(!CanPanel()) return;
   PanelThemeApply();
   int plotW=PanelPlotW(), plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="Range Breakout EA | "+_Symbol;
   string mono=RBEMono();
   int titleW=RBETextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   rbSeenN=0;

   if(g_panelCollapsed)
   {
      rbPanelAutoCollapsed=false;
      RBEDrawCollapsed(PX,PY,header,titleW);
      RBSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   double sz   = (g_rngHi > 0 && g_rngLo > 0) ? g_rngHi - g_rngLo : 0;
   double pct  = (g_rngHi > 0 && sz > 0) ? sz / g_rngHi * 100.0 : 0;
   string hi   = g_rngHi > 0 ? DoubleToString(g_rngHi, _Digits) : "--";
   string lo   = g_rngLo > 0 ? DoubleToString(g_rngLo, _Digits) : "--";
   string szs  = sz > 0 ? StringFormat("%.2f (%.2f%%)", sz, pct) : "--";
   double slD  = (g_rngHi > 0 && Stop_Value > 0) ? g_rngHi * Stop_Value / 100.0 : 0;
   double costPerLot = RBECostCashPerLot();

   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   cap[rn]="Server";    val[rn]=TimeToString(now,TIME_SECONDS); ink[rn]=CLR_TEXT_MUTED; tf[rn]="Server";    rn++;
   cap[rn]="New York";  val[rn]=RBENYClock(now);               ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York";  rn++;
   cap[rn]="Range high";val[rn]=hi;                            ink[rn]=CLR_TEXT_POS;   tf[rn]="Range high";rn++;
   cap[rn]="Range low"; val[rn]=lo;                            ink[rn]=CLR_TEXT_NEG;   tf[rn]="Range low"; rn++;
   cap[rn]="Range size";val[rn]=szs;                           ink[rn]=CLR_TEXT_MUTED; tf[rn]="Range size";rn++;
   cap[rn]="Buy trades";val[rn]=IntegerToString(g_dayBuy);     ink[rn]=CLR_TEXT_POS;   tf[rn]="Buy trades";rn++;
   cap[rn]="Sell trades";val[rn]=IntegerToString(g_daySell);   ink[rn]=CLR_TEXT_POS;   tf[rn]="Sell trades";rn++;
   cap[rn]="Cost/lot";  val[rn]=RBEMoney(costPerLot,false)+" "+(RBECommissionObserved()?"(obs)":"(est)");
                        ink[rn]=CLR_TEXT_INFO; tf[rn]="Cost/lot"; rn++;
   cap[rn]="BE/Trail";  val[rn]=Use_Cost_Covered_Stops?"cost-covered":"entry"; ink[rn]=CLR_TEXT_WARN; tf[rn]="BE/Trail"; rn++;
   cap[rn]="Stop";      val[rn]=slD>0?StringFormat("-%.0f, -%.2f%%",slD/_Point,Stop_Value):"--"; ink[rn]=CLR_TEXT_NEG; tf[rn]="Stop"; rn++;

   string statusText=RBEPanelStatus();
   string clockCap="",clockVal="",clockTip="";
   RBEPanelClock(now,clockCap,clockVal,clockTip);
   // ---- a lower clock row that repeats the header clock's zone is dropped
   int keep=0;
   for(int i=0;i<rn;i++)
   {
      if(cap[i]==clockCap) continue;
      if(keep!=i){cap[keep]=cap[i]; val[keep]=val[i]; ink[keep]=ink[i]; tf[keep]=tf[i];}
      keep++;
   }
   rn=keep;

   string clockShow=ShortToString(183)+" "+clockVal;
   int bi=RBEBadgeIndex(statusText);
   string badgeText=RBEBadgeText(statusText);
   string badgeTip=RBEFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=RBES(12),kvGap=RBES(8),bdgPad=RBES(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      rbPanelScale=bodyFont/9.0;
      padX=(tier==0)?RBES(12):RBES(8);
      kvGap=(tier==0)?RBES(8):RBES(6);
      bdgPad=(tier==0)?RBES(16):RBES(10);
      stacked=(tier>=3);
      int badgeW=RBETextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,RBETextWidthF(clockCap,fs,mono)+kvGap+RBETextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+RBES(12)+RBETextWidthF(clockCap,fs,mono)+RBES(6)+RBETextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=RBETextWidthF(cap[i],fs,mono),vw=RBETextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?RBES(12):RBES(8);
   int kvGapf=(fitTier==0)?RBES(8):RBES(6);
   int bdgPadf=(fitTier==0)?RBES(16):RBES(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:RBETextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(RBETextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(RBETextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && RBETextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
            if(cut>=StringLen(rest)){ cur=rest; break; }
            vline[i][vcount[i]++]=StringSubstr(rest,0,cut);
            rest=StringSubstr(rest,cut);
         }
      }
      if(cur!="" && vcount[i]<5) vline[i][vcount[i]++]=cur;
      if(vcount[i]==0){ vline[i][0]=val[i]; vcount[i]=1; }
   }

   // ---- section heights, then collapse outright if the chart cannot hold the frame
   int headH=HH+1,bandA=PanelDpi(36),secA=bandA+(stacked?rowH:0);
   int bodyH=0;
   for(int i=0;i<rn;i++) bodyH+=(vcount[i]*lineH+PanelDpi(4));
   int panelH=headH+secA+1+bodyH+PanelDpi(8);
   bool fitsW=(need<=availW),fitsH=(PY+panelH+PanelDpi(10)<=plotH);
   rbPanelAutoCollapsed=!(fitsW && fitsH);
   if(rbPanelAutoCollapsed)
   {
      RBEDrawCollapsed(PX,PY,header,titleW);
      RBSweepRows();
      ChartRedraw(0);
      return;
   }

   RBEChromeFrame(PX,PY,panelW,panelH);
   RBEChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=RBETextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   RBRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   RBLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+RBEPanelTextH(fs))/2;
      int clockW=RBETextWidthF(clockShow,fs,mono);
      RBLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      RBLabelAt("clockK",rightX-clockW-RBES(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      RBLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      RBLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   RBRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=RBEFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         RBLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            RBLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) RBLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            RBLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   RBRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   RBSweepRows();
   ChartRedraw(0);
}

#endif // RBE_CHART_VISUALS
