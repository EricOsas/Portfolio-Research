#ifndef TOKYOCOIL_VISUAL_GEOMETRY_MQH
#define TOKYOCOIL_VISUAL_GEOMETRY_MQH
// ORB's containing-chart-bar convention, without accumulating -1 seconds.
datetime TcVisualBarEnd(datetime time,int seconds)
{
   if(time<=0 || seconds<=1) return time;
   return (datetime)((long)time/seconds*seconds+seconds-1);
}
datetime TcExecutionRight(datetime fill,datetime now,int seconds,datetime resolved)
{
   if(resolved>0) return resolved;
   seconds=MathMax(seconds,1);
   datetime initial=TcVisualBarEnd(fill,seconds)+3*seconds;
   datetime following=TcVisualBarEnd(now,seconds)+2*seconds;
   return MathMax(initial,following);
}
double TcExecutionLossEdge(int direction,double entry,double stop,double close,bool resolved)
{
   return resolved && direction*(close-entry)<=0?close:stop;
}
bool TcVisibleSession(datetime session,datetime today)
{
   return session>=today-2*86400 && session<=today;
}
// M1 hindsight inference is deliberately separate from native deal fills.
enum TC_REPLAY_STATE { TC_REPLAY_MISSING=-1,TC_REPLAY_NO_SIGNAL=0,TC_REPLAY_WAITING=1,TC_REPLAY_FILLED=2,TC_REPLAY_AMBIGUOUS=3 };
bool TcAllowLiveReplay(int state,datetime activeSince,datetime quote,datetime expiry)
{
   return state==TC_REPLAY_WAITING && quote>activeSince && quote<expiry;
}
// 2 means direction/order cannot be inferred safely from this candle.
int TcHindsightSide(double open,double high,double low,double spread,double buy,double sell,bool arming,double boxHigh,double boxLow)
{
   if(arming && open>boxHigh) return 1;
   if(arming && open<boxLow) return -1;
   if(open+spread>=buy) return 1;
   if(open<=sell) return -1;
   bool up=high+spread>=buy,down=low<=sell;
   if(up && down) return 2;
   return up?1:down?-1:0;
}
// ORB write-through guards: unchanged properties never enter the render queue.
int tcVisualWrites=0,tcVisualCreates=0,tcVisualDeletes=0;
void TcVisualInt(string name,ENUM_OBJECT_PROPERTY_INTEGER prop,long value,int modifier=0)
{
   if(ObjectGetInteger(0,name,prop,modifier)==value) return;
   if(ObjectSetInteger(0,name,prop,modifier,value)) tcVisualWrites++;
}
void TcVisualString(string name,ENUM_OBJECT_PROPERTY_STRING prop,string value)
{
   if(ObjectGetString(0,name,prop)==value) return;
   if(ObjectSetString(0,name,prop,value)) tcVisualWrites++;
}
void TcVisualPoint(string name,int index,datetime time,double price)
{
   if((datetime)ObjectGetInteger(0,name,OBJPROP_TIME,index)==time &&
      MathAbs(ObjectGetDouble(0,name,OBJPROP_PRICE,index)-price)<_Point*.5) return;
   if(ObjectMove(0,name,index,time,price)) tcVisualWrites++;
}
void TcVisualDelete(string name)
{
   if(ObjectFind(0,name)>=0 && ObjectDelete(0,name)) tcVisualDeletes++;
}
#endif

#ifndef TC_VISUAL_GEOMETRY_ONLY
// Stable foreground panel: no deletion/recreation when the chart scrolls.

string tcPanelPrefix="TC_RESEARCH_PANEL.";
bool tcPanelDirty=true,tcOldObjectEvents=false,tcOldForeground=false;
bool tcPanelStarted=false;
datetime tcPanelSecond=0;
int tcPanelTextWidth=0;
bool TcVisual() { return ShowPanel && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)); }
void TcPanelDelete() { ObjectsDeleteAll(0,tcPanelPrefix); }
void TcPanelStart()
{
   if(!TcVisual()) return;
   tcOldObjectEvents=(bool)ChartGetInteger(0,CHART_EVENT_OBJECT_CREATE);
   tcOldForeground=(bool)ChartGetInteger(0,CHART_FOREGROUND);
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,true);
   ChartSetInteger(0,CHART_FOREGROUND,false);
   EventSetTimer(1);
   tcPanelStarted=true;
}
bool tcPanelCollapsed=false;
void TcPanelRect(string suffix,int x,int y,int width,int height,color bg,color border)
{
   // never paint over the price/time axes: the frame stops at the visible plot edge
   int __pb=PanelPlotH()-4;
   if(__pb>0 && y+width>__pb){ width=__pb-y; if(width<1) width=1; }
   string name=tcPanelPrefix+suffix;
   if(ObjectFind(0,name)<0)ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   TcVisualInt(name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   TcVisualInt(name,OBJPROP_XDISTANCE,x);TcVisualInt(name,OBJPROP_YDISTANCE,y);
   TcVisualInt(name,OBJPROP_XSIZE,width);TcVisualInt(name,OBJPROP_YSIZE,height);
   TcVisualInt(name,OBJPROP_BGCOLOR,bg);TcVisualInt(name,OBJPROP_COLOR,border);
   TcVisualInt(name,OBJPROP_BORDER_TYPE,BORDER_FLAT);TcVisualInt(name,OBJPROP_ZORDER,10000);
   TcVisualInt(name,OBJPROP_BACK,false);TcVisualInt(name,OBJPROP_SELECTABLE,false);TcVisualInt(name,OBJPROP_HIDDEN,true);
}
void TcPanelLabel(string suffix,int x,int y,string text,int size,color ink)
{
   // rows that would sit on the time scale are dropped, never clipped by it
   int __lb=PanelPlotH()-4;
   if(__lb>0 && y+PanelDpi(size*2)>__lb){ ObjectDelete(0,suffix); return; }
   string name=tcPanelPrefix+suffix;
   if(ObjectFind(0,name)<0)ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   TcVisualInt(name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   TcVisualInt(name,OBJPROP_XDISTANCE,x);TcVisualInt(name,OBJPROP_YDISTANCE,y);
   TcVisualInt(name,OBJPROP_FONTSIZE,size);TcVisualInt(name,OBJPROP_COLOR,ink);
   TcVisualInt(name,OBJPROP_ZORDER,10001);TcVisualInt(name,OBJPROP_BACK,false);
   TcVisualInt(name,OBJPROP_SELECTABLE,false);TcVisualInt(name,OBJPROP_HIDDEN,true);
   TcVisualString(name,OBJPROP_FONT,"Segoe UI Semibold");TcVisualString(name,OBJPROP_TEXT,text);
}
// Panel geometry is measured: rows wrap, then the frame is sized to the text inside it.
const int TC_PAD=9;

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
   PanelInkSweep(tcPanelPrefix);
   int want=(int)MathMax(title,content+2*pad);
   int ink=PanelInkRight-left+pad;   // widest line as MT5 really painted it
   if(ink>want) want=ink;
   int pw=PanelPlotW();
   if(pw<=0) return(want);
   int room=pw-left-6;
   if(room>0 && want>room) want=room;
   return(want);
}

int    tcPanelW=210,tcPanelH=222,tcContentW=0;
bool   tcMeasureOk=true;
string tcEmitted[];

bool TcChrome(string tail)   // objects that exist whether or not rows are drawn
{
   return tail=="SHD2" || tail=="SHD1" || tail=="BG" || tail=="HDR" || tail=="HAIR" || tail=="TTL" || tail=="BTN";
}
int PanelDpi(int px)   // chart labels scale with the terminal DPI; TextGetSize reports 96-DPI pixels
{
   static int dpi = 0;
   if(dpi <= 0) { dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI); if(dpi <= 0) dpi = 96; }
   return (int)((long)px * dpi / 96);
}

