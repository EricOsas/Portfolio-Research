# QUOTE FRESHNESS STANDARD — no execution attempt off a stale quote

**Rule of one sentence: an EA never sends a close, protection, modify or cancel request unless a live
quote proves the market is open for that symbol, and a refused request is not retried until a newer
tick arrives.**

## 0. Why this exists

On 2026-12-25 (Christmas closure) GotobiFix on 26899008 was still trying to close two legs from a 5 s
timer. Every attempt got `TRADE_RETCODE_MARKET_CLOSED (10018)` and the loop re-fired on the next timer
pass, forever: 100 000+ `GF_CLOSE_RETRY` lines, the journal and the broker API spammed for hours. No
money was lost and no duplicate order was sent, but log truth, CPU and broker rate limits were.

The timer does not know the market is shut. Only the tick does: while a symbol is closed, `SymbolInfoTick`
returns the same frozen tick with an old `time`. The gate is therefore a timestamp check, not a calendar
one: trading holidays move, and a broker's own definition of "closed" is the one that matters.

## 1. The gate

A quote is fresh when **all** hold:

| check | why |
|---|---|
| `SymbolInfoTick(_Symbol, q)` succeeds | the terminal has a tick for the symbol |
| `q.bid > 0` and `q.ask >= q.bid` | the tick is a real two-sided quote |
| `q.time > 0` | the tick carries a server timestamp |
| `TimeTradeServer() >= q.time` and `TimeTradeServer() - q.time <= 15` | tick is not future-dated and is at most 15 s stale |

`MQL_TESTER` is exempt: the Strategy Tester has no live quote and the existing tester paths are
unchanged by this rule.

Canonical helper (verbatim shape, prefix per EA):

```mqh
bool <Px>QuoteFresh(MqlTick &q)
{
   if(!SymbolInfoTick(_Symbol,q) || q.bid<=0 || q.ask<q.bid || q.time<=0) return false;
   if(MQLInfoInteger(MQL_TESTER)) return true;
   datetime now=TimeTradeServer();
   return now>=q.time && now-q.time<=15;
}
```

15 s is the ceiling, not the target: the broker feed pushes at least one tick every few seconds on any
open market, so a 15 s gap already means "closed, frozen feed, or feed fault". All of those mean "do not
send".

## 2. Retry rule — a refusal is not a licence to re-arm

A definitive broker rejection (`MARKET_CLOSED`, `INVALID_STOPS`, `REQUOTE`, `PRICE_CHANGED`, ...) must
record the tick that produced it and then refuse to try again on that same tick:

```mqh
long <px>CloseRejectTickMsc = 0;              // tick of the last definitive rejection

// before sending
MqlTick q;
if(!<Px>QuoteFresh(q)) return;                 // market shut: no attempt at all
if(q.time_msc <= <px>CloseRejectTickMsc) return;   // wait for a newer tick before retrying

// after OrderSend
bool done     = rc==TRADE_RETCODE_DONE || rc==TRADE_RETCODE_DONE_PARTIAL;
bool ambiguous = rc==0 || rc==TRADE_RETCODE_TIMEOUT || rc==TRADE_RETCODE_CONNECTION ||
                 rc==TRADE_RETCODE_PLACED || rc==TRADE_RETCODE_ERROR;
if(!done && !ambiguous) <px>CloseRejectTickMsc = q.time_msc;  // definitive: retry only on newer tick
```

An **ambiguous** outcome (no retcode, timeout, connection loss, placed) keeps the durable-intent path:
the intent was flushed before `OrderSend`, and the next pass proves the prior attempt settled before
any duplicate is sent. Never treat ambiguous as "safe to resend".

The rejected tick is per-instance state in memory. It does not need to survive a restart: after a
restart the durable intent record already gates the retry, and a restart during a closure simply
re-reads the still-frozen tick and stops at the freshness gate.

## 3. Where the gate must sit

Every path that can send or modify an order, and specifically:

- `OnTimer()` and any other timer entry (the 5 s engine timer is the flood source: the timer keeps
  firing while ticks do not arrive).
- bounded retry loops (news flatten, protection retry, recovery step, pending-order restore).
- protection/stop-fix paths that run because a position exists, not because a tick arrived.

The gate sits **inside** the function that sends, not at the caller: a caller added later then cannot
bypass it. Panel/visual work in `OnTimer()` stays ungated — a panel must keep drawing when the market
is shut.

Two shapes are accepted:

