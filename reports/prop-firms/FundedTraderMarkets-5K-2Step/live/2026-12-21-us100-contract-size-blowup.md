# 2026-12-21 — Funded Trader Markets 386370: one US100 trade, 20× contract-size error

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Forensic report, read-only reconstruction from the live terminal and the EAs on the VPS.
Account **386370**, server `FundedTraderMarkets-Server`, terminal
`F4CA42F89104BF4CE0272998A65280A1`, `C:\Program Files\Funded Trader Markets MT5 Terminal`.
All times VPS local (UTC+1). Rules from
[`reports/account_rules.json`](../reports/account_rules.json) (checked 2026-12-20).

## Verdict

| Question | Answer |
|---|---|
| One trade blow the account? | Yes. Open Drive buy 0.09 US100 27983.70 → 27842.60 = **−USD 253.98** in 4 m 45 s |
| Set-file error? | **Yes.** Lot was sized on USTEC contract 1, FTM serves US100 at contract 20 |
| Mismatch class | **EA logic / set-file contract-size mismatch** (not fill-price, not environmental) |
| Account outcome (balance, equity, breach text) | **UNVERIFIED** — terminal stopped authorising at 16:30:44 (`Invalid account`); `.dat` exports are encrypted; journal never prints balance |

## 1. What happened

