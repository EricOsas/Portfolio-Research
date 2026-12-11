#ifndef TT_CHART_VISUALS
#define TT_CHART_VISUALS
string TTPrefix(){return "TT_"+IntegerToString((long)Magic)+"_";}
bool TTVisualEnabled(){return ShowVisuals && (!MQLInfoInteger(MQL_TESTER)||MQLInfoInteger(MQL_VISUAL_MODE));}
const int TT_PX=10,TT_PY=20,TT_PW=210,TT_PH=198,TT_HH=32;
// Panel geometry is measured: rows wrap, then the frame is sized to the text inside it.
const int PANEL_PAD=9;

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

bool ttPanelCollapsed=false,ttPanelMeasureOk=true;
int ttPanelWidth=TT_PW,ttPanelHeight=TT_PH,ttContentWidth=0;
string ttEmitted[];
void TTPanelRect(string key,int x,int y,int w,int h,color bg,color border)
{
   string id=TTPrefix()+key;
   if(ObjectFind(0,id)<0)
   {
      ObjectCreate(0,id,OBJ_RECTANGLE_LABEL,0,0,0);ObjectSetInteger(0,id,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(0,id,OBJPROP_HIDDEN,true);ObjectSetInteger(0,id,OBJPROP_BACK,false);
   }
   ObjectSetInteger(0,id,OBJPROP_BACK,false);ObjectSetInteger(0,id,OBJPROP_ZORDER,10000);ObjectSetInteger(0,id,OBJPROP_XDISTANCE,x);ObjectSetInteger(0,id,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,id,OBJPROP_XSIZE,w);ObjectSetInteger(0,id,OBJPROP_YSIZE,h);ObjectSetInteger(0,id,OBJPROP_BGCOLOR,bg);
   ObjectSetInteger(0,id,OBJPROP_COLOR,border);ObjectSetInteger(0,id,OBJPROP_BORDER_TYPE,BORDER_FLAT);
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int TTTextWidth(string text,int fs)
{
   if(!ttPanelMeasureOk)return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -fs * 10)||!TextGetSize(text,w,h)||w==0){ttPanelMeasureOk=false;return -1;}
   return PanelDpi((int)w);
}
int TTWidth(string text,int fs)
{
   int w=TTTextWidth(text,fs);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * fs * 58 / 100));
}
void TTPush(string &lines[],string text)
{
   int size=ArraySize(lines);ArrayResize(lines,size+1);lines[size]=text;
}
int TTWrap(string text,int fs,string &lines[])   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(TT_PX,PANEL_PAD);
   string words[];
   int n=StringSplit(text,(ushort)' ',words);
   if(n<=0){TTPush(lines,text);return 1;}
   string line="";
   for(int i=0;i<n;i++)
   {
      string candidate=line==""?words[i]:line+" "+words[i];
      if(TTWidth(candidate,fs)<=limit){line=candidate;continue;}
      if(line!=""){TTPush(lines,line);line="";}
      string rest=words[i];
      while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
      {
         int cut=StringLen(rest);
         while(cut>1 && TTWidth(StringSubstr(rest,0,cut),fs)>limit)cut--;
         TTPush(lines,StringSubstr(rest,0,cut));
         rest=StringSubstr(rest,cut);
      }
   }
   if(line!="")TTPush(lines,line);
   if(ArraySize(lines)==0)TTPush(lines,"");
   return ArraySize(lines);
}
bool TTChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="P_SHD1"||tail=="P_SHD2"||tail=="P_BG"||tail=="P_HDR"||tail=="P_HAIR"||tail=="P_BTN"||tail=="P_TTL";
}
int TTLabel(string key,int y,string text,color ink=clrWhite,int fs=8)
{
   if(!TTVisualEnabled())return y;
   string lines[];
   int count=TTWrap(text,fs,lines);
   for(int i=0;i<count;i++)
   {
      string id=TTPrefix()+key+"_"+IntegerToString(i);
      if(ObjectFind(0,id)<0)
      {
         ObjectCreate(0,id,OBJ_LABEL,0,0,0);ObjectSetInteger(0,id,OBJPROP_CORNER,CORNER_LEFT_UPPER);
         ObjectSetInteger(0,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(0,id,OBJPROP_HIDDEN,true);
         ObjectSetString(0,id,OBJPROP_FONT,"Segoe UI Semibold");
      }
      ObjectSetInteger(0,id,OBJPROP_BACK,false);ObjectSetInteger(0,id,OBJPROP_ZORDER,10001);
      ObjectSetInteger(0,id,OBJPROP_XDISTANCE,TT_PX+PANEL_PAD);ObjectSetInteger(0,id,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,id,OBJPROP_COLOR,ink);ObjectSetInteger(0,id,OBJPROP_FONTSIZE,fs);
      ObjectSetString(0,id,OBJPROP_TEXT,lines[i]);ObjectSetString(0,id,OBJPROP_TOOLTIP,text);
      ttContentWidth=(int)MathMax(ttContentWidth,TTWidth(lines[i],fs));
      TTPush(ttEmitted,id);
      y += PanelDpi(fs * 2 + 1);
   }
   return y+2;
}
void TTDropRows()
{
   string prefix=TTPrefix();
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,prefix)!=0||TTChrome(StringSubstr(name,StringLen(prefix))))continue;
      bool keep=false;
      for(int j=0;j<ArraySize(ttEmitted);j++)if(ttEmitted[j]==name){keep=true;break;}
      if(!keep)ObjectDelete(0,name);
   }
}
void TTDrawPanel()
{
    PanelThemeApply();
   if(!TTVisualEnabled())return;
   int height=ttPanelCollapsed?TT_HH:ttPanelHeight;
   TTPanelRect("P_SHD2",TT_PX+5,TT_PY+5,ttPanelWidth,height,CLR_SHADOW2,CLR_SHADOW2);
   TTPanelRect("P_SHD1",TT_PX+2,TT_PY+2,ttPanelWidth,height,CLR_SHADOW1,CLR_SHADOW1);
   TTPanelRect("P_BG",TT_PX,TT_PY,ttPanelWidth,height,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   TTPanelRect("P_HDR",TT_PX,TT_PY,ttPanelWidth,TT_HH,CLR_PANEL_BG,CLR_PANEL_BORDER);
   TTPanelRect("P_HAIR",TT_PX,TT_PY+TT_HH,ttPanelWidth,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
   string ttl=TTPrefix()+"P_TTL";
   if(ObjectFind(0,ttl)<0){ObjectCreate(0,ttl,OBJ_LABEL,0,0,0);ObjectSetInteger(0,ttl,OBJPROP_CORNER,CORNER_LEFT_UPPER);ObjectSetInteger(0,ttl,OBJPROP_SELECTABLE,false);ObjectSetInteger(0,ttl,OBJPROP_HIDDEN,true);ObjectSetString(0,ttl,OBJPROP_FONT,"Segoe UI Semibold");}
   ObjectSetInteger(0,ttl,OBJPROP_XDISTANCE,TT_PX+PANEL_PAD);ObjectSetInteger(0,ttl,OBJPROP_YDISTANCE,TT_PY+8);
   ObjectSetInteger(0,ttl,OBJPROP_FONTSIZE,9);ObjectSetInteger(0,ttl,OBJPROP_COLOR,CLR_TEXT_BODY);
   ObjectSetInteger(0,ttl,OBJPROP_BACK,false);ObjectSetInteger(0,ttl,OBJPROP_ZORDER,10001);
   ObjectSetString(0,ttl,OBJPROP_TEXT,"Tuesday Turnaround | "+_Symbol);
   string button=TTPrefix()+"P_BTN";
   if(ObjectFind(0,button)<0){ObjectCreate(0,button,OBJ_BUTTON,0,0,0);ObjectSetInteger(0,button,OBJPROP_CORNER,CORNER_LEFT_UPPER);ObjectSetInteger(0,button,OBJPROP_HIDDEN,true);ObjectSetString(0,button,OBJPROP_FONT,"Segoe UI Semibold");}
   ObjectSetInteger(0,button,OBJPROP_XDISTANCE,TT_PX+ttPanelWidth-29);ObjectSetInteger(0,button,OBJPROP_YDISTANCE,TT_PY+5);
   ObjectSetInteger(0,button,OBJPROP_XSIZE,22);ObjectSetInteger(0,button,OBJPROP_YSIZE,22);ObjectSetInteger(0,button,OBJPROP_FONTSIZE,12);
   ObjectSetInteger(0,button,OBJPROP_BACK,false);ObjectSetInteger(0,button,OBJPROP_ZORDER,10002);ObjectSetInteger(0,button,OBJPROP_COLOR,CLR_TEXT_BODY);ObjectSetInteger(0,button,OBJPROP_BGCOLOR,CLR_PANEL_BG);ObjectSetInteger(0,button,OBJPROP_BORDER_COLOR,CLR_PANEL_BORDER);ObjectSetInteger(0,button,OBJPROP_STATE,false);ObjectSetString(0,button,OBJPROP_TEXT,ttPanelCollapsed?"+":"-");
}
void TTLine(string key,datetime left,datetime right,double price,color ink,ENUM_LINE_STYLE style=STYLE_SOLID)
{
   string id=TTPrefix()+key;if(!TTVisualEnabled()||left<=0||right<=left||price<=0){ObjectDelete(0,id);return;}
   if(ObjectFind(0,id)<0)ObjectCreate(0,id,OBJ_TREND,0,left,price,right,price);
   ObjectMove(0,id,0,left,price);ObjectMove(0,id,1,right,price);ObjectSetInteger(0,id,OBJPROP_RAY_LEFT,false);ObjectSetInteger(0,id,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,id,OBJPROP_BACK,true);ObjectSetInteger(0,id,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);ObjectSetInteger(0,id,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,id,OBJPROP_COLOR,ink);ObjectSetInteger(0,id,OBJPROP_STYLE,style);ObjectSetInteger(0,id,OBJPROP_SELECTABLE,false);ObjectSetString(0,id,OBJPROP_TOOLTIP,key+" "+DoubleToString(price,_Digits));
}
datetime TTProjectedExit(datetime monday)
{
   int days=(Model==T1_OnePercentDrop||Model==T2_BearishLowIBS)?1:4;datetime d=monday;
   for(int i=0;i<days;i++){do d+=86400;while(TTWeekday(d)==0||TTWeekday(d)==6);}
   return d+86400;
}
void TTInitVisuals()
{
   if(!TTVisualEnabled())return;TTDrawPanel();
}
string ttPreviewText="";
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
   if(ObjectFind(0,TTPrefix()+"P_BG")<0)TTDrawPanel();
   ArrayResize(ttEmitted,0);
   ttContentWidth=0;
   if(ttPanelCollapsed)
   {
      TTLabel("Title",TT_PY+8,TTName+" | "+TTRoot(),CLR_TEXT_BODY,9);
      int titleWidth=TTWidth(TTName+" | "+TTRoot(),9)+44;
      ttPanelWidth=(int)(titleWidth);
   }
   else
   {
      datetime ny=TTNewYork(now);
      string clock=ny>0?"NY: "+TimeToString(ny,TIME_SECONDS)+" ["+TimeToString(now,TIME_SECONDS)+"]":"Waiting for clock history";
      string position="Position: flat",stop="Stop: --";
      if(TTOwnPosition()&&PositionSelectByTicket(TTOwnPositionTicket()))
      {
         position=StringFormat("Position: long %.2f @ %.*f",PositionGetDouble(POSITION_VOLUME),_Digits,PositionGetDouble(POSITION_PRICE_OPEN));
         stop="Stop: "+DoubleToString(PositionGetDouble(POSITION_SL),_Digits);
      }
      int y=TT_PY+40;
      y=TTLabel("Clock",y,clock,CLR_TEXT_MUTED);
      y=TTLabel("State",y,TTModelLabel(),CLR_TEXT_POS);
      y=TTLabel("Risk",y,"Risk: "+TTSizingLabel(),CLR_TEXT_INFO);
      y=TTLabel("Position",y,position,CLR_TEXT_POS);
      y=TTLabel("StopInfo",y,stop,CLR_TEXT_NEG);
      if(News_Impact!=NEWS_DISABLED)
      {
         bool activeEvent=ttNewsBlocked&&ttNewsActive!="";
         string newsText=activeEvent?"News: blackout":ttNewsBlocked?"News: unavailable (blocked)":"News: clear | "+ttNewsProvider;
         color newsColor=activeEvent?CLR_TEXT_NEG:ttNewsBlocked?CLR_TEXT_WARN:CLR_TEXT_POS;
         y=TTLabel("News",y,newsText,newsColor);
      }
      else ObjectDelete(0,TTPrefix()+"News_0");
      if(ttPreviewText!="")y=TTLabel("Preview",y,ttPreviewText,clrGold);
      y=TTLabel("Status",y,ttStatus,CLR_TEXT_WARN);
      ttPanelHeight=y-TT_PY+2;
      int title=TTWidth(TTName+" | "+TTRoot(),9)+44;
      ttPanelWidth=(int)PanelFitWidth(TT_PX,ttContentWidth,PANEL_PAD,title);
   }
   TTDrawPanel();
   TTDropRows();
   ChartRedraw();
}
void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(id!=CHARTEVENT_OBJECT_CLICK||sparam!=TTPrefix()+"P_BTN"||!TTVisualEnabled())return;
   ObjectSetInteger(0,sparam,OBJPROP_STATE,false);ttPanelCollapsed=!ttPanelCollapsed;TTDrawPanel();TTUpdateVisuals(TimeTradeServer());ChartRedraw();
}
void TTDeinitVisuals(int reason)
{
   if(reason!=REASON_CHARTCHANGE || ChartSymbol(0)!=_Symbol || !ShowVisuals)ObjectsDeleteAll(0,TTPrefix());
}
#endif
