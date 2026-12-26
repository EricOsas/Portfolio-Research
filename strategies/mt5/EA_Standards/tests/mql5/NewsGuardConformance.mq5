// Deterministic fixture harness; never sends orders or calls a network service.
#property strict
long ngTestNow = D'2026.11.23 15:00:00';
int ngTestFailures = 0;
int ngTestChecks = 0;
bool ngTestTester = false;
datetime NGTestTime() { return (datetime)ngTestNow; }
long NGTestInfo(int property) { return ngTestTester ? 1 : 0; }
datetime ClkUtcToNy(datetime utc) { return utc - 5 * 3600; }
#define TimeGMT NGTestTime
#define MQLInfoInteger NGTestInfo
#include "../../NewsGuardCore.mqh"
#undef TimeGMT
#undef MQLInfoInteger

void NGCheck(bool result, string name)
{
   ngTestChecks++;
   if(!result) { ngTestFailures++; Print("NG_FAIL ", name); }
}
string NGFixture(string stamp, string impact = "High")
{
   return "[{\"title\":\"CPI\",\"country\":\"USD\",\"impact\":\"" + impact
          + "\",\"date\":\"" + stamp + "\"}]";
}
void NGPrime(int minutes)
{
   ngTestNow = D'2026.11.23 15:00:00';
   NewsGuardConfigure(1, minutes, "USD");
   g_ngReady = true;
   g_ngWeek = NewsGuardWeek(ClkUtcToNy((datetime)ngTestNow));
   g_ngFetchedUtc = (datetime)(ngTestNow - 3600);
   ArrayResize(g_ngEvents, 1);
   g_ngEvents[0].timeUTC = (datetime)ngTestNow;
}
void NGWindowChecks()
{
   int minutes[] = {5, 10, 14, 20};
   for(int k = 0; k < ArraySize(minutes); k++)
   {
      NGPrime(minutes[k]);
      int half = minutes[k] * 30;
      NGCheck(NewsGuardHalfWindow() == half, "total-window half " + IntegerToString(minutes[k]));
      ngTestNow -= half + 1;
      NGCheck(!NewsGuardEntryBlocked() && !NewsGuardPreRelease(), "before each window");
      ngTestNow++;
      NGCheck(NewsGuardEntryBlocked() && NewsGuardPreRelease(), "start each window inclusive");
      NGCheck(NewsGuardModifyPaused(true) && !NewsGuardModifyPaused(false), "modification toggle");
      ngTestNow += half;
      NGCheck(NewsGuardEntryBlocked() && !NewsGuardPreRelease(), "release is not pre-release");
      ngTestNow += half;
      NGCheck(NewsGuardEntryBlocked() && !NewsGuardPreRelease(), "end each window inclusive");
      ngTestNow++;
      NGCheck(!NewsGuardEntryBlocked(), "after each window");
   }
}
void NGFreshnessChecks()
{
   NGPrime(10);
   g_ngFetchedUtc = (datetime)(ngTestNow - NG_STALE_MAX);
   NGCheck(NewsGuardFeedOK(), "maximum snapshot age inclusive");
   g_ngFetchedUtc--;
   NGCheck(NewsGuardEntryBlocked() && !NewsGuardBlackout() && !NewsGuardPreRelease()
           && !NewsGuardModifyPaused(true), "expired snapshot blocks entries only");
   g_ngFetchedUtc = (datetime)(ngTestNow + 1);
   NGCheck(NewsGuardEntryBlocked() && !NewsGuardFeedOK(), "future snapshot rejected");
   g_ngFetchedUtc = (datetime)(ngTestNow - 60);
   g_ngWeek -= 604800;
   NGCheck(NewsGuardEntryBlocked(), "week rollover invalidates feed");
   ngTestTester = true;
   ulong attempt = g_ngAttemptMs;
   NewsGuardPoll();
   NGCheck(g_ngAttemptMs == attempt && !NewsGuardEntryBlocked(), "tester poll performs no fetch");
   ngTestTester = false;
   NewsGuardConfigure(0, 20, "USD");
   NewsGuardPoll();
   NGCheck(g_ngAttemptMs == 0 && !NewsGuardEntryBlocked(), "disabled poll performs no fetch");
}
void NGFilterChecks()
{
   for(int impact = 1; impact <= 3; impact++)
   {
      NewsGuardConfigure(impact, 10, "usd,jpy");
      NGCheck(NewsGuardImpactAllowed("CPI", "High"), "high in every enabled level");
      NGCheck(NewsGuardImpactAllowed("CPI", "Medium") == (impact >= 2), "medium threshold");
      NGCheck(NewsGuardImpactAllowed("CPI", "Low") == (impact == 3), "low threshold");
      NGCheck(!NewsGuardImpactAllowed("Holiday", "Holiday"), "holiday excluded at every level");
      NGCheck(NewsGuardCurrency("USD") && NewsGuardCurrency("jpy")
              && !NewsGuardCurrency("EUR") && !NewsGuardCurrency("US"), "exact currency tokens");
   }
   datetime utc = 0;
   NGCheck(NewsGuardIso("2024-02-29T15:00:00Z", utc), "valid leap date");
   NGCheck(!NewsGuardIso("2025-02-29T15:00:00Z", utc), "invalid leap date");
   NGCheck(!NewsGuardIso("2026-11-23T15:00:00+14:01", utc), "invalid timezone bound");
   NGCheck(NewsGuardIso("2026-11-23T20:30:00+05:30", utc)
           && utc == D'2026.11.23 15:00:00', "fractional timezone conversion");
   NGEvent items[];
   datetime week = NewsGuardWeek(ClkUtcToNy((datetime)D'2026.11.23 15:00:00'));
   NGCheck(!NewsGuardParse("<html>unavailable</html>", week, items), "non-calendar response rejected");
   NGCheck(!NewsGuardParse("[]", week, items), "empty unproven week rejected");
   NGCheck(!NewsGuardParse("[{\"country\":\"USD\"}]", week, items), "incomplete row rejected");
}
int OnInit()
{
   NewsGuardConfigure(1, 10, "USD");
   datetime utc = 0;
   NGCheck(!NewsGuardIso("2026-02-30T15:00:00Z", utc), "reject invalid civil date");
   NGCheck(!NewsGuardIso("2026-11-23T15:00:00+0x:00", utc), "reject non-digit timezone");
   NGCheck(NewsGuardIso("2026-11-23T10:00:00-05:00", utc)
           && utc == D'2026.11.23 15:00:00', "timezone conversion");
   NGEvent items[];
   datetime week = NewsGuardWeek(ClkUtcToNy((datetime)ngTestNow));
   NGCheck(NewsGuardParse(NGFixture("2026-11-23T15:00:00Z"), week, items)
           && ArraySize(items) == 1, "valid fixture");
   NGCheck(!NewsGuardParse(NGFixture("2026-11-16T15:00:00Z"), week, items), "reject wrong week");
   NewsGuardConfigure(3, 10, "USD");
   NGCheck(!NewsGuardImpactAllowed("Bank Holiday", "Holiday"), "holiday is not release");
   NGCheck(!NewsGuardImpactAllowed("unknown", "garbage"), "unknown impact excluded");
   NewsGuardConfigure(1, 10, "USD");
   g_ngReady = true; g_ngWeek = week; g_ngFetchedUtc = (datetime)(ngTestNow - 3600);
   g_ngSuccessMs = GetTickCount64();
   ArrayResize(g_ngEvents, 1); g_ngEvents[0].timeUTC = (datetime)ngTestNow;
   ngTestNow -= 301;
   NGCheck(!NewsGuardBlackout(), "before window");
   ngTestNow++;
   NGCheck(NewsGuardBlackout() && NewsGuardPreRelease(), "pre-window inclusive");
   ngTestNow += 300;
   NGCheck(NewsGuardBlackout() && !NewsGuardPreRelease(), "release boundary");
   ngTestNow += 300;
   NGCheck(NewsGuardBlackout(), "post-window inclusive");
   ngTestNow++;
   NGCheck(!NewsGuardBlackout(), "after window");
   g_ngReady = false;
   NGCheck(NewsGuardEntryBlocked() && !NewsGuardModifyPaused(true), "missing feed entry only");
   ngTestTester = true;
   NGCheck(!NewsGuardEntryBlocked() && !NewsGuardBlackout()
           && !NewsGuardModifyPaused(true) && !NewsGuardPreRelease(), "tester inert");
   ngTestTester = false;
   NewsGuardConfigure(0, 10, "USD");
   NGCheck(!NewsGuardEntryBlocked(), "disabled inert");
   g_ngReady = true; ArrayResize(g_ngEvents, 1);
   NewsGuardConfigure(1, 10, "JPY");
   NGCheck(!g_ngReady && ArraySize(g_ngEvents) == 0, "configuration resets calendar");
   NGWindowChecks();
   NGFreshnessChecks();
   NGFilterChecks();
   PrintFormat("NEWS_CONFORMANCE FAILURES: %d CHECKS: %d", ngTestFailures, ngTestChecks);
   return INIT_SUCCEEDED;
}
void OnTick() {}