int TcTextWidth(string text,int size)
{
   if(!tcMeasureOk) return -1;
   uint w=0,h=0;
   // Points, the same unit as OBJPROP_FONTSIZE, so the measurement matches what is drawn.
   if(!TextSetFont("Segoe UI Semibold", -size * 10) || !TextGetSize(text,w,h) || w==0)
   {
      tcMeasureOk=false;
      return -1;
   }
   return PanelDpi((int)w);
}
int TcWidth(string text,int size)
{
   int w=TcTextWidth(text,size);
   if(w > 0) return(w + 2);   // TextGetSize is exact now; 2 px covers glyph overhang only
   return(PanelDpi(StringLen(text) * size * 58 / 100));
}
void TcPush(string &lines[],string text)
{
   int size=ArraySize(lines); ArrayResize(lines,size+1); lines[size]=text;
}
int TcWrap(string text,int size,string &lines[],int indent=0)   // rows wrap instead of running past the frame
{
   ArrayResize(lines,0);
   int limit=PanelWrapLimit(10,TC_PAD)-indent;
   string words[];
   int n=StringSplit(text,(ushort)' ',words);
   if(n<=0){TcPush(lines,text);return 1;}
   string line="";
   for(int i=0;i<n;i++)
   {
      string candidate=line==""?words[i]:line+" "+words[i];
      if(TcWidth(candidate,size)<=limit){line=candidate;continue;}
      if(line!=""){TcPush(lines,line);line="";}
      string rest=words[i];
      while(StringLen(rest)>0)   // a single token wider than the frame is split, never clipped
      {
         int cut=StringLen(rest);
         while(cut>1 && TcWidth(StringSubstr(rest,0,cut),size)>limit) cut--;
         TcPush(lines,StringSubstr(rest,0,cut));
         rest=StringSubstr(rest,cut);
      }
   }
   if(line!="")TcPush(lines,line);
   if(ArraySize(lines)==0)TcPush(lines,"");
   return ArraySize(lines);
}
string TcFieldMeaning(string field)
{
   if(field=="Server")                 return "Broker server clock time used for session timestamps.";
   if(field=="New York")               return "Current New York time used for the 20:00-23:00 range session.";
   if(field=="Range high")             return "High of the 20:00-23:00 New York range box used for breakout entries.";
   if(field=="Range low")              return "Low of the 20:00-23:00 New York range box used for breakout entries.";
   if(field=="Range size")             return "Range box height in price and as a percentage of the range high.";
   if(field=="Buy trades")             return "Number of buy entries recorded today for this strategy.";
   if(field=="Sell trades")            return "Number of sell entries recorded today for this strategy.";
   if(field=="Model")                  return "Current Tokyo Coil session state, from recovery wait through arming and range lock.";
   if(field=="Position")               return "Current position or pending order state together with its protective stop.";
   if(field=="Risk")                   return "Configured risk per trade and the scheduled New York exit time.";
   if(field=="Brake")                  return "Brake status, recent closed trades and their summed R result.";
   if(field=="News guard")             return "News calendar guard status and whether new entries are blocked.";
   if(field=="Tokyo range box")        return "Shaded New York 20:00-23:00 range box between the session high and low.";
   if(field=="Tokyo range high line")  return "Range high level: breakout reference above the 20:00-23:00 New York range.";
   if(field=="Tokyo range low line")   return "Range low level: breakout reference below the 20:00-23:00 New York range.";
   if(field=="Execution entry line")   return "Execution entry level for the simulated or broker-filled trade.";
   if(field=="Execution stop-loss box")return "Shaded risk area between execution entry and original stop.";
   if(field=="Execution take-profit box")return "Shaded profit area between execution entry and profitable exit.";
   return "Tokyo Coil dashboard value. Current value is shown to the right.";
}
string TcFieldTip(string field,string value)
{
   return field + ": " + TcFieldMeaning(field) + "\nCurrent: " + value;
}
string TcTitleTip(bool collapsed)
{
   return "Tokyo Coil dashboard: 20:00-23:00 New York range, arming state and risk controls.\nCurrent: " +
          (collapsed ? "collapsed - detail rows hidden" : "expanded - detail rows visible");
}
string TcToggleTip(bool collapsed)
{
   return "Collapse/expand control: switches the dashboard between its title bar and full detail rows.\nCurrent: " +
          (collapsed ? "collapsed - click to expand" : "expanded - click to collapse");
}
int TcCapW(string caption,int size)
{
   return(caption=="" ? 0 : TcWidth(caption+"  ",size));
}
int TcRow(string key,int x,int y,string caption,string text,int size,color ink)
{
   int capW=TcCapW(caption,size);
   string tip=TcFieldTip(caption,text);
   if(caption!="")
   {
      TcPanelLabel(key+"_C",x+TC_PAD,y,caption,size,CLR_TEXT_MUTED);
      TcVisualString(tcPanelPrefix+key+"_C",OBJPROP_TOOLTIP,tip);
      TcPush(tcEmitted,tcPanelPrefix+key+"_C");
   }
   string lines[];
   int count=TcWrap(text,size,lines,capW);
   for(int i=0;i<count;i++)
   {
      string suffix=key+"_"+IntegerToString(i);
      TcPanelLabel(suffix,x+TC_PAD+capW,y,lines[i],size,ink);
      TcVisualString(tcPanelPrefix+suffix,OBJPROP_TOOLTIP,tip);
      tcContentW=(int)MathMax(tcContentW,capW+TcWidth(lines[i],size));
      TcPush(tcEmitted,tcPanelPrefix+suffix);
      y += PanelDpi(size * 2 + 1);
   }
   return y+2;
}
void TcDropRows()
{
   for(int i=ObjectsTotal(0,-1,-1)-1;i>=0;i--)
   {
      string name=ObjectName(0,i,-1,-1);
      if(StringFind(name,tcPanelPrefix)!=0 || TcChrome(StringSubstr(name,StringLen(tcPanelPrefix)))) continue;
      bool keep=false;
      for(int j=0;j<ArraySize(tcEmitted);j++) if(tcEmitted[j]==name){keep=true;break;}
      if(!keep) TcVisualDelete(name);
   }
}

