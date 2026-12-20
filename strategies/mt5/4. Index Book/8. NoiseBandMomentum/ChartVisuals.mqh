//+------------------------------------------------------------------+
//| ChartVisuals.mqh - Noise Band Momentum: dashboard, noise band,   |
//| checkpoint ladder and the last three sessions of executions.     |
//|                                                                  |
//|  Everything is derived from the model in force, so the panel and  |
//|  the drawings follow InpModel with no extra inputs beyond         |
//|  ShowVisuals. Only the current session and the two before it are  |
//|  drawn; older history belongs to the trade log, not the chart.    |
//+------------------------------------------------------------------+
#ifndef NBM_CHART_VISUALS
#define NBM_CHART_VISUALS

#define NBMV_ROW_H 16
#define NBMV_PAD_X 8
#define NBMV_PX    12
#define NBMV_PY    24
#define NBMV_PW    322
#define NBMV_HH    32
#define NBMV_ROWS  10

color NBMV_BG      = C'12,14,18';
color NBMV_EDGE    = C'52,68,92';
color NBMV_TITLE   = C'198,216,240';
color NBMV_MUTED   = C'142,160,186';
color NBMV_GOOD    = C'120,210,150';
color NBMV_BAD     = C'214,104,104';
color NBMV_WARN    = C'214,186,112';
color NBMV_INFO    = C'126,186,236';
color NBMV_BAND    = C'74,96,132';
color NBMV_BANDHI  = C'196,132,74';
color NBMV_REF     = C'118,128,148';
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

color NBMV_SH2  = C'6,6,6';
color NBMV_SH1  = C'12,12,12';
color NBMV_HDR  = C'18,22,28';
// Panel v2 palette (dashboard only; chart annotations keep the tokens above)
color NBMV_P_CARD=C'13,17,24',NBMV_P_BG=C'21,27,38',NBMV_P_BORDER=C'40,50,68';
color NBMV_P_BODY=C'228,234,244',NBMV_P_MUTED=C'122,135,156',NBMV_P_POS=C'61,220,132',NBMV_P_NEG=C'255,92,92';
color NBMV_P_AMBER=C'240,180,41',NBMV_P_CELL=C'196,206,222',NBMV_P_RULE=C'30,38,52';
color NBMV_P_BADGE_BG[3],NBMV_P_BADGE_TX[3],NBMV_P_BADGE_BD[3];

void NBMVThemeApply()
{
   bool light = (InpPanelTheme == PANEL_THEME_LIGHT);
   NBMV_SH2   = light ? C'20,24,32' : C'6,6,6';
   NBMV_SH1   = light ? C'34,40,52' : C'12,12,12';
   NBMV_HDR   = light ? C'226,231,238' : C'18,22,28';
   NBMV_BG    = light ? C'246,248,251' : C'12,14,18';
   NBMV_EDGE  = light ? C'150,162,178' : C'52,68,92';
   NBMV_TITLE = light ? C'30,38,50'    : C'198,216,240';
   NBMV_MUTED = light ? C'104,116,134' : C'142,160,186';
   NBMV_GOOD  = light ? C'18,122,86'   : C'120,210,150';
   NBMV_BAD   = light ? C'178,44,44'   : C'214,104,104';
   NBMV_WARN  = light ? C'150,104,14'  : C'214,186,112';
   NBMV_INFO  = light ? C'24,92,150'   : C'126,186,236';
   NBMV_BAND  = light ? C'176,190,208' : C'74,96,132';
   NBMV_BANDHI= light ? C'200,132,74'  : C'196,132,74';
   NBMV_REF   = light ? C'150,160,176' : C'118,128,148';
   NBMV_P_CARD   = light ? C'174,182,196' : C'13,17,24';
   NBMV_P_BG     = light ? C'158,167,184' : C'21,27,38';
   NBMV_P_BORDER = light ? C'110,121,142' : C'40,50,68';
   NBMV_P_BODY   = light ? C'14,20,32'    : C'228,234,244';
   NBMV_P_MUTED  = light ? C'46,56,76' : C'122,135,156';
   NBMV_P_POS    = light ? C'6,80,40'   : C'61,220,132';
   NBMV_P_NEG    = light ? C'136,20,20'   : C'255,92,92';
   NBMV_P_AMBER  = light ? C'96,56,0'    : C'240,180,41';
   NBMV_P_CELL   = light ? C'28,38,56'    : C'196,206,222';
   NBMV_P_RULE   = light ? C'150,159,176' : C'30,38,52';
   NBMV_P_BADGE_BG[0]=light?C'222,178,178':C'58,21,23';
   NBMV_P_BADGE_TX[0]=light?C'120,18,18':C'255,122,122';
   NBMV_P_BADGE_BD[0]=light?C'176,108,108':C'107,34,38';
   NBMV_P_BADGE_BG[1]=light?C'222,204,152':C'52,40,12';
   NBMV_P_BADGE_TX[1]=light?C'98,60,0':C'240,180,41';
   NBMV_P_BADGE_BD[1]=light?C'170,140,70':C'100,78,20';
   NBMV_P_BADGE_BG[2]=light?C'178,210,190':C'16,48,34';
   NBMV_P_BADGE_TX[2]=light?C'6,78,40':C'61,220,132';
   NBMV_P_BADGE_BD[2]=light?C'104,150,124':C'30,90,60';
}
string   nbmVPrefixCache = "";
datetime nbmVLastPanel   = 0;
datetime nbmVLastBar     = 0;
bool     nbmVTradeDirty  = true;
ulong    nbmVLastPosId   = 0;           // live position the boxes describe
datetime nbmVLastPosTime = 0;           // ...and its entry time
bool     nbmVPendingDraw = false;       // first draw ran before bars/ATR were ready

