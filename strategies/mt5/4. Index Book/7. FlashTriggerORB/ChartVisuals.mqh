#ifndef FLASH_STRATEGY_VISUALS
#define FLASH_STRATEGY_VISUALS
long gtVisualChart=0;
double gtLastEntry=0,gtLastStop=0,gtLastTarget=0;
datetime gtLastBracketTime=0;
void FlashRememberBracket(double entry,double stop,double target){gtLastEntry=entry;gtLastStop=stop;gtLastTarget=target;gtLastBracketTime=ownedEntryTime>0 ? ownedEntryTime : TimeCurrent();}
void FlashVisualFit(datetime reference=0)
{
   // Framing is the trader's: zoom, scroll and price scale are left exactly where they were set.
   // Only our own objects are repainted.
   ChartRedraw(gtVisualChart);
}
string FlashVisualPrefix(){return "FLASH_"+IntegerToString((long)Magic)+"_";}
datetime FlashVisualDay(datetime now){return FlashDay(now)+(FlashMinute(now)>=23*60 ? 86400 : 0);}
bool FlashVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
bool gtVisualSuspended=false;
string FlashVisualFault()
{
   bool tester=MQLInfoInteger(MQL_TESTER);
   if(!tester && !TerminalInfoInteger(TERMINAL_CONNECTED))return "Disconnected | waiting for server";
   if(!tester && !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))return "Terminal trading disabled";
   if(!tester && !MQLInfoInteger(MQL_TRADE_ALLOWED))return "EA trading permission disabled";
   if(!tester && !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))return "Server account trading disabled";
   if(!tester && !FlashRuntimeAccountContextValid())return "Account context changed | trading blocked";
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
bool FlashVisualDataEnabled(){return FlashVisualEnabled() && FlashVisualFault()=="";}
void FlashVisualSuspend(bool blocked)
{
   if(blocked==gtVisualSuspended)return;
   gtVisualSuspended=blocked;
   // Preserve chart history for restoration; touch only this EA's own namespace.
   string prefix=FlashVisualPrefix(),panel=FlashPanelPrefix();
   for(int index=ObjectsTotal(gtVisualChart,-1,-1)-1;index>=0;index--)
   {
      string name=ObjectName(gtVisualChart,index,-1,-1);
      if(StringFind(name,prefix)!=0 || StringFind(name,panel)==0)continue;
      ObjectSetInteger(gtVisualChart,name,OBJPROP_TIMEFRAMES,blocked ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS);
   }
   ChartRedraw(gtVisualChart);
}
void FlashInitVisual()
{
   if(!FlashVisualEnabled()) return;
   string oldRows[]={"Title","Clock","Metrics","State"};
   for(int i=0;i<ArraySize(oldRows);i++)ObjectDelete(gtVisualChart,FlashVisualPrefix()+oldRows[i]);
   ChartSetInteger(gtVisualChart,CHART_EVENT_OBJECT_CREATE,true);

   // Remove only objects owned by this EA under its former object namespace.
   ObjectsDeleteAll(gtVisualChart,"GT_"+IntegerToString((long)Magic)+"_");
   // Repair retained owned drawings from builds that used the foreground layer.
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,FlashVisualPrefix())==0 && StringFind(name,FlashPanelPrefix())!=0)
      {
         ObjectSetInteger(gtVisualChart,name,OBJPROP_BACK,true);
         if(ObjectGetInteger(gtVisualChart,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         {ObjectSetInteger(gtVisualChart,name,OBJPROP_FILL,false);ObjectSetInteger(gtVisualChart,name,OBJPROP_WIDTH,1);}
      }
   }
   ObjectsDeleteAll(gtVisualChart,FlashVisualPrefix()+"VWAP");
   ObjectDelete(gtVisualChart,FlashVisualPrefix()+"Session Opening Price (SOP)");
   ObjectDelete(gtVisualChart,FlashVisualPrefix()+"Noise Up Barrier (NUB)");
      // Flash trades one 14:30 UTC M15 candle: retire the range/VWAP template objects and the ADX pane
   // that no input in this model reads.
   string retired[]={"Opening range high","Opening range low","Overnight high","Overnight low",
                     "Bias upper third","Bias lower third","Synthetic SL","Synthetic TP",
                     "Last entry (reference)","Last stop (reference)","Last target (reference)"};
   for(int i=0;i<ArraySize(retired);i++) ObjectDelete(gtVisualChart,FlashVisualPrefix()+retired[i]);
   ObjectsDeleteAll(gtVisualChart,FlashVisualPrefix()+"HISTORY_");
   for(int window=(int)ChartGetInteger(gtVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
      for(int index=ChartIndicatorsTotal(gtVisualChart,window)-1;index>=0;index--)
         if(StringFind(ChartIndicatorName(gtVisualChart,window,index),FlashOutputFamily)>=0)
            ChartIndicatorDelete(gtVisualChart,window,ChartIndicatorName(gtVisualChart,window,index));
}

const int PX=10,PY=20,PW=210,PH=215,HH=32;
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
   PanelInkSweep(FlashPanelPrefix());
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

bool flashPanelCollapsed=false,flashPanelRestack=false;
bool flashPanelMeasureOk=true;
int flashPanelWidth=PW,flashPanelHeight=PH,flashPanelContentWidth=0;
string flashPanelEmitted[];
string FlashPanelPrefix(){return FlashVisualPrefix()+"PANEL_";}
bool FlashPanelChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="SHD1" || tail=="SHD2" || tail=="BG" || tail=="HDR" || tail=="HAIR" || tail=="TTL" || tail=="BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int FlashPanelTextWidth(string text,int fs)
{
   if(!flashPanelMeasureOk) return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -fs * 10) || !TextGetSize(text,w,h) || w==0)
   {
      flashPanelMeasureOk=false;
      return -1;
   }
   return PanelDpi((int)w);
}
int FlashPanelWidth(string text,int fs)
{
   int w=FlashPanelTextWidth(text,fs);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));
}
void FlashPanelPush(string &lines[],string text)
{
   int size=ArraySize(lines);
   ArrayResize(lines,size+1);
   lines[size]=text;
}
int FlashPanelWrap(string text,int fs,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(PX,PANEL_PAD)-indent;
   string words[];
   int n=StringSplit(text,(ushort)' ',words);
   if(n<=0){FlashPanelPush(lines,text);return 1;}
   string line="";
   for(int i=0;i<n;i++)
   {
      string candidate=line=="" ? words[i] : line+" "+words[i];
      if(FlashPanelWidth(candidate,fs)<=limit){line=candidate;continue;}
      if(line!=""){FlashPanelPush(lines,line);line="";}
      string rest=words[i];
      while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
      {
         int cut=StringLen(rest);
         while(cut>1 && FlashPanelWidth(StringSubstr(rest,0,cut),fs)>limit) cut--;
         FlashPanelPush(lines,StringSubstr(rest,0,cut));
         rest=StringSubstr(rest,cut);
      }
   }
   if(line!="")FlashPanelPush(lines,line);
   if(ArraySize(lines)==0)FlashPanelPush(lines,"");
   return ArraySize(lines);
}
string FlashFieldMeaning(string field)
{
   if(field=="New York")                      return "Current New York time used to anchor the trading session.";
   if(field=="UTC")                           return "Current UTC clock used to locate the 14:30-14:45 UTC trigger candle.";
   if(field=="Trigger high")                  return "High of the 14:30-14:45 UTC trigger candle; breakout level for long entries.";
   if(field=="Trigger low")                   return "Low of the 14:30-14:45 UTC trigger candle; invalidation and initial stop level.";
   if(field=="Window")                        return "Current trading window state relative to the trigger candle.";
   if(field=="Entries")                       return "Entries taken today versus allowed attempts (one per UTC date).";
   if(field=="Position")                      return "Whether this EA currently owns an open Flash Trigger position.";
   if(field=="Cost/lot")                      return "Commission per lot plus configured slippage allowance used for cost-aware exits.";
   if(field=="Trail")                         return "Trail state, best M1 peak and current trailing stop price.";
   if(field=="Sizing")                        return "Current volume sizing rule and resulting lot size for this symbol.";
   if(field=="Status")                        return "Current trading state or the latest entry-blocking reason.";
   if(field=="Fill marker")                   return "Broker deal arrow showing fill side, time and price.";
   if(field=="Broker risk box")               return "Shaded initial risk area between broker entry and original stop.";
   if(field=="Broker profit box")             return "Shaded realized profit area between broker entry and profitable exit.";
   if(field=="Broker entry line")             return "Broker execution entry price for the owned position.";
   if(field=="Trigger candle box")            return "The 14:30-14:45 UTC M15 reference candle whose high triggers and low invalidates.";
   if(field=="Trigger high line")             return "Breakout level at the high of the trigger candle.";
   if(field=="Trigger low line")              return "Invalidation level at the low of the trigger candle.";
   if(field=="Trail activation line")         return "Entry price plus the ATR trail activation distance where trailing starts.";
   if(field=="Trail peak line")               return "Best completed M1 high used to ratchet the trailing stop.";
   if(field=="Trail stop line")               return "Current ratcheted trailing stop-loss level.";
   if(field=="Synthetic SL")                  return "Simulated stop-loss level for a chart-only trade.";
   if(field=="Synthetic TP")                  return "Simulated take-profit level for a chart-only trade.";
   if(field=="Entry")                         return "Live position entry price.";
   if(field=="Stop")                          return "Live position protective stop-loss price.";
   if(field=="Target")                        return "Live position take-profit price.";
   if(field=="Last entry (reference)")        return "Reference entry price of the most recent resolved bracket.";
   if(field=="Last stop (reference)")         return "Reference stop price of the most recent resolved bracket.";
   if(field=="Last target (reference)")       return "Reference target price of the most recent resolved bracket.";
   return "Flash Trigger ORB dashboard value. Current value is shown to the right.";
}
string FlashFieldTip(string field,string value)
{
   return field + ": " + FlashFieldMeaning(field) + "\nCurrent: " + value;
}
string FlashTitleTip(bool collapsed)
{
   return "Flash Trigger ORB dashboard: 14:30-14:45 UTC trigger candle, entries, trail and sizing controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string FlashToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int FlashCapW(string caption,int fs)
{
   return(caption=="" ? 0 : FlashPanelWidth(caption+"  ",fs));
}
int FlashPanelRow(string key,string caption,string text,int fs,color clr,int y)
{
   int capW=FlashCapW(caption,fs);
   string tip=FlashFieldTip(caption,text);
   if(caption!="")
   {
      string cname=FlashPanelPrefix()+key+"_C";
      FlashPanelLbl(cname,PX+PANEL_PAD,y,caption,fs,CLR_TEXT_MUTED);
      ObjectSetString(gtVisualChart,cname,OBJPROP_TOOLTIP,tip);
      FlashPanelPush(flashPanelEmitted,cname);
   }
   string lines[];
   int count=FlashPanelWrap(text,fs,lines,capW);
   for(int i=0;i<count;i++)
   {
      string name=FlashPanelPrefix()+key+"_"+IntegerToString(i);
      FlashPanelLbl(name,PX+PANEL_PAD+capW,y,lines[i],fs,clr);
      ObjectSetString(gtVisualChart,name,OBJPROP_TOOLTIP,tip);
      flashPanelContentWidth=(int)MathMax(flashPanelContentWidth,capW+FlashPanelWidth(lines[i],fs));
      FlashPanelPush(flashPanelEmitted,name);
      y += PanelDpi(fs * 2 + 1);
   }
   return y+2;
}
void FlashPanelDropRows()
{
   string prefix=FlashPanelPrefix();
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,prefix)!=0 || FlashPanelChrome(StringSubstr(name,StringLen(prefix)))) continue;
      bool keep=false;
      for(int j=0;j<ArraySize(flashPanelEmitted);j++) if(flashPanelEmitted[j]==name){keep=true;break;}
      if(!keep) ObjectDelete(gtVisualChart,name);
   }
}
void FlashPanelRect(string name, int x, int y, int w, int h, color bg, color bdr)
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

