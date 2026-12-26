//+------------------------------------------------------------------+
//|                                              NewsGuardCore.mqh   |
//|  Shared news blackout engine. One source for every EA.           |
//|                                                                  |
//|  The EA declares the inputs (same names, same comments, in the   |
//|  same order) and calls:                                          |
//|     NewsGuardConfigure(News_Impact, News_Window, "USD");          |
//|     NewsGuardPoll();                    // init and timer         |
//|     NewsGuardEntryBlocked()             // gate every entry       |
//|     NewsGuardBlackout()                 // cancel pendings        |
//|     NewsGuardModifyPaused(News_Block_Modification)  // trail/SL  |
//|     NewsGuardPreRelease()               // flatten lead           |
//|                                                                  |
//|  The tester is inert: no calendar exists for historical dates, so |
//|  the guard never changes a backtest. Live, an enabled guard that  |
//|  cannot read a usable calendar fails closed for entries only.     |
//+------------------------------------------------------------------+
#ifndef NEWS_GUARD_CORE_MQH
#define NEWS_GUARD_CORE_MQH

#define NG_URL        "https://nfs.faireconomy.media/ff_calendar_thisweek.json"
#define NG_BODY       "NewsFeed_ff_weekly.json"
#define NG_META       "NewsFeed_ff_weekly.meta"
#define NG_TTL        3600
#define NG_RETRY      300
#define NG_STALE_MAX  604800

struct NGEvent
{
   datetime timeUTC;
   string   title;
   string   impact;
};

NGEvent  g_ngEvents[];
int      g_ngImpact        = 0;      // 0 = off
int      g_ngWindowMinutes = 10;
string   g_ngCurrencies    = "USD";
datetime g_ngWeek          = 0;
datetime g_ngFetchedUtc    = 0;
ulong    g_ngSuccessMs     = 0;
ulong    g_ngAttemptMs     = 0;
int      g_ngStatus        = 0;
bool     g_ngReady         = false;
bool     g_ngLogged        = false;

void NewsGuardConfigure(const int impact, const int windowMinutes, const string currencies)
{
   g_ngImpact        = impact;
   g_ngWindowMinutes = (windowMinutes > 0) ? windowMinutes : 10;
   g_ngCurrencies    = currencies;
   StringToUpper(g_ngCurrencies);
   ArrayResize(g_ngEvents, 0);
   g_ngReady = false;
   g_ngWeek = 0;
   g_ngFetchedUtc = 0;
   g_ngAttemptMs = 0;
   g_ngLogged = false;
   g_ngStatus = 0;
}

bool NewsGuardIsTester()
{
   return((bool)MQLInfoInteger(MQL_TESTER) || (bool)MQLInfoInteger(MQL_OPTIMIZATION));
}

datetime NewsGuardWeek(datetime ny)
{
   MqlDateTime d;
   TimeToStruct(ny, d);
   return((datetime)((long)ny / 86400 * 86400) - d.day_of_week * 86400);
}

string NewsGuardField(const string row, const string key)
{
   int p = StringFind(row, "\"" + key + "\"");
   if(p < 0) return("");
   p = StringFind(row, ":", p + StringLen(key) + 2);
   if(p < 0) return("");
   p++;
   while(p < StringLen(row) && StringGetCharacter(row, p) <= 32) p++;
   if(StringGetCharacter(row, p) != '\"') return("");
   string value = "";
   bool escape = false;
   for(int i = p + 1; i < StringLen(row); i++)
   {
      ushort c = StringGetCharacter(row, i);
      if(escape) { value += ShortToString(c); escape = false; continue; }
      if(c == '\\') { escape = true; continue; }
      if(c == '\"') return(value);
      value += ShortToString(c);
   }
   return("");
}