void TcPanelFrame(int x,int y,int w,int height,int hh)   // idempotent: called again once the rows fix the size
{
    PanelThemeApply();
   TcPanelRect("SHD2",x+5,y+5,w,height,CLR_SHADOW2,CLR_SHADOW2);
   TcPanelRect("SHD1",x+2,y+2,w,height,CLR_SHADOW1,CLR_SHADOW1);
   TcPanelRect("BG",x,y,w,height,CLR_PANEL_CARD,CLR_PANEL_BORDER);
   TcPanelRect("HDR",x,y,w,hh,CLR_PANEL_BG,CLR_PANEL_BORDER);
   TcPanelRect("HAIR",x,y+hh,w,1,CLR_PANEL_BORDER,CLR_PANEL_BORDER);
   TcPanelLabel("TTL",x+8,y+8,"Tokyo Coil | "+_Symbol,9,CLR_TEXT_BODY);
   TcVisualString(tcPanelPrefix+"TTL",OBJPROP_TOOLTIP,TcTitleTip(tcPanelCollapsed));
   string button=tcPanelPrefix+"BTN";
   if(ObjectFind(0,button)<0)ObjectCreate(0,button,OBJ_BUTTON,0,0,0);
   TcVisualInt(button,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   TcVisualInt(button,OBJPROP_XDISTANCE,x+w-29);TcVisualInt(button,OBJPROP_YDISTANCE,y+5);
   TcVisualInt(button,OBJPROP_XSIZE,22);TcVisualInt(button,OBJPROP_YSIZE,22);
   TcVisualInt(button,OBJPROP_FONTSIZE,12);TcVisualInt(button,OBJPROP_ZORDER,10002);
   TcVisualInt(button,OBJPROP_COLOR,CLR_TEXT_BODY);TcVisualInt(button,OBJPROP_BGCOLOR,CLR_PANEL_BG);
   TcVisualInt(button,OBJPROP_BORDER_COLOR,CLR_PANEL_BORDER);TcVisualInt(button,OBJPROP_STATE,false);
   TcVisualInt(button,OBJPROP_HIDDEN,true);TcVisualString(button,OBJPROP_FONT,"Segoe UI Semibold");
   TcVisualString(button,OBJPROP_TEXT,tcPanelCollapsed?"+":"-");
   TcVisualString(button,OBJPROP_TOOLTIP,TcToggleTip(tcPanelCollapsed));
}

void TcPanelRefresh()
{
   if(!TcVisual())return;
   datetime now=MQLInfoInteger(MQL_TESTER)?TimeCurrent():TimeTradeServer();
   if(now<=0)now=TimeCurrent();
   static int lastPW=-1,lastPH=-1;
   int pw=PanelPlotW(),ph=PanelPlotH();
   if(pw!=lastPW || ph!=lastPH){lastPW=pw;lastPH=ph;tcPanelDirty=true;}
   if(tcPanelSecond==now && !tcPanelDirty)return;
   tcPanelSecond=now;
   ulong writesBefore=tcVisualWrites;
   const int x=10,y=20,hh=32;
   int height=tcPanelCollapsed?hh:tcPanelH;
   int w=tcPanelW;
   ArrayResize(tcEmitted,0);
   tcContentW=0;

   TcPanelFrame(x,y,w,height,hh);
   if(tcPanelCollapsed) { TcDropRows(); }
   else
   {
      datetime ny=NewYorkFromServer(now);double high=0,low=0;int count=0;
      MqlDateTime local;TimeToStruct(ny,local);
      datetime day=ny-local.hour*3600-local.min*60-local.sec;
      bool started=local.day_of_week<=4 && ny>=day+20*3600;
      bool forming=started && ny<day+23*3600;
      bool range=false;
      if(started)
      {
         MqlRates bars[];
         count=CopyRates(_Symbol,PERIOD_M5,ServerFromNewYork(day+20*3600),
                         MathMin(now,ServerFromNewYork(day+22*3600+55*60)),bars);
         if(count>0)
         {
            high=bars[0].high;low=bars[0].low;
            for(int i=1;i<count;i++){high=MathMax(high,bars[i].high);low=MathMin(low,bars[i].low);}
            range=true;
         }
      }
      ulong ticket=0;bool position=PositionOf(MagicC1,ticket),pending=false;
      double stop=position?PositionGetDouble(POSITION_SL):0;
      string direction=position?(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?"BUY ":"SELL ")+DoubleToString(PositionGetDouble(POSITION_VOLUME),2):"FLAT";
      for(int i=0;i<OrdersTotal();i++)
         if(OrderGetTicket(i)>0 && OrderGetString(ORDER_SYMBOL)==_Symbol && OrderGetInteger(ORDER_MAGIC)==MagicC1)pending=true;
      int buys=0,sells=0;ulong positions[];
      bool historyReady=HistorySelect(ServerFromNewYork(day),now);
      if(historyReady)
         for(int i=0;i<HistoryDealsTotal();i++)
         {
            ulong deal=HistoryDealGetTicket(i);
            if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol || HistoryDealGetInteger(deal,DEAL_MAGIC)!=MagicC1 ||
               HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN)continue;
            ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);bool seen=false;
            for(int j=0;j<ArraySize(positions);j++)if(positions[j]==id){seen=true;break;}
            if(seen)continue;
            int n=ArraySize(positions);ArrayResize(positions,n+1);positions[n]=id;
            long type=HistoryDealGetInteger(deal,DEAL_TYPE);
            if(type==DEAL_TYPE_BUY)buys++;else if(type==DEAL_TYPE_SELL)sells++;
         }
      int ry=y+40;
      ry=TcRow("SRV",x,ry,"Server",TimeToString(now,TIME_SECONDS),8,CLR_TEXT_MUTED);
      ry=TcRow("NY",x,ry,"New York",TimeToString(ny,TIME_SECONDS),8,CLR_TEXT_MUTED);
      TcVisualDelete(tcPanelPrefix+"CHART");
      ry=TcRow("HI",x,ry,"Range high",range?DoubleToString(high,_Digits):"--",8,CLR_TEXT_POS);
      ry=TcRow("LO",x,ry,"Range low",range?DoubleToString(low,_Digits):"--",8,CLR_TEXT_NEG);
      ry=TcRow("SZ",x,ry,"Range size",range?StringFormat("%.3f (%.2f%%)",high-low,(high-low)/high*100):"--",8,CLR_TEXT_MUTED);
      ry=TcRow("BUY",x,ry,"Buy trades",historyReady?IntegerToString(buys):"--",8,CLR_TEXT_POS);
      ry=TcRow("SEL",x,ry,"Sell trades",historyReady?IntegerToString(sells):"--",8,CLR_TEXT_POS);
      ry=TcRow("POS",x,ry,"Model",!tcRecoveryReady?"Recovery: history wait":!started?"Awaiting new range":forming?"Range forming":range?"Range locked":"Range unavailable",8,CLR_TEXT_POS);
      ry=TcRow("STOP",x,ry,"Position",(position?direction:pending?"PENDING":"FLAT")+" | SL "+(stop>0?DoubleToString(stop,_Digits):"--"),8,CLR_TEXT_NEG);
      string risk=RiskMoney>0?StringFormat("$%.2f",AccountInfoDouble(ACCOUNT_BALANCE)*BrakeRF(S1)):StringFormat("%.2f%%",BrakeRF(S1)*100);
      ry=TcRow("RISK",x,ry,"Risk",risk+" | exit 12:00 PM",8,CLR_TEXT_INFO);
      int n=MathMin(BrakeN,ArraySize(S1.closedR));double sum=0;
      for(int i=ArraySize(S1.closedR)-n;i<ArraySize(S1.closedR);i++)sum+=S1.closedR[i];
      ry=TcRow("BRAKE",x,ry,"Brake",StringFormat("%s | %d/%d: %.2fR",UseBrake?"ON":"OFF",n,BrakeN,sum),8,CLR_TEXT_WARN);
      string news=NewsGuardStatus();
      ry=TcRow("NEWS",x,ry,"News guard",news,8,NewsGuardEntryBlocked()?CLR_TEXT_NEG:CLR_TEXT_POS);
      tcPanelH=ry-y+2;
   }
   int titleW=TcWidth("Tokyo Coil | "+_Symbol,9)+44;
   tcPanelW=(int)(tcPanelCollapsed ? titleW : PanelFitWidth(10,tcContentW,TC_PAD,titleW));
   TcPanelFrame(x,y,tcPanelW,tcPanelCollapsed?hh:tcPanelH,hh);
   TcDropRows();
   bool redraw=tcPanelDirty || tcVisualWrites!=writesBefore;tcPanelDirty=false;if(redraw)ChartRedraw(0);
}
void TcPanelStop()
{
   if(!tcPanelStarted) return;
   EventKillTimer(); TcPanelDelete();
   ChartSetInteger(0,CHART_EVENT_OBJECT_CREATE,tcOldObjectEvents);
   ChartSetInteger(0,CHART_FOREGROUND,tcOldForeground);
   tcPanelStarted=false;
}