string NBMVPrefix()
{
   if(nbmVPrefixCache == "")
      nbmVPrefixCache = "NBM_" + IntegerToString((long)InpMagic) + "_";
   return(nbmVPrefixCache);
}

bool NBMVisualEnabled()
{
   return(ShowVisuals && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)));
}
//+------------------------------------------------------------------+
//| Panel v2: measurement, display clock, chrome and renderer        |
//| Presentation only: never changes a signal, an order or a risk.    |
//+------------------------------------------------------------------+
string NBMVPanelPrefix(){return NBMVPrefix()+"PANEL_";}
datetime NBMVNewYork(datetime server){datetime utc=ClkStampToUtc(server);return(utc>0?ClkUtcToNy(utc):0);}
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
long NBMVInkW[128],NBMVInkH[128];
int  NBMVInkRight=0,NBMVInkBottom=0;
int NBMVInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void NBMVInkSweep(const string prefix)
{
   NBMVInkRight=0; NBMVInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=NBMVInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){NBMVInkW[slot]=w;NBMVInkH[slot]=h;} else {w=NBMVInkW[slot];h=NBMVInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>NBMVInkRight) NBMVInkRight=(int)(x+w);
      if(y+h>NBMVInkBottom) NBMVInkBottom=(int)(y+h);
   }
}
int NBMVPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=NBMVInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){NBMVInkW[slot]=w;NBMVInkH[slot]=h;} else {w=NBMVInkW[slot];h=NBMVInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string NBMVMono(){return "Consolas";}
double nbmVPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int NBMVS(int px){return PanelDpi((int)MathRound(px*nbmVPanelScale));}
int NBMVTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int NBMVPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string NBMVSeen[];
int nbmVSeenN=0;
string NBMVRowName(string key)
{
   string n=NBMVPanelPrefix()+"Row_"+key;
   if(nbmVSeenN>=ArraySize(NBMVSeen)) ArrayResize(NBMVSeen,nbmVSeenN+64);
   NBMVSeen[nbmVSeenN++]=n;
   return n;
}
void NBMVLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=NBMVRowName(key);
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
void NBMVRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=NBMVRowName(key);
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
void NBMVSweepRows()
{
   string pfxRow=NBMVPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<nbmVSeenN;s++) if(NBMVSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime NBMVSundayOfMonth(int year,int month,int nth)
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
bool NBMVEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=NBMVSundayOfMonth(d.year,3,-1)+3600;
   datetime end=NBMVSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool NBMVSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=NBMVSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=NBMVSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string NBMVPanelTzName(ENUM_PANEL_TZ tz)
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
bool NBMVPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=NBMVEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=NBMVEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=NBMVSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string NBMVNyClock(datetime serverNow)
{
   datetime ny=NBMVNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void NBMVPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=NBMVPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=NBMVNyClock(serverNow); tip=NBMVFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=NBMVFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !NBMVPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=NBMVFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=NBMVFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int NBMVBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"IN TRADE")>=0 || StringFind(u,"ARMED")>=0) return 2;
   return 1;
}
string NBMVBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"IN TRADE")>=0)       return "IN TRADE";
   if(StringFind(u,"ARMED")>=0)          return "ARMED";
   if(StringFind(u,"BLACKOUT")>=0)       return "NEWS BLACKOUT";
   if(StringFind(u,"DONE FOR TODAY")>=0) return "DONE FOR TODAY";
   if(StringFind(u,"PRE-SESSION")>=0)    return "PRE-SESSION";
   if(StringFind(u,"SESSION CLOSED")>=0) return "CLOSED";
   if(StringFind(u,"WINDOW OVER")>=0)    return "WINDOW OVER";
   if(StringFind(u,"WAITING")>=0)        return "WAITING";
   return u;
}
string NBMVMoney(double v,bool sign)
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

