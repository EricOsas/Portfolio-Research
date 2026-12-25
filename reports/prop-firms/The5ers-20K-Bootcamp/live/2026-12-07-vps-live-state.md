# VPS live state — 2026-12-07

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


First audit read from the **VPS itself** (`77.90.8.38`, HostBrr, Windows Server
10.0.17763) rather than from a statement export. SSH was enabled on 2026-12-06;
the terminal data directory is `%APPDATA%\MetaQuotes\Terminal\10CE948A…` (Five
Percent Online, login 26899008), and `MQL5\Logs` + `Logs` for 2026.11.29–12.07
were pulled and read in full.

This closes both open parity gaps from
[week 1](2026-12-06-week1-live-vs-backtest.md). It also corrects three readings
in the first draft of this file, which are marked **[corrected]** below and are
worth reading before the conclusions: the live book is deployed from `.set`
files, the Tokyo bracket on 12.02 was deleted by the EA itself, and a second
terminal does not kick the first off the account.

## 1. [corrected] Several terminals hold the login at once — they do not take turns

Every authorization line records the address of the previous successful login.
Week 1:

| date | login seen from | who |
|---|---|---|
| 2026.11.29 | `105.112.105.58` | owner's line (Airtel, Benin City) |
| 2026.11.30, 12.06 | `77.90.8.38` | this VPS (HostBrr, Frankfurt) |
| 2026.12.01, 12.06 | `77.42.7.234` | Hetzner Helsinki (AS24940) |
| 2026.12.02, 12.04, 12.06 | `157.180.99.120` | Hetzner Helsinki (AS24940) |

Two of those are not HostBrr, and HostBrr's egress is confirmed
`77.90.8.38`, so they are other machines.

**MT5 does not evict an older session.** The VPS journal stays clean through
12.01/12.02/12.03 — no `connection to FivePercentOnline-Real lost` on any of
those days — while the same account is authorized elsewhere at 06:14 and 06:45.
Both sessions were live at once. That is why the same account can carry orders
from two places in one minute, and it is a worse failure mode than an eviction:
an unattended copy can keep trading while this one is being maintained.

What is *not* explained by a second terminal is recorded in §4 — the 0.13 lot
Tokyo leg on 12.03 came from this terminal's own journal, so it was not a
foreign order. The foreign sessions are still real (the IP evidence is direct),
but they are not the explanation for that leg.

The owner's local machine is a **different account** (`26899211`, research
book), so it is not one of these.

## 2. [corrected] The book is deployed from `.set` files

