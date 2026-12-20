#ifndef TT_CHART_VISUALS
#define TT_CHART_VISUALS
string TTPrefix(){return "TT_"+IntegerToString((long)Magic)+"_";}
bool TTVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER)||MQLInfoInteger(MQL_VISUAL_MODE));}
const int TT_PX=15,TT_PY=15,TT_HH=32;
const int TT_PANEL_FONT_PT=8;   // panel body text size in points (fixed standard; not an input)

//+------------------------------------------------------------------+
//| Panel theme and display clock                                     |
//| Presentation only: never changes a signal, an order or a risk.    |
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
color CLR_RULE         = C'30,38,52';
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
   CLR_RULE         = light ? C'150,159,176' : C'30,38,52';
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

//+------------------------------------------------------------------+
//| Measurement and plot reserve                                      |
//+------------------------------------------------------------------+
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
long TTInkW[128],TTInkH[128];
int  TTInkRight=0,TTInkBottom=0;
int TTInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void TTInkSweep(const string prefix)
{
   TTInkRight=0; TTInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=TTInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){TTInkW[slot]=w;TTInkH[slot]=h;} else {w=TTInkW[slot];h=TTInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>TTInkRight) TTInkRight=(int)(x+w);
      if(y+h>TTInkBottom) TTInkBottom=(int)(y+h);
   }
}
int TTPaintedW(string name)   // header extent only: widest ink as MT5 really painted it
{
   int slot=TTInkSlot(name);
   long w=ObjectGetInteger(0,name,OBJPROP_XSIZE),h=ObjectGetInteger(0,name,OBJPROP_YSIZE);
   if(w>0 && h>0){TTInkW[slot]=w;TTInkH[slot]=h;} else {w=TTInkW[slot];h=TTInkH[slot];}
   if(w<=0 || h<=0) return(0);
   return((int)w);
}

