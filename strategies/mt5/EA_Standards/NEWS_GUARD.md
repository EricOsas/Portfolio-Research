# News Guard Standard (all EAs)

One vocabulary, one engine, one behaviour. Only applicable actions are exposed: protection
modification pause only when the EA amends protection, and pending cancellation only when it places pendings.

## Files

- `EA_Standards/NEWS_FEED_STANDARD.mqh` - canonical enums and input text.
- `EA_Standards/NewsGuardCore.mqh` - canonical fetch, parser and blackout engine.
- Embed these standard blocks verbatim in each EA's existing root modules, between
  `NEWS-VOCABULARY 2.0 BEGIN/END` and `NEWS-GUARD 2.0 BEGIN/END` markers. No project includes
  outside the EA root are required to rebuild it. The Include copies are compatibility sources,
  not required deployment dependencies.
- No per-EA calendar parser, no per-EA cache flag, no per-EA tester CSV.

## Canonical input block

```mql5
input group "4 - News Guard"
input ENUM_NEWS_IMPACT News_Impact             = NEWS_RED_ONLY;   // Minimum impact that blocks new entries
input ENUM_NEWS_WINDOW News_Window             = NEWS_WINDOW_10;  // Blackout around a release in total minutes (half before, half after)
input bool             News_Block_Modification = true;            // Pause stop and target changes during the blackout
input bool             News_Flatten_Before     = false;           // Close the position before the release
input bool             News_Cancel_Pending     = false;           // Cancel pending orders during the blackout
```

- Copy verbatim: names, defaults, order, spacing and comments. The header uses the EA's
  existing decoration style and its correct section number (the example's 4 is not fixed).
  Renumber subsequent sections sequentially when correcting an inserted unnumbered block.
- `News_Block_Modification` **only** in EAs that amend stops, targets or pending prices.
- `News_Cancel_Pending` **only** in EAs that actually place pending entry orders. Determine
  this from execution calls, not from old template feature tables.
- There is **no** "block new entries" toggle. A blackout always blocks new market entries.
- There is **no** currency input: the EA passes its own list to `NewsGuardConfigure` (USD for indices and gold, USD+JPY for GotobiFix).
- There is **no** custom minutes-before/after field: `News_Window` is the total window, half before and half after.
- There is **no** tester option, cache flag or historical CSV. The tester is inert by design.

## Semantics

- `News_Window = 10` -> 300 s before and 300 s after each selected release.
- Impact mapping: 1 = High only, 2 = High + Medium, 3 = all, 0 = off. Holidays are not news.
- Entries: blocked inside the blackout. If the guard is enabled live and no usable calendar can be read,
  entries stay blocked (fail closed) and one line is journaled. Off never blocks anything.
- Modification: while in the blackout, an EA that trails or amends stops/targets must hold the current
  protection and do nothing (`NewsGuardModifyPaused(News_Block_Modification)`). Protective exits and
  broker-side SL/TP keep working; only the EA's amendments pause.
- Pending orders: while in the blackout, an EA with pendings deletes its own pendings
  (`News_Cancel_Pending`). It must never delete another EA's orders.
- Flatten: with `News_Flatten_Before`, the EA closes its own position once inside the pre-release half
  of the window (`NewsGuardPreRelease()`). No move-to-BE, no partial action, no other pre-news side effect.
- Tester: `NewsGuardPoll`, `NewsGuardBlackout`, `NewsGuardEntryBlocked` are no-ops. A backtest must be
  bit-identical with the guard on or off.

## Engine API

```mql5
NewsGuardConfigure((int)News_Impact, (int)News_Window, "USD"); // OnInit, after ClkRefresh
NewsGuardPoll();                                               // OnInit and OnTimer only; never OnTick
NewsGuardEntryBlocked()                                        // gate every new entry
NewsGuardBlackout()                                            // cancel pendings while true
NewsGuardModifyPaused(News_Block_Modification)                 // pause trail/SLTP amendments
NewsGuardPreRelease()                                          // flatten lead
NewsGuardStatus()                                              // journal / panel text
```

Embed the vocabulary before input declarations and the core after the clock adapter block.
Update clock blocks only in the canonical standard, then re-splice them verbatim; never introduce
an external clock registry lookup. Remove obsolete
news-only controls from presets as well as source. Preserve ownership, durable close intent,
protective exits, OCO cancellation and restart recovery; news gates must never bypass them.

## Integration checklist per EA

1. Embed the canonical vocabulary before inputs.
2. Embed the canonical core after the clock adapter end marker.
3. Canonical input block in the input section, applicable fields only, numbered in local style.
4. `NewsGuardConfigure(...)` in `OnInit` after the clock is resolved.
5. `NewsGuardPoll()` in `OnInit`/`OnTimer`, never directly or transitively from `OnTick`.
6. `if(NewsGuardEntryBlocked()) return <blocked>;` in the one function that authorises a new entry.
7. `if(NewsGuardModifyPaused(News_Block_Modification)) return;` at the start of every in-trade
   trail/amend routine, never before the initial bracket is attached.
8. If pendings exist: delete only owned pendings when `News_Cancel_Pending && NewsGuardBlackout()`.
9. If `News_Flatten_Before`: close the owned position once when `NewsGuardPreRelease()`, journal
   `NEWS_FLATTEN`, and return from the tick.
10. Remove any older bespoke news code, enums, inputs, cache flags, tester CSV and status labels that
    this replaces. Two news systems in one EA is a defect.

## Capability matrix (current reachable execution paths)

| EA | Pending entry orders | Amendment input | Flatten input |
|---|---|---|---|
| X9 | yes | yes | yes |
| RangeBreakout (RBE) | yes | yes | yes |
| TokyoCoil | yes | yes | yes |
| VaultBreak | no | no | yes |
| OvernightBiasRangeBreakout | no | yes | yes |
| OpenDrive | no | yes | yes |
| NQPrecisionBot | no | no | yes |
| OpeningShockContinuation | no | no | yes |
| SigmaBreakout | no | no | yes |
| FlashTriggerORB | no | yes | yes |
| NoiseBandMomentum | no | no | yes |
| FVG_Duo | no | yes | yes |
| VWAPPullback | no | yes | yes |
| TuesdayTurnaround | no | yes | yes |
| GotobiFix | no | no | yes |

Reachability matters: NQPrecisionBot, OpeningShock and Sigma freeze fixed-bracket management,
so their dormant trailing routines do not justify a modification input. VWAPPullback still
calls its two-close trail despite its fixed-bracket management label. Initial bracket attachment
and protective recovery are not optional amendments and must never be paused by news.

## Verification

- `python mt5c.py "<EA>.mq5"` -> `0 errors, 0 warnings`.
- `grep` the EA folder for `HistoricalNewsCsv`, `InpNewsCacheInTester`, `NewsCurrencies`,
  `CustomNewsMinutes`, `EnableNewsFilter`, `clock_profiles`: all must be gone.
- The only news inputs are the canonical list above.
