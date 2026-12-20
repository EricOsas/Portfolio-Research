//+------------------------------------------------------------------+
//|                                             ChartVisuals.mqh     |
//| Chart dashboard, FVG zone and trade markers for FVG Duo           |
//| Developed by Osamwonyi Eric (@You_FoundEric)                     |
//|                                                                  |
//| Passive by contract: nothing here may create, suppress, delay or  |
//| alter a signal or an order. Every object is FVG_-prefixed and    |
//| owned by this EA only. Panel design matches the Index Book EAs.   |
//+------------------------------------------------------------------+
#ifndef FVG_CHART_VISUALS
#define FVG_CHART_VISUALS

// Values published by the engine for the dashboard.
double g_dashRiskBudget     = 0.0;   // captured cash budget for the current entry
double g_dashLots        = 0.0;   // lots actually sent for the current position
double g_dashBalanceBase = 0.0;   // non-compounding balance anchor
string g_dashSizingText  = "Fixed";
string g_fvgCandidateName = "";
datetime g_visualCutoffNy = 0;
string g_visualTradePrefix = "";
ulong g_visualTradePositionId = 0;
int g_visualTradeSide = 0;
string g_visualTradeSource = "";
datetime g_visualTradeStart = 0, g_visualTradeEnd = 0;
double g_visualTradeEntry = 0.0, g_visualTradeStop = 0.0, g_visualTradeTarget = 0.0;

bool VisualsAllowed()
{
   if(!ShowVisuals) return false;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return false;
   return true;
}
bool DashboardAllowed()
{
   if(!ShowDashboard) return false;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return false;
   return true;
}

//+------------------------------------------------------------------+
//| CURRENCY & MONEY FORMATTER                                       |
//+------------------------------------------------------------------+
string FormatMoney(double amount)
{
   string cur = AccountInfoString(ACCOUNT_CURRENCY);
   if(cur == "" || cur == "USD") cur = "$";
   else cur = cur + " ";

   bool neg = (amount < 0.0);
   double absVal = MathAbs(amount);
   long whole = (long)MathFloor(absVal);
   int cents = (int)MathRound((absVal - (double)whole) * 100.0);
   if(cents >= 100) { whole++; cents = 0; }

   string s = IntegerToString(whole);
   int len = StringLen(s);
   string res = "";
   for(int i = 0; i < len; i++)
   {
      if(i > 0 && (len - i) % 3 == 0) res += ",";
      res += StringSubstr(s, i, 1);
   }
   if(cur == "$")
      return StringFormat("%s%s%s.%02d", neg ? "-" : "", cur, res, cents);
   else
      return StringFormat("%s%s.%02d %s", neg ? "-" : "", res, cents, cur);
}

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

