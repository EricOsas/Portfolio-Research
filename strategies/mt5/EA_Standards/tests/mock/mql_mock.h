// Minimal MQL5 API mock for compiling and driving GotobiFix under g++. NOT a MetaEditor compile.
#pragma once
#include <string>
#include <vector>
#include <map>
#include <cstdio>
#include <cstdarg>
#include <cstring>
#include <cmath>
#include <algorithm>
#include <initializer_list>
#include <ctime>
#include <cstdlib>
#include <sys/types.h>
typedef long datetime; typedef unsigned int uint; typedef unsigned int color; typedef unsigned short ushort;
typedef std::string string;
#define input
template<class T> struct MqlArr { std::vector<T> v; MqlArr(){} MqlArr(std::initializer_list<T> l):v(l){} T& operator[](int i){return v[i];} const T& operator[](int i) const {return v[i];} };
template<class T> int ArraySize(MqlArr<T>&a){return (int)a.v.size();}
template<class T> int ArrayResize(MqlArr<T>&a,int n){a.v.resize(n);return n;}
template<class T> void ZeroMemory(T&t){t=T();}
template<class A,class B> auto MathMax(A a,B b)->decltype(a+b){return a>b?a:b;}
template<class A,class B> auto MathMin(A a,B b)->decltype(a+b){return a<b?a:b;}
template<class T> T MathAbs(T a){return a<0?-a:a;}
inline double MathRound(double x){return std::round(x);} inline double MathFloor(double x){return std::floor(x);} inline double MathCeil(double x){return std::ceil(x);}
inline double NormalizeDouble(double x,int d){double p=std::pow(10.0,d);return std::round(x*p)/p;}
inline bool MathIsValidNumber(double x){return std::isfinite(x);}
// ---- strings / printing
template<class T> inline T cv(T x){return x;} inline const char* cv(const std::string&s){return s.c_str();}
inline std::string fixfmt(std::string f){ for(const char*k:{"%I64u","%I64d"}){ size_t p; while((p=f.find(k))!=std::string::npos) f.replace(p,5,k[4]=='u'?"%llu":"%lld"); } return f; }
template<class...A> std::string StringFormat(const std::string&f,A...a){ char b[2048]; snprintf(b,sizeof b,fixfmt(f).c_str(),cv(a)...); return b; }
extern std::vector<std::string> g_printed;
inline std::string toS(const std::string&s){return s;} inline std::string toS(const char*s){return s;} inline std::string toS(long long v){return std::to_string(v);} inline std::string toS(unsigned long long v){return std::to_string(v);} inline std::string toS(int v){return std::to_string(v);} inline std::string toS(unsigned v){return std::to_string(v);} inline std::string toS(long v){return std::to_string(v);} inline std::string toS(double v){return std::to_string(v);}
template<class...A> void Print(A...a){ std::string s; (void)std::initializer_list<int>{ (s+=toS(a),0)... }; g_printed.push_back(s); if(getenv("GF_VERBOSE")) printf("  | %s\n",s.c_str()); }
inline std::string StringSubstr(const std::string&s,int p,int n=-1){ if(p>=(int)s.size()) return ""; return n<0?s.substr(p):s.substr(p,n); }
extern bool g_expertRemoved; inline void ExpertRemove(){ g_expertRemoved=true; }
template<class...A> void PrintFormat(const std::string&f,A...a){ Print(StringFormat(f,a...)); }
inline int StringLen(const std::string&s){return (int)s.size();}
inline int StringGetCharacter(const std::string&s,int i){return (unsigned char)s[i];}
inline bool StringToLower(std::string&s){for(auto&c:s)c=tolower(c);return true;}
inline int StringFind(const std::string&s,const std::string&t){size_t p=s.find(t);return p==std::string::npos?-1:(int)p;}
inline int StringSplit(const std::string&s,char sep,MqlArr<std::string>&out){out.v.clear();size_t st=0;if(s.empty())return 0;while(true){size_t p=s.find(sep,st);if(p==std::string::npos){out.v.push_back(s.substr(st));break;}out.v.push_back(s.substr(st,p-st));st=p+1;}return (int)out.v.size();}
inline bool StringTrimLeft(std::string&s){s.erase(0,s.find_first_not_of(' ')==std::string::npos?s.size():s.find_first_not_of(' '));return true;}
inline bool StringTrimRight(std::string&s){size_t p=s.find_last_not_of(' ');s.erase(p==std::string::npos?0:p+1);return true;}
inline long StringToInteger(const std::string&s){return atol(s.c_str());}
inline std::string IntegerToString(long long v){return std::to_string(v);}
inline std::string DoubleToString(double v,int d){char b[64];snprintf(b,64,"%.*f",d,v);return b;}
#define TIME_DATE 1
#define TIME_SECONDS 2
inline std::string TimeToString(datetime t,int f=5){ time_t tt=t; struct tm m; gmtime_r(&tt,&m); char b[64]; if(f&2) strftime(b,64,"%Y.%m.%d %H:%M:%S",&m); else strftime(b,64,"%Y.%m.%d %H:%M",&m); return b; }
// ---- constants
enum { INIT_SUCCEEDED=0,INIT_FAILED=1,INIT_PARAMETERS_INCORRECT=2 };
#define INVALID_HANDLE (-1)
enum ENUM_ORDER_TYPE { ORDER_TYPE_BUY=0,ORDER_TYPE_SELL=1 };
enum ENUM_ORDER_TYPE_FILLING { ORDER_FILLING_FOK=0,ORDER_FILLING_IOC=1,ORDER_FILLING_RETURN=2 };
enum ENUM_TRADE_REQUEST_ACTIONS { TRADE_ACTION_DEAL=1,TRADE_ACTION_SLTP=6,TRADE_ACTION_REMOVE=8 };
enum { POSITION_TYPE_BUY=0,POSITION_TYPE_SELL=1 };
enum ENUM_POSITION_PROPERTY_INTEGER { POSITION_TIME=1,POSITION_TYPE,POSITION_MAGIC,POSITION_IDENTIFIER };
enum ENUM_POSITION_PROPERTY_DOUBLE { POSITION_VOLUME=1,POSITION_PRICE_OPEN,POSITION_SL,POSITION_TP,POSITION_PROFIT,POSITION_SWAP };
enum ENUM_POSITION_PROPERTY_STRING { POSITION_SYMBOL=1 };
enum ENUM_DEAL_PROPERTY_INTEGER { DEAL_POSITION_ID=1,DEAL_ENTRY,DEAL_MAGIC,DEAL_TYPE,DEAL_TIME,DEAL_TIME_MSC,DEAL_ORDER };
enum ENUM_DEAL_PROPERTY_DOUBLE { DEAL_VOLUME=1,DEAL_PRICE,DEAL_PROFIT,DEAL_COMMISSION,DEAL_SWAP };
enum ENUM_DEAL_PROPERTY_STRING { DEAL_SYMBOL=1 };
enum { DEAL_ENTRY_IN=0,DEAL_ENTRY_OUT=1,DEAL_ENTRY_INOUT=2,DEAL_ENTRY_OUT_BY=3 };
enum { DEAL_TYPE_BUY=0,DEAL_TYPE_SELL=1 };
enum ENUM_ORDER_PROPERTY_INTEGER { ORDER_MAGIC=1,ORDER_POSITION_ID,ORDER_STATE };
enum ENUM_ORDER_PROPERTY_DOUBLE { ORDER_VOLUME_INITIAL=1,ORDER_VOLUME_CURRENT };
enum ENUM_ORDER_PROPERTY_STRING { ORDER_SYMBOL=1 };
enum { ORDER_STATE_FILLED=4,ORDER_STATE_CANCELED=2,ORDER_STATE_REJECTED=5,ORDER_STATE_EXPIRED=6 };
enum { TRADE_RETCODE_REQUOTE=10004,TRADE_RETCODE_REJECT=10006,TRADE_RETCODE_CANCEL=10007,TRADE_RETCODE_PLACED=10008,TRADE_RETCODE_DONE=10009,TRADE_RETCODE_DONE_PARTIAL=10010,
 TRADE_RETCODE_ERROR=10011,TRADE_RETCODE_TIMEOUT=10012,TRADE_RETCODE_INVALID=10013,TRADE_RETCODE_INVALID_VOLUME=10014,TRADE_RETCODE_INVALID_PRICE=10015,TRADE_RETCODE_INVALID_STOPS=10016,
 TRADE_RETCODE_TRADE_DISABLED=10017,TRADE_RETCODE_MARKET_CLOSED=10018,TRADE_RETCODE_NO_MONEY=10019,TRADE_RETCODE_PRICE_CHANGED=10020,TRADE_RETCODE_PRICE_OFF=10021,
 TRADE_RETCODE_INVALID_EXPIRATION=10022,TRADE_RETCODE_TOO_MANY_REQUESTS=10024,TRADE_RETCODE_CONNECTION=10031,TRADE_RETCODE_FROZEN=10029,TRADE_RETCODE_INVALID_FILL=10030,
 TRADE_RETCODE_LIMIT_ORDERS=10033,TRADE_RETCODE_LIMIT_VOLUME=10034,TRADE_RETCODE_CLOSE_ONLY=10044 };