string NBMVFieldMeaning(string field)
{
   if(field=="Panel clock")       return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="Model")             return "Active Noise Band model name and chart timeframe.";
   if(field=="Session")           return "Current session window and timezone used by the model.";
   if(field=="Geometry")          return "Checkpoint schedule, bar length and band geometry settings.";
   if(field=="Checkpoint")        return "Current checkpoint clock and the next K-level to be evaluated.";
   if(field=="Levels")            return "Session reference close and current ATR used to build the bands.";
   if(field=="Band")              return "Next checkpoint band multiple in ATR and its upper and lower prices.";
   if(field=="Move")              return "Current session move from reference in ATR versus the next threshold.";
   if(field=="Position")          return "Open position side, volume, entry, stop and open R multiple, or flat state.";
   if(field=="Open PnL")          return "Live unrealized profit or loss on the open position in account currency.";
   if(field=="Risk")              return "Configured risk per trade as a percentage of current account balance.";
   if(field=="State")             return "Current strategy state or the latest entry-blocking reason.";
   if(field=="Hidden rows")       return "Detail rows omitted because the panel did not fit the chart height.";
   if(field=="Session reference") return "Reference price: close of the bar before the model session starts.";
   if(field=="Upper noise band")  return "Upper checkpoint band at reference plus the ATR threshold for this K level.";
   if(field=="Lower noise band")  return "Lower checkpoint band at reference minus the ATR threshold for this K level.";
   if(field=="Checkpoint divider")return "Vertical divider marking a model checkpoint time.";
   if(field=="Trade box")         return "Shaded open and closed trade span from entry to exit or current price.";
   if(field=="Entry line")        return "Trade entry level for the position.";
   if(field=="Fill marker")       return "Arrow marking the trade entry side, time and price.";
   if(field=="Initial stop line") return "Initial protective stop price recorded for the trade.";
   if(field=="Target line")       return "Take-profit price recorded for the trade.";
   return "Noise Band Momentum dashboard value. Current value is shown to the right.";
}
string NBMVFieldTip(string field,string value)
{
   return field + ": " + NBMVFieldMeaning(field) + "\nCurrent: " + value;
}
string NBMVTitleTip(bool collapsed)
{
   return "Noise Band Momentum dashboard: checkpoint clock, session bands, position and risk state.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string NBMVToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool nbmVPanelCollapsed=false,nbmVPanelAutoCollapsed=false,nbmVPanelRestack=false;
void NBMVChromeFrame(int x,int y,int w,int h)
{
   NBMVRectAt("SHD2",x+5,y+5,w,h,NBMV_SH2,NBMV_SH2);
   NBMVRectAt("SHD1",x+2,y+2,w,h,NBMV_SH1,NBMV_SH1);
   NBMVRectAt("BG",x,y,w,h,NBMV_P_CARD,NBMV_P_BORDER);
   NBMVRectAt("HDR",x,y,w,HH,NBMV_P_BG,NBMV_P_BORDER);
   NBMVRectAt("HAIR",x,y+HH,w,1,NBMV_P_BORDER,NBMV_P_BORDER);
}
void NBMVChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=NBMVPanelPrefix()+"Row_PanelToggle";
   NBMVLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",NBMV_P_BODY,ANCHOR_LEFT_UPPER,NBMVTitleTip(shownCollapsed));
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
   ObjectSetInteger(0,btn,OBJPROP_COLOR,NBMV_P_BODY);
   ObjectSetInteger(0,btn,OBJPROP_BGCOLOR,NBMV_P_BG);
   ObjectSetInteger(0,btn,OBJPROP_BORDER_COLOR,NBMV_P_BG);   // flat: only the +/- glyph shows
   ObjectSetInteger(0,btn,OBJPROP_STATE,false);
   ObjectSetString(0,btn,OBJPROP_TEXT,shownCollapsed?"+":"-");
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,NBMVToggleTip(shownCollapsed,nbmVPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(nbmVSeenN>=ArraySize(NBMVSeen)) ArrayResize(NBMVSeen,nbmVSeenN+64);
   NBMVSeen[nbmVSeenN++]=btn;
}
void NBMVDrawCollapsed(int x,int y,string header,int titleW)
{
   NBMVChromeFrame(x,y,titleW,HH);
   NBMVChromeTitle(x,y,titleW,header,true);
   NBMVInkSweep(NBMVPanelPrefix());
   int painted=NBMVPaintedW(NBMVPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         NBMVChromeFrame(x,y,titleW,HH);
         NBMVChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void NBMVPanel()
{
   if(nbmVPanelRestack){nbmVPanelRestack=false;ObjectsDeleteAll(0,NBMVPanelPrefix());}
   if(!NBMVisualEnabled()) return;
   NBMVThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="Noise Band Momentum"+" | "+_Symbol;
   string mono=NBMVMono();
   int titleW=NBMVTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   nbmVSeenN=0;

   if(nbmVPanelCollapsed)
   {
      nbmVPanelAutoCollapsed=false;
      NBMVDrawCollapsed(PX,PY,header,titleW);
      NBMVSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   datetime now = TimeCurrent();
   datetime utc = ClkStampToUtc(now);
   int minute = (utc > 0 ? NBMClockMinute(utc) : -1);
   int ymd    = (utc > 0 ? NBMClockYmd(utc) : 0);
   int nextK  = NBMVNextCheckpoint(minute);
   int sessions = NBMVSessionCache();
   double ref = 0.0, atr = 0.0;
   if(sessions > 0 && nbmVSessions[0].valid) { ref = nbmVSessions[0].ref; atr = nbmVSessions[0].atr; }
   double close = iClose(_Symbol, g_tf, 0);
   if(close <= 0.0) close = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double move = (atr > 0.0 && ref > 0.0 ? (close - ref) / atr : 0.0);
   double thr  = (atr > 0.0 ? NBMThreshold(nextK) * atr : 0.0);
   string dayKey = NBMStateKey(_Symbol, "day");
   bool tradedToday = (ymd > 0 && GlobalVariableCheck(dayKey) && (int)GlobalVariableGet(dayKey) == ymd);
   bool inTrade = false;
   double livePnl = 0.0, liveEntry = 0.0, liveSl = 0.0, liveVol = 0.0;
   int    liveSide = 0;
   if(PositionSelect(_Symbol) && PositionGetInteger(POSITION_MAGIC) == InpMagic)
   {
      inTrade  = true;
      livePnl  = PositionGetDouble(POSITION_PROFIT);
      liveEntry= PositionGetDouble(POSITION_PRICE_OPEN);
      liveSl   = PositionGetDouble(POSITION_SL);
      liveVol  = PositionGetDouble(POSITION_VOLUME);
      liveSide = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   }
   string state = "WAITING";
   if(inTrade)                                   state = "IN TRADE";
   else if(NewsGuardEntryBlocked())              state = "NEWS BLACKOUT";
   else if(tradedToday)                          state = "DONE FOR TODAY";
   else if(minute < NBMVStartMinute())           state = "PRE-SESSION";
   else if(minute >= g_closeMin)                 state = "SESSION CLOSED";
   else if(NBMVWindowOver(minute))               state = "WINDOW OVER";
   else if(nextK >= g_firstK && nextK <= g_lastK)state = "ARMED FOR K" + IntegerToString(nextK);
   cap[rn]="Model"; val[rn]=NBMVModelTag(); ink[rn]=NBMV_P_BODY; tf[rn]="Model"; rn++;
   cap[rn]="Session"; val[rn]=NBMVSessionTag(); ink[rn]=NBMV_P_MUTED; tf[rn]="Session"; rn++;
   cap[rn]="Geometry"; val[rn]=NBMVGeometryTag(); ink[rn]=NBMV_P_MUTED; tf[rn]="Geometry"; rn++;
   cap[rn]="Checkpoint";
   val[rn]=(minute < 0 ? "Clock unavailable"
            : (NBMVWindowOver(minute) ? StringFormat("%s %s | window over", NBMVClockName(), NBMVHhMm(minute))
                                      : StringFormat("%s %s | next K%d at %s", NBMVClockName(), NBMVHhMm(minute),
                                                     nextK, NBMVHhMm((NBMVStartMinute() + nextK * g_barMin) % 1440))));
   ink[rn]=NBMV_P_CELL; tf[rn]="Checkpoint"; rn++;
   cap[rn]="Levels";
   val[rn]=StringFormat("Ref %s | ATR %s", (ref > 0.0 ? DoubleToString(ref, _Digits) : "--"),
                        (atr > 0.0 ? DoubleToString(atr, _Digits) : "--"));
   ink[rn]=NBMV_P_MUTED; tf[rn]="Levels"; rn++;
   cap[rn]="Band";
   val[rn]=(thr > 0.0 ? StringFormat("K%d %.2f AT | %s / %s", nextK, NBMThreshold(nextK),
                                     DoubleToString(ref + thr, _Digits), DoubleToString(ref - thr, _Digits)) : "Not built yet");
   ink[rn]=NBMV_P_AMBER; tf[rn]="Band"; rn++;
   cap[rn]="Move";
   val[rn]=(atr > 0.0 ? StringFormat("%+.2f ATR | K%d threshold %.2f ATR", move, nextK, NBMThreshold(nextK)) : "N/A");
   ink[rn]=(atr > 0.0 && MathAbs(move) > NBMThreshold(nextK) ? NBMV_P_AMBER : NBMV_P_MUTED); tf[rn]="Move"; rn++;
   string posText = "Flat | no position";
   color  posInk = NBMV_P_MUTED;
   if(inTrade)
   {
      double liveRisk = (liveSl > 0.0 ? MathAbs(liveEntry - liveSl) : 0.0);
      double openR = (liveRisk > 0.0 ? (close - liveEntry) * liveSide / liveRisk : 0.0);
      posText = StringFormat("%s %.2f @ %s | SL %s | %+.2fR", (liveSide > 0 ? "LONG" : "SHORT"), liveVol,
                             DoubleToString(liveEntry, _Digits),
                             (liveSl > 0.0 ? DoubleToString(liveSl, _Digits) : "--"), openR);
      posInk = (livePnl >= 0.0 ? NBMV_P_POS : NBMV_P_NEG);
   }
   cap[rn]="Position"; val[rn]=posText; ink[rn]=posInk; tf[rn]="Position"; rn++;
   string rowField=(inTrade ? "Open PnL" : "Risk");
   cap[rn]=(inTrade ? "Open PnL" : "Risk");
   val[rn]=(inTrade
            ? StringFormat("%+.2f %s", livePnl, AccountInfoString(ACCOUNT_CURRENCY))
            : StringFormat("%.2f%% of %s %s", InpRiskPercent,
                           DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2), AccountInfoString(ACCOUNT_CURRENCY)));
   ink[rn]=(inTrade ? posInk : NBMV_P_MUTED); tf[rn]=rowField; rn++;
   cap[rn]="State"; val[rn]=state; ink[rn]=NBMV_P_BODY; tf[rn]="State"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   NBMVPanelClock(TimeCurrent(),clockCap,clockVal,clockTip);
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
   int bi=NBMVBadgeIndex(statusText);
   string badgeText=NBMVBadgeText(statusText);
   string badgeTip=NBMVFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?NBMV_P_AMBER:NBMV_P_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=NBMVS(12),kvGap=NBMVS(8),bdgPad=NBMVS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      nbmVPanelScale=bodyFont/9.0;
      padX=(tier==0)?NBMVS(12):NBMVS(8);
      kvGap=(tier==0)?NBMVS(8):NBMVS(6);
      bdgPad=(tier==0)?NBMVS(16):NBMVS(10);
      stacked=(tier>=3);
      int badgeW=NBMVTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,NBMVTextWidthF(clockCap,fs,mono)+kvGap+NBMVTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+NBMVS(12)+NBMVTextWidthF(clockCap,fs,mono)+NBMVS(6)+NBMVTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=NBMVTextWidthF(cap[i],fs,mono),vw=NBMVTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?NBMVS(12):NBMVS(8);
   int kvGapf=(fitTier==0)?NBMVS(8):NBMVS(6);
   int bdgPadf=(fitTier==0)?NBMVS(16):NBMVS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:NBMVTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(NBMVTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(NBMVTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && NBMVTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   nbmVPanelAutoCollapsed=!(fitsW && fitsH);
   if(nbmVPanelAutoCollapsed)
   {
      NBMVDrawCollapsed(PX,PY,header,titleW);
      NBMVSweepRows();
      ChartRedraw(0);
      return;
   }

   NBMVChromeFrame(PX,PY,panelW,panelH);
   NBMVChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=NBMVTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   NBMVRectAt("badge",leftX,badgeY,badgeW,badgeH,NBMV_P_BADGE_BG[bi],NBMV_P_BADGE_BD[bi],badgeTip);
   NBMVLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,NBMV_P_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+NBMVPanelTextH(fs))/2;
      int clockW=NBMVTextWidthF(clockShow,fs,mono);
      NBMVLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      NBMVLabelAt("clockK",rightX-clockW-NBMVS(6),yb,clockCap,fs,mono,NBMV_P_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      NBMVLabelAt("clockK",leftX,yb,clockCap,fs,mono,NBMV_P_BODY,ANCHOR_LEFT_LOWER,clockTip);
      NBMVLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   NBMVRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,NBMV_P_RULE,NBMV_P_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=NBMVFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         NBMVLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,NBMV_P_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            NBMVLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) NBMVLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,NBMV_P_MUTED,ANCHOR_LEFT_LOWER,tip);
            NBMVLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   NBMVRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,NBMV_P_RULE,NBMV_P_RULE);

   NBMVSweepRows();
   ChartRedraw(0);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(!NBMVisualEnabled())return;
   if(id==CHARTEVENT_OBJECT_CREATE && StringFind(sparam,NBMVPrefix())!=0)
   {nbmVPanelRestack=true;return;}
   if(id==CHARTEVENT_CHART_CHANGE)
   {NBMVPanel();ChartRedraw(0);return;}
   if(id==CHARTEVENT_OBJECT_CLICK && sparam==NBMVPanelPrefix()+"Row_PanelToggle")
   {
      ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
      if(nbmVPanelCollapsed){nbmVPanelCollapsed=false;nbmVPanelAutoCollapsed=false;}
      else if(nbmVPanelAutoCollapsed)return;
      else nbmVPanelCollapsed=true;
      NBMVPanel();ChartRedraw(0);
   }
}
void NBMVRectLabel(const string name, const int x, const int y, const int w, const int h,
                   const color bg, const color border)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, (long)bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)border);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 10000);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
}