| Time | Source | Event |
|---|---|---|
| 09:56:20 | terminal | sync `0 positions, 10 orders, 72 symbols`, hedging mode, trading enabled |
| 13:00:03 | Trades | sell stop 0.01 XAUUSD 3629.24 sl 3702.10 tp 3616.49 (#31103721) |
| 14:45:44 | Trades | deal #26312985 sell 0.01 XAUUSD 3625.87 |
| 15:18:55 | Trades | deal #26330121 buy 0.01 XAUUSD 3624.35 |
| 15:31:27 | Trades | deals #26337377/#26337378/#26337466 sell 0.01 XAUUSD 3614.59/3614.59/3614.61 |
| **15:35:04.776** | Trades | **market buy 0.09 US100 sl 27846.17** (#31176185) |
| 15:35:05.073 | Trades | **deal #26343172 buy 0.09 US100 at 27983.70** |
| 15:35:05.165 | EA | `OpenDrive: LONG executed @ 27982.20 | Lots: 0.09 | SL: 27846.17 (13603.0 pts) | Conviction: 0.86 ATR | Risk: 0.00%` |
| 15:35:21 / 15:39:30 | Trades | buy 0.01 XAUUSD 3625.85 / 3631.09 |
| **15:39:49.963** | Trades | **deal #26347428 sell 0.09 US100 at 27842.60** |
| 15:40:40 | Trades | buy 0.01 XAUUSD 3630.14 |
| 15:45:00.180 | Trades | `failed buy stop 0.01 XAUUSD at 4691.73 … [AutoTrading disabled by server]` |
| 16:15:01.189 | EA | `CTrade::OrderSend: market sell 0.05 US100 sl: 28032.64 tp: 27078.07 [auto trading disabled by server]` |
| 16:27:31–34 | Experts | 4 EAs removed (Gold X9, Open Drive, Flash ORB, OBR) |
| 16:30:44.578 | terminal | `authorization on FundedTraderMarkets-Server failed (Invalid account)` |
| 16:30:40–32:20 | EA | reload; then `X9_INIT_FAIL … mode=0 expected=2 login=386370`, `GF_INIT_FAIL account is not a hedging account`, `FLASH EA BLOCK: hedging account required`, `TC_INIT_FAIL … (32767)`, `OBR EA BLOCK: hedging account required` |

No EA owns the account after 16:32. `Risk: 0.00%` is not a bug: `UseFixedLots && FixedLots > 0.0`
sets `appliedRiskPct = 0.0` (`strategies/mt5/4. Index Book/3. OpenDrive/ExecutionRuntime.mqh` 1671–1676).

## 2. The trade, in dollars

FTM `US100` spec, printed by the EAs at init:

```
FLASH_SPEC tick=0.010000 tickvalue=0.200000 minlot=0.010000 contract=20.000000
OBR_SPEC   tick=0.010000 tickvalue=0.200000 minlot=0.010000 contract=20.000000
```

USD per index point per lot = tickvalue / tick = 0.20 / 0.01 = **USD 20**.
The research ledger (`normalized_event_ledger.csv`) has the same index only as `USTEC`, contract 1,
USD 1 per point per lot. The set file was sized off that unit.

| Quantity | Modelled (contract 1) | Deployed on FTM (contract 20) | Ratio |
|---|---:|---:|---:|
| Open Drive 1R at 0.09 lots (`risk_unit` 37.94) | USD 3.41 | USD 68.29 | 20× |
| Risk to the stop (136.03 pts × 0.09 lots) | USD 12.24 | **USD 244.85** | 20× |
| Realised on the round trip (−141.10 pts × 0.09 lots) | USD 12.70 | **USD 253.98** | 20× |
| Whole 7-sleeve book 1R at plan lots | USD 29.17 | **USD 214.21** | 7.3× |
| Book share of the USD 5,000 account | 0.583% | **4.28%** | 7.3× |

Per-sleeve 1R on FTM at the deployed lots: Flash ORB 0.05 → USD 65.35, Open Drive 0.09 → USD 68.29,
Overnight Bias ORB 0.05 → USD 61.14. Gold 0.01, GotobiFix 0.03/0.03 and Tokyo Coil 0.02 are
contract-size-neutral and stayed on target.

## 3. Why every rule failed at that size

| Rule | Limit on USD 5,000 | This trade |
|---|---|---|
| Daily loss 4% (`max(balance, equity)` at 22:00 UTC snapshot − USD 200) | USD 200 | realised −USD 253.98 → **exceeded by USD 53.98** |
| Static max loss 10% (equity floor 4,500) | USD 500 | a worst-case stop at this lot (244.85) is 49% of the whole allowance in one trade |
| Shield floating loss 1% (real-time auto-close, funded always) | USD 50 | stop risk 244.85 is 4.9× the trigger; the losing leg ran −141.10 pts ≈ −USD 254 |

Timeline fits a breach, but the broker's status is unread: server-side trading disable at 15:45:00
(5 min after the close), then `Invalid account` at 16:30:44. **Inferred, not verified.**

## 4. Root cause chain (repo)

1. `analysis/analyze_fundedtrader_addon.py` — the FTM book is sized on MT5 `USTEC`,
   contract 1 (`"USTEC": ("USTEC", "USTEC_1m_composite.csv")`, `risk_unit` = mean losing
   `net_pnl` per unit quantity).
2. `analysis/build_set_files.py` remapped the **symbol** `USTEC → US100` for the FTM sets
   (`symbol_map={ea: "US100" for ea in ("Flash ORB", "Open Drive", "Overnight Bias ORB")}`)
   but not the **contract size**. Fixed lots were written straight into the `.set`
   (`UseFixedLots=true`, `FixedLots=0.09`, `RiskPercent=0.0`, `RiskMoney=0.0`, magic 780106).
3. `analysis/build_live_and_prop_reports.py` `risk_unit` is per-lot only where the ledger's
   instrument has contract 1 — index rows are `USTEC` (Open Drive 1759 closed trades, qty
   1.7–141.6), so there is no contract field anywhere in the chain.

Deployed sets on the VPS
`C:\Program Files\Funded Trader Markets MT5 Terminal\MQL5\Presets\FundedTraderMarkets-5K-2Step\{Phase-1,Phase-2,Funded}\`
(7 `.set` + `manifest.csv` each, 12-20 21:54) carried those fixed lots. Repo copy identical.

## 5. Fix

`analysis/build_set_files.py` now carries a per-firm unit scale for the three US100 sleeves and
regenerates the FTM sets: `unit_for()` multiplies `risk_unit` by 20, `alloc()` then floors each
index sleeve at the broker minimum 0.01 lot.

| Sleeve | Before | After | FTM 1R after |
|---|---:|---:|---:|
| Flash ORB | 0.05 | 0.01 | USD 13.07 |
| Open Drive | 0.09 | 0.01 | USD 7.59 |
| Overnight Bias ORB | 0.05 | 0.01 | USD 12.23 |

FTM book 1R after the fix = **USD 52.32** (1.05% of USD 5,000) — the 0.01-lot floor binds, so this
book cannot be shrunk further on FTM.

Residual, measured on the ledger (worst losing trade per lot, × 20 × 0.01 lot): Flash ORB
**USD 81.38**, Open Drive **USD 56.28**, Overnight Bias ORB USD 25.66. At the broker minimum, Flash
ORB and Open Drive can each still exceed the USD 50 Shield trigger on a single trade, though not the
USD 200 daily. Drop them from the FTM book if that is unacceptable; that is an owner decision.

Deploy to the VPS Presets folder is **pending owner approval** — nothing on the VPS was changed.

## 6. Blast radius — other accounts verified safe

Checked live on the VPS, read-only, EA `*_SPEC` lines from the journals:

| Account | Broker | Index symbol | `contract` | Live lots | Safe |
|---|---|---|---:|---|---|
| 811057 | Moneta Funded | USTEC | 1.000000 | OBR 0.4000 | yes |
| 26899211 | Five Percent | USTEC | 1.000000 | OBR 0.1200, Flash 0.1100 | yes |
| 26899008 | Five Percent | NAS100 | 1.000000 | OBR 0.1200, Flash 0.1100, Open Drive | yes |
| 386370 | Funded Trader Markets | US100 | **20.000000** | — | **the only one** |

Only FTM serves the index at contract 20. No other account was exposed to this error.

Flag, separate from this incident: account **26899008** is live and trading today
(authorized 13:17:41, deals to 15:47 incl. `deal #458316147 buy 0.19 NAS100 at 27943.74`), which
contradicts `Deplotments\VPS-ACCESS.md` line 20 ("PARKED 2026-12-21 07:31"). Left for the owner.

## 7. Not verified

- Final balance, equity, and the broker's breach reason for 386370 — terminal cannot authorise,
  `.dat` history is encrypted, journal never prints balance. Needs the broker dashboard or an MT5
  statement export.
- Whether `AutoTrading disabled by server` + `Invalid account` is the breach notification itself.
- Realised gold P&L for the day (0.01-lot legs, mostly still open at the restart).
