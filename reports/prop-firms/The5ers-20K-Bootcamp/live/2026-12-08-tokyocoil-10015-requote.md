# TokyoCoil — the `10015` price race, and the requote fix (2026-12-08)

Third missed session on the same sleeve. This is the evidence, the change, and
what the change does not claim.

## 1. What happened on 2026.12.07 (`05:00` server = `23:00` NY)

Five Percent Online (`26899008`, and the PC research copy `26899211`) missed the
USDJPY breakout; the Moneta demo terminal (`803945`) took it. Same EA sources on
all three terminals, so the difference is the account, not the code.

5ers terminal journal, from `'26899008'`:

```
TC_WINDOW_ARMED hi=160.47600 lo=160.24900 spread=0.00300 session=2026.12.07
'26899008': failed buy stop 0.04 USDJPY at 160.480 sl: 160.249 [Invalid price]
'26899008': failed buy stop 0.04 USDJPY at 160.480 sl: 160.249 [Invalid price]
TC_GTC_FALLBACK BUY first_rc=10015 ok=0 last_rc=10015
TC_SYMBOL_LIMITS ord=127 exp=15 fill=3 stops=10 vol=0.01..100.00 mode=4
'26899008': accepted sell stop 0.04 USDJPY at 160.248 sl: 160.476
TC_PENDING_CONSUMED session=2026.12.07 reason=level crossed or incomplete replay last_send_retcode=10015 pos=0
'26899008': cancel #643529583 sell stop 0.04 USDJPY at market done in 26.731 ms
```

## 2. Root cause, in order

1. `SYMBOL_TRADE_STOPS_LEVEL` is **10 points** on this symbol (`stops=10`, i.e.
   one pip). The strategy's buy trigger is `high + spread + 1 point` =
   `160.480`, which is 4–5 points above `hi=160.476` — inside the broker's own
   minimum distance. MT5 answers `10015 Invalid price`, and the GTC-expiry
   fallback is refused for the same reason: the price is illegal, not the expiry.
2. `TcNoteEntryFail` treated `10015` as terminal (only `10004/10006/10007/10008/
   10018/10024` were retryable), so the BUY side was marked dead on the first
   refusal. The SELL stop was placed normally.
3. Ten seconds later the reconciled quote had crossed `160.480`, and the guard
   `quote.ask >= desired[0]` consumed the whole session — deleting the resting
   SELL leg too. Result: no trade in either direction, on both 5ers accounts.

So the loss was not the broker refusing one leg; it was the code deciding that a
leg it could not place at the model price means the session is over.

## 3. Change (TokyoCoil only)

`StrategyEngine.mqh`, `TcLivePendingReconcile`:

- **Requote.** Before placing a stop leg, clamp it to the broker's legal
  distance: `ask + (STOPS_LEVEL+1)` for BUY, `bid - (STOPS_LEVEL+1)` for SELL,
  using `MathMax`/`MathMin` so the model level is used whenever it is legal.
  Risk sizing uses the requoted price, so `rf` stays the same.
- **Chase cap.** A level the market has already run past by more than
  `max(guard, 30 points)` (3 pips on USDJPY) still skips the session, as before.
  The tolerance is applied to both the arming guard and the pre-send guard.
- **Bounded retry.** `10015` is now retried up to five times, 5 s apart, before a
  side is declared dead; a lock keeps its 60 s cadence and 5-try budget.
- **Per-side gating.** A dead or back-off side `continue`s instead of `return`ing,
  so it can no longer stop the other leg from being placed in the same pass.
- New one-line log: `TC_PENDING_REQUOTE <side> model=… send=… stops_pts=…`, once
  per side per session. `TC_PENDING_GAVE_UP` still fires when the budget is spent.

The geometry is unchanged: SL stays at the opposite box edge, TP stays 0, the
expiry is untouched, magic `760101+5`.

## 4. Verification

