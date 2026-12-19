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
// MT5 lays a label out after it paints, so its real ink box only reads back on the next pass.
// Cache the painted size per object and fit the frame from it: the width then converges on what
// is actually drawn, and shrinking then re-expanding the chart returns to the same width.
long PanelInkW[128],PanelInkH[128];
int  PanelInkRight=0,PanelInkBottom=0;
int PanelInkSlot(string name)
{
   int slot=0;
   for(int i=0;i<StringLen(name);i++) slot=(slot*31+(int)StringGetCharacter(name,i))&127;
   return(slot);
}
void PanelInkSweep(const string prefix)
{
   PanelInkRight=0; PanelInkBottom=0;
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,prefix)!=0) continue;
      if((int)ObjectGetInteger(0,nm,OBJPROP_TYPE)!=OBJ_LABEL) continue;
      int slot=PanelInkSlot(nm);
      long w=ObjectGetInteger(0,nm,OBJPROP_XSIZE),h=ObjectGetInteger(0,nm,OBJPROP_YSIZE);
      if(w>0 && h>0){PanelInkW[slot]=w;PanelInkH[slot]=h;} else {w=PanelInkW[slot];h=PanelInkH[slot];}
      if(w<=0 || h<=0) continue;
      long x=ObjectGetInteger(0,nm,OBJPROP_XDISTANCE),y=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
      if(x+w>PanelInkRight) PanelInkRight=(int)(x+w);
      if(y+h>PanelInkBottom) PanelInkBottom=(int)(y+h);
   }
}
int PanelWrapLimit(const int left,const int pad)
{
   int pw=PanelPlotW();
   if(pw<=0) return(300);
   int room=pw-left-6-2*pad;
   int limit=(int)MathMin(320,room);
   return(limit>40?limit:40);
}
int PanelFitWidth(const int left,const int content,const int pad,const int title)
{
   PanelInkSweep(TTPrefix());
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

bool ttPanelCollapsed=false,ttPanelMeasureOk=true;
int ttPanelWidth=TT_PW,ttPanelHeight=TT_PH,ttContentWidth=0;
string ttEmitted[];
void TTPanelRect(string key,int x,int y,int w,int h,color bg,color border)
{
   // never paint over the price/time axes: the frame stops at the visible plot edge
   int __pb=PanelPlotH()-4;
   if(__pb>0 && y+w>__pb){ w=__pb-y; if(w<1) w=1; }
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
int TTWrap(string text,int fs,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(TT_PX,PANEL_PAD)-indent;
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
int TTCapW(string caption,int fs)
{
   return(caption==""?0:TTWidth(caption+"  ",fs));
}
void TTLabelObj(string id,int x,int y,string text,int fs,color ink,string tip)
{
   if(ObjectFind(0,id)<0)
   {
      ObjectCreate(0,id,OBJ_LABEL,0,0,0);ObjectSetInteger(0,id,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,id,OBJPROP_SELECTABLE,false);ObjectSetInteger(0,id,OBJPROP_HIDDEN,true);
      ObjectSetString(0,id,OBJPROP_FONT,"Segoe UI Semibold");
   }
   ObjectSetInteger(0,id,OBJPROP_BACK,false);ObjectSetInteger(0,id,OBJPROP_ZORDER,10001);
   ObjectSetInteger(0,id,OBJPROP_XDISTANCE,x);ObjectSetInteger(0,id,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,id,OBJPROP_COLOR,ink);ObjectSetInteger(0,id,OBJPROP_FONTSIZE,fs);
   ObjectSetString(0,id,OBJPROP_TEXT,text);ObjectSetString(0,id,OBJPROP_TOOLTIP,tip);
}
string TTFieldMeaning(string field)
{
   if(field=="New York")             return "Current New York time used to anchor the Tuesday Turnaround session.";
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
string TTTitleTip(bool collapsed)
{
   return "Tuesday Turnaround dashboard: Friday/Monday reference levels, model state, risk and news status.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string TTToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int TTLabel(string key,int y,string caption,string text,color ink=clrWhite,int fs=8)
{
   // rows that would sit on the time scale are dropped, never clipped by it
   int __lb=PanelPlotH()-4;
   if(__lb>0 && y+PanelDpi(fs)>__lb) return y;
   if(!TTVisualEnabled())return y;
   int capW=TTCapW(caption,fs);
   string tip=(caption=="" ? (key=="Title"?TTTitleTip(ttPanelCollapsed):TTFieldTip("Title",text)) : TTFieldTip(caption,text));
   if(caption!="")
   {
      string cid=TTPrefix()+key+"_C";
      TTLabelObj(cid,TT_PX+PANEL_PAD,y,caption,fs,CLR_TEXT_MUTED,tip);
      ttContentWidth=(int)MathMax(ttContentWidth,capW);
      TTPush(ttEmitted,cid);
   }
   string lines[];
   int count=TTWrap(text,fs,lines,capW);
   for(int i=0;i<count;i++)
   {
      string id=TTPrefix()+key+"_"+IntegerToString(i);
      TTLabelObj(id,TT_PX+PANEL_PAD+capW,y,lines[i],fs,ink,tip);
      ttContentWidth=(int)MathMax(ttContentWidth,capW+TTWidth(lines[i],fs));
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
   ObjectSetString(0,ttl,OBJPROP_TOOLTIP,TTTitleTip(ttPanelCollapsed));
   string button=TTPrefix()+"P_BTN";
   if(ObjectFind(0,button)<0){ObjectCreate(0,button,OBJ_BUTTON,0,0,0);ObjectSetInteger(0,button,OBJPROP_CORNER,CORNER_LEFT_UPPER);ObjectSetInteger(0,button,OBJPROP_HIDDEN,true);ObjectSetString(0,button,OBJPROP_FONT,"Segoe UI Semibold");}
   ObjectSetInteger(0,button,OBJPROP_XDISTANCE,TT_PX+ttPanelWidth-29);ObjectSetInteger(0,button,OBJPROP_YDISTANCE,TT_PY+5);
   ObjectSetInteger(0,button,OBJPROP_XSIZE,22);ObjectSetInteger(0,button,OBJPROP_YSIZE,22);ObjectSetInteger(0,button,OBJPROP_FONTSIZE,12);
   ObjectSetInteger(0,button,OBJPROP_BACK,false);ObjectSetInteger(0,button,OBJPROP_ZORDER,10002);ObjectSetInteger(0,button,OBJPROP_COLOR,CLR_TEXT_BODY);ObjectSetInteger(0,button,OBJPROP_BGCOLOR,CLR_PANEL_BG);ObjectSetInteger(0,button,OBJPROP_BORDER_COLOR,CLR_PANEL_BORDER);ObjectSetInteger(0,button,OBJPROP_STATE,false);ObjectSetString(0,button,OBJPROP_TEXT,ttPanelCollapsed?"+":"-");
   ObjectSetString(0,button,OBJPROP_TOOLTIP,TTToggleTip(ttPanelCollapsed));
}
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
      TTLabel("Title",TT_PY+8,"",TTName+" | "+TTRoot(),CLR_TEXT_BODY,9);
      int titleWidth=TTWidth(TTName+" | "+TTRoot(),9)+44;
      ttPanelWidth=(int)(titleWidth);
   }
   else
   {
      datetime ny=TTNewYork(now);
      string position="Flat",stop="--";
      if(TTOwnPosition()&&PositionSelectByTicket(TTOwnPositionTicket()))
      {
         position=StringFormat("Long %.2f @ %.*f",PositionGetDouble(POSITION_VOLUME),_Digits,PositionGetDouble(POSITION_PRICE_OPEN));
         stop=DoubleToString(PositionGetDouble(POSITION_SL),_Digits);
      }
      int y=TT_PY+40;
      y=TTLabel("Clock",y,"New York",ny>0?TimeToString(ny,TIME_SECONDS):"Waiting for clock history",CLR_TEXT_MUTED);
      y=TTLabel("Srv",y,"Server",TimeToString(now,TIME_SECONDS),CLR_TEXT_MUTED);
      y=TTLabel("State",y,"State",TTModelLabel(),CLR_TEXT_POS);
      y=TTLabel("Risk",y,"Risk",TTSizingLabel(),CLR_TEXT_INFO);
      y=TTLabel("Position",y,"Position",position,CLR_TEXT_POS);
      y=TTLabel("StopInfo",y,"Stop",stop,CLR_TEXT_NEG);
      if(News_Impact!=NEWS_DISABLED)
      {
         bool activeEvent=ttNewsBlocked&&ttNewsActive!="";
         string newsText=activeEvent?"Blackout":ttNewsBlocked?"Unavailable (blocked)":"Clear | "+ttNewsProvider;
         color newsColor=activeEvent?CLR_TEXT_NEG:ttNewsBlocked?CLR_TEXT_WARN:CLR_TEXT_POS;
         y=TTLabel("News",y,"News",newsText,newsColor);
      }
      else { ObjectDelete(0,TTPrefix()+"News_0"); ObjectDelete(0,TTPrefix()+"News_C"); }
      if(ttPreviewText!="")y=TTLabel("Preview",y,"Preview",ttPreviewText,clrGold);
      y=TTLabel("Status",y,"Status",ttStatus,CLR_TEXT_WARN);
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
   if(id==CHARTEVENT_CHART_CHANGE && TTVisualEnabled())
   {TTDrawPanel();TTUpdateVisuals(TimeTradeServer());ChartRedraw();return;}
   if(id!=CHARTEVENT_OBJECT_CLICK||sparam!=TTPrefix()+"P_BTN"||!TTVisualEnabled())return;
   ObjectSetInteger(0,sparam,OBJPROP_STATE,false);ttPanelCollapsed=!ttPanelCollapsed;TTDrawPanel();TTUpdateVisuals(TimeTradeServer());ChartRedraw();
}
void TTDeinitVisuals(int reason)
{
   if(reason!=REASON_CHARTCHANGE || ChartSymbol(0)!=_Symbol || !ShowVisuals)ObjectsDeleteAll(0,TTPrefix());
}
#endif
