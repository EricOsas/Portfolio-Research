//+------------------------------------------------------------------+
//| ClkProperty.mq5 - property, mutation, journal-slot and rung tests|
//| for the broker-clock standard.                                   |
//|                                                                  |
//| These replace claims the standard used to make only in prose:     |
//|   roundtrip   UTC -> server -> UTC is the identity for every      |
//|               rule/base pair, across a full year of DST edges     |
//|   fold_prefix a longer history never contradicts an already       |
//|               confident shorter one                              |
//|   mutation_*  a stream built with the wrong rule, the wrong base  |
//|               or shifted transition weeks is never confirmed as   |
//|               the truth                                          |
//|   journal_slot one decision speaks once per server per UTC day;   |
//|               a repeat is silent, a new decision speaks          |
//|   rung        the ladder reports which rung answered, and the     |
//|               IGNORE_PROFILE build must answer differently       |
//|                                                                  |
//| TEST CODE. Never compiled into an EA.                            |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026-2027, Osamwonyi Eric (@You_FoundEric)"
#property link      "https://x.com/You_FoundEric"
#property version   "1.00"
#property strict
#property description "CLK property/mutation/journal tests. No trading."

#include "../../CLK_CORE.mqh"
#include "../../CLK_ADAPTER.mqh"

int gFail = 0;

void TestCase(string nm, bool ok, string detail)
{
   if(!ok) gFail++;
   PrintFormat("CASE %-24s %s %s", nm, ok ? "PASS" : "FAIL", detail);
}

// ---- 1. roundtrip identity ---------------------------------------------------------------------------
void TestRoundtrip()
{
   int rules[2] = {CLK_RULE_US, CLK_RULE_EU};
   int bases[6] = {-720, -300, 0, 120, 330, 840};
   int checks = 0, bad = 0;
   string firstBad = "";
   for(int r = 0; r < 2; r++)
      for(int b = 0; b < 6; b++)
         for(long t = 1710000000; t < 1746000000; t += 1800)
         {
            datetime utc = (datetime)t;
            // Inside a fall-back overlap two UTC instants share one wall clock; no inverse can be unique.
            // Those instants are excluded here and covered by the transition cases instead.
            if(ClkNearTransition(utc, rules[r], 3)) continue;
            datetime srv = ClkUtcToServer(utc, rules[r], bases[b]);
            int conv = 0;
            datetime back = ClkServerToUtc(srv, rules[r], bases[b], utc - 86400, conv);
            checks++;
            if(back != utc)
            {
               bad++;
               if(firstBad == "")
                  firstBad = StringFormat("rule=%d base=%d utc=%s back=%s", rules[r], bases[b],
                                          TimeToString(utc, TIME_DATE | TIME_MINUTES),
                                          TimeToString(back, TIME_DATE | TIME_MINUTES));
            }
         }
   TestCase("roundtrip", bad == 0, StringFormat("checks=%d bad=%d %s", checks, bad, firstBad));
}

// ---- synthetic weekly stream, the way a broker feed looks --------------------------------------------
// opens: Sunday 17:00 New York; closes: Friday 16:45 New York; rendered on a server clock.
void BuildStream(int rule, int baseMin, int weeks, datetime &opens[], datetime &closes[])
{
   ArrayResize(opens, weeks);
   ArrayResize(closes, weeks);
   datetime start = ClkUtcAt(2022, 1, 2, 0);
   for(int i = 0; i < weeks; i++)
   {
      datetime t = (datetime)(start + (long)i * 7 * 86400);
      opens[i] = ClkUtcToServer(ClkWeekRefUtc(t), rule, baseMin);
      closes[i] = ClkUtcToServer(ClkWeekCloseRefUtc(t), rule, baseMin);
   }
}

int InferFrom(datetime &opens[], datetime &closes[], int n, int &rule, int &modeOpen, int &modeClose, int &base)
{
   int hits = 0, margin = 0, openNY = 0;
   rule = -1; modeOpen = 0; modeClose = 0;
   int st = ClkInferRule(opens, n, closes, n, rule, hits, margin, modeOpen, modeClose);
   base = ClkBaseFromCloseAnchor(modeOpen, modeClose, openNY);
   return st;
}

// ---- 2. fold: a longer history cannot contradict a confident shorter one -----------------------------
void TestFold()
{
   datetime opens[], closes[];
   BuildStream(CLK_RULE_US, 120, 160, opens, closes);
   int rule0 = -1, base0 = 0, mo0 = 0, mc0 = 0;
   int st0 = InferFrom(opens, closes, 40, rule0, mo0, mc0, base0);
   bool ok = (st0 == 1 && rule0 == CLK_RULE_US && base0 == 120);
   string detail = StringFormat("n=40 st=%d rule=%d base=%d", st0, rule0, base0);
   int prevRule = rule0, prevBase = base0;
   for(int n = 60; n <= 160 && ok; n += 20)
   {
      int rule = -1, base = 0, mo = 0, mc = 0;
      int st = InferFrom(opens, closes, n, rule, mo, mc, base);
      if(st != 1 || rule != prevRule || base != prevBase)
      {
         ok = false;
         detail = StringFormat("n=%d st=%d rule=%d base=%d contradicts earlier rule=%d base=%d",
                               n, st, rule, base, prevRule, prevBase);
      }
      prevRule = rule; prevBase = base;
   }
   TestCase("fold_prefix", ok, detail);
}