string TTMono(){return "Consolas";}
double ttPanelScale=1.0;   // horizontal spacing scale: body font / 9 pt (the design size)
int TTS(int px){return PanelDpi((int)MathRound(px*ttPanelScale));}
int TTTextWidthF(string text,int fs,string font)
{
   uint w=0,h=0;
   // Points, negative = tenths of a point, the same unit OBJPROP_FONTSIZE paints.
   if(!TextSetFont(font,-fs*10)||!TextGetSize(text,w,h)||w==0)
      return PanelDpi((int)(StringLen(text)*fs*0.75));
   return PanelDpi((int)w)+2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
int TTPanelTextH(int fs){return PanelDpi((int)MathRound(fs*1.75));}

//+------------------------------------------------------------------+
//| Object helpers: every dynamic object is <prefix>Row_<key>         |
//+------------------------------------------------------------------+
string TTSeen[];
int ttSeenN=0;
string TTRowName(string key)
{
   string n=TTPrefix()+"Row_"+key;
   if(ttSeenN>=ArraySize(TTSeen)) ArrayResize(TTSeen,ttSeenN+64);
   TTSeen[ttSeenN++]=n;
   return n;
}
void TTLabelAt(string key,int x,int y,string text,int fs,string font,color ink,ENUM_ANCHOR_POINT anchor,string tip)
{
   if(text=="") return;                      // an empty OBJ_LABEL paints the word "Label"
   string name=TTRowName(key);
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
void TTRectAt(string key,int x,int y,int w,int h,color bg,color border,string tip="\n")
{
   if(w<=0 || h<=0) return;
   string name=TTRowName(key);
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
void TTSweepRows()
{
   string pfxRow=TTPrefix()+"Row_";
   for(int i=ObjectsTotal(0,0,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,0,-1);
      if(StringFind(nm,pfxRow)!=0) continue;
      bool keep=false;
      for(int s=0;s<ttSeenN;s++) if(TTSeen[s]==nm){keep=true;break;}
      if(!keep) ObjectDelete(0,nm);
   }
}

//+------------------------------------------------------------------+
//| Display clock (display only; sessions and signals stay NY time)   |
//+------------------------------------------------------------------+
datetime TTSundayOfMonth(int year,int month,int nth)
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
bool TTEuDstActive(datetime utc)   // last Sunday March 01:00 UTC to last Sunday October 01:00 UTC
{
   MqlDateTime d; TimeToStruct(utc,d);
   datetime start=TTSundayOfMonth(d.year,3,-1)+3600;
   datetime end=TTSundayOfMonth(d.year,10,-1)+3600;
   return(utc>=start && utc<end);
}
bool TTSydneyDstActive(datetime utc)   // first Sunday October 02:00 AEST to first Sunday April 03:00 AEDT
{
   datetime stdLocal=utc+10*3600; MqlDateTime d; TimeToStruct(stdLocal,d);
   datetime endApr=TTSundayOfMonth(d.year,4,1)+2*3600;
   datetime startOct=TTSundayOfMonth(d.year,10,1)+2*3600;
   return(stdLocal<endApr || stdLocal>=startOct);
}
string TTPanelTzName(ENUM_PANEL_TZ tz)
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
bool TTPanelZoneNow(ENUM_PANEL_TZ tz,datetime utc,int &offSec,string &tag)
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
         dst=TTEuDstActive(utc); offSec=dst?3600:0; tag=dst?"BST, UTC+1":"GMT, UTC+0"; return true;
      case PANEL_TZ_FRANKFURT:
         dst=TTEuDstActive(utc); offSec=dst?7200:3600; tag=dst?"CEST, UTC+2":"CET, UTC+1"; return true;
      case PANEL_TZ_SYDNEY:
         dst=TTSydneyDstActive(utc); offSec=dst?39600:36000; tag=dst?"AEDT, UTC+11":"AEST, UTC+10"; return true;
   }
   return false;
}
string TTNyClock(datetime serverNow)
{
   datetime ny=TTNewYork(serverNow);
   return(ny>0?TimeToString(ny,TIME_MINUTES):"clock unresolved");
}
void TTPanelClock(datetime serverNow,string &cap,string &val,string &tip)
{
   ENUM_PANEL_TZ tz=InpPanelTimezone;
   cap=TTPanelTzName(tz);
   if(tz==PANEL_TZ_NY){ val=TTNyClock(serverNow); tip=TTFieldTip("New York",val); return; }
   if(tz==PANEL_TZ_LOCAL){ val=TimeToString(TimeLocal(),TIME_MINUTES); tip=TTFieldTip("Panel clock","Local / PC time "+val); return; }
   datetime utc=TimeGMT(); int off=0; string tag="";
   if(utc<=0 || !TTPanelZoneNow(tz,utc,off,tag)){ val="clock unresolved"; tip=TTFieldTip("Panel clock",cap+": "+val); return; }
   val=TimeToString(utc+off,TIME_MINUTES);
   tip=TTFieldTip("Panel clock",cap+" "+val+" ("+tag+")");
}

//+------------------------------------------------------------------+
//| Status badge                                                      |
//+------------------------------------------------------------------+
int TTBadgeIndex(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0 || StringFind(u,"REJECT")>=0 || StringFind(u,"FAILED")>=0 ||
      StringFind(u,"MISSING")>=0 || StringFind(u,"AMBIGUOUS")>=0 || StringFind(u,"MIXED")>=0 ||
      StringFind(u,"SKIPPED")>=0) return 0;
   if(StringFind(u,"LIVE")==0 || StringFind(u,"FLAT")==0 || StringFind(u,"ENTRY SUBMITTED")>=0 ||
      StringFind(u,"RECOVERED")>=0 || StringFind(u,"SIGNAL ARMED")>=0) return 2;
   return 1;
}
string TTBadgeText(string s)
{
   string u=s; StringToUpper(u);
   if(StringFind(u,"DISCONNECTED")==0)                  return "DISCONNECTED";
   if(StringFind(u,"WAITING FOR AUTOMATIC NY CLOCK")==0)return "CLOCK UNRESOLVED";
   if(StringFind(u,"LIVE")==0)                          return "LIVE";
   if(StringFind(u,"FLAT")==0)                          return "FLAT";
   if(StringFind(u,"STARTING")==0)                      return "STARTING";
   if(StringFind(u,"ENTRY SUBMITTED")>=0)               return "ENTRY SUBMITTED";
   if(StringFind(u,"ENTRY REJECTED")>=0)                return "ENTRY REJECTED";
   if(StringFind(u,"MONDAY REJECTED")>=0)               return "MONDAY REJECTED";
   if(StringFind(u,"SIGNAL ARMED")>=0)                  return "SIGNAL ARMED";
   if(StringFind(u,"SIGNAL CONSUMED")>=0)               return "NEWS BLACKOUT";
   if(StringFind(u,"RECOVERY STORAGE FAILED")==0)       return "STORAGE FAILED";
   if(StringFind(u,"RECOVERED")==0)                     return "RECOVERED";
   if(StringFind(u,"SKIPPED")==0)                       return "SKIPPED";
   if(StringFind(u,"MISSING")==0)                       return "HISTORY MISSING";
   if(StringFind(u,"AMBIGUOUS")==0 || StringFind(u,"MIXED")==0) return "OWNERSHIP FAULT";
   if(StringFind(u,"WAITING")==0)                       return "WAITING";
   return u;
}