void FlashPanelLbl(string name, int x, int y, string text, int fs, color clr)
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
    ObjectSetInteger(gtVisualChart, name, OBJPROP_XDISTANCE, x);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_YDISTANCE, y);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_FONTSIZE,  fs);
    ObjectSetInteger(gtVisualChart, name, OBJPROP_COLOR,     (long)clr);
    ObjectSetString(gtVisualChart,  name, OBJPROP_TEXT,      text);
}

void FlashPanelShell()
{
    PanelThemeApply();
    if(!FlashVisualEnabled()) return;
    int height=flashPanelCollapsed ? HH : flashPanelHeight;
    FlashPanelRect(FlashPanelPrefix()+"SHD2", PX+5, PY+5, flashPanelWidth, height, CLR_SHADOW2,    CLR_SHADOW2);
    FlashPanelRect(FlashPanelPrefix()+"SHD1", PX+2, PY+2, flashPanelWidth, height, CLR_SHADOW1, CLR_SHADOW1);
    FlashPanelRect(FlashPanelPrefix()+"BG",   PX,   PY,   flashPanelWidth, height, CLR_PANEL_CARD,    CLR_PANEL_BORDER);
    FlashPanelRect(FlashPanelPrefix()+"HDR",  PX,   PY,   flashPanelWidth, HH, CLR_PANEL_BG, CLR_PANEL_BORDER);
    FlashPanelRect(FlashPanelPrefix()+"HAIR", PX,   PY+HH, flashPanelWidth, 1, CLR_PANEL_BORDER, CLR_PANEL_BORDER);
    FlashPanelLbl(FlashPanelPrefix()+"TTL",   PX+8, PY+8, "Flash Trigger ORB", 9, CLR_TEXT_BODY);
    ObjectSetString(gtVisualChart,FlashPanelPrefix()+"TTL",OBJPROP_TOOLTIP,FlashTitleTip(flashPanelCollapsed));
    string button=FlashPanelPrefix()+"BTN";
    if(ObjectFind(gtVisualChart,button)<0)
    {
        ObjectCreate(gtVisualChart,button,OBJ_BUTTON,0,0,0);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
        ObjectSetInteger(gtVisualChart,button,OBJPROP_HIDDEN,true);
        ObjectSetString(gtVisualChart,button,OBJPROP_FONT,"Segoe UI Semibold");
    }
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XDISTANCE,PX+flashPanelWidth-29);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_ZORDER,10002);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YDISTANCE,PY+5);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_XSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_YSIZE,22);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_FONTSIZE,12);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_COLOR,(long)CLR_TEXT_BODY);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BGCOLOR,(long)CLR_PANEL_BG);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_BORDER_COLOR,(long)CLR_PANEL_BORDER);
    ObjectSetInteger(gtVisualChart,button,OBJPROP_STATE,false);
    ObjectSetString(gtVisualChart,button,OBJPROP_TEXT,flashPanelCollapsed ? "+" : "-");
    ObjectSetString(gtVisualChart,button,OBJPROP_TOOLTIP,FlashToggleTip(flashPanelCollapsed));
    if(flashPanelCollapsed)
    {
        ArrayResize(flashPanelEmitted,0);
        FlashPanelDropRows();
    }
}