`MQL5\Experts\Set-Files\` on the VPS holds 79 `.set` files, including
`The5ers-20K-Bootcamp\{Phase-1,Phase-2,Phase-3,Funded}\` and
`Moneta-2Step-10K\`, all written 2026-12-06 20:43. The first draft of this file
claimed none existed; that came from a profile-wide `*.set` scan that returned
nothing and should not have been trusted.

The attached values match the Phase-1 pack: Gotobi 0.07/0.07, X9 0.01,
Flash 0.11, Overnight 0.12 (`RiskMoney=7.34`), Open Drive 0.19, Tokyo
`RiskMoney=6.67`, `MagicC1=760105`. So the sets are loaded and working.

Two inputs need a note, for different reasons:

1. **Magic numbers — a generator bug, now fixed.**
   `analysis/build_set_files.py` never emitted `Magic` for GotobiFix or
   `MagicNumber` for Open Drive, and a `.set` only overrides the inputs it
   names — everything else keeps the value already in the attach dialog. Both
   GotobiFix charts therefore kept a stale `26111701` and Open Drive kept
   `93093001`. Fixed in the generator (`Magic` + per-symbol `JournalFile` for
   GotobiFix, `MagicNumber` for Open Drive) plus an undeclared-input guard, so a
   payload key the EA does not declare now raises instead of being written
   silently. Phase-1 now emits `760102` / `760103` / `760106`.
2. **The news guard is on — owner's decision, and Tokyo's flatten is core logic.**
   `News_Impact=1` on every chart; `news_impact=1 window=10` in
   `TC_INIT_CHECK`, so the guard is live rather than nominal. The calendar feed
   is working: `NEWS_READY ForexFactory calendar: 8 USD release(s) this week`
   on every chart, and entries were evaluated normally today
   (`TC_ENTRY_SKIP coil filter relative=1.550321` — a strategy skip, not a
   `news blackout` one). Worth stating because the opposite would be silent and
   expensive: `NewsGuardEntryBlocked()` returns **true** when the feed is
   unavailable (`ExecutionRuntime.mqh:1111`), so a dead calendar would block
   every entry on every guarded chart without printing a trade.

   `News_Flatten_Before=true` on Tokyo is **by design, not a fault** — the
   strategy closes five minutes ahead of a red-folder release.
   `NewsGuardPreRelease()` flattens from `event − half`, where
   `half = News_Window × 30 s` (`ExecutionRuntime.mqh:1077-1106`), so
   `NEWS_WINDOW_10` is exactly a 5-minute lead. Nothing to change here.

   One consequence to keep on the record rather than act on: `NewsGuardIsTester()`
   is true inside the strategy tester, so the guard is **inert in every
   backtest**. The sizing exports and the `0.15 → 97.0 % / 3.0 % / 109 d`
   frontier row therefore describe the unguarded model, and no re-fit against
   news history is planned. The frontier row stays labelled as the pre-guard
   model; it is not evidence about live behaviour with the guard on.

## 3. What is armed (seven charts)

| chart | EA | symbol | lots | magic | vs shipped set |
|---|---|---|---:|---|---|
| 01 | GotobiFix | EURJPY | 0.07 | `26111701` | magic stale (set now emits `760102`) |
| 02 | Gold X9 (Low) | XAUUSD | 0.01 | `760101` | matches |
| 03 | Open Drive | NAS100 | 0.19 | `93093001` | magic stale (set now emits `760106`) |
| 04 | GotobiFix | USDJPY | 0.07 | `26111701` | magic stale (set now emits `760103`) |
| 05 | Overnight Bias ORB | NAS100 | 0.12 | — | matches (EA has no magic input) |
| 06 | Tokyo Coil | USDJPY | `RiskMoney 6.67` | `760105` | matches; news on + 5-min pre-release flatten are by design |
| 07 | Flash ORB | NAS100 | 0.11 | — | matches; news on by design |

## 4. Gap 1 closed — Tokyo, but the 12.02 diagnosis is [corrected]

**11.30** the sleeve was down when it mattered:

```
17:17:45.657  TokyoCoil (USDJPY,M5)  TC_INIT_FAIL invalid input: EnableC3=0 RiskMoney=13.34
                                     RiskPct=0.000 BrakeN=20 BrakeFloorR=-4.00
17:24:58.650  TokyoCoil (USDJPY,M5)  TC_STARTUP_REPLAY session=2026.11.29 state=2 broker_resume=0
```

That is input validation, not a signal decision: the then-live build required
`0 < RiskPct <= 100` even when `RiskMoney > 0`. The current source validates
`RiskPct` only when `RiskMoney == 0`
(`strategies/mt5/3. TokyoCoil/StrategyEngine.mqh`), so the shipped set
initialises.

**12.02 — the first draft said "born expired". That is wrong.** The VPS journal
shows the EA placing both legs and then deleting them itself:

```
05:00:00.121  buy stop  0.1 USDJPY at 160.851  -> order #640094118 done
05:00:00.146  sell stop 0.1 USDJPY at 160.651  -> order #640094158 done
05:00:00.168  cancel order #640094158 ...      -> done 05:00:00.213
05:00:00.213  cancel order #640094118 ...      -> done 05:00:00.481
```

The EA log has the two `TC_ENTRY_REQUEST ... retcode=10009 done` lines and
nothing else; the statement's second timestamp is the order *expiration*, not a
cancellation, and reading it as one produced the wrong conclusion. What actually
happened: the bracket was placed, then deleted inside 0.35 s and never
re-placed. The current `TcReconcilePending` has the guard this needs — it
refuses to delete when `NewsGuardEntryBlocked()` or a modify pause is active,
and a zero-lot re-place leaves the cancel protective
(`StrategyEngine.mqh:4914-4919`). Which branch the then-live build took cannot
be pinned without that build's `.set` and source, so this stays *mechanism
known, trigger unproven*.

**12.03 is the same code path, and it was not a foreign terminal.** This
terminal cancelled its own sell stop and re-placed it one lot-step larger:

```
05:00:00.602  order #640850472 sell stop 0.12 USDJPY at 160.749 done
05:00:00.822  cancel order #640850472 ...            done 05:00:00.850
05:00:00.850  sell stop 0.13 USDJPY at 160.749       -> order #640850541 done
```

That is volume replacement after the lot was re-derived (0.10 on 12.02, 0.12 on
12.01/12.03, 0.13 on the second arm — consistent with `RiskMoney` divided by an
ATR-scaled stop). It only looks like two traders because the re-place has no
`Print`. **Worth fixing:** a silent cancel-and-replace doubles the order churn
and makes any post-mortem misread it, which is exactly what happened here.

**12.04** shows a clean decline: `TC_ENTRY_SKIP coil filter relative=1.627409`.

## 5. Gap 2 closed — Open Drive 11.30 was not a rejected stop

The Experts log for the whole day contains exactly one trade print:

```
15:35:00.155  OpenDrive: LONG executed @ 26985.82 | Lots: 0.32 | SL: 26809.90 (17591.3 pts)
              | Conviction: 1.47 ATR | Risk: 0.00%