void FvgThemeApply()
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
string FvgPanelPrefix() { return "FVG_PANEL_"; }
bool fvgPanelLayeringSaved = false;
long fvgPanelOriginalForeground = 0, fvgPanelOriginalCreateEvents = 0, fvgPanelOriginalDeleteEvents = 0;
string fvgPanelStatus = "", fvgPanelClock = "", fvgPanelPosition = "FLAT";
double fvgPanelNet = 0.0;
//+------------------------------------------------------------------+
//| Panel v2: measurement, display clock, chrome and renderer        |
//| Presentation only: never changes a signal, an order or a risk.    |
//+------------------------------------------------------------------+
datetime FvgNewYork(datetime server){datetime utc=ClkStampToUtc(server);return(utc>0?ClkUtcToNy(utc):0);}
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
long FvgInkW[128],FvgInkH[128];
int  FvgInkRight=0,FvgInkBottom=0;
int FvgInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void FvgInkSweep(const string prefix)
{
   FvgInkRight=0; FvgInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=FvgInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){FvgInkW[slot]=w;FvgInkH[slot]=h;} else {w=FvgInkW[slot];h=FvgInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>FvgInkRight) FvgInkRight=(int)(x+w);
      if(y+h>FvgInkBottom) FvgInkBottom=(int)(y+h);
   }
}
int FvgPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=FvgInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){FvgInkW[slot]=w;FvgInkH[slot]=h;} else {w=FvgInkW[slot];h=FvgInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string FvgMono(){return "Consolas";}
double fvgPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int FvgS(int px){return PanelDpi((int)MathRound(px*fvgPanelScale));}
int FvgTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int FvgPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string FvgSeen[];
int fvgSeenN=0;
string FvgRowName(string key)
{
   string n=FvgPanelPrefix()+"Row_"+key;
   if(fvgSeenN>=ArraySize(FvgSeen)) ArrayResize(FvgSeen,fvgSeenN+64);
   FvgSeen[fvgSeenN++]=n;
   return n;
}
void FvgLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=FvgRowName(key);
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
void FvgRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=FvgRowName(key);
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
void FvgSweepRows()
{
   string pfxRow=FvgPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<fvgSeenN;s++) if(FvgSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime FvgSundayOfMonth(int year,int month,int nth)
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
bool FvgEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=FvgSundayOfMonth(d.year,3,-1)+3600;
   datetime end=FvgSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool FvgSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=FvgSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=FvgSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string FvgPanelTzName(ENUM_PANEL_TZ tz)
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
bool FvgPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=FvgEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=FvgEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=FvgSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string FvgNyClock(datetime serverNow)
{
   datetime ny=FvgNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void FvgPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=FvgPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=FvgNyClock(serverNow); tip=FvgFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=FvgFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !FvgPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=FvgFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=FvgFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int FvgBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"PENDING")>=0 || StringFind(u,"REJECT")>=0 || StringFind(u,"UNCONFIRMED")>=0 ||
      StringFind(u,"ERROR")>=0 || StringFind(u,"BLOCKED")>=0 || StringFind(u,"DISCONNECTED")>=0 ||
      StringFind(u,"DISABLED")>=0 || StringFind(u,"UNAVAILABLE")>=0) return 0;
   if(StringFind(u,"ENTERED")>=0 || StringFind(u,"FLIPPED")>=0 || StringFind(u,"MERGED")>=0 ||
      StringFind(u,"ACTIVE")>=0 || StringFind(u,"TRIGGERED")>=0) return 2;
   return 1;
}
string FvgBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"MERGED STOP AT OD OPEN")>=0)   return "MERGED STOP";
   if(StringFind(u,"MERGE PENDING CONFIRMATION")>=0)return "MERGE PENDING";
   if(StringFind(u,"TIME CLOSE PENDING")>=0)        return "CLOSE PENDING";
   if(StringFind(u,"SESSION CLOSED")>=0)            return "SESSION CLOSED";
   return u;
}
string FvgMoney(double v,bool sign)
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

