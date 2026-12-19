#ifndef VWP_STRATEGY_VISUALS
#define VWP_STRATEGY_VISUALS
long gtVisualChart=0;
int gtPane=INVALID_HANDLE;
string gtPaneName="";
double gtLastEntry=0,gtLastStop=0,gtLastTarget=0;
datetime gtLastBracketTime=0;
void VWPRememberBracket(double entry,double stop,double target){gtLastEntry=entry;gtLastStop=stop;gtLastTarget=target;gtLastBracketTime=ownedEntryTime>0 ? ownedEntryTime : TimeCurrent();}
void VWPVisualFit(datetime reference=0)
{
   // Framing is the trader's: zoom, scroll and price scale are left exactly where they were set.
   // Only our own objects are repainted.
   ChartRedraw(gtVisualChart);
}
string VWPVisualPrefix(){return "VWP_"+IntegerToString((long)Magic)+"_";}
datetime VWPVisualDay(datetime now){return VWPDay(now);}
bool VWPVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
bool gtVisualSuspended=false;
string VWPVisualFault()
{
   bool tester=MQLInfoInteger(MQL_TESTER);
   if(!tester && !TerminalInfoInteger(TERMINAL_CONNECTED))return "Disconnected | waiting for server";
   if(!tester && !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))return "Terminal trading disabled";
   if(!tester && !MQLInfoInteger(MQL_TRADE_ALLOWED))return "EA trading permission disabled";
   if(!tester && !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))return "Server account trading disabled";
   if(!tester && !VWPRuntimeAccountContextValid())return "Account context changed | trading blocked";
   if(runtimeCloseRejected)return "Close rejected | retry paused";
   if(runtimeCloseAttention)return "Close unconfirmed | recovery pending";
   if(runtimeRecoveryHold)return "Recovery needs attention | broker SL/TP retained";
   if(runtimeBlocked)return "Recovery / server order error | trading blocked";
   if(!clockReady)return "Clock history loading";
   if(!SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED) || iTime(_Symbol,PERIOD_M1,1)<=0)
      return "M1 history unavailable";
   if(!tester && !runtimeHistoryReady)return "History / indicators loading";
   if(modelDisconnected || StringFind(modelStatus,"missing M1")>=0 || modelStatus=="Clock history loading"
      || modelStatus=="Reloading opening range history" || modelStatus=="M1 history unavailable")return modelStatus;
   return "";
}
bool VWPVisualDataEnabled(){return VWPVisualEnabled() && VWPVisualFault()=="";}
void VWPVisualSuspend(bool blocked)
{
   if(blocked==gtVisualSuspended)return;
   gtVisualSuspended=blocked;
   // Preserve chart history for restoration; touch only this EA's own namespace.
   string prefix=VWPVisualPrefix(),panel=VWPPanelPrefix();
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
void VWPInitVisual()
{
   if(!VWPVisualEnabled()) return;
   string oldRows[]={"Title","Clock","Metrics","State"};
   for(int i=0;i<ArraySize(oldRows);i++)ObjectDelete(gtVisualChart,VWPVisualPrefix()+oldRows[i]);
   ChartSetInteger(gtVisualChart,CHART_EVENT_OBJECT_CREATE,true);

   // Remove only objects owned by this EA under its former object namespace.
   ObjectsDeleteAll(gtVisualChart,"GT_"+IntegerToString((long)Magic)+"_");
   // Repair retained owned drawings from builds that used the foreground layer.
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,VWPVisualPrefix())==0 && StringFind(name,VWPPanelPrefix())!=0)
      {
         ObjectSetInteger(gtVisualChart,name,OBJPROP_BACK,true);
         if(ObjectGetInteger(gtVisualChart,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         {ObjectSetInteger(gtVisualChart,name,OBJPROP_FILL,false);ObjectSetInteger(gtVisualChart,name,OBJPROP_WIDTH,1);}
      }
   }
   ObjectsDeleteAll(gtVisualChart,VWPVisualPrefix()+"VWAP");
   ObjectDelete(gtVisualChart,VWPVisualPrefix()+"Session Opening Price (SOP)");
   ObjectDelete(gtVisualChart,VWPVisualPrefix()+"Noise Up Barrier (NUB)");
      if(Model==VWAPPullback)
   {
      gtPaneName=VWPOutputFamily+" ADX "+IntegerToString((long)Magic);
      for(int window=(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
         for(int index=ChartIndicatorsTotal(gtVisualChart,window)-1;index>=0;index--)
            if(ChartIndicatorName(gtVisualChart,window,index)==gtPaneName) ChartIndicatorDelete(gtVisualChart,window,gtPaneName);
      gtPane=iCustom(_Symbol,(ENUM_TIMEFRAMES)Period(),"::ADXPane.ex5",ADXPeriod,gtPaneName);
      if(gtPane!=INVALID_HANDLE && !ChartIndicatorAdd(gtVisualChart,(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL),gtPane))
         PrintFormat("VWP_DISPLAY_ADX_ADD_FAILED error=%d",GetLastError());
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
   PanelInkSweep(VWPPanelPrefix());
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

bool vwpPanelCollapsed=false,vwpPanelRestack=false,vwpPanelMeasureOk=true;
int vwpPanelWidth=PW,vwpPanelHeight=PH,vwpPanelContentWidth=0;
string vwpPanelEmitted[];
string VWPPanelPrefix(){return VWPVisualPrefix()+"PANEL_";}
bool VWPPanelChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="SHD1" || tail=="SHD2" || tail=="BG" || tail=="HDR" || tail=="HAIR" || tail=="TTL" || tail=="BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int VWPPanelTextWidth(string text,int fs)
{
   if(!vwpPanelMeasureOk) return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -fs * 10) || !TextGetSize(text,w,h) || w==0)
   {
      vwpPanelMeasureOk=false;
      return -1;
   }
   return PanelDpi((int)w);
}
int VWPPanelWidth(string text,int fs)
{
   int w=VWPPanelTextWidth(text,fs);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));
}
void VWPPanelPush(string &lines[],string text)
{
   int size=ArraySize(lines);
   ArrayResize(lines,size+1);
   lines[size]=text;
}
int VWPPanelWrap(string text,int fs,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(PX,PANEL_PAD)-indent;
   string words[];
   int n=StringSplit(text,(ushort)' ',words);
   if(n<=0){VWPPanelPush(lines,text);return 1;}
   string line="";
   for(int i=0;i<n;i++)
   {
      string candidate=line=="" ? words[i] : line+" "+words[i];
      if(VWPPanelWidth(candidate,fs)<=limit){line=candidate;continue;}
      if(line!=""){VWPPanelPush(lines,line);line="";}
      string rest=words[i];
      while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
      {
         int cut=StringLen(rest);
         while(cut>1 && VWPPanelWidth(StringSubstr(rest,0,cut),fs)>limit) cut--;
         VWPPanelPush(lines,StringSubstr(rest,0,cut));
         rest=StringSubstr(rest,cut);
      }
   }
   if(line!="")VWPPanelPush(lines,line);
   if(ArraySize(lines)==0)VWPPanelPush(lines,"");
   return ArraySize(lines);
}
int VWPCapW(string caption,int fs)
{
   return(caption=="" ? 0 : VWPPanelWidth(caption+"  ",fs));
}
string VWPFieldMeaning(string field)
{
   if(field=="New York")            return "Current New York time used to anchor the VWAP Pullback session.";
   if(field=="Central")             return "Current Central time aligned with the VWAP and opening range.";
   if(field=="Range high")          return "High of the 30-minute opening range; breakout reference for the setup.";
   if(field=="Range low")           return "Low of the 30-minute opening range; breakdown reference for the setup.";
   if(field=="ADX")                 return "Current ADX value on the setup timeframe and the active H/V/R configuration flags.";
   if(field=="Trades")              return "Entries taken today versus the daily cap of one.";
   if(field=="Position")            return "Whether this EA currently owns an open position.";
   if(field=="Cost/lot")            return "Commission per lot plus configured slippage allowance used for cost-aware exits.";
   if(field=="VWAP")                return "Current session VWAP and take-profit multiple of the risk bracket.";
   if(field=="Sizing")              return "Current volume sizing rule and resulting lot size for this symbol.";
   if(field=="Status")              return "Current trading state or the latest entry-blocking reason.";
   if(field=="Fill marker")         return "Broker deal arrow showing fill side, time and price.";
   if(field=="Broker risk box")     return "Shaded initial risk area between broker entry and original stop.";
   if(field=="Broker profit box")   return "Shaded realized profit area between broker entry and profitable exit.";
   if(field=="Broker entry line")   return "Broker execution entry price for the owned position.";
   if(field=="Opening range high")  return "High boundary line of the opening range used as the long trigger.";
   if(field=="Opening range low")   return "Low boundary line of the opening range used as the short trigger.";
   if(field=="Entry")               return "Live position entry price.";
   if(field=="Stop")                return "Live position protective stop-loss price.";
   if(field=="Target")              return "Live position take-profit price.";
   if(field=="Session VWAP history")return "Historical session VWAP segment from completed bars.";
   if(field=="Opening range history")return "Historical opening-range boundary from completed bars.";
   return "VWAP Pullback dashboard value. Current value is shown to the right.";
}
string VWPFieldTip(string field,string value)
{
   return field + ": " + VWPFieldMeaning(field) + "\nCurrent: " + value;
}
string VWPTitleTip(bool collapsed)
{
   return "VWAP Pullback dashboard: opening range, ADX, VWAP, position and sizing controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string VWPToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int VWPPanelRow(string key,string caption,string text,int fs,color clr,int y)
{
   int capW=VWPCapW(caption,fs);
   string tip=VWPFieldTip(caption,text);
   if(caption!="")
   {
      string cname=VWPPanelPrefix()+key+"_C";
      VWPPanelLbl(cname,PX+PANEL_PAD,y,caption,fs,CLR_TEXT_MUTED);
      ObjectSetString(gtVisualChart,cname,OBJPROP_TOOLTIP,tip);
      VWPPanelPush(vwpPanelEmitted,cname);
   }
   string lines[];
   int count=VWPPanelWrap(text,fs,lines,capW);
   for(int i=0;i<count;i++)
   {
      string name=VWPPanelPrefix()+key+"_"+IntegerToString(i);
      VWPPanelLbl(name,PX+PANEL_PAD+capW,y,lines[i],fs,clr);
      ObjectSetString(gtVisualChart,name,OBJPROP_TOOLTIP,tip);
      vwpPanelContentWidth=(int)MathMax(vwpPanelContentWidth,capW+VWPPanelWidth(lines[i],fs));
      VWPPanelPush(vwpPanelEmitted,name);
      y += PanelDpi(fs * 2 + 1);
   }
   return y+2;
}
void VWPPanelDropRows()
{
   string prefix=VWPPanelPrefix();
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,prefix)!=0 || VWPPanelChrome(StringSubstr(name,StringLen(prefix)))) continue;
      bool keep=false;
      for(int j=0;j<ArraySize(vwpPanelEmitted);j++) if(vwpPanelEmitted[j]==name){keep=true;break;}
      if(!keep) ObjectDelete(gtVisualChart,name);
   }
}
void VWPPanelRect(string name, int x, int y, int w, int h, color bg, color bdr)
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