void NBMVText(const string name, const int x, const int y, const string text,
              const int size, const color ink)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetString(0, name, OBJPROP_FONT, "Segoe UI Semibold");
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 10001);
   if(ObjectGetString(0, name, OBJPROP_TEXT) != text) ObjectSetString(0, name, OBJPROP_TEXT, text);
}

void NBMVLine(const string name, const datetime t0, const double p0,
              const datetime t1, const double p1, const color ink,
              const int width, const ENUM_LINE_STYLE style, const string tip)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_TREND, 0, t0, p0, t1, p1);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, name, 0, t0, p0);
   ObjectMove(0, name, 1, t1, p1);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}

void NBMVBox(const string name, const datetime t0, const double p0,
             const datetime t1, const double p1, const color ink, const string tip)
{
   datetime right = (t1 > t0 ? t1 : t0 + 60);
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, t0, p0, right, p1);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, name, 0, t0, p0);
   ObjectMove(0, name, 1, right, p1);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_FILL, false);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}

void NBMVArrow(const string name, const datetime t, const double p,
               const int code, const color ink, const string tip)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_ARROW, 0, t, p);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   }
   ObjectMove(0, name, 0, t, p);
   ObjectSetInteger(0, name, OBJPROP_ARROWCODE, code);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (long)ink);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
}

