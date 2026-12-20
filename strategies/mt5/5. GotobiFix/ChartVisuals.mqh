#ifndef GF_CHART_VISUALS
#define GF_CHART_VISUALS
// ChartVisuals.mqh - Gotobi Fix
// Author: Osamwonyi Eric (@You_FoundEric)
// Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)
//
// Read-only dashboard. Visuals never influence signals or execution: this file only reads state.
// Objects are prefixed per instance (symbol+magic); foreign objects are never touched.

string   gfPanelPrefix="";
bool     gfPanelDirty=true, gfPanelStarted=false, gfOldObjEvents=false, gfOldForeground=false;
datetime gfPanelSecond=0;
string GfPanelPrefix(){return gfPanelPrefix;}
bool GfVisual(){return ShowPanel && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE));}
string GfLegText(int leg)
{
   string n=leg==0?"LONG ":"SHORT";
   int s=gfLegState[leg];
   return n+" "+(s==0?"waiting":s==1?"IN FLIGHT":s==2?"filled":"BLOCKED");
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
datetime GfNewYork(datetime server){datetime utc=ClkStampToUtc(server);return(utc>0?ClkUtcToNy(utc):0);}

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
long GfInkW[128],GfInkH[128];
int  GfInkRight=0,GfInkBottom=0;
int GfInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void GfInkSweep(const string prefix)
{
   GfInkRight=0; GfInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=GfInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){GfInkW[slot]=w;GfInkH[slot]=h;} else {w=GfInkW[slot];h=GfInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>GfInkRight) GfInkRight=(int)(x+w);
      if(y+h>GfInkBottom) GfInkBottom=(int)(y+h);
   }
}
int GfPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=GfInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){GfInkW[slot]=w;GfInkH[slot]=h;} else {w=GfInkW[slot];h=GfInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

const int PX=10,PY=20,HH=32;   // panel origin and header band height (chart pixels)
string GfMono(){return "Consolas";}
double gfPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int GfS(int px){return PanelDpi((int)MathRound(px*gfPanelScale));}
int GfTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int GfPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <panel prefix>Row_<key>   |
//+------------------------------------------------------------------+
string GfSeen[];
int gfSeenN=0;
string GfRowName(string key)
{
   string n=GfPanelPrefix()+"Row_"+key;
   if(gfSeenN>=ArraySize(GfSeen)) ArrayResize(GfSeen,gfSeenN+64);
   GfSeen[gfSeenN++]=n;
   return n;
}
void GfLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=GfRowName(key);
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
void GfRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=GfRowName(key);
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
void GfSweepRows()
{
   string pfxRow=GfPanelPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<gfSeenN;s++) if(GfSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay EA clock)  |
//+------------------------------------------------------------------+
datetime GfSundayOfMonth(int year,int month,int nth)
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
bool GfEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=GfSundayOfMonth(d.year,3,-1)+3600;
   datetime end=GfSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool GfSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=GfSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=GfSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string GfPanelTzName(ENUM_PANEL_TZ tz)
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
bool GfPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=GfEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=GfEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=GfSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string GfNyClock(datetime serverNow)
{
   datetime ny=GfNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void GfPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=GfPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=GfNyClock(serverNow); tip=GfFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=GfFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !GfPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=GfFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=GfFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge and money formatting                                 |
//+------------------------------------------------------------------+
int GfBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"BLOCKED")>=0 || StringFind(u,"UNRESOLVED")>=0 || StringFind(u,"REJECT")>=0) return 0;
   if(StringFind(u,"IN POSITION")>=0 || StringFind(u,"WINDOW")>=0) return 2;
   return 1;
}
string GfBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"BLOCKED FOR TODAY")>=0) return "BLOCKED";
   if(StringFind(u,"PHASE UNRESOLVED")>=0)  return "CLOCK UNRESOLVED";
   if(StringFind(u,"GOTOBI LONG WINDOW")>=0) return "LONG WINDOW";
   if(StringFind(u,"GOTOBI SHORT WINDOW")>=0)return "SHORT WINDOW";
   if(StringFind(u,"IN POSITION")>=0)       return "IN POSITION";
   if(StringFind(u,"OUTSIDE GOTOBI")>=0)    return "IDLE";
   return u;
}
string GfMoney(double v,bool sign)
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

