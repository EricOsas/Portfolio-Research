#ifndef OBR_STRATEGY_VISUALS
#define OBR_STRATEGY_VISUALS
long gtVisualChart=0;
int gtPane=INVALID_HANDLE;
string gtPaneName="";
double gtLastEntry=0,gtLastStop=0,gtLastTarget=0;
datetime gtLastBracketTime=0;
void OBRRememberBracket(double entry,double stop,double target){gtLastEntry=entry;gtLastStop=stop;gtLastTarget=target;gtLastBracketTime=ownedEntryTime>0 ? ownedEntryTime : TimeCurrent();}
void OBRVisualFit(datetime reference=0)
{
   // Framing is the trader's: zoom, scroll and price scale are left exactly where they were set.
   // Only our own objects are repainted.
   ChartRedraw(gtVisualChart);
}
string OBRVisualPrefix(){return "OBR_"+IntegerToString((long)Magic)+"_";}
datetime OBRVisualDay(datetime now){return OBRDay(now)+(OBRMinute(now)>=23*60 ? 86400 : 0);}
bool OBRVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
bool gtVisualSuspended=false;
string OBRVisualFault()
{
   bool tester=MQLInfoInteger(MQL_TESTER);
   if(!tester && !TerminalInfoInteger(TERMINAL_CONNECTED))return "Disconnected | waiting for server";
   if(!tester && !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))return "Terminal trading disabled";
   if(!tester && !MQLInfoInteger(MQL_TRADE_ALLOWED))return "EA trading permission disabled";
   if(!tester && !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))return "Server account trading disabled";
   if(!tester && !OBRRuntimeAccountContextValid())return "Account context changed | trading blocked";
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
bool OBRVisualDataEnabled(){return OBRVisualEnabled() && OBRVisualFault()=="";}
void OBRVisualSuspend(bool blocked)
{
   if(blocked==gtVisualSuspended)return;
   gtVisualSuspended=blocked;
   // Preserve chart history for restoration; touch only this EA's own namespace.
   string prefix=OBRVisualPrefix(),panel=OBRPanelPrefix();
   for(int index=ObjectsTotal(gtVisualChart,-1,-1)-1;index>=0;index--)
   {
      string name=ObjectName(gtVisualChart,index,-1,-1);
      if(StringFind(name,prefix)!=0 || StringFind(name,panel)==0)continue;
      ObjectSetInteger(gtVisualChart,name,OBJPROP_TIMEFRAMES,blocked ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS);
   }
   if(gtPaneName!="")
   {
      if(blocked)
      {
         for(int window=(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
            ChartIndicatorDelete(gtVisualChart,window,gtPaneName);
      }
      else if(gtPane!=INVALID_HANDLE)
         ChartIndicatorAdd(gtVisualChart,(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL),gtPane);
   }
   ChartRedraw(gtVisualChart);
}
void OBRInitVisual()
{
   if(!OBRVisualEnabled()) return;
   string oldRows[]={"Title","Clock","Metrics","State"};
   for(int i=0;i<ArraySize(oldRows);i++)ObjectDelete(gtVisualChart,OBRVisualPrefix()+oldRows[i]);
   ChartSetInteger(gtVisualChart,CHART_EVENT_OBJECT_CREATE,true);

   // Remove only objects owned by this EA under its former object namespace.
   ObjectsDeleteAll(gtVisualChart,"GT_"+IntegerToString((long)Magic)+"_");
   // Repair retained owned drawings from builds that used the foreground layer.
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,OBRVisualPrefix())==0 && StringFind(name,OBRPanelPrefix())!=0)
      {
         ObjectSetInteger(gtVisualChart,name,OBJPROP_BACK,true);
         if(ObjectGetInteger(gtVisualChart,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         {ObjectSetInteger(gtVisualChart,name,OBJPROP_FILL,false);ObjectSetInteger(gtVisualChart,name,OBJPROP_WIDTH,1);}
      }
   }
   ObjectsDeleteAll(gtVisualChart,OBRVisualPrefix()+"VWAP");
   ObjectDelete(gtVisualChart,OBRVisualPrefix()+"Session Opening Price (SOP)");
   ObjectDelete(gtVisualChart,OBRVisualPrefix()+"Noise Up Barrier (NUB)");
      if(Model==OvernightBiasRangeBreakout)
   {
      // One pane per chart, ever. The visual init runs again while history is still arriving; without this
      // latch every retry added another ADX subwindow, which is what looked like the EA "spasming" on a
      // fresh terminal.
      // One pane per chart per init, but a pane the terminal dropped (timeframe change, template reload)
      // must come back: the latch is released when the pane is no longer on the chart.
      gtPaneName=OBROutputFamily+" ADX "+IntegerToString((long)Magic);
      bool present=false;
      for(int window=(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
         for(int index=ChartIndicatorsTotal(gtVisualChart,window)-1;index>=0;index--)
            if(ChartIndicatorName(gtVisualChart,window,index)==gtPaneName) present=true;
      if(present) return;
      gtPane=INVALID_HANDLE;   // recreate below
      for(int window=(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
         for(int index=ChartIndicatorsTotal(gtVisualChart,window)-1;index>=0;index--)
            if(ChartIndicatorName(gtVisualChart,window,index)==gtPaneName) ChartIndicatorDelete(gtVisualChart,window,gtPaneName);
      gtPane=iCustom(_Symbol,(ENUM_TIMEFRAMES)Period(),"::ADXPane.ex5",ADXPeriod,gtPaneName);
      if(gtPane!=INVALID_HANDLE && !ChartIndicatorAdd(gtVisualChart,(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL),gtPane))
         PrintFormat("OBR_DISPLAY_ADX_ADD_FAILED error=%d",GetLastError());
   }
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
   PanelInkSweep(OBRPanelPrefix());
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

bool obrPanelCollapsed=false,obrPanelRestack=false;
bool obrPanelMeasureOk=true;
int obrPanelWidth=PW,obrPanelHeight=PH,obrPanelContentWidth=0;
string obrPanelEmitted[];
string OBRPanelPrefix(){return OBRVisualPrefix()+"PANEL_";}
bool OBRPanelChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="SHD1" || tail=="SHD2" || tail=="BG" || tail=="HDR" || tail=="HAIR" || tail=="TTL" || tail=="BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int OBRPanelTextWidth(string text,int fs)
{
   if(!obrPanelMeasureOk) return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -fs * 10) || !TextGetSize(text,w,h) || w==0)
   {
      obrPanelMeasureOk=false;
      return -1;
   }
   return PanelDpi((int)w);
}
int OBRPanelWidth(string text,int fs)
{
   int w=OBRPanelTextWidth(text,fs);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));   // measurement refused: average glyph advance
}
void OBRPanelPush(string &lines[],string text)
{
   int size=ArraySize(lines);
   ArrayResize(lines,size+1);
   lines[size]=text;
}
int OBRPanelWrap(string text,int fs,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(PX,PANEL_PAD)-indent;
   string words[];
   int n=StringSplit(text,(ushort)' ',words);
   if(n<=0){OBRPanelPush(lines,text);return 1;}
   string line="";
   for(int i=0;i<n;i++)
   {
      string candidate=line=="" ? words[i] : line+" "+words[i];
      if(OBRPanelWidth(candidate,fs)<=limit){line=candidate;continue;}
      if(line!=""){OBRPanelPush(lines,line);line="";}
      string rest=words[i];
      while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
      {
         int cut=StringLen(rest);
         while(cut>1 && OBRPanelWidth(StringSubstr(rest,0,cut),fs)>limit) cut--;
         OBRPanelPush(lines,StringSubstr(rest,0,cut));
         rest=StringSubstr(rest,cut);
      }
   }
   if(line!="")OBRPanelPush(lines,line);
   if(ArraySize(lines)==0)OBRPanelPush(lines,"");
   return ArraySize(lines);
}
string OBRFieldMeaning(string field)
{
   if(field=="New York")                      return "Current New York time used to anchor the overnight bias and opening range.";
   if(field=="Central")                       return "Current Central time aligned with the opening range session.";
   if(field=="Range high")                    return "High of the New York opening range used as the long breakout trigger.";
   if(field=="Range low")                     return "Low of the New York opening range used as the short breakout trigger.";
   if(field=="ADX")                           return "M15 ADX trend strength versus the 20 threshold and the overnight bias direction.";
   if(field=="Trades")                        return "Number of entries taken today versus the daily cap of one.";
   if(field=="Position")                      return "Whether this EA currently owns an open overnight-bias position.";
   if(field=="Cost/lot")                      return "Commission per lot plus configured slippage allowance used for cost-aware exits.";
   if(field=="BE / Trail")                    return "Whether break-even and trailing logic have covered trading costs.";
   if(field=="Sizing")                        return "Current volume sizing rule and resulting lot size for this symbol.";
   if(field=="Status")                        return "Current trading state or the latest entry-blocking reason.";
   if(field=="Fill marker")                   return "Broker deal arrow showing fill side, time and price.";
   if(field=="Broker risk box")               return "Shaded initial risk area between broker entry and original stop.";
   if(field=="Broker profit box")             return "Shaded realized profit area between broker entry and profitable exit.";
   if(field=="Broker entry line")             return "Broker execution entry price for the owned position.";
   if(field=="History line")                  return "Source-bar session history level used for prior-session context.";
   if(field=="Overnight high")                return "High of the overnight session used for range bias thirds.";
   if(field=="Overnight low")                 return "Low of the overnight session used for range bias thirds.";
   if(field=="Bias upper third")              return "Upper third of the overnight range; bullish bias boundary.";
   if(field=="Bias lower third")              return "Lower third of the overnight range; bearish bias boundary.";
   if(field=="Opening range high")            return "High of the New York opening range used as the long breakout reference.";
   if(field=="Opening range low")             return "Low of the New York opening range used as the short breakout reference.";
   if(field=="Synthetic SL")                  return "Simulated chart-only stop-loss level for the first trade.";
   if(field=="Synthetic TP")                  return "Simulated chart-only take-profit level for the first trade.";
   if(field=="Entry")                         return "Live position entry price.";
   if(field=="Stop")                          return "Live position protective stop-loss price.";
   if(field=="Target")                        return "Live position take-profit price.";
   if(field=="Last entry (reference)")        return "Reference entry price of the most recent resolved bracket.";
   if(field=="Last stop (reference)")         return "Reference stop price of the most recent resolved bracket.";
   if(field=="Last target (reference)")       return "Reference target price of the most recent resolved bracket.";
   return "Overnight Bias Breakout dashboard value. Current value is shown to the right.";
}
string OBRFieldTip(string field,string value)
{
   return field + ": " + OBRFieldMeaning(field) + "\nCurrent: " + value;
}
string OBRTitleTip(bool collapsed)
{
   return "Overnight Bias Breakout dashboard: overnight bias, New York range and trade controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string OBRToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int OBRCapW(string caption,int fs)
{
   return(caption=="" ? 0 : OBRPanelWidth(caption+"  ",fs));
}
int OBRPanelRow(string key,string caption,string text,int fs,color clr,int y)
{
   int capW=OBRCapW(caption,fs);
   string tip=OBRFieldTip(caption,text);
   if(caption!="")
   {
      string cname=OBRPanelPrefix()+key+"_C";
      OBRPanelLbl(cname,PX+PANEL_PAD,y,caption,fs,CLR_TEXT_MUTED);
      ObjectSetString(gtVisualChart,cname,OBJPROP_TOOLTIP,tip);
      OBRPanelPush(obrPanelEmitted,cname);
   }
   string lines[];
   int count=OBRPanelWrap(text,fs,lines,capW);
   for(int i=0;i<count;i++)
   {
      string name=OBRPanelPrefix()+key+"_"+IntegerToString(i);
      OBRPanelLbl(name,PX+PANEL_PAD+capW,y,lines[i],fs,clr);
      ObjectSetString(gtVisualChart,name,OBJPROP_TOOLTIP,tip);
      obrPanelContentWidth=(int)MathMax(obrPanelContentWidth,capW+OBRPanelWidth(lines[i],fs));
      OBRPanelPush(obrPanelEmitted,name);
      y += PanelDpi(fs * 2 + 1);
   }
   return y+2;
}
void OBRPanelDropRows()
{
   string prefix=OBRPanelPrefix();
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,prefix)!=0 || OBRPanelChrome(StringSubstr(name,StringLen(prefix)))) continue;
      bool keep=false;
      for(int j=0;j<ArraySize(obrPanelEmitted);j++) if(obrPanelEmitted[j]==name){keep=true;break;}
      if(!keep) ObjectDelete(gtVisualChart,name);
   }
}
void OBRPanelRect(string name, int x, int y, int w, int h, color bg, color bdr)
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