//+------------------------------------------------------------------+
//| Tooltips: meaning plus current value on every label               |
//+------------------------------------------------------------------+
string TTFieldMeaning(string field)
{
   if(field=="New York")             return "Current New York time used to anchor the Tuesday Turnaround session.";
   if(field=="Panel clock")          return "Display-only clock in the timezone chosen in the EA settings. Sessions and signals still use New York time.";
   if(field=="Server")               return "Current broker server clock time.";
   if(field=="State")                return "Active turnaround model and current session state.";
   if(field=="Risk")                 return "Current volume sizing rule and resulting lot size for this symbol.";
   if(field=="Position")             return "Whether this EA currently owns an open position and its entry.";
   if(field=="Stop")                 return "Protective stop-loss price for the owned position.";
   if(field=="News")                 return "News guard status: clear, blackout active, or feed unavailable and entry blocked.";
   if(field=="Preview")              return "Latest Monday daily-bar preview of high, low and internal bar strength.";
   if(field=="Status")               return "Current trading state or the latest entry-blocking reason.";
   if(field=="Friday open line")     return "Opening price of the preceding Friday reference bar.";
   if(field=="Monday open line")     return "Opening price of the current Monday bar.";
   if(field=="Monday high line")     return "High price of the current Monday bar.";
   if(field=="Monday low line")      return "Low price of the current Monday bar.";
   if(field=="Monday close live line")return "Live close price of the current Monday bar.";
   if(field=="Entry")                return "Live position entry price.";
   if(field=="Title")                return "Tuesday Turnaround dashboard title and symbol.";
   return "Tuesday Turnaround dashboard value. Current value is shown to the right.";
}
string TTFieldTip(string field,string value)
{
   return field + ": " + TTFieldMeaning(field) + "\nCurrent: " + value;
}
string TTPanelTitleTip(bool collapsed)
{
   return "Tuesday Turnaround dashboard: Friday/Monday reference levels, model state, risk and news status.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string TTPanelToggleTip(bool collapsed,bool autoCollapsed)
{
   if(autoCollapsed && !collapsed)
      return "Panel collapsed automatically: the chart window is too small to show it. Enlarge the chart to expand it.";
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}

//+------------------------------------------------------------------+
//| Chrome                                                            |
//+------------------------------------------------------------------+
bool ttPanelCollapsed=false,ttPanelAutoCollapsed=false;
void TTChromeFrame(int x,int y,int w,int h)
{
   TTRectAt("SHD2",x+5,y+5,w,h,CLR_SHADOW2,CLR_SHADOW2);
   TTRectAt("SHD1",x+2,y+2,w,h,CLR_SHADOW1,CLR_SHADOW1);
   TTRectAt("BG",x,y,w,h,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   TTRectAt("HDR",x,y,w,TT_HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   TTRectAt("HAIR",x,y+TT_HH,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
}
void TTChromeTitle(int x,int y,int w,string header,bool shownCollapsed)
{
   string btn=TTPrefix()+"Row_PanelToggle";
   TTLabelAt("Header",x+8,y+8,header,9,"Segoe UI Semibold",CLR_TEXT_BODY,ANCHOR_LEFT_UPPER,TTPanelTitleTip(shownCollapsed));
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
   ObjectSetString(0,btn,OBJPROP_TOOLTIP,TTPanelToggleTip(shownCollapsed,ttPanelAutoCollapsed));
   // register the toggle name for the row sweep
   string keep=TTPrefix()+"Row_PanelToggle";
   if(ttSeenN>=ArraySize(TTSeen)) ArrayResize(TTSeen,ttSeenN+64);
   TTSeen[ttSeenN++]=keep;
}
void TTDrawCollapsed(int x,int y,string header,int titleW)
{
   TTChromeFrame(x,y,titleW,TT_HH);
   TTChromeTitle(x,y,titleW,header,true);
   TTInkSweep(TTPrefix());
   int painted=TTPaintedW(TTPrefix()+"Row_Header");
   if(painted>0)
   {
      int fit=painted+8+29+8;
      if(fit>titleW)
      {
         titleW=fit;
         TTChromeFrame(x,y,titleW,TT_HH);
         TTChromeTitle(x,y,titleW,header,true);
      }
   }
}

//+------------------------------------------------------------------+
//| Panel render: status badge, display clock, own rows as KV cells   |
//+------------------------------------------------------------------+
string ttPreviewText="";
void TTUpdatePanel(datetime now)
{
   if(!TTVisualEnabled()) return;
   PanelThemeApply();
   int plotW=PanelPlotW(), plotH=PanelPlotH();
   if(plotW<=0 || plotH<=0) return;

   string header=TTName+" | "+_Symbol;
   string mono=TTMono();
   int titleW=TTTextWidthF(header,9,"Segoe UI Semibold")+8+29+8;
   int availW=plotW-2*TT_PX;
   ttSeenN=0;

   if(ttPanelCollapsed)
   {
      ttPanelAutoCollapsed=false;
      TTDrawCollapsed(TT_PX,TT_PY,header,titleW);
      TTSweepRows();
      ChartRedraw();
      return;
   }

   // ---- own rows: caption | value
   string cap[12],val[12],tf[12]; color ink[12]; int rn=0;
   string position="Flat",stop="--";
   if(TTOwnPosition() && PositionSelectByTicket(TTOwnPositionTicket()))
   {
      position=StringFormat("Long %.2f @ %.*f",PositionGetDouble(POSITION_VOLUME),_Digits,PositionGetDouble(POSITION_PRICE_OPEN));
      stop=DoubleToString(PositionGetDouble(POSITION_SL),_Digits);
   }
   cap[rn]="State";    val[rn]=TTModelLabel(); ink[rn]=CLR_TEXT_BODY;  tf[rn]="State";    rn++;
   cap[rn]="Risk";     val[rn]=TTSizingLabel(); ink[rn]=CLR_TEXT_BODY; tf[rn]="Risk";     rn++;
   cap[rn]="Position"; val[rn]=position;        ink[rn]=CLR_TEXT_POS;  tf[rn]="Position"; rn++;
   cap[rn]="Stop";     val[rn]=stop;            ink[rn]=CLR_TEXT_NEG;  tf[rn]="Stop";     rn++;
   cap[rn]="Server";   val[rn]=TimeToString(now,TIME_SECONDS); ink[rn]=CLR_TEXT_MUTED; tf[rn]="Server"; rn++;
   if(News_Impact!=NEWS_DISABLED)
   {
      bool activeEvent=(ttNewsBlocked && ttNewsActive!="");
      string newsText=activeEvent?"Blackout":ttNewsBlocked?"Unavailable (blocked)":"Clear | "+ttNewsProvider;
      ink[rn]=activeEvent?CLR_TEXT_NEG:ttNewsBlocked?CLR_TEXT_TITLE:CLR_TEXT_POS;
      cap[rn]="News"; val[rn]=newsText; tf[rn]="News"; rn++;
   }
   if(ttPreviewText!="")
   {
      cap[rn]="Preview"; val[rn]=ttPreviewText; ink[rn]=CLR_TEXT_TITLE; tf[rn]="Preview"; rn++;
   }
   cap[rn]="Status"; val[rn]=ttStatus; ink[rn]=CLR_TEXT_BODY; tf[rn]="Status"; rn++;

   string clockCap="",clockVal="",clockTip="";
   TTPanelClock(now,clockCap,clockVal,clockTip);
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
   int bi=TTBadgeIndex(ttStatus);
   string badgeText=TTBadgeText(ttStatus);
   string badgeTip=TTFieldTip("Status",ttStatus);
   color clockInk=(StringFind(clockVal,"unresolved")>=0)?CLR_TEXT_TITLE:CLR_TEXT_MUTED;

   // ---- width tiers: normal, tighter, 7 pt, stacked cells
   int bodyFont=TT_PANEL_FONT_PT;
   if(plotW<500) bodyFont=MathMin(bodyFont,8);
   int fs=bodyFont,padX=TTS(12),kvGap=TTS(8),bdgPad=TTS(16),need=0,fitTier=3;
   bool stacked=false;
   for(int tier=0;tier<4;tier++)
   {
      fs=(tier>=2)?MathMin(bodyFont,7):bodyFont;
      ttPanelScale=bodyFont/9.0;
      padX=(tier==0)?TTS(12):TTS(8);
      kvGap=(tier==0)?TTS(8):TTS(6);
      bdgPad=(tier==0)?TTS(16):TTS(10);
      stacked=(tier>=3);
      int badgeW=TTTextWidthF(badgeText,fs,mono)+bdgPad;
      int widthA=0;
      if(stacked)
         widthA=2*padX+MathMax(badgeW,TTTextWidthF(clockCap,fs,mono)+kvGap+TTTextWidthF(clockVal,fs,mono));
      else
         widthA=2*padX+badgeW+TTS(12)+TTTextWidthF(clockCap,fs,mono)+TTS(6)+TTTextWidthF(clockShow,fs,mono);
      int widthKV=0;
      for(int i=0;i<rn;i++)
      {
         int cw=TTTextWidthF(cap[i],fs,mono),vw=TTTextWidthF(val[i],fs,mono);
         int rowW=stacked?MathMax(cw,vw):(cw+kvGap+vw);
         if(rowW>widthKV) widthKV=rowW;
      }
      widthKV+=2*padX;
      need=MathMax(widthA,MathMax(widthKV,titleW));
      if(need<=availW){ fitTier=tier; break; }
   }
   int panelW=need;
   if(panelW>availW) panelW=availW;
   int padXf=(fitTier==0)?TTS(12):TTS(8);
   int kvGapf=(fitTier==0)?TTS(8):TTS(6);
   int bdgPadf=(fitTier==0)?TTS(16):TTS(10);
   int innerW=panelW-2*padXf;
   int leftX=TT_PX+padXf,rightX=TT_PX+panelW-padXf;
   int rowH=PanelDpi(20),lineH=PanelDpi(15);

   // ---- wrap values to the cell room: first line beside the caption, rest full width
   string vline[12][5]; int vcount[12];
   for(int i=0;i<rn;i++)
   {
      vcount[i]=0;
      int capW=(stacked?0:TTTextWidthF(cap[i],fs,mono));
      int limit0=innerW-(stacked?0:capW+kvGapf);
      if(limit0<60) limit0=60;
      if(TTTextWidthF(val[i],fs,mono)<=limit0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string words[]; int n=StringSplit(val[i],(ushort)' ',words);
      if(n<=0){ vline[i][0]=val[i]; vcount[i]=1; continue; }
      string cur="";
      for(int k=0;k<n;k++)
      {
         string cand=(cur==""?words[k]:cur+" "+words[k]);
         int lim=(vcount[i]==0)?limit0:innerW;
         if(TTTextWidthF(cand,fs,mono)<=lim){ cur=cand; continue; }
         if(cur!="" && vcount[i]<5){ vline[i][vcount[i]++]=cur; cur=""; }
         string rest=words[k];
         while(StringLen(rest)>0 && vcount[i]<5)
         {
            int lim2=(vcount[i]==0)?limit0:innerW;
            int cut=StringLen(rest);
            while(cut>1 && TTTextWidthF(StringSubstr(rest,0,cut),fs,mono)>lim2) cut--;
            if(cut>=StringLen(rest)){ cur=rest; break; }
            vline[i][vcount[i]++]=StringSubstr(rest,0,cut);
            rest=StringSubstr(rest,cut);
         }
      }
      if(cur!="" && vcount[i]<5) vline[i][vcount[i]++]=cur;
      if(vcount[i]==0){ vline[i][0]=val[i]; vcount[i]=1; }
   }

   // ---- section heights, then collapse outright if the chart cannot hold the frame
   int headH=TT_HH+1,bandA=PanelDpi(36),secA=bandA+(stacked?rowH:0);
   int bodyH=0;
   for(int i=0;i<rn;i++) bodyH+=(vcount[i]*lineH+PanelDpi(4));
   int panelH=headH+secA+1+bodyH+PanelDpi(8);
   bool fitsW=(need<=availW),fitsH=(TT_PY+panelH+PanelDpi(10)<=plotH);
   ttPanelAutoCollapsed=!(fitsW && fitsH);
   if(ttPanelAutoCollapsed)
   {
      TTDrawCollapsed(TT_PX,TT_PY,header,titleW);
      TTSweepRows();
      ChartRedraw();
      return;
   }

   TTChromeFrame(TT_PX,TT_PY,panelW,panelH);
   TTChromeTitle(TT_PX,TT_PY,panelW,header,false);

   // ---- A: status badge (left) and display clock (right)
   int secTop=TT_PY+headH,badgeH=PanelDpi(20);
   int badgeW=TTTextWidthF(badgeText,fs,mono)+bdgPadf;
   int badgeY=secTop+(bandA-badgeH)/2;
   TTRectAt("badge",leftX,badgeY,badgeW,badgeH,CLR_BADGE_BG[bi],CLR_BADGE_BD[bi],badgeTip);
   TTLabelAt("badgeT",leftX+badgeW/2,badgeY+badgeH/2,badgeText,fs,mono,CLR_BADGE_TX[bi],ANCHOR_CENTER,badgeTip);
   if(!stacked)
   {
      int yb=secTop+(secA+TTPanelTextH(fs))/2;
      int clockW=TTTextWidthF(clockShow,fs,mono);
      TTLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
      TTLabelAt("clockK",rightX-clockW-TTS(6),yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_RIGHT_LOWER,clockTip);
   }
   else
   {
      int yb=secTop+bandA+rowH-PanelDpi(4);
      TTLabelAt("clockK",leftX,yb,clockCap,fs,mono,CLR_TEXT_BODY,ANCHOR_LEFT_LOWER,clockTip);
      TTLabelAt("clockV",rightX,yb,clockShow,fs,mono,clockInk,ANCHOR_RIGHT_LOWER,clockTip);
   }
   TTRectAt("ruleA",TT_PX+1,secTop+secA-1,panelW-2,1,CLR_RULE,CLR_RULE);

   // ---- B: own KV rows. Caption left, value right on a shared bottom line.
   int y=secTop+secA+1;
   for(int i=0;i<rn;i++)
   {
      string tip=TTFieldTip(tf[i],val[i]);
      if(stacked)
      {
         int yCap=y+PanelDpi(14);
         TTLabelAt("r"+IntegerToString(i)+"k",leftX,yCap,cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
         for(int l=0;l<vcount[i];l++)
            TTLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,yCap+rowH+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         y+=rowH+vcount[i]*lineH+PanelDpi(4);
      }
      else
      {
         for(int l=0;l<vcount[i];l++)
         {
            if(l==0) TTLabelAt("r"+IntegerToString(i)+"k",leftX,y+PanelDpi(14),cap[i],fs,mono,CLR_TEXT_MUTED,ANCHOR_LEFT_LOWER,tip);
            TTLabelAt("r"+IntegerToString(i)+"v"+IntegerToString(l),rightX,y+PanelDpi(14)+l*lineH,vline[i][l],fs,mono,ink[i],ANCHOR_RIGHT_LOWER,tip);
         }
         y+=vcount[i]*lineH+PanelDpi(4);
      }
   }
   TTRectAt("ruleB",TT_PX+1,TT_PY+panelH-3,panelW-2,1,CLR_RULE,CLR_RULE);

   TTSweepRows();
   ChartRedraw();
}

//+------------------------------------------------------------------+
//| Chart annotations (unchanged: reference spans, entry, stop)       |
//+------------------------------------------------------------------+
void TTLine(string key,datetime left,datetime right,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID)
{
   string id=TTPrefix()+key;if(!TTVisualEnabled()||left<=0||right<=left||price<=0){ObjectDelete(0,id);return;}
   if(ObjectFind(0,id)<0)ObjectCreate(0,id,OBJ_TREND,0,left,price,right,price);
   ObjectMove(0,id,0,left,price);ObjectMove(0,id,1,right,price);ObjectSetInteger(0,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(0,id,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,id,OBJPROP_BACK,true);ObjectSetInteger(0,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);ObjectSetInteger(0,id,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,id,OBJPROP_COLOR,ink);ObjectSetInteger(0,id,OBJPROP_STYLE,style);ObjectSetInteger(0,id,OBJPROP_SELECTABLE,false);
   string lineField=key;
   if(key=="Friday open") lineField="Friday open line";
   else if(key=="Monday open") lineField="Monday open line";
   else if(key=="Monday high") lineField="Monday high line";
   else if(key=="Monday low") lineField="Monday low line";
   else if(key=="Monday close live") lineField="Monday close live line";
   ObjectSetString(0,id,OBJPROP_TOOLTIP,TTFieldTip(lineField,key+" | "+DoubleToString(price,_Digits)));
}
datetime TTProjectedExit(datetime monday)
{
   int days=(Model==T1_OnePercentDrop||Model==T2_BearishLowIBS)?1:4;datetime d=monday;
   for(int i=0;i<days;i++){do d+=86400;while(TTWeekday(d)==0||TTWeekday(d)==6);}
   return d+86400;
}
void TTInitVisuals()
{
   if(!TTVisualEnabled())return;
   TTUpdatePanel(TimeTradeServer());
}
void TTUpdateVisuals(datetime now)
{
   if(!TTVisualEnabled())return;
   TTDailyBar current;if(TTReadD1(0,current)&&TTWeekday(current.day)==1)
   {
      TTDailyBar friday;if(TTReadD1(1,friday)&&TTIsPrecedingFriday(friday.day,current.day))
      {
         ttFriday=friday;ttMonday=current;ttMondayDay=current.day;
         datetime right=TTProjectedExit(current.day);
         TTLine("Friday open",friday.day,right,friday.open,clrOrange,STYLE_DASH);
         TTLine("Monday open",current.day,right,current.open,clrDeepSkyBlue,STYLE_DOT);
         TTLine("Monday high",current.day,right,current.high,clrDeepSkyBlue,STYLE_DOT);
         TTLine("Monday low",current.day,right,current.low,clrDeepSkyBlue,STYLE_DOT);
         TTLine("Monday close live",current.day,right,current.close,clrGold,STYLE_DOT);
         double ibs=TTIBS(current);
         ttPreviewText=StringFormat("Mon H %.*f L %.*f IBS %.3f",_Digits,current.high,_Digits,current.low,ibs);
      }
   }
   datetime right=ttMondayDay>0?TTProjectedExit(ttMondayDay):now+86400;
   if(ttMondayDay>0)
   {
      TTLine("Friday open",ttFriday.day,right,ttFriday.open,clrOrange,STYLE_DASH);
      TTLine("Monday high",ttMonday.day,right,ttMonday.high,clrDeepSkyBlue,STYLE_DOT);
      TTLine("Monday low",ttMonday.day,right,ttMonday.low,clrDeepSkyBlue,STYLE_DOT);
   }
   if(TTOwnPosition() && PositionSelectByTicket(TTOwnPositionTicket()))
   {
      datetime left=(datetime)PositionGetInteger(POSITION_TIME);
      TTLine("Entry",left,right,PositionGetDouble(POSITION_PRICE_OPEN),clrWhite,STYLE_DOT);
      TTLine("Stop",left,right,PositionGetDouble(POSITION_SL),clrTomato,STYLE_SOLID);
   }
   else {ObjectDelete(0,TTPrefix()+"Entry");ObjectDelete(0,TTPrefix()+"Stop");}
   TTUpdatePanel(now);
}
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(id==CHARTEVENT_CHART_CHANGE && TTVisualEnabled())
   {TTUpdateVisuals(TimeTradeServer());return;}
   if(id!=CHARTEVENT_OBJECT_CLICK||sparam!=TTPrefix()+"Row_PanelToggle"||!TTVisualEnabled())return;
   ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
   if(ttPanelCollapsed){ttPanelCollapsed=false;ttPanelAutoCollapsed=false;}
   else if(ttPanelAutoCollapsed)return;
   else ttPanelCollapsed=true;
   TTUpdateVisuals(TimeTradeServer());
}
void TTDeinitVisuals(int reason)
{
   if(reason!=REASON_CHARTCHANGE || ChartSymbol(0)!=_Symbol || !ShowVisuals)ObjectsDeleteAll(0,TTPrefix());
}
#endif
