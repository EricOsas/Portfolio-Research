# Moneta $10,000 2-Step Phase I — VPS deployment record (2026-12-20)

Owner approved deployment to the existing The5ers VPS. Fresh install, own data
dir, no shared tree with the The5ers terminals (The5ers terminals untouched).

## What is running

| Item | Value |
|---|---|
| Host | VPS `77.90.8.38` (Windows Server 2019, session 2 desktop) |
| Terminal | `C:\Program Files\Moneta Funded MT5 Terminal\terminal64.exe` (5.0.0.6416) |
| Data dir | `%APPDATA%\MetaQuotes\Terminal\D7B0A7F88821776AF623EF69F4F30686` |
| Account | **811057** on `MonetaFunded-Live` (hedging, 184 symbols, $10,000 Phase I) |
| Profile | `Default` — 2 charts, 2 EAs, inputs baked into the `.chr` files |
| News feed | `https://nfs.faireconomy.media/` allowlist copied from 10CE `common.ini` (WebRequest=1) |
| Autostart | `C:\ProgramData\mt5-automation\start-terminals.ps1` gains a 3rd target; task `MT5-Start-Terminals` |

## Charts armed (Phase-1 book)

| Chart | Symbol / TF | EA | Lots | Magic | Template colours |
|---|---|---|---:|---:|---|
| `chart01.chr` | XAUUSD H1 | `Gold_X9.ex5` (`Experts\1. X9\`) | 0.02 | 770101 | `EricWhite-Orange.tpl` |
| `chart02.chr` | NAS100 M15 | `OvernightBiasRangeBreakout.ex5` (`Experts\4. Index Book\2. OvernightBiasRangeBreakout\`) | 0.40 | 770102 | `EricWhite-Blue.tpl` |

Gold X9 DD guard: `MaxDailyDDPercent=3.5`, `MaxTotalDDPercent=7.0`, `DDAction=0`
(no-new-trades), `DDBasis=0`. OBR: `RiskMoney=24.46`, `CommissionPerLot=4.0`,
`SlippagePoints=3`. Both: `News_Impact=1`, `News_Window=10`,
`News_Block_Modification=true`, `News_Flatten_Before=false`; X9 also
`News_Cancel_Pending=true`.

Broker symbol for NAS on Moneta is **`NAS100`** (`CFDs\NAS100`), not `USTEC` —
symbol list dumped from the terminal, 184 symbols, XAUUSD in `Gold\XAUUSD`.
Min lot on NAS100 is 0.10 (`OBR_SPEC minlot=0.100000 tick=0.01 tickvalue=0.01
contract=1.0`), so 0.40 is valid.

## Verification (read back from the VPS this session)

Terminal journal `logs\20261220.log`:

```
23:38:03  Experts  expert Gold_X9 (XAUUSD,H1) loaded successfully
23:38:03  Experts  expert OvernightBiasRangeBreakout (NAS100,M15) loaded successfully
23:38:11  Network  '811057': authorized on MonetaFunded-Live through AS05
23:38:15  Network  '811057': terminal synchronized with Moneta Funded Ltd.: 0 positions, 0 orders, 184 symbols, 0 spreads
23:38:15  Network  '811057': trading has been enabled - hedging mode
```

EA journal `MQL5\Logs\20261220.log`:

```
23:38:16  Gold_X9  NEWS_READY ForexFactory calendar: 2 USD release(s) this week
23:38:16  Gold_X9  [X9_NEWS] NEWS_SETTINGS impact=1 windowMinutes=10 block_modification=on flatten=off cancel_pending=on
23:38:17  OvernightBiasRangeBreakout  CLK_EA symbol=NAS100 clock=fixed +120m [LIVE_PROVISIONAL] server=MonetaFunded-Live
23:38:17  OvernightBiasRangeBreakout  OBR_CALC_SELFTEST_PASS
23:38:17  OvernightBiasRangeBreakout  OBR_CLOCK_READY serverAheadOfNYMinutes=420
23:38:17  Gold_X9  [INIT] Gold X9 v6.4 initialized. BaseMagic=770101, Sym=XAUUSD, LotMode=0, TieredLotEff=30.0
23:38:18  OvernightBiasRangeBreakout  ready | new trades=enabled | Lots 0.4000 | clock=automatic
```

Chart files read back after the terminal rewrote them: `FixedLots=0.02` /
`InpMagic=770101` / `bardown_color=36095` (orange) on chart01, `FixedLots=0.40`
/ `UseFixedSize=true` / `bardown_color=16711680` (blue) on chart02, no leftover
`<object>` blocks. EA binaries sha256 match the repo mirror.

## Two hard-won deploy lessons (fresh terminal only)

1. **A fresh MT5 install ignores every config login key.** `[Common] Login/Server/Password`
   in `common.ini`, `/login:811057` and `/config:<ini>` all start the terminal
   without authorizing; it opens the "Open an Account" wizard instead. The only
   path that worked was driving that wizard with Win32 automation in session 2
   (`/it /rl HIGHEST` scheduled task). What actually authorizes on a restart is
   the `/config:<ini>` start file — an `accounts.dat` written by the wizard does
   **not** carry the password unless "Save password" was ticked, so a plain
   launch comes up unauthorized and both EAs abort:
   `X9_INIT_FAIL ... mode=0 informationReady=0 connected=0` /
   `OBR EA BLOCK: hedging account required` (they read account mode before the
   connection is up). Keep the start ini.
2. **Templates before EAs, and the terminal rewrites the chart.** Apply the
   colour template to the chart before the EA goes on: Gold = `EricWhite-Orange.tpl`
   (fallback `EricWhite-Blue.tpl`), NAS/DE40 = `EricWhite-Blue.tpl`, XXXJPY =
   `EricWhite-Black.tpl`, anything else = `EricWhite-Blue.tpl`. On a fresh box,
   copy the whole `MQL5\Profiles\Templates` folder from an existing terminal
   first; the installer ships only ADX/Bollinger/Momentum. `EricWhite-Orange.tpl`
   existed only on the local machine and had to be uploaded.

## Reboot behaviour

`MT5-Start-Terminals` originally fired once (a 2026-12-07 one-shot) and would have
done nothing after a reboot. It now has an **AtLogOn trigger for Administrator,
repeating every 5 minutes** (task runs as Administrator, interactive, highest) and
launches all three terminals that are not already running: Five Percent Online
(26899008), MetaTrader 5 / FivePercentOnline-Real (26899211) and Moneta Funded
(811057, `/config:moneta_start.ini`). Verified 2026-12-21 00:19: task state
Ready, last result 0, log shows the three PIDs already running.

`AutoAdminLogon` is not set on the box, so after a reboot nothing runs until
Administrator logs in (RDP or console); the logon trigger fires then. Session 2 was
active over RDP when this was checked.

## Open items

- **Password rotation is not possible until Phase 2** (owner, 2026-12-21): the
  dashboard has no change-password until then. The password therefore stays in
  `C:\ProgramData\mt5-automation\moneta_start.ini` (SYSTEM + Administrators ACL
  only) and was echoed once in a tool output during this deploy — never print it
  again, and rotate as soon as the dashboard allows.
- `D7B0A7F8...\MQL5\Experts\Set-Files\Moneta-2Step-10K\` is **not** populated:
  the Phase-1 inputs live in the chart `.chr` files, and the `.set` files remain
  in the repo / `Set-Files` for a manual reload per stage. Upload the Funded
  folder only when the account reaches funded.
- The funding-stage charts (GotobiFix EURJPY, Tokyo Coil) are not armed; the
  account is Phase I with two sleeves.
- Password sits in `C:\ProgramData\mt5-automation\moneta_start.ini` (ACL
  SYSTEM + Administrators only) until item 1 is done.
