//+------------------------------------------------------------------+
//|                                                 ChartVisuals.mqh |
//|                        OpenDrive — Visual Engine & HUD Dashboard |
//+------------------------------------------------------------------+
#ifndef OPENDRIVE_CHART_VISUALS
#define OPENDRIVE_CHART_VISUALS

const string ODPFX = "ODP_";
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
string ODPanelPrefix(){return ODPFX+"PANEL_";}
bool ODVisualAllowed(){return(ShowPanel && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)));}
bool g_chartConfigured    = false;
long g_origForeground     = 0;
long g_origObjectEvents   = 0;
string g_lastStatusText   = "waiting";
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
long ODInkW[128],ODInkH[128];
int  ODInkRight=0,ODInkBottom=0;
int ODInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void ODInkSweep(const string prefix)
{
   ODInkRight=0; ODInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=ODInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){ODInkW[slot]=w;ODInkH[slot]=h;} else {w=ODInkW[slot];h=ODInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>ODInkRight) ODInkRight=(int)(x+w);
      if(y+h>ODInkBottom) ODInkBottom=(int)(y+h);
   }
}
int ODPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=ODInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){ODInkW[slot]=w;ODInkH[slot]=h;} else {w=ODInkW[slot];h=ODInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string ODMono(){return "Consolas";}
double gPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int ODS(int px){return PanelDpi((int)MathRound(px*gPanelScale));}
int ODTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int ODPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string ODSeen[];
int gSeenN=0;
string ODRowName(string key)
{
   string n=ODPanelPrefix()+"Row_"+key;
   if(gSeenN>=ArraySize(ODSeen)) ArrayResize(ODSeen,gSeenN+64);
   ODSeen[gSeenN++]=n;
   return n;
}
void ODLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=ODRowName(key);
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
void ODRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=ODRowName(key);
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
void ODSweepRows()
{
   string pfxRow=ODPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<gSeenN;s++) if(ODSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime ODSundayOfMonth(int year,int month,int nth)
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
bool ODEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=ODSundayOfMonth(d.year,3,-1)+3600;
   datetime end=ODSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool ODSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=ODSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=ODSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string ODPanelTzName(ENUM_PANEL_TZ tz)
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
bool ODPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=ODEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=ODEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=ODSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string ODNyClock(datetime serverNow)
{
   datetime ny=ConvertServerToNY(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void ODPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=ODPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=ODNyClock(serverNow); tip=OD_FieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=OD_FieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !ODPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=OD_FieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=OD_FieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int ODBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"REJECT")>=0 || StringFind(u,"UNCONFIRMED")>=0 || StringFind(u,"RECOVERY")>=0 ||
      StringFind(u,"BLOCKED")>=0 || StringFind(u,"ERROR")>=0 || StringFind(u,"DISABLED")>=0 ||
      StringFind(u,"UNAVAILABLE")>=0 || StringFind(u,"DISCONNECTED")>=0) return 0;
   if(StringFind(u,"IN POSITION")>=0 || StringFind(u,"PROTECTED")>=0) return 2;
   return 1;
}
string ODBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"REJECT")>=0)      return "CLOSE REJECTED";
   if(StringFind(u,"UNCONFIRMED")>=0) return "CLOSE UNCONFIRMED";
   if(StringFind(u,"RECOVERY")>=0)    return "RECOVERY HOLD";
   if(StringFind(u,"BLOCKED")>=0 || StringFind(u,"ERROR")>=0) return "TRADING BLOCKED";
   if(StringFind(u,"DISABLED")>=0)    return "DISABLED";
   if(StringFind(u,"UNAVAILABLE")>=0) return "DATA UNAVAILABLE";
   if(StringFind(u,"DISCONNECTED")>=0)return "DISCONNECTED";
   if(StringFind(u,"WAIT")>=0 || StringFind(u,"LOADING")>=0) return "WAITING";
   return u;
}
string ODMoney(double v,bool sign)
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