// ORB_Scalper pattern: filled background rectangle and finite dotted levels.
string tcRangePrefix="TC_RESEARCH_RANGE.";
datetime tcRangeSecond=0;
ulong tcRangePollMS=0;
bool TcRangeVisual() { return DrawRangeBoxes && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)); }
datetime TcRangeAnchor(datetime time)
{
   return TcVisualBarEnd(time,PeriodSeconds());
}
void TcRangePoint(string name,int index,datetime time,double price)
{
   TcVisualPoint(name,index,time,price);
}
bool TcRangeFill(datetime session,int direction,datetime &fill);
void TcRangeLine(string name,datetime left,datetime right,double price,string tip,bool filled)
{
   if(ObjectFind(0,name)<0)
   {
      ObjectCreate(0,name,OBJ_TREND,0,left,price,right,price);
      ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false); ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
      ObjectSetInteger(0,name,OBJPROP_BACK,true); ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true); ObjectSetInteger(0,name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,1); tcVisualCreates++;
   }
   TcRangePoint(name,0,left,price); TcRangePoint(name,1,right,price);
   TcVisualInt(name,OBJPROP_COLOR,C'214,218,224');
   TcVisualInt(name,OBJPROP_STYLE,filled?STYLE_SOLID:STYLE_DASH);
   TcVisualInt(name,OBJPROP_BACK,true); // Repair lines from an earlier build.
   TcVisualString(name,OBJPROP_TOOLTIP,tip);
}
bool TcVisualQualifies(datetime session)
{
   double high,low;int count;
   if(!BoxOf(session,high,low,count) || !BoxValid(session,high,low,count))return false;
   double relative=TcHindsightWidth(session,high-low);
   return relative>0 && relative<1;
}
void TcRangeDraw(datetime session)
{
   MqlDateTime day; TimeToStruct(session,day);
   if(day.day_of_week==5 || day.day_of_week==6) return;
   datetime now=NYNow(),startNY=session+20*3600,endNY=session+23*3600;
   if(now<startNY) return;
   if(now>=endNY && !TcVisualQualifies(session))
   {
      string key=tcRangePrefix+TimeToString(session,TIME_DATE);
      TcVisualDelete(key+".box");TcVisualDelete(key+".high");TcVisualDelete(key+".low");return;
   }
   // A forming range uses only bars available now. No future high/low is read.
   datetime lastNY=MathMin(now,endNY-1);
   MqlRates bars[];
   int count=CopyRates(_Symbol,PERIOD_M5,ServerFromNewYork(startNY),ServerFromNewYork(lastNY),bars);
   if(count<=0) return;
   double high=-DBL_MAX,low=DBL_MAX;datetime highTime=bars[0].time,lowTime=bars[0].time;
   for(int i=0;i<count;i++)
   {
      if(bars[i].high>high) {high=bars[i].high;highTime=bars[i].time;}
      if(bars[i].low<low) {low=bars[i].low;lowTime=bars[i].time;}
   }
   datetime left=TcRangeAnchor(ServerFromNewYork(startNY));
   datetime right=TcRangeAnchor(ServerFromNewYork(endNY-1));
   if(right<=left) right=left+MathMax(1,PeriodSeconds());
   string key=TimeToString(session,TIME_DATE),name=tcRangePrefix+key+".box";
   if(ObjectFind(0,name)<0)
   {
      ObjectCreate(0,name,OBJ_RECTANGLE,0,left,high,right,low);
      ObjectSetInteger(0,name,OBJPROP_BACK,true); ObjectSetInteger(0,name,OBJPROP_FILL,true);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false); ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      ObjectSetInteger(0,name,OBJPROP_COLOR,C'44,39,57'); tcVisualCreates++;
   }
   TcRangePoint(name,0,left,high); TcRangePoint(name,1,right,low);
   string boxCurrent=StringFormat("%s NY 20:00-23:00 | high %.*f low %.*f | %s",
                           key,_Digits,high,_Digits,low,now<endNY?"developing":"complete");
   string tip=TcFieldTip("Tokyo range box",boxCurrent);
   TcVisualString(name,OBJPROP_TOOLTIP,tip);
   datetime until=MathMin(TcRangeAnchor(ServerFromNewYork(session+86400+12*3600+59)),
                          TcRangeAnchor(TimeCurrent())+2*MathMax(1,PeriodSeconds()));
   if(until<=left) until=left+MathMax(1,PeriodSeconds());
   int period=MathMax(1,PeriodSeconds());
   datetime buyFill=0,sellFill=0;
   bool buyFilled=TcRangeFill(session,1,buyFill),sellFilled=TcRangeFill(session,-1,sellFill);
   bool expired=now>=session+86400+3*3600;
   datetime liveRight=(datetime)((long)TimeCurrent()/period*period)+2*period-1;
   if(!expired || buyFilled)
      TcRangeLine(tcRangePrefix+key+".high",(datetime)((long)highTime/period*period),buyFilled?(datetime)((long)buyFill/60*60+59):liveRight,high,
                  TcFieldTip("Tokyo range high line",StringFormat("%s | high %.*f | %s",key,_Digits,high,buyFilled?"touched":"untouched")),buyFilled);
   else TcVisualDelete(tcRangePrefix+key+".high");
   if(!expired || sellFilled)
      TcRangeLine(tcRangePrefix+key+".low",(datetime)((long)lowTime/period*period),sellFilled?(datetime)((long)sellFill/60*60+59):liveRight,low,
                  TcFieldTip("Tokyo range low line",StringFormat("%s | low %.*f | %s",key,_Digits,low,sellFilled?"touched":"untouched")),sellFilled);
   else TcVisualDelete(tcRangePrefix+key+".low");
}
void TcRangesRefresh(bool force=false)
{
   if(!TcRangeVisual() || (!force && tcRangeSecond==TimeCurrent() && GetTickCount64()-tcRangePollMS<5000)) return;
   tcRangePollMS=GetTickCount64();
   tcRangeSecond=TimeCurrent();
   datetime session=SessionOf(NYNow());
   // Reconcile in place even on scroll/zoom; never rebuild existing objects.
   for(int days=2;days>=0;days--) TcRangeDraw(session-days*86400);
   for(int i=ObjectsTotal(0)-1;i>=0;i--)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcRangePrefix)!=0) continue;
      datetime date=StringToTime(StringSubstr(name,StringLen(tcRangePrefix),10));
      if(!TcVisibleSession(date,session)) TcVisualDelete(name);
   }
}
void TcRangesCheck()
{
   if(!TcRangeVisual()) return;
   int boxes=0,lines=0,failures=0;
   for(int i=0;i<ObjectsTotal(0);i++)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcRangePrefix)!=0) continue;
      long type=ObjectGetInteger(0,name,OBJPROP_TYPE);
      if(type==OBJ_RECTANGLE)
      {
         boxes++;
         if(!ObjectGetInteger(0,name,OBJPROP_FILL) || !ObjectGetInteger(0,name,OBJPROP_BACK)) failures++;
      }
      if(type==OBJ_TREND)
      {
         lines++;
         if(ObjectGetInteger(0,name,OBJPROP_RAY_LEFT) || ObjectGetInteger(0,name,OBJPROP_RAY_RIGHT)) failures++;
      }
      if(ObjectGetInteger(0,name,OBJPROP_TIME,1)<=ObjectGetInteger(0,name,OBJPROP_TIME,0)) failures++;
      if(ObjectGetInteger(0,name,OBJPROP_SELECTABLE)) failures++;
   }
   PrintFormat("TC_RANGE_RESULT boxes=%d lines=%d failures=%d",boxes,lines,failures);
}
void TcRangesFocus()
{
   if(!TcRangeVisual() || !MQLInfoInteger(MQL_TESTER)) return;
   datetime latest=0;
   for(int i=0;i<ObjectsTotal(0);i++)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcRangePrefix)==0 && ObjectGetInteger(0,name,OBJPROP_TYPE)==OBJ_RECTANGLE)
         latest=(datetime)MathMax(latest,ObjectGetInteger(0,name,OBJPROP_TIME,1));
   }
   if(latest<=0) return;
   ChartRedraw(0);
}

