#ifndef SIGMA_STRATEGY_VISUALS
#define SIGMA_STRATEGY_VISUALS
long gtVisualChart=0;
double gtLastEntry=0,gtLastStop=0,gtLastTarget=0;
datetime gtLastBracketTime=0;
void SigmaRememberBracket(double entry,double stop,double target){gtLastEntry=entry;gtLastStop=stop;gtLastTarget=target;gtLastBracketTime=ownedEntryTime>0 ? ownedEntryTime : TimeCurrent();}
void SigmaVisualFit(datetime reference=0)
{
   // Framing is the trader's: zoom, scroll and price scale are left exactly where they were set.
   // Only our own objects are repainted.
   ChartRedraw(gtVisualChart);
}
string SigmaVisualPrefix(){return "SIGMA_"+IntegerToString((long)Magic)+"_";}
datetime SigmaVisualDay(datetime now){return SigmaDay(now)+(SigmaMinute(now)>=23*60 ? 86400 : 0);}
bool SigmaVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
bool gtVisualSuspended=false;
string SigmaVisualFault()
{
   bool tester=MQLInfoInteger(MQL_TESTER);
   if(!tester && !TerminalInfoInteger(TERMINAL_CONNECTED))return "Disconnected | waiting for server";
   if(!tester && !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))return "Terminal trading disabled";
   if(!tester && !MQLInfoInteger(MQL_TRADE_ALLOWED))return "EA trading permission disabled";
   if(!tester && !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))return "Server account trading disabled";
   if(!tester && !SigmaRuntimeAccountContextValid())return "Account context changed | trading blocked";
   if(runtimeCloseRejected)return "Close rejected | retry paused";
   if(runtimeCloseAttention)return "Close unconfirmed | recovery pending";
   if(runtimeRecoveryHold)return "Recovery needs attention | broker SL/TP retained";
   if(runtimeBlocked)return "Recovery / server order error | trading blocked";
   if(!clockReady)return "Clock history loading";
   if(!SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED) || iTime(_Symbol,PERIOD_M1,1)<=0)
      return "M1 history unavailable";
   if(!tester && !runtimeHistoryReady)return "History / indicators loading";
   if(dayWaiting && dataWaitReason!="")return "Data unavailable | "+dataWaitReason;
   return "";
}
bool SigmaVisualDataEnabled(){return SigmaVisualEnabled() && SigmaVisualFault()=="";}
void SigmaVisualSuspend(bool blocked)
{
   if(blocked==gtVisualSuspended)return;
   gtVisualSuspended=blocked;
   // Preserve chart history for restoration; touch only this EA's own namespace.
   string prefix=SigmaVisualPrefix(),panel=SigmaPanelPrefix();
   for(int index=ObjectsTotal(gtVisualChart,-1,-1)-1;index>=0;index--)
   {
      string name=ObjectName(gtVisualChart,index,-1,-1);
      if(StringFind(name,prefix)!=0 || StringFind(name,panel)==0)continue;
      ObjectSetInteger(gtVisualChart,name,OBJPROP_TIMEFRAMES,blocked ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS);
   }
   ChartRedraw(gtVisualChart);
}
void SigmaInitVisual()
{
   if(!SigmaVisualEnabled()) return;
   string oldRows[]={"Title","Clock","Metrics","State"};
   for(int i=0;i<ArraySize(oldRows);i++)ObjectDelete(gtVisualChart,SigmaVisualPrefix()+oldRows[i]);
   ChartSetInteger(gtVisualChart,CHART_EVENT_OBJECT_CREATE,true);

   // Remove only objects owned by this EA under its former object namespace.
   ObjectsDeleteAll(gtVisualChart,"GT_"+IntegerToString((long)Magic)+"_");
   // Repair retained owned drawings from builds that used the foreground layer.
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,SigmaVisualPrefix())==0 && StringFind(name,SigmaPanelPrefix())!=0)
      {
         ObjectSetInteger(gtVisualChart,name,OBJPROP_BACK,true);
         if(ObjectGetInteger(gtVisualChart,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         {ObjectSetInteger(gtVisualChart,name,OBJPROP_FILL,false);ObjectSetInteger(gtVisualChart,name,OBJPROP_WIDTH,1);}
      }
   }
   ObjectsDeleteAll(gtVisualChart,SigmaVisualPrefix()+"VWAP");
   ObjectDelete(gtVisualChart,SigmaVisualPrefix()+"Session Opening Price (SOP)");
   ObjectDelete(gtVisualChart,SigmaVisualPrefix()+"Noise Up Barrier (NUB)");
      // Sigma has no ADX or opening-range model: retire the pane and the visuals inherited from the template.
   string retired[]={"Opening range high","Opening range low","Overnight high","Overnight low",
                     "Bias upper third","Bias lower third","Synthetic SL","Synthetic TP",
                     "Last entry (reference)","Last stop (reference)","Last target (reference)"};
   for(int i=0;i<ArraySize(retired);i++) ObjectDelete(gtVisualChart,SigmaVisualPrefix()+retired[i]);
   ObjectsDeleteAll(gtVisualChart,SigmaVisualPrefix()+"HISTORY_");
   for(int window=(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
      for(int index=ChartIndicatorsTotal(gtVisualChart,window)-1;index>=0;index--)
         if(StringFind(ChartIndicatorName(gtVisualChart,window,index),SigmaOutputFamily)>=0)
            ChartIndicatorDelete(gtVisualChart,window,ChartIndicatorName(gtVisualChart,window,index));
}

const int PX=10,PY=20,PW=210,PH=198,HH=32;
// Panel geometry is measured: rows wrap, then the frame is sized to the text inside it.
const int PANEL_PAD=9;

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
   PanelInkSweep(SigmaPanelPrefix());
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

bool sigmaPanelCollapsed=false,sigmaPanelRestack=false;
bool sigmaPanelMeasureOk=true;
int sigmaPanelWidth=PW,sigmaPanelHeight=PH,sigmaPanelContentWidth=0;
string sigmaPanelEmitted[];
string SigmaPanelPrefix(){return SigmaVisualPrefix()+"PANEL_";}
bool SigmaPanelChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="SHD1" || tail=="SHD2" || tail=="BG" || tail=="HDR" || tail=="HAIR" || tail=="TTL" || tail=="BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int SigmaPanelTextWidth(string text,int fs)
{
   if(!sigmaPanelMeasureOk) return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -fs * 10) || !TextGetSize(text,w,h) || w==0)
   {
      sigmaPanelMeasureOk=false;
      return -1;
   }
   return PanelDpi((int)w);
}
int SigmaPanelWidth(string text,int fs)
{
   int w=SigmaPanelTextWidth(text,fs);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));
}
void SigmaPanelPush(string &lines[],string text)
{
   int size=ArraySize(lines);
   ArrayResize(lines,size+1);
   lines[size]=text;
}
int SigmaPanelWrap(string text,int fs,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(PX,PANEL_PAD)-indent;
   string words[];
   int n=StringSplit(text,(ushort)' ',words);
   if(n<=0){SigmaPanelPush(lines,text);return 1;}
   string line="";
   for(int i=0;i<n;i++)
   {
      string candidate=line=="" ? words[i] : line+" "+words[i];
      if(SigmaPanelWidth(candidate,fs)<=limit){line=candidate;continue;}
      if(line!=""){SigmaPanelPush(lines,line);line="";}
      string rest=words[i];
      while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
      {
         int cut=StringLen(rest);
         while(cut>1 && SigmaPanelWidth(StringSubstr(rest,0,cut),fs)>limit) cut--;
         SigmaPanelPush(lines,StringSubstr(rest,0,cut));
         rest=StringSubstr(rest,cut);
      }
   }
   if(line!="")SigmaPanelPush(lines,line);
   if(ArraySize(lines)==0)SigmaPanelPush(lines,"");
   return ArraySize(lines);
}
string SigmaFieldMeaning(string field)
{
   if(field=="New York")                      return "Current New York time used to locate the RTH open and M30 slot bands.";
   if(field=="Central")                       return "Current Central time aligned with the RTH session.";
   if(field=="Band")                          return "Current slot upper and lower volatility band prices around the RTH open.";
   if(field=="Width")                         return "Current slot index, band width, MAD multiple and mean absolute displacement.";
   if(field=="RTH open")                      return "Regular-trading-hours opening price used as the centre of the volatility bands.";
   if(field=="Entries")                       return "Entries taken today versus allowed attempts and the retry arm side.";
   if(field=="Position")                      return "Current position state and peak open R multiple.";
   if(field=="Cost/lot")                      return "Commission per lot plus configured slippage allowance used for cost-aware exits.";
   if(field=="Sizing")                        return "Current volume sizing rule and resulting lot size for this symbol.";
   if(field=="Status")                        return "Current trading state or the latest entry-blocking reason.";
   if(field=="Fill marker")                   return "Broker deal arrow showing fill side, time and price.";
   if(field=="Broker risk box")               return "Shaded initial risk area between broker entry and original stop.";
   if(field=="Broker profit box")             return "Shaded realized profit area between broker entry and profitable exit.";
   if(field=="Broker entry line")             return "Broker execution entry price for the owned position.";
   if(field=="RTH open line")                 return "Horizontal line at the regular-trading-hours opening price.";
   if(field=="Slot upper band line")          return "Upper volatility band for this M30 slot; solid when live, dashed when historical.";
   if(field=="Slot lower band line")          return "Lower volatility band for this M30 slot; solid when live, dashed when historical.";
   if(field=="Slot divider")                  return "Vertical marker at the start of an M30 volatility slot.";
   if(field=="Cutoff divider")                return "Vertical marker at the strategy session cutoff time.";
   if(field=="Synthetic SL")                  return "Simulated stop-loss level for a chart-only trade.";
   if(field=="Synthetic TP")                  return "Simulated take-profit level for a chart-only trade.";
   if(field=="Entry")                         return "Live position entry price.";
   if(field=="Stop")                          return "Live position protective stop-loss price.";
   if(field=="Target")                        return "Live position take-profit price.";
   if(field=="Last entry (reference)")        return "Reference entry price of the most recent resolved bracket.";
   if(field=="Last stop (reference)")         return "Reference stop price of the most recent resolved bracket.";
   if(field=="Last target (reference)")       return "Reference target price of the most recent resolved bracket.";
   return "Sigma Breakout dashboard value. Current value is shown to the right.";
}
string SigmaFieldTip(string field,string value)
{
   return field + ": " + SigmaFieldMeaning(field) + "\nCurrent: " + value;
}
string SigmaTitleTip(bool collapsed)
{
   return "Sigma Breakout dashboard: RTH open slot bands, entries, position and sizing controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string SigmaToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int SigmaCapW(string caption,int fs)
{
   return(caption=="" ? 0 : SigmaPanelWidth(caption+"  ",fs));
}
int SigmaPanelRow(string key,string caption,string text,int fs,color clr,int y)
{
   int capW=SigmaCapW(caption,fs);
   string tip=SigmaFieldTip(caption,text);
   if(caption!="")
   {
      string cname=SigmaPanelPrefix()+key+"_C";
      SigmaPanelLbl(cname,PX+PANEL_PAD,y,caption,fs,CLR_TEXT_MUTED);
      ObjectSetString(gtVisualChart,cname,OBJPROP_TOOLTIP,tip);
      SigmaPanelPush(sigmaPanelEmitted,cname);
   }
   string lines[];
   int count=SigmaPanelWrap(text,fs,lines,capW);
   for(int i=0;i<count;i++)
   {
      string name=SigmaPanelPrefix()+key+"_"+IntegerToString(i);
      SigmaPanelLbl(name,PX+PANEL_PAD+capW,y,lines[i],fs,clr);
      ObjectSetString(gtVisualChart,name,OBJPROP_TOOLTIP,tip);
      sigmaPanelContentWidth=(int)MathMax(sigmaPanelContentWidth,capW+SigmaPanelWidth(lines[i],fs));
      SigmaPanelPush(sigmaPanelEmitted,name);
      y += PanelDpi(fs * 2 + 1);
   }
   return y+2;
}
void SigmaPanelDropRows()
{
   string prefix=SigmaPanelPrefix();
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,prefix)!=0 || SigmaPanelChrome(StringSubstr(name,StringLen(prefix)))) continue;
      bool keep=false;
      for(int j=0;j<ArraySize(sigmaPanelEmitted);j++) if(sigmaPanelEmitted[j]==name){keep=true;break;}
      if(!keep) ObjectDelete(gtVisualChart,name);
   }
}
void SigmaPanelRect(string name, int x, int y, int w, int h, color bg, color bdr)
{
   // never paint over the price/time axes: the frame stops at the visible plot edge
   int __pb=PanelPlotH()-4;
   if(__pb>0 && y+w>__pb){ w=__pb-y; if(w<1) w=1; }
    if(ObjectFind(gtVisualChart, name) < 0)
    {
        ObjectCreate(gtVisualChart, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_HIDDEN,     true);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_BACK,       false);  // foreground — blocks chart
    }
    ObjectSetInteger(gtVisualChart, name, OBJPROP_ZORDER,     10000);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_BACK,       false);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_XDISTANCE,   x);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_YDISTANCE,   y);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_XSIZE,       w);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_YSIZE,       h);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_BGCOLOR,     (long)bg);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_COLOR,       (long)bdr);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
}

