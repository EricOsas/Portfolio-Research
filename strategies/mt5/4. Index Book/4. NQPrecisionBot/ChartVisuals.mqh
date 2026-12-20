#ifndef NQP_STRATEGY_VISUALS
#define NQP_STRATEGY_VISUALS
long nqvVisualChart=0;
int nqvPane=INVALID_HANDLE;
string nqvPaneName="";
double nqvLastEntry=0,nqvLastStop=0,nqvLastTarget=0;
datetime nqvLastBracketTime=0;
void NQPRememberBracket(double entry,double stop,double target){nqvLastEntry=entry;nqvLastStop=stop;nqvLastTarget=target;nqvLastBracketTime=ownedEntryTime>0 ? ownedEntryTime : TimeCurrent();}
void NQPVisualFit(datetime reference=0)
{
   // Framing is the trader's: zoom, scroll and price scale are left exactly where they were set.
   ChartRedraw(nqvVisualChart);
}
string NQPVisualPrefix(){return "NQP_"+IntegerToString((long)Magic)+"_";}
datetime NQPVisualDay(datetime now){return NQPDay(now);}
bool NQPVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
bool nqvVisualSuspended=false;
string NQPVisualFault()
{
   bool tester=MQLInfoInteger(MQL_TESTER);
   if(!tester && !TerminalInfoInteger(TERMINAL_CONNECTED))return "Disconnected | waiting for server";
   if(!tester && !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))return "Terminal trading disabled";
   if(!tester && !MQLInfoInteger(MQL_TRADE_ALLOWED))return "EA trading permission disabled";
   if(!tester && !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))return "Server account trading disabled";
   if(!tester && !NQPRuntimeAccountContextValid())return "Account context changed | trading blocked";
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
bool NQPVisualDataEnabled(){return NQPVisualEnabled() && NQPVisualFault()=="";}
void NQPVisualSuspend(bool blocked)
{
   if(blocked==nqvVisualSuspended)return;
   nqvVisualSuspended=blocked;
   // Preserve chart history for restoration; touch only this EA's own namespace.
   string prefix=NQPVisualPrefix(),panel=NQPPanelPrefix();
   for(int index=ObjectsTotal(nqvVisualChart,-1,-1)-1;index>=0;index--)
   {
      string name=ObjectName(nqvVisualChart,index,-1,-1);
      if(StringFind(name,prefix)!=0 || StringFind(name,panel)==0)continue;
      ObjectSetInteger(nqvVisualChart,name,OBJPROP_TIMEFRAMES,blocked ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS);
   }
   if(nqvPaneName!="")
   {
      if(blocked)
      {
         for(int window=(int)ChartGetInteger(nqvVisualChart,CHART_WINDOWS_TOTAL)-1;window>=1;window--)
            ChartIndicatorDelete(nqvVisualChart,window,nqvPaneName);
      }
      else if(nqvPane!=INVALID_HANDLE)
         ChartIndicatorAdd(nqvVisualChart,(int)ChartGetInteger(nqvVisualChart,CHART_WINDOWS_TOTAL),nqvPane);
   }
   ChartRedraw(nqvVisualChart);
}
void NQPInitVisual()
{
   // Objects drawn by earlier builds under the former prefixes; this build never creates them.
   ObjectsDeleteAll(0,"VB_"+IntegerToString((long)Magic)+"_");
   ObjectsDeleteAll(0,"GT_"+IntegerToString((long)Magic)+"_");
   if(!NQPVisualEnabled()) return;
   string oldRows[]={"Title","Clock","Metrics","State"};
   for(int i=0;i<ArraySize(oldRows);i++)ObjectDelete(nqvVisualChart,NQPVisualPrefix()+oldRows[i]);
   ChartSetInteger(nqvVisualChart,CHART_EVENT_OBJECT_CREATE,true);

   // Remove only objects owned by this EA under its former object namespace.
   ObjectsDeleteAll(nqvVisualChart,"GT_"+IntegerToString((long)Magic)+"_");
   // Rebuild only the bounded setup window; do not retain older-version history objects.
   ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Range ");
   ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Broker ");
   ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Deal ");
   ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Replay ");
   ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Entry_");
   ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Exit_");
   ObjectDelete(nqvVisualChart,NQPVisualPrefix()+"Opening range high");
   ObjectDelete(nqvVisualChart,NQPVisualPrefix()+"Opening range low");
   // Repair retained owned drawings from builds that used the foreground layer.
   for(int i=ObjectsTotal(nqvVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(nqvVisualChart,i,-1,-1);
      if(StringFind(name,NQPVisualPrefix())==0 && StringFind(name,NQPPanelPrefix())!=0)
      {
         bool execution=StringFind(name,NQPVisualPrefix()+"Broker ")==0;
         ObjectSetInteger(nqvVisualChart,name,OBJPROP_BACK,!execution);
         if(ObjectGetInteger(nqvVisualChart,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         {ObjectSetInteger(nqvVisualChart,name,OBJPROP_FILL,StringFind(name,NQPVisualPrefix()+"Range ")==0);ObjectSetInteger(nqvVisualChart,name,OBJPROP_WIDTH,execution?2:1);}
      }
   }
}

//+------------------------------------------------------------------+
//| Panel v2: theme, display clock, measurement and chrome           |
//| Presentation only: never changes a signal, an order or a risk.    |
//+------------------------------------------------------------------+
string NQPPanelPrefix(){return NQPVisualPrefix()+"PANEL_";}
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
long NQPInkW[128],NQPInkH[128];
int  NQPInkRight=0,NQPInkBottom=0;
int NQPInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void NQPInkSweep(const string prefix)
{
   NQPInkRight=0; NQPInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=NQPInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){NQPInkW[slot]=w;NQPInkH[slot]=h;} else {w=NQPInkW[slot];h=NQPInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>NQPInkRight) NQPInkRight=(int)(x+w);
      if(y+h>NQPInkBottom) NQPInkBottom=(int)(y+h);
   }
}
int NQPPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=NQPInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){NQPInkW[slot]=w;NQPInkH[slot]=h;} else {w=NQPInkW[slot];h=NQPInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string NQPMono(){return "Consolas";}
double nqpPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int NQPS(int px){return PanelDpi((int)MathRound(px*nqpPanelScale));}
int NQPTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int NQPPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string NQPSeen[];
int nqpSeenN=0;
string NQPRowName(string key)
{
   string n=NQPPanelPrefix()+"Row_"+key;
   if(nqpSeenN>=ArraySize(NQPSeen)) ArrayResize(NQPSeen,nqpSeenN+64);
   NQPSeen[nqpSeenN++]=n;
   return n;
}
void NQPLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=NQPRowName(key);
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
void NQPRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=NQPRowName(key);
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
void NQPSweepRows()
{
   string pfxRow=NQPPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<nqpSeenN;s++) if(NQPSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime NQPSundayOfMonth(int year,int month,int nth)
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
bool NQPEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=NQPSundayOfMonth(d.year,3,-1)+3600;
   datetime end=NQPSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool NQPSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=NQPSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=NQPSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string NQPPanelTzName(ENUM_PANEL_TZ tz)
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
bool NQPPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=NQPEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=NQPEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=NQPSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string NQPNyClock(datetime serverNow)
{
   datetime ny=NQPNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void NQPPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=NQPPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=NQPNyClock(serverNow); tip=NQPFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=NQPFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !NQPPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=NQPFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=NQPFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int NQPBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0 || StringFind(u,"REJECT")>=0 || StringFind(u,"UNCONFIRMED")>=0 ||
      StringFind(u,"RECOVERY")>=0 || StringFind(u,"BLOCKED")>=0 || StringFind(u,"ERROR")>=0 ||
      StringFind(u,"DISABLED")>=0 || StringFind(u,"UNAVAILABLE")>=0) return 0;
   if(StringFind(u,"PROTECTED")>=0) return 2;
   return 1;
}
string NQPBadgeText(string s)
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
string NQPMoney(double v,bool sign)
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

string NQPFieldMeaning(string field)
{
   if(field=="Panel clock")       return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="New York")                      return "Current New York time used to locate the opening range session.";
   if(field=="Central")                       return "Current Central time aligned with the opening range session.";
   if(field=="Range high")                    return "High of the opening range used as the long breakout trigger.";
   if(field=="Range low")                     return "Low of the opening range used as the short breakout trigger.";
   if(field=="ATR")                           return "Current ATR value used to size the stop and target brackets.";
   if(field=="RVOL")                          return "Relative volume versus the session baseline used as a signal filter.";
   if(field=="Trades")                        return "Number of entries taken today versus the daily cap of one.";
   if(field=="Position")                      return "Whether this EA currently owns an open position and its direction.";
   if(field=="Cost/lot")                      return "Commission per lot plus configured slippage allowance used for cost-aware exits.";
   if(field=="ATR bracket")                   return "ATR multiples applied to the stop-loss and take-profit bracket.";
   if(field=="Sizing")                        return "Current volume sizing rule and resulting lot size for this symbol.";
   if(field=="Status")                        return "Current trading state or the latest entry-blocking reason.";
   if(field=="Fill marker")                   return "Broker or simulated deal arrow showing fill side, time and price.";
   if(field=="Broker risk box")               return "Shaded initial risk area between broker entry and original stop.";
   if(field=="Broker profit box")             return "Shaded realized profit area between broker entry and profitable exit.";
   if(field=="Broker entry line")             return "Broker execution entry price for the owned position.";
   if(field=="Replay risk box")               return "Historical tick simulation of the initial risk area; not a broker order.";
   if(field=="Replay profit box")             return "Historical tick simulation of the realized profit area; not a broker order.";
   if(field=="Replay entry line")             return "Historical tick simulation entry level; not a broker order.";
   if(field=="Range high line")               return "High boundary line of a historical opening-range reference.";
   if(field=="Range low line")                return "Low boundary line of a historical opening-range reference.";
   if(field=="History line")                  return "Source-bar session history level used for prior-session context.";
   if(field=="Synthetic entry")               return "Simulated entry level for a chart-only trade not filled by the broker.";
   if(field=="Synthetic SL")                  return "Simulated stop-loss level for a chart-only trade.";
   if(field=="Synthetic TP")                  return "Simulated take-profit level for a chart-only trade.";
   if(field=="Entry")                         return "Live position entry price.";
   if(field=="Stop")                          return "Live position protective stop-loss price.";
   if(field=="Target")                        return "Live position take-profit price.";
   if(field=="Last entry (reference)")        return "Reference entry price of the most recent resolved bracket.";
   if(field=="Last stop (reference)")         return "Reference stop price of the most recent resolved bracket.";
   if(field=="Last target (reference)")       return "Reference target price of the most recent resolved bracket.";
   return "NQ Precision dashboard value. Current value is shown to the right.";
}
string NQPFieldTip(string field,string value)
{
   return field + ": " + NQPFieldMeaning(field) + "\nCurrent: " + value;
}
string NQPTitleTip(bool collapsed)
{
   return "NQ Precision dashboard: opening range, ATR and RVOL filters, bracket and sizing controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string NQPToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool nqpPanelCollapsed=false,nqpPanelAutoCollapsed=false,nqpPanelRestack=false;
void NQPChromeFrame(int x,int y,int w,int h)
{
   NQPRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   NQPRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   NQPRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   NQPRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   NQPRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void NQPChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=NQPPanelPrefix()+"Row_PanelToggle";
   NQPLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,NQPTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,NQPToggleTip(shownCollapsed,nqpPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(nqpSeenN>=ArraySize(NQPSeen)) ArrayResize(NQPSeen,nqpSeenN+64);
   NQPSeen[nqpSeenN++]=btn;
}
void NQPDrawCollapsed(int x,int y,string header,int titleW)
{
   NQPChromeFrame(x,y,titleW,HH);
   NQPChromeTitle(x,y,titleW,header,true);
   NQPInkSweep(NQPPanelPrefix());
   int painted=NQPPaintedW(NQPPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         NQPChromeFrame(x,y,titleW,HH);
         NQPChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void NQPPanelRows(datetime clock,string state,double adx,double nub)
{
   if(nqpPanelRestack){nqpPanelRestack=false;ObjectsDeleteAll(0,NQPPanelPrefix());}
   if(!NQPVisualEnabled()) return;
   PanelThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="NQ Precision"+" | "+_Symbol;
   string mono=NQPMono();
   int titleW=NQPTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   nqpSeenN=0;

   if(nqpPanelCollapsed)
   {
      nqpPanelAutoCollapsed=false;
      NQPDrawCollapsed(PX,PY,header,titleW);
      NQPSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   cap[rn]="New York"; val[rn]=clockReady?TimeToString(NQPNewYork(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York"; rn++;
   cap[rn]="Central"; val[rn]=clockReady?TimeToString(NQPCentral(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="Central"; rn++;
   cap[rn]="Range high"; val[rn]=orHigh>0?DoubleToString(orHigh,_Digits):"--"; ink[rn]=CLR_TEXT_POS; tf[rn]="Range high"; rn++;
   cap[rn]="Range low"; val[rn]=orLow>0?DoubleToString(orLow,_Digits):"--"; ink[rn]=CLR_TEXT_NEG; tf[rn]="Range low"; rn++;
   cap[rn]="ATR"; val[rn]=DoubleToString(m_atr,2); ink[rn]=CLR_TEXT_MUTED; tf[rn]="ATR"; rn++;
   cap[rn]="RVOL"; val[rn]=DoubleToString(m_rvol,2); ink[rn]=CLR_TEXT_MUTED; tf[rn]="RVOL"; rn++;
   cap[rn]="Trades"; val[rn]=IntegerToString(entries)+"/1"; ink[rn]=CLR_TEXT_POS; tf[rn]="Trades"; rn++;
   cap[rn]="Position"; val[rn]=OwnPosition()?(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?"Long":"Short"):"Flat"; ink[rn]=CLR_TEXT_POS; tf[rn]="Position"; rn++;
   cap[rn]="Cost/lot"; val[rn]=NQPMoney(NQPCommissionEstimate(),false)+" | slip "+IntegerToString(SlippagePoints)+"p"; ink[rn]=CLR_TEXT_CELL; tf[rn]="Cost/lot"; rn++;
   cap[rn]="ATR bracket"; val[rn]=StringFormat("SL %.2f / TP %.2f",InpAtrSlMult,InpAtrTpMult); ink[rn]=CLR_TEXT_TITLE; tf[rn]="ATR bracket"; rn++;
   cap[rn]="Sizing"; val[rn]=NQPSizingLabel(); ink[rn]=CLR_TEXT_TITLE; tf[rn]="Sizing"; rn++;
   cap[rn]="Status"; val[rn]=state; ink[rn]=CLR_TEXT_BODY; tf[rn]="Status"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   NQPPanelClock(clock,clockCap,clockVal,clockTip);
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
   int bi=NQPBadgeIndex(statusText);
   string badgeText=NQPBadgeText(statusText);
   string badgeTip=NQPFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=NQPS(12),kvGap=NQPS(8),bdgPad=NQPS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      nqpPanelScale=bodyFont/9.0;
      padX=(tier==0)?NQPS(12):NQPS(8);
      kvGap=(tier==0)?NQPS(8):NQPS(6);
      bdgPad=(tier==0)?NQPS(16):NQPS(10);
      stacked=(tier>=3);
      int badgeW=NQPTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,NQPTextWidthF(clockCap,fs,mono)+kvGap+NQPTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+NQPS(12)+NQPTextWidthF(clockCap,fs,mono)+NQPS(6)+NQPTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=NQPTextWidthF(cap[i],fs,mono),vw=NQPTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?NQPS(12):NQPS(8);
   int kvGapf=(fitTier==0)?NQPS(8):NQPS(6);
   int bdgPadf=(fitTier==0)?NQPS(16):NQPS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:NQPTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(NQPTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(NQPTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && NQPTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   nqpPanelAutoCollapsed=!(fitsW && fitsH);
   if(nqpPanelAutoCollapsed)
   {
      NQPDrawCollapsed(PX,PY,header,titleW);
      NQPSweepRows();
      ChartRedraw(0);
      return;
   }

   NQPChromeFrame(PX,PY,panelW,panelH);
   NQPChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=NQPTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   NQPRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   NQPLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+NQPPanelTextH(fs))/2;
      int clockW=NQPTextWidthF(clockShow,fs,mono);
      NQPLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      NQPLabelAt("clockK",rightX-clockW-NQPS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      NQPLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      NQPLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   NQPRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=NQPFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         NQPLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            NQPLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) NQPLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            NQPLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   NQPRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   NQPSweepRows();
   ChartRedraw(0);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!NQPVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,NQPVisualPrefix())!=0)
   {nqpPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {NQPDraw();ChartRedraw(nqvVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==NQPPanelPrefix()+"Row_PanelToggle")
   {
      ObjectSetInteger(nqvVisualChart,sparam,OBJPROP_STATE,false);
      if(nqpPanelCollapsed){nqpPanelCollapsed=false;nqpPanelAutoCollapsed=false;}
      else if(nqpPanelAutoCollapsed)return;
      else nqpPanelCollapsed=true;
      NQPDraw();ChartRedraw(nqvVisualChart);
   }
}


datetime NQPHistoryFloor=0,NQPHistoryRendered=0;
bool nqpBrokerVisualDirty=true;
bool nqpBrokerVisualInitialized=false;
datetime nqpVirtualExitTime=0;
struct NQPBrokerView
{
   ulong id;int side;datetime entered,exited;double entryValue,volume,exitValue,exitVolume,stop;bool mixed;
};
NQPBrokerView nqpBrokerView[];
struct NQPRangeView {datetime day,left,right;double high,low;};
NQPRangeView nqpRangeViews[];
datetime nqpRangeCheckedMinute=0;
struct NQPReplayTrade
{
   datetime day,attempt,entered,exited;int side;
   bool decided,pending,filled,closed,timePending,finished;
   double entry,stop,target,exit;
};
NQPReplayTrade nqpReplayTrades[2];
string nqpReplayStatus="";
bool NQPSetupContains(datetime at)
{
   for(int i=0;i<ArraySize(nqpRangeViews);i++)
      if(NQPDay(at)==nqpRangeViews[i].day)return true;
   return false;
}
// Series shifts run backwards: two bars right of entry means entryShift-2.
int NQPExecutionRightShift(int entryShift,int eventShift,bool closed)
{
   return MathMin(entryShift-2,eventShift-(closed?0:1));
}
datetime NQPExecutionRight(datetime entered,datetime exited,datetime now)
{
   ENUM_TIMEFRAMES view=(ENUM_TIMEFRAMES)ChartPeriod(nqvVisualChart);
   string symbol=ChartSymbol(nqvVisualChart);
   int entryShift=iBarShift(symbol,view,entered,false);
   int eventShift=iBarShift(symbol,view,exited>0?exited:now,false);
   int seconds=MathMax(1,PeriodSeconds(view));
   if(entryShift<0 || eventShift<0)return entered+2*seconds;
   int rightShift=NQPExecutionRightShift(entryShift,eventShift,exited>0);
   if(rightShift>=0)return iTime(symbol,view,rightShift);
   datetime latest=iTime(symbol,view,0);
   if(view==PERIOD_MN1)
   {
      MqlDateTime calendar;TimeToStruct(latest,calendar);
      int month=calendar.mon-1-rightShift;
      calendar.year+=month/12;calendar.mon=month%12+1;
      return StructToTime(calendar);
   }
   return latest-rightShift*seconds;
}
void NQPTradeBox(string key,datetime left,datetime right,double entry,double edge,color ink)
{
   if(!NQPVisualDataEnabled())return;
   string id=NQPVisualPrefix()+key;
   if(right<=left)right=left+1;
   if(ObjectFind(nqvVisualChart,id)<0)ObjectCreate(nqvVisualChart,id,OBJ_RECTANGLE,0,left,entry,right,edge);
   ObjectMove(nqvVisualChart,id,0,left,entry);ObjectMove(nqvVisualChart,id,1,right,edge);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_COLOR,ink);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_FILL,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_WIDTH,2);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_BACK,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   string keyPrefix=(StringFind(key,"Replay ")==0 ? "Replay " : "Broker ");
   string keyRole=(StringFind(key," risk")>0 ? "risk box" : (StringFind(key," profit")>0 ? "profit box" : "entry line"));
   string keyName=keyPrefix+keyRole;
   ObjectSetString(nqvVisualChart,id,OBJPROP_TOOLTIP,NQPFieldTip(keyName,StringFormat("%s | entry %.*f | edge %.*f | %s to %s",key,_Digits,entry,_Digits,edge,TimeToString(left,TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void NQPPaintBrokerTrades(datetime now)
{
   bool rebuild=nqpBrokerVisualDirty;
   if(rebuild)
   {
      if(ArraySize(nqpRangeViews)==0)return;
      datetime begin=nqpRangeViews[ArraySize(nqpRangeViews)-1].left;
      if(!HistorySelect(begin,now))return;
      nqpBrokerVisualInitialized=true;
      ArrayResize(nqpBrokerView,0);
      // Retire average-price arrows from earlier builds; exact deal tickets replace them.
      ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Entry_");
      ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Exit_");
      ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Broker ");
      ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Deal ");
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong d=HistoryDealGetTicket(i);
         if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol)continue;
         long kind=HistoryDealGetInteger(d,DEAL_ENTRY);
         ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);int k=-1;
         for(int j=0;j<ArraySize(nqpBrokerView);j++)if(nqpBrokerView[j].id==id){k=j;break;}
         if(kind==DEAL_ENTRY_IN)
         {
            if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=Magic)continue;
            if(!NQPSetupContains((datetime)HistoryDealGetInteger(d,DEAL_TIME)))continue;
            if(k<0){k=ArraySize(nqpBrokerView);ArrayResize(nqpBrokerView,k+1);ZeroMemory(nqpBrokerView[k]);nqpBrokerView[k].id=id;nqpBrokerView[k].entered=(datetime)HistoryDealGetInteger(d,DEAL_TIME);}
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            nqpBrokerView[k].side=HistoryDealGetInteger(d,DEAL_TYPE)==DEAL_TYPE_BUY?1:-1;
            nqpBrokerView[k].entryValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);nqpBrokerView[k].volume+=qty;
            ulong order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
            double sl=HistoryOrderGetDouble(order,ORDER_SL);if(sl>0)nqpBrokerView[k].stop=sl;
         }
         else if(k>=0 && (kind==DEAL_ENTRY_OUT || kind==DEAL_ENTRY_OUT_BY))
         {
            double qty=HistoryDealGetDouble(d,DEAL_VOLUME);
            nqpBrokerView[k].exitValue+=qty*HistoryDealGetDouble(d,DEAL_PRICE);nqpBrokerView[k].exitVolume+=qty;
            nqpBrokerView[k].exited=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
         }
      }
      // Shared/netting positions with mixed opening ownership or reversals are not attributed.
      for(int i=0;i<HistoryDealsTotal();i++){
         ulong deal=HistoryDealGetTicket(i);long kind=HistoryDealGetInteger(deal,DEAL_ENTRY);
         if(kind!=DEAL_ENTRY_IN && kind!=DEAL_ENTRY_INOUT)continue;
         ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         for(int k=0;k<ArraySize(nqpBrokerView);k++)if(nqpBrokerView[k].id==id
            && (kind==DEAL_ENTRY_INOUT || (ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=Magic))nqpBrokerView[k].mixed=true;
      }
      // Exact deal prices/timestamps, including partial fills and manual exits of owned positions.
      for(int i=0;i<HistoryDealsTotal();i++)
      {
         ulong deal=HistoryDealGetTicket(i);
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)continue;
         ulong position=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
         bool owned=false;
         for(int k=0;k<ArraySize(nqpBrokerView);k++)if(nqpBrokerView[k].id==position && !nqpBrokerView[k].mixed){owned=true;break;}
         datetime at=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         long type=HistoryDealGetInteger(deal,DEAL_TYPE);
         if(!owned || at<NQPHistoryFloor || (type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL))continue;
         NQPDrawFill(type==DEAL_TYPE_BUY?1:-1,at,HistoryDealGetDouble(deal,DEAL_PRICE),"Deal "+IntegerToString((long)deal));
      }
      nqpBrokerVisualDirty=false;
   }
   for(int i=0;i<ArraySize(nqpBrokerView);i++)
   {
      if(nqpBrokerView[i].volume<=0 || nqpBrokerView[i].mixed)continue;
      double entry=nqpBrokerView[i].entryValue/nqpBrokerView[i].volume;
      bool closed=nqpBrokerView[i].exitVolume>=nqpBrokerView[i].volume-1e-8;
      if(closed && (!rebuild || nqpBrokerView[i].exited<NQPHistoryFloor))continue;
      datetime right=NQPExecutionRight(nqpBrokerView[i].entered,closed?nqpBrokerView[i].exited:0,now);
      double exit=closed?nqpBrokerView[i].exitValue/nqpBrokerView[i].exitVolume:0;
      double stop=nqpBrokerView[i].stop>0?nqpBrokerView[i].stop:0;
      // A closed losing trade still has a known realized loss area if its entry order lacked SL metadata.
      if(stop<=0 && closed && nqpBrokerView[i].side*(exit-entry)<0)stop=exit;
      // Keep original order SL as risk geometry; an exit fill is not the initial stop.
      string tag="Broker "+IntegerToString((long)nqpBrokerView[i].id);
      if(stop>0)NQPTradeBox(tag+" risk",nqpBrokerView[i].entered,right,entry,stop,C'55,57,68');
      NQPLine(tag+" entry",entry,C'214,218,224',STYLE_SOLID,nqpBrokerView[i].entered,right);
      if(closed && nqpBrokerView[i].side*(exit-entry)>0)NQPTradeBox(tag+" profit",nqpBrokerView[i].entered,right,entry,exit,C'22,55,120');
      // Per-deal arrows above are authoritative; averages only define the position box.
   }
}

void NQPDrawFill(int side,datetime time,double price,string label)
{
   if(!NQPVisualDataEnabled()) return;
   string id=NQPVisualPrefix()+label+"_"+IntegerToString((long)time);
   ObjectCreate(nqvVisualChart,id,side==1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,time,price);
   ObjectSetString(nqvVisualChart,id,OBJPROP_TOOLTIP,NQPFieldTip("Fill marker",(side==1 ? "Buy" : "Sell")+" "+label+" @ "+DoubleToString(price,_Digits)+" | "+TimeToString(time,TIME_DATE|TIME_SECONDS)));
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_BACK,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
}
void NQPLine(string key,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID,datetime left=0,datetime right=0)
{
   if(!NQPVisualDataEnabled())return;
   string id=NQPVisualPrefix()+key;
   if(left==0)
   {
      left=NQPSessionTime(day);
      if(StringFind(key,"Opening range")==0) left+=510*60;
      else if(StringFind(key,"Synthetic")==0) left=virtualStart;
      else if(key=="Entry" || key=="Stop" || key=="Target")
         left=ownedEntryTime>0 ? ownedEntryTime : (datetime)PositionGetInteger(POSITION_TIME);
      else if(StringFind(key,"Last ")==0) left=nqvLastBracketTime;
   }
   if(right==0 && (key=="Entry" || key=="Stop" || key=="Target"))
      right=NQPExecutionRight(left,0,TimeCurrent());
   if(right==0 && StringFind(key,"Last ")==0)
   {
      for(int i=0;i<ArraySize(nqpBrokerView);i++)
         if(!nqpBrokerView[i].mixed && nqpBrokerView[i].entered==left && nqpBrokerView[i].volume>0
            && nqpBrokerView[i].exitVolume>=nqpBrokerView[i].volume-1e-8)
         {right=NQPExecutionRight(left,nqpBrokerView[i].exited,TimeCurrent());break;}
   }
   if(right==0) right=NQPSessionTime(day)+NQPSessionCutoff(NQPSessionTime(day))*60;
   if(left<=0 || right<=left || price<=0) {ObjectDelete(nqvVisualChart,id);return;}
   if(ObjectFind(nqvVisualChart,id)>=0 && ObjectGetInteger(nqvVisualChart,id,OBJPROP_TYPE)!=OBJ_TREND)
      ObjectDelete(nqvVisualChart,id);
   if(ObjectFind(nqvVisualChart,id)<0) ObjectCreate(nqvVisualChart,id,OBJ_TREND,0,left,price,right,price);
   ObjectMove(nqvVisualChart,id,0,left,price);ObjectMove(nqvVisualChart,id,1,right,price);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(nqvVisualChart,id,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(nqvVisualChart,id,OBJPROP_STYLE,style);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_BACK,StringFind(key,"Broker ")!=0 && StringFind(key,"Replay ")!=0);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(nqvVisualChart,id,OBJPROP_TEXT,key);
   string lineLabel=key;
   if(StringFind(key,"Replay ")==0 || StringFind(key,"Broker ")==0)
      lineLabel=(StringFind(key,"Replay ")==0 ? "Replay entry line" : "Broker entry line");
   else if(StringFind(key," high")>0) lineLabel="Range high line";
   else if(StringFind(key," low")>0) lineLabel="Range low line";
   ObjectSetString(nqvVisualChart,id,OBJPROP_TOOLTIP,NQPFieldTip(lineLabel,StringFormat("%s | %.*f | %s to %s (broker time)",key,_Digits,price,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}

void NQPHistoryLine(string key,datetime left,double a,datetime right,double b,color ink)
{
   if(!NQPVisualDataEnabled() || right<=left || a<=0 || b<=0)return;
   string id=NQPVisualPrefix()+"HISTORY_"+key;
   if(ObjectFind(nqvVisualChart,id)<0)ObjectCreate(nqvVisualChart,id,OBJ_TREND,0,left,a,right,b);
   ObjectMove(nqvVisualChart,id,0,left,a);ObjectMove(nqvVisualChart,id,1,right,b);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(nqvVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_STYLE,STYLE_DOT);ObjectSetInteger(nqvVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(nqvVisualChart,id,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_RAY_RIGHT,false);ObjectSetInteger(nqvVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(nqvVisualChart,id,OBJPROP_TOOLTIP,NQPFieldTip("History line",key+StringFormat(" | %.*f to %.*f | %s to %s",_Digits,a,_Digits,b,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void NQPRangeBox(const NQPRangeView &range)
{
   string key="Range "+IntegerToString((long)range.day),id=NQPVisualPrefix()+key;
   if(!NQPVisualDataEnabled() || range.high<range.low || range.right<=range.left)return;
   if(ObjectFind(nqvVisualChart,id)<0)ObjectCreate(nqvVisualChart,id,OBJ_RECTANGLE,0,range.left,range.high,range.right,range.low);
   ObjectMove(nqvVisualChart,id,0,range.left,range.high);ObjectMove(nqvVisualChart,id,1,range.right,range.low);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_COLOR,C'25,35,45');
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_FILL,true);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_ZORDER,0);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(nqvVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   // Match NT8's bounded range-reference horizon; convert NY clock to broker time first.
   int clock=InpUseTriggerTime?InpTriggerTime:InpTradeUntil;
   datetime sessionEnd=NQPSessionTime(range.day,clock/10000*60+clock/100%100-60)+clock%100+(InpCloseAfterMin+2)*60;
   NQPLine(key+" high",range.high,C'214,218,224',STYLE_DOT,range.left,sessionEnd);
   NQPLine(key+" low",range.low,C'214,218,224',STYLE_DOT,range.left,sessionEnd);
}
// Read-only historical visualization. Never calls Open/CloseOwned or changes runtime state.
void NQPVisitReplayTick(NQPReplayTrade &t,const MqlTick &q,double atr,bool filters,double high,double low)
{
   datetime at=(datetime)(q.time_msc/1000);
   if(t.closed)return;
   double signal=nqTradeData?q.last:q.bid;
   double execution=t.side>0?q.bid:q.ask;
   if(t.filled && execution>0)
   {
      bool stop=t.side>0?execution<=t.stop:execution>=t.stop;
      bool target=t.side>0?execution>=t.target:execution<=t.target;
      if(stop || target)
      {
         t.closed=true;t.exited=at;
         t.exit=target?t.target:execution;
         return;
      }
   }
   if(!NQStrategyEvent(q.flags,nqTradeData))return;
   if(t.filled && t.timePending && execution>0)
   {t.closed=true;t.exited=at;t.exit=execution;return;}
   if(t.pending)
   {
      double entry=t.side>0?q.ask:q.bid;
      if(entry<=0)return;
      if(!NQPBracket(t.side,entry,t.stop,t.target)){t.pending=false;return;}
      t.pending=false;t.filled=true;t.entry=entry;t.entered=at;
      return;
   }
   if(t.filled)
   {
      if(InpUseTimeClose && at>=t.entered+InpCloseAfterMin*60)t.timePending=true;
      return;
   }
   if(t.decided || signal<=0)return;
   int clock=GetEtHHMMSS(at);
   bool window=InpUseTriggerTime?clock>=InpTriggerTime:clock>=InpRangeEnd && clock<=InpTradeUntil;
   if(!window)return;
   int side=signal>high?1:signal<low?-1:0;
   if(InpUseTriggerTime)t.decided=true;
   if(side==0 || !filters || atr<=0)return;
   double tick=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   if(tick<=0)return;
   t.side=side;t.decided=true;t.pending=true;
   t.stop=NQCrossing(signal-side*InpAtrSlMult*atr,tick,side<0);
   t.target=NQCrossing(signal+side*InpAtrTpMult*atr,tick,side>0);
}
MqlRates nqpTickReplayBars[];
NQTickMinuteState nqpTickReplayMinute;
datetime nqpTickReplayCursor=0,nqpTickReplayRetryAfter=0;
bool NQPReplayTickBars(const datetime now,MqlRates &bars[])
{
   datetime through=now-now%60;
   if(now<nqpTickReplayRetryAfter)return false;
   if(nqpTickReplayCursor==0)
   {
      nqpTickReplayCursor=NQTickHistoryAnchor(through);
      if(nqpTickReplayCursor==0){nqpTickReplayRetryAfter=now+1;return false;}
   }
   // Independent read-only cache, shared by the two historical setup slots.
   for(int budget=0;budget<4 && nqpTickReplayCursor<through;budget++)
   {
      datetime end=(datetime)MathMin((double)through,(double)nqpTickReplayCursor+3600);
      MqlRates completed[];
      if(!NQReadTickMinutes(nqpTickReplayCursor,end,nqpTickReplayMinute,completed))
      {nqpTickReplayRetryAfter=now+1;return false;}
      int n=ArraySize(nqpTickReplayBars),added=ArraySize(completed);
      if(added>0)
      {
         ArrayResize(nqpTickReplayBars,n+added,1024);ArrayCopy(nqpTickReplayBars,completed,n,0,added);
         if(ArraySize(nqpTickReplayBars)>10000)ArrayRemove(nqpTickReplayBars,0,ArraySize(nqpTickReplayBars)-10000);
      }
      nqpTickReplayCursor=end;
   }
   if(nqpTickReplayCursor<through)return false;
   ArrayCopy(bars,nqpTickReplayBars);
   return true;
}
void NQPReplaySetup(NQPReplayTrade &t,const NQPRangeView &range,datetime now)
{
   datetime trigger=NQPSessionTime(range.day,InpTriggerTime/10000*60+InpTriggerTime/100%100-60)+InpTriggerTime%100;
   datetime start=InpUseTriggerTime?trigger:range.left+NQRequiredRangeBars()*60;
   if(now<start || range.right<range.left+NQRequiredRangeBars()*60)return;
   datetime minute=now-now%60;
   if(t.finished || t.attempt==minute)return;
   t.attempt=minute;
   // The selected source matches the live engine; filter state stays local to this replay.
   MqlRates bars[];ArraySetAsSeries(bars,false);
   int count=0;
   if(InpUseTickHistory)
   {
      if(!NQPReplayTickBars(now,bars))
      {t.attempt=0;nqpReplayStatus="Historical visuals: tick-minute history warming or unavailable";return;}
      count=ArraySize(bars);
   }
   else count=CopyRates(_Symbol,PERIOD_M1,now,10000,bars);
   if(count<MathMax(InpAtrPeriod,InpAtrRegimeLen) || bars[0].time>=start)
   {nqpReplayStatus=InpUseTickHistory?"Historical visuals: tick-minute warmup unavailable":"Historical visuals: M1 warmup unavailable";return;}
   double rangeHigh=range.high,rangeLow=range.low;
   if(InpUseTickHistory)
   {
      int rangeBars=0;
      for(int i=0;i<count;i++)if(bars[i].time>=range.left && bars[i].time<range.left+NQRequiredRangeBars()*60)
      {
         rangeHigh=rangeBars==0?bars[i].high:MathMax(rangeHigh,bars[i].high);
         rangeLow=rangeBars==0?bars[i].low:MathMin(rangeLow,bars[i].low);rangeBars++;
      }
      if(rangeBars<NQRequiredRangeBars()){nqpReplayStatus="Historical visuals: tick opening range incomplete";return;}
   }
   NQPReplayTrade replay;ZeroMemory(replay);replay.day=range.day;replay.attempt=minute;
   double atr=0,longAtr=0,previous=0,sum=0,rvol=0;
   int n=0,index=0,volumeDay=0,head=0,used=0;
   double ring[];ArrayResize(ring,InpRvolLen);ArrayInitialize(ring,0.0);
   datetime end=(datetime)MathMin((double)now,(double)NQPSessionTime(range.day,15*60));
   bool ticksSeen=false;
   for(datetime chunk=start;chunk<=end && !replay.closed;chunk+=60)
   {
      MqlTick ticks[];
      ulong until=(ulong)MathMin((double)end*1000+999,(double)(chunk+60)*1000-1);
      int available=CopyTicksRange(_Symbol,ticks,COPY_TICKS_ALL,(ulong)chunk*1000,until);
      if(available<0){nqpReplayStatus="Historical visuals: ticks unavailable";return;}
      for(int k=0;k<available && !replay.closed;k++)
      {
         datetime at=(datetime)(ticks[k].time_msc/1000);ticksSeen=true;
         while(index<count && bars[index].time+60<=at)
         {
            int date=GetEtDateNum(bars[index].time);
            if(date!=volumeDay){volumeDay=date;head=used=0;sum=0;ArrayInitialize(ring,0.0);}
            double tr=bars[index].high-bars[index].low;
            if(n>0)tr=MathMax(tr,MathMax(MathAbs(bars[index].high-previous),MathAbs(bars[index].low-previous)));
            n++;atr=NQWilder(atr,tr,n,InpAtrPeriod);longAtr=NQWilder(longAtr,tr,n,InpAtrRegimeLen);
            previous=bars[index].close;
            double volume=(double)(nqTradeData?bars[index].real_volume:bars[index].tick_volume);
            sum-=ring[head];ring[head]=volume;sum+=volume;
            head=(head+1)%InpRvolLen;used=(int)MathMin(used+1,InpRvolLen);
            rvol=used==InpRvolLen && sum>0?volume*InpRvolLen/sum:0;
            index++;
         }
         bool filters=n>=MathMax(InpAtrPeriod,InpAtrRegimeLen) && atr>0 && longAtr>0;
         if(InpUseFilters)filters=filters && used>=InpRvolLen && rvol>=InpRvolMin && rvol<=InpRvolMax
            && atr/longAtr>=InpRegimeMin && atr/longAtr<=InpRegimeMax;
         NQPVisitReplayTick(replay,ticks[k],atr,filters,rangeHigh,rangeLow);
         if(replay.decided && !replay.pending && !replay.filled)break;
      }
      if(replay.decided && !replay.pending && !replay.filled)break;
   }
   if(!ticksSeen){nqpReplayStatus="Historical visuals: no tick history";return;}
   replay.finished=replay.closed || (replay.decided && !replay.pending && !replay.filled) || now>=NQPSessionTime(range.day,15*60);
   t=replay;
   if(!t.filled)nqpReplayStatus=t.decided?"Historical setup: no qualifying signal":"Historical setup: waiting for trigger";
}
void NQPPaintReplay(datetime now)
{
   if(!NQPVisualDataEnabled())return;
   nqpReplayStatus="";
   for(int slot=0;slot<ArraySize(nqpRangeViews);slot++)
   {
      NQPRangeView range=nqpRangeViews[slot];
      if(nqpReplayTrades[slot].day!=range.day){ZeroMemory(nqpReplayTrades[slot]);nqpReplayTrades[slot].day=range.day;}
      string tag="Replay "+IntegerToString((long)range.day);
      bool broker=false;
      for(int i=0;i<ArraySize(nqpBrokerView);i++)if(!nqpBrokerView[i].mixed && NQPDay(nqpBrokerView[i].entered)==range.day)broker=true;
      if(broker){ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+tag);continue;}
      NQPReplaySetup(nqpReplayTrades[slot],range,now);
      NQPReplayTrade t=nqpReplayTrades[slot];
      if(!t.filled)continue;
      datetime viewedThrough=(datetime)MathMin((double)now,(double)NQPSessionTime(range.day,15*60));
      datetime right=NQPExecutionRight(t.entered,t.closed?t.exited:0,viewedThrough);
      NQPTradeBox(tag+" risk",t.entered,right,t.entry,t.stop,C'55,57,68');
      NQPLine(tag+" entry",t.entry,C'214,218,224',STYLE_DASH,t.entered,right);
      if(t.closed && t.side*(t.exit-t.entry)>0)NQPTradeBox(tag+" profit",t.entered,right,t.entry,t.exit,C'22,55,120');
      NQPDrawFill(t.side,t.entered,t.entry,tag+" simulated entry");
      if(t.closed)NQPDrawFill(-t.side,t.exited,t.exit,tag+" simulated exit");
   }
}
bool NQPRangeBounds(const MqlRates &bars[],datetime left,datetime right,bool forming,double &high,double &low)
{
   int count=ArraySize(bars),expected=(int)((right-left)/60);
   if(count<=0 || count!=expected || (!forming && count!=NQRequiredRangeBars()))return false;
   high=bars[0].high;low=bars[0].low;
   for(int i=0;i<count;i++)
   {
      if(bars[i].time!=left+i*60)return false;
      high=MathMax(high,bars[i].high);low=MathMin(low,bars[i].low);
   }
   return true;
}
void NQPHistoricalSessions(datetime now)
{
   if(!NQPVisualDataEnabled() || !clockReady)return;
   datetime minute=now-now%60;
   if(nqpRangeCheckedMinute==minute)return;
   MqlRates tickBars[];
   if(InpUseTickHistory && !NQPReplayTickBars(now,tickBars))return;
   nqpRangeCheckedMinute=minute;
   datetime previous[2]={0,0};
   for(int i=0;i<ArraySize(nqpRangeViews);i++)previous[i]=nqpRangeViews[i].day;
   ArrayResize(nqpRangeViews,0);
   int startMinute=InpRangeStart/10000*60+InpRangeStart/100%100-60;
   int endMinute=InpRangeEnd/10000*60+InpRangeEnd/100%100-60;
   datetime today=NQPDay(now);
   // Fixed safety bound: stop as soon as two valid sessions have been found.
   // A contiguous forming current session counts as the newest displayed setup.
   for(int back=0;back<32 && ArraySize(nqpRangeViews)<2;back++)
   {
      datetime date=today-back*86400;
      datetime left=NQPSessionTime(date,startMinute)+InpRangeStart%100;
      datetime finish=NQPSessionTime(date,endMinute)+InpRangeEnd%100;
      datetime right=(datetime)MathMin((double)minute,(double)finish);
      if(left<=0 || right<=left)continue;
      MqlRates bars[];ArraySetAsSeries(bars,false);
      int count=0;
      if(InpUseTickHistory)
      {
         for(int i=0;i<ArraySize(tickBars);i++)if(tickBars[i].time>=left && tickBars[i].time<right)
         {ArrayResize(bars,count+1);bars[count++]=tickBars[i];}
      }
      else count=CopyRates(_Symbol,PERIOD_M1,left,right-1,bars);
      double high=0,low=0;
      if(count<=0 || !NQPRangeBounds(bars,left,right,date==today && right<finish,high,low))continue;
      int k=ArraySize(nqpRangeViews);ArrayResize(nqpRangeViews,k+1);
      nqpRangeViews[k].day=date;nqpRangeViews[k].left=left;nqpRangeViews[k].right=right;
      nqpRangeViews[k].high=high;nqpRangeViews[k].low=low;
   }
   bool changed=false;
   for(int i=0;i<2;i++)if(previous[i]!=(i<ArraySize(nqpRangeViews)?nqpRangeViews[i].day:0))changed=true;
   if(changed)
   {
      ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Range ");
      ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Replay ");
      nqpBrokerVisualDirty=true;
      if(ArraySize(nqpRangeViews)==0)
      {
         ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Broker ");
         ObjectsDeleteAll(nqvVisualChart,NQPVisualPrefix()+"Deal ");
         ArrayResize(nqpBrokerView,0);
      }
   }
   for(int i=0;i<ArraySize(nqpRangeViews);i++)NQPRangeBox(nqpRangeViews[i]);
   ChartRedraw(nqvVisualChart);
}
void NQPDraw()
{
   if(!NQPVisualEnabled())return;
string fault=NQPVisualFault();
   if(fault!="")
   {
      datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
      NQPPanelRows(now,fault,0,0);
      ChartRedraw(nqvVisualChart);return;
   }
   NQPHistoricalSessions(TimeCurrent());
   if(!NQPVisualEnabled()) return;
   string p=NQPVisualPrefix();
   if(dayValid && day==NQPVisualDay(TimeCurrent()))
   {

      if(rangeReady)
      {
         ObjectDelete(nqvVisualChart,p+"Opening range high");
         ObjectDelete(nqvVisualChart,p+"Opening range low");




      }
   }
   string state=virtualActive ? "Synthetic first trade: waiting for TP / SL" : "Waiting for NQ trigger snapshot";
   if(virtualActive || nqpVirtualExitTime>virtualStart)
   {
      datetime end=virtualActive?NQPSessionTime(day)+NQPSessionCutoff(NQPSessionTime(day))*60:nqpVirtualExitTime;
      NQPLine("Synthetic entry",virtualStop+StopPoints,clrSlateGray,STYLE_DASH,virtualStart,end);
      NQPLine("Synthetic SL",virtualStop,clrTomato,STYLE_DASH,virtualStart,end);
      NQPLine("Synthetic TP",virtualTarget,clrLimeGreen,STYLE_DASH,virtualStart,end);
   }
   else {ObjectDelete(nqvVisualChart,p+"Synthetic entry");ObjectDelete(nqvVisualChart,p+"Synthetic SL");ObjectDelete(nqvVisualChart,p+"Synthetic TP");}
   if(OwnPosition())
   {
      state="Broker position protected";
      NQPRememberBracket(PositionGetDouble(POSITION_PRICE_OPEN),PositionGetDouble(POSITION_SL),PositionGetDouble(POSITION_TP));
      NQPLine("Entry",PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT);
      NQPLine("Stop",PositionGetDouble(POSITION_SL),clrTomato);
      NQPLine("Target",PositionGetDouble(POSITION_TP),clrLimeGreen);
   }
   else {ObjectDelete(nqvVisualChart,p+"Entry");ObjectDelete(nqvVisualChart,p+"Stop");ObjectDelete(nqvVisualChart,p+"Target");}
   if(!OwnPosition() && nqvLastEntry>0 && NQPSetupContains(nqvLastBracketTime))
   {
      NQPLine("Last entry (reference)",nqvLastEntry,clrWhite,STYLE_DOT);
      NQPLine("Last stop (reference)",nqvLastStop,clrTomato,STYLE_DASH);
      NQPLine("Last target (reference)",nqvLastTarget,clrLimeGreen,STYLE_DASH);
   }
   else
   {
      ObjectDelete(nqvVisualChart,p+"Last entry (reference)");ObjectDelete(nqvVisualChart,p+"Last stop (reference)");ObjectDelete(nqvVisualChart,p+"Last target (reference)");
   }
   double a[];ArraySetAsSeries(a,true);double adx=0;
   if(CopyBuffer(adxHandle,0,1,1,a)==1) adx=a[0];
   if(!dayValid) state="Waiting for session history / indicators";
   if(day!=NQPVisualDay(TimeCurrent()) || (!dayValid && NQPMinute(TimeCurrent())<1)) state="Session forming | waiting for completed source data";
   if(!MQLInfoInteger(MQL_TESTER) && !runtimeHistoryReady) state="Loading history | new entries blocked | protection active";
   if(!EnableTrading) state="New trades disabled | existing trades remain protected";
   datetime clock=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   if(!clockReady) state="Loading clock history | waiting for a verified session anchor";
   if(runtimeRecoveryHold) state="Recovery needs attention | broker SL/TP retained";
   if(runtimeCloseAttention) state="Close unconfirmed | no duplicate request";
   if(runtimeCloseRejected) state="Close rejected | retry paused";
   double nub=dayValid && day==NQPVisualDay(clock) ? midnight+NoiseFraction*averageATR : 0;
   string level=NQPVisualPrefix()+"Noise Up Barrier (NUB)";
   if(nub<=0 && ObjectFind(nqvVisualChart,level)>=0
      && (datetime)ObjectGetInteger(nqvVisualChart,level,OBJPROP_TIME,0)==NQPSessionTime(NQPVisualDay(clock)))
      nub=ObjectGetDouble(nqvVisualChart,level,OBJPROP_PRICE,0);
   NQPPaintBrokerTrades(clock);
   NQPPaintReplay(clock);
   if(nqpReplayStatus!="" && !OwnPosition())state=nqpReplayStatus;
   NQPPanelRows(clock,state,adx,nub);
   static datetime fittedBar=0;
   static double fittedStop=0,fittedTarget=0;
   datetime currentBar=iTime(_Symbol,sourceTF,0);
   double fitStop=virtualActive ? virtualStop : nqvLastStop,fitTarget=virtualActive ? virtualTarget : nqvLastTarget;
   if(currentBar>0 && (currentBar!=fittedBar || fitStop!=fittedStop || fitTarget!=fittedTarget))
   {
      NQPVisualFit();fittedBar=currentBar;fittedStop=fitStop;fittedTarget=fitTarget;
   }
   ChartRedraw(nqvVisualChart);
}
void NQPRefreshLiveVisuals(datetime now)
{ /* Portfolio timer retains broker-trade and panel refresh; signal state owns range levels. */ }

#endif