1. gate the sender (preferred): `CloseOwned`, `GfClose`, `StrategyCloseDrive`, `TcOrderQuoteFresh`
   + its callers, `X9Cancel*`, `RBE*` — any function that calls `OrderSend`, `PositionClose`,
   `PositionModify` or `trade.OrderDelete` for a management reason;
2. gate the timer branch, when the branch's only work is management and it can return as a whole
   (RBE `OnTimer`, TokyoCoil `TC_PROTECTION_RETRY`).

Entries are never gated by this rule: they already require a fresh quote (an entry on a stale quote is
a separate, older rule in each EA's `PlaceEntry`).

## 4. Anti-patterns seen in the 2026-12-25 flood

| anti-pattern | why it floods |
|---|---|
| close retry driven by `OnTimer` with no quote check | timer fires every 5 s; the frozen tick never changes; `MARKET_CLOSED` every pass |
| counting retries by time (`attempts < 3` per timer tick, reset each pass) | bound is per pass, not per event; the loop is still unbounded in wall time |
| `if(retcode != TRADE_RETCODE_DONE) retry on next tick` with no `time_msc` record | the same frozen tick is "the next tick" |
| calendar-based market-open test | holidays move; the broker's closed windows are not this EA's calendar |
| gate on `TimeCurrent()` only | `TimeCurrent()` is the last tick time; it proves nothing new during a closure |
| deleting the durable intent on a definitive reject and re-creating it on the next timer pass | two intents, two attempts, no proof |

## 5. Status (pass 55, 2026-12-26)

| EA | gate added | compiled |
|---|---|---|
| GotobiFix | `GfClose` (fresh + newer-tick), `GfEnsureProtection`, `GfRecoveryStep` | 0/0 |
| X9 | `StrategyCloseDrive`, `X9RestoreCancelledPendingOrders` | 0/0 |
| TokyoCoil | `TcOrderQuoteFresh`, `CloseSleeve`, `TC_PROTECTION_RETRY` | 0/0 |
| RBE (2. OvernightBiasRangeBreakout) | `OnTimer` stale-quote branch | 0/0 |
| TuesdayTurnaround | `StrategyCloseDrive` | 0/0 |
| 1. VaultBreak | `VbQuoteFresh` + `VbCloseRejectTickMsc` in `CloseOwned` | 0/0 (compiled only, no closed-market log evidence yet) |
| 2. OvernightBiasRangeBreakout | `OBRQuoteFresh` + `OBRCloseRejectTickMsc` in `CloseOwned` | 0/0 (compiled only, no closed-market log evidence yet) |
| 3. OpenDrive | `ODQuoteFresh` + `ODCloseRejectTickMsc` in `NativeClosePosition`; `ODQuoteFresh` in `NativeModifySL` | 0/0 (compiled only, no closed-market log evidence yet) |
| 4. NQPrecisionBot | `NQPQuoteFresh` + `NQPCloseRejectTickMsc` in `CloseOwned` | 0/0 (compiled only, no closed-market log evidence yet) |
| 5. OpeningShockContinuation | `OSQuoteFresh` + `OSCloseRejectTickMsc` in `CloseOwned` | 0/0 (compiled only, no closed-market log evidence yet) |
| 6. SigmaBreakout | `SigmaQuoteFresh` + `SigmaCloseRejectTickMsc` in `CloseOwned` | 0/0 (compiled only, no closed-market log evidence yet) |
| 7. FlashTriggerORB | `FlashQuoteFresh` + `FlashCloseRejectTickMsc` in `CloseOwned` | 0/0 (compiled only, no closed-market log evidence yet) |
| 8. NoiseBandMomentum | `NBMQuoteFresh` + `NBMCloseRejectTickMsc` in `NBMNewsDrive`; tick-only `NBMManage` closes already require a fresh tick | 0/0 (compiled only, no closed-market log evidence yet) |
| 9. FVG Duo | `FvgQuoteFresh` + `FvgCloseRejectTickMsc` in `FvgSendClose`; `FvgQuoteFresh` in `ExecuteModify` | 0/0 (compiled only, no closed-market log evidence yet) |
| 10. VWAPPullback | `VWPQuoteFresh` + `VWPCloseRejectTickMsc` in `CloseOwned` | 0/0 (compiled only, no closed-market log evidence yet) |

Pass-55 builds are committed in `portfolio-research` but **not yet deployed to the VPS** (deploy/restart waits for
owner approval); the live VPS binaries therefore still predate the Index Book gate.

## 6. Verification is never "it compiled"

The fix for a flood is proven only by a live or tester log over a **closed** window showing zero
execution retry lines where the old build logged one per tick. A handoff entry that claims the gate
without that line evidence must say `compiled only, no closed-market log evidence yet`.
