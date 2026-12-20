#ifndef TOKYOCOIL_VISUAL_GEOMETRY_MQH
#define TOKYOCOIL_VISUAL_GEOMETRY_MQH
// ORB's containing-chart-bar convention, without accumulating -1 seconds.
datetime TcVisualBarEnd(datetime time,int seconds)
{
   if(time<=0 || seconds<=1) return time;
   return (datetime)((long)time/seconds*seconds+seconds-1);
}
datetime TcExecutionRight(datetime fill,datetime now,int seconds,datetime resolved)
{
   if(resolved>0) return resolved;
   seconds=MathMax(seconds,1);
   datetime initial=TcVisualBarEnd(fill,seconds)+3*seconds;
   datetime following=TcVisualBarEnd(now,seconds)+2*seconds;
   return MathMax(initial,following);
}
double TcExecutionLossEdge(int direction,double entry,double stop,double close,bool resolved)
{
   return resolved && direction*(close-entry)<=0?close:stop;
}
bool TcVisibleSession(datetime session,datetime today)
{
   return session>=today-2*86400 && session<=today;
}
// M1 hindsight inference is deliberately separate from native deal fills.
enum TC_REPLAY_STATE { TC_REPLAY_MISSING=-1,TC_REPLAY_NO_SIGNAL=0,TC_REPLAY_WAITING=1,TC_REPLAY_FILLED=2,TC_REPLAY_AMBIGUOUS=3 };
bool TcAllowLiveReplay(int state,datetime activeSince,datetime quote,datetime expiry)
{
   return state==TC_REPLAY_WAITING && quote>activeSince && quote<expiry;
}
// 2 means direction/order cannot be inferred safely from this candle.
int TcHindsightSide(double open,double high,double low,double spread,double buy,double sell,bool arming,double boxHigh,double boxLow)
{
   if(arming && open>boxHigh) return 1;
   if(arming && open<boxLow) return -1;
   if(open+spread>=buy) return 1;
   if(open<=sell) return -1;
   bool up=high+spread>=buy,down=low<=sell;
   if(up && down) return 2;
   return up?1:down?-1:0;
}
// ORB write-through guards: unchanged properties never enter the render queue.
int tcVisualWrites=0,tcVisualCreates=0,tcVisualDeletes=0;
void TcVisualInt(string name,ENUM_OBJECT_PROPERTY_INTEGER prop,long value,int modifier=0)
{
   if(ObjectGetInteger(0,name,prop,modifier)==value) return;
   if(ObjectSetInteger(0,name,prop,modifier,value)) tcVisualWrites++;
}
void TcVisualString(string name,ENUM_OBJECT_PROPERTY_STRING prop,string value)
{
   if(ObjectGetString(0,name,prop)==value) return;
   if(ObjectSetString(0,name,prop,value)) tcVisualWrites++;
}
void TcVisualPoint(string name,int index,datetime time,double price)
{
   if((datetime)ObjectGetInteger(0,name,OBJPROP_TIME,index)==time &&
      MathAbs(ObjectGetDouble(0,name,OBJPROP_PRICE,index)-price)<_Point*.5) return;
   if(ObjectMove(0,name,index,time,price)) tcVisualWrites++;
}
void TcVisualDelete(string name)
{
   if(ObjectFind(0,name)>=0 && ObjectDelete(0,name)) tcVisualDeletes++;
}
#endif

