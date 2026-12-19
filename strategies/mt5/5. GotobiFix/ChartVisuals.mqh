#ifndef GF_CHART_VISUALS
#define GF_CHART_VISUALS
// ChartVisuals.mqh - Gotobi Fix
// Author: Osamwonyi Eric (@You_FoundEric)
// Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)
//
// Read-only dashboard. Visuals never influence signals or execution: this file only reads state.
// Objects are prefixed per instance (symbol+magic); foreign objects are never touched.

string gfPanelPrefix="";
bool   gfPanelDirty=true, gfPanelCollapsed=false, gfPanelStarted=false, gfOldObjEvents=false, gfOldForeground=false;
datetime gfPanelSecond=0;
int    gfVisualWrites=0;
// Panel geometry is measured: rows wrap, then the frame is sized to the text inside it.
const int GF_PAD=9;
// Header: left pad | title ink | GF_HDR_GAP | 22 px toggle | 8 px right pad. The collapsed width is
// exactly this, so the title never crowds the toggle.
const int GF_HDR_W=GF_PAD+10+22+8;
const int GF_HDR_R=8+22;

// Wrap only when a row would leave the visible chart, never at a fixed column:
// the frame then takes exactly the width of the text that is actually drawn.

//+------------------------------------------------------------------+
//| Panel theme                                                      |
//| DARK is the sleeve default. LIGHT is the dim-light card for pale  |
//| chart backgrounds. One input repaints every panel object.         |
//+------------------------------------------------------------------+
// Panel theme: presentation only. It repaints the dashboard; it never changes a signal,
// an order or a risk value. Read by PanelThemeApply() right before every paint.
enum ENUM_PANEL_THEME {
   PANEL_THEME_DARK  = 0,   // Dark - charcoal card, pale text
   PANEL_THEME_LIGHT = 1    // Dim light - pale card, dark text
};
input group " "
input group "Panel"
input ENUM_PANEL_THEME InpPanelTheme = PANEL_THEME_DARK; // Dashboard theme; display only, never affects signals

color CLR_SHADOW2      = C'6,6,6';
color CLR_SHADOW1      = C'12,12,12';
color CLR_PANEL_BG     = C'18,22,28';
color CLR_PANEL_CARD   = clrBlack;
color CLR_PANEL_BORDER = C'52,68,92';
color CLR_TEXT_TITLE   = C'239,159,39';
color CLR_TEXT_BODY    = C'190,210,236';
color CLR_TEXT_MUTED   = C'140,158,185';
color CLR_TEXT_POS     = C'93,202,165';
color CLR_TEXT_NEG     = C'226,75,74';
color CLR_TEXT_WARN    = C'214,186,112';
color CLR_TEXT_INFO    = C'126,186,236';