struct NBMVSession
{
   int      ymd;
   datetime start;
   datetime end;
   double   ref;
   double   atr;
   bool     valid;
};

// The scan walks model candles, so it is bounded in days as well as in bars: 20 model days is more
// than three sessions even across a long weekend, and the hard bar cap keeps a future fine-grained
// preset from turning one refresh into a full-history walk.
#define NBMV_SCAN_DAYS 20
#define NBMV_SCAN_BARS 3000

NBMVSession nbmVSessions[];           // newest first, at most three
bool        nbmVSessionsReady = false;

int NBMVStartMinute()
{
   int bar = MathMax(1, g_barMin);
   return((g_openMin / bar) * bar);
}

void NBMVInvalidateSessions()
{
   nbmVSessionsReady = false;
   ArrayResize(nbmVSessions, 0);
}

// The session start bar is the bar whose model-clock minute equals the open rounded down to the model
// candle grid (09:00 for the US H1 model, 09:00 for the DAX M30 model). The reference is the close of
// the bar before it, which is the candle the rule calls close(1 + K).
bool NBMVBuildSessions()
{
   ArrayResize(nbmVSessions, 0);
   int bars = Bars(_Symbol, g_tf);
   if(bars <= 2) return(false);                                        // series still loading
   if(ArraySize(g_atr) < 1 || g_atr[0] == INVALID_HANDLE) return(false);
   if(BarsCalculated(g_atr[0]) <= 0) return(false);                    // ATR still warming up
   if(ClkStampToUtc(TimeCurrent()) <= 0) return(false);                // broker clock not resolved yet
   int startMin = NBMVStartMinute();
   int closeMin = (g_closeMin > startMin ? g_closeMin : startMin + MathMax(1, g_barMin));
   int limit = MathMin(bars - 2, MathMin(NBMV_SCAN_DAYS * (1440 / MathMax(1, g_barMin)), NBMV_SCAN_BARS));
   for(int s = 0; s <= limit; s++)
   {
      datetime t = iTime(_Symbol, g_tf, s);
      if(t <= 0) break;
      datetime utc = ClkStampToUtc(t);
      if(utc <= 0) continue;
      if(NBMClockMinute(utc) != startMin) continue;
      int ymd = NBMClockYmd(utc);
      bool seen = false;
      for(int j = 0; j < ArraySize(nbmVSessions); j++) if(nbmVSessions[j].ymd == ymd) seen = true;
      if(seen) continue;
      NBMVSession ss;
      ss.ymd = ymd;
      ss.start = t;
      ss.end = t + (datetime)((closeMin - startMin) * 60);
      ss.ref = iClose(_Symbol, g_tf, s + 1);
      ss.atr = NBMAtr(0, s + 1);
      ss.valid = (ss.ref > 0.0 && ss.atr > 0.0);
      int size = ArraySize(nbmVSessions);
      ArrayResize(nbmVSessions, size + 1);
      nbmVSessions[size] = ss;
      if(ArraySize(nbmVSessions) >= 3) break;                          // current plus two prior sessions
   }
   return(true);
}

