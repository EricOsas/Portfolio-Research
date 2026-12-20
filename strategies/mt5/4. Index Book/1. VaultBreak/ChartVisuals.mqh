#ifndef VB_STRATEGY_VISUALS
#define VB_STRATEGY_VISUALS
long gtVisualChart=0;
int gtPane=INVALID_HANDLE;
string gtPaneName="";
double gtLastEntry=0,gtLastStop=0,gtLastTarget=0;
datetime gtLastBracketTime=0;
void VBRememberBracket(double entry,double stop,double target){gtLastEntry=entry;gtLastStop=stop;gtLastTarget=target;gtLastBracketTime=ownedEntryTime>0 ? ownedEntryTime : TimeCurrent();}
void VBVisualFit(datetime reference=0)
{
   // Framing is the trader's: zoom, scroll and price scale are left exactly where they were set.
   // Only our own objects are repainted.
   ChartRedraw(gtVisualChart);
}
string VBVisualPrefix(){return "VB_"+IntegerToString((long)Magic)+"_";}
datetime VBVisualDay(datetime now){return VBDay(now);}
bool VBVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
bool gtVisualSuspended=false;
string VBVisualFault()
{
   bool tester=MQLInfoInteger(MQL_TESTER);
   if(!tester && !TerminalInfoInteger(TERMINAL_CONNECTED))return "Disconnected | waiting for server";
   if(!tester && !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))return "Terminal trading disabled";
   if(!tester && !MQLInfoInteger(MQL_TRADE_ALLOWED))return "EA trading permission disabled";
   if(!tester && !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))return "Server account trading disabled";
   if(!tester && !VBRuntimeAccountContextValid())return "Account context changed | trading blocked";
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
bool VBVisualDataEnabled(){return VBVisualEnabled() && VBVisualFault()=="";}
void VBVisualSuspend(bool blocked)
{
   if(blocked==gtVisualSuspended)return;
   gtVisualSuspended=blocked;
   // Preserve chart history for restoration; touch only this EA's own namespace.
   string prefix=VBVisualPrefix(),panel=VBPanelPrefix();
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
void VBInitVisual()
{
   if(!VBVisualEnabled()) return;
   string oldRows[]={"Title","Clock","Metrics","State"};
   for(int i=0;i<ArraySize(oldRows);i++)ObjectDelete(gtVisualChart,VBVisualPrefix()+oldRows[i]);
   ChartSetInteger(gtVisualChart,CHART_EVENT_OBJECT_CREATE,true);

   // Rebuild the curve at the new view's resolution; retain the other owned levels.
   ObjectsDeleteAll(gtVisualChart,VBVisualPrefix()+"VWAP_");
   // Remove only objects owned by this EA under its former object namespace.
   ObjectsDeleteAll(gtVisualChart,"GT_"+IntegerToString((long)Magic)+"_");
   // Repair retained owned drawings from builds that used the foreground layer.
   for(int i=ObjectsTotal(gtVisualChart,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(gtVisualChart,i,-1,-1);
      if(StringFind(name,VBVisualPrefix())==0 && StringFind(name,VBPanelPrefix())!=0)
      {
         ObjectSetInteger(gtVisualChart,name,OBJPROP_BACK,true);
         if(ObjectGetInteger(gtVisualChart,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         {ObjectSetInteger(gtVisualChart,name,OBJPROP_FILL,false);ObjectSetInteger(gtVisualChart,name,OBJPROP_WIDTH,1);}
      }
   }
   }

//+------------------------------------------------------------------+
//| Panel v2: theme, display clock, measurement and chrome           |
//| Presentation only: never changes a signal, an order or a risk.    |
//+------------------------------------------------------------------+
string VBPanelPrefix(){return VBVisualPrefix()+"PANEL_";}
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
long VBInkW[128],VBInkH[128];
int  VBInkRight=0,VBInkBottom=0;
int VBInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void VBInkSweep(const string prefix)
{
   VBInkRight=0; VBInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=VBInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){VBInkW[slot]=w;VBInkH[slot]=h;} else {w=VBInkW[slot];h=VBInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>VBInkRight) VBInkRight=(int)(x+w);
      if(y+h>VBInkBottom) VBInkBottom=(int)(y+h);
   }
}
int VBPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=VBInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){VBInkW[slot]=w;VBInkH[slot]=h;} else {w=VBInkW[slot];h=VBInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string VBMono(){return "Consolas";}
double vbPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int VBS(int px){return PanelDpi((int)MathRound(px*vbPanelScale));}
int VBTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int VBPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string VBSeen[];
int vbSeenN=0;
string VBRowName(string key)
{
   string n=VBPanelPrefix()+"Row_"+key;
   if(vbSeenN>=ArraySize(VBSeen)) ArrayResize(VBSeen,vbSeenN+64);
   VBSeen[vbSeenN++]=n;
   return n;
}
void VBLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=VBRowName(key);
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
void VBRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=VBRowName(key);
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
void VBSweepRows()
{
   string pfxRow=VBPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<vbSeenN;s++) if(VBSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime VBSundayOfMonth(int year,int month,int nth)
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
bool VBEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=VBSundayOfMonth(d.year,3,-1)+3600;
   datetime end=VBSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool VBSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=VBSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=VBSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string VBPanelTzName(ENUM_PANEL_TZ tz)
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
bool VBPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=VBEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=VBEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=VBSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string VBNyClock(datetime serverNow)
{
   datetime ny=VBNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void VBPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=VBPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=VBNyClock(serverNow); tip=VaultFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=VaultFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !VBPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=VaultFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=VaultFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int VBBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0 || StringFind(u,"REJECT")>=0 || StringFind(u,"UNCONFIRMED")>=0 ||
      StringFind(u,"RECOVERY")>=0 || StringFind(u,"BLOCKED")>=0 || StringFind(u,"ERROR")>=0 ||
      StringFind(u,"DISABLED")>=0 || StringFind(u,"UNAVAILABLE")>=0) return 0;
   if(StringFind(u,"PROTECTED")>=0) return 2;
   return 1;
}
string VBBadgeText(string s)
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
string VBMoney(double v,bool sign)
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

string VaultFieldMeaning(string field)
{
   if(field=="Panel clock")       return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="Server")                        return "Broker server clock time used for session timestamps.";
   if(field=="New York")                      return "Current New York time used to anchor the Vault Break session.";
   if(field=="Central")                       return "Current Central time used to anchor the session and VWAP.";
   if(field=="Noise band")                    return "Average ATR-based session noise band; the strategy trades outside it.";
   if(field=="Session open")                  return "Session opening price anchored at the start of the trading day.";
   if(field=="VWAP")                          return "Running midnight Central VWAP for the current session.";
   if(field=="Trades")                        return "Number of entries taken today versus the daily entry cap.";
   if(field=="Position")                      return "Whether this EA currently owns an open Vault Break position.";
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
   if(field=="Last entry (reference)")        return "Reference entry price of the most recent resolved or open bracket.";
   if(field=="Last stop (reference)")         return "Reference stop price of the most recent resolved or open bracket.";
   if(field=="Last target (reference)")       return "Reference target price of the most recent resolved or open bracket.";
   if(StringFind(field,"Synthetic")==0)       return "Simulated chart-only trade level when the broker did not fill the signal.";
   return "Vault Break dashboard value. Current value is shown to the right.";
}
string VaultFieldTip(string field,string value)
{
   return field + ": " + VaultFieldMeaning(field) + "\nCurrent: " + value;
}
string VaultTitleTip(bool collapsed)
{
   return "Vault Break dashboard: Central session levels, daily trades, cost and sizing controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string VaultToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool vbPanelCollapsed=false,vbPanelAutoCollapsed=false,vbPanelRestack=false;
void VBChromeFrame(int x,int y,int w,int h)
{
   VBRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   VBRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   VBRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   VBRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   VBRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void VBChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=VBPanelPrefix()+"Row_PanelToggle";
   VBLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,VaultTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,VaultToggleTip(shownCollapsed,vbPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(vbSeenN>=ArraySize(VBSeen)) ArrayResize(VBSeen,vbSeenN+64);
   VBSeen[vbSeenN++]=btn;
}
void VBDrawCollapsed(int x,int y,string header,int titleW)
{
   VBChromeFrame(x,y,titleW,HH);
   VBChromeTitle(x,y,titleW,header,true);
   VBInkSweep(VBPanelPrefix());
   int painted=VBPaintedW(VBPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         VBChromeFrame(x,y,titleW,HH);
         VBChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void VBPanelRows(datetime clock,string state,double adx,double nub)
{
   if(vbPanelRestack){vbPanelRestack=false;ObjectsDeleteAll(0,VBPanelPrefix());}
   if(!VBVisualEnabled()) return;
   PanelThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="Vault Break"+" | "+_Symbol;
   string mono=VBMono();
   int titleW=VBTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   vbSeenN=0;

   if(vbPanelCollapsed)
   {
      vbPanelAutoCollapsed=false;
      VBDrawCollapsed(PX,PY,header,titleW);
      VBSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   cap[rn]="New York"; val[rn]=clockReady?TimeToString(VBNewYork(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York"; rn++;
   cap[rn]="Central"; val[rn]=clockReady?TimeToString(VBCentral(clock),TIME_SECONDS):"Loading..."; ink[rn]=CLR_TEXT_MUTED; tf[rn]="Central"; rn++;
   cap[rn]="Noise band"; val[rn]=nub>0?DoubleToString(nub,3):"--"; ink[rn]=CLR_TEXT_POS; tf[rn]="Noise band"; rn++;
   cap[rn]="Session open"; val[rn]=midnight>0?DoubleToString(midnight,2):"--"; ink[rn]=CLR_TEXT_NEG; tf[rn]="Session open"; rn++;
   cap[rn]="VWAP"; val[rn]=vwap>0?DoubleToString(vwap,2):"--"; ink[rn]=CLR_TEXT_MUTED; tf[rn]="VWAP"; rn++;
   cap[rn]="Trades"; val[rn]=IntegerToString(entries)+"/3"; ink[rn]=CLR_TEXT_POS; tf[rn]="Trades"; rn++;
   cap[rn]="Position"; val[rn]=OwnPosition()?"Long":"Flat"; ink[rn]=CLR_TEXT_POS; tf[rn]="Position"; rn++;
   cap[rn]="Cost/lot"; val[rn]=VBMoney(VBCommissionEstimate(),false)+" | slip "+IntegerToString(SlippagePoints)+"p"; ink[rn]=CLR_TEXT_CELL; tf[rn]="Cost/lot"; rn++;
   cap[rn]="Bracket"; val[rn]="SL 60 / TP 40"; ink[rn]=CLR_TEXT_TITLE; tf[rn]="Bracket"; rn++;
   cap[rn]="Sizing"; val[rn]=VBSizingLabel(); ink[rn]=CLR_TEXT_TITLE; tf[rn]="Sizing"; rn++;
   cap[rn]="Status"; val[rn]=state; ink[rn]=CLR_TEXT_BODY; tf[rn]="Status"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   VBPanelClock(clock,clockCap,clockVal,clockTip);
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
   int bi=VBBadgeIndex(statusText);
   string badgeText=VBBadgeText(statusText);
   string badgeTip=VaultFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=VBS(12),kvGap=VBS(8),bdgPad=VBS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      vbPanelScale=bodyFont/9.0;
      padX=(tier==0)?VBS(12):VBS(8);
      kvGap=(tier==0)?VBS(8):VBS(6);
      bdgPad=(tier==0)?VBS(16):VBS(10);
      stacked=(tier>=3);
      int badgeW=VBTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,VBTextWidthF(clockCap,fs,mono)+kvGap+VBTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+VBS(12)+VBTextWidthF(clockCap,fs,mono)+VBS(6)+VBTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=VBTextWidthF(cap[i],fs,mono),vw=VBTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?VBS(12):VBS(8);
   int kvGapf=(fitTier==0)?VBS(8):VBS(6);
   int bdgPadf=(fitTier==0)?VBS(16):VBS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:VBTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(VBTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(VBTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && VBTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   vbPanelAutoCollapsed=!(fitsW && fitsH);
   if(vbPanelAutoCollapsed)
   {
      VBDrawCollapsed(PX,PY,header,titleW);
      VBSweepRows();
      ChartRedraw(0);
      return;
   }

   VBChromeFrame(PX,PY,panelW,panelH);
   VBChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=VBTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   VBRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   VBLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+VBPanelTextH(fs))/2;
      int clockW=VBTextWidthF(clockShow,fs,mono);
      VBLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      VBLabelAt("clockK",rightX-clockW-VBS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      VBLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      VBLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   VBRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=VaultFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         VBLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            VBLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) VBLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            VBLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   VBRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   VBSweepRows();
   ChartRedraw(0);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!VBVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,VBVisualPrefix())!=0)
   {vbPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {VBDraw();ChartRedraw(gtVisualChart);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==VBPanelPrefix()+"Row_PanelToggle")
   {
      ObjectSetInteger(gtVisualChart,sparam,OBJPROP_STATE,false);
      if(vbPanelCollapsed){vbPanelCollapsed=false;vbPanelAutoCollapsed=false;}
      else if(vbPanelAutoCollapsed)return;
      else vbPanelCollapsed=true;
      VBDraw();ChartRedraw(gtVisualChart);
   }
}


datetime VBHistoryFloor=0,VBHistoryRendered=0;
bool vbBrokerVisualDirty=true;
bool vbBrokerVisualInitialized=false;
datetime vbVirtualExitTime=0;
struct VBBrokerView
{
   ulong id;int side;datetime entered,exited;double entryValue,volume,exitValue,exitVolume,stop;bool mixed;
};
VBBrokerView vbBrokerView[];
void VBTradeBox(string key,datetime left,datetime right,double entry,double edge,color ink)
{
   if(!VBVisualDataEnabled())return;
   string id=VBVisualPrefix()+key;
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
   string keyTip=VaultFieldTip(keyName,StringFormat("%s | entry %.*f | edge %.*f | %s to %s",key,_Digits,entry,_Digits,edge,TimeToString(left,TIME_MINUTES),TimeToString(right,TIME_MINUTES)));
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,keyTip);
}
void VBPaintBrokerTrades(datetime now)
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
      ObjectsDeleteAll(gtVisualChart,VBVisualPrefix()+"Entry_");
      ObjectsDeleteAll(gtVisualChart,VBVisualPrefix()+"Exit_");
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
         if(!owned || at<VBHistoryFloor || (type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL))continue;
         VBDrawFill(type==DEAL_TYPE_BUY?1:-1,at,HistoryDealGetDouble(deal,DEAL_PRICE),"Deal "+IntegerToString((long)deal));
      }
      vbBrokerVisualDirty=false;
   }
   for(int i=0;i<ArraySize(vbBrokerView);i++)
   {
      if(vbBrokerView[i].volume<=0 || vbBrokerView[i].mixed)continue;
      double entry=vbBrokerView[i].entryValue/vbBrokerView[i].volume;
      bool closed=vbBrokerView[i].exitVolume>=vbBrokerView[i].volume-1e-8;
      if(closed && (!rebuild || vbBrokerView[i].exited<VBHistoryFloor))continue;
      datetime right=closed?vbBrokerView[i].exited:(datetime)MathMax((double)now,(double)(vbBrokerView[i].entered+3*PeriodSeconds(_Period)));
      double exit=closed?vbBrokerView[i].exitValue/vbBrokerView[i].exitVolume:0;
      double stop=vbBrokerView[i].stop>0?vbBrokerView[i].stop:0;
      // Keep original order SL as risk geometry; an exit fill is not the initial stop.
      string tag="Broker "+IntegerToString((long)vbBrokerView[i].id);
      if(stop>0)VBTradeBox(tag+" risk",vbBrokerView[i].entered,right,entry,stop,C'55,57,68');
      VBLine(tag+" entry",entry,C'214,218,224',STYLE_SOLID,vbBrokerView[i].entered,right);
      if(closed && vbBrokerView[i].side*(exit-entry)>0)VBTradeBox(tag+" profit",vbBrokerView[i].entered,right,entry,exit,C'22,55,120');
      // Per-deal arrows above are authoritative; averages only define the position box.
   }
}

void VBDrawFill(int side,datetime time,double price,string label)
{
   if(!VBVisualDataEnabled()) return;
   string id=VBVisualPrefix()+label+"_"+IntegerToString((long)time);
   ObjectCreate(gtVisualChart,id,side==1 ? OBJ_ARROW_BUY : OBJ_ARROW_SELL,0,time,price);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VaultFieldTip("Fill marker",(side==1 ? "Buy" : "Sell")+" "+label+" @ "+DoubleToString(price,_Digits)+" | "+TimeToString(time,TIME_DATE|TIME_SECONDS)));
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
}
void VBLine(string key,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID,datetime left=0,datetime right=0)
{
   if(!VBVisualDataEnabled())return;
   string id=VBVisualPrefix()+key;
   if(left==0)
   {
      left=VBSessionTime(day);
      if(StringFind(key,"Opening range")==0) left+=510*60;
      else if(StringFind(key,"Overnight")==0 || StringFind(key,"Bias")==0)
         left-=(OvernightStart==23 ? 3600 : 0);
      else if(StringFind(key,"Synthetic")==0) left=virtualStart;
      else if(key=="Entry" || key=="Stop" || key=="Target")
         left=ownedEntryTime>0 ? ownedEntryTime : (datetime)PositionGetInteger(POSITION_TIME);
      else if(StringFind(key,"Last ")==0) left=gtLastBracketTime;
   }
   if(right==0) right=VBSessionTime(day)+VBSessionCutoff(VBSessionTime(day),(int)Model)*60;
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
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VaultFieldTip(key,StringFormat("%.*f | %s to %s (broker time)",_Digits,price,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}

void VBHistoryLine(string key,datetime left,double a,datetime right,double b,color ink)
{
   if(!VBVisualDataEnabled() || right<=left || a<=0 || b<=0)return;
   string id=VBVisualPrefix()+"HISTORY_"+key;
   if(ObjectFind(gtVisualChart,id)<0)ObjectCreate(gtVisualChart,id,OBJ_TREND,0,left,a,right,b);
   ObjectMove(gtVisualChart,id,0,left,a);ObjectMove(gtVisualChart,id,1,right,b);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,ink);ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,1);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_STYLE,STYLE_DOT);ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_RIGHT,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VaultFieldTip("History line",key+StringFormat(" | %.*f to %.*f | %s to %s",_Digits,a,_Digits,b,TimeToString(left,TIME_DATE|TIME_MINUTES),TimeToString(right,TIME_MINUTES))));
}
void VBHistoricalSessions(datetime now)
{
   if(!VBVisualDataEnabled() || MQLInfoInteger(MQL_TESTER))return;
   datetime today=VBVisualDay(now);static datetime retry=0;
   if(VBHistoryRendered==today || now<retry)return;
   retry=now+60;
   MqlRates b[];ArraySetAsSeries(b,false);
   int count=CopyRates(_Symbol,PERIOD_M1,now-14*86400,now-60,b);
   if(count<=0 || !SeriesInfoInteger(_Symbol,PERIOD_M1,SERIES_SYNCHRONIZED))return;
   datetime dates[3];int found=0;datetime last=0;
   for(int i=count-1;i>=0 && found<3;i--){
      datetime key=VBVisualDay(b[i].time);
      datetime ny=VBNewYork(VBSessionTime(key));MqlDateTime d;TimeToStruct(ny,d);
      if(d.day_of_week==0 || d.day_of_week==6)continue;
      if(key==last)continue;last=key;dates[found++]=key;
   }
   if(found==0)return;
   bool complete=found==3;
   VBHistoryFloor=VBSessionTime(dates[found-1]);
   ObjectsDeleteAll(gtVisualChart,VBVisualPrefix()+"HISTORY_");
   for(int n=found-1;n>=0;n--){
      datetime sd=dates[n],anchor=VBSessionTime(sd);
      if(sd==today)continue;
      datetime right=anchor+VBSessionCutoff(anchor,(int)Model)*60;
      string tag=IntegerToString((long)sd)+"_";
      double pv=0,vol=0,prior=0,hi=-DBL_MAX,lo=DBL_MAX,op=0,nh=-DBL_MAX,nl=DBL_MAX;
      datetime priorTime=0,segment=0,segmentLeft=0;double segmentValue=0;int opened=0;
      int seconds=MathMax(60,PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(gtVisualChart)));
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
            VBHistoryLine(tag+"VWAP_"+IntegerToString((long)slot),segmentLeft,segmentValue,t+60,value,clrDeepSkyBlue);
         }
         priorTime=t;prior=value;
      }
      
      if(opened!=openingLength || op<=0)complete=false;
      if(opened==openingLength && op>0 ){
         VBHistoryLine(tag+"Session Opening Price (SOP)",anchor,op,right,op,clrSilver);
         double mean=0;if(VBSessionATRMean(sd,mean,true))VBHistoryLine(tag+"Noise Up Barrier (NUB)",anchor,op+NoiseFraction*mean,right,op+NoiseFraction*mean,clrOrange);
         else complete=false;
      }
   }
   if(complete)VBHistoryRendered=today;
   vbBrokerVisualDirty=true;
}
void VBDraw()
{
   if(!VBVisualEnabled())return;
   string fault=VBVisualFault();
   VBVisualSuspend(fault!="");
   if(fault!="")
   {
      datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
      VBPanelRows(now,fault,0,0);
      ChartRedraw(gtVisualChart);return;
   }
   VBHistoricalSessions(TimeCurrent());
   if(!VBVisualEnabled()) return;
   string p=VBVisualPrefix();
   if(dayValid && day==VBVisualDay(TimeCurrent()))
   {
      VBLine("Session Opening Price (SOP)",midnight,clrSilver,STYLE_DOT);
      if(Model==VaultBreak) VBLine("Noise Up Barrier (NUB)",midnight+NoiseFraction*averageATR,clrOrange,STYLE_DOT);
      else if(rangeReady)
      {
         VBLine("Opening range high",orHigh,clrOrange,STYLE_DOT);
         VBLine("Opening range low",orLow,clrOrange,STYLE_DOT);
         VBLine("Overnight high",overnightHigh,clrDeepSkyBlue,STYLE_DOT);
         VBLine("Overnight low",overnightLow,clrDeepSkyBlue,STYLE_DOT);
         VBLine("Bias upper third",overnightLow+2*(overnightHigh-overnightLow)/3,clrSlateGray,STYLE_DOT);
         VBLine("Bias lower third",overnightLow+(overnightHigh-overnightLow)/3,clrSlateGray,STYLE_DOT);
      }
      ObjectDelete(gtVisualChart,p+"VWAP current"); // The VWAP is its bounded curve, never a horizontal ray.
   }
   string state=virtualActive ? "Synthetic first trade: waiting for TP / SL" : "Waiting for a fresh closed-bar signal";
   if(virtualActive || vbVirtualExitTime>virtualStart)
   {
      datetime end=virtualActive?VBSessionTime(day)+VBSessionCutoff(VBSessionTime(day),(int)Model)*60:vbVirtualExitTime;
      VBLine("Synthetic entry",virtualStop+StopPoints,clrSlateGray,STYLE_DASH,virtualStart,end);
      VBLine("Synthetic SL",virtualStop,clrTomato,STYLE_DASH,virtualStart,end);
      VBLine("Synthetic TP",virtualTarget,clrLimeGreen,STYLE_DASH,virtualStart,end);
   }
   else {ObjectDelete(gtVisualChart,p+"Synthetic entry");ObjectDelete(gtVisualChart,p+"Synthetic SL");ObjectDelete(gtVisualChart,p+"Synthetic TP");}
   if(OwnPosition())
   {
      state="Broker position protected";
      VBRememberBracket(PositionGetDouble(POSITION_PRICE_OPEN),PositionGetDouble(POSITION_SL),PositionGetDouble(POSITION_TP));
      VBLine("Entry",PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT);
      VBLine("Stop",PositionGetDouble(POSITION_SL),clrTomato);
      VBLine("Target",PositionGetDouble(POSITION_TP),clrLimeGreen);
   }
   else {ObjectDelete(gtVisualChart,p+"Entry");ObjectDelete(gtVisualChart,p+"Stop");ObjectDelete(gtVisualChart,p+"Target");}
   if(!OwnPosition() && gtLastEntry>0)
   {
      VBLine("Last entry (reference)",gtLastEntry,clrWhite,STYLE_DOT);
      VBLine("Last stop (reference)",gtLastStop,clrTomato,STYLE_DASH);
      VBLine("Last target (reference)",gtLastTarget,clrLimeGreen,STYLE_DASH);
   }
   else
   {
      ObjectDelete(gtVisualChart,p+"Last entry (reference)");ObjectDelete(gtVisualChart,p+"Last stop (reference)");ObjectDelete(gtVisualChart,p+"Last target (reference)");
   }
   double a[];ArraySetAsSeries(a,true);double adx=0;
   if(CopyBuffer(adxHandle,0,1,1,a)==1) adx=a[0];
   if(!dayValid) state="Waiting for session history / indicators";
   if(day!=VBVisualDay(TimeCurrent()) || (!dayValid && VBMinute(TimeCurrent())<1)) state="Session forming | waiting for completed source data";
   if(!MQLInfoInteger(MQL_TESTER) && !runtimeHistoryReady) state="Loading history | new entries blocked | protection active";
   if(!EnableTrading) state="New trades disabled | existing trades remain protected";
   datetime clock=MQLInfoInteger(MQL_TESTER) ? TimeCurrent() : TimeTradeServer();
   if(!clockReady) state="Loading clock history | waiting for a verified session anchor";
   if(runtimeRecoveryHold) state="Recovery needs attention | broker SL/TP retained";
   if(runtimeCloseAttention) state="Close unconfirmed | no duplicate request";
   if(runtimeCloseRejected) state="Close rejected | retry paused";
   double nub=dayValid && day==VBVisualDay(clock) ? midnight+NoiseFraction*averageATR : 0;
   string level=VBVisualPrefix()+"Noise Up Barrier (NUB)";
   if(nub<=0 && ObjectFind(gtVisualChart,level)>=0
      && (datetime)ObjectGetInteger(gtVisualChart,level,OBJPROP_TIME,0)==VBSessionTime(VBVisualDay(clock)))
      nub=ObjectGetDouble(gtVisualChart,level,OBJPROP_PRICE,0);
   VBPaintBrokerTrades(clock);
   VBPanelRows(clock,state,adx,nub);
   static datetime fittedBar=0;static double fittedStop=0,fittedTarget=0;
   datetime currentBar=iTime(_Symbol,sourceTF,0);
   double fitStop=virtualActive ? virtualStop : gtLastStop,fitTarget=virtualActive ? virtualTarget : gtLastTarget;
   if(currentBar>0 && (currentBar!=fittedBar || fitStop!=fittedStop || fitTarget!=fittedTarget))
   {
      VBVisualFit();fittedBar=currentBar;fittedStop=fitStop;fittedTarget=fitTarget;
   }
   ChartRedraw(gtVisualChart);
}
void VBDrawVWAP(datetime t,double value)
{
   if(!VBVisualDataEnabled() || value<=0) return;
   static datetime previous=0;static double old=0;
   static datetime segment=0,left=0;static double leftValue=0;
   int seconds=MathMax(60,PeriodSeconds((ENUM_TIMEFRAMES)ChartPeriod(gtVisualChart)));
   // Each completed M1 value remains the endpoint. A viewed-bar boundary ends
   // the previous segment, so dotted strokes span pixels rather than subpixels.
   datetime end=(datetime)(((long)t-1)/seconds*seconds+seconds);
   if(previous>0 && (t<=previous || VBDay(previous)!=VBDay(t)))
   {previous=0;segment=0;left=0;old=0;leftValue=0;}
   if(previous>0 && VBDay(previous)==VBDay(t) && t>previous)
   {
      if(segment!=end){segment=end;left=previous;leftValue=old;}
      string id=VBVisualPrefix()+"VWAP_"+IntegerToString((long)segment);
      if(ObjectFind(gtVisualChart,id)<0) ObjectCreate(gtVisualChart,id,OBJ_TREND,0,left,leftValue,t,value);
      ObjectMove(gtVisualChart,id,0,left,leftValue);ObjectMove(gtVisualChart,id,1,t,value);
      ObjectSetInteger(gtVisualChart,id,OBJPROP_COLOR,clrDeepSkyBlue);
      ObjectSetInteger(gtVisualChart,id,OBJPROP_BACK,true);
      ObjectSetInteger(gtVisualChart,id,OBJPROP_STYLE,STYLE_DOT);
      ObjectSetInteger(gtVisualChart,id,OBJPROP_WIDTH,1);
      ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_RAY_RIGHT,false);ObjectSetInteger(gtVisualChart,id,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(gtVisualChart,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      ObjectSetString(gtVisualChart,id,OBJPROP_TOOLTIP,VaultFieldTip("VWAP",TimeToString(t,TIME_DATE|TIME_MINUTES)+" | "+DoubleToString(value,_Digits)));
   }
   previous=t;old=value;
}
void VBRefreshLiveVisuals(datetime now)
{
   if(MQLInfoInteger(MQL_TESTER) || !VBVisualEnabled() || !VBRuntimeHistoryReady()) return;
   datetime visualDay=VBVisualDay(now);
   if(dayValid && day==visualDay) return;
   static datetime refreshed=0,previousDay=0;
   datetime minute=(datetime)((long)now/60*60);
   if(minute==refreshed) return;
   datetime anchor=VBSessionTime(visualDay);
   if(minute<=anchor) return; // No completed M1 bar in this session yet.
   datetime right=anchor+VBSessionCutoff(anchor,(int)Model)*60;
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
      VBLine("Session Opening Price (SOP)",sessionOpen,clrSilver,STYLE_DOT,anchor,right);
      double mean=0;
      if(VBSessionATRMean(visualDay,mean))
      {
         VBLine("Noise Up Barrier (NUB)",sessionOpen+NoiseFraction*mean,clrOrange,STYLE_DOT,anchor,right);
      }
   }
   for(int i=0;i<count;i++)
   {
      double weight=(double)(bars[i].real_volume>0 ? bars[i].real_volume : bars[i].tick_volume);
      pv+=(bars[i].high+bars[i].low+bars[i].close)/3.0*weight;volume+=weight;
      if(volume>0) VBDrawVWAP(bars[i].time,pv/volume);
   }
   // Display projection never changes trading day, bias, attempts, readiness, or indicator accumulators.
   static bool reported=false;
   if(!reported)
   {
      int levels=0,curve=0;
      string prefix=VBVisualPrefix();
      for(int index=ObjectsTotal(gtVisualChart,0,-1)-1;index>=0;index--)
      {
         string name=ObjectName(gtVisualChart,index,0,-1);
         if(StringFind(name,prefix)!=0 || ObjectGetInteger(gtVisualChart,name,OBJPROP_TYPE)!=OBJ_TREND) continue;
         if(StringFind(name,prefix+"VWAP_")==0) curve++;else levels++;
      }
      if(levels>0 || curve>0)
      {
         PrintFormat("VB_LIVE_DISPLAY_READY levels=%d curveSegments=%d viewed=%s source=M1 session=%s",levels,curve,EnumToString((ENUM_TIMEFRAMES)Period()),TimeToString(visualDay,TIME_DATE));
         reported=true;
      }
   }
   VBVisualFit();
}

#endif