void SigmaPanelLbl(string name, int x, int y, string text, int fs, color clr)
{
   // rows that would sit on the time scale are dropped, never clipped by it
   int __lb=PanelPlotH()-4;
   if(__lb>0 && y+PanelDpi(fs*2)>__lb){ ObjectDelete(0,name); return; }
    if(ObjectFind(gtVisualChart, name) < 0)
    {
        ObjectCreate(gtVisualChart, name, OBJ_LABEL, 0, 0, 0);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_SELECTABLE, false);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_HIDDEN,     true);
        ObjectSetInteger(gtVisualChart, name, OBJPROP_BACK,       false);
        ObjectSetString(gtVisualChart,  name, OBJPROP_FONT,       "Segoe UI Semibold");
    }
    ObjectSetInteger(gtVisualChart, name, OBJPROP_ZORDER,     10001);
    if((int)ObjectGetInteger(gtVisualChart, name, OBJPROP_XDISTANCE) != x) ObjectSetInteger(gtVisualChart, name, OBJPROP_XDISTANCE, x);
    if((int)ObjectGetInteger(gtVisualChart, name, OBJPROP_YDISTANCE) != y) ObjectSetInteger(gtVisualChart, name, OBJPROP_YDISTANCE, y);
    if((int)ObjectGetInteger(gtVisualChart, name, OBJPROP_FONTSIZE)  != fs) ObjectSetInteger(gtVisualChart, name, OBJPROP_FONTSIZE, fs);
    if(ObjectGetInteger(gtVisualChart, name, OBJPROP_COLOR) != (long)clr) ObjectSetInteger(gtVisualChart, name, OBJPROP_COLOR, (long)clr);
    if(ObjectGetString(gtVisualChart, name, OBJPROP_TEXT) != text) ObjectSetString(gtVisualChart, name, OBJPROP_TEXT, text);
}