string GfFieldMeaning(string field)
{
   if(field=="Panel clock") return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use the EA clock.";
   if(field=="Server")     return "Current trade-server clock and the resolved UTC clock used for Gotobi windows.";
   if(field=="Tokyo")      return "Current Tokyo date/time and the active clock resolution profile.";
   if(field=="Today")      return "Whether today is a Gotobi day and which long/short window phase is active.";
   if(field=="Next")       return "Date of the next Gotobi day in Tokyo calendar terms.";
   if(field=="Legs")       return "LONG and SHORT leg state: waiting, in flight, filled or blocked.";
   if(field=="Position")   return "Current owned position side, volume, open profit/loss and protective stop.";
   if(field=="Hedge")      return "Configured leg mode, lot size and disaster-stop pips for the hedge basket.";
   if(field=="Recovery")   return "Recovery readiness state and number of owned positions found.";
   if(field=="Note")       return "Latest strategy note or execution message.";
   if(field=="Hidden rows")return "Detail rows omitted because the panel did not fit the chart height.";
   return "Gotobi Fix dashboard value. Current value is shown to the right.";
}
string GfFieldTip(string field,string value)
{
   return field + ": " + GfFieldMeaning(field) + "\nCurrent: " + value;
}
string GfTitleTip(bool collapsed)
{
   return "Gotobi Fix dashboard: Tokyo clock, Gotobi phase, hedge legs, position and recovery state.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string GfToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool gfPanelCollapsed=false,gfPanelAutoCollapsed=false,gfPanelRestack=false;
void GfChromeFrame(int x,int y,int w,int h)
{
   GfRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   GfRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   GfRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   GfRectAt("HDR",x,y,w,HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   GfRectAt("HAIR",x,y+HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void GfChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=GfPanelPrefix()+"Row_PanelToggle";
   GfLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,GfTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,GfToggleTip(shownCollapsed,gfPanelAutoCollapsed));
   // register the toggle name for the row sweep
   if(gfSeenN>=ArraySize(GfSeen)) ArrayResize(GfSeen,gfSeenN+64);
   GfSeen[gfSeenN++]=btn;
}
void GfDrawCollapsed(int x,int y,string header,int titleW)
{
   GfChromeFrame(x,y,titleW,HH);
   GfChromeTitle(x,y,titleW,header,true);
   GfInkSweep(GfPanelPrefix());
   int painted=GfPaintedW(GfPanelPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         GfChromeFrame(x,y,titleW,HH);
         GfChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
void GfPanelRefresh()
{
   if(gfPanelRestack){gfPanelRestack=false;ObjectsDeleteAll(0,GfPanelPrefix());}
   if(!GfVisual()) return;
   static int gfLastPW=-1,gfLastPH=-1;
   int gfPw=PanelPlotW(),gfPh=PanelPlotH();
   if(gfPw!=gfLastPW || gfPh!=gfLastPH){gfLastPW=gfPw;gfLastPH=gfPh;gfPanelDirty=true;}
   datetime gfNow=ClkNowServer(); if(gfNow<=0) gfNow=TimeCurrent();
   if(gfPanelSecond==gfNow && !gfPanelDirty) return;
   gfPanelSecond=gfNow; gfPanelDirty=false;
   PanelThemeApply();
   int plotW=PanelPlotW(),plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header="Gotobi Fix"+" | "+_Symbol;
   string mono=GfMono();
   int titleW=GfTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*PX;
   gfSeenN=0;

   if(gfPanelCollapsed)
   {
      gfPanelAutoCollapsed=false;
      GfDrawCollapsed(PX,PY,header,titleW);
      GfSweepRows();
      ChartRedraw(0);
      return;
   }

   // ---- own rows (KV cells): caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   datetime gfClock=ClkNowServer(); if(gfClock<=0) gfClock=TimeCurrent();
   datetime clock=gfClock;
   datetime gfUtc=ClkNowUtc(gfClock);
   string gfProfile=ClkText();
   string gfDay="--", gfNext="--"; color gfDayInk=CLR_TEXT_BODY; int gfPhase=GF_PHASE_UNKNOWN;
   if(gfUtc>0)
   {
      int gfYmd=GfTokyoYmd(gfUtc); gfPhase=GfSignalPhase(gfUtc,gfYmd);
      gfDay=(gfPhase==GF_PHASE_LONG?"GOTOBI - long window":gfPhase==GF_PHASE_SHORT?"GOTOBI - short window":
             (GfIsGotobi(gfYmd/10000,(gfYmd/100)%100,gfYmd%100)?"Gotobi day (outside windows)":gfPhase==GF_PHASE_UNKNOWN?
              "Phase unresolved":"Outside gotobi"));
      gfDayInk=(gfPhase==GF_PHASE_LONG?CLR_TEXT_POS:gfPhase==GF_PHASE_SHORT?CLR_TEXT_NEG:CLR_TEXT_BODY);
      int gfNy=0,gfNm=0,gfNd=0;
      if(GfNextGotobi(gfYmd/10000,(gfYmd/100)%100,gfYmd%100,gfNy,gfNm,gfNd)) gfNext=StringFormat("%04d-%02d-%02d",gfNy,gfNm,gfNd);
   }
   string gfPos="FLAT"; color gfPosInk=CLR_TEXT_BODY;
   if(gfOwnedN>0 && PositionSelectByTicket(gfOwned[0]))
   {
      bool gfLong=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      gfPos=StringFormat("%s %.2f | P/L %.2f | SL %s",gfLong?"LONG":"SHORT",gfOwnedVol,PositionGetDouble(POSITION_PROFIT),
                         PositionGetDouble(POSITION_SL)>0?DoubleToString(PositionGetDouble(POSITION_SL),_Digits):"none");
      gfPosInk=gfLong?CLR_TEXT_POS:CLR_TEXT_NEG;
   }
   string state=(gfLegState[0]==9||gfLegState[1]==9)?"BLOCKED FOR TODAY":
                (gfOwnedN>0?"IN POSITION":
                (gfPhase==GF_PHASE_LONG?"GOTOBI LONG WINDOW":gfPhase==GF_PHASE_SHORT?"GOTOBI SHORT WINDOW":
                (gfPhase==GF_PHASE_UNKNOWN?"PHASE UNRESOLVED":"OUTSIDE GOTOBI")));
   cap[rn]="Server"; val[rn]=TimeToString(gfClock,TIME_SECONDS)+" | "+(gfUtc>0?"UTC "+TimeToString(gfUtc,TIME_SECONDS):"UTC unresolved"); ink[rn]=(gfUtc>0?CLR_TEXT_BODY:CLR_TEXT_NEG); tf[rn]="Server"; rn++;
   cap[rn]="Tokyo"; val[rn]=(gfUtc>0?TimeToString(gfUtc+GF_JST_SEC,TIME_DATE|TIME_SECONDS):"--")+(gfProfile!=""?" | "+gfProfile:""); ink[rn]=(gfUtc>0?CLR_TEXT_BODY:CLR_TEXT_NEG); tf[rn]="Tokyo"; rn++;
   cap[rn]="Today"; val[rn]=gfDay; ink[rn]=gfDayInk; tf[rn]="Today"; rn++;
   cap[rn]="Next"; val[rn]=(gfNext=="--"?"--":gfNext+" (Tokyo)"); ink[rn]=CLR_TEXT_BODY; tf[rn]="Next"; rn++;
   cap[rn]="Legs"; val[rn]=GfLegText(0)+" | "+GfLegText(1); ink[rn]=(gfLegState[0]==9||gfLegState[1]==9?CLR_TEXT_NEG:CLR_TEXT_BODY); tf[rn]="Legs"; rn++;
   cap[rn]="Position"; val[rn]=gfPos; ink[rn]=gfPosInk; tf[rn]="Position"; rn++;
   cap[rn]="Hedge"; val[rn]=StringFormat("%s | lots %.2f | stop %s",Legs==GF_LEGS_BOTH?"both legs":"single leg",Lots,DisasterStopPips>0?DoubleToString(DisasterStopPips,1)+" pips":"none"); ink[rn]=CLR_TEXT_BODY; tf[rn]="Hedge"; rn++;
   cap[rn]="Recovery"; val[rn]=StringFormat("%s | owned %d",gfRecoveryReady?"ready":"WAIT",gfOwnedN); ink[rn]=(gfRecoveryReady?CLR_TEXT_BODY:CLR_TEXT_WARN); tf[rn]="Recovery"; rn++;
   cap[rn]="Note"; val[rn]=(gfNote==""?"-":gfNote); ink[rn]=CLR_TEXT_WARN; tf[rn]="Note"; rn++;
   string statusText=state;
   string clockCap="",clockVal="",clockTip="";
   GfPanelClock(clock,clockCap,clockVal,clockTip);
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
   int bi=GfBadgeIndex(statusText);
   string badgeText=GfBadgeText(statusText);
   string badgeTip=GfFieldTip("Status",statusText);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=8;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=GfS(12),kvGap=GfS(8),bdgPad=GfS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      gfPanelScale=bodyFont/9.0;
      padX=(tier==0)?GfS(12):GfS(8);
      kvGap=(tier==0)?GfS(8):GfS(6);
      bdgPad=(tier==0)?GfS(16):GfS(10);
      stacked=(tier>=3);
      int badgeW=GfTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,GfTextWidthF(clockCap,fs,mono)+kvGap+GfTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+GfS(12)+GfTextWidthF(clockCap,fs,mono)+GfS(6)+GfTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=GfTextWidthF(cap[i],fs,mono),vw=GfTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?GfS(12):GfS(8);
   int kvGapf=(fitTier==0)?GfS(8):GfS(6);
   int bdgPadf=(fitTier==0)?GfS(16):GfS(10);
   int innerW=panelW-2*padXf;
   int leftX=PX+padXf,rightX=PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:GfTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(GfTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(GfTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && GfTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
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
   gfPanelAutoCollapsed=!(fitsW && fitsH);
   if(gfPanelAutoCollapsed)
   {
      GfDrawCollapsed(PX,PY,header,titleW);
      GfSweepRows();
      ChartRedraw(0);
      return;
   }

   GfChromeFrame(PX,PY,panelW,panelH);
   GfChromeTitle(PX,PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=PY+headH,badgeH=PanelDpi(20);
   int badgeW=GfTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   GfRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   GfLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+GfPanelTextH(fs))/2;
      int clockW=GfTextWidthF(clockShow,fs,mono);
      GfLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      GfLabelAt("clockK",rightX-clockW-GfS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      GfLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      GfLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   GfRectAt("ruleA",PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=GfFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         GfLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            GfLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) GfLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            GfLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   GfRectAt("ruleB",PX+1,PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   GfSweepRows();
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Panel lifecycle: chart flags on start, objects removed on stop    |
//+------------------------------------------------------------------+
void GfPanelStart()
{
   gfPanelPrefix="GF_PANEL."+_Symbol+"."+IntegerToString(Magic)+".";
   if(!GfVisual()) return;
   gfOldObjEvents=(bool)ChartGetInteger(0,CHART_EVENT_OBJECT_CREATE);
   gfOldForeground=(bool)ChartGetInteger(0,CHART_FOREGROUND);
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,true);
   ChartSetInteger(0,CHART_FOREGROUND,false);
   gfPanelStarted=true;
}
void GfPanelStop()
{
   if(!gfPanelStarted) return;
   ObjectsDeleteAll(0,gfPanelPrefix);
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,gfOldObjEvents);
   ChartSetInteger(0,CHART_FOREGROUND,gfOldForeground);
   gfPanelStarted=false;
}

#endif
