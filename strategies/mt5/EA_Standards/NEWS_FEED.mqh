//+------------------------------------------------------------------+
//| NEWS_FEED 1.0 - one accessor for the Forex Factory weekly calendar |
//|                                                                  |
//|  Copy this block VERBATIM into every EA's ExecutionRuntime.mqh     |
//|  (between the BEGIN/END markers). It is owned by the standard:     |
//|  fix it here, re-splice, then verify with tools/news_verify.py.     |
//|                                                                  |
//|  Why it exists                                                      |
//|    The EAs want Forex Factory (accuracy), not the terminal's own    |
//|    calendar. Four EAs each called WebRequest directly, so a failed  |
//|    fetch silently changed their behaviour mid-run. This accessor:   |
//|      1. fetches the SAME url, so the data and the decisions that    |
//|         parse it are unchanged;                                    |
//|      2. keeps the last good payload in a Common file that every EA  |
//|         on the machine shares, so five EAs do one request instead   |
//|         of five;                                                   |
//|      3. falls back to that snapshot when the network is down;       |
//|      4. is INERT in the Strategy Tester: no WebRequest (the tester  |
//|         forbids it) and no snapshot, so a backtest never depends on |
//|         a calendar file. News is a live guard only.                 |
//|                                                                  |
//|  Contract                                                          |
//|    int NewsFeedGet(string &json, datetime &fetchedUtc,              |
//|                    bool &fromCache)                                 |
//|      200 -> json holds the calendar (fresh or cached)                |
//|        0 -> nothing usable (no network and no snapshot)             |
//|       <0 -> nothing usable; the value is the last HTTP/error code    |
//|    The caller keeps its own parser, week handling and policy.        |
//+------------------------------------------------------------------+
// ===== NEWS-FEED 1.0 BEGIN ===================================================================================
#define NF_VERSION        "1.0"
#define NF_TTL_FRESH      3600        // seconds a payload is considered current
#define NF_RETRY          300         // seconds between failed attempts
#define NF_STALE_MAX      604800      // one week: the calendar itself is weekly
#define NF_URL            "https://nfs.faireconomy.media/ff_calendar_thisweek.json"
#define NF_BODY           "NewsFeed_ff_weekly.json"
#define NF_META           "NewsFeed_ff_weekly.meta"

// Reads the shared snapshot. Returns true when a payload no older than NF_STALE_MAX is present.
bool NewsFeedReadCache(string &json, datetime &fetchedUtc, long &retryUntil)
{
   json = "";
   fetchedUtc = 0;
   retryUntil = 0;
   int meta = FileOpen(NF_META, FILE_READ | FILE_TXT | FILE_COMMON);
   if(meta != INVALID_HANDLE)
   {
      string line = FileReadString(meta);
      FileClose(meta);
      long stamp = (long)StringToInteger(line);
      if(stamp > 0) fetchedUtc = (datetime)stamp;
   }
   int body = FileOpen(NF_BODY, FILE_READ | FILE_BIN | FILE_COMMON);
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
   if(StringLen(json) < 8)
   {
      json = "";
      return false;
   }
   return(fetchedUtc > 0 && TimeGMT() >= fetchedUtc && TimeGMT() - fetchedUtc <= NF_STALE_MAX);
}

// Stores a payload plus its fetch time. Best effort: a read-only sandbox must not break the EA.
void NewsFeedWriteCache(const string json, const datetime fetchedUtc)
{
   if(StringLen(json) < 8) return;
   int body = FileOpen(NF_BODY, FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(body == INVALID_HANDLE) return;
   uchar raw[];
   int len = StringToCharArray(json, raw, 0, -1, CP_UTF8);
   if(len > 1) FileWriteArray(body, raw, 0, len - 1);   // drop the terminating zero
   FileClose(body);
   int meta = FileOpen(NF_META, FILE_WRITE | FILE_TXT | FILE_COMMON);
   if(meta == INVALID_HANDLE) return;
   FileWriteString(meta, IntegerToString((long)fetchedUtc));
   FileClose(meta);
}

// One accessor for every EA. Never halts, never blocks longer than the request timeout.
int NewsFeedGet(string &json, datetime &fetchedUtc, bool &fromCache)
{
   json = "";
   fetchedUtc = 0;
   fromCache = false;

   // The tester forbids WebRequest and there is no calendar for historical dates: the guard is inert there.
   if((bool)MQLInfoInteger(MQL_TESTER) || (bool)MQLInfoInteger(MQL_OPTIMIZATION))
   {
      json = "";
      return(0);
   }

   long retryUntil = 0;
   bool haveCache = NewsFeedReadCache(json, fetchedUtc, retryUntil);
   datetime now = TimeGMT();
   if(haveCache && now >= fetchedUtc && now - fetchedUtc < NF_TTL_FRESH)
      return(200);                                   // current: no request at all
   if(now < retryUntil)
   {
      if(haveCache)
      {
         fromCache = true;
         return(200);
      }
      return(-1);
   }

   if(!(bool)TerminalInfoInteger(TERMINAL_CONNECTED))
   {
      if(haveCache)
      {
         fromCache = true;
         return(200);
      }
      return(0);
   }

   char request[], response[];
   string headers;
   ResetLastError();
   int status = WebRequest("GET", NF_URL, "User-Agent: Mozilla/5.0\r\nAccept: application/json\r\n",
                           5000, request, response, headers);
   int requestError = GetLastError();
   if(status == 200 && ArraySize(response) > 8)
   {
      string payload = CharArrayToString(response, 0, -1, CP_UTF8);
      if(StringLen(payload) > 8)
      {
         json = payload;
         fetchedUtc = TimeGMT();
         NewsFeedWriteCache(payload, fetchedUtc);
         return(200);
      }
   }

   // Failure: back off, and serve the snapshot if there is one. A stale-but-real calendar is better
   // than no calendar, and the EA's own policy decides what to do with it.
   int backoff = FileOpen(NF_META, FILE_WRITE | FILE_TXT | FILE_COMMON);
   if(backoff != INVALID_HANDLE)
   {
      FileWriteString(backoff, IntegerToString((long)(haveCache && fetchedUtc > 0 ? fetchedUtc : now)));
      FileClose(backoff);
   }
   if(haveCache)
   {
      fromCache = true;
      return(200);
   }
   json = "";
   return(status > 0 ? status : -requestError);
}
// ===== NEWS-FEED 1.0 END =====================================================================================