#ifndef TC_VISUAL_GEOMETRY_ONLY
//+------------------------------------------------------------------+
//| Panel theme and display clock (presentation only: never changes a |
//| signal, an order or a risk value)                                  |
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
string tcPanelPrefix="TC_RESEARCH_PANEL.";
bool   tcPanelDirty=true,tcOldObjectEvents=false,tcOldForeground=false,tcPanelStarted=false;
datetime tcPanelSecond=0;
string TcPanelPrefix(){return tcPanelPrefix;}
bool TcVisual(){return ShowPanel && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
void TcPanelDelete(){ObjectsDeleteAll(0,tcPanelPrefix);}
void TcPanelStart()
{
   if(!TcVisual()) return;
   tcOldObjectEvents=(bool)ChartGetInteger(0,CHART_EVENT_OBJECT_CREATE);
   tcOldForeground=(bool)ChartGetInteger(0,CHART_FOREGROUND);
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,true);
   ChartSetInteger(0,CHART_FOREGROUND,false);
   EventSetTimer(1);
   tcPanelStarted=true;
}
void TcPanelStop()
{
   if(!tcPanelStarted) return;
   EventKillTimer(); TcPanelDelete();
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,tcOldObjectEvents);
   ChartSetInteger(0,CHART_FOREGROUND,tcOldForeground);
   tcPanelStarted=false;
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
long TcInkW[128],TcInkH[128];
int  TcInkRight=0,TcInkBottom=0;
int TcInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void TcInkSweep(const string prefix)
{
   TcInkRight=0; TcInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=TcInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){TcInkW[slot]=w;TcInkH[slot]=h;} else {w=TcInkW[slot];h=TcInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>TcInkRight) TcInkRight=(int)(x+w);
      if(y+h>TcInkBottom) TcInkBottom=(int)(y+h);
   }
}
int TcPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=TcInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){TcInkW[slot]=w;TcInkH[slot]=h;} else {w=TcInkW[slot];h=TcInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string TcMono(){return "Consolas";}
double tcPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int TcS(int px){return PanelDpi((int)MathRound(px*tcPanelScale));}
int TcTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int TcPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string TcSeen[];
int tcSeenN=0;
string TcRowName(string key)
{
   string n=TcPanelPrefix()+"Row_"+key;
   if(tcSeenN>=ArraySize(TcSeen)) ArrayResize(TcSeen,tcSeenN+64);
   TcSeen[tcSeenN++]=n;
   return n;
}
void TcLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=TcRowName(key);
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
void TcRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=TcRowName(key);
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
void TcSweepRows()
{
   string pfxRow=TcPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<tcSeenN;s++) if(TcSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime TcSundayOfMonth(int year,int month,int nth)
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
bool TcEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=TcSundayOfMonth(d.year,3,-1)+3600;
   datetime end=TcSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool TcSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=TcSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=TcSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string TcPanelTzName(ENUM_PANEL_TZ tz)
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
bool TcPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=TcEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=TcEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=TcSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string TcNyClock(datetime serverNow)
{
   datetime ny=NewYorkFromServer(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void TcPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=TcPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=TcNyClock(serverNow); tip=TcFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=TcFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !TcPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=TcFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=TcFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int TcBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"UNAVAILABLE")>=0 || StringFind(u,"RECOVERY")>=0 || StringFind(u,"BLOCKED")>=0 ||
      StringFind(u,"REJECT")>=0 || StringFind(u,"WAIT")>=0) return 0;
   if(StringFind(u,"LOCKED")>=0 || StringFind(u,"FORMING")>=0) return 2;
   return 1;
}
string TcBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"RECOVERY")>=0)     return "RECOVERY WAIT";
   if(StringFind(u,"AWAITING")>=0)     return "AWAITING RANGE";
   if(StringFind(u,"RANGE FORMING")>=0)return "RANGE FORMING";
   if(StringFind(u,"RANGE LOCKED")>=0) return "RANGE LOCKED";
   if(StringFind(u,"UNAVAILABLE")>=0)  return "NO RANGE";
   return u;
}
string TcMoney(double v,bool sign)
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