string OD_FieldMeaning(string field)
{
   if(field=="Panel clock")                 return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="Server")                      return "Broker server clock time used for session timestamps.";
   if(field=="New York")                    return "Current New York time used to locate the 09:30 cash-open window.";
   if(StringFind(field,"EMA ")==0)          return "Exponential moving average level the opening candle close is compared against.";
   if(field=="Sizing")                      return "Signal conviction distance in ATR and the resulting risk percentage applied.";
   if(StringFind(field,"ATR(")==0)          return "Current ATR value and the stop-loss ATR multiple used for the initial bracket.";
   if(field=="Trades today")                return "Count of long and short entries already taken in today's session.";
   if(field=="Position")                    return "Current owned position side, entry price and open R multiple.";
   if(field=="Status")                      return "Current trading state or the latest entry-blocking reason.";
   if(field=="Trail")                       return "Chandelier trailing stop status and ATR activation distance.";
   if(field=="Stop")                        return "Current stop-loss distance in points and percent of entry price.";
   if(field=="News")                        return "Canonical news calendar guard status and entry-blackout state.";
   if(field=="Session open line")           return "Vertical marker at the 09:30 New York cash open where the signal candle is evaluated.";
   if(field=="Session exit line")           return "Vertical marker at the 16:00 New York flat-exit time for open trades.";
   if(field=="Signal candle")               return "09:30 New York opening candle annotated with close versus EMA distance.";
   if(field=="Execution marker")            return "Broker fill arrow showing entry side, time and price for the opening signal.";
   return "OpenDrive dashboard value. Current value is shown to the right.";
}
string OD_FieldTip(string field,string value)
{
   return field + ": " + OD_FieldMeaning(field) + "\nCurrent: " + value;
}
string OD_TitleTip(bool collapsed)
{
   return "OpenDrive dashboard: New York 09:30 cash-open signal, sizing, trail and news state.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string OD_ToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool gPanelCollapsed=false,gPanelAutoCollapsed=false,gPanelRestack=false;
void ODChromeFrame(int x,int y,int w,int h)
{
   ODRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   ODRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   ODRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   ODRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   ODRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void ODChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=ODPanelPrefix()+"Row_PanelToggle";
   ODLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,OD_TitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,OD_ToggleTip(shownCollapsed,gPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(gSeenN>=ArraySize(ODSeen)) ArrayResize(ODSeen,gSeenN+64);
   ODSeen[gSeenN++]=btn;
}
void ODDrawCollapsed(int x,int y,string header,int titleW)
{
   ODChromeFrame(x,y,titleW,HH);
   ODChromeTitle(x,y,titleW,header,true);
   ODInkSweep(ODPanelPrefix());
   int painted=ODPaintedW(ODPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         ODChromeFrame(x,y,titleW,HH);
         ODChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void UpdateHUD(datetime serverTime,datetime nyTime,double emaValue,double currentATR)
{
   if(gPanelRestack){gPanelRestack=false;ObjectsDeleteAll(0,ODPanelPrefix());}
   if(!ODVisualAllowed()) return;
   PanelThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="OpenDrive NQ 9:30"+" | "+_Symbol;
   string mono=ODMono();
   int titleW=ODTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   gSeenN=0;

   if(gPanelCollapsed)
   {
      gPanelAutoCollapsed=false;
      ODDrawCollapsed(PX,PY,header,titleW);
      ODSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   string state=(g_recoveryReason!=""?g_recoveryReason:g_lastStatusText);
   cap[rn]="Server"; val[rn]=TimeToString(serverTime,TIME_MINUTES|TIME_SECONDS); ink[rn]=CLR_TEXT_MUTED; tf[rn]="Server"; rn++;
   cap[rn]="New York"; val[rn]=(nyTime>0?TimeToString(nyTime,TIME_MINUTES|TIME_SECONDS):"clock unresolved"); ink[rn]=CLR_TEXT_MUTED; tf[rn]="New York"; rn++;
   cap[rn]=StringFormat("EMA %d",EmaPeriod);
   val[rn]=(emaValue>0.0?DoubleToString(emaValue,_Digits):"--"); ink[rn]=CLR_TEXT_POS; tf[rn]=cap[rn]; rn++;
   string strTier;
   if(g_lastSigDist>=0.0)
   {
      string modeName=(RiskMode==RISK_DYNAMIC_VOLATILITY)?"Dyn":"Fix";
      strTier=StringFormat("%.2f ATR -> %.2f%% (%s)",g_lastSigDist,g_lastRiskPct,modeName);
   }
   else strTier=(RiskMode==RISK_DYNAMIC_VOLATILITY)?"Dynamic (Prop Firm)":"Static (Live)";
   cap[rn]="Sizing"; val[rn]=strTier; ink[rn]=CLR_TEXT_NEG; tf[rn]="Sizing"; rn++;
   cap[rn]=StringFormat("ATR(%d)",AtrPeriod);
   val[rn]=StringFormat("%s (SL x%.1f)",currentATR>0.0?DoubleToString(currentATR,_Digits):"--",StopATR);
   ink[rn]=CLR_TEXT_MUTED; tf[rn]=cap[rn]; rn++;
   cap[rn]="Trades today"; val[rn]=StringFormat("Long %d | Short %d",g_dayBuyCount,g_daySellCount);
   ink[rn]=CLR_TEXT_MUTED; tf[rn]="Trades today"; rn++;
   string posCap="Status",posText=state;
   color  posInk=CLR_TEXT_INFO;
   ulong tk=0; ENUM_POSITION_TYPE pType; double sl=0.0;
   if(OwnPosition(tk,pType,sl))
   {
      double curPrice=(pType==POSITION_TYPE_BUY)?SymbolInfoDouble(_Symbol,SYMBOL_BID):SymbolInfoDouble(_Symbol,SYMBOL_ASK);
      double rMult=(g_openRisk>0.0)?((curPrice-g_openPrice)*g_openDir/g_openRisk):0.0;
      posCap="Position";
      posText=StringFormat("%s @ %s (%+.2fR)",g_openDir==1?"LONG":"SHORT",DoubleToString(g_openPrice,_Digits),rMult);
      posInk=(rMult>=0.0?CLR_TEXT_POS:CLR_TEXT_NEG);
   }
   cap[rn]=posCap; val[rn]=posText; ink[rn]=posInk; tf[rn]=posCap; rn++;
   string trailStr;
   if(g_openTicket>0) trailStr=g_trailActive?"ACTIVE (Chandelier 3.0 ATR)":StringFormat("Arm at +%.2f ATR",ActivateATR);
   else               trailStr=StringFormat("3.0 ATR after +%.2f ATR",ActivateATR);
   cap[rn]="Trail"; val[rn]=trailStr; ink[rn]=CLR_TEXT_WARN; tf[rn]="Trail"; rn++;
   string slStr="--";
   if(g_openTicket>0 && g_openSL>0.0)
   {
      double pts=MathAbs(g_openPrice-g_openSL)/_Point;
      double pct=(g_openPrice>0.0)?(MathAbs(g_openPrice-g_openSL)/g_openPrice*100.0):0.0;
      slStr=StringFormat("-%.0f pts (-%.2f%%)",pts,pct);
   }
   else if(currentATR>0.0) slStr=StringFormat("Planned -%.0f pts",(StopATR*currentATR)/_Point);
   cap[rn]="Stop"; val[rn]=slStr; ink[rn]=CLR_TEXT_NEG; tf[rn]="Stop"; rn++;
   cap[rn]="News"; val[rn]=NewsGuardStatus();
   ink[rn]=(NewsGuardEntryBlocked()?CLR_TEXT_NEG:CLR_TEXT_MUTED); tf[rn]="News"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   ODPanelClock(serverTime,clockCap,clockVal,clockTip);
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
   int bi=ODBadgeIndex(statusText);
   string badgeText=ODBadgeText(statusText);
   string badgeTip=OD_FieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=ODS(12),kvGap=ODS(8),bdgPad=ODS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      gPanelScale=bodyFont/9.0;
      padX=(tier==0)?ODS(12):ODS(8);
      kvGap=(tier==0)?ODS(8):ODS(6);
      bdgPad=(tier==0)?ODS(16):ODS(10);
      stacked=(tier>=3);
      int badgeW=ODTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,ODTextWidthF(clockCap,fs,mono)+kvGap+ODTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+ODS(12)+ODTextWidthF(clockCap,fs,mono)+ODS(6)+ODTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=ODTextWidthF(cap[i],fs,mono),vw=ODTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?ODS(12):ODS(8);
   int kvGapf=(fitTier==0)?ODS(8):ODS(6);
   int bdgPadf=(fitTier==0)?ODS(16):ODS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:ODTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(ODTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(ODTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && ODTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   gPanelAutoCollapsed=!(fitsW && fitsH);
   if(gPanelAutoCollapsed)
   {
      ODDrawCollapsed(PX,PY,header,titleW);
      ODSweepRows();
      ChartRedraw(0);
      return;
   }

   ODChromeFrame(PX,PY,panelW,panelH);
   ODChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=ODTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   ODRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   ODLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+ODPanelTextH(fs))/2;
      int clockW=ODTextWidthF(clockShow,fs,mono);
      ODLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      ODLabelAt("clockK",rightX-clockW-ODS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      ODLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      ODLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   ODRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=OD_FieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         ODLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            ODLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) ODLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            ODLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   ODRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   ODSweepRows();
   ChartRedraw(0);
}

void ODRepaint()
{
   UpdateHUD(TimeCurrent(),ConvertServerToNY(TimeCurrent()),0.0,g_currentATR);
}
void PruneVisualObjects(const string prefix, int keepDays)
{
   datetime cutoff = TimeCurrent() - keepDays * 86400;
   for(int i = ObjectsTotal(0, 0, -1) - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, 0, -1);
      if(StringFind(name, prefix) != 0) continue;
      datetime objTime = (datetime)ObjectGetInteger(0, name, OBJPROP_TIME);
      if(objTime > 0 && objTime < cutoff) ObjectDelete(0, name);
   }
}

//+------------------------------------------------------------------+
//| Draw Session Time Lines (09:30 NY Open & 16:00 NY Flat Exit)     |
//+------------------------------------------------------------------+
void DrawSessionLine(const string name, datetime t, color c, const string desc)
{
   if(!ShowVisuals) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_VLINE, 0, t, 0);
      ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_BACK,  true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectSetInteger(0, name, OBJPROP_TIME, t);
   ObjectSetInteger(0, name, OBJPROP_COLOR, c);
   string lineKind = (StringFind(name, "OPEN") >= 0 ? "Session open line" : "Session exit line");
   ObjectSetString(0,  name, OBJPROP_TOOLTIP, OD_FieldTip(lineKind, desc + " | " + TimeToString(t, TIME_DATE|TIME_MINUTES)));
}

//+------------------------------------------------------------------+
//| Draw Signal Box on 09:30 NY Candle                               |
//+------------------------------------------------------------------+
void DrawSignalCandleBox(const MqlRates &candle, int dir, const string text)
{
   if(!ShowVisuals || !ShowExtras) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   string name = "OD_SIG_" + TimeToString(candle.time, TIME_DATE|TIME_MINUTES);
   color c = (dir == 1) ? clrLime : (dir == -1) ? clrRed : clrGray;

   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, candle.time, candle.high, candle.time + 300, candle.low);
      ObjectSetInteger(0, name, OBJPROP_FILL, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectSetInteger(0, name, OBJPROP_COLOR, c);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP, OD_FieldTip("Signal candle", text + " | " + (dir == 1 ? "LONG" : (dir == -1 ? "SHORT" : "NO SIGNAL")) + " | " + TimeToString(candle.time, TIME_DATE|TIME_MINUTES)));
}

//+------------------------------------------------------------------+
//| Draw Trade Execution Arrow                                       |
//+------------------------------------------------------------------+
void DrawExecutionMarker(int dir, datetime t, double price, const string desc)
{
   if(!ShowVisuals || !ShowExtras) return;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return;

   string name = "OD_EXEC_" + TimeToString(t, TIME_DATE|TIME_MINUTES);
   ENUM_OBJECT arrowType = (dir == 1) ? OBJ_ARROW_BUY : OBJ_ARROW_SELL;
   color c = (dir == 1) ? clrLime : clrRed;

   ObjectCreate(0, name, arrowType, 0, t, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, c);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP, OD_FieldTip("Execution marker", desc + " | " + (dir == 1 ? "BUY" : "SELL") + " @ " + DoubleToString(price, _Digits) + " | " + TimeToString(t, TIME_DATE|TIME_MINUTES)));
}

//+------------------------------------------------------------------+
//| Cleanup Visuals on Deinit                                        |
//+------------------------------------------------------------------+
void CleanupVisuals()
{
   ObjectsDeleteAll(0, ODPFX);
   ObjectsDeleteAll(0, "OD_SIG_");
   ObjectsDeleteAll(0, "OD_EXEC_");
   ObjectsDeleteAll(0, "OD_LINE_");

   if(g_chartConfigured)
   {
      ChartSetInteger(0, CHART_FOREGROUND, g_origForeground);
      ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, g_origObjectEvents);
   }
   ChartRedraw(0);
}

#endif // OPENDRIVE_CHART_VISUALS