bool NewsGuardIso(const string stamp, datetime &utc)
{
   int n = StringLen(stamp);
   if((n != 25 && n != 20) || StringSubstr(stamp, 4, 1) != "-" || StringSubstr(stamp, 7, 1) != "-"
      || StringSubstr(stamp, 10, 1) != "T" || StringSubstr(stamp, 13, 1) != ":" || StringSubstr(stamp, 16, 1) != ":") return(false);
   for(int i = 0; i < 19; i++)
   {
      if(i == 4 || i == 7 || i == 10 || i == 13 || i == 16) continue;
      ushort c = StringGetCharacter(stamp, i);
      if(c < '0' || c > '9') return(false);
   }
   MqlDateTime d = {};
   d.year = (int)StringToInteger(StringSubstr(stamp, 0, 4));
   d.mon  = (int)StringToInteger(StringSubstr(stamp, 5, 2));
   d.day  = (int)StringToInteger(StringSubstr(stamp, 8, 2));
   d.hour = (int)StringToInteger(StringSubstr(stamp, 11, 2));
   d.min  = (int)StringToInteger(StringSubstr(stamp, 14, 2));
   d.sec  = (int)StringToInteger(StringSubstr(stamp, 17, 2));
   if(d.year < 2000 || d.mon < 1 || d.mon > 12 || d.day < 1 || d.day > 31 || d.hour > 23 || d.min > 59 || d.sec > 59) return(false);
   datetime local = StructToTime(d);
   MqlDateTime checked = {};
   TimeToStruct(local, checked);
   if(checked.year != d.year || checked.mon != d.mon || checked.day != d.day) return(false);
   int offset = 0;
   if(n == 20)
   {
      if(StringSubstr(stamp, 19, 1) != "Z") return(false);
   }
   else
   {
      ushort sign = StringGetCharacter(stamp, 19);
      if((sign != '+' && sign != '-') || StringSubstr(stamp, 22, 1) != ":") return(false);
      for(int i = 20; i < 25; i++)
      {
         if(i == 22) continue;
         ushort digit = StringGetCharacter(stamp, i);
         if(digit < '0' || digit > '9') return(false);
      }
      int h = (int)StringToInteger(StringSubstr(stamp, 20, 2));
      int m = (int)StringToInteger(StringSubstr(stamp, 23, 2));
      if(h > 14 || m > 59 || (h == 14 && m != 0)) return(false);
      offset = (h * 60 + m) * 60 * (sign == '+' ? 1 : -1);
   }
   utc = local - offset;
   return(true);
}

bool NewsGuardCurrency(const string currency)
{
   string list = "," + g_ngCurrencies + ",";
   string c = currency;
   StringToUpper(c);
   return(StringFind(list, "," + c + ",") >= 0);
}

bool NewsGuardImpactAllowed(const string name, string impact)
{
   string title = name;
   StringToUpper(title);
   StringToUpper(impact);
   if(StringFind(title, "NEW HOME SALES") >= 0 || StringFind(title, "EXISTING HOME SALES") >= 0
      || StringFind(title, "PENDING HOME SALES") >= 0 || StringFind(title, "CRUDE OIL") >= 0
      || (StringFind(title, "EIA") >= 0 && StringFind(title, "STOCK") >= 0)
      || StringFind(title, "OIL STOCK") >= 0) impact = "MEDIUM";
   if(g_ngImpact == 1) return(impact == "HIGH");
   if(g_ngImpact == 2) return(impact == "HIGH" || impact == "MEDIUM");
   if(g_ngImpact == 3) return(impact == "HIGH" || impact == "MEDIUM" || impact == "LOW");
   return(false);
}