// One scan per candle, not per tick: the cache is invalidated on a new bar and retried only while the
// series or the ATR is still warming up.
int NBMVSessionCache()
{
   if(!nbmVSessionsReady && NBMVBuildSessions())
      nbmVSessionsReady = true;
   return(ArraySize(nbmVSessions));
}

string NBMVClockName() { return(g_clock == NBM_SESSION_EU ? "CET" : "NY"); }

string NBMVHhMm(const int minute) { return(StringFormat("%02d:%02d", minute / 60, minute % 60)); }

void NBMVBand()
{
   int n = NBMVSessionCache();
   datetime now = TimeCurrent();
   int barSec = PeriodSeconds(g_tf);
   if(barSec <= 0) barSec = MathMax(1, g_barMin) * 60;
   for(int i = 0; i < n; i++)
   {
      if(!nbmVSessions[i].valid) continue;
      string tag = IntegerToString(nbmVSessions[i].ymd);
      datetime drawEnd = nbmVSessions[i].end;
      if(drawEnd > now) drawEnd = now;
      if(drawEnd <= nbmVSessions[i].start) continue;
      NBMVLine(NBMVPrefix() + "REF_" + tag, nbmVSessions[i].start, nbmVSessions[i].ref,
               drawEnd, nbmVSessions[i].ref, NBMV_REF, 1, STYLE_DOT,
               NBMVFieldTip("Session reference", StringFormat("close of the bar before %s | %s", NBMVHhMm(NBMVStartMinute()),
                            DoubleToString(nbmVSessions[i].ref, _Digits))));
      for(int k = g_firstK; k <= g_lastK; k++)
      {
         datetime t0 = nbmVSessions[i].start + (datetime)((k - 1) * barSec);
         datetime t1 = nbmVSessions[i].start + (datetime)(k * barSec);
         if(t1 > nbmVSessions[i].end) t1 = nbmVSessions[i].end;
         if(t1 > now) t1 = now;
         if(t1 <= t0) continue;
         double thr = NBMThreshold(k) * nbmVSessions[i].atr;
         double up = nbmVSessions[i].ref + thr;
         double dn = nbmVSessions[i].ref - thr;
         color  ink = (k == g_lastK ? NBMV_BANDHI : NBMV_BAND);
         NBMVLine(NBMVPrefix() + "UP_" + tag + "_" + IntegerToString(k), t0, up, t1, up, ink, 1,
                  STYLE_SOLID, NBMVFieldTip("Upper noise band", StringFormat("K%d | %.2f ATR | %s", k, NBMThreshold(k), DoubleToString(up, _Digits))));
         NBMVLine(NBMVPrefix() + "DN_" + tag + "_" + IntegerToString(k), t0, dn, t1, dn, ink, 1,
                  STYLE_SOLID, NBMVFieldTip("Lower noise band", StringFormat("K%d | %.2f ATR | %s", k, NBMThreshold(k), DoubleToString(dn, _Digits))));
      }
   }
}

