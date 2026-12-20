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

//+------------------------------------------------------------------+
//| Panel v2: theme, display clock, measurement and chrome           |
//| Presentation only: never changes a signal, an order or a risk.    |
//+------------------------------------------------------------------+
string SigmaPanelPrefix(){return SigmaVisualPrefix()+"PANEL_";}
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
long SigmaInkW[128],SigmaInkH[128];
int  SigmaInkRight=0,SigmaInkBottom=0;
int SigmaInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void SigmaInkSweep(const string prefix)
{
   SigmaInkRight=0; SigmaInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=SigmaInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){SigmaInkW[slot]=w;SigmaInkH[slot]=h;} else {w=SigmaInkW[slot];h=SigmaInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>SigmaInkRight) SigmaInkRight=(int)(x+w);
      if(y+h>SigmaInkBottom) SigmaInkBottom=(int)(y+h);
   }
}
int SigmaPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=SigmaInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){SigmaInkW[slot]=w;SigmaInkH[slot]=h;} else {w=SigmaInkW[slot];h=SigmaInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string SigmaMono(){return "Consolas";}
double sigmaPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int SigmaS(int px){return PanelDpi((int)MathRound(px*sigmaPanelScale));}
int SigmaTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int SigmaPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string SigmaSeen[];
int sigmaSeenN=0;
string SigmaRowName(string key)
{
   string n=SigmaPanelPrefix()+"Row_"+key;
   if(sigmaSeenN>=ArraySize(SigmaSeen)) ArrayResize(SigmaSeen,sigmaSeenN+64);
   SigmaSeen[sigmaSeenN++]=n;
   return n;
}
void SigmaLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=SigmaRowName(key);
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
void SigmaRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=SigmaRowName(key);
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
void SigmaSweepRows()
{
   string pfxRow=SigmaPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<sigmaSeenN;s++) if(SigmaSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime SigmaSundayOfMonth(int year,int month,int nth)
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
bool SigmaEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=SigmaSundayOfMonth(d.year,3,-1)+3600;
   datetime end=SigmaSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool SigmaSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=SigmaSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=SigmaSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string SigmaPanelTzName(ENUM_PANEL_TZ tz)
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
bool SigmaPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=SigmaEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=SigmaEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=SigmaSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string SigmaNyClock(datetime serverNow)
{
   datetime ny=SigmaNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void SigmaPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=SigmaPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=SigmaNyClock(serverNow); tip=SigmaFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=SigmaFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !SigmaPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=SigmaFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=SigmaFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int SigmaBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0 || StringFind(u,"REJECT")>=0 || StringFind(u,"UNCONFIRMED")>=0 ||
      StringFind(u,"RECOVERY")>=0 || StringFind(u,"BLOCKED")>=0 || StringFind(u,"ERROR")>=0 ||
      StringFind(u,"DISABLED")>=0 || StringFind(u,"UNAVAILABLE")>=0) return 0;
   if(StringFind(u,"PROTECTED")>=0) return 2;
   return 1;
}
string SigmaBadgeText(string s)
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
string SigmaMoney(double v,bool sign)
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

string SigmaFieldMeaning(string field)
{
   if(field=="Panel clock")       return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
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
string SigmaToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool sigmaPanelCollapsed=false,sigmaPanelAutoCollapsed=false,sigmaPanelRestack=false;
void SigmaChromeFrame(int x,int y,int w,int h)
{
   SigmaRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   SigmaRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   SigmaRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   SigmaRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   SigmaRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void SigmaChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=SigmaPanelPrefix()+"Row_PanelToggle";
   SigmaLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,SigmaTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,SigmaToggleTip(shownCollapsed,sigmaPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(sigmaSeenN>=ArraySize(SigmaSeen)) ArrayResize(SigmaSeen,sigmaSeenN+64);
   SigmaSeen[sigmaSeenN++]=btn;
}
void SigmaDrawCollapsed(int x,int y,string header,int titleW)
{
   SigmaChromeFrame(x,y,titleW,HH);
   SigmaChromeTitle(x,y,titleW,header,true);
   SigmaInkSweep(SigmaPanelPrefix());
   int painted=SigmaPaintedW(SigmaPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         SigmaChromeFrame(x,y,titleW,HH);
         SigmaChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void SigmaPanelRows(datetime clock,string state)
{
   if(sigmaPanelRestack){sigmaPanelRestack=false;ObjectsDeleteAll(0,SigmaPanelPrefix());}
   if(!SigmaVisualEnabled()) return;
   PanelThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="Sigma Breakout"+" | "+_Symbol;
   string mono=SigmaMono();
   int titleW=SigmaTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   sigmaSeenN=0;

   if(sigmaPanelCollapsed)
   {
      sigmaPanelAutoCollapsed=false;
      SigmaDrawCollapsed(PX,PY,header,titleW);
      SigmaSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   double width=sigmaBandReady && rthOpen>0 ? 2*(sigmaUpperBand-rthOpen) : 0;
   double mean=BandMult>0 ? width/2/BandMult : 0;
   bool live=sigmaBandReady && sigmaCurrentSlot>=0;
   cap[rn]="New York"; val[rn]=clockReady?TimeToString(SigmaNewYork(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York"; rn++;
   cap[rn]="Central"; val[rn]=clockReady?TimeToString(SigmaCentral(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="Central"; rn++;
   cap[rn]="Band"; val[rn]=live?StringFormat("L %.2f / U %.2f",sigmaLowerBand,sigmaUpperBand):"Waiting for a completed M30 slot"; ink[rn]=CLR_TEXT_MUTED; tf[rn]="Band"; rn++;
   cap[rn]="Width"; val[rn]=live?StringFormat("Slot %02d | width %.2f = %.1f x %.2f",sigmaCurrentSlot,width,BandMult,mean):StringFormat("N=%d x %.1f MAD | band pending",N_Sigma,BandMult); ink[rn]=CLR_TEXT_CELL; tf[rn]="Width"; rn++;
   cap[rn]="RTH open"; val[rn]=rthOpenReady && rthOpen>0?DoubleToString(rthOpen,2)+" | centre":"Pending"; ink[rn]=CLR_TEXT_TITLE; tf[rn]="RTH open"; rn++;
   cap[rn]="Entries"; val[rn]=StringFormat("%d/%d | retry %s",entries,SigmaMaxAttempts,retryArmed?(firstSide>0?"armed long":"armed short"):"off"); ink[rn]=CLR_TEXT_POS; tf[rn]="Entries"; rn++;
   cap[rn]="Position"; val[rn]=StringFormat("%s | peak %.2fR",OwnPosition()?"Open":"Flat",barPeakR); ink[rn]=CLR_TEXT_NEG; tf[rn]="Position"; rn++;
   cap[rn]="Cost/lot"; val[rn]=SigmaMoney(SigmaCommissionEstimate(),false)+" | slip "+IntegerToString(SlippagePoints)+"p"; ink[rn]=CLR_TEXT_CELL; tf[rn]="Cost/lot"; rn++;
   cap[rn]="Sizing"; val[rn]=SigmaSizingLabel(); ink[rn]=CLR_TEXT_TITLE; tf[rn]="Sizing"; rn++;
   cap[rn]="Status"; val[rn]=state; ink[rn]=CLR_TEXT_BODY; tf[rn]="Status"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   SigmaPanelClock(clock,clockCap,clockVal,clockTip);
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
   int bi=SigmaBadgeIndex(statusText);
   string badgeText=SigmaBadgeText(statusText);
   string badgeTip=SigmaFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=SigmaS(12),kvGap=SigmaS(8),bdgPad=SigmaS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      sigmaPanelScale=bodyFont/9.0;
      padX=(tier==0)?SigmaS(12):SigmaS(8);
      kvGap=(tier==0)?SigmaS(8):SigmaS(6);
      bdgPad=(tier==0)?SigmaS(16):SigmaS(10);
      stacked=(tier>=3);
      int badgeW=SigmaTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,SigmaTextWidthF(clockCap,fs,mono)+kvGap+SigmaTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+SigmaS(12)+SigmaTextWidthF(clockCap,fs,mono)+SigmaS(6)+SigmaTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=SigmaTextWidthF(cap[i],fs,mono),vw=SigmaTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?SigmaS(12):SigmaS(8);
   int kvGapf=(fitTier==0)?SigmaS(8):SigmaS(6);
   int bdgPadf=(fitTier==0)?SigmaS(16):SigmaS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:SigmaTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(SigmaTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(SigmaTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && SigmaTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   sigmaPanelAutoCollapsed=!(fitsW && fitsH);
   if(sigmaPanelAutoCollapsed)
   {
      SigmaDrawCollapsed(PX,PY,header,titleW);
      SigmaSweepRows();
      ChartRedraw(0);
      return;
   }

   SigmaChromeFrame(PX,PY,panelW,panelH);
   SigmaChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=SigmaTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   SigmaRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   SigmaLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+SigmaPanelTextH(fs))/2;
      int clockW=SigmaTextWidthF(clockShow,fs,mono);
      SigmaLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      SigmaLabelAt("clockK",rightX-clockW-SigmaS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      SigmaLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      SigmaLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   SigmaRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=SigmaFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         SigmaLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            SigmaLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) SigmaLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            SigmaLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   SigmaRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   SigmaSweepRows();
   ChartRedraw(0);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!SigmaVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,SigmaVisualPrefix())!=0)
   {sigmaPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {SigmaDraw();ChartRedraw(gtVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==SigmaPanelPrefix()+"Row_PanelToggle")
   {
      ObjectSetInteger(gtVisualChart,sparam,OBJPROP_STATE,false);
      if(sigmaPanelCollapsed){sigmaPanelCollapsed=false;sigmaPanelAutoCollapsed=false;}
      else if(sigmaPanelAutoCollapsed)return;
      else sigmaPanelCollapsed=true;
      SigmaDraw();ChartRedraw(gtVisualChart);
   }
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