16:55:00.224  OpenDrive: Chandelier trail ACTIVATED (Gain: +0.54 ATR).
```

- `SL 26809.90` = 175.9 index points = `StopATR 4.0` × ATR, the shipped default.
- Activation at +0.54 ATR on a closed bar is `ActivateATR 0.25` behaving
  correctly (the confirming bar closed further than the threshold).
- **No failed modification anywhere.** Both the Experts log and the terminal
  journal for 11.30 contain zero `modify`, `invalid stops` or `10016` lines.
- The position left at `27070.98` = `extreme − 3 × ATR`: the ratcheted trail was
  hit, +84 points from entry. It was not a profit close.

So the live leg did exactly what the code says. The tester and the Exness
account got the same signal into a reversal the 5ers feed did not have: a
tick-path difference between brokers, not a logic divergence. Settling it needs
a replay on FivePercentOnline data.

## 6. Repo vs VPS vs this machine

`strategies/mt5` hash-compared against `MQL5\Experts` on the VPS (83
`.mq5`/`.mqh`/`.ex5`):

| | |
|---|---|
| identical | 81 of 82 shared files |
| only on VPS | `myfxbook.ex5` (third-party, harmless) |
| differs | `1. X9\Gold_X9_v6_3.{mq5,ex5}` — VPS has the 20:36 build, repo the 22:19 rebuild |

The local tree drifted today (08:19–10:20, 30 files) but those edits are
non-signal logic and do not affect these investigations.

**No replay is planned, and none is needed for this report.** The one question
the logs could not settle — which branch deleted the 12.02 bracket — concerns the
build that was live that night, and neither its source nor its `.set` is on disk
anywhere. A replay of the *current* build would only demonstrate what
`StrategyEngine.mqh` already says. Wrong artefact, different question, so the
trigger stays recorded as unproven rather than re-tested. For completeness, the
cheap version is also blocked: there is no NAS100 tick directory on this machine
at all, so an Open Drive tick-path replay has nothing to run on.

## 7. What to do next, in order

1. **Contain the foreign sessions.** A master-password change is the clean fix, but
   on a prop account it is often not self-service, so work down this ladder and
   stop at the first rung that works:
   1. 5ers client area → account `26899008` → change MT5 **master** password, then
      re-login on the VPS only. Positions and balance are unaffected.
   2. If that option is absent, ask 5ers support to reset the master password or
      force-disconnect all sessions. They can do both; it is a support request,
      not a platform feature.
   3. Check mql5.com → **VPS** for an active hosting subscription and cancel it.
      A migrated terminal re-runs the charts unattended from MetaQuotes' servers
      and would look exactly like one of these foreign logins.
   4. If none of the above is available, treat the account as shared and rely on
      detection instead of prevention (§9): the pack's magics and comments make
      any foreign order attributable.

2. **Re-attach the three corrected sets** (`02`, `03`, `06`) once the magic fix
   is deployed, so the book stops relying on stale dialog values. Do it while
   those sleeves are flat — an EA will not adopt a position carrying a different
   magic.

3. Keep `SyncExperts` and the deploy zip as the only route code takes to the
   box, so "what is running" has one answer.

## 9. Detection when the sessions cannot be closed

MT5 has no "sessions" panel, but each re-authorization prints the last foreign
login, so a daily poll is enough to know whether something else is still alive:

```powershell
python vps_read.py ps "Select-String -Path '$env:APPDATA\MetaQuotes\Terminal\10CE948A1DFC9A8C27E56E827008EBD4\Logs\*.log' -Pattern 'performed from' | Select-Object -Last 3 | ForEach-Object { `$_.Line }"
```

A Hetzner address appearing in the last 24 h means another terminal is trading.
Second signal, stronger because it is per-trade: any order on the account whose
`magic` is not in the pack (`760101`-`760106`) or whose comment is not
`The5ers-Phase-<n>-<i>` was not placed by this book. That is an exact test, and
it is the reason the magic fix in §2.1 matters beyond tidiness — before it, three
of the seven charts were indistinguishable from a foreign copy.

## 10. [late 12-07, corrected 12-08] A wrong premise, a purge, and the guard it forced

This section originally concluded that twelve XAUUSD pending orders with magics
`760102`-`760106` were leftovers nobody owned, and reported their deletion as a
cleanup. **That conclusion was wrong.** They were Gold X9's own ladder.

`Gold_X9_v6_3.mq5:159` declares `InpMagic = 760101`, and every slot magic is
derived, not configured: `ActiveMagic = InpMagic + preset.magicOffset`
(`StrategyEngine.mqh:611,653`), with `IsStrategyMagic` accepting
`InpMagic .. InpMagic + 20` (`ExecutionRuntime.mqh:1501`). The shipped set only
names `InpMagic=760101`, so slots 1-5 are `760102`-`760106` **on XAUUSD**. The
numbers only *looked* foreign because GotobiFix EURJPY, GotobiFix USDJPY and
Open Drive happen to hold the same values on their own instruments. Magic is
scoped by symbol, and the audit tool compared it globally.

What that cost, in order:

| server time (12-07/08) | event |
|---|---|
| 00:12 | 12 orders deleted, all `retcode 10009` - X9's gold ladder gone |
| 00:12 - 01:39 | X9 had no resting bracket; it only re-arms on init/bar cycle |
| 01:39 | terminal restarted, X9 `OnInit` re-placed the ladder (8 orders, 760102-760106) |
| 01:54 | restarted again after a `BookAudit` redeploy; ladder intact, 8 orders |

No position was affected (0 positions throughout, gold never reached a level),
but the sleeve was genuinely unarmed for ~87 minutes and the owner caught it as
"X9 won't trade". The restart fixed it because `OnInit` re-places.

Fixes made, so this cannot repeat:

- `daily_check.py` owns magics **per symbol**: `760101`-`760121` on `XAUUSD` is
  X9's; a gold order outside that range is the only gold order worth warning
  about.
- `purge_stale.py` refuses anything inside that range, so the delete channel can
  no longer be pointed at X9's ladder.
- `BookAudit.mq5` v1.11 accepts a magic *range* (`PurgeKeepMagics=760101-760121`)
  and checks it before deleting, so the EA-side guard matches the Python-side one.

Broker evidence, for the record: the deletes were refused four times with
`10018 Market closed` at 23:41, 23:51, 00:02 (gold refuses order deletion outside
its session even for resting orders) and succeeded at 00:12. That refusal is why
the mistake was reversible by observation rather than by luck.

Verified state after the 01:54 restart: `daily_check.py` exit **0** — equity
4966.81, 0 positions, 8 pending (all X9 slots), audit age 0 min, seven sleeves
attached. Parity for the last 24 h still reports the earlier
`failed cancel [Market closed]` rejections, collapsed to one line with a count;
they are real events and age out.

The tooling that produced this is local only — `Documents\Portfolio\vps_automation`
is deliberately not in this repo. Nothing in it can place or modify an order; the
delete channel is the single exception and it is now guarded by the range check
above.

## 12. Follow-up, 2026-12-08: TokyoCoil missed 12.07 on `10015`

Both 5ers accounts sat out the USDJPY breakout because the buy leg was refused
`[Invalid price]` (trigger `160.480` sat inside the broker's 10-point
`STOPS_LEVEL`), the side was marked dead, and the session was then consumed while
the resting sell leg was deleted with it. Fixed by requoting an illegal stop to
the nearest legal price, bounding `10015` retries, and per-side send gating.
Evidence, diff summary and verification: see
[2026-12-08-tokyocoil-10015-requote.md](2026-12-08-tokyocoil-10015-requote.md).