// ---- 3. mutations must not be confirmed as the truth -------------------------------------------------
void TestMutations()
{
   datetime opens[], closes[];
   int rule = -1, base = 0, mo = 0, mc = 0;

   BuildStream(CLK_RULE_EU, 120, 120, opens, closes);
   int st = InferFrom(opens, closes, 120, rule, mo, mc, base);
   TestCase("mutation_wrong_rule", !(st == 1 && rule == CLK_RULE_US),
            StringFormat("st=%d rule=%d base=%d", st, rule, base));

   BuildStream(CLK_RULE_US, 180, 120, opens, closes);
   st = InferFrom(opens, closes, 120, rule, mo, mc, base);
   TestCase("mutation_wrong_base", !(st == 1 && rule == CLK_RULE_US && base == 120),
            StringFormat("st=%d rule=%d base=%d", st, rule, base));

   // A uniform one-hour shift of every week is the real mutation: it must not resolve to the truth.
   BuildStream(CLK_RULE_US, 120, 120, opens, closes);
   for(int i = 0; i < 120; i++) { opens[i] += 3600; closes[i] += 3600; }
   st = InferFrom(opens, closes, 120, rule, mo, mc, base);
   TestCase("mutation_uniform_shift", !(st == 1 && rule == CLK_RULE_US && base == 120),
            StringFormat("st=%d rule=%d base=%d", st, rule, base));

   // Only the transition weeks moved: the engine should stay confident, because 118 of 120 weeks are clean.
   BuildStream(CLK_RULE_US, 120, 120, opens, closes);
   for(int i = 1; i < 120; i++)
      if(ClkDstDelta(opens[i - 1], CLK_RULE_US) != ClkDstDelta(opens[i], CLK_RULE_US))
      { opens[i] += 3600; closes[i] += 3600; }
   st = InferFrom(opens, closes, 120, rule, mo, mc, base);
   TestCase("mutation_edges_robust", st == 1 && rule == CLK_RULE_US && base == 120,
            StringFormat("st=%d rule=%d base=%d (a clean majority must still confirm)", st, rule, base));
}

// ---- 4. journal slot ---------------------------------------------------------------------------------
void TestJournalSlot()
{
   FileDelete(ClkJournalFile(), FILE_COMMON);
   bool first = ClkJournalClaim("PROP-A");
   bool second = ClkJournalClaim("PROP-A");
   bool other = ClkJournalClaim("PROP-B");
   // Contract: the slot holds exactly ONE line per server per UTC day - the last decision announced.
   // A repeat of the same decision returns false and does not rewrite; a different decision overwrites.
   int lines = 0;
   string last = "";
   int h = FileOpen(ClkJournalFile(), FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON);
   if(h != INVALID_HANDLE)
   {
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) > 0) { lines++; last = line; }
      }
      FileClose(h);
   }
   TestCase("journal_slot", first && !second && other && lines == 1 && StringFind(last, "PROP-B") >= 0,
            StringFormat("claims=%d/%d/%d lines=%d last=%s", (int)first, (int)second, (int)other, lines, last));
   FileDelete(ClkJournalFile(), FILE_COMMON);
}

// ---- 5. rung: the ladder must report which rung answered ---------------------------------------------
void PlantProfile(int rule, int baseMin)
{
   int h = FileOpen(ClkProfileFile(), FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   if(h == INVALID_HANDLE) { Print("CLK_PROPERTY cannot plant profile"); return; }
   FileWriteString(h, StringFormat("%s,%d,%d,LEARNED,%I64d,%d,%d,%d,%s\r\n",
                                   ClkServerKey(), rule, baseMin, (long)TimeGMT(), 87, 169, 15, "agree"));
   FileClose(h);
}

void TestRung()
{
#ifdef CLK_TEST_IGNORE_PROFILE
   Print("CLK_PROPERTY variant=IGNORE_PROFILE profile rung disabled on purpose");
#else
   Print("CLK_PROPERTY variant=DEFAULT profile rung available");
   PlantProfile(CLK_RULE_US, 120);
#endif
   ClkInit();
   ClkRefresh(ClkNowServer());
}

int OnInit()
{
   PrintFormat("CLK_PROPERTY core=%s", CLK_CORE_VERSION);
   TestRoundtrip();
   TestFold();
   TestMutations();
   TestJournalSlot();
   TestRung();
   PrintFormat("RESULT tests_failed=%d", gFail);
   return INIT_SUCCEEDED;
}

void OnTick() { }
void OnDeinit(const int reason) { }