void NBMVCheckpoints()
{
   int n = NBMVSessionCache();
   datetime now = TimeCurrent();
   for(int i = 0; i < n; i++)
   {
      if(!nbmVSessions[i].valid) continue;
      string tag = IntegerToString(nbmVSessions[i].ymd);
      for(int k = g_firstK; k <= g_lastK; k++)
      {
         datetime tk = nbmVSessions[i].start + (datetime)(k * g_barMin * 60);
         if(tk > now || tk > nbmVSessions[i].end) continue;
         string ck = NBMVPrefix() + "CK_" + tag + "_" + IntegerToString(k);
         if(ObjectFind(0, ck) < 0)
         {
            ObjectCreate(0, ck, OBJ_VLINE, 0, tk, 0);
            ObjectSetInteger(0, ck, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, ck, OBJPROP_HIDDEN, true);
         }
         ObjectMove(0, ck, 0, tk, 0);
         ObjectSetInteger(0, ck, OBJPROP_COLOR, (long)C'46,56,74');
         ObjectSetInteger(0, ck, OBJPROP_STYLE, STYLE_DOT);
         ObjectSetInteger(0, ck, OBJPROP_WIDTH, 1);
         ObjectSetInteger(0, ck, OBJPROP_BACK, true);
         ObjectSetInteger(0, ck, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
         ObjectSetString(0, ck, OBJPROP_TOOLTIP,
                          NBMVFieldTip("Checkpoint divider", StringFormat("K%d | %s | band %.2f ATR", k,
                                       NBMVHhMm((NBMVStartMinute() + k * g_barMin) % 1440), NBMThreshold(k))));
      }
   }
}

struct NBMVTrade
{
   ulong    id;
   int      side;
   datetime tin;
   datetime tout;
   double   pin;
   double   pout;
   double   sl;
   double   tp;
   double   vol;
   bool     open;
};

int NBMVTradeIndex(NBMVTrade &list[], const ulong id)
{
   for(int i = 0; i < ArraySize(list); i++) if(list[i].id == id) return(i);
   return(-1);
}

int NBMVCollectTrades(NBMVTrade &out[], const datetime floorTime)
{
   ArrayResize(out, 0);
   datetime now = TimeCurrent();
   if(!HistorySelect(floorTime, now + 60)) return(0);   // nothing outside the three-session window
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0) continue;
      if((long)HistoryDealGetInteger(ticket, DEAL_MAGIC) != InpMagic) continue;
      if(HistoryDealGetString(ticket, DEAL_SYMBOL) != _Symbol) continue;
      ulong  id    = (ulong)HistoryDealGetInteger(ticket, DEAL_POSITION_ID);
      long   entry = HistoryDealGetInteger(ticket, DEAL_ENTRY);
      double price = HistoryDealGetDouble(ticket, DEAL_PRICE);
      double vol   = HistoryDealGetDouble(ticket, DEAL_VOLUME);
      datetime t   = (datetime)HistoryDealGetInteger(ticket, DEAL_TIME);
      int side = (HistoryDealGetInteger(ticket, DEAL_TYPE) == DEAL_TYPE_BUY) ? 1 : -1;
      int idx = NBMVTradeIndex(out, id);
      if(entry == DEAL_ENTRY_IN)
      {
         if(idx >= 0) continue;
         NBMVTrade tr;
         tr.id = id; tr.side = side; tr.tin = t; tr.tout = 0;
         tr.pin = price; tr.pout = 0.0; tr.vol = vol; tr.open = true;
         tr.sl = HistoryDealGetDouble(ticket, DEAL_SL);
         tr.tp = HistoryDealGetDouble(ticket, DEAL_TP);
         int size = ArraySize(out);
         ArrayResize(out, size + 1);
         out[size] = tr;
      }
      else if(idx >= 0)
      {
         if(t >= out[idx].tout) { out[idx].tout = t; out[idx].pout = price; }
         out[idx].open = false;
      }
   }
   // Live positions are not in history yet: they are the same structure, still open.
   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0) continue;
      if(!PositionSelectByTicket(ticket)) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      ulong id = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      int idx = NBMVTradeIndex(out, id);
      if(idx >= 0)
      {
         out[idx].open = true;
         out[idx].sl = PositionGetDouble(POSITION_SL);
         out[idx].tp = PositionGetDouble(POSITION_TP);
         continue;
      }
      NBMVTrade tr;
      tr.id = id;
      tr.side = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
      tr.tin = (datetime)PositionGetInteger(POSITION_TIME);
      tr.tout = 0;
      tr.pin = PositionGetDouble(POSITION_PRICE_OPEN);
      tr.pout = 0.0;
      tr.vol = PositionGetDouble(POSITION_VOLUME);
      tr.sl = PositionGetDouble(POSITION_SL);
      tr.tp = PositionGetDouble(POSITION_TP);
      tr.open = true;
      int size = ArraySize(out);
      ArrayResize(out, size + 1);
      out[size] = tr;
   }
   return(ArraySize(out));
}

string NBMVTradeTip(const NBMVTrade &tr, string kind = "Trade box")
{
   string side = (tr.side > 0 ? "LONG" : "SHORT");
   string text = StringFormat("%s %.2f lots @ %s", side, tr.vol, DoubleToString(tr.pin, _Digits));
   if(!tr.open)
   {
      double risk = (tr.sl > 0.0 ? MathAbs(tr.pin - tr.sl) : 0.0);
      double r = (risk > 0.0 ? (tr.pout - tr.pin) * tr.side / risk : 0.0);   // no risk distance, no R
      text += StringFormat(" -> %s | %+.2fR", DoubleToString(tr.pout, _Digits), r);
   }
   else text += " | open";
   return NBMVFieldTip(kind, text);
}

void NBMVTrades()
{
   int sessions = NBMVSessionCache();
   if(sessions <= 0) return;
   datetime floorTime = nbmVSessions[sessions - 1].start;   // oldest of the three sessions drawn
   NBMVTrade list[];
   int n = NBMVCollectTrades(list, floorTime);
   datetime now = TimeCurrent();
   for(int i = 0; i < n; i++)
   {
      if(list[i].tin < floorTime) continue;
      string id = IntegerToString((long)list[i].id);
      color  ink = (list[i].open ? NBMV_INFO : (list[i].pout >= list[i].pin ? NBMV_GOOD : NBMV_BAD));
      datetime tout = (list[i].open ? now : list[i].tout);
      double   pout = (list[i].open ? SymbolInfoDouble(_Symbol, list[i].side > 0 ? SYMBOL_BID : SYMBOL_ASK) : list[i].pout);
      if(pout <= 0.0) pout = list[i].pin;
      NBMVBox(NBMVPrefix() + "BOX_" + id, list[i].tin, list[i].pin, tout, pout, ink, NBMVTradeTip(list[i], "Trade box"));
      NBMVLine(NBMVPrefix() + "EL_" + id, list[i].tin, list[i].pin, tout, list[i].pin, ink, 1, STYLE_DOT,
               NBMVTradeTip(list[i], "Entry line"));
      if(list[i].sl > 0.0)
         NBMVLine(NBMVPrefix() + "SL_" + id, list[i].tin, list[i].sl, tout, list[i].sl, NBMV_BAD, 1, STYLE_DOT,
                  NBMVFieldTip("Initial stop line", DoubleToString(list[i].sl, _Digits)));
      if(list[i].tp > 0.0)
         NBMVLine(NBMVPrefix() + "TP_" + id, list[i].tin, list[i].tp, tout, list[i].tp, NBMV_GOOD, 1, STYLE_DOT,
                  NBMVFieldTip("Target line", DoubleToString(list[i].tp, _Digits)));
      NBMVArrow(NBMVPrefix() + "AR_" + id, list[i].tin, list[i].pin, list[i].side > 0 ? 233 : 234, ink,
                NBMVTradeTip(list[i], "Fill marker"));
   }
}