void OBRPanelLbl(string name, int x, int y, string text, int fs, color clr)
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

void OBRPanelShell()
{
    PanelThemeApply();
    if(!OBRVisualEnabled()) return;
    int height=obrPanelCollapsed ? HH : obrPanelHeight;
    OBRPanelRect(OBRPanelPrefix()+"SHD2", PX+5, PY+5, obrPanelWidth, height, CLR_SHADOW2,    CLR_SHADOW2);
    OBRPanelRect(OBRPanelPrefix()+"SHD1", PX+2, PY+2, obrPanelWidth, height, CLR_SHADOW1, CLR_SHADOW1);
    OBRPanelRect(OBRPanelPrefix()+"BG",   PX,   PY, obrPanelWidth, height, CLR_PANEL_CARD,    CLR_PANEL_BORDER);
    OBRPanelRect(OBRPanelPrefix()+"HDR",  PX,   PY, obrPanelWidth, HH, CLR_PANEL_BG, CLR_PANEL_BORDER);
    OBRPanelRect(OBRPanelPrefix()+"HAIR", PX,   PY+HH, obrPanelWidth, 1, CLR_PANEL_BORDER, CLR_PANEL_BORDER);
    OBRPanelLbl(OBRPanelPrefix()+"TTL",   PX+8, PY+8, "Overnight Bias Breakout", 9, CLR_TEXT_BODY);
    ObjectSetString(gtVisualChart,OBRPanelPrefix()+"TTL",OBJPROP_TOOLTIP,OBRTitleTip(obrPanelCollapsed));
    string button=OBRPanelPrefix()+"BTN";
    if(ObjectFind(gtVisualChart,button)<0)
    {
        ObjectCreate(gtVisualChart,button,OBJ_BUTTON,0,0,0);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_HIDDEN,true);
        ObjectSetString(gtVisualChart,button,OBJPROP_FONT,"Segoe UI Semibold");
    }
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XDISTANCE,PX+obrPanelWidth-29);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_ZORDER,10002);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YDISTANCE,PY+5);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_FONTSIZE,12);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_COLOR,(long)CLR_TEXT_BODY);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BGCOLOR,(long)CLR_PANEL_BG);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BORDER_COLOR,(long)CLR_PANEL_BORDER);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_STATE,false);
    ObjectSetString(gtVisualChart,button,OBJPROP_TEXT,obrPanelCollapsed ? "+" : "-");
    ObjectSetString(gtVisualChart,button,OBJPROP_TOOLTIP,OBRToggleTip(obrPanelCollapsed));
    if(obrPanelCollapsed)
    {
        ArrayResize(obrPanelEmitted,0);
        OBRPanelDropRows();
    }
}

