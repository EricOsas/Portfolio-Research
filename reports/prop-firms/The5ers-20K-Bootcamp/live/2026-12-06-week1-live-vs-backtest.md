# Week 1 live vs backtest — The5ers Bootcamp Step 1 (B-5K, 26899008)

Date: 2026-12-06. Evidence: `Week1.xlsx` trade history (account 26899008,
2026.11.30–12.04), MT5 6380 Strategy Tester on this machine with the same
Phase-1 `.set` files the live host loaded, and the VPS log bundle supplied at
`Documents/Portfolio/Trades/MT5/Five Percent/acc 1/Logs`.

Judged **per trade** (entry time and direction), not on aggregates.

## Method

| item | value |
|---|---|
| Terminal | MT5 build 6380, this machine, `FivePercentOnline-Real` history |
| Model | `Model=0` (every tick) |
| Expert parameters | `ExpertParameters=<name>.set` from `MQL5\Profiles\Tester\` |
| Period | 2026.11.30 00:00 – 2026.12.04 23:59 |
| Deposit / leverage | 5000 USD / 1:100 |
| Symbols / timeframes | NAS100 M1, XAUUSD M1, EURJPY M15, USDJPY M15, USDJPY M5 |

Reports: `T5_X9_wk.htm`, `T5_GE_wk.htm`, `T5_GU_wk.htm`, `T5_FL_wk.htm`,
`T5OD_wk.htm`, `T5_TC_wk.htm` (terminal root).

## Result

| Sleeve | Set | Live n | Test n | Entries matched | Exits matched | Live net* | Test net |
|---|---|---:|---:|---|---|---:|---:|
| Gold X9 Low | `T5ers-P1-X9Low` | 6 | 6 | 6/6 | 5/6 | +16.63 | +53.15 |
| GotobiFix EURJPY | `T5ers-P1-GotobiEUR` | 4 | 4 | 4/4 | 4/4 | −28.13 | −29.42 |
| GotobiFix USDJPY | `T5ers-P1-GotobiUSD` | 4 | 4 | 4/4 | 4/4 | −5.47 | −6.93 |
| Flash ORB | `T5ers-P1-Flash` | 4 | 4 | 4/4 | 4/4 | −13.44 | −13.36 |
| Open Drive | `T5ers-P1-OpenDrive` | 5 | 5 | 5/5 | 4/5 | −17.44 | −80.99 |
| Tokyo Coil | `T5ers-P1-Tokyo` | 2 | 4 | 2/2 | 2/2 | +41.17 | +30.05 |
| **Total** | | **25** | **27** | **25/25 live explained** | **23/25** | **−6.68** | **−47.50** |

\*Live net includes commission and swap: gross +$301.96 / −$299.55 (PF 1.008),
commission −$5.60, swap −$3.49, balance $4,993.32. Closed-balance max drawdown
$131.47 = 2.63 % of the $5,000 step (static floor 5 % / $250; evaluation has no
daily limit).

Live gross +2.41 before costs, net −6.68 after. Every live trade has a
same-direction backtest counterpart on the same entry minute (Gotobi 00:05 /
02:55 / 03:30 / 20:00, OpenDrive 16:35, Flash 19:15 / 17:00 / 19:45, X9 01:25 /
02:37 / 15:44 / 12:00 / 21:09). Entry parity 100 % of live trades; outcome
parity 23/25 = 92 %.

The week's loss is not a strategy malfunction. All P&L differences except the
two below are lot drift (11.30 plan lots 0.12 / 0.32 vs set lots 0.14 / 0.39,
Tokyo risk-sized 0.12 vs test 0.10/0.11) plus a few points of broker price.

## Gap 1 — Tokyo Coil: two backtest signals never fired live

From the `Orders` block of `Week1.xlsx` (5ers server time):

| session | live pending orders | outcome |
|---|---|---|
| 2026.11.30 | none — no `TokyoCoil C1` order exists before 12.01 06:00 | EA not armed at 07:40 |
| 2026.12.01 | 06:00 buy stop 0.12 @159.732 / sell stop 0.12 @159.556 | buy filled 07:01:00, matches test 07:01:02 |
| 2026.12.02 | 06:00 buy stop 0.10 @160.851 (SL 160.652) and sell stop 0.10 @160.651 (SL 160.847) | **both canceled at 06:00:00 — the second they were armed** |
| 2026.12.03 | 06:00 buy stop 0.12 @160.918 filled 07:15:58; two sell stops 0.12 and 0.13 canceled on the fill | matches test 07:15:19 |

So the 11.30 test trade at 07:40:39 has no live counterpart because the EA was
not attached yet. The 12.02 test trade filled the **sell stop at 160.651** at
06:52:18 — exactly the level the live EA armed and then deleted at 06:00:00.
This is an EA-side cancel or a rejected-placement artifact, not a missing
signal. Nothing on the 5ers side records why; the Experts journal would.

Lot sizes confirm the sleeve is correctly money-sized: 19.9-pip stop → 0.10 lot
and 16.8-pip stop → 0.12 lot both land on `RiskMoney=13.34`. The 0.13 duplicate
on 12.03 is a second arm from a reload, not a sizing error.

`strategies/mt5/3. TokyoCoil` at `915b8c8` already adds the logging this needs:
`TC_WINDOW_ARMED` on arming and `TC_WINDOW_SKIP <reason>` when the 23:00 NY
window declines (c1 disabled / news blackout / position already open / recovery
wait / box not ready). The next live session will name the cause instead of
leaving a canceled bracket.

## Gap 2 — Open Drive 2026.11.30: the one sign flip

| source | entry | stop at entry | trail / exit | P&L |
|---|---|---|---|---|
| 5ers live (0.32) | 16:35:00 @26987.14 | 26809.9 | exited 21:45:27 @27070.98 | +26.83 |
| 5ers tester (0.39) | 16:35 @26984.87 | — | stopped 17:00:14 @26893.83 | −35.51 |
| Exness live (0.33 USTECc) | 15:35:00 @27000.66 | 26819.98 | modified 15:50:00 to 26911.71, stopped 16:00:11 | ≈ −29 |

Exness and the tester agree in shape: the trail activates about 15 minutes in
(≈1 ATR of profit), moves to roughly 3 ATR behind (91 and 89 points here) and
the retrace takes it out. The 5ers live position instead kept trailing up to
27071 and closed +84 points. Same EA, same day, same signal, one hour apart in
server time (5ers +1 h vs Exness).

That is not a logic bug in the shared code — two independent runs reproduce the
tester's behaviour. It is either the 5ers tick path differing at that hour or
the live stop modification not being accepted (`invalid stops` returns are not
written to the trade statement). The Experts journal for 16:35–17:05 is the
only thing that separates those two, and it was not in the supplied bundle.

## What the supplied log bundle is not

`Documents/Portfolio/Trades/MT5/Five Percent/acc 1/Logs` (2026.11.17–12.06,
16 files) contains **no FivePercent session at all**. Every authorization in it
is `Exness-MT5Real21` (login 161809005) or `MonetaFunded-Live` (login 803945);
the strings `FivePercent`, `The5ers`, `Phase-1` and both 5ers logins occur zero
times. Consequences:

- It cannot close either gap for 26899008.
- It is still useful as an independent replay: the Exness OpenDrive rows above
  are the same signals, and the 12.01 trail behaves identically (entry 15:35
  sell, SL 27313.68 modified 15:40 to 27249.35 = −94 points, stopped 15:45:36;
  5ers live and 5ers test both −94 points).
- It documents the failure mode behind the mixed book: experts are removed and
  reloaded repeatedly (11.30 16:49, 16:54, 17:17, 17:18, 17:26, 17:27), and on
  12.02 three logins swap inside 25 minutes with
  `automated trading is disabled because the account has been changed` at
  10:54:22 and `initializing of OpenDrive (USTECc,M5) failed with code 1`
  at 10:57:36. A terminal that is switching accounts while EAs are attached
  reloads inputs unpredictably — exactly how one week ends up with two books.

## Verdict

> **Resolved 2026-12-07 from the VPS logs.** Both gaps below are closed in
> [2026-12-07-vps-live-state.md](2026-12-07-vps-live-state.md). Tokyo 11.30 was
> a `TC_INIT_FAIL` input rejection; on 12.02 the EA placed both legs and then
> deleted them itself inside 0.35 s (the statement's expiration column, equal to
> the placement time, reads like an expired bracket but is not a cancellation);
> and Open Drive's trail was never rejected — the 5ers feed simply did not
> reverse. Read the rest of this file as the parity table, not as open
> questions.

The EAs reproduce their backtests. 25/25 live trades are explained, 23/25 match
through the exit, 24/25 match in P&L sign. Two gaps remain, both with a named
next check:

1. Tokyo Coil 11.30 / 12.02 — attach time and the 23:00 NY arm/cancel decision.
   Needs the 5ers Experts log; `TC_WINDOW_ARMED` / `TC_WINDOW_SKIP` will carry
   it from build `915b8c8` onward.
2. Open Drive 11.30 — stop-modify returns on the live 5ers terminal between
   16:35 and 21:45, plus the NAS100 tick path for that window.

Do not change sleeve sizing to chase these. The 0.39 / 0.22 / 0.14 lot book is
the configuration the Monte Carlo and the frontier rows were fitted on.