string TcFieldMeaning(string field)
{
   if(field=="Panel clock")            return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="Server")                 return "Broker server clock time used for session timestamps.";
   if(field=="New York")               return "Current New York time used for the 20:00-23:00 range session.";
   if(field=="Range high")             return "High of the 20:00-23:00 New York range box used for breakout entries.";
   if(field=="Range low")              return "Low of the 20:00-23:00 New York range box used for breakout entries.";
   if(field=="Range size")             return "Range box height in price and as a percentage of the range high.";
   if(field=="Buy trades")             return "Number of buy entries recorded today for this strategy.";
   if(field=="Sell trades")            return "Number of sell entries recorded today for this strategy.";
   if(field=="Model")                  return "Current Tokyo Coil session state, from recovery wait through arming and range lock.";
   if(field=="Position")               return "Current position or pending order state together with its protective stop.";
   if(field=="Risk")                   return "Configured risk per trade and the scheduled New York exit time.";
   if(field=="Brake")                  return "Brake status, recent closed trades and their summed R result.";
   if(field=="News guard")             return "News calendar guard status and whether new entries are blocked.";
   if(field=="Tokyo range box")        return "Shaded New York 20:00-23:00 range box between the session high and low.";
   if(field=="Tokyo range high line")  return "Range high level: breakout reference above the 20:00-23:00 New York range.";
   if(field=="Tokyo range low line")   return "Range low level: breakout reference below the 20:00-23:00 New York range.";
   if(field=="Execution entry line")   return "Execution entry level for the simulated or broker-filled trade.";
   if(field=="Execution stop-loss box")return "Shaded risk area between execution entry and original stop.";
   if(field=="Execution take-profit box")return "Shaded profit area between execution entry and profitable exit.";
   return "Tokyo Coil dashboard value. Current value is shown to the right.";
}
string TcFieldTip(string field,string value)
{
   return field + ": " + TcFieldMeaning(field) + "\nCurrent: " + value;
}
string TcTitleTip(bool collapsed)
{
   return "Tokyo Coil dashboard: 20:00-23:00 New York range, arming state and risk controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string TcToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool tcPanelCollapsed=false,tcPanelAutoCollapsed=false,tcPanelRestack=false;
void TcChromeFrame(int x,int y,int w,int h)
{
   TcRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   TcRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   TcRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   TcRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   TcRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void TcChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=TcPanelPrefix()+"Row_PanelToggle";
   TcLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,TcTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,TcToggleTip(shownCollapsed,tcPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(tcSeenN>=ArraySize(TcSeen)) ArrayResize(TcSeen,tcSeenN+64);
   TcSeen[tcSeenN++]=btn;
}
void TcDrawCollapsed(int x,int y,string header,int titleW)
{
   TcChromeFrame(x,y,titleW,HH);
   TcChromeTitle(x,y,titleW,header,true);
   TcInkSweep(TcPanelPrefix());
   int painted=TcPaintedW(TcPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         TcChromeFrame(x,y,titleW,HH);
         TcChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void TcPanelRefresh()
{
   if(tcPanelRestack){tcPanelRestack=false;ObjectsDeleteAll(0,TcPanelPrefix());}
   if(!TcVisual()) return;
   static int lastPW=-1,lastPH=-1;
   int tcPw=PanelPlotW(),tcPh=PanelPlotH();
   if(tcPw!=lastPW || tcPh!=lastPH){lastPW=tcPw;lastPH=tcPh;tcPanelDirty=true;}
   datetime tcNow=ClkNowServer(); if(tcNow<=0) tcNow=TimeCurrent();
   if(tcPanelSecond==tcNow && !tcPanelDirty) return;
   tcPanelSecond=tcNow; tcPanelDirty=false;
   PanelThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="Tokyo Coil"+" | "+_Symbol;
   string mono=TcMono();
   int titleW=TcTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   tcSeenN=0;

   if(tcPanelCollapsed)
   {
      tcPanelAutoCollapsed=false;
      TcDrawCollapsed(PX,PY,header,titleW);
      TcSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   datetime now=ClkNowServer(); if(now<=0) now=TimeCurrent();
   datetime clock=now;
   datetime ny=NewYorkFromServer(now);double high=0,low=0;int count=0;
   MqlDateTime local;TimeToStruct(ny,local);
   datetime day=ny-local.hour*3600-local.min*60-local.sec;
   bool started=local.day_of_week<=4 && ny>=day+20*3600;
   bool forming=started && ny<day+23*3600;
   bool range=false;
   if(started)
   {
      MqlRates bars[];
      count=CopyRates(_Symbol,PERIOD_M5,ServerFromNewYork(day+20*3600),
                      MathMin(now,ServerFromNewYork(day+22*3600+55*60)),bars);
      if(count>0)
      {
         high=bars[0].high;low=bars[0].low;
         for(int i=1;i<count;i++){high=MathMax(high,bars[i].high);low=MathMin(low,bars[i].low);}
         range=true;
      }
   }
   ulong ticket=0;bool position=PositionOf(MagicC1,ticket),pending=false;
   double stop=position?PositionGetDouble(POSITION_SL):0;
   string direction=position?(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?"BUY ":"SELL ")+DoubleToString(PositionGetDouble(POSITION_VOLUME),2):"FLAT";
   for(int i=0;i<OrdersTotal();i++)
      if(OrderGetTicket(i)>0 && OrderGetString(ORDER_SYMBOL)==_Symbol && OrderGetInteger(ORDER_MAGIC)==MagicC1)pending=true;
   int buys=0,sells=0;ulong positions[];
   bool historyReady=HistorySelect(ServerFromNewYork(day),now);
   if(historyReady)
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol || HistoryDealGetInteger(deal,DEAL_MAGIC)!=MagicC1 ||
            HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN)continue;
         ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);bool seen=false;
         for(int j=0;j<ArraySize(positions);j++)if(positions[j]==id){seen=true;break;}
         if(seen)continue;
         int n=ArraySize(positions);ArrayResize(positions,n+1);positions[n]=id;
         long type=HistoryDealGetInteger(deal,DEAL_TYPE);
         if(type==DEAL_TYPE_BUY)buys++;else if(type==DEAL_TYPE_SELL)sells++;
      }
   string state=!tcRecoveryReady?"Recovery: history wait":!started?"Awaiting new range":forming?"Range forming":range?"Range locked":"Range unavailable";
   string risk=RiskMoney>0?TcMoney(AccountInfoDouble(ACCOUNT_BALANCE)*BrakeRF(S1),false):StringFormat("%.2f%%",BrakeRF(S1)*100);
   int brakeCount=MathMin(BrakeN,ArraySize(S1.closedR));double brakeSum=0;
   for(int i=ArraySize(S1.closedR)-brakeCount;i<ArraySize(S1.closedR);i++)brakeSum+=S1.closedR[i];
   cap[rn]="Server"; val[rn]=TimeToString(now,TIME_SECONDS); ink[rn]=CLR_TEXT_MUTED; tf[rn]="Server"; rn++;
   cap[rn]="New York"; val[rn]=TimeToString(ny,TIME_SECONDS); ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York"; rn++;
   cap[rn]="Range high"; val[rn]=range?DoubleToString(high,_Digits):"--"; ink[rn]=CLR_TEXT_POS; tf[rn]="Range high"; rn++;
   cap[rn]="Range low"; val[rn]=range?DoubleToString(low,_Digits):"--"; ink[rn]=CLR_TEXT_NEG; tf[rn]="Range low"; rn++;
   cap[rn]="Range size"; val[rn]=range?StringFormat("%.3f (%.2f%%)",high-low,(high-low)/high*100):"--"; ink[rn]=CLR_TEXT_MUTED; tf[rn]="Range size"; rn++;
   cap[rn]="Buy trades"; val[rn]=historyReady?IntegerToString(buys):"--"; ink[rn]=CLR_TEXT_POS; tf[rn]="Buy trades"; rn++;
   cap[rn]="Sell trades"; val[rn]=historyReady?IntegerToString(sells):"--"; ink[rn]=CLR_TEXT_POS; tf[rn]="Sell trades"; rn++;
   cap[rn]="Model"; val[rn]=state; ink[rn]=(tcRecoveryReady&&range?CLR_TEXT_POS:CLR_TEXT_WARN); tf[rn]="Model"; rn++;
   cap[rn]="Position"; val[rn]=(position?direction:pending?"PENDING":"FLAT")+" | SL "+(stop>0?DoubleToString(stop,_Digits):"--"); ink[rn]=CLR_TEXT_NEG; tf[rn]="Position"; rn++;
   cap[rn]="Risk"; val[rn]=risk+" | exit 12:00 PM"; ink[rn]=CLR_TEXT_INFO; tf[rn]="Risk"; rn++;
   cap[rn]="Brake"; val[rn]=StringFormat("%s | %d/%d: %.2fR",UseBrake?"ON":"OFF",brakeCount,BrakeN,brakeSum); ink[rn]=CLR_TEXT_WARN; tf[rn]="Brake"; rn++;
   cap[rn]="News guard"; val[rn]=NewsGuardStatus(); ink[rn]=(NewsGuardEntryBlocked()?CLR_TEXT_NEG:CLR_TEXT_POS); tf[rn]="News guard"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   TcPanelClock(clock,clockCap,clockVal,clockTip);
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
   int bi=TcBadgeIndex(statusText);
   string badgeText=TcBadgeText(statusText);
   string badgeTip=TcFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=TcS(12),kvGap=TcS(8),bdgPad=TcS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      tcPanelScale=bodyFont/9.0;
      padX=(tier==0)?TcS(12):TcS(8);
      kvGap=(tier==0)?TcS(8):TcS(6);
      bdgPad=(tier==0)?TcS(16):TcS(10);
      stacked=(tier>=3);
      int badgeW=TcTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,TcTextWidthF(clockCap,fs,mono)+kvGap+TcTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+TcS(12)+TcTextWidthF(clockCap,fs,mono)+TcS(6)+TcTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=TcTextWidthF(cap[i],fs,mono),vw=TcTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?TcS(12):TcS(8);
   int kvGapf=(fitTier==0)?TcS(8):TcS(6);
   int bdgPadf=(fitTier==0)?TcS(16):TcS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:TcTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(TcTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(TcTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && TcTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   tcPanelAutoCollapsed=!(fitsW && fitsH);
   if(tcPanelAutoCollapsed)
   {
      TcDrawCollapsed(PX,PY,header,titleW);
      TcSweepRows();
      ChartRedraw(0);
      return;
   }

   TcChromeFrame(PX,PY,panelW,panelH);
   TcChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=TcTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   TcRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   TcLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+TcPanelTextH(fs))/2;
      int clockW=TcTextWidthF(clockShow,fs,mono);
      TcLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      TcLabelAt("clockK",rightX-clockW-TcS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      TcLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      TcLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   TcRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=TcFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         TcLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            TcLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) TcLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            TcLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   TcRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   TcSweepRows();
   ChartRedraw(0);
}

string tcRangePrefix="TC_RESEARCH_RANGE.";
datetime tcRangeSecond=0;
ulong tcRangePollMS=0;
bool TcRangeVisual() { return DrawRangeBoxes && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)); }
datetime TcRangeAnchor(datetime time)
{
   return TcVisualBarEnd(time,PeriodSeconds());
}
void TcRangePoint(string name,int index,datetime time,double price)
{
   TcVisualPoint(name,index,time,price);
}
bool TcRangeFill(datetime session,int direction,datetime &fill);
void TcRangeLine(string name,datetime left,datetime right,double price,string tip,bool filled)
{
   if(ObjectFind(0,name)<0)
   {
      ObjectCreate(0,name,OBJ_TREND,0,left,price,right,price);
      ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false); ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
      ObjectSetInteger(0,name,OBJPROP_BACK,true); ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true); ObjectSetInteger(0,name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,1); tcVisualCreates++;
   }
   TcRangePoint(name,0,left,price); TcRangePoint(name,1,right,price);
   TcVisualInt(name,OBJPROP_COLOR,C'214,218,224');
   TcVisualInt(name,OBJPROP_STYLE,filled?STYLE_SOLID:STYLE_DASH);
   TcVisualInt(name,OBJPROP_BACK,true); // Repair lines from an earlier build.
   TcVisualString(name,OBJPROP_TOOLTIP,tip);
}
bool TcVisualQualifies(datetime session)
{
   double high,low;int count;
   if(!BoxOf(session,high,low,count) || !BoxValid(session,high,low,count))return false;
   double relative=TcHindsightWidth(session,high-low);
   return relative>0 && relative<1;
}
void TcRangeDraw(datetime session)
{
   MqlDateTime day; TimeToStruct(session,day);
   if(day.day_of_week==5 || day.day_of_week==6) return;
   datetime now=NYNow(),startNY=session+20*3600,endNY=session+23*3600;
   if(now<startNY) return;
   if(now>=endNY && !TcVisualQualifies(session))
   {
      string key=tcRangePrefix+TimeToString(session,TIME_DATE);
      TcVisualDelete(key+".box");TcVisualDelete(key+".high");TcVisualDelete(key+".low");return;
   }
   // A forming range uses only bars available now. No future high/low is read.
   datetime lastNY=MathMin(now,endNY-1);
   MqlRates bars[];
   int count=CopyRates(_Symbol,PERIOD_M5,ServerFromNewYork(startNY),ServerFromNewYork(lastNY),bars);
   if(count<=0) return;
   double high=-DBL_MAX,low=DBL_MAX;datetime highTime=bars[0].time,lowTime=bars[0].time;
   for(int i=0;i<count;i++)
   {
      if(bars[i].high>high) {high=bars[i].high;highTime=bars[i].time;}
      if(bars[i].low<low) {low=bars[i].low;lowTime=bars[i].time;}
   }
   datetime left=TcRangeAnchor(ServerFromNewYork(startNY));
   datetime right=TcRangeAnchor(ServerFromNewYork(endNY-1));
   if(right<=left) right=left+MathMax(1,PeriodSeconds());
   string key=TimeToString(session,TIME_DATE),name=tcRangePrefix+key+".box";
   if(ObjectFind(0,name)<0)
   {
      ObjectCreate(0,name,OBJ_RECTANGLE,0,left,high,right,low);
      ObjectSetInteger(0,name,OBJPROP_BACK,true); ObjectSetInteger(0,name,OBJPROP_FILL,true);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      ObjectSetInteger(0,name,OBJPROP_COLOR,C'44,39,57'); tcVisualCreates++;
   }
   TcRangePoint(name,0,left,high); TcRangePoint(name,1,right,low);
   string boxCurrent=StringFormat("%s NY 20:00-23:00 | high %.*f low %.*f | %s",
                           key,_Digits,high,_Digits,low,now<endNY?"developing":"complete");
   string tip=TcFieldTip("Tokyo range box",boxCurrent);
   TcVisualString(name,OBJPROP_TOOLTIP,tip);
   datetime until=MathMin(TcRangeAnchor(ServerFromNewYork(session+86400+12*3600+59)),
                          TcRangeAnchor(TimeCurrent())+2*MathMax(1,PeriodSeconds()));
   if(until<=left) until=left+MathMax(1,PeriodSeconds());
   int period=MathMax(1,PeriodSeconds());
   datetime buyFill=0,sellFill=0;
   bool buyFilled=TcRangeFill(session,1,buyFill),sellFilled=TcRangeFill(session,-1,sellFill);
   bool expired=now>=session+86400+3*3600;
   datetime liveRight=(datetime)((long)TimeCurrent()/period*period)+2*period-1;
   if(!expired || buyFilled)
      TcRangeLine(tcRangePrefix+key+".high",(datetime)((long)highTime/period*period),buyFilled?(datetime)((long)buyFill/60*60+59):liveRight,high,
                  TcFieldTip("Tokyo range high line",StringFormat("%s | high %.*f | %s",key,_Digits,high,buyFilled?"touched":"untouched")),buyFilled);
   else TcVisualDelete(tcRangePrefix+key+".high");
   if(!expired || sellFilled)
      TcRangeLine(tcRangePrefix+key+".low",(datetime)((long)lowTime/period*period),sellFilled?(datetime)((long)sellFill/60*60+59):liveRight,low,
                  TcFieldTip("Tokyo range low line",StringFormat("%s | low %.*f | %s",key,_Digits,low,sellFilled?"touched":"untouched")),sellFilled);
   else TcVisualDelete(tcRangePrefix+key+".low");
}
void TcRangesRefresh(bool force=false)
{
   if(!TcRangeVisual() || (!force && tcRangeSecond==TimeCurrent() && GetTickCount64()-tcRangePollMS<5000)) return;
   tcRangePollMS=GetTickCount64();
   tcRangeSecond=TimeCurrent();
   datetime session=SessionOf(NYNow());
   // Reconcile in place even on scroll/zoom; never rebuild existing objects.
   for(int days=2;days>=0;days--) TcRangeDraw(session-days*86400);
   for(int i=ObjectsTotal(0)-1;i>=0;i--)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcRangePrefix)!=0) continue;
      datetime date=StringToTime(StringSubstr(name,StringLen(tcRangePrefix),10));
      if(!TcVisibleSession(date,session)) TcVisualDelete(name);
   }
}
void TcRangesCheck()
{
   if(!TcRangeVisual()) return;
   int boxes=0,lines=0,failures=0;
   for(int i=0;i<ObjectsTotal(0);i++)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcRangePrefix)!=0) continue;
      long type=ObjectGetInteger(0,name,OBJPROP_TYPE);
      if(type==OBJ_RECTANGLE)
      {
         boxes++;
         if(!ObjectGetInteger(0,name,OBJPROP_FILL) || !ObjectGetInteger(0,name,OBJPROP_BACK)) failures++;
      }
      if(type==OBJ_TREND)
      {
         lines++;
         if(ObjectGetInteger(0,name,OBJPROP_RAY_LEFT) || ObjectGetInteger(0,name,OBJPROP_RAY_RIGHT)) failures++;
      }
      if(ObjectGetInteger(0,name,OBJPROP_TIME,1)<=ObjectGetInteger(0,name,OBJPROP_TIME,0)) failures++;
      if(ObjectGetInteger(0,name,OBJPROP_SELECTABLE)) failures++;
   }
   PrintFormat("TC_RANGE_RESULT boxes=%d lines=%d failures=%d",boxes,lines,failures);
}
void TcRangesFocus()
{
   if(!TcRangeVisual() || !MQLInfoInteger(MQL_TESTER)) return;
   datetime latest=0;
   for(int i=0;i<ObjectsTotal(0);i++)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcRangePrefix)==0 && ObjectGetInteger(0,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         latest=(datetime)MathMax(latest,ObjectGetInteger(0,name,OBJPROP_TIME,1));
   }
   if(latest<=0) return;
   ChartRedraw(0);
}