void SigmaPanelShell()
{
    PanelThemeApply();
    if(!SigmaVisualEnabled()) return;
    int height=sigmaPanelCollapsed ? HH : sigmaPanelHeight;
    SigmaPanelRect(SigmaPanelPrefix()+"SHD2", PX+5, PY+5, sigmaPanelWidth, height, CLR_SHADOW2,    CLR_SHADOW2);
    SigmaPanelRect(SigmaPanelPrefix()+"SHD1", PX+2, PY+2, sigmaPanelWidth, height, CLR_SHADOW1, CLR_SHADOW1);
    SigmaPanelRect(SigmaPanelPrefix()+"BG",   PX,   PY,   sigmaPanelWidth, height, CLR_PANEL_CARD,    CLR_PANEL_BORDER);
    SigmaPanelRect(SigmaPanelPrefix()+"HDR",  PX,   PY,   sigmaPanelWidth, HH, CLR_PANEL_BG, CLR_PANEL_BORDER);
    SigmaPanelRect(SigmaPanelPrefix()+"HAIR", PX,   PY+HH, sigmaPanelWidth, 1, CLR_PANEL_BORDER, CLR_PANEL_BORDER);
    SigmaPanelLbl(SigmaPanelPrefix()+"TTL",   PX+8, PY+8, "Sigma Breakout", 9, CLR_TEXT_BODY);
    ObjectSetString(gtVisualChart,SigmaPanelPrefix()+"TTL",OBJPROP_TOOLTIP,SigmaTitleTip(sigmaPanelCollapsed));
    string button=SigmaPanelPrefix()+"BTN";
    if(ObjectFind(gtVisualChart,button)<0)
    {
        ObjectCreate(gtVisualChart,button,OBJ_BUTTON,0,0,0);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_HIDDEN,true);
        ObjectSetString(gtVisualChart,button,OBJPROP_FONT,"Segoe UI Semibold");
    }
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XDISTANCE,PX+sigmaPanelWidth-29);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_ZORDER,10002);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YDISTANCE,PY+5);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_FONTSIZE,12);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_COLOR,(long)CLR_TEXT_BODY);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BGCOLOR,(long)CLR_PANEL_BG);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BORDER_COLOR,(long)CLR_PANEL_BORDER);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_STATE,false);
    ObjectSetString(gtVisualChart,button,OBJPROP_TEXT,sigmaPanelCollapsed ? "+" : "-");
    ObjectSetString(gtVisualChart,button,OBJPROP_TOOLTIP,SigmaToggleTip(sigmaPanelCollapsed));
    if(sigmaPanelCollapsed)
    {
        ArrayResize(sigmaPanelEmitted,0);
        SigmaPanelDropRows();
    }
}