enum ENUM_SYMBOL_INFO_INTEGER { SYMBOL_FILLING_MODE=1,SYMBOL_TRADE_EXEMODE,SYMBOL_TRADE_MODE,SYMBOL_TRADE_STOPS_LEVEL,SYMBOL_TRADE_FREEZE_LEVEL };
enum ENUM_SYMBOL_INFO_DOUBLE { SYMBOL_TRADE_TICK_SIZE=1,SYMBOL_POINT,SYMBOL_VOLUME_STEP,SYMBOL_VOLUME_MIN,SYMBOL_VOLUME_MAX,SYMBOL_BID,SYMBOL_ASK };
enum { SYMBOL_FILLING_FOK=1,SYMBOL_FILLING_IOC=2 };
enum { SYMBOL_TRADE_EXECUTION_MARKET=2 };
enum { SYMBOL_TRADE_MODE_FULL=4 };
enum ENUM_ACCOUNT_INFO_INTEGER { ACCOUNT_LOGIN=1,ACCOUNT_MARGIN_MODE,ACCOUNT_TRADE_ALLOWED,ACCOUNT_TRADE_EXPERT };
enum ENUM_ACCOUNT_MARGIN_MODE { ACCOUNT_MARGIN_MODE_RETAIL_NETTING=0,ACCOUNT_MARGIN_MODE_EXCHANGE=1,ACCOUNT_MARGIN_MODE_RETAIL_HEDGING=2 };
enum ENUM_ACCOUNT_INFO_DOUBLE { ACCOUNT_MARGIN_FREE=1 };
enum ENUM_ACCOUNT_INFO_STRING { ACCOUNT_SERVER=1,ACCOUNT_COMPANY,ACCOUNT_CURRENCY };
enum { TERMINAL_CONNECTED=1,TERMINAL_TRADE_ALLOWED };
enum { MQL_TESTER=1,MQL_TRADE_ALLOWED,MQL_VISUAL_MODE };
enum { FILE_READ=1,FILE_WRITE=2,FILE_CSV=4,FILE_ANSI=8,FILE_COMMON=16,FILE_SHARE_READ=32,FILE_BIN=64,FILE_TXT=128 };
enum { SEEK_SET_=0,SEEK_END_=2 };
#define SEEK_END 2
enum { TRADE_TRANSACTION_HISTORY_ADD=6,TRADE_TRANSACTION_DEAL_ADD=5 };
enum { STAT_TRADES=1,STAT_PROFIT,STAT_PROFIT_FACTOR,STAT_EQUITY_DDREL_PERCENT };
enum { CHARTEVENT_OBJECT_CLICK=1 };
// ---- structs
struct MqlTick { datetime time; double bid,ask,last; ulong volume; long time_msc; uint flags; };
struct MqlTradeRequest { ENUM_TRADE_REQUEST_ACTIONS action; ulong magic,order; std::string symbol; double volume,price,stoplimit,sl,tp; ulong deviation; ENUM_ORDER_TYPE type; ENUM_ORDER_TYPE_FILLING type_filling; int type_time; datetime expiration; std::string comment; ulong position,position_by; };
struct MqlTradeResult { uint retcode; ulong deal,order; double volume,price,bid,ask; std::string comment; uint request_id; };
struct MqlTradeCheckResult { uint retcode; double balance,equity,profit,margin,margin_free,margin_level; std::string comment; };
struct MqlTradeTransaction { int type; std::string symbol; };
// ---- world
struct MPos { ulong ticket,id; std::string sym; ulong magic; int type; double vol,open,sl,tp,profit,swap; datetime time; };
struct MDeal { ulong ticket,order,pos; std::string sym; ulong magic; int type,entry; double vol,price,profit,comm,swap; datetime time; long msc; };
struct MOrd { ulong ticket,pos; ulong magic; std::string sym; int state; double vinit,vcur; };
struct World {
  std::string symbol="USDJPY"; datetime server_now=0, gmt_offset_err=0; double bid=150.000, ask=150.010; int digits=3;
  bool tester=true, connected=true, netting=false, algo=true; std::string server="ICMarketsSC-Demo", company="Raw Trading Ltd";
  int profile_srv_off_model=0; // unused
  std::vector<MPos> pos; std::vector<MDeal> deals; std::vector<MOrd> hord; ulong next=1000;
  std::map<std::string,double> gv; std::vector<MDeal> sel; int sendCount=0, closeSends=0, openSends=0;
  // fault injection: queue of retcodes for next sends (0 = normal). If "swallow" flag set the order does not execute.
  std::vector<uint> faults; bool faultSwallow=true; double free_margin=1e9;
  datetime true_utc=0; // for TimeGMT
  int  sel_pos=-1;
  std::vector<long> h1;
};
extern World W;
inline datetime TimeCurrent(){return W.server_now;} inline datetime TimeTradeServer(){return W.server_now;}
inline datetime TimeLocal(){return W.server_now;} inline datetime TimeGMT(){return W.true_utc;}
inline long MQLInfoInteger(int p){ if(p==MQL_TESTER) return W.tester; if(p==MQL_TRADE_ALLOWED) return W.algo; return 0; }
inline long TerminalInfoInteger(int p){ if(p==TERMINAL_CONNECTED) return W.connected; return W.algo; }
inline long AccountInfoInteger(int p){ if(p==ACCOUNT_LOGIN) return 12345; if(p==ACCOUNT_MARGIN_MODE) return W.netting?ACCOUNT_MARGIN_MODE_RETAIL_NETTING:ACCOUNT_MARGIN_MODE_RETAIL_HEDGING; return 1; }
inline std::string AccountInfoString(int p){ return p==ACCOUNT_SERVER?W.server:p==ACCOUNT_COMPANY?W.company:"USD"; }
inline double AccountInfoDouble(int){return W.free_margin;}
#define _Symbol W.symbol
#define _Digits W.digits
#define _Point 0.001
inline double SymbolInfoDouble(const std::string&,int p){ switch(p){case SYMBOL_TRADE_TICK_SIZE:case SYMBOL_POINT:return 0.001;case SYMBOL_VOLUME_STEP:case SYMBOL_VOLUME_MIN:return 0.01;case SYMBOL_VOLUME_MAX:return 100;case SYMBOL_BID:return W.bid;case SYMBOL_ASK:return W.ask;} return 0; }
inline long SymbolInfoInteger(const std::string&,int p){ switch(p){case SYMBOL_FILLING_MODE:return 3;case SYMBOL_TRADE_EXEMODE:return SYMBOL_TRADE_EXECUTION_MARKET;case SYMBOL_TRADE_MODE:return SYMBOL_TRADE_MODE_FULL;case SYMBOL_TRADE_STOPS_LEVEL:return 0;case SYMBOL_TRADE_FREEZE_LEVEL:return 0;} return 0; }
inline bool SymbolInfoTick(const std::string&,MqlTick&q){ q.time=W.server_now;q.bid=W.bid;q.ask=W.ask;q.last=0;q.volume=0;q.time_msc=(long)W.server_now*1000;q.flags=0; return W.bid>0; }
inline bool OrderCheck(const MqlTradeRequest&,MqlTradeCheckResult&c){c.retcode=0;return true;}
inline bool OrderCalcMargin(ENUM_ORDER_TYPE,const std::string&,double v,double,double&m){m=v*3000;return true;}
// globals
inline double GlobalVariableGet(const std::string&k){auto i=W.gv.find(k);return i==W.gv.end()?0:i->second;}
inline datetime GlobalVariableSet(const std::string&k,double v){W.gv[k]=v;return 1;}
inline bool GlobalVariableCheck(const std::string&k){return W.gv.count(k)>0;}
inline bool GlobalVariableDel(const std::string&k){return W.gv.erase(k)>0;}
inline void GlobalVariablesFlush(){}
// positions
inline int PositionsTotal(){return (int)W.pos.size();}
inline ulong PositionGetTicket(int i){ if(i<0||i>=(int)W.pos.size())return 0; W.sel_pos=i; return W.pos[i].ticket; }
inline bool PositionSelectByTicket(ulong t){ for(size_t i=0;i<W.pos.size();i++) if(W.pos[i].ticket==t){W.sel_pos=(int)i;return true;} return false; }
inline long PositionGetInteger(int p){ MPos&x=W.pos[W.sel_pos]; switch(p){case POSITION_TIME:return x.time;case POSITION_TYPE:return x.type;case POSITION_MAGIC:return (long)x.magic;case POSITION_IDENTIFIER:return (long)x.id;} return 0; }
inline double PositionGetDouble(int p){ MPos&x=W.pos[W.sel_pos]; switch(p){case POSITION_VOLUME:return x.vol;case POSITION_PRICE_OPEN:return x.open;case POSITION_SL:return x.sl;case POSITION_TP:return x.tp;case POSITION_PROFIT:return x.profit;case POSITION_SWAP:return x.swap;} return 0; }
inline std::string PositionGetString(int){return W.pos[W.sel_pos].sym;}
// orders
inline int OrdersTotal(){return 0;} inline ulong OrderGetTicket(int){return 0;} inline bool OrderSelect(ulong){return false;}
inline std::string OrderGetString(int){return "";} inline long OrderGetInteger(int){return 0;}
inline bool HistoryOrderSelect(ulong t){ for(size_t i=0;i<W.hord.size();i++) if(W.hord[i].ticket==t){W.sel_pos=(int)i;return true;} return false; }
inline std::string HistoryOrderGetString(ulong,int){return W.symbol;}
inline long HistoryOrderGetInteger(ulong t,int p){ for(auto&o:W.hord) if(o.ticket==t){ if(p==ORDER_MAGIC)return (long)o.magic; if(p==ORDER_POSITION_ID)return (long)o.pos; if(p==ORDER_STATE)return o.state;} return 0; }
inline double HistoryOrderGetDouble(ulong t,int p){ for(auto&o:W.hord) if(o.ticket==t) return p==ORDER_VOLUME_INITIAL?o.vinit:o.vcur; return 0; }
// history
inline bool HistorySelect(datetime a,datetime b){ W.sel.clear(); for(auto&d:W.deals) if(d.time>=a&&d.time<=b) W.sel.push_back(d); return true; }
inline bool HistorySelectByPosition(ulong id){ W.sel.clear(); for(auto&d:W.deals) if(d.pos==id) W.sel.push_back(d); return true; }
inline int HistoryDealsTotal(){return (int)W.sel.size();}
inline ulong HistoryDealGetTicket(int i){ return i<(int)W.sel.size()?W.sel[i].ticket:0; }
inline MDeal* FD(ulong t){ for(auto&d:W.sel) if(d.ticket==t) return &d; static MDeal z{}; return &z; }
inline long HistoryDealGetInteger(ulong t,int p){ MDeal*d=FD(t); switch(p){case DEAL_POSITION_ID:return (long)d->pos;case DEAL_ENTRY:return d->entry;case DEAL_MAGIC:return (long)d->magic;case DEAL_TYPE:return d->type;case DEAL_TIME:return d->time;case DEAL_TIME_MSC:return d->msc;case DEAL_ORDER:return (long)d->order;} return 0; }
inline double HistoryDealGetDouble(ulong t,int p){ MDeal*d=FD(t); switch(p){case DEAL_VOLUME:return d->vol;case DEAL_PRICE:return d->price;case DEAL_PROFIT:return d->profit;case DEAL_COMMISSION:return d->comm;case DEAL_SWAP:return d->swap;} return 0; }
inline std::string HistoryDealGetString(ulong t,int){return FD(t)->sym;}
// OrderSend: executes at current bid/ask; fault injection supported
inline void add_deal(MPos&p,int entry,double vol,double price,ulong order){ MDeal d{}; d.ticket=W.next++;d.order=order;d.pos=p.id;d.sym=p.sym;d.magic=p.magic;d.type=(entry==DEAL_ENTRY_IN)?p.type:1-p.type;d.entry=entry;d.vol=vol;d.price=price;d.time=W.server_now;d.msc=(long)W.server_now*1000;
  d.comm=-3.5*vol; if(entry==DEAL_ENTRY_OUT) d.profit=(p.type==0?(price-p.open):(p.open-price))*vol*100000/price; W.deals.push_back(d); }
