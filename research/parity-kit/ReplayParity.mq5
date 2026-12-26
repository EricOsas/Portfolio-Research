// Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)
#property copyright "Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)"
#property link "https://x.com/You_FoundEric"
#property version "1.00"
input string InputCsv = "ParityFixture\\bars.csv";
input string OutputCsv = "ParityFixture\\mql5.csv";

string Price(double value)
{
   string text = DoubleToString(value, 8);
   while(StringLen(text) > 0 && StringSubstr(text, StringLen(text)-1, 1) == "0")
      text = StringSubstr(text, 0, StringLen(text)-1);
   if(StringSubstr(text, StringLen(text)-1, 1) == ".") text = StringSubstr(text, 0, StringLen(text)-1);
   return text;
}

void OnStart()
{
   int file = FileOpen(InputCsv, FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON, 0, CP_UTF8);
   if(file == INVALID_HANDLE) { Print("FAIL: input file open ", GetLastError()); return; }
   string header = FileReadString(file);
   if(header != "time_utc,open,high,low,close,volume,signal")
   { FileClose(file); Print("FAIL: unexpected bar header"); return; }
   string result = "signal_id,side,entry_utc,exit_utc,entry_model,stop,target,exit_price,exit_reason,quantity\n";
   string previous = "";
   int count = 0, trades = 0;
   while(!FileIsEnding(file))
   {
      string line = FileReadString(file);
      if(line == "") continue;
      string bar[];
      if(StringSplit(line, ',', bar) != 7 || StringCompare(bar[0], previous) <= 0)
      { FileClose(file); Print("FAIL: malformed row or non-increasing timestamp"); return; }
      previous = bar[0]; count++;
      double o=StringToDouble(bar[1]), h=StringToDouble(bar[2]), low=StringToDouble(bar[3]), c=StringToDouble(bar[4]);
      int side=(int)StringToInteger(bar[6]);
      if(low > MathMin(o,c) || h < MathMax(o,c) || StringToDouble(bar[5]) < 0 || side < -1 || side > 1)
      { FileClose(file); Print("FAIL: invalid OHLC/volume/signal"); return; }
      if(side == 0) continue;
      double stop=o-side*2, target=o+side*4;
      bool stopped=side==1 ? low<=stop : h>=stop;
      bool targeted=side==1 ? h>=target : low<=target;
      double price=stopped ? stop : targeted ? target : c;
      string reason=stopped ? "STOP" : targeted ? "TARGET" : "TIME";
      result += IntegerToString(count)+","+(side==1 ? "LONG" : "SHORT")+","+bar[0]+","+bar[0]+","+Price(o)+","+Price(stop)+","+Price(target)+","+Price(price)+","+reason+",1\n";
      trades++;
   }
   FileClose(file);
   if(count==0) { Print("FAIL: empty input"); return; }
   int output=FileOpen(OutputCsv+".tmp", FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON, 0, CP_UTF8);
   if(output==INVALID_HANDLE) { Print("FAIL: output open ",GetLastError()); return; }
   uint written=FileWriteString(output,result);
   FileClose(output);
   if(written==0 || !FileMove(OutputCsv+".tmp",FILE_COMMON,OutputCsv,FILE_COMMON|FILE_REWRITE))
   { Print("FAIL: output write/replace ",GetLastError()); return; }
   Print("PASS: ",count," bars, ",trades," trades; ",OutputCsv);
}
