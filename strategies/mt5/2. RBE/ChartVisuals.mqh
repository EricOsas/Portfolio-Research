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

// Panel geometry is measured: rows wrap, then the frame is sized to the text inside it.
const int RB_PAD=9;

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
// MT5 lays a label out after it paints, so its real ink box only reads back on the next pass.
// Cache the painted size per object and fit the frame from it: the width then converges on what
// is actually drawn, and shrinking then re-expanding the chart returns to the same width.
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
   int room=pw-left-6-2*pad;
   int limit=(int)MathMin(320,room);
   return(limit>40?limit:40);
}
int PanelFitWidth(const int left,const int content,const int pad,const int title)
{
   PanelInkSweep(PPFX);
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

const int PX = 10, PY = 20, PW = 210, PH = 198, HH = 32;
int    rbPanelW=PW,rbPanelH=PH,rbContentW=0;
bool   rbMeasureOk=true;
string rbEmitted[];

bool RBChrome(string tail)   // objects that exist whether or not rows are drawn
{
    return tail=="SHD2" || tail=="SHD1" || tail=="BG" || tail=="HDR" || tail=="HAIR" || tail=="TTL" || tail=="BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int RBTextWidth(string text,int fs)
{
    if(!rbMeasureOk) return -1;
    uint w=0,h=0;
    // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
    if(!TextSetFont("Segoe UI Semibold", -fs * 10) || !TextGetSize(text,w,h) || w==0)
    {
        rbMeasureOk=false;
        return -1;
    }
    return PanelDpi((int)w);
}
int RBWidth(string text,int fs)
{
    int w=RBTextWidth(text,fs);
    if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));   // measurement refused: average glyph advance
}
void RBPush(string &lines[],string text)
{
    int size=ArraySize(lines); ArrayResize(lines,size+1); lines[size]=text;
}
int RBWrap(string text,int fs,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
    ArrayResize(lines,0);
    int limit=PanelWrapLimit(PX,RB_PAD)-indent;
    string words[];
    int n=StringSplit(text,(ushort)' ',words);
    if(n<=0){RBPush(lines,text);return 1;}
    string line="";
    for(int i=0;i<n;i++)
    {
        string candidate=line==""?words[i]:line+" "+words[i];
        if(RBWidth(candidate,fs)<=limit){line=candidate;continue;}
        if(line!=""){RBPush(lines,line);line="";}
        string rest=words[i];
        while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
        {
            int cut=StringLen(rest);
            while(cut>1 && RBWidth(StringSubstr(rest,0,cut),fs)>limit) cut--;
            RBPush(lines,StringSubstr(rest,0,cut));
            rest=StringSubstr(rest,cut);
        }
    }
    if(line!="")RBPush(lines,line);
    if(ArraySize(lines)==0)RBPush(lines,"");
    return ArraySize(lines);
}
string RBEFieldMeaning(string field)
{
   if(field=="Server")            return "Broker server clock time used for session timestamps.";
   if(field=="New York")          return "Current New York time used to define the opening range session.";
   if(field=="Range high")        return "High of the New York opening range used as the buy breakout trigger.";
   if(field=="Range low")         return "Low of the New York opening range used as the sell breakout trigger.";
   if(field=="Range size")        return "Opening range height in price and as a percentage of the range high.";
   if(field=="Buy trades")        return "Number of buy breakout trades taken today.";
   if(field=="Sell trades")       return "Number of sell breakout trades taken today.";
   if(field=="Cost/lot")          return "Estimated or observed commission per lot used for break-even and trailing decisions.";
   if(field=="BE/Trail")          return "Whether break-even and trailing stops are adjusted to cover trading costs.";
   if(field=="Stop")              return "Stop-loss distance in points and as a percentage of the range high.";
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
string RBEToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int RBCapW(string caption,int fs)
{
    return(caption=="" ? 0 : RBWidth(caption+"  ",fs));
}
int RBRow(string key,string caption,string text,int fs,color clr,int y)
{
    int capW=RBCapW(caption,fs);
    string tip=RBEFieldTip(caption,text);
    if(caption!="")
    {
        string cname=PPFX+key+"_C";
        Lbl(cname,PX+RB_PAD,y,caption,fs,CLR_TEXT_MUTED);
        ObjectSetString(0,cname,OBJPROP_TOOLTIP,tip);
        RBPush(rbEmitted,cname);
    }
    string lines[];
    int count=RBWrap(text,fs,lines,capW);
    for(int i=0;i<count;i++)
    {
        string name=PPFX+key+"_"+IntegerToString(i);
        Lbl(name,PX+RB_PAD+capW,y,lines[i],fs,clr);
        ObjectSetString(0,name,OBJPROP_TOOLTIP,tip);
        rbContentW=(int)MathMax(rbContentW,capW+RBWidth(lines[i],fs));
        RBPush(rbEmitted,name);
        y += PanelDpi(fs * 2 + 1);
    }
    return y+2;
}
void RBDropRows()
{
    for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
    {
        string name=ObjectName(0,i,-1,-1);
        if(StringFind(name,PPFX)!=0 || RBChrome(StringSubstr(name,StringLen(PPFX)))) continue;
        bool keep=false;
        for(int j=0;j<ArraySize(rbEmitted);j++) if(rbEmitted[j]==name){keep=true;break;}
        if(!keep) ObjectDelete(0,name);
    }
}

void DrawPanel()
{
    PanelThemeApply();
    if(!CanPanel()) return;
    int height=g_panelCollapsed ? HH : rbPanelH;
    Rect(PPFX+"SHD2", PX+5, PY+5, rbPanelW, height, CLR_SHADOW2,    CLR_SHADOW2);
    Rect(PPFX+"SHD1", PX+2, PY+2, rbPanelW, height, CLR_SHADOW1, CLR_SHADOW1);
    Rect(PPFX+"BG",   PX,   PY,   rbPanelW, height, CLR_PANEL_CARD,    CLR_PANEL_BORDER);
    Rect(PPFX+"HDR",  PX,   PY,   rbPanelW, HH, CLR_PANEL_BG, CLR_PANEL_BORDER);
    Rect(PPFX+"HAIR", PX,   PY+HH, rbPanelW, 1, CLR_PANEL_BORDER, CLR_PANEL_BORDER);
    Lbl(PPFX+"TTL",   PX+8, PY+8, "Range Breakout EA", 9, CLR_TEXT_BODY);
    ObjectSetString(0,PPFX+"TTL",OBJPROP_TOOLTIP,RBETitleTip(g_panelCollapsed));
    string button=PPFX+"BTN";
    if(ObjectFind(0,button)<0)
    {
        ObjectCreate(0,button,OBJ_BUTTON,0,0,0);
        ObjectSetInteger(0,button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
        ObjectSetInteger(0,button,OBJPROP_HIDDEN,true);
        ObjectSetString(0,button,OBJPROP_FONT,"Segoe UI Semibold");
        ObjectSetInteger(0,button,OBJPROP_ZORDER,10002);
        ObjectSetInteger(0,button,OBJPROP_XSIZE,22);
        ObjectSetInteger(0,button,OBJPROP_YSIZE,22);
        ObjectSetInteger(0,button,OBJPROP_FONTSIZE,12);
        ObjectSetInteger(0,button,OBJPROP_COLOR,(long)CLR_TEXT_BODY);
        ObjectSetInteger(0,button,OBJPROP_BGCOLOR,(long)CLR_PANEL_BG);
        ObjectSetInteger(0,button,OBJPROP_BORDER_COLOR,(long)CLR_PANEL_BORDER);
    }
    int bxr = PX+rbPanelW-29;
    if((int)ObjectGetInteger(0,button,OBJPROP_XDISTANCE)!=bxr) ObjectSetInteger(0,button,OBJPROP_XDISTANCE,bxr);
    if((int)ObjectGetInteger(0,button,OBJPROP_YDISTANCE)!=PY+5) ObjectSetInteger(0,button,OBJPROP_YDISTANCE,PY+5);
    if(ObjectGetInteger(0,button,OBJPROP_STATE)!=0) ObjectSetInteger(0,button,OBJPROP_STATE,false);
    string btxt = g_panelCollapsed ? "+" : "-";
    if(ObjectGetString(0,button,OBJPROP_TEXT)!=btxt) ObjectSetString(0,button,OBJPROP_TEXT,btxt);
    ObjectSetString(0,button,OBJPROP_TOOLTIP,RBEToggleTip(g_panelCollapsed));
    if(g_panelCollapsed)
    {
        ArrayResize(rbEmitted,0);
        RBDropRows();
    }
}

void RBERestackPanel(datetime now)
{
    if(!g_panelRestack || !CanPanel()) return;
    g_panelRestack=false;
    ObjectsDeleteAll(0,PPFX);
    DrawPanel();
    if(!g_panelCollapsed) UpdatePanel(now);
    ChartRedraw(0);
}

string RBENYClock(datetime serverNow)
{
    if(false)   // the standard clock always has an answer; kept as a guard so the branch stays obvious
        return "Waiting for NY clock history";
    return TimeToString(ServerToNewYork(serverNow),TIME_SECONDS);
}



void UpdatePanel(datetime now)
{
    if(!CanPanel()) return;

    double sz   = (g_rngHi > 0 && g_rngLo > 0) ? g_rngHi - g_rngLo : 0;
    double pct  = (g_rngHi > 0 && sz > 0) ? sz / g_rngHi * 100.0 : 0;
    string hi   = g_rngHi > 0 ? DoubleToString(g_rngHi, _Digits) : "--";
    string lo   = g_rngLo > 0 ? DoubleToString(g_rngLo, _Digits) : "--";
    string szs  = sz > 0 ? StringFormat("%.2f (%.2f%%)", sz, pct) : "--";
    double slD  = (g_rngHi > 0 && Stop_Value > 0) ? g_rngHi * Stop_Value / 100.0 : 0;
    string srv  = TimeToString(now, TIME_SECONDS);
    string nyClock = RBENYClock(now);

    double costPerLot = RBECostCashPerLot();

    ArrayResize(rbEmitted,0);
    rbContentW=0;
    if(!g_panelCollapsed)
    {
                int y=PY+40;
        y=RBRow("SRV","Server",TimeToString(now,TIME_MINUTES|TIME_SECONDS),8,CLR_TEXT_MUTED,y);
        y=RBRow("NY","New York",nyClock,8,CLR_TEXT_MUTED,y);
        y=RBRow("HI","Range high",hi,8,CLR_TEXT_POS,y);
        y=RBRow("LO","Range low",lo,8,CLR_TEXT_NEG,y);
        y=RBRow("SZ","Range size",szs,8,CLR_TEXT_MUTED,y);
        y=RBRow("BUY","Buy trades",IntegerToString(g_dayBuy),8,CLR_TEXT_POS,y);
        y=RBRow("SEL","Sell trades",IntegerToString(g_daySell),8,CLR_TEXT_POS,y);
        y=RBRow("CST","Cost/lot",StringFormat("$%.2f %s",costPerLot,RBECommissionObserved()?"(obs)":"(est)"),8,CLR_TEXT_INFO,y);
        y=RBRow("COV","BE/Trail",Use_Cost_Covered_Stops?"cost-covered":"entry",8,CLR_TEXT_WARN,y);
        y=RBRow("SL","Stop",slD>0?StringFormat("-%.0f, -%.2f%%",slD/_Point,Stop_Value):"--",8,CLR_TEXT_NEG,y);
        rbPanelH=y-PY+2;
    }
    int titleW=RBWidth("Range Breakout EA",9)+44;
    rbPanelW=(int)(g_panelCollapsed ? titleW : PanelFitWidth(PX,rbContentW,RB_PAD,titleW));
    DrawPanel();
    RBDropRows();

    static string sig = "";
    string ns = srv + hi + lo + IntegerToString(g_dayBuy + g_daySell) + DoubleToString(costPerLot, 2);
    if(ns != sig) { sig = ns; ChartRedraw(0); }
}


#endif // RBE_CHART_VISUALS
