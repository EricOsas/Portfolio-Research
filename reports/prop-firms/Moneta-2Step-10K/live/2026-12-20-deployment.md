# Moneta $10,000 2-Step Phase I — VPS deployment record (2026-12-20)

> **2026-12-22 — Contract spec requirement:** Before any future book sizing or deploy/rearm, complete the [contract spec checklist](../../../../research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) for every planned asset on each target firm/product/stage, server and account. Missing, stale or mismatched evidence blocks release. This entry does not certify prior deployments.


Owner approved deployment to the existing The5ers VPS. Fresh install, own data
dir, no shared tree with the The5ers terminals (The5ers terminals untouched).

## What is running

| Item | Value |
|---|---|
| Host | VPS `77.90.8.38` (Windows Server 2019, session 2 desktop) |
| Terminal | `C:\Program Files\Moneta Funded MT5 Terminal\terminal64.exe` (5.0.0.6416) |
| Data dir | `%APPDATA%\MetaQuotes\Terminal\D7B0A7F88821776AF623EF69F4F30686` (until 2026-12-21 05:30; from then the install-root portable tree, see the 07:35 note below) |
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

## 2026-12-21 02:20 — cold-start hardening (four terminals, new EA binaries)

- **Four terminals now, not three.** `C:\ProgramData\mt5-automation\start-terminals.ps1` gained the
  Funded Trader Markets terminal (`C:\Program Files\Funded Trader Markets MT5 Terminal`,
  `/config:C:\ProgramData\mt5-automation\ftm-login.ini`). The one-shot `MT5-Start-FTM` task was deleted;
  `MT5-Start-Terminals` covers it.
- **Repeat trigger was not firing.** The task carried only `MSFT_TaskLogonTrigger` with
  `Repetition PT5M` and reported `Next Run Time: N/A` — a killed terminal was never relaunched.
  Added a second `MSFT_TaskTimeTrigger` (once, start +2 min, repeat PT5M, duration P3650D). Verified
  `Next Run 01:59:24` and, without any manual run, the task relaunched Moneta (pid 408, 01:57:06) and
  FTM (pid 2460, 01:57:13). Both triggers are kept.
- **EA binaries refreshed in all four terminal trees** (18 `.ex5`, sha256 matched to the repo mirror
  before copy; Moneta holds the 4 sleeves it needs: Gold_X9, OBR, TokyoCoil, GotobiFix).
- **OBR cold-start block fixed** (`strategies/mt5/4. Index Book/2. OvernightBiasRangeBreakout`,
  `ExecutionRuntime.mqh` → `OBRRuntimeInit`): the hedging guard ran before the terminal had authorized,
  read `ACCOUNT_MARGIN_MODE` as 0 (netting), printed `OBR EA BLOCK: hedging account required` and MT5
  then stripped the expert from `chart02.chr`. It now waits up to 60 s for `TERMINAL_CONNECTED` and a
  non-zero `ACCOUNT_LOGIN` first; a genuinely netting account still fails. Recompiled (0 errors,
  300790 bytes, sha256 `a1c6c6c55f55`) and deployed to all four trees.
- Moneta `chart02.chr` restored with the OBR expert block (`FixedLots=0.40`, `RiskMoney=24.46`,
  `CommissionPerLot=4.0`, `SlippagePoints=3`, news guard 1/10/modify-only). Verified 2026-12-21 02:19
  cold start: `expert OvernightBiasRangeBreakout (NAS100,M15) loaded successfully` 02:18:54 →
  `authorized on MonetaFunded-Live through AS05` 02:19:05 → `terminal synchronized ... hedging mode`
  02:19:13 → `Overnight Bias Range Breakout ready | new trades=enabled | Lots 0.4000` 02:19:19;
  Gold_X9 `[INIT] ... initialized` in the same start. All four terminals running at 02:20.
- **Auto-logon configured 2026-12-21 05:15** (owner supplied the Windows Administrator password in
  `Documents\API Keys\Server keys\Virtual Server\HostBrr\77.90.8.38.txt`; `LogonUser` validated the
  credential first, error 0). `Winlogon` now holds `AutoAdminLogon=1`, `DefaultUserName=Administrator`,
  `DefaultDomainName=WIN-5UEJCD7788U`, `DefaultPassword` set, and the key ACL was cut down to SYSTEM +
  Administrators + TrustedInstaller only (was inherited by Users and ALL APPLICATION PACKAGES). No
  `LegalNoticeCaption`/`LegalNoticeText`/`AutoLogonCount` values present. **Not yet exercised: needs one
  approved reboot to prove a hands-free logon starts all four terminals.**