string FvgFieldMeaning(string field)
{
   if(field=="Panel clock")      return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="New York")        return "Current New York time and the chart symbol the FVG service runs on.";
   if(field=="Open Drive")      return "Open Drive setup identity: 10-minute FVG entries with a 1.25% stop.";
   if(field=="Trend FVG")       return "Trend FVG setup identity: 15-minute FVG with EMA 50/100 and a 3.0R target.";
   if(field=="Status")          return "Current service state or the latest entry-blocking reason.";
   if(field=="Base balance")    return "Fixed account balance base used to size risk and lots.";
   if(field=="Risk budget")     return "Current per-trade risk budget derived from the base balance, and resulting lots.";
   if(field=="Position")        return "Whether either FVG service currently owns an open position.";
   if(field=="Session PnL")     return "Realized net profit or loss for the current New York trading session in account currency.";
   if(field=="FVG candidate box")return "Shaded three-candle fair value gap zone awaiting fill; dotted while unfilled, solid once consumed.";
   if(field=="NY cash-session range")return "Observed New York cash-session high/low range from completed M1 bars; not a stop or target.";
   if(field=="EMA 50 line")     return "Fast EMA 50 of completed M15 bars used by the Trend FVG setup.";
   if(field=="EMA 100 line")    return "Slow EMA 100 of completed M15 bars used by the Trend FVG setup.";
   if(field=="Entry line")      return "Trade entry level for the owned or simulated FVG position.";
   if(field=="Stop-loss box")   return "Initial stop-loss risk area for the position.";
   if(field=="Take-profit box") return "Take-profit target area for the position.";
   return "FVG Duo dashboard value. Current value is shown to the right.";
}
string FvgFieldTip(string field,string value)
{
   return field + ": " + FvgFieldMeaning(field) + "\nCurrent: " + value;
}
string FvgTitleTip(bool collapsed)
{
   return "FVG Duo dashboard: Open Drive and Trend FVG services, risk budget, position and session PnL.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string FvgToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool fvgPanelCollapsed=false,fvgPanelAutoCollapsed=false,fvgPanelRestack=false;
void FvgChromeFrame(int x,int y,int w,int h)
{
   FvgRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   FvgRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   FvgRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   FvgRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   FvgRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void FvgChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=FvgPanelPrefix()+"Row_PanelToggle";
   FvgLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,FvgTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,FvgToggleTip(shownCollapsed,fvgPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(fvgSeenN>=ArraySize(FvgSeen)) ArrayResize(FvgSeen,fvgSeenN+64);
   FvgSeen[fvgSeenN++]=btn;
}
void FvgDrawCollapsed(int x,int y,string header,int titleW)
{
   FvgChromeFrame(x,y,titleW,HH);
   FvgChromeTitle(x,y,titleW,header,true);
   FvgInkSweep(FvgPanelPrefix());
   int painted=FvgPaintedW(FvgPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         FvgChromeFrame(x,y,titleW,HH);
         FvgChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void UpdateDashboard(string status,string nyClockStr,string posStr,double todayNet)
{
   if(fvgPanelRestack){fvgPanelRestack=false;ObjectsDeleteAll(0,FvgPanelPrefix());}
   if(!DashboardAllowed()) return;
   FvgThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="FVG Duo"+" | "+_Symbol;
   string mono=FvgMono();
   int titleW=FvgTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   fvgSeenN=0;

   if(fvgPanelCollapsed)
   {
      fvgPanelAutoCollapsed=false;
      FvgDrawCollapsed(PX,PY,header,titleW);
      FvgSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   fvgPanelStatus=status;
   fvgPanelClock=nyClockStr;
   fvgPanelPosition=posStr;
   fvgPanelNet=todayNet;
   string state=status;
   bool live=(status=="OD TRIGGERED" || status=="TREND ACTIVE" || StringFind(status,"ENTERED")>=0
              || StringFind(status,"MERGED")>=0 || StringFind(status,"FLIPPED")>=0);
   color sInk=(live?CLR_TEXT_POS:CLR_TEXT_BODY);
   cap[rn]="New York"; val[rn]=nyClockStr+" | "+_Symbol; ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York"; rn++;
   cap[rn]="Open Drive"; val[rn]="10m FVG | Stop 1.25%"; ink[rn]=CLR_TEXT_CELL; tf[rn]="Open Drive"; rn++;
   cap[rn]="Trend FVG"; val[rn]="15m FVG | EMA 50/100 | 3.0R"; ink[rn]=CLR_TEXT_CELL; tf[rn]="Trend FVG"; rn++;
   cap[rn]="Status"; val[rn]=status; ink[rn]=sInk; tf[rn]="Status"; rn++;
   cap[rn]="Base balance"; val[rn]=StringFormat("%s (%s)",FormatMoney(g_fixedBalanceBase),g_dashSizingText); ink[rn]=CLR_TEXT_MUTED; tf[rn]="Base balance"; rn++;
   cap[rn]="Risk budget"; val[rn]=StringFormat("%s | %.2f lots",FormatMoney(g_dashRiskBudget),g_dashLots); ink[rn]=CLR_TEXT_MUTED; tf[rn]="Risk budget"; rn++;
   cap[rn]="Position"; val[rn]=(posStr=="FLAT"?"Flat":posStr); ink[rn]=(posStr!="FLAT"?CLR_TEXT_POS:CLR_TEXT_MUTED); tf[rn]="Position"; rn++;
   cap[rn]="Session PnL"; val[rn]=FormatMoney(todayNet); ink[rn]=(todayNet>=0.0?CLR_TEXT_POS:CLR_TEXT_NEG); tf[rn]="Session PnL"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   FvgPanelClock(TimeCurrent(),clockCap,clockVal,clockTip);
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
   int bi=FvgBadgeIndex(statusText);
   string badgeText=FvgBadgeText(statusText);
   string badgeTip=FvgFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=FvgS(12),kvGap=FvgS(8),bdgPad=FvgS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      fvgPanelScale=bodyFont/9.0;
      padX=(tier==0)?FvgS(12):FvgS(8);
      kvGap=(tier==0)?FvgS(8):FvgS(6);
      bdgPad=(tier==0)?FvgS(16):FvgS(10);
      stacked=(tier>=3);
      int badgeW=FvgTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,FvgTextWidthF(clockCap,fs,mono)+kvGap+FvgTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+FvgS(12)+FvgTextWidthF(clockCap,fs,mono)+FvgS(6)+FvgTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=FvgTextWidthF(cap[i],fs,mono),vw=FvgTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?FvgS(12):FvgS(8);
   int kvGapf=(fitTier==0)?FvgS(8):FvgS(6);
   int bdgPadf=(fitTier==0)?FvgS(16):FvgS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:FvgTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(FvgTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(FvgTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && FvgTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   fvgPanelAutoCollapsed=!(fitsW && fitsH);
   if(fvgPanelAutoCollapsed)
   {
      FvgDrawCollapsed(PX,PY,header,titleW);
      FvgSweepRows();
      ChartRedraw(0);
      return;
   }

   FvgChromeFrame(PX,PY,panelW,panelH);
   FvgChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=FvgTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   FvgRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   FvgLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+FvgPanelTextH(fs))/2;
      int clockW=FvgTextWidthF(clockShow,fs,mono);
      FvgLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      FvgLabelAt("clockK",rightX-clockW-FvgS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      FvgLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      FvgLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   FvgRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=FvgFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         FvgLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            FvgLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) FvgLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            FvgLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   FvgRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   FvgSweepRows();
   ChartRedraw(0);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   bool panelObject=StringFind(sparam,FvgPanelPrefix())==0;
   bool ownedGeometry=StringFind(sparam,"FVG_")==0 && !panelObject;
   if(id==CHARTEVENT_OBJECT_DELETE && ownedGeometry) g_fvgVisualRepair=true;
   if(!DashboardAllowed()) return;
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==FvgPanelPrefix()+"Row_PanelToggle")
   {
      ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
      if(fvgPanelCollapsed){fvgPanelCollapsed=false;fvgPanelAutoCollapsed=false;}
      else if(fvgPanelAutoCollapsed) return;
      else fvgPanelCollapsed=true;
      fvgPanelRestack=true;
      UpdateDashboard(fvgPanelStatus,fvgPanelClock,fvgPanelPosition,fvgPanelNet);
      return;
   }
   if(id==CHARTEVENT_CHART_CHANGE)
   {
      UpdateDashboard(fvgPanelStatus,fvgPanelClock,fvgPanelPosition,fvgPanelNet);
      return;
   }
   if(id==CHARTEVENT_OBJECT_CREATE && !panelObject) fvgPanelRestack=true;
}
void ConfigurePanelLayering()
{
   if(!DashboardAllowed() && !VisualsAllowed()) return;
   if(!fvgPanelLayeringSaved)
   {
      fvgPanelOriginalForeground = ChartGetInteger(0, CHART_FOREGROUND);
      fvgPanelOriginalCreateEvents = ChartGetInteger(0, CHART_EVENT_OBJECT_CREATE);
      fvgPanelOriginalDeleteEvents = ChartGetInteger(0, CHART_EVENT_OBJECT_DELETE);
      fvgPanelLayeringSaved = true;
   }
   // ZORDER only controls clicks. Foreground prices and later-created objects
   // require an actual foreground panel and creation-event restacking.
   if(DashboardAllowed() && ChartGetInteger(0, CHART_FOREGROUND) != 0)
      ChartSetInteger(0, CHART_FOREGROUND, false);
   if(ChartGetInteger(0, CHART_EVENT_OBJECT_CREATE) == 0)
      ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, true);
   if(ChartGetInteger(0, CHART_EVENT_OBJECT_DELETE) == 0)
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
}

void RestorePanelLayering()
{
   if(!fvgPanelLayeringSaved) return;
   ChartSetInteger(0, CHART_FOREGROUND, fvgPanelOriginalForeground);
   ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, fvgPanelOriginalCreateEvents);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, fvgPanelOriginalDeleteEvents);
   fvgPanelLayeringSaved = false;
}
//+------------------------------------------------------------------+
//| FVG ZONE (Filled rectangle, exact setup span, no borders/text)   |
//+------------------------------------------------------------------+
void PruneFvgVisuals(datetime currentNyTime)
{
   if(currentNyTime <= 0) return;
   // Retain current NY day plus 2 prior NY days (3 days total).
   MqlDateTime dt;
   TimeToStruct(currentNyTime, dt);
   datetime todayFloor = currentNyTime - (dt.hour * 3600 + dt.min * 60 + dt.sec);
   datetime cutoff = (g_visualHistoryDay == todayFloor && g_visualHistoryCutoff > 0)
                     ? g_visualHistoryCutoff : todayFloor - 2 * 86400;
   g_visualCutoffNy = cutoff;

   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, "FVG_BOX_") == 0 ||
         StringFind(name, "FVG_TRADE_") == 0 ||
         StringFind(name, "FVG_SESSION_") == 0 ||
         StringFind(name, "FVG_EMA_") == 0)
      {
         if(g_visualTradePositionId > 0 && g_visualTradePrefix != "" &&
            StringFind(name, g_visualTradePrefix) == 0) continue; // Never hide current owned protection.
         datetime t = (datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 0);
         datetime ny = (t > 0) ? NYTime(t) : 0;
         if(ny > 0 && ny < cutoff)
            ObjectDelete(0, name);
      }
   }
   if(g_fvgCandidateName != "" && ObjectFind(0, g_fvgCandidateName) < 0)
      g_fvgCandidateName = "";
}