void VWPPanelLbl(string name, int x, int y, string text, int fs, color clr)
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

void VWPPanelShell()
{
    PanelThemeApply();
    if(!VWPVisualEnabled()) return;
    int height=vwpPanelCollapsed ? HH : vwpPanelHeight;
    VWPPanelRect(VWPPanelPrefix()+"SHD2", PX+5, PY+5, vwpPanelWidth, height, CLR_SHADOW2,    CLR_SHADOW2);
    VWPPanelRect(VWPPanelPrefix()+"SHD1", PX+2, PY+2, vwpPanelWidth, height, CLR_SHADOW1, CLR_SHADOW1);
    VWPPanelRect(VWPPanelPrefix()+"BG",   PX,   PY,   PW, height, CLR_PANEL_CARD,    CLR_PANEL_BORDER);
    VWPPanelRect(VWPPanelPrefix()+"HDR",  PX,   PY,   PW, HH, CLR_PANEL_BG, CLR_PANEL_BORDER);
    VWPPanelRect(VWPPanelPrefix()+"HAIR", PX,   PY+HH, vwpPanelWidth, 1, CLR_PANEL_BORDER, CLR_PANEL_BORDER);
    VWPPanelLbl(VWPPanelPrefix()+"TTL",   PX+8, PY+8, "VWAP Pullback", 9, CLR_TEXT_BODY);
    ObjectSetString(gtVisualChart,VWPPanelPrefix()+"TTL",OBJPROP_TOOLTIP,VWPTitleTip(vwpPanelCollapsed));
    string button=VWPPanelPrefix()+"BTN";
    if(ObjectFind(gtVisualChart,button)<0)
    {
        ObjectCreate(gtVisualChart,button,OBJ_BUTTON,0,0,0);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_HIDDEN,true);
        ObjectSetString(gtVisualChart,button,OBJPROP_FONT,"Segoe UI Semibold");
    }
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XDISTANCE,PX+vwpPanelWidth-29);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_ZORDER,10002);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YDISTANCE,PY+5);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_FONTSIZE,12);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_COLOR,(long)CLR_TEXT_BODY);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BGCOLOR,(long)CLR_PANEL_BG);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BORDER_COLOR,(long)CLR_PANEL_BORDER);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_STATE,false);
    ObjectSetString(gtVisualChart,button,OBJPROP_TEXT,vwpPanelCollapsed ? "+" : "-");
    ObjectSetString(gtVisualChart,button,OBJPROP_TOOLTIP,VWPToggleTip(vwpPanelCollapsed));
    if(vwpPanelCollapsed)
    {
        ArrayResize(vwpPanelEmitted,0);
        VWPPanelDropRows();
    }
}