void SigmaPanelRows(datetime clock,string state)
{
   if(sigmaPanelRestack){sigmaPanelRestack=false;ObjectsDeleteAll(gtVisualChart,SigmaPanelPrefix());}
   // Create the frame before the row labels: rectangle labels created after the labels
   // paint over them in the tester's device list, leaving an empty panel body.
   SigmaPanelShell();
   ArrayResize(sigmaPanelEmitted,0);
   sigmaPanelContentWidth=0;
   if(!sigmaPanelCollapsed)
   {
      double width=sigmaBandReady && rthOpen>0 ? 2*(sigmaUpperBand-rthOpen) : 0;
      double mean=BandMult>0 ? width/2/BandMult : 0;
      bool live=sigmaBandReady && sigmaCurrentSlot>=0;
            int y=PY+40;
      y=SigmaPanelRow("SRV","New York",clockReady?TimeToString(SigmaNewYork(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=SigmaPanelRow("CT","Central",clockReady?TimeToString(SigmaCentral(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=SigmaPanelRow("BND","Band",live?StringFormat("L %.2f / U %.2f",sigmaLowerBand,sigmaUpperBand):"Waiting for a completed M30 slot",8,CLR_TEXT_MUTED,y);
      y=SigmaPanelRow("WID","Width",live?StringFormat("Slot %02d | width %.2f = %.1f x %.2f",sigmaCurrentSlot,width,BandMult,mean):StringFormat("N=%d x %.1f MAD | band pending",N_Sigma,BandMult),8,CLR_TEXT_INFO,y);
      y=SigmaPanelRow("OPN","RTH open",rthOpenReady && rthOpen>0?DoubleToString(rthOpen,2)+" | centre":"Pending",8,CLR_TEXT_WARN,y);
      y=SigmaPanelRow("ENT","Entries",StringFormat("%d/%d | retry %s",entries,SigmaMaxAttempts,retryArmed?(firstSide>0?"armed long":"armed short"):"off"),8,CLR_TEXT_POS,y);
      y=SigmaPanelRow("POS","Position",StringFormat("%s | peak %.2fR",OwnPosition()?"Open":"Flat",barPeakR),8,CLR_TEXT_NEG,y);
      y=SigmaPanelRow("CST","Cost/lot",StringFormat("$%.2f | slip %dp",SigmaCommissionEstimate(),SlippagePoints),8,CLR_TEXT_INFO,y);
      y=SigmaPanelRow("SIZ","Sizing",SigmaSizingLabel(),8,CLR_TEXT_WARN,y);
      y=SigmaPanelRow("SL","Status",state,8,CLR_TEXT_NEG,y);
      sigmaPanelHeight=y-PY+2;
   }
   int title=SigmaPanelWidth("Sigma Breakout",9)+44;
   sigmaPanelWidth=(int)(sigmaPanelCollapsed ? title : PanelFitWidth(PX,sigmaPanelContentWidth,PANEL_PAD,title));
   SigmaPanelShell();
   SigmaPanelDropRows();
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!SigmaVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,SigmaVisualPrefix())!=0)
   {sigmaPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {SigmaDraw();ChartRedraw(gtVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==SigmaPanelPrefix()+"BTN")
   {ObjectSetInteger(gtVisualChart,sparam,OBJPROP_STATE,false);sigmaPanelCollapsed=!sigmaPanelCollapsed;SigmaDraw();ChartRedraw(gtVisualChart);}
}

datetime SigmaHistoryFloor=0,SigmaHistoryRendered=0;
bool sigmaBrokerVisualDirty=true;
bool sigmaBrokerVisualInitialized=false;
struct SigmaBrokerView
{
   ulong id;int side;datetime entered,exited;double entryValue,volume,exitValue,exitVolume,stop;bool mixed;
};
SigmaBrokerView sigmaBrokerView[];
void SigmaTradeBox(string key,datetime left,datetime right,double entry,double edge,color ink)
{
   if(!SigmaVisualDataEnabled())return;
   string id=SigmaVisualPrefix()+key;
   if(right<=left)right=left+1;
   if(ObjectFind(gtVisualChart,id)<0)ObjectCreate(gtVisualChart,id,OBJ_RECTANGLE,0,left,entry,right,edge);
   ObjectMove(gtVisualChart,id,0,left,entry);ObjectMove(gtVisualChart,id,1,right,edge);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,ink);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_FILL,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   string keyRole=(StringFind(key," risk")>0 ? "risk" : (StringFind(key," profit")>0 ? "profit" : "entry"));
   string keyName=(keyRole=="risk" ? "Broker risk box" : (keyRole=="profit" ? "Broker profit box" : "Broker entry line"));
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,SigmaFieldTip(keyName,StringFormat("%s | entry %.*f | edge %.*f | %s to %s",key,_Digits,entry,_Digits,edge,TimeToString(left,TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void SigmaPaintBrokerTrades(datetime now)
{
   bool rebuild=sigmaBrokerVisualDirty;
   if(rebuild)
   {
      int bars=Bars(_Symbol,_Period);
      datetime begin=!sigmaBrokerVisualInitialized && bars>0?iTime(_Symbol,_Period,bars-1):now-45*86400;
      begin=now-90*86400; // Include owned openings preceding the visible history window.
      if(!HistorySelect(begin,now))return;
      sigmaBrokerVisualInitialized=true;
      ArrayResize(sigmaBrokerView,0);
      // Retire average-price arrows from earlier builds; exact deal tickets replace them.
      ObjectsDeleteAll(gtVisualChart,SigmaVisualPrefix()+"Entry_");
      ObjectsDeleteAll(gtVisualChart,SigmaVisualPrefix()+"Exit_");
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong d=HistoryDealGetTicket(i);
         if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol)continue;
         long kind=HistoryDealGetInteger(d,DEAL_ENTRY);
         ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);int k=-1;
         for(int j=0;j<ArraySize(sigmaBrokerView);j++)if(sigmaBrokerView[j].id==id){k=j;break;}
         if(kind==DEAL_ENTRY_IN)
         {
            if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic)continue;
            if(k<0){k=ArraySize(sigmaBrokerView);ArrayResize(sigmaBrokerView,k+1);ZeroMemory(sigmaBrokerView[k]);sigmaBrokerView[k].id=id;sigmaBrokerView[k].entered=(datetime)HistoryDealGetInteger(d,DEAL_TIME);}
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            sigmaBrokerView[k].side=HistoryDealGetInteger(d,DEAL_TYPE)==DEAL_TYPE_BUY?1:-1;
            sigmaBrokerView[k].entryValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);sigmaBrokerView[k].volume+=qty;
            ulong order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
            double sl=HistoryOrderGetDouble(order,ORDER_SL);if(sl>0)sigmaBrokerView[k].stop=sl;
         }
         else if(k>=0 && (kind==DEAL_ENTRY_OUT || kind==DEAL_ENTRY_OUT_BY))
         {
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            sigmaBrokerView[k].exitValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);sigmaBrokerView[k].exitVolume+=qty;
            sigmaBrokerView[k].exited=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
         }
      }
      // Shared/netting positions with mixed opening ownership or reversals are not attributed.
      for(int i=0;i<HistoryDealsTotal();i++){
         ulong deal=HistoryDealGetTicket(i);long kind=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if(kind!=DEAL_ENTRY_IN && kind!=DEAL_ENTRY_INOUT)continue;
         ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         for(int k=0;k<ArraySize(sigmaBrokerView);k++)if(sigmaBrokerView[k].id==id
            && (kind==DEAL_ENTRY_INOUT || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic))sigmaBrokerView[k].mixed=true;
      }
      // Exact deal prices/timestamps, including partial fills and manual exits of owned positions.
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)continue;
         ulong position=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         bool owned=false;
         for(int k=0;k<ArraySize(sigmaBrokerView);k++)if(sigmaBrokerView[k].id==position && !sigmaBrokerView[k].mixed){owned=true;break;}
         datetime at=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         long type=HistoryDealGetInteger(deal,DEAL_TYPE);
         if(!owned || at<SigmaHistoryFloor || (type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL))continue;
         SigmaDrawFill(type==DEAL_TYPE_BUY?1:-1,at,HistoryDealGetDouble(deal,DEAL_PRICE),"Deal "+IntegerToString((long)deal));
      }
      sigmaBrokerVisualDirty=false;
   }
   for(int i=0;i<ArraySize(sigmaBrokerView);i++)
   {
      if(sigmaBrokerView[i].volume<=0 || sigmaBrokerView[i].mixed)continue;
      double entry=sigmaBrokerView[i].entryValue/sigmaBrokerView[i].volume;
      bool closed=sigmaBrokerView[i].exitVolume>=sigmaBrokerView[i].volume-1e-8;
      if(closed && (!rebuild || sigmaBrokerView[i].exited<SigmaHistoryFloor))continue;
      datetime right=closed?sigmaBrokerView[i].exited:(datetime)MathMax((double)now,(double)(sigmaBrokerView[i].entered+3*PeriodSeconds(_Period)));
      double exit=closed?sigmaBrokerView[i].exitValue/sigmaBrokerView[i].exitVolume:0;
      double stop=sigmaBrokerView[i].stop>0?sigmaBrokerView[i].stop:0;
      // Keep original order SL as risk geometry; an exit fill is not the initial stop.
      string tag="Broker "+IntegerToString((long)sigmaBrokerView[i].id);
      if(stop>0)SigmaTradeBox(tag+" risk",sigmaBrokerView[i].entered,right,entry,stop,C'55,57,68');
      SigmaLine(tag+" entry",entry,C'214,218,224',STYLE_SOLID,sigmaBrokerView[i].entered,right);
      if(closed && sigmaBrokerView[i].side*(exit-entry)>0)SigmaTradeBox(tag+" profit",sigmaBrokerView[i].entered,right,entry,exit,C'22,55,120');
      // Per-deal arrows above are authoritative; averages only define the position box.
   }
}

void SigmaDrawFill(int side,datetime time,double price,string label)
{
   if(!SigmaVisualDataEnabled()) return;
   string id=SigmaVisualPrefix()+label+"_"+IntegerToString((long)time);
   ObjectCreate(gtVisualChart,id,side==1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,time,price);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,SigmaFieldTip("Fill marker",(side==1 ? "Buy" : "Sell")+" "+label+" @ "+DoubleToString(price,_Digits)+" | "+TimeToString(time,TIME_DATE|TIME_SECONDS)));
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
}
void SigmaLine(string key,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID,datetime left=0,datetime right=0,int width=1)
{
   if(!SigmaVisualDataEnabled())return;
   string id=SigmaVisualPrefix()+key;
   if(left==0)
   {
      left=SigmaSessionTime(day);
      if(StringFind(key,"Synthetic")==0) left=virtualStart;
      else if(key=="Entry" || key=="Stop" || key=="Target")
         left=ownedEntryTime>0 ? ownedEntryTime : (datetime)PositionGetInteger(POSITION_TIME);
      else if(StringFind(key,"Last ")==0) left=gtLastBracketTime;
   }
   if(right==0) right=SigmaSessionTime(day)+SigmaSessionCutoff(SigmaSessionTime(day),(int)Model)*60;
   if(left<=0 || right<=left || price<=0) {ObjectDelete(gtVisualChart,id);return;}
   if(ObjectFind(gtVisualChart,id)>=0 && ObjectGetInteger(gtVisualChart,id,OBJPROP_TYPE)!=OBJ_TREND)
      ObjectDelete(gtVisualChart,id);
   if(ObjectFind(gtVisualChart,id)<0) ObjectCreate(gtVisualChart,id,OBJ_TREND,0,left,price,right,price);
   ObjectMove(gtVisualChart,id,0,left,price);ObjectMove(gtVisualChart,id,1,right,price);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(gtVisualChart,id,OBJPROP_STYLE,style);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,width);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(gtVisualChart,id,OBJPROP_TEXT,key);
   string lineLabel=key;
   if(StringFind(key,"Replay ")==0 || StringFind(key,"Broker ")==0) lineLabel="Broker entry line";
   else if(key=="RTH open") lineLabel="RTH open line";
   else if(StringFind(key,"upper")>0) lineLabel="Slot upper band line";
   else if(StringFind(key,"lower")>0) lineLabel="Slot lower band line";
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,SigmaFieldTip(lineLabel,StringFormat("%s | %.*f | %s to %s (broker time)",key,_Digits,price,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void SigmaVLine(string key,datetime at)
{
   if(!SigmaVisualDataEnabled() || at<=0)return;
   string id=SigmaVisualPrefix()+key;
   if(ObjectFind(gtVisualChart,id)<0)ObjectCreate(gtVisualChart,id,OBJ_VLINE,0,at,0);
   ObjectMove(gtVisualChart,id,0,at,0);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,(long)C'46,56,74');
   ObjectSetInteger(gtVisualChart,id,OBJPROP_STYLE,STYLE_DOT);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_HIDDEN,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,SigmaFieldTip(StringFind(key,"Slot ")==0 ? "Slot divider" : "Cutoff divider",key+" | "+TimeToString(at,TIME_DATE|TIME_MINUTES)+" (broker time)"));
}
// The traded mechanic: today's RTH open is the band centre, and each completed M30 slot carries its own
// pair at mean|slot close - RTH open| of the previous N_Sigma sessions x BandMult. Older ORB-template
// objects (opening range, overnight range, bias thirds, ADX pane) described nothing this model trades.
void SigmaBandVisual()
{
   if(!SigmaVisualDataEnabled())return;
   if(!rthOpenReady || rthOpen<=0 || day==0)return;
   datetime anchor=SigmaSessionTime(day,0);
   if(anchor<=0)return;
   int cutoff=SigmaSessionCutoff(anchor,(int)Model);
   datetime now=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   SigmaHistoryFloor=anchor;
   SigmaLine("RTH open",rthOpen,C'214,186,112',STYLE_SOLID,anchor,anchor+cutoff*60,2);
   for(int s=0;s<MAX_SLOT_IDX;s++)
   {
      datetime left=anchor+(570+s*30)*60,right=left+30*60;
      if(left>now)break;
      double upper=0,lower=0;
      if(!ComputeSlotBand(s,rthOpen,upper,lower))continue;
      bool live=(s==sigmaCurrentSlot);
      string tag="Band "+IntegerToString(s)+" ";
      SigmaLine(tag+"upper",upper,live?CLR_TEXT_POS:C'74,120,96',live?STYLE_SOLID:STYLE_DASH,left,right,live?2:1);
      SigmaLine(tag+"lower",lower,live?C'214,104,104':C'120,74,74',live?STYLE_SOLID:STYLE_DASH,left,right,live?2:1);
      string window=TimeToString(SigmaNewYork(left),TIME_MINUTES)+"-"+TimeToString(SigmaNewYork(right),TIME_MINUTES)+" ET";
      string tip=StringFormat("%s | slot %d %s | width %.2f = %.1f x %.2f | mean |close-open| %.2f",
         SigmaDisplayName,s,window,2*(upper-rthOpen),BandMult,(upper-rthOpen)/BandMult,upper-rthOpen);
      ObjectSetString(gtVisualChart,SigmaVisualPrefix()+tag+"upper",OBJPROP_TOOLTIP,SigmaFieldTip("Slot upper band line",tip));
      ObjectSetString(gtVisualChart,SigmaVisualPrefix()+tag+"lower",OBJPROP_TOOLTIP,SigmaFieldTip("Slot lower band line",tip));
      SigmaVLine("Slot "+IntegerToString(s),left);
   }
   SigmaVLine("Cutoff",anchor+cutoff*60);
}
void SigmaDraw()
{
   if(!SigmaVisualEnabled())return;
   string fault=SigmaVisualFault();
   SigmaVisualSuspend(fault!="");
   if(fault!="")
   {
      datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
      SigmaPanelRows(now,fault);
      ChartRedraw(gtVisualChart);return;
   }
   SigmaBandVisual();
   if(!SigmaVisualEnabled()) return;
   string p=SigmaVisualPrefix();
   string state=virtualActive ? "Synthetic first trade: waiting for TP / SL" : "Waiting for a fresh closed-bar signal";
   if(!sigmaBandReady) state="Waiting for the first completed M30 slot band";
   else if(!OwnPosition() && !virtualActive)
      state=StringFormat("Slot %02d %s | band %.2f / %.2f",sigmaCurrentSlot,
         TimeToString(SigmaNewYork(SigmaSessionTime(day,570+sigmaCurrentSlot*30)),TIME_MINUTES),
         sigmaLowerBand,sigmaUpperBand);
   if(virtualActive) {SigmaLine("Synthetic SL",virtualStop,clrTomato,STYLE_DASH);SigmaLine("Synthetic TP",virtualTarget,clrLimeGreen,STYLE_DASH);}
   else {ObjectDelete(gtVisualChart,p+"Synthetic SL");ObjectDelete(gtVisualChart,p+"Synthetic TP");}
   if(OwnPosition())
   {
      state="Broker position protected";
      SigmaRememberBracket(PositionGetDouble(POSITION_PRICE_OPEN),PositionGetDouble(POSITION_SL),PositionGetDouble(POSITION_TP));
      SigmaLine("Entry",PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT);
      SigmaLine("Stop",PositionGetDouble(POSITION_SL),clrTomato);
      SigmaLine("Target",PositionGetDouble(POSITION_TP),clrLimeGreen);
   }
   else {ObjectDelete(gtVisualChart,p+"Entry");ObjectDelete(gtVisualChart,p+"Stop");ObjectDelete(gtVisualChart,p+"Target");}
   if(!OwnPosition() && gtLastEntry>0)
   {
      SigmaLine("Last entry (reference)",gtLastEntry,clrWhite,STYLE_DOT);
      SigmaLine("Last stop (reference)",gtLastStop,clrTomato,STYLE_DASH);
      SigmaLine("Last target (reference)",gtLastTarget,clrLimeGreen,STYLE_DASH);
   }
   else
   {
      ObjectDelete(gtVisualChart,p+"Last entry (reference)");ObjectDelete(gtVisualChart,p+"Last stop (reference)");ObjectDelete(gtVisualChart,p+"Last target (reference)");
   }
   if(!dayValid) state="Waiting for session history / indicators";
   if(day!=SigmaVisualDay(TimeCurrent()) || (!dayValid && SigmaMinute(TimeCurrent())<510)) state="Session forming | waiting for completed source data";
   if(!MQLInfoInteger(MQL_TESTER) && !runtimeHistoryReady) state="Loading history | new entries blocked | protection active";
   if(!EnableTrading) state="New trades disabled | existing trades remain protected";
   datetime clock=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   if(!clockReady) state="Loading clock history | waiting for a verified session anchor";
   if(runtimeRecoveryHold) state="Recovery needs attention | broker SL/TP retained";
   if(runtimeCloseAttention) state="Close unconfirmed | no duplicate request";
   if(runtimeCloseRejected) state="Close rejected | retry paused";
   SigmaPaintBrokerTrades(clock);
   SigmaPanelRows(clock,state);
   static datetime fittedBar=0;
   static double fittedStop=0,fittedTarget=0,fittedUpper=0;
   datetime currentBar=iTime(_Symbol,sourceTF,0);
   double fitStop=virtualActive ? virtualStop : gtLastStop,fitTarget=virtualActive ? virtualTarget : gtLastTarget;
   if(currentBar>0 && (currentBar!=fittedBar || fitStop!=fittedStop || fitTarget!=fittedTarget || sigmaUpperBand!=fittedUpper))
   {
      SigmaVisualFit();fittedBar=currentBar;fittedStop=fitStop;fittedTarget=fitTarget;fittedUpper=sigmaUpperBand;
   }
   ChartRedraw(gtVisualChart);
}
void SigmaRefreshLiveVisuals(datetime now)
{
   // The band only exists once the day anchor and the slot history are loaded; nothing else is drawn ahead of them.
   if(MQLInfoInteger(MQL_TESTER) || !SigmaVisualEnabled() || !SigmaRuntimeHistoryReady()) return;
   static datetime refreshed=0;
   datetime minute=(datetime)((long)now/60*60);
   if(minute==refreshed) return;
   refreshed=minute;
   SigmaBandVisual();
   SigmaVisualFit();
}

#endif