bool NewsGuardParse(const string json, const datetime week, NGEvent &items[])
{
   ArrayResize(items, 0);
   string text = json;
   StringTrimLeft(text);
   StringTrimRight(text);
   int size = StringLen(text);
   if(size < 2 || StringGetCharacter(text, 0) != '[' || StringGetCharacter(text, size - 1) != ']') return(false);
   int start = -1, dated = 0;
   bool quoted = false, escape = false;
   for(int i = 1; i < size - 1; i++)
   {
      ushort c = StringGetCharacter(text, i);
      if(quoted)
      {
         if(escape) escape = false;
         else if(c == '\\') escape = true;
         else if(c == '\"') quoted = false;
         continue;
      }
      if(c == '\"') { quoted = true; continue; }
      if(c == '{') { if(start >= 0) return(false); start = i; continue; }
      if(c != '}') continue;
      if(start < 0) return(false);
      string row = StringSubstr(text, start, i - start + 1);
      start = -1;
      string currency = NewsGuardField(row, "country");
      string impact   = NewsGuardField(row, "impact");
      string stamp    = NewsGuardField(row, "date");
      string title    = NewsGuardField(row, "title");
      if(currency == "" || impact == "" || stamp == "" || title == "") return(false);
      datetime utc = 0;
      if(!NewsGuardIso(stamp, utc) || NewsGuardWeek(ClkUtcToNy(utc)) != week) return(false);
      dated++;
      if(NewsGuardCurrency(currency) && NewsGuardImpactAllowed(title, impact))
      {
         int n = ArraySize(items);
         ArrayResize(items, n + 1);
         items[n].timeUTC = utc;
         items[n].title   = title;
         items[n].impact  = impact;
      }
   }
   return(dated > 0 && start < 0 && !quoted);
}

bool NewsGuardReadCache(string &json, datetime &fetchedUtc)
{
   json = "";
   fetchedUtc = 0;
   int meta = FileOpen(NG_META, FILE_READ | FILE_TXT | FILE_COMMON);
   if(meta != INVALID_HANDLE)
   {
      string line = FileReadString(meta);
      FileClose(meta);
      long stamp = (long)StringToInteger(line);
      if(stamp > 0) fetchedUtc = (datetime)stamp;
   }
   int body = FileOpen(NG_BODY, FILE_READ | FILE_BIN | FILE_COMMON);
   if(body != INVALID_HANDLE)
   {
      ulong size = FileSize(body);
      if(size > 8 && size < 4000000)
      {
         uchar raw[];
         ArrayResize(raw, (int)size);
         if(FileReadArray(body, raw, 0, (int)size) == (int)size)
            json = CharArrayToString(raw, 0, (int)size, CP_UTF8);
      }
      FileClose(body);
   }
   if(StringLen(json) < 8) { json = ""; return(false); }
   return(fetchedUtc > 0 && TimeGMT() >= fetchedUtc && TimeGMT() - fetchedUtc <= NG_STALE_MAX);
}