void ShowFvgCandidate(string setup, datetime t0, double p0, datetime t1, double p1, bool isBull)
{
   if(!VisualsAllowed()) return;
   string name = "FVG_BOX_" + setup + "_" + TimeToString(t0, TIME_DATE|TIME_MINUTES|TIME_SECONDS);
   g_fvgCandidateName = name;
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, t0 + 1, p0, t1 - 1, p1);
      ObjectSetInteger(0, name, OBJPROP_FILL, false);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DOT);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   color clr = isBull ? C'40,110,80' : C'120,50,50';
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)clr);
   ObjectSetString(0, name, OBJPROP_TOOLTIP,
      FvgFieldTip("FVG candidate box",
         StringFormat("%s %s FVG | NY %s -> %s | bounds %.2f / %.2f | gap %.2f points | C1+1s through C3 close-1s",
            setup, isBull ? "Bull" : "Bear", TimeToString(NYTime(t0+1), TIME_DATE|TIME_SECONDS),
            TimeToString(NYTime(t1-1), TIME_DATE|TIME_SECONDS), MathMax(p0,p1), MathMin(p0,p1), MathAbs(p1-p0))));
   ChartRedraw(0);
}

void MarkFvgCandidateTraded()
{
   if(g_fvgCandidateName != "" && ObjectFind(0, g_fvgCandidateName) >= 0)
   {
      ObjectSetInteger(0, g_fvgCandidateName, OBJPROP_STYLE, STYLE_SOLID);
      string detail = ObjectGetString(0, g_fvgCandidateName, OBJPROP_TOOLTIP);
      StringReplace(detail, "Current", "History (consumed)");
      ObjectSetString(0, g_fvgCandidateName, OBJPROP_TOOLTIP, detail);
      g_fvgCandidateName = "";
   }
}