void FlashPanelRows(datetime clock,string state)
{
   if(flashPanelRestack){flashPanelRestack=false;ObjectsDeleteAll(gtVisualChart,FlashPanelPrefix());}
   // The chart is not live while OnInit runs: objects created there never paint, and the
   // frame stayed empty. Rebuild the panel from scratch on the first draws, then stop.
   static int flashPanelRebuild=0;
   if(flashPanelRebuild<3){flashPanelRebuild++;ObjectsDeleteAll(gtVisualChart,FlashPanelPrefix());}
   ArrayResize(flashPanelEmitted,0);
   flashPanelContentWidth=0;
   if(!flashPanelCollapsed)
   {
      string window=flashTargetReady
         ? TimeToString(FlashClockUTC(flashTargetCandleServer),TIME_MINUTES)+"-"+
           TimeToString(FlashClockUTC(flashTargetCandleServer+15*60),TIME_MINUTES)+" UTC"
         : "14:30-14:45 UTC";
            int y=PY+40;
      y=FlashPanelRow("SRV","New York",clockReady?TimeToString(FlashNewYork(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=FlashPanelRow("UTC","UTC",clockReady?TimeToString(FlashClockUTC(clock),TIME_SECONDS):"Loading...",8,CLR_TEXT_MUTED,y);
      y=FlashPanelRow("TRG","Trigger high",flashTargetReady?DoubleToString(flashTargetHigh,2):"Pending",8,CLR_TEXT_POS,y);
      y=FlashPanelRow("LOW","Trigger low",flashTargetReady?DoubleToString(flashTargetLow,2)+" = stop":"Pending",8,CLR_TEXT_NEG,y);
      y=FlashPanelRow("STG","Window",window,8,CLR_TEXT_INFO,y);
      y=FlashPanelRow("ENT","Entries",StringFormat("%d/%d | one per UTC date",entries,FlashMaxAttempts),8,CLR_TEXT_POS,y);
      y=FlashPanelRow("POS","Position",OwnPosition()?"Open":"Flat",8,CLR_TEXT_NEG,y);
      y=FlashPanelRow("CST","Cost/lot",StringFormat("$%.2f | slip %dp",FlashCommissionEstimate(),SlippagePoints),8,CLR_TEXT_INFO,y);
      y=FlashPanelRow("TRL","Trail",StringFormat("%s | peak %.2f | stop %.2f",flashTrailActive?"active":"armed",flashPeakM1High,flashTrailStop),8,CLR_TEXT_WARN,y);
      y=FlashPanelRow("SIZ","Sizing",FlashSizingLabel(),8,CLR_TEXT_WARN,y);
      y=FlashPanelRow("SL","Status",state,8,CLR_TEXT_NEG,y);
      flashPanelHeight=y-PY+2;
   }
   int title=FlashPanelWidth("Flash Trigger ORB",9)+44;
   flashPanelWidth=(int)(flashPanelCollapsed ? title : PanelFitWidth(PX,flashPanelContentWidth,PANEL_PAD,title));
   FlashPanelShell();
   FlashPanelDropRows();
}
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!FlashVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,FlashPanelPrefix())!=0)
   {flashPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {FlashDraw();ChartRedraw(gtVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==FlashPanelPrefix()+"BTN")
   {ObjectSetInteger(gtVisualChart,sparam,OBJPROP_STATE,false);flashPanelCollapsed=!flashPanelCollapsed;FlashDraw();ChartRedraw(gtVisualChart);}
}

datetime FlashHistoryFloor=0,FlashHistoryRendered=0;
bool flashBrokerVisualDirty=true;
bool flashBrokerVisualInitialized=false;
struct FlashBrokerView
{
   ulong id;int side;datetime entered,exited;double entryValue,volume,exitValue,exitVolume,stop;bool mixed;
};
FlashBrokerView flashBrokerView[];
void FlashTradeBox(string key,datetime left,datetime right,double entry,double edge,color ink)
{
   if(!FlashVisualDataEnabled())return;
   string id=FlashVisualPrefix()+key;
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
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,FlashFieldTip(keyName,StringFormat("%s | entry %.*f | edge %.*f | %s to %s",key,_Digits,entry,_Digits,edge,TimeToString(left,TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void FlashPaintBrokerTrades(datetime now)
{
   bool rebuild=flashBrokerVisualDirty;
   if(rebuild)
   {
      int bars=Bars(_Symbol,_Period);
      datetime begin=!flashBrokerVisualInitialized && bars>0?iTime(_Symbol,_Period,bars-1):now-45*86400;
      begin=now-90*86400; // Include owned openings preceding the visible history window.
      if(!HistorySelect(begin,now))return;
      flashBrokerVisualInitialized=true;
      ArrayResize(flashBrokerView,0);
      // Retire average-price arrows from earlier builds; exact deal tickets replace them.
      ObjectsDeleteAll(gtVisualChart,FlashVisualPrefix()+"Entry_");
      ObjectsDeleteAll(gtVisualChart,FlashVisualPrefix()+"Exit_");
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong d=HistoryDealGetTicket(i);
         if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol)continue;
         long kind=HistoryDealGetInteger(d,DEAL_ENTRY);
         ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);int k=-1;
         for(int j=0;j<ArraySize(flashBrokerView);j++)if(flashBrokerView[j].id==id){k=j;break;}
         if(kind==DEAL_ENTRY_IN)
         {
            if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic)continue;
            if(k<0){k=ArraySize(flashBrokerView);ArrayResize(flashBrokerView,k+1);ZeroMemory(flashBrokerView[k]);flashBrokerView[k].id=id;flashBrokerView[k].entered=(datetime)HistoryDealGetInteger(d,DEAL_TIME);}
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            flashBrokerView[k].side=HistoryDealGetInteger(d,DEAL_TYPE)==DEAL_TYPE_BUY?1:-1;
            flashBrokerView[k].entryValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);flashBrokerView[k].volume+=qty;
            ulong order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
            double sl=HistoryOrderGetDouble(order,ORDER_SL);if(sl>0)flashBrokerView[k].stop=sl;
         }
         else if(k>=0 && (kind==DEAL_ENTRY_OUT || kind==DEAL_ENTRY_OUT_BY))
         {
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            flashBrokerView[k].exitValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);flashBrokerView[k].exitVolume+=qty;
            flashBrokerView[k].exited=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
         }
      }
      // Shared/netting positions with mixed opening ownership or reversals are not attributed.
      for(int i=0;i<HistoryDealsTotal();i++){
         ulong deal=HistoryDealGetTicket(i);long kind=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if(kind!=DEAL_ENTRY_IN && kind!=DEAL_ENTRY_INOUT)continue;
         ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         for(int k=0;k<ArraySize(flashBrokerView);k++)if(flashBrokerView[k].id==id
            && (kind==DEAL_ENTRY_INOUT || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic))flashBrokerView[k].mixed=true;
      }
      // Exact deal prices/timestamps, including partial fills and manual exits of owned positions.
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)continue;
         ulong position=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         bool owned=false;
         for(int k=0;k<ArraySize(flashBrokerView);k++)if(flashBrokerView[k].id==position && !flashBrokerView[k].mixed){owned=true;break;}
         datetime at=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         long type=HistoryDealGetInteger(deal,DEAL_TYPE);
         if(!owned || at<FlashHistoryFloor || (type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL))continue;
         FlashDrawFill(type==DEAL_TYPE_BUY?1:-1,at,HistoryDealGetDouble(deal,DEAL_PRICE),"Deal "+IntegerToString((long)deal));
      }
      flashBrokerVisualDirty=false;
   }
   for(int i=0;i<ArraySize(flashBrokerView);i++)
   {
      if(flashBrokerView[i].volume<=0 || flashBrokerView[i].mixed)continue;
      double entry=flashBrokerView[i].entryValue/flashBrokerView[i].volume;
      bool closed=flashBrokerView[i].exitVolume>=flashBrokerView[i].volume-1e-8;
      if(closed && (!rebuild || flashBrokerView[i].exited<FlashHistoryFloor))continue;
      datetime right=closed?flashBrokerView[i].exited:(datetime)MathMax((double)now,(double)(flashBrokerView[i].entered+3*PeriodSeconds(_Period)));
      double exit=closed?flashBrokerView[i].exitValue/flashBrokerView[i].exitVolume:0;
      double stop=flashBrokerView[i].stop>0?flashBrokerView[i].stop:0;
      // Keep original order SL as risk geometry; an exit fill is not the initial stop.
      string tag="Broker "+IntegerToString((long)flashBrokerView[i].id);
      if(stop>0)FlashTradeBox(tag+" risk",flashBrokerView[i].entered,right,entry,stop,C'55,57,68');
      FlashLine(tag+" entry",entry,C'214,218,224',STYLE_SOLID,flashBrokerView[i].entered,right);
      if(closed && flashBrokerView[i].side*(exit-entry)>0)FlashTradeBox(tag+" profit",flashBrokerView[i].entered,right,entry,exit,C'22,55,120');
      // Per-deal arrows above are authoritative; averages only define the position box.
   }
}