| check | result |
|---|---|
| VPS compile (`MetaEditor64 /compile` on `10CE948A…` tree) | `Result: 0 errors, 0 warnings, 7314 ms` |
| `TokyoCoil.ex5` | 215832 bytes, `2026-12-08 11:23:34` |
| deployed to Moneta tree `D0E8209F…` | md5 match on `.ex5` + both `.mqh` |
| both terminals restarted | 11:25:21 / 11:25:26, new pids |
| `TC_INIT_CHECK` on both accounts | 5ers `26899008`, Moneta `803945` |
| `daily_check.py` | exit **0** — equity 4966.81, 0 positions, 9 pendings (all X9 slots), 0 findings |
| TokyoCoil pendings after restart | none — window closed, as designed |

Sources and the `.ex5` are mirrored into
`strategies/mt5/3. TokyoCoil/`. PC research terminal keeps its own theming in
`ChartVisuals.mqh`; the signal-bearing files are byte-identical to the VPS.

## 4b. First sessions after the change (2026-12-09 → 12-11)

| NY session | legs placed | outcome |
|---|---|---|
| 2026.12.08 | BUY `644311135`, SELL `644311173`, both `10009` | BUY filled 0.05 @160.987, timed exit 161.119 at `12:00 NY` |
| 2026.12.09 | — | `TC_ENTRY_SKIP coil filter relative=1.661670`, no signal |
| 2026.12.10 | BUY `645888829`, SELL `645888852`, both `10009` | BUY filled 0.06 @161.659, stopped at 161.499 (SL = box low) |

No `TC_PENDING_REQUOTE` line has fired: in these three sessions the model level
sat outside the broker's stops distance, so the clamp was never needed. The
requote path is a guard for the refusal case, not a change to the normal arming
price — the clamp is `MathMax`/`MathMin`, so it can only move a level the broker
would have refused.

Book after the change: `daily_check.py` exit **0** on 12-11 — balance/equity
4989.90, 0 positions, 9 pendings (X9 slots only), seven sleeves attached. Parity
72 h reports 4 divergences, all XAUUSD ladder stop-fill slippage (327/817/576
pts), the pre-existing gold class, none from TokyoCoil.

Binary note: the 5ers build is `215832` B (`F576762048`, compiled on its own tree
`11:23:34` on 12-08). The Moneta tree additionally carries the newer themed
`ChartVisuals.mqh`, so its `.ex5` is `217342` B (`F9E7BDE616`, `11:22:27`) — same
`StrategyEngine.mqh` / `ExecutionRuntime.mqh` bytes (`8670611E98` /
`9FFAB03E5D`), different chart chrome. Do not expect md5 equality between the
two terminals. Moneta's 12.08 session was refused `10017 trade disabled` on both
legs (broker-side, that account only), which is not this defect.

## 5. What this does not claim

- No backtest. The tester cannot produce `10015`, so the requote path has no
  modelled expectancy; it only changes a case the model cannot reach.
- Worst case slippage is the stops distance (1 pip here) plus whatever the
  market moved between the tick and the send. Beyond 3 pips the session is still
  skipped, unchanged from before.
- If a session is genuinely missed in future, the log now distinguishes:
  `TC_PENDING_REQUOTE` (placed wider), `TC_PENDING_GAVE_UP` (retry budget spent),
  `TC_PENDING_CONSUMED reason=level crossed…` (market ran past the cap).

## 6. Three terminals, three accounts — not one leaking into another

| terminal | account | magic base | 12.07 05:00 |
|---|---|---|---|
| VPS `10CE948A…` | FivePercentOnline **26899008** | `760101` | missed (`10015`) |
| VPS `D0E8209F…` | MonetaFunded **803945** (demo) | `647900` | filled 10.9 lots |
| PC `D0E8209F…` | FivePercentOnline **26899211** | `760101` | missed (`10015`) |

The `647906/647909` magic lines quoted from the X9 journal belong to the Moneta
pack (`InpMagic=647900`), not to the 5ers book. No order crossed accounts.