void UpdateSessionVisual(datetime currentServerTime, datetime nySessionStart, datetime nySessionEnd, double highPx, double lowPx)
{
   if(!VisualsAllowed()) return;
   MqlDateTime dt;
   TimeToStruct(NYTime(nySessionStart), dt);
   string dayStr = StringFormat("%04d%02d%02d", dt.year, dt.mon, dt.day);
   string name = "FVG_SESSION_" + dayStr;

   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, nySessionStart, lowPx, nySessionEnd, highPx);
      ObjectSetInteger(0, name, OBJPROP_FILL, true);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_COLOR, (long)C'27,42,58');
   }
   else
   {
      double curLow = ObjectGetDouble(0, name, OBJPROP_PRICE, 0);
      double curHigh = ObjectGetDouble(0, name, OBJPROP_PRICE, 1);
      if(lowPx < curLow)  ObjectMove(0, name, 0, nySessionStart, lowPx);
      if(highPx > curHigh) ObjectMove(0, name, 1, nySessionEnd, highPx);
   }
   double rangeLow = ObjectGetDouble(0, name, OBJPROP_PRICE, 0);
   double rangeHigh = ObjectGetDouble(0, name, OBJPROP_PRICE, 1);
   ObjectSetString(0, name, OBJPROP_TOOLTIP,
      FvgFieldTip("NY cash-session range",
         StringFormat("NY %s -> %s | high %.2f | low %.2f | range %.2f points",
            TimeToString(NYTime(nySessionStart), TIME_DATE|TIME_MINUTES),
            TimeToString(NYTime(nySessionEnd), TIME_DATE|TIME_MINUTES), rangeHigh, rangeLow, rangeHigh-rangeLow)));
   ChartRedraw(0);
}

