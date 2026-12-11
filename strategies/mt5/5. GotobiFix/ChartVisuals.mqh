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
int PanelWrapLimit(const int left,const int pad)
{
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   if(cw<=0) return(300);
   // 60% of the chart keeps one long status line from stretching the panel over most of it.
   return((int)MathMax(200,(int)MathMin(cw*3/5,320)));
}
int PanelFitWidth(const int left,const int content,const int pad,const int title)
{
   int want=(int)MathMax(title,content+2*pad);
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   if(cw<=0) return(want);
   return((int)MathMax(160,(int)MathMin(want,(int)MathMin(cw-left-12,cw*3/5+2*pad))));
}

int    gfPanelW=300,gfPanelH=230,gfContentW=0;
bool   gfMeasureOk=true;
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
   string name=gfPanelPrefix+suffix;
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   GfVisualInt(name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   GfVisualInt(name,OBJPROP_XDISTANCE,x); GfVisualInt(name,OBJPROP_YDISTANCE,y);
   GfVisualInt(name,OBJPROP_FONTSIZE,size); GfVisualInt(name,OBJPROP_COLOR,ink);
   GfVisualInt(name,OBJPROP_ZORDER,10001); GfVisualInt(name,OBJPROP_BACK,false);
   GfVisualInt(name,OBJPROP_SELECTABLE,false); GfVisualInt(name,OBJPROP_HIDDEN,true);
   GfVisualString(name,OBJPROP_FONT,"Consolas"); GfVisualString(name,OBJPROP_TEXT,text);
}
bool GfChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="BG" || tail=="HDR" || tail=="TTL" || tail=="BTN"
       || tail=="SHD2" || tail=="SHD1" || tail=="HAIR";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int GfTextWidth(string text,int size)
{
   if(!gfMeasureOk) return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Consolas", -size * 10) || !TextGetSize(text,w,h) || w==0)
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
void GfPush(string &lines[],string text)
{
   int size=ArraySize(lines); ArrayResize(lines,size+1); lines[size]=text;
}
int GfWrap(string text,int size,string &lines[])   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(10,GF_PAD);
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
int GfRow(string key,int x,int y,string text,int size,color ink)
{
   string lines[];
   int count=GfWrap(text,size,lines);
   for(int i=0;i<count;i++)
   {
      string suffix=key+"_"+IntegerToString(i);
      GfPanelLabel(suffix,x+GF_PAD,y,lines[i],size,ink);
      gfContentW=(int)MathMax(gfContentW,GfWidth(lines[i],size));
      GfPush(gfEmitted,gfPanelPrefix+suffix);
      y += PanelDpi(size * 2 + 1);
   }
   if(ObjectFind(0,gfPanelPrefix+key+"_0")>=0) GfVisualString(gfPanelPrefix+key+"_0",OBJPROP_TOOLTIP,text);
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
   GfPanelLabel("TTL",x+8,y+8,"Gotobi Fix v1.00 | "+_Symbol,9,CLR_TEXT_BODY);
   string button=gfPanelPrefix+"BTN";
   if(ObjectFind(0,button)<0) ObjectCreate(0,button,OBJ_BUTTON,0,0,0);
   GfVisualInt(button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   GfVisualInt(button,OBJPROP_XDISTANCE,x+w-29); GfVisualInt(button,OBJPROP_YDISTANCE,y+5);
   GfVisualInt(button,OBJPROP_XSIZE,22); GfVisualInt(button,OBJPROP_YSIZE,22);
   GfVisualInt(button,OBJPROP_FONTSIZE,12); GfVisualInt(button,OBJPROP_ZORDER,10002);
   GfVisualInt(button,OBJPROP_COLOR,CLR_TEXT_BODY); GfVisualInt(button,OBJPROP_BGCOLOR,CLR_PANEL_BG);
   GfVisualInt(button,OBJPROP_BORDER_COLOR,CLR_PANEL_BORDER); GfVisualInt(button,OBJPROP_STATE,false); GfVisualInt(button,OBJPROP_HIDDEN,true);
   GfVisualString(button,OBJPROP_TEXT,gfPanelCollapsed?"+":"-");
}

void GfPanelRefresh()
{
   if(!GfVisual()) return;
   datetime now=ClkNowServer();
   if(now<=0) now=TimeCurrent();
   if(gfPanelSecond==now && !gfPanelDirty) return;
   gfPanelSecond=now;
   int writes=gfVisualWrites;
   const int x=10,y=20,hh=32;
   int height=gfPanelCollapsed?hh:gfPanelH;
   int w=gfPanelW;
   ArrayResize(gfEmitted,0);
   gfContentW=0;
   GfPanelFrame(x,y,w,height,hh);
   if(gfPanelCollapsed) { GfDropRows(); }
   else
   {
      color grey=CLR_TEXT_MUTED, green=CLR_TEXT_POS, red=CLR_TEXT_NEG, amber=CLR_TEXT_WARN;
      datetime utc=ClkNowUtc(now);
      string profile=ClkText();
      int ry=y+40;
      ry=GfRow("CLK",x,ry,"Server "+TimeToString(now,TIME_SECONDS)+"  "+profile,8,grey);
      ry=GfRow("UTC",x,ry,"UTC    "+(utc>0?TimeToString(utc,TIME_DATE|TIME_SECONDS):"unresolved"),8,utc>0?grey:red);
      ry=GfRow("TKY",x,ry,"Tokyo  "+(utc>0?TimeToString(utc+GF_JST_SEC,TIME_DATE|TIME_SECONDS):"--"),8,grey);
      ry=GfRow("CFG",x,ry,StringFormat("%s | %s | lots %.2f | stop %s","hedging",Legs==GF_LEGS_BOTH?"both":"single",Lots,DisasterStopPips>0?DoubleToString(DisasterStopPips,1)+"pips":"none"),8,grey);
      string day="--", nxt="--"; color dc=grey;
      if(utc>0)
      {
         int ymd=GfTokyoYmd(utc); int ph=GfSignalPhase(utc,ymd);
         day=ph==GF_PHASE_LONG?"GOTOBI - long window":ph==GF_PHASE_SHORT?"GOTOBI - short window":
             (GfIsGotobi(ymd/10000,(ymd/100)%100,ymd%100)?"gotobi day (outside windows)":ph==GF_PHASE_UNKNOWN?
              "phase unresolved":"outside gotobi");
         dc=ph==GF_PHASE_LONG?green:ph==GF_PHASE_SHORT?red:grey;
         int ny,nm,nd;
         if(GfNextGotobi(ymd/10000,(ymd/100)%100,ymd%100,ny,nm,nd)) nxt=StringFormat("%04d-%02d-%02d",ny,nm,nd);
      }
      ry=GfRow("DAY",x,ry,"Today  "+day,8,dc);
      ry=GfRow("NXT",x,ry,"Next gotobi (Tokyo) "+nxt,8,grey);
      ry=GfRow("LEG",x,ry,GfLegText(0)+" | "+GfLegText(1),8,(gfLegState[0]==9||gfLegState[1]==9)?red:grey);
      string pos="FLAT"; color pc=grey;
      if(gfOwnedN>0 && PositionSelectByTicket(gfOwned[0]))
      {
         bool lg=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
         pos=StringFormat("%s %.2f | P/L %.2f | SL %s",lg?"LONG":"SHORT",gfOwnedVol,PositionGetDouble(POSITION_PROFIT),PositionGetDouble(POSITION_SL)>0?DoubleToString(PositionGetDouble(POSITION_SL),_Digits):"none");
         pc=lg?green:red;
      }
      ry=GfRow("POS",x,ry,"Pos    "+pos,8,pc);
      ry=GfRow("SZ",x,ry,StringFormat("Recovery %s | owned %d",gfRecoveryReady?"ready":"WAIT",gfOwnedN),8,grey);
      ry=GfRow("NOTE",x,ry,"Note   "+(gfNote==""?"-":gfNote),8,amber);
      gfPanelH=ry-y+2;
   }
   int titleW=GfWidth("Gotobi Fix v1.00 | "+_Symbol,9)+44;
   gfPanelW=(int)(gfPanelCollapsed ? titleW : PanelFitWidth(10,gfContentW,GF_PAD,titleW));
   GfDropRows();
   GfPanelFrame(x,y,gfPanelW,gfPanelCollapsed?hh:gfPanelH,hh);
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