void VWPPanelRows(datetime clock,string state,double adx,double nub)
{
   if(vwpPanelRestack){vwpPanelRestack=false;ObjectsDeleteAll(gtVisualChart,VWPPanelPrefix());}
   // Create the frame before the row labels: rectangle labels created after the labels
   // paint over them in the tester's device list, leaving an empty panel body.
   VWPPanelShell();
   ArrayResize(vwpPanelEmitted,0);
   vwpPanelContentWidth=0;
   if(!vwpPanelCollapsed)
   {
            int y=PY+40;
      y=VWPPanelRow("SRV","New York",clockReady?TimeToString(VWPNewYork(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=VWPPanelRow("CT","Central",clockReady?TimeToString(VWPCentral(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=VWPPanelRow("HI","Range high",rangeReady && orHigh>0?DoubleToString(orHigh,2):"--",8,CLR_TEXT_POS,y);
      y=VWPPanelRow("LO","Range low",rangeReady && orLow>0?DoubleToString(orLow,2):"--",8,CLR_TEXT_NEG,y);
      y=VWPPanelRow("ADX","ADX",StringFormat("%.2f | %s%s%s",adx,setup.H?"H":"-",setup.V?"V":"-",setup.R?"R":"-"),8,CLR_TEXT_MUTED,y);
      y=VWPPanelRow("ENT","Trades",IntegerToString(entries)+"/1",8,CLR_TEXT_POS,y);
      y=VWPPanelRow("POS","Position",OwnPosition()?"Open":"Flat",8,CLR_TEXT_POS,y);
      y=VWPPanelRow("CST","Cost/lot",StringFormat("$%.2f | slip %dp",VWPCommissionEstimate(),SlippagePoints),8,CLR_TEXT_INFO,y);
      y=VWPPanelRow("VWP","VWAP",StringFormat("%s | TP 1.27R",setup.Vwap>0?DoubleToString(setup.Vwap,2):"--"),8,CLR_TEXT_WARN,y);
      y=VWPPanelRow("SIZ","Sizing",VWPSizingLabel(),8,CLR_TEXT_WARN,y);
      y=VWPPanelRow("SL","Status",state,8,CLR_TEXT_NEG,y);
      vwpPanelHeight=y-PY+2;
   }
   int title=VWPPanelWidth("VWAP Pullback",9)+44;
   vwpPanelWidth=(int)(vwpPanelCollapsed ? title : PanelFitWidth(PX,vwpPanelContentWidth,PANEL_PAD,title));
   VWPPanelShell();
   VWPPanelDropRows();
}
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!VWPVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,VWPVisualPrefix())!=0)
   {vwpPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {VWPDraw();ChartRedraw(gtVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==VWPPanelPrefix()+"BTN")
   {ObjectSetInteger(gtVisualChart,sparam,OBJPROP_STATE,false);vwpPanelCollapsed=!vwpPanelCollapsed;VWPDraw();ChartRedraw(gtVisualChart);}
}

datetime VWPHistoryFloor=0,VWPHistoryRendered=0;
bool vwpBrokerVisualDirty=true;
bool vwpBrokerVisualInitialized=false;
struct VWPBrokerView
{
   ulong id;int side;datetime entered,exited;double entryValue,volume,exitValue,exitVolume,stop;bool mixed;
};
VWPBrokerView vwpBrokerView[];
void VWPTradeBox(string key,datetime left,datetime right,double entry,double edge,color ink)
{
   if(!VWPVisualDataEnabled())return;
   string id=VWPVisualPrefix()+key;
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
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VWPFieldTip(keyName,StringFormat("%s | entry %.*f | edge %.*f | %s to %s",key,_Digits,entry,_Digits,edge,TimeToString(left,TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void VWPPaintBrokerTrades(datetime now)
{
   bool rebuild=vwpBrokerVisualDirty;
   if(rebuild)
   {
      int bars=Bars(_Symbol,_Period);
      datetime begin=!vwpBrokerVisualInitialized && bars>0?iTime(_Symbol,_Period,bars-1):now-45*86400;
      begin=now-90*86400; // Include owned openings preceding the visible history window.
      if(!HistorySelect(begin,now))return;
      vwpBrokerVisualInitialized=true;
      ArrayResize(vwpBrokerView,0);
      // Retire average-price arrows from earlier builds; exact deal tickets replace them.
      ObjectsDeleteAll(gtVisualChart,VWPVisualPrefix()+"Entry_");
      ObjectsDeleteAll(gtVisualChart,VWPVisualPrefix()+"Exit_");
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong d=HistoryDealGetTicket(i);
         if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol)continue;
         long kind=HistoryDealGetInteger(d,DEAL_ENTRY);
         ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);int k=-1;
         for(int j=0;j<ArraySize(vwpBrokerView);j++)if(vwpBrokerView[j].id==id){k=j;break;}
         if(kind==DEAL_ENTRY_IN)
         {
            if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic)continue;
            if(k<0){k=ArraySize(vwpBrokerView);ArrayResize(vwpBrokerView,k+1);ZeroMemory(vwpBrokerView[k]);vwpBrokerView[k].id=id;vwpBrokerView[k].entered=(datetime)HistoryDealGetInteger(d,DEAL_TIME);}
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            vwpBrokerView[k].side=HistoryDealGetInteger(d,DEAL_TYPE)==DEAL_TYPE_BUY?1:-1;
            vwpBrokerView[k].entryValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);vwpBrokerView[k].volume+=qty;
            ulong order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
            double sl=HistoryOrderGetDouble(order,ORDER_SL);if(sl>0)vwpBrokerView[k].stop=sl;
         }
         else if(k>=0 && (kind==DEAL_ENTRY_OUT || kind==DEAL_ENTRY_OUT_BY))
         {
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            vwpBrokerView[k].exitValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);vwpBrokerView[k].exitVolume+=qty;
            vwpBrokerView[k].exited=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
         }
      }
      // Shared/netting positions with mixed opening ownership or reversals are not attributed.
      for(int i=0;i<HistoryDealsTotal();i++){
         ulong deal=HistoryDealGetTicket(i);long kind=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if(kind!=DEAL_ENTRY_IN && kind!=DEAL_ENTRY_INOUT)continue;
         ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         for(int k=0;k<ArraySize(vwpBrokerView);k++)if(vwpBrokerView[k].id==id
            && (kind==DEAL_ENTRY_INOUT || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic))vwpBrokerView[k].mixed=true;
      }
      // Exact deal prices/timestamps, including partial fills and manual exits of owned positions.
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)continue;
         ulong position=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         bool owned=false;
         for(int k=0;k<ArraySize(vwpBrokerView);k++)if(vwpBrokerView[k].id==position && !vwpBrokerView[k].mixed){owned=true;break;}
         datetime at=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         long type=HistoryDealGetInteger(deal,DEAL_TYPE);
         if(!owned || at<VWPHistoryFloor || (type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL))continue;
         VWPDrawFill(type==DEAL_TYPE_BUY?1:-1,at,HistoryDealGetDouble(deal,DEAL_PRICE),"Deal "+IntegerToString((long)deal));
      }
      vwpBrokerVisualDirty=false;
   }
   for(int i=0;i<ArraySize(vwpBrokerView);i++)
   {
      if(vwpBrokerView[i].volume<=0 || vwpBrokerView[i].mixed)continue;
      double entry=vwpBrokerView[i].entryValue/vwpBrokerView[i].volume;
      bool closed=vwpBrokerView[i].exitVolume>=vwpBrokerView[i].volume-1e-8;
      if(closed && (!rebuild || vwpBrokerView[i].exited<VWPHistoryFloor))continue;
      datetime right=closed?vwpBrokerView[i].exited:(datetime)MathMax((double)now,(double)(vwpBrokerView[i].entered+3*PeriodSeconds(_Period)));
      double exit=closed?vwpBrokerView[i].exitValue/vwpBrokerView[i].exitVolume:0;
      double stop=vwpBrokerView[i].stop>0?vwpBrokerView[i].stop:0;
      // Keep original order SL as risk geometry; an exit fill is not the initial stop.
      string tag="Broker "+IntegerToString((long)vwpBrokerView[i].id);
      if(stop>0)VWPTradeBox(tag+" risk",vwpBrokerView[i].entered,right,entry,stop,C'55,57,68');
      VWPLine(tag+" entry",entry,C'214,218,224',STYLE_SOLID,vwpBrokerView[i].entered,right);
      if(closed && vwpBrokerView[i].side*(exit-entry)>0)VWPTradeBox(tag+" profit",vwpBrokerView[i].entered,right,entry,exit,C'22,55,120');
      // Per-deal arrows above are authoritative; averages only define the position box.
   }
}

void VWPDrawFill(int side,datetime time,double price,string label)
{
   if(!VWPVisualDataEnabled()) return;
   string id=VWPVisualPrefix()+label+"_"+IntegerToString((long)time);
   ObjectCreate(gtVisualChart,id,side==1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,time,price);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VWPFieldTip("Fill marker",(side==1 ? "Buy" : "Sell")+" "+label+" @ "+DoubleToString(price,_Digits)+" | "+TimeToString(time,TIME_DATE|TIME_SECONDS)));
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
}
void VWPLine(string key,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID,datetime left=0,datetime right=0)
{
   if(!VWPVisualDataEnabled())return;
   string id=VWPVisualPrefix()+key;
   if(left==0)
   {
      left=VWPSessionTime(day);
      if(StringFind(key,"Opening range")==0) left+=510*60;
      else if(StringFind(key,"Overnight")==0 || StringFind(key,"Bias")==0)
         left-=(OvernightStart==23 ? 3600 : 0);
      else if(StringFind(key,"Synthetic")==0) left=virtualStart;
      else if(key=="Entry" || key=="Stop" || key=="Target")
         left=ownedEntryTime>0 ? ownedEntryTime : (datetime)PositionGetInteger(POSITION_TIME);
      else if(StringFind(key,"Last ")==0) left=gtLastBracketTime;
   }
   if(right==0) right=VWPSessionTime(day)+VWPSessionCutoff(VWPSessionTime(day),(int)Model)*60;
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
   string lineLabel=key;
   if(StringFind(key,"Broker ")==0) lineLabel="Broker entry line";
   else if(StringFind(key,"Opening range high")==0) lineLabel="Opening range high";
   else if(StringFind(key,"Opening range low")==0) lineLabel="Opening range low";
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VWPFieldTip(lineLabel,StringFormat("%s | %.*f | %s to %s (broker time)",key,_Digits,price,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}

void VWPHistoryLine(string key,datetime left,double a,datetime right,double b,color ink)
{
   if(!VWPVisualDataEnabled() || right<=left || a<=0 || b<=0)return;
   string id=VWPVisualPrefix()+"HISTORY_"+key;
   if(ObjectFind(gtVisualChart,id)<0)ObjectCreate(gtVisualChart,id,OBJ_TREND,0,left,a,right,b);
   ObjectMove(gtVisualChart,id,0,left,a);ObjectMove(gtVisualChart,id,1,right,b);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_STYLE,STYLE_DOT);ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_RIGHT,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   string histField=(StringFind(key,"Opening range")>=0 ? "Opening range history" : "Session VWAP history");
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VWPFieldTip(histField,StringFormat("%s | %.*f to %.*f | %s to %s",key,_Digits,a,_Digits,b,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void VWPHistoricalSessions(datetime now)
{
   if(!VWPVisualDataEnabled() || MQLInfoInteger(MQL_TESTER))return;
   datetime today=VWPVisualDay(now);static datetime retry=0;
   if(VWPHistoryRendered==today || now<retry)return;
   retry=now+60;
   MqlRates b[];ArraySetAsSeries(b,false);
   int count=CopyRates(_Symbol,PERIOD_M1,now-14*86400,now-60,b);
   if(count<=0 || !SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED))return;
   datetime dates[3];int found=0;datetime last=0;
   for(int i=count-1;i>=0 && found<3;i--){
      datetime key=VWPVisualDay(b[i].time);
      datetime ny=VWPNewYork(VWPSessionTime(key));MqlDateTime d;TimeToStruct(ny,d);
      if(d.day_of_week==0 || d.day_of_week==6)continue;
      if(key==last)continue;last=key;dates[found++]=key;
   }
   if(found==0)return;
   bool complete=found==3;
   VWPHistoryFloor=VWPSessionTime(dates[found-1]);
   ObjectsDeleteAll(gtVisualChart,VWPVisualPrefix()+"HISTORY_");
   for(int n=found-1;n>=0;n--){
      datetime sd=dates[n],anchor=VWPSessionTime(sd);
      if(sd==today)continue;
      datetime right=anchor+VWPSessionCutoff(anchor,(int)Model)*60;
      string tag=IntegerToString((long)sd)+"_";
      double pv=0,vol=0,prior=0,hi=-DBL_MAX,lo=DBL_MAX,op=0,nh=-DBL_MAX,nl=DBL_MAX;
      datetime priorTime=0,segment=0,segmentLeft=0;double segmentValue=0;int opened=0;
      int seconds=MathMax(60,PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(gtVisualChart)));
      int start=510,openingLength=30;
      for(int i=0;i<count;i++){
         datetime t=b[i].time;
         if(t>=anchor-3600 && t<anchor+510*60){nh=MathMax(nh,b[i].high);nl=MathMin(nl,b[i].low);}
         if(t<anchor+start*60 || t>=right)continue;
         if(t<anchor+(start+openingLength)*60){if(t==anchor+start*60)op=b[i].open;opened++;hi=MathMax(hi,b[i].high);lo=MathMin(lo,b[i].low);}
         double q=(double)(b[i].real_volume>0?b[i].real_volume:b[i].tick_volume);
         pv+=(b[i].high+b[i].low+b[i].close)/3*q;vol+=q;double value=vol>0?pv/vol:0;
         if(priorTime>0 && t==priorTime+60){
            datetime slot=(datetime)((long)t/seconds*seconds+seconds);
            if(slot!=segment){segment=slot;segmentLeft=priorTime+60;segmentValue=prior;}
            VWPHistoryLine(tag+"VWAP_"+IntegerToString((long)slot),segmentLeft,segmentValue,t+60,value,clrDeepSkyBlue);
         }
         priorTime=t;prior=value;
      }
      
      if(opened!=openingLength || op<=0)complete=false;
      if(opened==openingLength && op>0 ){
         VWPHistoryLine(tag+"Opening range high",anchor+510*60,hi,right,hi,clrOrange);
         VWPHistoryLine(tag+"Opening range low",anchor+510*60,lo,right,lo,clrOrange);
      }
   }
   if(complete)VWPHistoryRendered=today;
   vwpBrokerVisualDirty=true;
}
void VWPDraw()
{
   if(!VWPVisualEnabled())return;
   string fault=VWPVisualFault();
   VWPVisualSuspend(fault!="");
   if(fault!="")
   {
      datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
      VWPPanelRows(now,fault,0,0);
      ChartRedraw(gtVisualChart);return;
   }
   VWPHistoricalSessions(TimeCurrent());
   if(!VWPVisualEnabled())return;
   datetime clock=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
   if(rangeReady)
   {
      datetime left=VWPSessionTime(day,510),right=VWPSessionTime(day,955);
      VWPLine("Opening range high",orHigh,clrOrange,STYLE_DOT,left,right);
      VWPLine("Opening range low",orLow,clrOrange,STYLE_DOT,left,right);
   }
   string keys[]={"Entry","Stop","Target"};
   if(OwnPosition())
   {
      datetime left=(datetime)PositionGetInteger(POSITION_TIME),right=VWPSessionTime(day,955);
      VWPLine(keys[0],PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT,left,right);
      VWPLine(keys[1],PositionGetDouble(POSITION_SL),clrTomato,STYLE_DASH,left,right);
      VWPLine(keys[2],PositionGetDouble(POSITION_TP),clrLimeGreen,STYLE_DASH,left,right);
   }
   else for(int i=0;i<3;i++)ObjectDelete(0,VWPVisualPrefix()+keys[i]);
   string state=runtimeRecoveryHold?"Recovery needs attention | broker SL/TP retained":!EnableTrading?"New entries disabled":runtimeBlocked?"Recovery blocked":!clockReady?"Clock history loading":modelStatus;
   if(runtimeCloseAttention)state="Close unconfirmed | no duplicate request";
   if(runtimeCloseRejected)state="Close rejected | retry paused";
   VWPPaintBrokerTrades(clock);VWPPanelRows(clock,state,m1.Value,0);
   ChartRedraw(0);
}
void VWPRefreshLiveVisuals(datetime now){ModelUpdate(false);}

#endif


