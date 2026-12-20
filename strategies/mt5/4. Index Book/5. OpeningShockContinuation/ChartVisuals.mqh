#ifndef OS_STRATEGY_VISUALS
#define OS_STRATEGY_VISUALS
long osVisualChart=0;
int osPane=INVALID_HANDLE;
string osPaneName="";
double osLastEntry=0,osLastStop=0,osLastTarget=0;
datetime osLastBracketTime=0;
void OSRememberBracket(double entry,double stop,double target){osLastEntry=entry;osLastStop=stop;osLastTarget=target;osLastBracketTime=ownedEntryTime>0 ? ownedEntryTime : TimeCurrent();}
void OSVisualFit(datetime reference=0)
{
   // Framing is the trader's: zoom, scroll and price scale are left exactly where they were set.
   // Only our own objects are repainted.
   ChartRedraw(osVisualChart);
}
string OSVisualPrefix(){return "OS_"+IntegerToString((long)Magic)+"_";}
datetime OSVisualDay(datetime now){return OSDay(now);}
bool OSVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
bool osVisualSuspended=false;
string OSVisualFault()
{
   bool tester=MQLInfoInteger(MQL_TESTER);
   if(!tester && !TerminalInfoInteger(TERMINAL_CONNECTED))return "Disconnected | waiting for server";
   if(!tester && !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))return "Terminal trading disabled";
   if(!tester && !MQLInfoInteger(MQL_TRADE_ALLOWED))return "EA trading permission disabled";
   if(!tester && !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))return "Server account trading disabled";
   if(!tester && !OSRuntimeAccountContextValid())return "Account context changed | trading blocked";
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
bool OSVisualDataEnabled(){return OSVisualEnabled() && OSVisualFault()=="";}
void OSVisualSuspend(bool blocked)
{
   if(blocked==osVisualSuspended)return;
   osVisualSuspended=blocked;
   // Preserve chart history for restoration; touch only this EA's own namespace.
   string prefix=OSVisualPrefix(),panel=OSPanelPrefix();
   for(int index=ObjectsTotal(osVisualChart,-1,-1)-1;index>=0;index--)
   {
      string name=ObjectName(osVisualChart,index,-1,-1);
      if(StringFind(name,prefix)!=0 || StringFind(name,panel)==0)continue;
      ObjectSetInteger(osVisualChart,name,OBJPROP_TIMEFRAMES,blocked ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS);
   }
   if(osPaneName!="")
   {
      if(blocked)
      {
         for(int window=(int)ChartGetInteger(osVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
            ChartIndicatorDelete(osVisualChart,window,osPaneName);
      }
      else if(osPane!=INVALID_HANDLE)
         ChartIndicatorAdd(osVisualChart,(int)ChartGetInteger(osVisualChart,CHART_WINDOWS_TOTAL),osPane);
   }
   ChartRedraw(osVisualChart);
}
void OSInitVisual()
{
   if(!OSVisualEnabled()) return;
   string oldRows[]={"Title","Clock","Metrics","State"};
   for(int i=0;i<ArraySize(oldRows);i++)ObjectDelete(osVisualChart,OSVisualPrefix()+oldRows[i]);
   ChartSetInteger(osVisualChart,CHART_EVENT_OBJECT_CREATE,true);

   // Rebuild the curve at the new view's resolution; retain the other owned levels.
   ObjectsDeleteAll(osVisualChart,OSVisualPrefix()+"VWAP_");
   // Remove only objects owned by this EA under its former object namespace.
   ObjectsDeleteAll(osVisualChart,"GT_"+IntegerToString((long)Magic)+"_");
   // Repair retained owned drawings from builds that used the foreground layer.
   for(int i=ObjectsTotal(osVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(osVisualChart,i,-1,-1);
      if(StringFind(name,OSVisualPrefix())==0 && StringFind(name,OSPanelPrefix())!=0)
      {
         ObjectSetInteger(osVisualChart,name,OBJPROP_BACK,true);
         if(ObjectGetInteger(osVisualChart,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         {ObjectSetInteger(osVisualChart,name,OBJPROP_FILL,false);ObjectSetInteger(osVisualChart,name,OBJPROP_WIDTH,1);}
      }
   }
   }

//+------------------------------------------------------------------+
//| Panel v2: theme, display clock, measurement and chrome           |
//| Presentation only: never changes a signal, an order or a risk.    |
//+------------------------------------------------------------------+
string OSPanelPrefix(){return OSVisualPrefix()+"PANEL_";}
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
long OSInkW[128],OSInkH[128];
int  OSInkRight=0,OSInkBottom=0;
int OSInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void OSInkSweep(const string prefix)
{
   OSInkRight=0; OSInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=OSInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){OSInkW[slot]=w;OSInkH[slot]=h;} else {w=OSInkW[slot];h=OSInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>OSInkRight) OSInkRight=(int)(x+w);
      if(y+h>OSInkBottom) OSInkBottom=(int)(y+h);
   }
}
int OSPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=OSInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){OSInkW[slot]=w;OSInkH[slot]=h;} else {w=OSInkW[slot];h=OSInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string OSMono(){return "Consolas";}
double osPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int OSS(int px){return PanelDpi((int)MathRound(px*osPanelScale));}
int OSTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int OSPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string OSSeen[];
int osSeenN=0;
string OSRowName(string key)
{
   string n=OSPanelPrefix()+"Row_"+key;
   if(osSeenN>=ArraySize(OSSeen)) ArrayResize(OSSeen,osSeenN+64);
   OSSeen[osSeenN++]=n;
   return n;
}
void OSLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=OSRowName(key);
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
void OSRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=OSRowName(key);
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
void OSSweepRows()
{
   string pfxRow=OSPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<osSeenN;s++) if(OSSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime OSSundayOfMonth(int year,int month,int nth)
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
bool OSEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=OSSundayOfMonth(d.year,3,-1)+3600;
   datetime end=OSSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool OSSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=OSSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=OSSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string OSPanelTzName(ENUM_PANEL_TZ tz)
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
bool OSPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=OSEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=OSEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=OSSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string OSNyClock(datetime serverNow)
{
   datetime ny=OSNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void OSPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=OSPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=OSNyClock(serverNow); tip=OSFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=OSFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !OSPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=OSFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=OSFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int OSBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0 || StringFind(u,"REJECT")>=0 || StringFind(u,"UNCONFIRMED")>=0 ||
      StringFind(u,"RECOVERY")>=0 || StringFind(u,"BLOCKED")>=0 || StringFind(u,"ERROR")>=0 ||
      StringFind(u,"DISABLED")>=0 || StringFind(u,"UNAVAILABLE")>=0) return 0;
   if(StringFind(u,"PROTECTED")>=0) return 2;
   return 1;
}
string OSBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0)               return "DISCONNECTED";
   if(StringFind(u,"REJECT")>=0)                     return "CLOSE REJECTED";
   if(StringFind(u,"UNCONFIRMED")>=0)                return "CLOSE UNCONFIRMED";
   if(StringFind(u,"RECOVERY")>=0)                   return "RECOVERY HOLD";
   if(StringFind(u,"BLOCKED")>=0 || StringFind(u,"ERROR")>=0) return "TRADING BLOCKED";
   if(StringFind(u,"DISABLED")>=0)                   return "DISABLED";
   if(StringFind(u,"UNAVAILABLE")>=0)                return "DATA UNAVAILABLE";
   if(StringFind(u,"PROTECTED")>=0)                  return "PROTECTED";
   if(StringFind(u,"NEUTRAL OPENING")>=0)            return "NO TRADE";
   if(StringFind(u,"DONE FOR")>=0)                   return "DONE FOR TODAY";
   if(StringFind(u,"WAITING")>=0 || StringFind(u,"LOADING")>=0 ||
      StringFind(u,"FORMING")>=0)                    return "WAITING";
   return u;
}
string OSMoney(double v,bool sign)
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

string OSFieldMeaning(string field)
{
   if(field=="Panel clock")       return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="New York")                      return "Current New York time used to anchor the opening shock session.";
   if(field=="Central")                       return "Current Central time aligned with the session and VWAP.";
   if(field=="Noise band")                    return "Average ATR-based session noise band; the strategy trades outside it.";
   if(field=="Session open")                  return "Session opening price anchored at the start of the trading day.";
   if(field=="VWAP")                          return "Running midnight Central VWAP for the current session.";
   if(field=="Trades")                        return "Number of entries taken today versus the daily entry cap.";
   if(field=="Position")                      return "Whether this EA currently owns an open position.";
   if(field=="Cost/lot")                      return "Commission per lot plus configured slippage allowance used for cost-aware exits.";
   if(field=="Bracket")                       return "Configured bracket widths for the protective stop and profit target.";
   if(field=="Sizing")                        return "Current volume sizing rule and resulting lot size for this symbol.";
   if(field=="Status")                        return "Current trading state or the latest entry-blocking reason.";
   if(field=="Fill marker")                   return "Broker deal arrow showing fill side, time and price.";
   if(field=="Broker risk box")               return "Shaded initial risk area between broker entry and original stop.";
   if(field=="Broker profit box")             return "Shaded realized profit area between broker entry and profitable exit.";
   if(field=="Broker entry line")             return "Broker execution entry price for the owned position.";
   if(field=="History line")                  return "Source-bar session history level used for prior-session context.";
   if(field=="Session Opening Price (SOP)")   return "Session opening price used as the reference for noise barriers and bias levels.";
   if(field=="Noise Up Barrier (NUB)")        return "Session open plus the average ATR noise band; buy setups require trading above it.";
   if(field=="RTH reference range (points)")  return "RTH reference range height in points used for the shock or fade model.";
   if(field=="Opening range high")            return "High of the opening range used as a breakout reference.";
   if(field=="Opening range low")             return "Low of the opening range used as a breakout reference.";
   if(field=="Overnight high")                return "High of the overnight session used for bias thirds.";
   if(field=="Overnight low")                 return "Low of the overnight session used for bias thirds.";
   if(field=="Bias upper third")              return "Upper third of the overnight range; bullish bias zone boundary.";
   if(field=="Bias lower third")              return "Lower third of the overnight range; bearish bias zone boundary.";
   if(field=="Synthetic entry")               return "Simulated entry level for a chart-only trade not filled by the broker.";
   if(field=="Synthetic SL")                  return "Simulated stop-loss level for a chart-only trade.";
   if(field=="Synthetic TP")                  return "Simulated take-profit level for a chart-only trade.";
   if(field=="Entry")                         return "Live position entry price.";
   if(field=="Stop")                          return "Live position protective stop-loss price.";
   if(field=="Target")                        return "Live position take-profit price.";
   if(field=="Last entry (reference)")        return "Reference entry price of the most recent resolved bracket.";
   if(field=="Last stop (reference)")         return "Reference stop price of the most recent resolved bracket.";
   if(field=="Last target (reference)")       return "Reference target price of the most recent resolved bracket.";
   return "Opening Shock dashboard value. Current value is shown to the right.";
}
string OSFieldTip(string field,string value)
{
   return field + ": " + OSFieldMeaning(field) + "\nCurrent: " + value;
}
string OSTitleTip(bool collapsed)
{
   return "Opening Shock dashboard: opening shock range, noise band, VWAP and trade controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string OSToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool osPanelCollapsed=false,osPanelAutoCollapsed=false,osPanelRestack=false;
void OSChromeFrame(int x,int y,int w,int h)
{
   OSRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   OSRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   OSRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   OSRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   OSRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void OSChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=OSPanelPrefix()+"Row_PanelToggle";
   OSLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,OSTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,OSToggleTip(shownCollapsed,osPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(osSeenN>=ArraySize(OSSeen)) ArrayResize(OSSeen,osSeenN+64);
   OSSeen[osSeenN++]=btn;
}
void OSDrawCollapsed(int x,int y,string header,int titleW)
{
   OSChromeFrame(x,y,titleW,HH);
   OSChromeTitle(x,y,titleW,header,true);
   OSInkSweep(OSPanelPrefix());
   int painted=OSPaintedW(OSPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         OSChromeFrame(x,y,titleW,HH);
         OSChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void OSPanelRows(datetime clock,string state,double adx,double nub)
{
   if(osPanelRestack){osPanelRestack=false;ObjectsDeleteAll(0,OSPanelPrefix());}
   if(!OSVisualEnabled()) return;
   PanelThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header=OSDisplayName+" | "+_Symbol;
   string mono=OSMono();
   int titleW=OSTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   osSeenN=0;

   if(osPanelCollapsed)
   {
      osPanelAutoCollapsed=false;
      OSDrawCollapsed(PX,PY,header,titleW);
      OSSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   cap[rn]="New York"; val[rn]=clockReady?TimeToString(OSNewYork(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York"; rn++;
   cap[rn]="Central"; val[rn]=clockReady?TimeToString(OSCentral(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="Central"; rn++;
   cap[rn]="Noise band"; val[rn]=nub>0?DoubleToString(nub,3):"--"; ink[rn]=CLR_TEXT_POS; tf[rn]="Noise band"; rn++;
   cap[rn]="Session open"; val[rn]=midnight>0?DoubleToString(midnight,2):"--"; ink[rn]=CLR_TEXT_NEG; tf[rn]="Session open"; rn++;
   cap[rn]="VWAP"; val[rn]=vwap>0?DoubleToString(vwap,2):"--"; ink[rn]=CLR_TEXT_MUTED; tf[rn]="VWAP"; rn++;
   cap[rn]="Trades"; val[rn]=IntegerToString(entries)+"/3"; ink[rn]=CLR_TEXT_POS; tf[rn]="Trades"; rn++;
   cap[rn]="Position"; val[rn]=OwnPosition()?"Long":"Flat"; ink[rn]=CLR_TEXT_POS; tf[rn]="Position"; rn++;
   cap[rn]="Cost/lot"; val[rn]=OSMoney(OSCommissionEstimate(),false)+" | slip "+IntegerToString(SlippagePoints)+"p"; ink[rn]=CLR_TEXT_CELL; tf[rn]="Cost/lot"; rn++;
   cap[rn]="Bracket"; val[rn]="SL 60 / TP 40"; ink[rn]=CLR_TEXT_TITLE; tf[rn]="Bracket"; rn++;
   cap[rn]="Sizing"; val[rn]=OSSizingLabel(); ink[rn]=CLR_TEXT_TITLE; tf[rn]="Sizing"; rn++;
   cap[rn]="Status"; val[rn]=state; ink[rn]=CLR_TEXT_BODY; tf[rn]="Status"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   OSPanelClock(clock,clockCap,clockVal,clockTip);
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
   int bi=OSBadgeIndex(statusText);
   string badgeText=OSBadgeText(statusText);
   string badgeTip=OSFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=OSS(12),kvGap=OSS(8),bdgPad=OSS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      osPanelScale=bodyFont/9.0;
      padX=(tier==0)?OSS(12):OSS(8);
      kvGap=(tier==0)?OSS(8):OSS(6);
      bdgPad=(tier==0)?OSS(16):OSS(10);
      stacked=(tier>=3);
      int badgeW=OSTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,OSTextWidthF(clockCap,fs,mono)+kvGap+OSTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+OSS(12)+OSTextWidthF(clockCap,fs,mono)+OSS(6)+OSTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=OSTextWidthF(cap[i],fs,mono),vw=OSTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?OSS(12):OSS(8);
   int kvGapf=(fitTier==0)?OSS(8):OSS(6);
   int bdgPadf=(fitTier==0)?OSS(16):OSS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:OSTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(OSTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(OSTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && OSTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   osPanelAutoCollapsed=!(fitsW && fitsH);
   if(osPanelAutoCollapsed)
   {
      OSDrawCollapsed(PX,PY,header,titleW);
      OSSweepRows();
      ChartRedraw(0);
      return;
   }

   OSChromeFrame(PX,PY,panelW,panelH);
   OSChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=OSTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   OSRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   OSLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+OSPanelTextH(fs))/2;
      int clockW=OSTextWidthF(clockShow,fs,mono);
      OSLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      OSLabelAt("clockK",rightX-clockW-OSS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      OSLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      OSLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   OSRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=OSFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         OSLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            OSLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) OSLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            OSLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   OSRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   OSSweepRows();
   ChartRedraw(0);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!OSVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,OSVisualPrefix())!=0)
   {osPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {OSDraw();ChartRedraw(osVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==OSPanelPrefix()+"Row_PanelToggle")
   {
      ObjectSetInteger(osVisualChart,sparam,OBJPROP_STATE,false);
      if(osPanelCollapsed){osPanelCollapsed=false;osPanelAutoCollapsed=false;}
      else if(osPanelAutoCollapsed)return;
      else osPanelCollapsed=true;
      OSDraw();ChartRedraw(osVisualChart);
   }
}


datetime OSHistoryFloor=0,OSHistoryRendered=0;
bool vbBrokerVisualDirty=true;
bool vbBrokerVisualInitialized=false;
datetime vbVirtualExitTime=0;
struct OSBrokerView
{
   ulong id;int side;datetime entered,exited;double entryValue,volume,exitValue,exitVolume,stop;bool mixed;
};
OSBrokerView vbBrokerView[];
void OSTradeBox(string key,datetime left,datetime right,double entry,double edge,color ink)
{
   if(!OSVisualDataEnabled())return;
   string id=OSVisualPrefix()+key;
   if(right<=left)right=left+1;
   if(ObjectFind(osVisualChart,id)<0)ObjectCreate(osVisualChart,id,OBJ_RECTANGLE,0,left,entry,right,edge);
   ObjectMove(osVisualChart,id,0,left,entry);ObjectMove(osVisualChart,id,1,right,edge);
   ObjectSetInteger(osVisualChart,id,OBJPROP_COLOR,ink);
   ObjectSetInteger(osVisualChart,id,OBJPROP_FILL,false);
   ObjectSetInteger(osVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(osVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(osVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(osVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   string keyRole=(StringFind(key," risk")>0 ? "risk" : (StringFind(key," profit")>0 ? "profit" : "entry"));
   string keyName=(keyRole=="risk" ? "Broker risk box" : (keyRole=="profit" ? "Broker profit box" : "Broker entry line"));
   ObjectSetString(osVisualChart,id,OBJPROP_TOOLTIP,OSFieldTip(keyName,StringFormat("%s | entry %.*f | edge %.*f | %s to %s",key,_Digits,entry,_Digits,edge,TimeToString(left,TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void OSPaintBrokerTrades(datetime now)
{
   bool rebuild=vbBrokerVisualDirty;
   if(rebuild)
   {
      int bars=Bars(_Symbol,_Period);
      datetime begin=!vbBrokerVisualInitialized && bars>0?iTime(_Symbol,_Period,bars-1):now-45*86400;
      begin=now-90*86400; // Include owned openings preceding the visible history window.
      if(!HistorySelect(begin,now))return;
      vbBrokerVisualInitialized=true;
      ArrayResize(vbBrokerView,0);
      // Retire average-price arrows from earlier builds; exact deal tickets replace them.
      ObjectsDeleteAll(osVisualChart,OSVisualPrefix()+"Entry_");
      ObjectsDeleteAll(osVisualChart,OSVisualPrefix()+"Exit_");
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong d=HistoryDealGetTicket(i);
         if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol)continue;
         long kind=HistoryDealGetInteger(d,DEAL_ENTRY);
         ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);int k=-1;
         for(int j=0;j<ArraySize(vbBrokerView);j++)if(vbBrokerView[j].id==id){k=j;break;}
         if(kind==DEAL_ENTRY_IN)
         {
            if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic)continue;
            if(k<0){k=ArraySize(vbBrokerView);ArrayResize(vbBrokerView,k+1);ZeroMemory(vbBrokerView[k]);vbBrokerView[k].id=id;vbBrokerView[k].entered=(datetime)HistoryDealGetInteger(d,DEAL_TIME);}
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            vbBrokerView[k].side=HistoryDealGetInteger(d,DEAL_TYPE)==DEAL_TYPE_BUY?1:-1;
            vbBrokerView[k].entryValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);vbBrokerView[k].volume+=qty;
            ulong order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
            double sl=HistoryOrderGetDouble(order,ORDER_SL);if(sl>0)vbBrokerView[k].stop=sl;
         }
         else if(k>=0 && (kind==DEAL_ENTRY_OUT || kind==DEAL_ENTRY_OUT_BY))
         {
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            vbBrokerView[k].exitValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);vbBrokerView[k].exitVolume+=qty;
            vbBrokerView[k].exited=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
         }
      }
      // Shared/netting positions with mixed opening ownership or reversals are not attributed.
      for(int i=0;i<HistoryDealsTotal();i++){
         ulong deal=HistoryDealGetTicket(i);long kind=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if(kind!=DEAL_ENTRY_IN && kind!=DEAL_ENTRY_INOUT)continue;
         ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         for(int k=0;k<ArraySize(vbBrokerView);k++)if(vbBrokerView[k].id==id
            && (kind==DEAL_ENTRY_INOUT || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic))vbBrokerView[k].mixed=true;
      }
      // Exact deal prices/timestamps, including partial fills and manual exits of owned positions.
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)continue;
         ulong position=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         bool owned=false;
         for(int k=0;k<ArraySize(vbBrokerView);k++)if(vbBrokerView[k].id==position && !vbBrokerView[k].mixed){owned=true;break;}
         datetime at=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         long type=HistoryDealGetInteger(deal,DEAL_TYPE);
         if(!owned || at<OSHistoryFloor || (type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL))continue;
         OSDrawFill(type==DEAL_TYPE_BUY?1:-1,at,HistoryDealGetDouble(deal,DEAL_PRICE),"Deal "+IntegerToString((long)deal));
      }
      vbBrokerVisualDirty=false;
   }
   for(int i=0;i<ArraySize(vbBrokerView);i++)
   {
      if(vbBrokerView[i].volume<=0 || vbBrokerView[i].mixed)continue;
      double entry=vbBrokerView[i].entryValue/vbBrokerView[i].volume;
      bool closed=vbBrokerView[i].exitVolume>=vbBrokerView[i].volume-1e-8;
      if(closed && (!rebuild || vbBrokerView[i].exited<OSHistoryFloor))continue;
      datetime right=closed?vbBrokerView[i].exited:(datetime)MathMax((double)now,(double)(vbBrokerView[i].entered+3*PeriodSeconds(_Period)));
      double exit=closed?vbBrokerView[i].exitValue/vbBrokerView[i].exitVolume:0;
      double stop=vbBrokerView[i].stop>0?vbBrokerView[i].stop:0;
      // Keep original order SL as risk geometry; an exit fill is not the initial stop.
      string tag="Broker "+IntegerToString((long)vbBrokerView[i].id);
      if(stop>0)OSTradeBox(tag+" risk",vbBrokerView[i].entered,right,entry,stop,C'55,57,68');
      OSLine(tag+" entry",entry,C'214,218,224',STYLE_SOLID,vbBrokerView[i].entered,right);
      if(closed && vbBrokerView[i].side*(exit-entry)>0)OSTradeBox(tag+" profit",vbBrokerView[i].entered,right,entry,exit,C'22,55,120');
      // Per-deal arrows above are authoritative; averages only define the position box.
   }
}

void OSDrawFill(int side,datetime time,double price,string label)
{
   if(!OSVisualDataEnabled()) return;
   string id=OSVisualPrefix()+label+"_"+IntegerToString((long)time);
   ObjectCreate(osVisualChart,id,side==1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,time,price);
   ObjectSetString(osVisualChart,id,OBJPROP_TOOLTIP,OSFieldTip("Fill marker",(side==1 ? "Buy" : "Sell")+" "+label+" @ "+DoubleToString(price,_Digits)+" | "+TimeToString(time,TIME_DATE|TIME_SECONDS)));
   ObjectSetInteger(osVisualChart,id,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(osVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(osVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(osVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
}
void OSLine(string key,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID,datetime left=0,datetime right=0)
{
   if(!OSVisualDataEnabled())return;
   string id=OSVisualPrefix()+key;
   if(left==0)
   {
      left=OSSessionTime(day);
      if(StringFind(key,"Opening range")==0) left+=510*60;
      else if(StringFind(key,"Overnight")==0 || StringFind(key,"Bias")==0)
         left-=(OvernightStart==23 ? 3600 : 0);
      else if(StringFind(key,"Synthetic")==0) left=virtualStart;
      else if(key=="Entry" || key=="Stop" || key=="Target")
         left=ownedEntryTime>0 ? ownedEntryTime : (datetime)PositionGetInteger(POSITION_TIME);
      else if(StringFind(key,"Last ")==0) left=osLastBracketTime;
   }
   if(right==0) right=OSSessionTime(day)+OSSessionCutoff(OSSessionTime(day),(int)Model)*60;
   if(left<=0 || right<=left || price<=0) {ObjectDelete(osVisualChart,id);return;}
   if(ObjectFind(osVisualChart,id)>=0 && ObjectGetInteger(osVisualChart,id,OBJPROP_TYPE)!=OBJ_TREND)
      ObjectDelete(osVisualChart,id);
   if(ObjectFind(osVisualChart,id)<0) ObjectCreate(osVisualChart,id,OBJ_TREND,0,left,price,right,price);
   ObjectMove(osVisualChart,id,0,left,price);ObjectMove(osVisualChart,id,1,right,price);
   ObjectSetInteger(osVisualChart,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(osVisualChart,id,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(osVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(osVisualChart,id,OBJPROP_STYLE,style);
   ObjectSetInteger(osVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(osVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(osVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(osVisualChart,id,OBJPROP_TEXT,key);
   ObjectSetString(osVisualChart,id,OBJPROP_TOOLTIP,OSFieldTip(key,StringFormat("%.*f | %s to %s (broker time)",_Digits,price,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}

void OSHistoryLine(string key,datetime left,double a,datetime right,double b,color ink)
{
   if(!OSVisualDataEnabled() || right<=left || a<=0 || b<=0)return;
   string id=OSVisualPrefix()+"HISTORY_"+key;
   if(ObjectFind(osVisualChart,id)<0)ObjectCreate(osVisualChart,id,OBJ_TREND,0,left,a,right,b);
   ObjectMove(osVisualChart,id,0,left,a);ObjectMove(osVisualChart,id,1,right,b);
   ObjectSetInteger(osVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(osVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(osVisualChart,id,OBJPROP_STYLE,STYLE_DOT);ObjectSetInteger(osVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(osVisualChart,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(osVisualChart,id,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(osVisualChart,id,OBJPROP_RAY_RIGHT,false);ObjectSetInteger(osVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(osVisualChart,id,OBJPROP_TOOLTIP,OSFieldTip("History line",key+StringFormat(" | %.*f to %.*f | %s to %s",_Digits,a,_Digits,b,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void OSHistoricalSessions(datetime now)
{
   if(!OSVisualDataEnabled() || MQLInfoInteger(MQL_TESTER))return;
   datetime today=OSVisualDay(now);static datetime retry=0;
   if(OSHistoryRendered==today || now<retry)return;
   retry=now+60;
   MqlRates b[];ArraySetAsSeries(b,false);
   int count=CopyRates(_Symbol,PERIOD_M1,now-14*86400,now-60,b);
   if(count<=0 || !SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED))return;
   datetime dates[3];int found=0;datetime last=0;
   for(int i=count-1;i>=0 && found<3;i--){
      datetime key=OSVisualDay(b[i].time);
      datetime ny=OSNewYork(OSSessionTime(key));MqlDateTime d;TimeToStruct(ny,d);
      if(d.day_of_week==0 || d.day_of_week==6)continue;
      if(key==last)continue;last=key;dates[found++]=key;
   }
   if(found==0)return;
   bool complete=found==3;
   OSHistoryFloor=OSSessionTime(dates[found-1]);
   ObjectsDeleteAll(osVisualChart,OSVisualPrefix()+"HISTORY_");
   for(int n=found-1;n>=0;n--){
      datetime sd=dates[n],anchor=OSSessionTime(sd);
      if(sd==today)continue;
      datetime right=anchor+OSSessionCutoff(anchor,(int)Model)*60;
      string tag=IntegerToString((long)sd)+"_";
      double pv=0,vol=0,prior=0,hi=-DBL_MAX,lo=DBL_MAX,op=0,nh=-DBL_MAX,nl=DBL_MAX;
      datetime priorTime=0,segment=0,segmentLeft=0;double segmentValue=0;int opened=0;
      int seconds=MathMax(60,PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(osVisualChart)));
      int start=0,openingLength=30;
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
            OSHistoryLine(tag+"VWAP_"+IntegerToString((long)slot),segmentLeft,segmentValue,t+60,value,clrDeepSkyBlue);
         }
         priorTime=t;prior=value;
      }
      
      if(opened!=openingLength || op<=0)complete=false;
      if(opened==openingLength && op>0 ){
         OSHistoryLine(tag+"Session Opening Price (SOP)",anchor,op,right,op,clrSilver);
         double mean=0;if(OSSessionATRMean(sd,mean,true))OSHistoryLine(tag+"Noise Up Barrier (NUB)",anchor,op+NoiseFraction*mean,right,op+NoiseFraction*mean,clrOrange);
         else complete=false;
      }
   }
   if(complete)OSHistoryRendered=today;
   vbBrokerVisualDirty=true;
}
void OSDraw()
{
   if(!OSVisualEnabled())return;
   string fault=OSVisualFault();
   OSVisualSuspend(fault!="");
   if(fault!="")
   {
      datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
      OSPanelRows(now,fault,0,0);
      ChartRedraw(osVisualChart);return;
   }
   // Original Vault-specific historical NUB/ATR overlays do not apply to these models.
   // Keep broker-owned entry/stop/target charts, suppress invalid research levels.
   if(!OSVisualEnabled()) return;
   string p=OSVisualPrefix();
   if(dayValid && day==OSVisualDay(TimeCurrent()))
   {
      OSLine("Session Opening Price (SOP)",midnight,clrSilver,STYLE_DOT);
      if(Model==OpeningShock || Model==PostCloseFade) OSLine("RTH reference range (points)",midnight+averageATR,clrOrange,STYLE_DOT);
      else if(rangeReady)
      {
         OSLine("Opening range high",orHigh,clrOrange,STYLE_DOT);
         OSLine("Opening range low",orLow,clrOrange,STYLE_DOT);
         OSLine("Overnight high",overnightHigh,clrDeepSkyBlue,STYLE_DOT);
         OSLine("Overnight low",overnightLow,clrDeepSkyBlue,STYLE_DOT);
         OSLine("Bias upper third",overnightLow+2*(overnightHigh-overnightLow)/3,clrSlateGray,STYLE_DOT);
         OSLine("Bias lower third",overnightLow+(overnightHigh-overnightLow)/3,clrSlateGray,STYLE_DOT);
      }
      ObjectDelete(osVisualChart,p+"VWAP current"); // The VWAP is its bounded curve, never a horizontal ray.
   }
   string state=virtualActive ? "Synthetic first trade: waiting for TP / SL" : "Waiting for a fresh closed-bar signal";
   if(virtualActive || vbVirtualExitTime>virtualStart)
   {
      datetime end=virtualActive?OSSessionTime(day)+OSSessionCutoff(OSSessionTime(day),(int)Model)*60:vbVirtualExitTime;
      OSLine("Synthetic entry",virtualStop+StopPoints,clrSlateGray,STYLE_DASH,virtualStart,end);
      OSLine("Synthetic SL",virtualStop,clrTomato,STYLE_DASH,virtualStart,end);
      OSLine("Synthetic TP",virtualTarget,clrLimeGreen,STYLE_DASH,virtualStart,end);
   }
   else {ObjectDelete(osVisualChart,p+"Synthetic entry");ObjectDelete(osVisualChart,p+"Synthetic SL");ObjectDelete(osVisualChart,p+"Synthetic TP");}
   if(OwnPosition())
   {
      state="Broker position protected";
      OSRememberBracket(PositionGetDouble(POSITION_PRICE_OPEN),PositionGetDouble(POSITION_SL),PositionGetDouble(POSITION_TP));
      OSLine("Entry",PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT);
      OSLine("Stop",PositionGetDouble(POSITION_SL),clrTomato);
      OSLine("Target",PositionGetDouble(POSITION_TP),clrLimeGreen);
   }
   else {ObjectDelete(osVisualChart,p+"Entry");ObjectDelete(osVisualChart,p+"Stop");ObjectDelete(osVisualChart,p+"Target");}
   if(!OwnPosition() && osLastEntry>0)
   {
      OSLine("Last entry (reference)",osLastEntry,clrWhite,STYLE_DOT);
      OSLine("Last stop (reference)",osLastStop,clrTomato,STYLE_DASH);
      OSLine("Last target (reference)",osLastTarget,clrLimeGreen,STYLE_DASH);
   }
   else
   {
      ObjectDelete(osVisualChart,p+"Last entry (reference)");ObjectDelete(osVisualChart,p+"Last stop (reference)");ObjectDelete(osVisualChart,p+"Last target (reference)");
   }
   double a[];ArraySetAsSeries(a,true);double adx=0;
   if(CopyBuffer(adxHandle,0,1,1,a)==1) adx=a[0];
   if(!dayValid) state="Waiting for session history / indicators";
   if(day!=OSVisualDay(TimeCurrent()) || (!dayValid && OSMinute(TimeCurrent())<1)) state="Session forming | waiting for completed source data";
   if(!MQLInfoInteger(MQL_TESTER) && !runtimeHistoryReady) state="Loading history | new entries blocked | protection active";
   if(!EnableTrading) state="New trades disabled | existing trades remain protected";
   datetime clock=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   if(!clockReady) state="Loading clock history | waiting for a verified session anchor";
   if(runtimeRecoveryHold) state="Recovery needs attention | broker SL/TP retained";
   if(runtimeCloseAttention) state="Close unconfirmed | no duplicate request";
   if(runtimeCloseRejected) state="Close rejected | retry paused";
   double nub=dayValid && day==OSVisualDay(clock) ? midnight+NoiseFraction*averageATR : 0;
   string level=OSVisualPrefix()+"Noise Up Barrier (NUB)";
   if(nub<=0 && ObjectFind(osVisualChart,level)>=0
      && (datetime)ObjectGetInteger(osVisualChart,level,OBJPROP_TIME,0)==OSSessionTime(OSVisualDay(clock)))
      nub=ObjectGetDouble(osVisualChart,level,OBJPROP_PRICE,0);
   OSPaintBrokerTrades(clock);
   OSPanelRows(clock,state,adx,nub);
   static datetime fittedBar=0;
   static double fittedStop=0,fittedTarget=0;
   datetime currentBar=iTime(_Symbol,sourceTF,0);
   double fitStop=virtualActive ? virtualStop : osLastStop,fitTarget=virtualActive ? virtualTarget : osLastTarget;
   if(currentBar>0 && (currentBar!=fittedBar || fitStop!=fittedStop || fitTarget!=fittedTarget))
   {
      OSVisualFit();fittedBar=currentBar;fittedStop=fitStop;fittedTarget=fitTarget;
   }
   ChartRedraw(osVisualChart);
}
void OSDrawVWAP(datetime t,double value)
{
   if(!OSVisualDataEnabled() || value<=0) return;
   static datetime previous=0;static double old=0;
   static datetime segment=0,left=0;static double leftValue=0;
   int seconds=MathMax(60,PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(osVisualChart)));
   // Each completed M1 value remains the endpoint. A viewed-bar boundary ends
   // the previous segment, so dotted strokes span pixels rather than subpixels.
   datetime end=(datetime)(((long)t-1)/seconds*seconds+seconds);
   if(previous>0 && (t<=previous || OSDay(previous)!=OSDay(t)))
   {previous=0;segment=0;left=0;old=0;leftValue=0;}
   if(previous>0 && OSDay(previous)==OSDay(t) && t>previous)
   {
      if(segment!=end){segment=end;left=previous;leftValue=old;}
      string id=OSVisualPrefix()+"VWAP_"+IntegerToString((long)segment);
      if(ObjectFind(osVisualChart,id)<0) ObjectCreate(osVisualChart,id,OBJ_TREND,0,left,leftValue,t,value);
      ObjectMove(osVisualChart,id,0,left,leftValue);ObjectMove(osVisualChart,id,1,t,value);
      ObjectSetInteger(osVisualChart,id,OBJPROP_COLOR,clrDeepSkyBlue);
      ObjectSetInteger(osVisualChart,id,OBJPROP_BACK,true);
      ObjectSetInteger(osVisualChart,id,OBJPROP_STYLE,STYLE_DOT);
      ObjectSetInteger(osVisualChart,id,OBJPROP_WIDTH,1);
      ObjectSetInteger(osVisualChart,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(osVisualChart,id,OBJPROP_RAY_RIGHT,false);ObjectSetInteger(osVisualChart,id,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(osVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      ObjectSetString(osVisualChart,id,OBJPROP_TOOLTIP,OSFieldTip("VWAP",TimeToString(t,TIME_DATE|TIME_MINUTES)+" | "+DoubleToString(value,_Digits)));
   }
   previous=t;old=value;
}
void OSRefreshLiveVisuals(datetime now)
{
   if(MQLInfoInteger(MQL_TESTER) || !OSVisualEnabled() || !OSRuntimeHistoryReady()) return;
   datetime visualDay=OSVisualDay(now);
   if(dayValid && day==visualDay) return;
   static datetime refreshed=0,previousDay=0;
   datetime minute=(datetime)((long)now/60*60);
   if(minute==refreshed) return;
   datetime anchor=OSSessionTime(visualDay);
   if(minute<=anchor) return; // No completed M1 bar in this session yet.
   datetime right=anchor+OSSessionCutoff(anchor,(int)Model)*60;
   // Date-keyed session history and broker executions survive session rollover.
   MqlRates bars[];ArraySetAsSeries(bars,false);
   if(!M1HistoryAvailable(anchor)) return;
   int count=CopyRates(_Symbol,PERIOD_M1,anchor,minute-60,bars);
   if(count<=0 || !NativeBarsValid(bars,anchor,minute)) return;
   previousDay=visualDay;refreshed=minute;
   double pv=0,volume=0;
   double sessionOpen=0;
   if(OpeningPrice(anchor,30,sessionOpen))
   {
      OSLine("Session Opening Price (SOP)",sessionOpen,clrSilver,STYLE_DOT,anchor,right);
      double mean=0;
      if(OSSessionATRMean(visualDay,mean))
      {
         OSLine("Noise Up Barrier (NUB)",sessionOpen+NoiseFraction*mean,clrOrange,STYLE_DOT,anchor,right);
      }
   }
   for(int i=0;i<count;i++)
   {
      double weight=(double)(bars[i].real_volume>0 ? bars[i].real_volume : bars[i].tick_volume);
      pv+=(bars[i].high+bars[i].low+bars[i].close)/3.0*weight;volume+=weight;
      if(volume>0) OSDrawVWAP(bars[i].time,pv/volume);
   }
   // Display projection never changes trading day, bias, attempts, readiness, or indicator accumulators.
   static bool reported=false;
   if(!reported)
   {
      int levels=0,curve=0;
      string prefix=OSVisualPrefix();
      for(int index=ObjectsTotal(osVisualChart,0,-1)-1;index>=0;index--)
      {
         string name=ObjectName(osVisualChart,index,0,-1);
         if(StringFind(name,prefix)!=0 || ObjectGetInteger(osVisualChart,name,OBJPROP_TYPE)!=OBJ_TREND) continue;
         if(StringFind(name,prefix+"VWAP_")==0) curve++;else levels++;
      }
      if(levels>0 || curve>0)
      {
         PrintFormat("OS_LIVE_DISPLAY_READY levels=%d curveSegments=%d viewed=%s source=M1 session=%s",levels,curve,EnumToString((ENUM_TIMEFRAMES)Period()),TimeToString(visualDay,TIME_DATE));
         reported=true;
      }
   }
   OSVisualFit();
}

#endif