inline bool OrderSend(const MqlTradeRequest&r,MqlTradeResult&rs){
  rs=MqlTradeResult(); W.sendCount++;
  if(r.action==TRADE_ACTION_REMOVE){rs.retcode=TRADE_RETCODE_DONE;return true;}
  if(r.action==TRADE_ACTION_SLTP){ for(auto&p:W.pos) if(p.ticket==r.position){p.sl=r.sl;p.tp=r.tp;} rs.retcode=TRADE_RETCODE_DONE; return true; }
  bool closing=r.position>0; if(closing)W.closeSends++; else W.openSends++;
  if(!W.faults.empty()){ uint f=W.faults.front(); W.faults.erase(W.faults.begin()); if(f){ rs.retcode=f; bool amb=(f==TRADE_RETCODE_TIMEOUT||f==TRADE_RETCODE_CONNECTION||f==0);
      if(amb && !W.faultSwallow) goto exec; rs.comment="fault"; return false; } }
  exec:
  { ulong ord=W.next++; rs.order=ord;
    if(closing){ int k=-1; for(size_t i=0;i<W.pos.size();i++) if(W.pos[i].ticket==r.position)k=(int)i; if(k<0){rs.retcode=TRADE_RETCODE_REJECT;return false;}
      MPos p=W.pos[k]; double px=(p.type==0)?W.bid:W.ask; add_deal(p,DEAL_ENTRY_OUT,p.vol,px,ord); W.hord.push_back(MOrd{ord,p.id,r.magic,W.symbol,ORDER_STATE_FILLED,p.vol,0}); W.pos.erase(W.pos.begin()+k); }
    else { MPos p{}; p.ticket=W.next++; p.id=p.ticket; p.sym=r.symbol; p.magic=r.magic; p.type=(int)r.type; p.vol=r.volume; p.open=(r.type==ORDER_TYPE_BUY)?W.ask:W.bid; p.sl=r.sl; p.time=W.server_now;
      W.pos.push_back(p); add_deal(p,DEAL_ENTRY_IN,p.vol,p.open,ord); W.hord.push_back(MOrd{ord,p.id,r.magic,W.symbol,ORDER_STATE_FILLED,p.vol,0}); rs.deal=p.ticket; }
    rs.retcode=TRADE_RETCODE_DONE; return true; }
}
// files: real files under ./out
extern std::map<int,int> g_ftxt; extern std::map<int,FILE*> g_files; extern std::map<int,std::string> g_fname; extern int g_fh;
inline int FileOpen(const std::string&n,int fl,char=','){ std::string path="out/"+n; FILE*f=fopen(path.c_str(),(fl&FILE_WRITE)?((fl&FILE_READ)?"a+":"w"):"r"); if(!f)return INVALID_HANDLE; g_files[++g_fh]=f; g_fname[g_fh]=path; g_ftxt[g_fh]=(fl&FILE_TXT)?1:0; return g_fh; }
inline long FileSize(int h){ long cur=ftell(g_files[h]); fseek(g_files[h],0,SEEK_END_ ? 2:2); long s=ftell(g_files[h]); fseek(g_files[h],cur,0); return s; }
inline void FileSeek(int h,long,int){fseek(g_files[h],0,2);}
inline void FileClose(int h){fclose(g_files[h]);g_files.erase(h);}
inline std::string fw1(const std::string&s){return s;} inline std::string fw1(const char*s){return s;} inline std::string fw1(double d){char b[64];snprintf(b,64,"%.10g",d);return b;} inline std::string fw1(long long d){return std::to_string(d);} inline std::string fw1(int d){return std::to_string(d);} inline std::string fw1(long d){return std::to_string(d);} inline std::string fw1(ulong d){return std::to_string(d);}
template<class...A> void FileWrite(int h,A...a){ std::vector<std::string> v={fw1(a)...}; std::string line; for(size_t i=0;i<v.size();i++){ if(i)line+=","; line+=v[i]; } line+="\n"; fputs(line.c_str(),g_files[h]); fflush(g_files[h]); }
inline int GetLastError(){return 0;} inline void ResetLastError(){}
inline bool EventSetTimer(int){return true;} inline void EventKillTimer(){}
// tester stats
inline double TesterStatistics(int){return 0;}
// chart/object stubs (visual file compiles; behaviour not exercised)
#define C(a,b,c) ((unsigned)((a)|((b)<<8)|((c)<<16)))
enum { clrBlack=0 };
enum { OBJ_LABEL=1,OBJ_RECTANGLE_LABEL,OBJ_BUTTON }; enum { CORNER_LEFT_UPPER=0 }; enum { BORDER_FLAT=0 };
enum ENUM_OBJECT_PROPERTY_INTEGER { OBJPROP_CORNER=1,OBJPROP_XDISTANCE,OBJPROP_YDISTANCE,OBJPROP_XSIZE,OBJPROP_YSIZE,OBJPROP_BGCOLOR,OBJPROP_COLOR,OBJPROP_BORDER_TYPE,OBJPROP_ZORDER,OBJPROP_BACK,OBJPROP_SELECTABLE,OBJPROP_HIDDEN,OBJPROP_FONTSIZE,OBJPROP_BORDER_COLOR,OBJPROP_STATE };
enum ENUM_OBJECT_PROPERTY_STRING { OBJPROP_FONT=100,OBJPROP_TEXT };
enum { CHART_EVENT_OBJECT_CREATE=1,CHART_FOREGROUND };
inline long ObjectGetInteger(int,const std::string&,int){return -999;} inline std::string ObjectGetString(int,const std::string&,int){return "\x01";}
inline bool ObjectSetInteger(int,const std::string&,int,long){return true;} inline bool ObjectSetString(int,const std::string&,int,const std::string&){return true;}
inline int ObjectFind(int,const std::string&){return -1;} inline bool ObjectCreate(int,const std::string&,int,int,int,int){return true;} inline bool ObjectDelete(int,const std::string&){return true;}
inline int ObjectsDeleteAll(int,const std::string&){return 0;} inline void ChartRedraw(int){} inline long ChartGetInteger(int,int){return 0;} inline bool ChartSetInteger(int,int,long){return true;}