void UpdateObservedSessionVisual(datetime serverTime, datetime nyTime, int endMinute, double highPx, double lowPx)
{
   if(!VisualsAllowed() || serverTime <= 0 || nyTime <= 0) return;
   MqlDateTime dt;
   TimeToStruct(nyTime, dt);
   int minute = dt.hour * 60 + dt.min;
   if(minute < 570 || minute >= endMinute) return;
   datetime nyDay = nyTime - (dt.hour * 3600 + dt.min * 60 + dt.sec);
   datetime offset = serverTime - nyTime;
   UpdateSessionVisual(serverTime, nyDay + 570 * 60 + offset,
                        nyDay + endMinute * 60 + offset, highPx, lowPx);
}

void ShowTrendAverages(datetime t0, datetime t1, double fastPrev, double fastCurr, double slowPrev, double slowCurr)
{
   if(!VisualsAllowed()) return;
   string fastName = "FVG_EMA_FAST_" + TimeToString(t1, TIME_DATE|TIME_MINUTES);
   string slowName = "FVG_EMA_SLOW_" + TimeToString(t1, TIME_DATE|TIME_MINUTES);

   if(ObjectFind(0, fastName) < 0)
   {
      ObjectCreate(0, fastName, OBJ_TREND, 0, t0, fastPrev, t1, fastCurr);
      ObjectSetInteger(0, fastName, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, fastName, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, fastName, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, fastName, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, fastName, OBJPROP_BACK, true);
      ObjectSetInteger(0, fastName, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, fastName, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, fastName, OBJPROP_COLOR, (long)C'52,120,200');
   }
   if(ObjectFind(0, slowName) < 0)
   {
      ObjectCreate(0, slowName, OBJ_TREND, 0, t0, slowPrev, t1, slowCurr);
      ObjectSetInteger(0, slowName, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, slowName, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, slowName, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, slowName, OBJPROP_RAY_LEFT, false);
      ObjectSetInteger(0, slowName, OBJPROP_BACK, true);
      ObjectSetInteger(0, slowName, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, slowName, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, slowName, OBJPROP_COLOR, (long)C'180,120,40');
   }
   ObjectMove(0, fastName, 0, t0, fastPrev); ObjectMove(0, fastName, 1, t1, fastCurr);
   ObjectMove(0, slowName, 0, t0, slowPrev); ObjectMove(0, slowName, 1, t1, slowCurr);
   string span = "\nNY " + TimeToString(NYTime(t0), TIME_DATE|TIME_MINUTES) + " -> " + TimeToString(NYTime(t1), TIME_DATE|TIME_MINUTES);
   ObjectSetString(0, fastName, OBJPROP_TOOLTIP,
      FvgFieldTip("EMA 50 line", StringFormat("completed M15 | previous %.2f -> current %.2f", fastPrev, fastCurr)+span));
   ObjectSetString(0, slowName, OBJPROP_TOOLTIP,
      FvgFieldTip("EMA 100 line", StringFormat("completed M15 | previous %.2f -> current %.2f", slowPrev, slowCurr)+span));
   ChartRedraw(0);
}