// Owned deal history is the source for both historical and live execution visuals.
string tcExecPrefix="TC_EXEC.";
struct TcExecution
{
   ulong id;
   datetime fill,exit,session,reference;
   double entry,stop,close,actualClose,armingSpread;
   int direction;
   bool scheduled,referenceReady,synthetic,preciseTouch;
};
TcExecution tcExecutions[];
bool TcRangeFill(datetime session,int direction,datetime &fill)
{
   fill=0;
   for(int i=0;i<ArraySize(tcExecutions);i++)
      if(tcExecutions[i].session==session && tcExecutions[i].direction==direction &&
         (fill==0 || tcExecutions[i].fill<fill)) fill=tcExecutions[i].fill;
   return fill>0;
}
bool tcExecutionDirty=true;
datetime tcExecutionSession=0,tcExecutionSecond=0;
datetime tcSyntheticMinute=0;
ulong tcSyntheticRetryAt=0;
bool tcSyntheticPending=false;
bool TcExecutionVisual() { return ShowExecutionObjects && (!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)); }
void TcExecutionHistory(datetime session)
{
   if(!HistorySelect(ServerFromNewYork(session-2*86400+17*3600),TimeCurrent())) return;
   ulong ids[];
   for(int i=0;i<HistoryDealsTotal();i++)
   {
      ulong deal=HistoryDealGetTicket(i);
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol || HistoryDealGetInteger(deal,DEAL_MAGIC)!=MagicC1 ||
         HistoryDealGetInteger(deal,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
      ulong id=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);bool exists=false;
      for(int k=0;k<ArraySize(ids);k++) if(ids[k]==id) {exists=true;break;}
      if(!exists) {int n=ArraySize(ids);ArrayResize(ids,n+1);ids[n]=id;}
   }
   ArrayResize(tcExecutions,0);
   for(int i=0;i<ArraySize(ids);i++)
   {
      TcExecution v;ZeroMemory(v);v.id=ids[i];
      if(!TcHistoryRisk(v.id,v.entry,v.stop,v.direction,v.close,v.exit))
      { PrintFormat("TC_VISUAL_HISTORY_SKIP position=%I64u: initial risk unavailable",v.id);continue; }
      v.actualClose=v.close;
      bool stopped=false,expertExit=false;
      for(int k=0;k<HistoryDealsTotal();k++)
      {
         ulong deal=HistoryDealGetTicket(k);
         if(HistoryDealGetInteger(deal,DEAL_ENTRY)==DEAL_ENTRY_IN)
         {
            datetime t=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
            if(v.fill==0 || t<v.fill) v.fill=t;
         }
         if(HistoryDealGetInteger(deal,DEAL_REASON)==DEAL_REASON_SL) stopped=true;
         if(HistoryDealGetInteger(deal,DEAL_ENTRY)==DEAL_ENTRY_OUT || HistoryDealGetInteger(deal,DEAL_ENTRY)==DEAL_ENTRY_OUT_BY)
            expertExit=HistoryDealGetInteger(deal,DEAL_REASON)==DEAL_REASON_EXPERT;
      }
      v.session=SessionOf(NewYorkFromServer(v.fill));
      if(!TcVisibleSession(v.session,session)) continue;
      v.reference=ServerFromNewYork(v.session+86400+12*3600);
      v.scheduled=expertExit && !stopped && v.exit>=v.reference && v.exit<v.reference+60;
      int n=ArraySize(tcExecutions);ArrayResize(tcExecutions,n+1);tcExecutions[n]=v;
   }
   tcExecutionDirty=false;tcExecutionSession=session;
   tcSyntheticMinute=0;
}
void TcExecutionBox(string name,datetime left,datetime right,double entry,double edge,color ink,string tip)
{
   if(MathAbs(edge-entry)<_Point*.5) {TcVisualDelete(name);return;}
   if(ObjectFind(0,name)<0)
   {
      if(!ObjectCreate(0,name,OBJ_RECTANGLE,0,left,entry,right,edge)) return;
      tcVisualCreates++;
      TcVisualInt(name,OBJPROP_COLOR,ink);TcVisualInt(name,OBJPROP_WIDTH,1);
      TcVisualInt(name,OBJPROP_FILL,false);TcVisualInt(name,OBJPROP_BACK,true);
      TcVisualInt(name,OBJPROP_SELECTABLE,false);TcVisualInt(name,OBJPROP_HIDDEN,true);
      TcVisualInt(name,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
   }
   TcVisualPoint(name,0,left,entry);TcVisualPoint(name,1,right,edge);
   TcVisualString(name,OBJPROP_TOOLTIP,tip);
}
void TcExecutionDraw(TcExecution &v)
{
   datetime resolution=v.exit>0?TcVisualBarEnd(v.exit,60):0;
   double endpoint=v.close;
   if(v.scheduled)
   {
      resolution=v.reference+59;
      // The 12:00 candle's close is available only at 12:01. Never read its future close.
      if(!v.referenceReady && TimeCurrent()>=v.reference+60)
      {
         MqlRates bar[];
         if(CopyRates(_Symbol,PERIOD_M1,v.reference,v.reference,bar)==1 && bar[0].time==v.reference)
         {v.close=bar[0].close;v.referenceReady=true;}
      }
      endpoint=v.close;
   }
   int seconds=PeriodSeconds();
   datetime right=TcExecutionRight(v.fill,TimeCurrent(),seconds,resolution);
   datetime left=v.fill; // First touch/fill timestamp, never range lock or chart-bar end.
   if(right<=left) return;
   string key=tcExecPrefix+TimeToString(v.session,TIME_DATE)+"."+(v.synthetic?"synthetic":StringFormat("%I64u",v.id));
   string tip=StringFormat("%s | fill %s @ %.*f | original SL %.*f",v.direction>0?"LONG":"SHORT",
      TimeToString(v.fill,TIME_DATE|TIME_SECONDS),_Digits,v.entry,_Digits,v.stop);
   if(v.synthetic) tip="SYNTHETIC M1 ESTIMATE (not broker-filled) | "+tip;
   if(v.synthetic) tip+=v.preciseTouch?" | ordered-quote first touch":" | first-touch candle (intrabar time unknown)";
   if(v.exit>0) tip+=v.scheduled?(v.referenceReady?" | 12:00 M1 close reference":" | awaiting 12:00 M1 close") : " | actual exit candle";
   if(v.exit>0) tip+=StringFormat(" | execution %.*f | visual %.*f",_Digits,v.actualClose,_Digits,endpoint);
   string line=key+".entry";
   if(ObjectFind(0,line)<0)
   {
      if(ObjectCreate(0,line,OBJ_TREND,0,left,v.entry,right,v.entry))
      {
         tcVisualCreates++;
         TcVisualInt(line,OBJPROP_COLOR,C'214,218,224');TcVisualInt(line,OBJPROP_WIDTH,1);
         TcVisualInt(line,OBJPROP_RAY_LEFT,false);TcVisualInt(line,OBJPROP_RAY_RIGHT,false);
         TcVisualInt(line,OBJPROP_BACK,true);TcVisualInt(line,OBJPROP_SELECTABLE,false);
         TcVisualInt(line,OBJPROP_HIDDEN,true);TcVisualInt(line,OBJPROP_TIMEFRAMES,OBJ_ALL_PERIODS);
      }
   }
   TcVisualPoint(line,0,left,v.entry);TcVisualPoint(line,1,right,v.entry);
   TcVisualInt(line,OBJPROP_STYLE,v.synthetic?STYLE_DASH:STYLE_SOLID);
   TcVisualString(line,OBJPROP_TOOLTIP,TcFieldTip("Execution entry line",tip));
   bool resolved=v.exit>0 && (!v.scheduled || v.referenceReady);
   TcExecutionBox(key+".sl",left,right,v.entry,
      TcExecutionLossEdge(v.direction,v.entry,v.stop,endpoint,resolved),C'55,57,68',TcFieldTip("Execution stop-loss box",tip));
   if(resolved && v.direction*(endpoint-v.entry)>0)
      TcExecutionBox(key+".tp",left,right,v.entry,endpoint,C'22,55,120',TcFieldTip("Execution take-profit box",tip));
   else TcVisualDelete(key+".tp");
}
double TcHindsightWidth(datetime session,double width)
{
   int shift=iBarShift(_Symbol,PERIOD_D1,ServerFromNewYork(session+23*3600),false);
   if(shift<0) return -1;
   datetime daily[];int n=CopyTime(_Symbol,PERIOD_D1,shift+1,20,daily);
   double widths[];
   for(int i=0;i<n;i++)
   {
      datetime previous=SessionOf(NewYorkFromServer(daily[i]));double high,low;int count;
      if(BoxOf(previous,high,low,count) && BoxValid(previous,high,low,count))
      {int k=ArraySize(widths);ArrayResize(widths,k+1);widths[k]=high-low;}
   }
   int count=ArraySize(widths);if(count<10) return -1;
   ArraySort(widths);double median=count%2!=0?widths[count/2]:(widths[count/2-1]+widths[count/2])*.5;
   return median>0?width/median:-1;
}
void TcRefineHindsightTouch(TcExecution &v,datetime minute,double buy,double sell,bool arming,double boxHigh,double boxLow,datetime now)
{
   MqlTick quotes[];
   ulong first=(ulong)minute*1000,last=(ulong)MathMin(minute+59,now)*1000+999;
   int count=CopyTicksRange(_Symbol,quotes,COPY_TICKS_ALL,first,last);
   // An incomplete beginning cannot establish the first touch in this candle.
   if(count<=0 || quotes[0].time>minute+2) return;
   for(int i=0;i<count;i++)
   {
      MqlTick q=quotes[i];if(q.bid<=0 || q.ask<=0) return;
      int side=0;
      if(arming && i==0 && q.bid>boxHigh) side=1;
      else if(arming && i==0 && q.bid<boxLow) side=-1;
      else if(q.ask>=buy) side=1;
      else if(q.bid<=sell) side=-1;
      if(side==0) continue;
      if(side!=v.direction) return; // M1/spread approximation disagrees; do not assert exact touch.
      v.fill=q.time;v.preciseTouch=true;return;
   }
}
// Bounded M1 replay: a visual estimate, never a performance or exact-tick parity claim.
int TcReplaySession(datetime session,datetime now,TcExecution &v)
{
   ZeroMemory(v);v.synthetic=true;v.session=session;
   datetime lock=ServerFromNewYork(session+23*3600),expiry=ServerFromNewYork(session+86400+3*3600);
   datetime scheduled=ServerFromNewYork(session+86400+12*3600);
   if(now<lock) return TC_REPLAY_NO_SIGNAL;
   MqlDateTime date;TimeToStruct(session,date);
   if(date.day_of_week==5 || date.day_of_week==6) return TC_REPLAY_NO_SIGNAL;
   double high,low;int count;
   if(!BoxOf(session,high,low,count)) return TC_REPLAY_MISSING;
   if(!BoxValid(session,high,low,count)) return TC_REPLAY_NO_SIGNAL;
   double relative=TcHindsightWidth(session,high-low);
   if(relative<0) return TC_REPLAY_MISSING;
   if(relative>=1) return TC_REPLAY_NO_SIGNAL;
   MqlRates bars[];count=CopyRates(_Symbol,PERIOD_M1,lock,MathMin(now,scheduled),bars);
   if(count<=0 || bars[0].time!=lock) return TC_REPLAY_MISSING;
   v.armingSpread=bars[0].spread*_Point;
   double buy=NormalizeDouble(high+v.armingSpread+_Point,_Digits),sell=NormalizeDouble(low-_Point,_Digits);
   // News flattening is a live guard only (no calendar in the tester), so the replay models the
   // session deadline and the stop alone.
   for(int i=0;i<count;i++)
   {
      MqlRates b=bars[i];double spread=b.spread*_Point;
      if(i>0 && b.time-bars[i-1].time>60) return TC_REPLAY_MISSING;
      bool justFilled=false,atOpen=false;
      if(v.fill==0)
      {
         if(b.time>=expiry) return TC_REPLAY_NO_SIGNAL;
         int side=TcHindsightSide(b.open,b.high,b.low,spread,buy,sell,i==0,high,low);
         if(side==2) return TC_REPLAY_AMBIGUOUS;
         if(side==0) continue;
         v.direction=side;v.fill=b.time;v.stop=side>0?low:high;
         atOpen=side>0?b.open+spread>=buy:b.open<=sell;
         if(i==0 && (b.open>high || b.open<low)) atOpen=true;
         v.entry=side>0?(atOpen?b.open+spread:buy):(atOpen?b.open:sell);justFilled=true;
         TcRefineHindsightTouch(v,b.time,buy,sell,i==0,high,low,now);
      }
      datetime flatten=scheduled;
      if(b.time>=flatten)
      {
         v.exit=b.time;v.close=v.direction>0?b.open:b.open+spread;v.actualClose=v.close;
         v.scheduled=flatten==scheduled;v.reference=scheduled;return TC_REPLAY_FILLED;
      }
      bool stopped=v.direction>0?b.low<=v.stop:b.high+spread>=v.stop;
      if(stopped)
      {
         if(justFilled && !atOpen) return TC_REPLAY_AMBIGUOUS;
         v.exit=b.time+59;v.close=v.direction>0?MathMin(v.stop,b.open):MathMax(v.stop,b.open+spread);
         v.actualClose=v.close;return TC_REPLAY_FILLED;
      }
   }
   return v.fill>0?TC_REPLAY_FILLED:TC_REPLAY_WAITING;
}
void TcSyntheticRefresh(datetime session)
{
   datetime minute=TimeCurrent()/60*60;
   if(tcSyntheticMinute==minute && (!tcSyntheticPending || GetTickCount64()<tcSyntheticRetryAt)) return;
   tcSyntheticMinute=minute;
   tcSyntheticPending=false;tcSyntheticRetryAt=GetTickCount64()+3000;
   for(int i=ArraySize(tcExecutions)-1;i>=0;i--)
      if(tcExecutions[i].synthetic)
      {for(int j=i;j<ArraySize(tcExecutions)-1;j++) tcExecutions[j]=tcExecutions[j+1];ArrayResize(tcExecutions,ArraySize(tcExecutions)-1);}
   if(!ShowSyntheticFills) return;
   for(int day=2;day>=0;day--)
   {
      datetime date=session-day*86400;bool brokerFilled=false;
      for(int i=0;i<ArraySize(tcExecutions);i++) if(tcExecutions[i].session==date && !tcExecutions[i].synthetic) brokerFilled=true;
      if(brokerFilled) continue;
      TcExecution v;
      int state=TcReplaySession(date,TimeCurrent(),v);
      if(state==TC_REPLAY_MISSING) tcSyntheticPending=true;
      if(state==TC_REPLAY_FILLED)
      {int n=ArraySize(tcExecutions);ArrayResize(tcExecutions,n+1);tcExecutions[n]=v;}
   }
}
void TcExecutionsRefresh(bool force=false)
{
   if(!TcExecutionVisual() || (!force && !tcExecutionDirty && tcExecutionSecond==TimeCurrent())) return;
   tcExecutionSecond=TimeCurrent();datetime session=SessionOf(NYNow());
   if(tcExecutionDirty || session!=tcExecutionSession) TcExecutionHistory(session);
   TcSyntheticRefresh(session);
   bool eligible[];ArrayResize(eligible,ArraySize(tcExecutions));
   for(int i=0;i<ArraySize(tcExecutions);i++)
   {eligible[i]=TcVisualQualifies(tcExecutions[i].session);if(eligible[i])TcExecutionDraw(tcExecutions[i]);}
   for(int i=ObjectsTotal(0)-1;i>=0;i--)
   {
      string name=ObjectName(0,i);
      if(StringFind(name,tcExecPrefix)!=0) continue;
      datetime date=StringToTime(StringSubstr(name,StringLen(tcExecPrefix),10));
      bool represented=false;
      for(int k=0;k<ArraySize(tcExecutions);k++)
      {
         if(!eligible[k])continue;
         string key=tcExecPrefix+TimeToString(tcExecutions[k].session,TIME_DATE)+"."+
            (tcExecutions[k].synthetic?"synthetic":StringFormat("%I64u",tcExecutions[k].id))+".";
         if(StringFind(name,key)==0) {represented=true;break;}
      }
      if(!TcVisibleSession(date,session) || !represented) TcVisualDelete(name);
   }
}

#endif