## 2026-12-21 05:50 — follow-up: same cold-start guard fixed in 8 other EAs

- Rolled out the same init wait (`240 x Sleep(250)` while `!TERMINAL_CONNECTED || ACCOUNT_LOGIN==0`)
  before the hedging refusal in TokyoCoil, VaultBreak, NQPrecisionBot, OpeningShockContinuation,
  SigmaBreakout, FlashTriggerORB, VWAPPullback and GotobiFix. RBE/OpenDrive/TuesdayTurnaround
  are entry-time guards only, not chart-strip guards.
- All 8 recompiled `0 errors, 0 warnings` and binaries were copied over SSH to the VPS terminal
  trees where present (Moneta D7B0: TokyoCoil and GotobiFix), hash-verified. Changed sources were
  also synced. Terminals were not restarted; the new binaries take effect on the next restart.
- Standard updated: `MT5_Strategy_Architecture_Standard.md` §1 + failure-mode §6;
  `Experts/AGENTS.md` §2/§10; `strategies/mt5/AI-HANDOFF.md` pass 52.

## 2026-12-21 07:35 — data root moved to install-root portable mode; cold-start proof on 3 of 4 terminals

- Since the 05:30 boot the four terminals use their install-root data dirs
  (`C:\Program Files\{Five Percent Online MetaTrader 5,MetaTrader 5,Moneta Funded MT5 Terminal,
  Funded Trader Markets MT5 Terminal}`); the AppData trees are frozen at 05:30:11. The other
  interface moved the AppData `MQL5`/`Config`/`Profiles` trees into the install roots and
  `start-terminals.ps1` now passes `/config:` for all four. Install-root `MQL5\Experts` hold the
  pass-52 binaries (TokyoCoil `e5da865dc4c9`, FlashTriggerORB `36f62cf3f7dc`, GotobiFix
  `e1c9e79250c4`, OBR `a1c6c6c55f55`).
- Cold-start proof: Moneta 811057 authorized 07:02:58.366 -> hedging 07:02:59.185 -> Gold_X9
  `[INIT]` 07:03:02.275 -> `Overnight Bias Range Breakout ready | new trades=enabled | Lots 0.4000`
  07:03:42.478, 0 `EA BLOCK`. FivePercent 26899211 authorized 07:13:37.769 (demo hedging) ->
  `GF_INIT ... hedging` 07:13:42.371 -> `TC_INIT_CHECK ... connected=1` 07:13:43.796 -> OBR ready
  `Lots 0.1200` 07:13:48.481, 0 `EA BLOCK`/`INIT_FAIL`. FTM 386370 hedging 07:13:09.878 ->
  `GF_INIT` EURJPY/USDJPY 07:13:11.885/887 -> `TC_INIT_CHECK` 07:13:11.788 -> FlashTriggerORB
  ready 07:13:13.778 + OBR ready 07:13:13.384, 0 `EA BLOCK`.
- Blocked: FivePercent 26899008 never authorizes. `5ers_26899008.ini` with the 26899211 password
  gave `'26899008': authorization on FivePercentOnline-Real failed (Invalid account)` at
  07:12:43; without a password the terminal stays unauthenticated, guards wait ~60 s then refuse
  (`X9_INIT_FAIL` 07:26:35.470, `FLASH EA BLOCK` 07:27:27.175, `OBR EA BLOCK` 07:27:27.472,
  `TC_INIT_FAIL` 07:27:28.073, `GF_INIT_FAIL` 07:27:28.671/29.870). WMI relaunch makes it cycle
  (pid 944 07:29:25 -> blocked 07:31:55). Needs the owner's 26899008 password in
  `C:\ProgramData\mt5-automation\5ers_26899008.ini`, then one restart of 10CE.
- Residual ceiling: guard waits max 60 s per guarded EA and MT5 initializes experts
  sequentially, so a longer account sync could still refuse an EA.