void ShowTradeGeometry(int side, datetime t0, datetime tEnd, double entryPx, double stopPx, double targetPx, ulong positionId = 0, string source = "")
{
   if(!VisualsAllowed()) return;
   g_visualTradeSide = side;
   g_visualTradeStart = t0;
   g_visualTradeEnd = tEnd;
   g_visualTradeEntry = entryPx;
   g_visualTradeStop = stopPx;
   g_visualTradeTarget = targetPx;
   g_visualTradePositionId = positionId;
   g_visualTradeSource = source;

   string prefix = "FVG_TRADE_" + (positionId > 0 ? IntegerToString((long)positionId) : TimeToString(t0, TIME_DATE|TIME_MINUTES|TIME_SECONDS)) + "_";
   g_visualTradePrefix = prefix;

   string entryName = prefix + "ENTRY";
   string stopName = prefix + "STOP";
   string targetName = prefix + "TARGET";

   if(ObjectFind(0, entryName) < 0)
   {
      ObjectCreate(0, entryName, OBJ_TREND, 0, t0, entryPx, tEnd, entryPx);
      ObjectSetInteger(0, entryName, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, entryName, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, entryName, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, entryName, OBJPROP_BACK, false);
      ObjectSetInteger(0, entryName, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, entryName, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, entryName, 0, t0, entryPx);
   ObjectMove(0, entryName, 1, tEnd, entryPx);
   ObjectSetInteger(0, entryName, OBJPROP_COLOR, clrWhite);
   string context = StringFormat("\n%s | %s | Position #%I64u\nNY %s -> %s", source,
      side > 0 ? "LONG" : "SHORT", positionId,
      TimeToString(NYTime(t0), TIME_DATE|TIME_SECONDS), TimeToString(NYTime(tEnd), TIME_DATE|TIME_SECONDS));
   ObjectSetString(0, entryName, OBJPROP_TOOLTIP,
      FvgFieldTip("Entry line", StringFormat("fill %.2f", entryPx)+context));

   double stopTop = MathMax(entryPx, stopPx);
   double stopBot = MathMin(entryPx, stopPx);
   if(ObjectFind(0, stopName) < 0)
   {
      ObjectCreate(0, stopName, OBJ_RECTANGLE, 0, t0, stopBot, tEnd, stopTop);
      ObjectSetInteger(0, stopName, OBJPROP_FILL, false);
      ObjectSetInteger(0, stopName, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, stopName, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, stopName, OBJPROP_BACK, false);
      ObjectSetInteger(0, stopName, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, stopName, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, stopName, 0, t0, stopBot);
   ObjectMove(0, stopName, 1, tEnd, stopTop);
   ObjectSetInteger(0, stopName, OBJPROP_COLOR, (long)C'55,65,81');
   ObjectSetString(0, stopName, OBJPROP_TOOLTIP,
      FvgFieldTip("Stop-loss box",
         StringFormat("accepted protection | entry %.2f | SL %.2f | distance %.2f points", entryPx, stopPx, MathAbs(entryPx-stopPx))+context));

   if(targetPx > 0.0)
   {
      double tgtTop = MathMax(entryPx, targetPx);
      double tgtBot = MathMin(entryPx, targetPx);
      if(ObjectFind(0, targetName) < 0)
      {
         ObjectCreate(0, targetName, OBJ_RECTANGLE, 0, t0, tgtBot, tEnd, tgtTop);
         ObjectSetInteger(0, targetName, OBJPROP_FILL, false);
         ObjectSetInteger(0, targetName, OBJPROP_WIDTH, 1);
         ObjectSetInteger(0, targetName, OBJPROP_STYLE, STYLE_SOLID);
         ObjectSetInteger(0, targetName, OBJPROP_BACK, false);
         ObjectSetInteger(0, targetName, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, targetName, OBJPROP_HIDDEN, true);
      }
      ObjectMove(0, targetName, 0, t0, tgtBot);
      ObjectMove(0, targetName, 1, tEnd, tgtTop);
      ObjectSetInteger(0, targetName, OBJPROP_COLOR, (long)C'56,189,248');
      ObjectSetString(0, targetName, OBJPROP_TOOLTIP,
         FvgFieldTip("Take-profit box",
            StringFormat("accepted price target | entry %.2f | TP %.2f | distance %.2f points", entryPx, targetPx, MathAbs(targetPx-entryPx))+context));
   }
   else
   {
      ObjectDelete(0, targetName);
   }
   ChartRedraw(0);
}

void FinishTradeGeometry(datetime exitServer, double exitPrice, string reason)
{
   if(!VisualsAllowed() || g_visualTradePositionId == 0 ||
      exitServer < g_visualTradeStart || !MathIsValidNumber(exitPrice) ||
      exitPrice <= 0.0 || reason == "UNCONFIRMED") return;
   double target = g_visualTradeTarget;
   bool realizedProfit = (target <= 0.0 && g_visualTradeSide * (exitPrice - g_visualTradeEntry) > 0.0);
   if(realizedProfit) target = exitPrice;
   ShowTradeGeometry(g_visualTradeSide, g_visualTradeStart, exitServer,
                      g_visualTradeEntry, g_visualTradeStop, target,
                      g_visualTradePositionId, g_visualTradeSource);
   string detail = StringFormat("%s | booked %s exit @ %.2f | NY %s -> %s | entry %.2f | SL %.2f | position #%I64u",
                                 g_visualTradeSource, reason, exitPrice,
                                 TimeToString(NYTime(g_visualTradeStart), TIME_DATE|TIME_SECONDS),
                                 TimeToString(NYTime(exitServer), TIME_DATE|TIME_SECONDS),
                                 g_visualTradeEntry, g_visualTradeStop, g_visualTradePositionId);
   ObjectSetString(0, g_visualTradePrefix+"ENTRY", OBJPROP_TOOLTIP, FvgFieldTip("Entry line", detail));
   if(realizedProfit)
      ObjectSetString(0, g_visualTradePrefix+"TARGET", OBJPROP_TOOLTIP,
                       FvgFieldTip("Take-profit box", detail+" | realized profit, no resting TP"));
   g_visualTradePositionId = 0;
   g_visualTradePrefix = "";
   ChartRedraw(0);
}

void RemoveVisuals()
{
   ObjectsDeleteAll(0, FvgPanelPrefix());
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, "FVG_") == 0)
         ObjectDelete(0, name);
   }
   RestorePanelLayering();
   ChartRedraw(0);
}

#endif