void NewsGuardWriteCache(const string json, const datetime fetchedUtc)
{
   if(StringLen(json) < 8) return;
   int body = FileOpen(NG_BODY, FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(body == INVALID_HANDLE) return;
   uchar raw[];
   int len = StringToCharArray(json, raw, 0, -1, CP_UTF8);
   if(len > 1) FileWriteArray(body, raw, 0, len - 1);
   FileClose(body);
   int meta = FileOpen(NG_META, FILE_WRITE | FILE_TXT | FILE_COMMON);
   if(meta == INVALID_HANDLE) return;
   FileWriteString(meta, IntegerToString((long)fetchedUtc));
   FileClose(meta);
}

int NewsGuardFetch(string &json, datetime &fetchedUtc)
{
   json = "";
   int status = 0;
   datetime now = TimeGMT();
   bool haveCache = NewsGuardReadCache(json, fetchedUtc);
   if(haveCache && now >= fetchedUtc && now - fetchedUtc < NG_TTL) return(200);
   if(!(bool)TerminalInfoInteger(TERMINAL_CONNECTED)) return(haveCache ? 200 : 0);
   char request[], response[];
   string headers;
   ResetLastError();
   status = WebRequest("GET", NG_URL, "User-Agent: Mozilla/5.0\r\nAccept: application/json\r\n", 5000, request, response, headers);
   int error = GetLastError();
   if(status == 200 && ArraySize(response) > 8)
   {
      string payload = CharArrayToString(response, 0, -1, CP_UTF8);
      NGEvent validated[];
      if(StringLen(payload) > 8
         && NewsGuardParse(payload, NewsGuardWeek(ClkUtcToNy(now)), validated))
      {
         json = payload;
         fetchedUtc = TimeGMT();
         NewsGuardWriteCache(payload, fetchedUtc);
         return(200);
      }
      status = -3; // Invalid responses never overwrite a last-good snapshot.
   }
   if(haveCache) return(200);
   return(status > 0 ? status : -error);
}

bool NewsGuardFeedOK()
{
   datetime now = TimeGMT();
   return(g_ngReady && g_ngWeek == NewsGuardWeek(ClkUtcToNy(now))
          && g_ngFetchedUtc > 0 && now >= g_ngFetchedUtc && now - g_ngFetchedUtc <= NG_STALE_MAX);
}

void NewsGuardPoll()
{
   if(g_ngImpact == 0 || NewsGuardIsTester()) return;
   ulong tick = GetTickCount64();
   if(g_ngAttemptMs > 0 && tick - g_ngAttemptMs < (ulong)(NewsGuardFeedOK() ? 1800000 : 300000)) return;
   g_ngAttemptMs = tick;
   string payload;
   datetime fetched = 0;
   int status = NewsGuardFetch(payload, fetched);
   if(status != 200)
   {
      g_ngStatus = status;
      if(!g_ngLogged)
      {
         PrintFormat("NEWS_UNAVAILABLE ForexFactory calendar status %d; new entries stay blocked until it is readable", status);
         g_ngLogged = true;
      }
      return;
   }
   datetime week = NewsGuardWeek(ClkUtcToNy(TimeGMT()));
   NGEvent found[];
   if(!NewsGuardParse(payload, week, found))
   {
      g_ngReady = false;
      g_ngStatus = -3;
      if(!g_ngLogged)
      {
         Print("NEWS_UNAVAILABLE ForexFactory payload invalid or for another week; new entries stay blocked");
         g_ngLogged = true;
      }
      return;
   }
   ArrayResize(g_ngEvents, ArraySize(found));
   for(int k = 0; k < ArraySize(found); k++) g_ngEvents[k] = found[k];
   g_ngReady = true;
   g_ngWeek = week;
   g_ngFetchedUtc = fetched;
   g_ngSuccessMs = GetTickCount64();
   g_ngStatus = 200;
   if(!g_ngLogged)
   {
      PrintFormat("NEWS_READY ForexFactory calendar: %d %s release(s) this week", ArraySize(g_ngEvents), g_ngCurrencies);
      g_ngLogged = true;
   }
}

int NewsGuardHalfWindow()
{
   return(g_ngWindowMinutes * 30);
}

bool NewsGuardBlackout()
{
   if(g_ngImpact == 0 || NewsGuardIsTester() || !NewsGuardFeedOK()) return(false);
   datetime nowUtc = TimeGMT();
   int half = NewsGuardHalfWindow();
   for(int i = 0; i < ArraySize(g_ngEvents); i++)
   {
      datetime eventUtc = g_ngEvents[i].timeUTC;
      if(nowUtc >= eventUtc - half && nowUtc <= eventUtc + half) return(true);
   }
   return(false);
}

bool NewsGuardPreRelease()
{
   if(g_ngImpact == 0 || NewsGuardIsTester() || !NewsGuardFeedOK()) return(false);
   datetime nowUtc = TimeGMT();
   int half = NewsGuardHalfWindow();
   for(int i = 0; i < ArraySize(g_ngEvents); i++)
   {
      datetime eventUtc = g_ngEvents[i].timeUTC;
      if(nowUtc >= eventUtc - half && nowUtc < eventUtc) return(true);
   }
   return(false);
}

bool NewsGuardEntryBlocked()
{
   if(g_ngImpact == 0 || NewsGuardIsTester()) return(false);
   if(!NewsGuardFeedOK()) return(true);
   return(NewsGuardBlackout());
}

bool NewsGuardModifyPaused(const bool userSetting)
{
   return(userSetting && NewsGuardBlackout());
}

string NewsGuardStatus()
{
   if(g_ngImpact == 0) return("off");
   if(NewsGuardIsTester()) return("tester inert");
   if(!NewsGuardFeedOK()) return(StringFormat("calendar unavailable (%d)", g_ngStatus));
   return(StringFormat("%d events, %s, %dm", ArraySize(g_ngEvents), g_ngCurrencies, g_ngWindowMinutes));
}

#endif // NEWS_GUARD_CORE_MQH