void PanelThemeApply()
{
   bool light = (InpPanelTheme == PANEL_THEME_LIGHT);
   CLR_SHADOW2      = light ? C'198,204,212' : C'6,6,6';
   CLR_SHADOW1      = light ? C'214,219,226' : C'12,12,12';
   CLR_PANEL_BG     = light ? C'226,231,238' : C'18,22,28';
   CLR_PANEL_CARD   = light ? C'246,248,251' : clrBlack;
   CLR_PANEL_BORDER = light ? C'150,162,178' : C'52,68,92';
   CLR_TEXT_TITLE   = light ? C'150,86,10'   : C'239,159,39';
   CLR_TEXT_BODY    = light ? C'38,46,58'    : C'190,210,236';
   CLR_TEXT_MUTED   = light ? C'104,116,134' : C'140,158,185';
   CLR_TEXT_POS     = light ? C'18,122,86'   : C'93,202,165';
   CLR_TEXT_NEG     = light ? C'178,44,44'   : C'226,75,74';
   CLR_TEXT_WARN    = light ? C'150,104,14'  : C'214,186,112';
   CLR_TEXT_INFO    = light ? C'24,92,150'   : C'126,186,236';
}
int GfPlotW()   // visible plot width: chart client minus the price scale
{
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   if(cw<=0) return(0);
   int res=56+(_Digits>3?(_Digits-3)*9:0);
   int pw=cw-res;
   return(pw>80?pw:80);
}
int GfPlotH()   // visible plot height: chart client minus the time scale
{
   int ch=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS);
   if(ch<=0) return(0);
   int ph=ch-26;
   return(ph>40?ph:40);
}
// MT5 lays a label out after it paints, so its real ink box only reads back on the next pass.
// Cache the painted size per object and fit the frame from it: the width then converges on what
// is actually drawn, and shrinking then re-expanding the chart returns to the same width.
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
int PanelWrapLimit(const int left,const int pad)
{
   int pw=GfPlotW();
   if(pw<=0) return(300);
   // 320 px caps a long line on a wide chart; on a narrow chart the wrap limit relaxes to the room
   // the plot actually gives the card, so the rows wrap less and never run under the price scale.
   int room=pw-left-6-2*pad;
   int limit=(int)MathMin(320,room);
   return(limit>30?limit:30);
}
int PanelFitWidth(const int left,const int content,const int pad,const int title)
{
   int want=(int)MathMax(title,content+2*pad);
   int ink=GfInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=GfPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

int    gfPanelW=300,gfPanelH=230,gfContentW=0;
string gfTitle="";
bool   gfMeasureOk=true;
double gfDpiScale=0.0;
bool   gfDpiCalibrated=false;
string gfEmitted[];

bool GfVisual() { return ShowPanel && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)); }
void GfVisualInt(string name,ENUM_OBJECT_PROPERTY_INTEGER prop,long value)
{
   if(ObjectGetInteger(0,name,prop)==value) return;
   if(ObjectSetInteger(0,name,prop,value)) gfVisualWrites++;
}
void GfVisualString(string name,ENUM_OBJECT_PROPERTY_STRING prop,string value)
{
   if(ObjectGetString(0,name,prop)==value) return;
   if(ObjectSetString(0,name,prop,value)) gfVisualWrites++;
}
void GfPanelDelete() { ObjectsDeleteAll(0,gfPanelPrefix); }
void GfPanelRect(string suffix,int x,int y,int w,int h,color bg,color border)
{
   // never paint over the price/time axes: the frame stops at the visible plot edge
   int __pb=GfPlotH()-4;
   if(__pb>0 && y+h>__pb){ h=__pb-y; if(h<1) h=1; }
   string name=gfPanelPrefix+suffix;
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   GfVisualInt(name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   GfVisualInt(name,OBJPROP_XDISTANCE,x); GfVisualInt(name,OBJPROP_YDISTANCE,y);
   GfVisualInt(name,OBJPROP_XSIZE,w); GfVisualInt(name,OBJPROP_YSIZE,h);
   GfVisualInt(name,OBJPROP_BGCOLOR,bg); GfVisualInt(name,OBJPROP_COLOR,border);
   GfVisualInt(name,OBJPROP_BORDER_TYPE,BORDER_FLAT); GfVisualInt(name,OBJPROP_ZORDER,10000);
   GfVisualInt(name,OBJPROP_BACK,false); GfVisualInt(name,OBJPROP_SELECTABLE,false); GfVisualInt(name,OBJPROP_HIDDEN,true);
}
void GfPanelLabel(string suffix,int x,int y,string text,int size,color ink)
{
   // rows that would sit on the time scale are dropped, never clipped by it
   int __lb=GfPlotH()-4;
   if(__lb>0 && y+PanelDpi(size*2)>__lb){ ObjectDelete(0,gfPanelPrefix+suffix); return; }
   string name=gfPanelPrefix+suffix;
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   GfVisualInt(name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   GfVisualInt(name,OBJPROP_XDISTANCE,x); GfVisualInt(name,OBJPROP_YDISTANCE,y);
   GfVisualInt(name,OBJPROP_FONTSIZE,size); GfVisualInt(name,OBJPROP_COLOR,ink);
   GfVisualInt(name,OBJPROP_ZORDER,10001); GfVisualInt(name,OBJPROP_BACK,false);
   GfVisualInt(name,OBJPROP_SELECTABLE,false); GfVisualInt(name,OBJPROP_HIDDEN,true);
   GfVisualString(name,OBJPROP_FONT,"Segoe UI Semibold"); GfVisualString(name,OBJPROP_TEXT,text);
}
bool GfChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="BG" || tail=="HDR" || tail=="TTL" || tail=="BTN"
       || tail=="SHD2" || tail=="SHD1" || tail=="HAIR";
}
int PanelDpi(int px)   // labels draw in real device pixels; TextGetSize reports 96-DPI points
{
   if(gfDpiScale<=0.0)
   {
      int dpi=(int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi<=0) dpi=96;
      gfDpiScale=(double)dpi/96.0;
   }
   return((int)MathRound((double)px*gfDpiScale));
}
void GfCalibrate()   // TERMINAL_SCREEN_DPI under-reports on RDP; CHART_DPI reports the raster scale
{
   if(gfDpiCalibrated) return;
   int cdpi=0;
   int tdpi=(int)TerminalInfoInteger(TERMINAL_SCREEN_DPI);
   string title="Gotobi Fix | "+_Symbol;
   uint w=0,h=0;
   bool ok=(TextSetFont("Segoe UI Semibold",-90) && TextGetSize(title,w,h));
   int drawn=(int)ObjectGetInteger(0,gfPanelPrefix+"TTL",OBJPROP_XSIZE);
   double s=0.0;
   if(drawn>0 && w>0) s=(double)drawn/(double)w;              // measured, when the label reports a box
   else if(cdpi>0)    s=(double)cdpi/96.0;                    // chart raster scale
   else if(tdpi>0)    s=(double)tdpi/96.0;
   if(s>0.5 && s<3.0){ gfDpiScale=s; gfDpiCalibrated=true; }
   PrintFormat("GF_CAL cdpi=%d tdpi=%d drawn=%d meas=%d,%d ok=%d scale=%.3f done=%d",
               cdpi,tdpi,drawn,(int)w,(int)h,(int)ok,gfDpiScale,(int)gfDpiCalibrated);
}

int GfTextWidth(string text,int size)
{
   if(!gfMeasureOk) return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -size * 10) || !TextGetSize(text,w,h) || w==0)
   {
      gfMeasureOk=false;
      return -1;
   }
   return PanelDpi((int)w);
}
int GfWidth(string text,int size)
{
   int w=GfTextWidth(text,size);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * size * 58 / 100));
}
string GfFitTitle(string full,int size,int maxW)   // keep the header (title + toggle) inside the plot
{
   if(GfWidth(full,size)+GF_HDR_W<=maxW) return(full);
   int avail=maxW-GF_HDR_W;
   if(avail<24) return("");
   string s=full;
   while(StringLen(s)>1 && GfWidth(s+"...",size)>avail) s=StringSubstr(s,0,StringLen(s)-1);
   return(s+"...");
}
void GfPush(string &lines[],string text)
{
   int size=ArraySize(lines); ArrayResize(lines,size+1); lines[size]=text;
}
int GfWrap(string text,int size,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(10,GF_PAD)-indent;
   string words[];
   int n=StringSplit(text,(ushort)' ',words);
   if(n<=0){GfPush(lines,text);return 1;}
   string line="";
   for(int i=0;i<n;i++)
   {
      string candidate=line==""?words[i]:line+" "+words[i];
      if(GfWidth(candidate,size)<=limit){line=candidate;continue;}
      if(line!=""){GfPush(lines,line);line="";}
      string rest=words[i];
      while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
      {
         int cut=StringLen(rest);
         while(cut>1 && GfWidth(StringSubstr(rest,0,cut),size)>limit) cut--;
         GfPush(lines,StringSubstr(rest,0,cut));
         rest=StringSubstr(rest,cut);
      }
   }
   if(line!="")GfPush(lines,line);
   if(ArraySize(lines)==0)GfPush(lines,"");
   return ArraySize(lines);
}
int GfCapW(string caption,int size)
{
   return(caption=="" ? 0 : GfWidth(caption+"  ",size));
}
string GfFieldMeaning(string field)
{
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
string GfToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int GfRow(string key,int x,int y,string caption,string text,int size,color ink,int step)
{
   int capW=GfCapW(caption,size);
   string tip=GfFieldTip(caption==""?"Hidden rows":caption,text);
   if(caption!="")
   {
      GfPanelLabel(key+"_C",x+GF_PAD,y,caption,size,CLR_TEXT_MUTED);
      GfVisualString(gfPanelPrefix+key+"_C",OBJPROP_TOOLTIP,tip);
      GfPush(gfEmitted,gfPanelPrefix+key+"_C");
   }
   string lines[];
   int count=GfWrap(text,size,lines,capW);
   for(int i=0;i<count;i++)
   {
      string suffix=key+"_"+IntegerToString(i);
      GfPanelLabel(suffix,x+GF_PAD+capW,y,lines[i],size,ink);
      GfVisualString(gfPanelPrefix+suffix,OBJPROP_TOOLTIP,tip);
      gfContentW=(int)MathMax(gfContentW,capW+GfWidth(lines[i],size));
      GfPush(gfEmitted,gfPanelPrefix+suffix);
      y += step;
   }
   return y+2;
}
void GfDropRows()
{
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,gfPanelPrefix)!=0 || GfChrome(StringSubstr(name,StringLen(gfPanelPrefix)))) continue;
      bool keep=false;
      for(int j=0;j<ArraySize(gfEmitted);j++) if(gfEmitted[j]==name){keep=true;break;}
      if(!keep) ObjectDelete(0,name);
   }
}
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
string GfLegText(int leg)
{
   string n=leg==0?"LONG ":"SHORT";
   int s=gfLegState[leg];
   return n+" "+(s==0?"waiting":s==1?"IN FLIGHT":s==2?"filled":"BLOCKED");
}
void GfPanelFrame(int x,int y,int w,int height,int hh)   // idempotent: called again once the rows fix the size
{
    PanelThemeApply();
   GfPanelRect("SHD2",x+5,y+5,w,height,CLR_SHADOW2,CLR_SHADOW2);
   GfPanelRect("SHD1",x+2,y+2,w,height,CLR_SHADOW1,CLR_SHADOW1);
   GfPanelRect("BG",x,y,w,height,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   GfPanelRect("HDR",x,y,w,hh,CLR_PANEL_BG,CLR_PANEL_BORDER);
   GfPanelRect("HAIR",x,y+hh,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
   GfPanelLabel("TTL",x+GF_PAD,y+8,gfTitle!=""?gfTitle:("Gotobi Fix | "+_Symbol),9,CLR_TEXT_BODY);
   GfVisualString(gfPanelPrefix+"TTL",OBJPROP_TOOLTIP,GfTitleTip(gfPanelCollapsed));
   string button=gfPanelPrefix+"BTN";
   if(ObjectFind(0,button)<0) ObjectCreate(0,button,OBJ_BUTTON,0,0,0);
   GfVisualInt(button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   GfVisualInt(button,OBJPROP_XDISTANCE,x+w-GF_HDR_R); GfVisualInt(button,OBJPROP_YDISTANCE,y+5);
   GfVisualInt(button,OBJPROP_XSIZE,22); GfVisualInt(button,OBJPROP_YSIZE,22);
   GfVisualInt(button,OBJPROP_FONTSIZE,12); GfVisualInt(button,OBJPROP_ZORDER,10002);
   GfVisualInt(button,OBJPROP_COLOR,CLR_TEXT_BODY); GfVisualInt(button,OBJPROP_BGCOLOR,CLR_PANEL_BG);
   GfVisualInt(button,OBJPROP_BORDER_COLOR,CLR_PANEL_BORDER); GfVisualInt(button,OBJPROP_STATE,false); GfVisualInt(button,OBJPROP_HIDDEN,true);
   GfVisualString(button,OBJPROP_TEXT,gfPanelCollapsed?"+":"-");
   GfVisualString(button,OBJPROP_TOOLTIP,GfToggleTip(gfPanelCollapsed));
}

void GfPanelRefresh()
{
   if(!GfVisual()) return;
   int plotW=GfPlotW(), plotH=GfPlotH();
   // A resize is part of the cache key: the panel re-fits on every size change even inside the
   // second it already rendered, so shrinking then re-expanding returns to the same width.
   static int lastPW=-1,lastPH=-1;
   if(plotW!=lastPW || plotH!=lastPH){ lastPW=plotW; lastPH=plotH; gfPanelDirty=true; }
   datetime now=ClkNowServer();
   if(now<=0) now=TimeCurrent();
   if(gfPanelSecond==now && !gfPanelDirty) return;
   gfPanelSecond=now;
   int writes=gfVisualWrites;
   const int x=10,hh=32;
   int y=(plotH<160 ? 6 : 20);
   int maxW=plotW-x-6; if(maxW<60) maxW=60;
   int maxH=plotH-y-6; if(maxH<40) maxH=40;
   int height=gfPanelCollapsed?hh:gfPanelH;
   int w=gfPanelW;
   ArrayResize(gfEmitted,0);
   gfContentW=0;
   gfTitle=GfFitTitle("Gotobi Fix | "+_Symbol,9,maxW);
   if(gfTitle=="") gfTitle="GotobiFix";
   GfPanelFrame(x,y,w,height,hh);
   if(gfPanelCollapsed) { GfDropRows(); }
   else
   {
      color body=CLR_TEXT_BODY, green=CLR_TEXT_POS, red=CLR_TEXT_NEG, amber=CLR_TEXT_WARN;
      datetime utc=ClkNowUtc(now);
      string profile=ClkText();
      string keys[12], caps[12], vals[12];
      color inks[12];
      int pri[12];
      int rc=0;
      keys[rc]="CLK"; caps[rc]="Server";
      vals[rc]=TimeToString(now,TIME_SECONDS)+"  |  "+(utc>0?"UTC "+TimeToString(utc,TIME_SECONDS):"UTC unresolved");
      inks[rc]=utc>0?body:red; pri[rc]=7; rc++;
      keys[rc]="TKY"; caps[rc]="Tokyo";
      vals[rc]=(utc>0?TimeToString(utc+GF_JST_SEC,TIME_DATE|TIME_SECONDS):"--")+(profile!=""?"  |  "+profile:"");
      inks[rc]=utc>0?body:red; pri[rc]=2; rc++;
      string day="--", nxt="--"; color dc=body;
      if(utc>0)
      {
         int ymd=GfTokyoYmd(utc); int ph=GfSignalPhase(utc,ymd);
         day=ph==GF_PHASE_LONG?"GOTOBI - long window":ph==GF_PHASE_SHORT?"GOTOBI - short window":
             (GfIsGotobi(ymd/10000,(ymd/100)%100,ymd%100)?"Gotobi day (outside windows)":ph==GF_PHASE_UNKNOWN?
              "Phase unresolved":"Outside gotobi");
         dc=ph==GF_PHASE_LONG?green:ph==GF_PHASE_SHORT?red:body;
         int ny,nm,nd;
         if(GfNextGotobi(ymd/10000,(ymd/100)%100,ymd%100,ny,nm,nd)) nxt=StringFormat("%04d-%02d-%02d",ny,nm,nd);
      }
      keys[rc]="DAY"; caps[rc]="Today"; vals[rc]=day; inks[rc]=dc; pri[rc]=10; rc++;
      keys[rc]="NXT"; caps[rc]="Next"; vals[rc]=(nxt=="--"?"--":nxt+"  (Tokyo)"); inks[rc]=body; pri[rc]=6; rc++;
      keys[rc]="LEG"; caps[rc]="Legs"; vals[rc]=GfLegText(0)+"  |  "+GfLegText(1);
      inks[rc]=(gfLegState[0]==9||gfLegState[1]==9)?red:body; pri[rc]=8; rc++;
      string pos="FLAT"; color pc=body;
      if(gfOwnedN>0 && PositionSelectByTicket(gfOwned[0]))
      {
         bool lg=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
         pos=StringFormat("%s %.2f  |  P/L %.2f  |  SL %s",lg?"LONG":"SHORT",gfOwnedVol,PositionGetDouble(POSITION_PROFIT),PositionGetDouble(POSITION_SL)>0?DoubleToString(PositionGetDouble(POSITION_SL),_Digits):"none");
         pc=lg?green:red;
      }
      keys[rc]="POS"; caps[rc]="Position"; vals[rc]=pos; inks[rc]=pc; pri[rc]=9; rc++;
      keys[rc]="CFG"; caps[rc]="Hedge";
      vals[rc]=StringFormat("%s  |  lots %.2f  |  stop %s",Legs==GF_LEGS_BOTH?"both legs":"single leg",Lots,DisasterStopPips>0?DoubleToString(DisasterStopPips,1)+" pips":"none");
      inks[rc]=body; pri[rc]=5; rc++;
      keys[rc]="SZ"; caps[rc]="Recovery";
      vals[rc]=StringFormat("%s  |  owned %d",gfRecoveryReady?"ready":"WAIT",gfOwnedN);
      inks[rc]=gfRecoveryReady?body:amber; pri[rc]=4; rc++;
      keys[rc]="NOTE"; caps[rc]="Note"; vals[rc]=(gfNote==""?"-":gfNote); inks[rc]=amber; pri[rc]=3; rc++;
      int step=PanelDpi(17), floorStep=PanelDpi(11);
      int dropped=0;
      string hidden="";
      while(true)
      {
         if(rc==0) break;
         int lines=0;
         for(int r=0;r<rc;r++){ string tmp[]; lines+=GfWrap(vals[r],8,tmp,GfCapW(caps[r],8)); }
         if(dropped>0) lines++;
         int need=hh+8+lines*step+(rc+(dropped>0?1:0))*2+2;
         if(need<=maxH) break;
         if(step>floorStep){ step--; continue; }
         int lo=0;
         for(int r=1;r<rc;r++) if(pri[r]<pri[lo]) lo=r;
         hidden+=(hidden==""?"":"; ")+caps[lo]+" "+vals[lo];
         for(int r=lo;r<rc-1;r++){ keys[r]=keys[r+1]; caps[r]=caps[r+1]; vals[r]=vals[r+1]; inks[r]=inks[r+1]; pri[r]=pri[r+1]; }
         rc--; dropped++; continue;
      }
      int ry=y+hh+8;
      for(int r=0;r<rc;r++) ry=GfRow(keys[r],x,ry,caps[r],vals[r],8,inks[r],step);
      if(dropped>0 && rc>0)
      {
         ry=GfRow("MORE",x,ry,"",StringFormat("... +%d hidden",dropped),8,amber,step);
         if(ObjectFind(0,gfPanelPrefix+"MORE_0")>=0)
            GfVisualString(gfPanelPrefix+"MORE_0",OBJPROP_TOOLTIP,GfFieldTip("Hidden rows",IntegerToString(dropped)+" rows | "+hidden));
      }
      gfPanelH=(rc==0 ? hh : ry-y+2);
   }
   GfInkSweep(gfPanelPrefix);
   int titleW=GfWidth(gfTitle,9)+GF_HDR_W;
   if(titleW>maxW) titleW=maxW;
   gfPanelW=(int)(gfPanelCollapsed ? titleW : PanelFitWidth(x,gfContentW,GF_PAD,titleW));
   if(gfPanelW>maxW) gfPanelW=maxW;
   GfDropRows();
   GfPanelFrame(x,y,gfPanelW,gfPanelCollapsed?hh:gfPanelH,hh);
   GfCalibrate();
   static int gfDiagLast=-1;
   int gfCnt=(int)ObjectsTotal(0,-1,-1);
   if(gfCnt!=gfDiagLast){ gfDiagLast=gfCnt; PrintFormat("GF_TRACE count=%d w=%d h=%d collapsed=%d emitted=%d scale=%.3f",gfCnt,gfPanelW,gfPanelH,(int)gfPanelCollapsed,ArraySize(gfEmitted),gfDpiScale); }
   bool redraw=gfPanelDirty || gfVisualWrites!=writes; gfPanelDirty=false;
   if(redraw) ChartRedraw(0);
}
void GfPanelStop()
{
   if(!gfPanelStarted) return;
   GfPanelDelete();
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,gfOldObjEvents);
   ChartSetInteger(0,CHART_FOREGROUND,gfOldForeground);
   gfPanelStarted=false;
}
#endif