void FlashDrawFill(int side,datetime time,double price,string label)
{
   if(!FlashVisualDataEnabled()) return;
   string id=FlashVisualPrefix()+label+"_"+IntegerToString((long)time);
   ObjectCreate(gtVisualChart,id,side==1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,time,price);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,FlashFieldTip("Fill marker",(side==1 ? "Buy" : "Sell")+" "+label+" @ "+DoubleToString(price,_Digits)+" | "+TimeToString(time,TIME_DATE|TIME_SECONDS)));
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
}
void FlashLine(string key,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID,datetime left=0,datetime right=0,int width=1)
{
   if(!FlashVisualDataEnabled())return;
   string id=FlashVisualPrefix()+key;
   if(left==0)
   {
      left=FlashSessionTime(day);
      if(StringFind(key,"Synthetic")==0) left=virtualStart;
      else if(key=="Entry" || key=="Stop" || key=="Target" || StringFind(key,"Trail")==0 || StringFind(key,"Trigger")==0)
         left=flashTargetReady ? flashTargetCandleServer : ownedEntryTime;
      else if(StringFind(key,"Last ")==0) left=gtLastBracketTime;
   }
   if(right==0) right=FlashSessionTime(day)+FlashSessionCutoff(FlashSessionTime(day),(int)Model)*60;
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
   if(StringFind(key,"Broker ")==0) lineLabel="Broker entry line";
   else if(key=="Trigger high") lineLabel="Trigger high line";
   else if(key=="Trigger low") lineLabel="Trigger low line";
   else if(key=="Trail activation") lineLabel="Trail activation line";
   else if(key=="Trail peak") lineLabel="Trail peak line";
   else if(key=="Trail stop") lineLabel="Trail stop line";
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,FlashFieldTip(lineLabel,StringFormat("%s | %.*f | %s to %s (broker time)",key,_Digits,price,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void FlashBox(string key,datetime left,datetime right,double top,double bottom,color ink)
{
   if(!FlashVisualDataEnabled() || right<=left || top<=bottom)return;
   string id=FlashVisualPrefix()+key;
   if(ObjectFind(gtVisualChart,id)<0)ObjectCreate(gtVisualChart,id,OBJ_RECTANGLE,0,left,top,right,bottom);
   ObjectMove(gtVisualChart,id,0,left,top);ObjectMove(gtVisualChart,id,1,right,bottom);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,ink);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_FILL,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,FlashFieldTip(StringFind(key,"Trigger")>=0 ? "Trigger candle box" : "Candle box",StringFormat("%s | %.2f - %.2f | %s to %s",key,top,bottom,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
// The traded mechanic: the 14:30-14:45 UTC M15 candle is the day's reference. Its high is the breakout
// level, its low the invalidation and initial stop; the trail ratchets from the best completed M1 high.
void FlashTargetVisual()
{
   if(!FlashVisualDataEnabled())return;
   if(!flashTargetReady || flashTargetHigh<=0 || flashTargetLow<=0 || flashTargetCandleServer<=0)return;
   datetime left=flashTargetCandleServer,right=left+15*60;
   datetime now=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   if(now<=right) now=right+60;
   FlashBox("Trigger candle",left,right,flashTargetHigh,flashTargetLow,C'126,186,236');
   FlashLine("Trigger high",flashTargetHigh,CLR_TEXT_POS,STYLE_SOLID,left,now,2);
   FlashLine("Trigger low",flashTargetLow,C'214,104,104',STYLE_SOLID,left,now,2);
   string tip=StringFormat("%s | trigger %s-%s UTC | high %.2f = breakout | low %.2f = invalidation",
      FlashDisplayName,TimeToString(FlashClockUTC(left),TIME_MINUTES),TimeToString(FlashClockUTC(right),TIME_MINUTES),
      flashTargetHigh,flashTargetLow);
   ObjectSetString(gtVisualChart,FlashVisualPrefix()+"Trigger high",OBJPROP_TOOLTIP,FlashFieldTip("Trigger high line",tip));
   ObjectSetString(gtVisualChart,FlashVisualPrefix()+"Trigger low",OBJPROP_TOOLTIP,FlashFieldTip("Trigger low line",tip));
   if(OwnPosition())
   {
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      FlashLine("Trail activation",entry+FlashTrailActivatePoints,C'214,186,112',STYLE_DASH,left,now);
      if(flashPeakM1High>0) FlashLine("Trail peak",flashPeakM1High,C'142,160,186',STYLE_DOT,left,now);
      if(flashTrailStop>0) FlashLine("Trail stop",flashTrailStop,C'214,104,104',STYLE_SOLID,left,now,2);
   }
   else
   {
      ObjectDelete(gtVisualChart,FlashVisualPrefix()+"Trail activation");
      ObjectDelete(gtVisualChart,FlashVisualPrefix()+"Trail peak");
      ObjectDelete(gtVisualChart,FlashVisualPrefix()+"Trail stop");
   }
}
void FlashDraw()
{
   if(!FlashVisualEnabled())return;
   string fault=FlashVisualFault();
   FlashVisualSuspend(fault!="");
   if(fault!="")
   {
      datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
      FlashPanelRows(now,fault);
      ChartRedraw(gtVisualChart);return;
   }
   FlashTargetVisual();
   if(!FlashVisualEnabled()) return;
   string p=FlashVisualPrefix();
   string state="Waiting for the 14:30 UTC trigger candle to complete";
   if(flashTargetReady) state=StringFormat("Trigger %.2f / %.2f | waiting for the first completed M15 close above %.2f",
      flashTargetLow,flashTargetHigh,flashTargetHigh);
   if(flashTargetReady && !OwnPosition() && entries>0) state="Done for this UTC date | one attempt only";
   if(flashTargetReady && OwnPosition())
      state=flashTrailActive ? "Position: M1 high trail active" : "Position: waiting for trail activation";
   if(virtualActive) {FlashLine("Synthetic SL",virtualStop,clrTomato,STYLE_DASH);FlashLine("Synthetic TP",virtualTarget,clrLimeGreen,STYLE_DASH);}
   else {ObjectDelete(gtVisualChart,p+"Synthetic SL");ObjectDelete(gtVisualChart,p+"Synthetic TP");}
   if(OwnPosition())
   {
      state="Broker position protected";
      FlashRememberBracket(PositionGetDouble(POSITION_PRICE_OPEN),PositionGetDouble(POSITION_SL),PositionGetDouble(POSITION_TP));
      FlashLine("Entry",PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT);
      FlashLine("Stop",PositionGetDouble(POSITION_SL),clrTomato);
      FlashLine("Target",PositionGetDouble(POSITION_TP),clrLimeGreen);
   }
   else {ObjectDelete(gtVisualChart,p+"Entry");ObjectDelete(gtVisualChart,p+"Stop");ObjectDelete(gtVisualChart,p+"Target");}
   if(!OwnPosition() && gtLastEntry>0)
   {
      FlashLine("Last entry (reference)",gtLastEntry,clrWhite,STYLE_DOT);
      FlashLine("Last stop (reference)",gtLastStop,clrTomato,STYLE_DASH);
      FlashLine("Last target (reference)",gtLastTarget,clrLimeGreen,STYLE_DASH);
   }
   else
   {
      ObjectDelete(gtVisualChart,p+"Last entry (reference)");ObjectDelete(gtVisualChart,p+"Last stop (reference)");ObjectDelete(gtVisualChart,p+"Last target (reference)");
   }
   if(!dayValid) state="Waiting for the UTC date / clock anchor";
   if(!MQLInfoInteger(MQL_TESTER) && !runtimeHistoryReady) state="Loading history | new entries blocked | protection active";
   if(!EnableTrading) state="New trades disabled | existing trades remain protected";
   datetime clock=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   if(!clockReady) state="Loading clock history | waiting for a verified session anchor";
   if(runtimeRecoveryHold) state="Recovery needs attention | broker SL/TP retained";
   if(runtimeCloseAttention) state="Close unconfirmed | no duplicate request";
   if(runtimeCloseRejected) state="Close rejected | retry paused";
   FlashPaintBrokerTrades(clock);
   FlashPanelRows(clock,state);
   static datetime fittedBar=0;
   static double fittedStop=0,fittedTarget=0,fittedTarget2=0;
   datetime currentBar=iTime(_Symbol,sourceTF,0);
   double fitStop=virtualActive ? virtualStop : gtLastStop,fitTarget=virtualActive ? virtualTarget : gtLastTarget;
   if(currentBar>0 && (currentBar!=fittedBar || fitStop!=fittedStop || fitTarget!=fittedTarget || flashTargetHigh!=fittedTarget2))
   {
      FlashVisualFit();fittedBar=currentBar;fittedStop=fitStop;fittedTarget=fitTarget;fittedTarget2=flashTargetHigh;
   }
   ChartRedraw(gtVisualChart);
}
void FlashRefreshLiveVisuals(datetime now)
{
   // Nothing is projected before the trigger candle exists; the panel says which stage the model is in.
   if(MQLInfoInteger(MQL_TESTER) || !FlashVisualEnabled() || !FlashRuntimeHistoryReady()) return;
   static datetime refreshed=0;
   datetime minute=(datetime)((long)now/60*60);
   if(minute==refreshed) return;
   refreshed=minute;
   FlashTargetVisual();
   FlashVisualFit();
}

#endif