string NBMVModelTag()
{
   string tf = StringSubstr(EnumToString(g_tf), 7);
   return(g_modelName + " | " + tf);
}

string NBMVSessionTag()
{
   return(StringFormat("%s %s-%s | %dm bars | K%d-K%d", NBMVClockName(), NBMVHhMm(g_openMin), NBMVHhMm(g_closeMin),
                       g_barMin, g_firstK, g_lastK));
}

string NBMVGeometryTag()
{
   string tail = (g_tpR > 0.0 ? StringFormat("TP %.1fR", g_tpR) : "no TP");
   if(g_trailAtr > 0.0) tail += StringFormat(" | trail %.1f AT from %.1fR", g_trailAtr, g_trailStartR);
   if(g_maxBars > 0)    tail += StringFormat(" | %d bars", g_maxBars);
   return(StringFormat("k %.2f | ATR %d | stop %.1f AT | %s", g_k, g_atrPeriod, g_stopAtr, tail));
}

// Clamped checkpoint index for the panel: the next one to be judged, or the last one once the
// window has passed. NBMVWindowOver() tells the two cases apart.
int NBMVNextCheckpoint(const int minute)
{
   int barMin = MathMax(1, g_barMin);
   if(minute < NBMVStartMinute()) return(g_firstK);
   int k = (minute - NBMVStartMinute()) / barMin + 1;
   if(k < g_firstK) k = g_firstK;
   if(k > g_lastK) k = g_lastK;
   return(k);
}

bool NBMVWindowOver(const int minute)
{
   if(minute < NBMVStartMinute()) return(false);
   int k = (minute - NBMVStartMinute()) / MathMax(1, g_barMin) + 1;
   return(k > g_lastK);
}

//+------------------------------------------------------------------+
//| Lifecycle                                                        |
//+------------------------------------------------------------------+
// The owned position opened or closed between two candles. Only this symbol and magic are watched,
// so another EA's fills never trigger a history query here.
bool NBMVTradeSignatureChanged()
{
   ulong posId = 0;
   datetime posTime = 0;
   if(PositionSelect(_Symbol) && PositionGetInteger(POSITION_MAGIC) == InpMagic)
   {
      posId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      posTime = (datetime)PositionGetInteger(POSITION_TIME);
   }
   bool changed = (posId != nbmVLastPosId || posTime != nbmVLastPosTime);
   nbmVLastPosId = posId;
   nbmVLastPosTime = posTime;
   return(changed);
}

// A new candle re-derives everything and rebuilds every object from scratch, so a session that has
// just left the three-session window cannot leave its band, checkpoints or trade boxes behind.
void NBMVRedraw()
{
   ObjectsDeleteAll(0, NBMVPrefix());
   NBMVBand();
   NBMVCheckpoints();
   NBMVTrades();
}

void NBMVisualInit()
{
   nbmVPanelCollapsed = false;
   nbmVPanelAutoCollapsed = false;
   nbmVLastBar = 0;
   nbmVLastPanel = 0;
   nbmVTradeDirty = true;
   nbmVLastPosId = 0;
   nbmVLastPosTime = 0;
   NBMVInvalidateSessions();
   ObjectsDeleteAll(0, NBMVPrefix());   // a crashed earlier run may have left objects behind
   if(!NBMVisualEnabled()) return;
   NBMVBand();
   NBMVCheckpoints();
   NBMVTrades();
   NBMVPanel();
   nbmVPendingDraw = !nbmVSessionsReady;   // history still loading: try again on the next second
   ChartRedraw(0);
}

void NBMVisualDeinit()
{
   ObjectsDeleteAll(0, NBMVPrefix());
   NBMVInvalidateSessions();
   nbmVTradeDirty = true;
   ChartRedraw(0);
}

void NBMVisualTick()
{
   if(!NBMVisualEnabled()) return;
   if(ArraySize(g_atr) < 1 || g_atr[0] == INVALID_HANDLE) return;
   datetime now = TimeCurrent();
   static int lastPW=-1,lastPH=-1;
   int pw=PanelPlotW(),ph=PanelPlotH();
   if(pw!=lastPW || ph!=lastPH){lastPW=pw;lastPH=ph;nbmVLastPanel=0;}
   if(now == nbmVLastPanel) return;         // the panel moves once a second, not on every tick
   nbmVLastPanel = now;
   bool posChanged = NBMVTradeSignatureChanged();
   datetime bar = iTime(_Symbol, g_tf, 0);
   if(bar > 0 && bar != nbmVLastBar)        // 0 = the model series is not loaded yet; pending draw retries
   {
      nbmVLastBar = bar;
      NBMVInvalidateSessions();             // one session scan per candle
      nbmVTradeDirty = true;
      NBMVRedraw();
      nbmVTradeDirty = false;
      nbmVPendingDraw = !nbmVSessionsReady;
   }
   else if(posChanged || nbmVTradeDirty)
   {
      NBMVTrades();                        // the only place HistorySelect runs, and only on a change
      nbmVTradeDirty = false;
   }
   if(nbmVPendingDraw && NBMVSessionCache() > 0)
   {
      nbmVPendingDraw = false;
      NBMVRedraw();
      nbmVTradeDirty = false;
   }
   NBMVPanel();
   ChartRedraw(0);
}

#endif // NBM_CHART_VISUALS