enum { PERIOD_H1=16385, PERIOD_M15=15 };
inline int CopyTime(const std::string&,int,int,int count,MqlArr<datetime>&out){ out.v.clear(); std::vector<long> ok; for(long x:W.h1) if(x<=W.server_now) ok.push_back(x); int n=(int)ok.size(); for(int i=std::max(0,n-count);i<n;i++) out.v.push_back(ok[i]); return (int)out.v.size(); }
inline std::string FileReadString(int h){ std::string s; int c; bool txt=g_ftxt[h]; while((c=fgetc(g_files[h]))!=EOF){ if(c=='\n'||(!txt&&c==',')) break; if(c!='\r') s+=(char)c; } return s; }
inline bool FileIsEnding(int h){ int c=fgetc(g_files[h]); if(c==EOF) return true; ungetc(c,g_files[h]); return false; }
inline void FileWriteString(int h,const std::string&s){ fputs(s.c_str(),g_files[h]); fflush(g_files[h]); }
inline bool SymbolSelect(const std::string&,bool){return true;}
inline bool StringToUpper(std::string&s){for(auto&c:s)c=toupper(c);return true;}
inline int StringReplace(std::string&s,const std::string&f,const std::string&r){int n=0;size_t p=0;while((p=s.find(f,p))!=std::string::npos){s.replace(p,f.size(),r);p+=r.size();n++;}return n;}