// Owned deal history is the source for both historical and live execution visuals.
string tcExecPrefix="TC_EXEC.";
struct TcExecution
{
   ulong id;
   datetime fill,exit,session,reference;
   double entry,stop,close,actualClose,armingSpread;
   int direction;
   bool scheduled,referenceReady,synthetic,preciseTouch;
};
TcExecution tcExecutions[];
bool TcRangeFill(datetime session,int direction,datetime &fill)
{
   fill=0;
   for(int i=0;i<ArraySize(tcExecutions);i++)
      if(tcExecutions[i].session==session && tcExecutions[i].direction==direction &&
         (fill==0 || tcExecutions[i].fill<fill)) fill=tcExecutions[i].fill;
   return fill>0;
}
bool tcExecutionDirty=true;
datetime tcExecutionSession=0,tcExecutionSecond=0;
datetime tcSyntheticMinute=0;
ulong tcSyntheticRetryAt=0;
bool tcSyntheticPending=false;
bool TcExecutionVisual() { return ShowExecutionObjects && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)); }
void TcExecutionHistory(datetime session)
{
   if(!HistorySelect(ServerFromNewYork(session-2*86400+17*3600),TimeCurrent())) return;
   ulong ids[];
   for(int i=0;i<HistoryDealsTotal();i++)
   {
      ulong deal=HistoryDealGetTicket(i);
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol || HistoryDealGetInteger(deal,DEAL_MAGIC)!=MagicC1 ||
         HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
      ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);bool exists=false;
      for(int k=0;k<ArraySize(ids);k++) if(ids[k]==id) {exists=true;break;}
      if(!exists) {int n=ArraySize(ids);ArrayResize(ids,n+1);ids[n]=id;}
   }
   ArrayResize(tcExecutions,0);
   for(int i=0;i<ArraySize(ids);i++)
   {
      TcExecution v;ZeroMemory(v);v.id=ids[i];
      if(!TcHistoryRisk(v.id,v.entry,v.stop,v.direction,v.close,v.exit))
      { PrintFormat("TC_VISUAL_HISTORY_SKIP position=%I64u: initial risk unavailable",v.id);continue; }
      v.actualClose=v.close;
      bool stopped=false,expertExit=false;
      for(int k=0;k<HistoryDealsTotal();k++)
      {
         ulong deal=HistoryDealGetTicket(k);
         if(HistoryDealGetInteger(deal,DEAL_ENTRY)==DEAL_ENTRY_IN)
         {
            datetime t=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
            if(v.fill==0 || t<v.fill) v.fill=t;
         }
         if(HistoryDealGetInteger(deal,DEAL_REASON)==DEAL_REASON_SL) stopped=true;
         if(HistoryDealGetInteger(deal,DEAL_ENTRY)==DEAL_ENTRY_OUT || HistoryDealGetInteger(deal,DEAL_ENTRY)==DEAL_ENTRY_OUT_BY)
            expertExit=HistoryDealGetInteger(deal,DEAL_REASON)==DEAL_REASON_EXPERT;
      }
      v.session=SessionOf(NewYorkFromServer(v.fill));
      if(!TcVisibleSession(v.session,session)) continue;
      v.reference=ServerFromNewYork(v.session+86400+12*3600);
      v.scheduled=expertExit && !stopped && v.exit>=v.reference && v.exit<v.reference+60;
      int n=ArraySize(tcExecutions);ArrayResize(tcExecutions,n+1);tcExecutions[n]=v;
   }
   tcExecutionDirty=false;tcExecutionSession=session;
   tcSyntheticMinute=0;
}
void TcExecutionBox(string name,datetime left,datetime right,double entry,double edge,color ink,string tip)
{
   if(MathAbs(edge-entry)<_Point*.5) {TcVisualDelete(name);return;}
   if(ObjectFind(0,name)<0)
   {
      if(!ObjectCreate(0,name,OBJ_RECTANGLE,0,left,entry,right,edge)) return;
      tcVisualCreates++;
      TcVisualInt(name,OBJPROP_COLOR,ink);TcVisualInt(name,OBJPROP_WIDTH,1);
      TcVisualInt(name,OBJPROP_FILL,false);TcVisualInt(name,OBJPROP_BACK,true);
      TcVisualInt(name,OBJPROP_SELECTABLE,false);TcVisualInt(name,OBJPROP_HIDDEN,true);
      TcVisualInt(name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   }
   TcVisualPoint(name,0,left,entry);TcVisualPoint(name,1,right,edge);
   TcVisualString(name,OBJPROP_TOOLTIP,tip);
}
void TcExecutionDraw(TcExecution &v)
{
   datetime resolution=v.exit>0?TcVisualBarEnd(v.exit,60):0;
   double endpoint=v.close;
   if(v.scheduled)
   {
      resolution=v.reference+59;
      // The 12:00 candle's close is available only at 12:01. Never read its future close.
      if(!v.referenceReady && TimeCurrent()>=v.reference+60)
      {
         MqlRates bar[];
         if(CopyRates(_Symbol,PERIOD_M1,v.reference,v.reference,bar)==1 && bar[0].time==v.reference)
         {v.close=bar[0].close;v.referenceReady=true;}
      }
      endpoint=v.close;
   }
   int seconds=PeriodSeconds();
   datetime right=TcExecutionRight(v.fill,TimeCurrent(),seconds,resolution);
   datetime left=v.fill; // First touch/fill timestamp, never range lock or chart-bar end.
   if(right<=left) return;
   string key=tcExecPrefix+TimeToString(v.session,TIME_DATE)+"."+(v.synthetic?"synthetic":StringFormat("%I64u",v.id));
   string tip=StringFormat("%s | fill %s @ %.*f | original SL %.*f",v.direction>0?"LONG":"SHORT",
      TimeToString(v.fill,TIME_DATE|TIME_SECONDS),_Digits,v.entry,_Digits,v.stop);
   if(v.synthetic) tip="SYNTHETIC M1 ESTIMATE (not broker-filled) | "+tip;
   if(v.synthetic) tip+=v.preciseTouch?" | ordered-quote first touch":" | first-touch candle (intrabar time unknown)";
   if(v.exit>0) tip+=v.scheduled?(v.referenceReady?" | 12:00 M1 close reference":" | awaiting 12:00 M1 close") : " | actual exit candle";
   if(v.exit>0) tip+=StringFormat(" | execution %.*f | visual %.*f",_Digits,v.actualClose,_Digits,endpoint);
   string line=key+".entry";
   if(ObjectFind(0,line)<0)
   {
      if(ObjectCreate(0,line,OBJ_TREND,0,left,v.entry,right,v.entry))
      {
         tcVisualCreates++;
         TcVisualInt(line,OBJPROP_COLOR,C'214,218,224');TcVisualInt(line,OBJPROP_WIDTH,1);
         TcVisualInt(line,OBJPROP_RAY_LEFT,false);TcVisualInt(line,OBJPROP_RAY_RIGHT,false);
         TcVisualInt(line,OBJPROP_BACK,true);TcVisualInt(line,OBJPROP_SELECTABLE,false);
         TcVisualInt(line,OBJPROP_HIDDEN,true);TcVisualInt(line,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      }
   }
   TcVisualPoint(line,0,left,v.entry);TcVisualPoint(line,1,right,v.entry);
   TcVisualInt(line,OBJPROP_STYLE,v.synthetic?STYLE_DASH:STYLE_SOLID);
   TcVisualString(line,OBJPROP_TOOLTIP,TcFieldTip("Execution entry line",tip));
   bool resolved=v.exit>0 && (!v.scheduled || v.referenceReady);
   TcExecutionBox(key+".sl",left,right,v.entry,
      TcExecutionLossEdge(v.direction,v.entry,v.stop,endpoint,resolved),C'55,57,68',TcFieldTip("Execution stop-loss box",tip));
   if(resolved && v.direction*(endpoint-v.entry)>0)
      TcExecutionBox(key+".tp",left,right,v.entry,endpoint,C'22,55,120',TcFieldTip("Execution take-profit box",tip));
   else TcVisualDelete(key+".tp");
}
double TcHindsightWidth(datetime session,double width)
{
   int shift=iBarShift(_Symbol,PERIOD_D1,ServerFromNewYork(session+23*3600),false);
   if(shift<0) return -1;
   datetime daily[];int n=CopyTime(_Symbol,PERIOD_D1,shift+1,20,daily);
   double widths[];
   for(int i=0;i<n;i++)
   {
      datetime previous=SessionOf(NewYorkFromServer(daily[i]));double high,low;int count;
      if(BoxOf(previous,high,low,count) && BoxValid(previous,high,low,count))
      {int k=ArraySize(widths);ArrayResize(widths,k+1);widths[k]=high-low;}
   }
   int count=ArraySize(widths);if(count<10) return -1;
   ArraySort(widths);double median=count%2!=0?widths[count/2]:(widths[count/2-1]+widths[count/2])*.5;
   return median>0?width/median:-1;
}
void TcRefineHindsightTouch(TcExecution &v,datetime minute,double buy,double sell,bool arming,double boxHigh,double boxLow,datetime now)
{
   MqlTick quotes[];
   ulong first=(ulong)minute*1000,last=(ulong)MathMin(minute+59,now)*1000+999;
   int count=CopyTicksRange(_Symbol,quotes,COPY_TICKS_ALL,first,last);
   // An incomplete beginning cannot establish the first touch in this candle.
   if(count<=0 || quotes[0].time>minute+2) return;
   for(int i=0;i<count;i++)
   {
      MqlTick q=quotes[i];if(q.bid<=0 || q.ask<=0) return;
      int side=0;
      if(arming && i==0 && q.bid>boxHigh) side=1;
      else if(arming && i==0 && q.bid<boxLow) side=-1;
      else if(q.ask>=buy) side=1;
      else if(q.bid<=sell) side=-1;
      if(side==0) continue;
      if(side!=v.direction) return; // M1/spread approximation disagrees; do not assert exact touch.
      v.fill=q.time;v.preciseTouch=true;return;
   }
}
// Bounded M1 replay: a visual estimate, never a performance or exact-tick parity claim.
int TcReplaySession(datetime session,datetime now,TcExecution &v)
{
   ZeroMemory(v);v.synthetic=true;v.session=session;
   datetime lock=ServerFromNewYork(session+23*3600),expiry=ServerFromNewYork(session+86400+3*3600);
   datetime scheduled=ServerFromNewYork(session+86400+12*3600);
   if(now<lock) return TC_REPLAY_NO_SIGNAL;
   MqlDateTime date;TimeToStruct(session,date);
   if(date.day_of_week==5 || date.day_of_week==6) return TC_REPLAY_NO_SIGNAL;
   double high,low;int count;
   if(!BoxOf(session,high,low,count)) return TC_REPLAY_MISSING;
   if(!BoxValid(session,high,low,count)) return TC_REPLAY_NO_SIGNAL;
   double relative=TcHindsightWidth(session,high-low);
   if(relative<0) return TC_REPLAY_MISSING;
   if(relative>=1) return TC_REPLAY_NO_SIGNAL;
   MqlRates bars[];count=CopyRates(_Symbol,PERIOD_M1,lock,MathMin(now,scheduled),bars);
   if(count<=0 || bars[0].time!=lock) return TC_REPLAY_MISSING;
   v.armingSpread=bars[0].spread*_Point;
   double buy=NormalizeDouble(high+v.armingSpread+_Point,_Digits),sell=NormalizeDouble(low-_Point,_Digits);
   // News flattening is a live guard only (no calendar in the tester), so the replay models the
   // session deadline and the stop alone.
   for(int i=0;i<count;i++)
   {
      MqlRates b=bars[i];double spread=b.spread*_Point;
      if(i>0 && b.time-bars[i-1].time>60) return TC_REPLAY_MISSING;
      bool justFilled=false,atOpen=false;
      if(v.fill==0)
      {
         if(b.time>=expiry) return TC_REPLAY_NO_SIGNAL;
         int side=TcHindsightSide(b.open,b.high,b.low,spread,buy,sell,i==0,high,low);
         if(side==2) return TC_REPLAY_AMBIGUOUS;
         if(side==0) continue;
         v.direction=side;v.fill=b.time;v.stop=side>0?low:high;
         atOpen=side>0?b.open+spread>=buy:b.open<=sell;
         if(i==0 && (b.open>high || b.open<low)) atOpen=true;
         v.entry=side>0?(atOpen?b.open+spread:buy):(atOpen?b.open:sell);justFilled=true;
         TcRefineHindsightTouch(v,b.time,buy,sell,i==0,high,low,now);
      }
      datetime flatten=scheduled;
      if(b.time>=flatten)
      {
         v.exit=b.time;v.close=v.direction>0?b.open:b.open+spread;v.actualClose=v.close;
         v.scheduled=flatten==scheduled;v.reference=scheduled;return TC_REPLAY_FILLED;
      }
      bool stopped=v.direction>0?b.low<=v.stop:b.high+spread>=v.stop;
      if(stopped)
      {
         if(justFilled && !atOpen) return TC_REPLAY_AMBIGUOUS;
         v.exit=b.time+59;v.close=v.direction>0?MathMin(v.stop,b.open):MathMax(v.stop,b.open+spread);
         v.actualClose=v.close;return TC_REPLAY_FILLED;
      }
   }
   return v.fill>0?TC_REPLAY_FILLED:TC_REPLAY_WAITING;
}
void TcSyntheticRefresh(datetime session)
{
   datetime minute=TimeCurrent()/60*60;
   if(tcSyntheticMinute==minute && (!tcSyntheticPending || GetTickCount64()<tcSyntheticRetryAt)) return;
   tcSyntheticMinute=minute;
   tcSyntheticPending=false;tcSyntheticRetryAt=GetTickCount64()+3000;
   for(int i=ArraySize(tcExecutions)-1;i>=0;i--)
      if(tcExecutions[i].synthetic)
      {for(int j=i;j<ArraySize(tcExecutions)-1;j++) tcExecutions[j]=tcExecutions[j+1];ArrayResize(tcExecutions,ArraySize(tcExecutions)-1);}
   if(!ShowSyntheticFills) return;
   for(int day=2;day>=0;day--)
   {
      datetime date=session-day*86400;bool brokerFilled=false;
      for(int i=0;i<ArraySize(tcExecutions);i++) if(tcExecutions[i].session==date && !tcExecutions[i].synthetic) brokerFilled=true;
      if(brokerFilled) continue;
      TcExecution v;
      int state=TcReplaySession(date,TimeCurrent(),v);
      if(state==TC_REPLAY_MISSING) tcSyntheticPending=true;
      if(state==TC_REPLAY_FILLED)
      {int n=ArraySize(tcExecutions);ArrayResize(tcExecutions,n+1);tcExecutions[n]=v;}
   }
}
void TcExecutionsRefresh(bool force=false)
{
   if(!TcExecutionVisual() || (!force && !tcExecutionDirty && tcExecutionSecond==TimeCurrent())) return;
   tcExecutionSecond=TimeCurrent();datetime session=SessionOf(NYNow());
   if(tcExecutionDirty || session!=tcExecutionSession) TcExecutionHistory(session);
   TcSyntheticRefresh(session);
   bool eligible[];ArrayResize(eligible,ArraySize(tcExecutions));
   for(int i=0;i<ArraySize(tcExecutions);i++)
   {eligible[i]=TcVisualQualifies(tcExecutions[i].session);if(eligible[i])TcExecutionDraw(tcExecutions[i]);}
   for(int i=ObjectsTotal(0)-1;i>=0;i--)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcExecPrefix)!=0) continue;
      datetime date=StringToTime(StringSubstr(name,StringLen(tcExecPrefix),10));
      bool represented=false;
      for(int k=0;k<ArraySize(tcExecutions);k++)
      {
         if(!eligible[k])continue;
         string key=tcExecPrefix+TimeToString(tcExecutions[k].session,TIME_DATE)+"."+
            (tcExecutions[k].synthetic?"synthetic":StringFormat("%I64u",tcExecutions[k].id))+".";
         if(StringFind(name,key)==0) {represented=true;break;}
      }
      if(!TcVisibleSession(date,session) || !represented) TcVisualDelete(name);
   }
}

#endif