void OBRPanelRows(datetime clock,string state,double adx,double nub)
{
   if(obrPanelRestack){obrPanelRestack=false;ObjectsDeleteAll(gtVisualChart,OBRPanelPrefix());}
   // Frame first: rectangle labels created after the row labels paint over them in the tester.
   OBRPanelShell();
   ArrayResize(obrPanelEmitted,0);
   obrPanelContentWidth=0;
   if(!obrPanelCollapsed)
   {
            int y=PY+40;
      y=OBRPanelRow("SRV","New York",clockReady?TimeToString(OBRNewYork(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=OBRPanelRow("CT","Central",clockReady?TimeToString(OBRCentral(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=OBRPanelRow("HI","Range high",bias!=0 && orHigh>0?DoubleToString(orHigh,2):"--",8,CLR_TEXT_POS,y);
      y=OBRPanelRow("LO","Range low",bias!=0 && orLow>0?DoubleToString(orLow,2):"--",8,CLR_TEXT_NEG,y);
      y=OBRPanelRow("ADX","ADX",StringFormat("%.3f / 20 | bias %s",adx,bias>0?"long":bias<0?"short":"neutral"),8,CLR_TEXT_MUTED,y);
      y=OBRPanelRow("ENT","Trades",IntegerToString(entries)+"/1",8,CLR_TEXT_POS,y);
      y=OBRPanelRow("POS","Position",OwnPosition()?"Open":"Flat",8,CLR_TEXT_POS,y);
      y=OBRPanelRow("CST","Cost/lot",StringFormat("$%.2f | slip %dp",OBRCommissionEstimate(),SlippagePoints),8,CLR_TEXT_INFO,y);
      y=OBRPanelRow("COV","BE / Trail","Costs covered",8,CLR_TEXT_WARN,y);
      y=OBRPanelRow("SIZ","Sizing",OBRSizingLabel(),8,CLR_TEXT_WARN,y);
      y=OBRPanelRow("SL","Status",state,8,CLR_TEXT_NEG,y);
      obrPanelHeight=y-PY+2;
   }
   int title=OBRPanelWidth("Overnight Bias Breakout",9)+44;
   obrPanelWidth=(int)(obrPanelCollapsed ? title : PanelFitWidth(PX,obrPanelContentWidth,PANEL_PAD,title));
   // Re-issue the shell with the size the rows just asked for. The first pass could only paint
   // the previous width, and the redraw is skipped when nothing changed, so without this the
   // card keeps a width it only needed for a row that is no longer there.
   OBRPanelShell();
   OBRPanelDropRows();
}
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!OBRVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,OBRVisualPrefix())!=0)
   {obrPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {OBRDraw();ChartRedraw(gtVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==OBRPanelPrefix()+"BTN")
   {ObjectSetInteger(gtVisualChart,sparam,OBJPROP_STATE,false);obrPanelCollapsed=!obrPanelCollapsed;OBRDraw();ChartRedraw(gtVisualChart);}
}

datetime OBRHistoryFloor=0,OBRHistoryRendered=0;
bool obrBrokerVisualDirty=true;
bool obrBrokerVisualInitialized=false;
struct OBRBrokerView
{
   ulong id;int side;datetime entered,exited;double entryValue,volume,exitValue,exitVolume,stop;bool mixed;
};
OBRBrokerView obrBrokerView[];
void OBRTradeBox(string key,datetime left,datetime right,double entry,double edge,color ink)
{
   if(!OBRVisualDataEnabled())return;
   string id=OBRVisualPrefix()+key;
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
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,OBRFieldTip(keyName,StringFormat("%s | entry %.*f | edge %.*f | %s to %s",key,_Digits,entry,_Digits,edge,TimeToString(left,TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void OBRPaintBrokerTrades(datetime now)
{
   bool rebuild=obrBrokerVisualDirty;
   if(rebuild)
   {
      int bars=Bars(_Symbol,_Period);
      datetime begin=!obrBrokerVisualInitialized && bars>0?iTime(_Symbol,_Period,bars-1):now-45*86400;
      begin=now-90*86400; // Include owned openings preceding the visible history window.
      if(!HistorySelect(begin,now))return;
      obrBrokerVisualInitialized=true;
      ArrayResize(obrBrokerView,0);
      // Retire average-price arrows from earlier builds; exact deal tickets replace them.
      ObjectsDeleteAll(gtVisualChart,OBRVisualPrefix()+"Entry_");
      ObjectsDeleteAll(gtVisualChart,OBRVisualPrefix()+"Exit_");
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong d=HistoryDealGetTicket(i);
         if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol)continue;
         long kind=HistoryDealGetInteger(d,DEAL_ENTRY);
         ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);int k=-1;
         for(int j=0;j<ArraySize(obrBrokerView);j++)if(obrBrokerView[j].id==id){k=j;break;}
         if(kind==DEAL_ENTRY_IN)
         {
            if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic)continue;
            if(k<0){k=ArraySize(obrBrokerView);ArrayResize(obrBrokerView,k+1);ZeroMemory(obrBrokerView[k]);obrBrokerView[k].id=id;obrBrokerView[k].entered=(datetime)HistoryDealGetInteger(d,DEAL_TIME);}
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            obrBrokerView[k].side=HistoryDealGetInteger(d,DEAL_TYPE)==DEAL_TYPE_BUY?1:-1;
            obrBrokerView[k].entryValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);obrBrokerView[k].volume+=qty;
            ulong order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
            double sl=HistoryOrderGetDouble(order,ORDER_SL);if(sl>0)obrBrokerView[k].stop=sl;
         }
         else if(k>=0 && (kind==DEAL_ENTRY_OUT || kind==DEAL_ENTRY_OUT_BY))
         {
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            obrBrokerView[k].exitValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);obrBrokerView[k].exitVolume+=qty;
            obrBrokerView[k].exited=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
         }
      }
      // Shared/netting positions with mixed opening ownership or reversals are not attributed.
      for(int i=0;i<HistoryDealsTotal();i++){
         ulong deal=HistoryDealGetTicket(i);long kind=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if(kind!=DEAL_ENTRY_IN && kind!=DEAL_ENTRY_INOUT)continue;
         ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         for(int k=0;k<ArraySize(obrBrokerView);k++)if(obrBrokerView[k].id==id
            && (kind==DEAL_ENTRY_INOUT || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic))obrBrokerView[k].mixed=true;
      }
      // Exact deal prices/timestamps, including partial fills and manual exits of owned positions.
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)continue;
         ulong position=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         bool owned=false;
         for(int k=0;k<ArraySize(obrBrokerView);k++)if(obrBrokerView[k].id==position && !obrBrokerView[k].mixed){owned=true;break;}
         datetime at=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         long type=HistoryDealGetInteger(deal,DEAL_TYPE);
         if(!owned || at<OBRHistoryFloor || (type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL))continue;
         OBRDrawFill(type==DEAL_TYPE_BUY?1:-1,at,HistoryDealGetDouble(deal,DEAL_PRICE),"Deal "+IntegerToString((long)deal));
      }
      obrBrokerVisualDirty=false;
   }
   for(int i=0;i<ArraySize(obrBrokerView);i++)
   {
      if(obrBrokerView[i].volume<=0 || obrBrokerView[i].mixed)continue;
      double entry=obrBrokerView[i].entryValue/obrBrokerView[i].volume;
      bool closed=obrBrokerView[i].exitVolume>=obrBrokerView[i].volume-1e-8;
      if(closed && (!rebuild || obrBrokerView[i].exited<OBRHistoryFloor))continue;
      datetime right=closed?obrBrokerView[i].exited:(datetime)MathMax((double)now,(double)(obrBrokerView[i].entered+3*PeriodSeconds(_Period)));
      double exit=closed?obrBrokerView[i].exitValue/obrBrokerView[i].exitVolume:0;
      double stop=obrBrokerView[i].stop>0?obrBrokerView[i].stop:0;
      // Keep original order SL as risk geometry; an exit fill is not the initial stop.
      string tag="Broker "+IntegerToString((long)obrBrokerView[i].id);
      if(stop>0)OBRTradeBox(tag+" risk",obrBrokerView[i].entered,right,entry,stop,C'55,57,68');
      OBRLine(tag+" entry",entry,C'214,218,224',STYLE_SOLID,obrBrokerView[i].entered,right);
      if(closed && obrBrokerView[i].side*(exit-entry)>0)OBRTradeBox(tag+" profit",obrBrokerView[i].entered,right,entry,exit,C'22,55,120');
      // Per-deal arrows above are authoritative; averages only define the position box.
   }
}

void OBRDrawFill(int side,datetime time,double price,string label)
{
   if(!OBRVisualDataEnabled()) return;
   string id=OBRVisualPrefix()+label+"_"+IntegerToString((long)time);
   ObjectCreate(gtVisualChart,id,side==1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,time,price);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,OBRFieldTip("Fill marker",(side==1 ? "Buy" : "Sell")+" "+label+" @ "+DoubleToString(price,_Digits)+" | "+TimeToString(time,TIME_DATE|TIME_SECONDS)));
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
}
void OBRLine(string key,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID,datetime left=0,datetime right=0)
{
   if(!OBRVisualDataEnabled())return;
   string id=OBRVisualPrefix()+key;
   if(left==0)
   {
      left=OBRSessionTime(day);
      if(StringFind(key,"Opening range")==0) left+=510*60;
      else if(StringFind(key,"Overnight")==0 || StringFind(key,"Bias")==0)
         left-=(OvernightStart==23 ? 3600 : 0);
      else if(StringFind(key,"Synthetic")==0) left=virtualStart;
      else if(key=="Entry" || key=="Stop" || key=="Target")
         left=ownedEntryTime>0 ? ownedEntryTime : (datetime)PositionGetInteger(POSITION_TIME);
      else if(StringFind(key,"Last ")==0) left=gtLastBracketTime;
   }
   if(right==0) right=OBRSessionTime(day)+OBRSessionCutoff(OBRSessionTime(day),(int)Model)*60;
   if(left<=0 || right<=left || price<=0) {ObjectDelete(gtVisualChart,id);return;}
   if(ObjectFind(gtVisualChart,id)>=0 && ObjectGetInteger(gtVisualChart,id,OBJPROP_TYPE)!=OBJ_TREND)
      ObjectDelete(gtVisualChart,id);
   if(ObjectFind(gtVisualChart,id)<0) ObjectCreate(gtVisualChart,id,OBJ_TREND,0,left,price,right,price);
   ObjectMove(gtVisualChart,id,0,left,price);ObjectMove(gtVisualChart,id,1,right,price);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(gtVisualChart,id,OBJPROP_STYLE,style);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(gtVisualChart,id,OBJPROP_TEXT,key);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,OBRFieldTip(key,StringFormat("%.*f | %s to %s (broker time)",_Digits,price,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}

void OBRHistoryLine(string key,datetime left,double a,datetime right,double b,color ink)
{
   if(!OBRVisualDataEnabled() || right<=left || a<=0 || b<=0)return;
   string id=OBRVisualPrefix()+"HISTORY_"+key;
   if(ObjectFind(gtVisualChart,id)<0)ObjectCreate(gtVisualChart,id,OBJ_TREND,0,left,a,right,b);
   ObjectMove(gtVisualChart,id,0,left,a);ObjectMove(gtVisualChart,id,1,right,b);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_STYLE,STYLE_DOT);ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_RIGHT,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,OBRFieldTip("History line",key+StringFormat(" | %.*f to %.*f | %s to %s",_Digits,a,_Digits,b,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void OBRHistoricalSessions(datetime now)
{
   if(!OBRVisualDataEnabled() || MQLInfoInteger(MQL_TESTER))return;
   datetime today=OBRVisualDay(now);static datetime retry=0;
   if(OBRHistoryRendered==today || now<retry)return;
   retry=now+60;
   MqlRates b[];ArraySetAsSeries(b,false);
   int count=CopyRates(_Symbol,PERIOD_M1,now-14*86400,now-60,b);
   if(count<=0 || !SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED))return;
   datetime dates[3];int found=0;datetime last=0;
   for(int i=count-1;i>=0 && found<3;i--){
      datetime key=OBRVisualDay(b[i].time);
      datetime ny=OBRNewYork(OBRSessionTime(key));MqlDateTime d;TimeToStruct(ny,d);
      if(d.day_of_week==0 || d.day_of_week==6)continue;
      if(key==last)continue;last=key;dates[found++]=key;
   }
   if(found==0)return;
   bool complete=found==3;
   OBRHistoryFloor=OBRSessionTime(dates[found-1]);
   ObjectsDeleteAll(gtVisualChart,OBRVisualPrefix()+"HISTORY_");
   for(int n=found-1;n>=0;n--){
      datetime sd=dates[n],anchor=OBRSessionTime(sd);
      if(sd==today)continue;
      datetime right=anchor+OBRSessionCutoff(anchor,(int)Model)*60;
      string tag=IntegerToString((long)sd)+"_";
      double pv=0,vol=0,prior=0,hi=-DBL_MAX,lo=DBL_MAX,op=0,nh=-DBL_MAX,nl=DBL_MAX;
      datetime priorTime=0,segment=0,segmentLeft=0;double segmentValue=0;int opened=0;
      int seconds=MathMax(60,PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(gtVisualChart)));
      int start=510,openingLength=15;
      for(int i=0;i<count;i++){
         datetime t=b[i].time;
         if(t>=anchor-3600 && t<anchor+510*60){nh=MathMax(nh,b[i].high);nl=MathMin(nl,b[i].low);}
         if(t<anchor+start*60 || t>=right)continue;
         if(t<anchor+(start+openingLength)*60){if(t==anchor+start*60)op=b[i].open;opened++;hi=MathMax(hi,b[i].high);lo=MathMin(lo,b[i].low);}
         double q=(double)(b[i].real_volume>0?b[i].real_volume:b[i].tick_volume);
         pv+=(b[i].high+b[i].low+b[i].close)/3*q;vol+=q;double value=vol>0?pv/vol:0;
         // OBR has no session VWAP.
         priorTime=t;prior=value;
      }
      if(nh>nl){
         OBRHistoryLine(tag+"Overnight high",anchor-3600,nh,right,nh,clrDeepSkyBlue);
         OBRHistoryLine(tag+"Overnight low",anchor-3600,nl,right,nl,clrDeepSkyBlue);
         OBRHistoryLine(tag+"Bias upper third",anchor-3600,nl+2*(nh-nl)/3,right,nl+2*(nh-nl)/3,clrSlateGray);
         OBRHistoryLine(tag+"Bias lower third",anchor-3600,nl+(nh-nl)/3,right,nl+(nh-nl)/3,clrSlateGray);
      }
      if(opened!=openingLength || op<=0)complete=false;
      if(opened==openingLength && op>0 && nh>nl && OBRBias(op,nl,nh)!=0){
         OBRHistoryLine(tag+"Opening range high",anchor+510*60,hi,right,hi,clrOrange);
         OBRHistoryLine(tag+"Opening range low",anchor+510*60,lo,right,lo,clrOrange);
      }
   }
   if(complete)OBRHistoryRendered=today;
   obrBrokerVisualDirty=true;
}
void OBRDraw()
{
   if(!OBRVisualEnabled())return;
   string fault=OBRVisualFault();
   OBRVisualSuspend(fault!="");
   if(fault!="")
   {
      datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
      OBRPanelRows(now,fault,0,0);
      ChartRedraw(gtVisualChart);return;
   }
   OBRHistoricalSessions(TimeCurrent());
   if(!OBRVisualEnabled()) return;
   string p=OBRVisualPrefix();
   if(dayValid && day==OBRVisualDay(TimeCurrent()))
   {
      if(rangeReady && bias!=0)
      {
         OBRLine("Opening range high",orHigh,clrOrange,STYLE_DOT);
         OBRLine("Opening range low",orLow,clrOrange,STYLE_DOT);
      }
      else
      {
         ObjectDelete(gtVisualChart,p+"Opening range high");
         ObjectDelete(gtVisualChart,p+"Opening range low");
      }
      OBRLine("Overnight high",overnightHigh,clrDeepSkyBlue,STYLE_DOT);
      OBRLine("Overnight low",overnightLow,clrDeepSkyBlue,STYLE_DOT);
      OBRLine("Bias upper third",overnightLow+2*(overnightHigh-overnightLow)/3,clrSlateGray,STYLE_DOT);
      OBRLine("Bias lower third",overnightLow+(overnightHigh-overnightLow)/3,clrSlateGray,STYLE_DOT);
   }
   string state=virtualActive ? "Synthetic first trade: waiting for TP / SL" : "Waiting for a fresh closed-bar signal";
   if(dayValid && bias==0) state="Neutral opening: no trade";
   if(virtualActive) {OBRLine("Synthetic SL",virtualStop,clrTomato,STYLE_DASH);OBRLine("Synthetic TP",virtualTarget,clrLimeGreen,STYLE_DASH);}
   else {ObjectDelete(gtVisualChart,p+"Synthetic SL");ObjectDelete(gtVisualChart,p+"Synthetic TP");}
   if(OwnPosition())
   {
      state="Broker position protected";
      OBRRememberBracket(PositionGetDouble(POSITION_PRICE_OPEN),PositionGetDouble(POSITION_SL),PositionGetDouble(POSITION_TP));
      OBRLine("Entry",PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT);
      OBRLine("Stop",PositionGetDouble(POSITION_SL),clrTomato);
      OBRLine("Target",PositionGetDouble(POSITION_TP),clrLimeGreen);
   }
   else {ObjectDelete(gtVisualChart,p+"Entry");ObjectDelete(gtVisualChart,p+"Stop");ObjectDelete(gtVisualChart,p+"Target");}
   if(!OwnPosition() && gtLastEntry>0)
   {
      OBRLine("Last entry (reference)",gtLastEntry,clrWhite,STYLE_DOT);
      OBRLine("Last stop (reference)",gtLastStop,clrTomato,STYLE_DASH);
      OBRLine("Last target (reference)",gtLastTarget,clrLimeGreen,STYLE_DASH);
   }
   else
   {
      ObjectDelete(gtVisualChart,p+"Last entry (reference)");ObjectDelete(gtVisualChart,p+"Last stop (reference)");ObjectDelete(gtVisualChart,p+"Last target (reference)");
   }
   double a[];ArraySetAsSeries(a,true);double adx=0;
   // Match the pane's current M15 value; entry confirmation still uses closed bars.
   if(CopyBuffer(adxHandle,0,0,1,a)==1) adx=a[0];
   if(!dayValid) state="Waiting for session history / indicators";
   if(day!=OBRVisualDay(TimeCurrent()) || (!dayValid && OBRMinute(TimeCurrent())<510)) state="Session forming | waiting for completed source data";
   if(!MQLInfoInteger(MQL_TESTER) && !runtimeHistoryReady) state="Loading history | new entries blocked | protection active";
   if(!EnableTrading) state="New trades disabled | existing trades remain protected";
   datetime clock=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   if(!clockReady) state="Loading clock history | waiting for a verified session anchor";
   if(runtimeRecoveryHold) state="Recovery needs attention | broker SL/TP retained";
   if(runtimeCloseAttention) state="Close unconfirmed | no duplicate request";
   if(runtimeCloseRejected) state="Close rejected | retry paused";
   double nub=0;
   OBRPaintBrokerTrades(clock);
   OBRPanelRows(clock,state,adx,nub);
   static datetime fittedBar=0;
   static double fittedStop=0,fittedTarget=0;
   datetime currentBar=iTime(_Symbol,sourceTF,0);
   double fitStop=virtualActive ? virtualStop : gtLastStop,fitTarget=virtualActive ? virtualTarget : gtLastTarget;
   if(currentBar>0 && (currentBar!=fittedBar || fitStop!=fittedStop || fitTarget!=fittedTarget))
   {
      OBRVisualFit();fittedBar=currentBar;fittedStop=fitStop;fittedTarget=fitTarget;
   }
   ChartRedraw(gtVisualChart);
}
void OBRRefreshLiveVisuals(datetime now)
{
   if(MQLInfoInteger(MQL_TESTER) || !OBRVisualEnabled() || !OBRRuntimeHistoryReady()) return;
   datetime visualDay=OBRVisualDay(now);
   if(dayValid && day==visualDay && rangeReady) return;
   static datetime refreshed=0,previousDay=0;
   datetime minute=(datetime)((long)now/60*60);
   if(minute==refreshed) return;
   datetime anchor=OBRSessionTime(visualDay);
   if(minute<=anchor-3600) return; // No completed M1 bar in this session yet.
   datetime right=anchor+OBRSessionCutoff(anchor,(int)Model)*60;
   // Date-keyed session history and broker executions survive session rollover.
   MqlRates bars[];ArraySetAsSeries(bars,false);
   if(!M1HistoryAvailable(anchor-3600)) return;
   int count=CopyRates(_Symbol,PERIOD_M1,anchor-3600,minute-60,bars);
   if(count<=0 || !NativeBarsValid(bars,anchor-3600,minute)) return;
   previousDay=visualDay;refreshed=minute;
   double nightHigh=-DBL_MAX,nightLow=DBL_MAX,openingHigh=-DBL_MAX,openingLow=DBL_MAX;
   double biasOpen=0;bool hasBiasOpen=false;
   datetime opening=anchor+510*60,locked=opening+15*60;
   for(int i=0;i<count;i++)
   {
      if(bars[i].time<opening)
      {
         nightHigh=MathMax(nightHigh,bars[i].high);nightLow=MathMin(nightLow,bars[i].low);
      }
      if(bars[i].time>=opening && bars[i].time<locked){openingHigh=MathMax(openingHigh,bars[i].high);openingLow=MathMin(openingLow,bars[i].low);}
   }
   if(nightHigh>nightLow)
   {
      OBRLine("Overnight high",nightHigh,clrDeepSkyBlue,STYLE_DOT,anchor-3600,right);
      OBRLine("Overnight low",nightLow,clrDeepSkyBlue,STYLE_DOT,anchor-3600,right);
      OBRLine("Bias upper third",nightLow+2*(nightHigh-nightLow)/3,clrSlateGray,STYLE_DOT,anchor-3600,right);
      OBRLine("Bias lower third",nightLow+(nightHigh-nightLow)/3,clrSlateGray,STYLE_DOT,anchor-3600,right);
   }
   hasBiasOpen=minute>=opening && OpeningPrice(opening,15,biasOpen);
   bool eligibleBias=hasBiasOpen
      && nightHigh>nightLow && OBRBias(biasOpen,nightLow,nightHigh)!=0;
   if(eligibleBias && openingHigh>openingLow)
   {
      OBRLine("Opening range high",openingHigh,clrOrange,STYLE_DOT,opening,right);
      OBRLine("Opening range low",openingLow,clrOrange,STYLE_DOT,opening,right);
   }
   else
   {
      ObjectDelete(gtVisualChart,OBRVisualPrefix()+"Opening range high");
      ObjectDelete(gtVisualChart,OBRVisualPrefix()+"Opening range low");
   }
   // Display projection never changes trading day, bias, attempts, readiness, or indicator accumulators.
   static bool reported=false;
   if(!reported)
   {
      int levels=0,curve=0;
      string prefix=OBRVisualPrefix();
      for(int index=ObjectsTotal(gtVisualChart,0,-1)-1;index>=0;index--)
      {
         string name=ObjectName(gtVisualChart,index,0,-1);
         if(StringFind(name,prefix)!=0 || ObjectGetInteger(gtVisualChart,name,OBJPROP_TYPE)!=OBJ_TREND) continue;
         if(StringFind(name,prefix+"VWAP_")==0) curve++;else levels++;
      }
      if(levels>0 || curve>0)
      {
         PrintFormat("OBR_LIVE_DISPLAY_READY levels=%d curveSegments=%d viewed=%s source=M1 session=%s",levels,curve,EnumToString((ENUM_TIMEFRAMES)Period()),TimeToString(visualDay,TIME_DATE));
         reported=true;
      }
   }
   OBRVisualFit();
}

#endif