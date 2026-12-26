#property strict
#property version "1.01"
// Refresh export for engine/update_ustec_1m.py. Run on the USTEC M1 chart.
// Writes Terminal/Common/Files/USTEC_M1_tail.csv with broker server stamps.
void OnStart()
{
   MqlRates r[];
   datetime from = TimeCurrent() - 180*24*60*60;
   int total = CopyRates("USTEC", PERIOD_M1, from, TimeCurrent()+60, r);
   PrintFormat("USTEC M1 copied=%d err=%d", total, GetLastError());
   if(total <= 0) return;
   int fh = FileOpen("USTEC_M1_tail.csv", FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(fh == INVALID_HANDLE) { PrintFormat("open fail %d", GetLastError()); return; }
   FileWrite(fh, "server_ts,open,high,low,close,volume");
   for(int i=0; i<total; i++)
      FileWrite(fh, StringFormat("%I64d,%.5f,%.5f,%.5f,%.5f,%I64d", (long)r[i].time, r[i].open, r[i].high, r[i].low, r[i].close, (long)r[i].tick_volume));
   FileClose(fh);
   PrintFormat("USTEC M1 written=%d first=%s last=%s", total, TimeToString(r[0].time, TIME_DATE|TIME_MINUTES), TimeToString(r[total-1].time, TIME_DATE|TIME_MINUTES));
}
