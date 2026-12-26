## 2026-12-26 (01:20 local) — Quote-freshness gate added to all remaining Index Book EAs (compiled 0/0, not deployed)

- Added the standard gate (`<Px>QuoteFresh` + `<Px>CloseRejectTickMsc`, timestamp check against `TimeTradeServer()`, 15 s ceiling, `MQL_TESTER` exempt) to the remaining Index Book senders: `CloseOwned` in VaultBreak (`Vb`), OvernightBiasRangeBreakout (`OBR`), NQPrecisionBot (`NQP`), OpeningShockContinuation (`OS`), SigmaBreakout (`Sigma`), FlashTriggerORB (`Flash`), VWAPPullback (`VWP`); `NBMNewsDrive` in NoiseBandMomentum (`NBM`, tick-only `NBMManage` closes already require a fresh tick); `FvgSendClose` + `ExecuteModify` in FVG Duo (`Fvg`); `NativeClosePosition` + `NativeModifySL` in OpenDrive (`OD`). Definitive rejections record the tick; ambiguous retcodes keep the durable-intent path.
- Headless MetaEditor compiles (repo tree copied to a temp `MQL5\Experts\_qfcheck`, removed after): all 10 `.mq5` `Result: 0 errors, 0 warnings`.
- `EA_Standards/QUOTE_FRESHNESS_STANDARD.md` §5 status table updated to pass 55 with per-EA helper names.
- **Not deployed**: VPS `Experts` binaries on 26899211/26899008 still predate this gate; deploy + EA reload needs owner approval. No closed-market log evidence for these builds yet (compiled only).
- Equipment note: NQ Precision Bot's `.mq5` name contains spaces, so MetaEditor wrote no readable compile log for the original path; re-compiled an identical copy as `NQPrecisionBotCheck.mq5` and it returned `0 errors, 0 warnings`.

## 2026-12-26 (00:45 local) — EA standards + research tree landed; 26899008 retirement armed; daily_check retargeted to 26899211

- **Committed `fa6ce45`** (verified in this session): `strategies/mt5/EA_Standards/` (clock, news, panel, hygiene, new `QUOTE_FRESHNESS_STANDARD.md`), `research/` (engine, tests, parity-kit, parity evidence, `journal/runs.jsonl.gz`, `data_index.json`, `LIVE_REVIEW_QUEUE.json`, `test_parity.py`, README), `data/DATA-04/scripts/mt5/ExportUSTEC.mq5` + ini, `MT5_Strategy_Architecture_Standard.md` / `NT8_...` beside the strategies, `AGENTS.md` §7 repointed to `research/`, `.gitattributes` `*.gz binary`. `research/tests/test_engine.py` printed `PASS (0 failure(s))` and `research/test_parity.py` ran 4 tests OK before commit.
- **CI narrowed**: `build-equity-reports.yml` push paths now exclude `strategies/mt5/**/*.md`, `strategies/mt5/EA_Standards/**`, `strategies/mt5/**/docs/**`, so doc-only pushes no longer trigger the 180-minute rebuild.
- **Source tree trimmed**: `Documents\Portfolio\Strategies\Building & Testing\templates\{docs,mt5/EA_Standards,parity}` deleted (migrated/superseded); its `README.md` links repointed to `research/test_parity.py`. `Python/` and data folders stay there for now.
- **26899008 retirement armed**: VPS task `MT5-Retire-26899008` fires 2026-12-27 22:55 local (UTC+1); one-shot `C:\ProgramData\mt5-automation\retire-26899008.ps1` (sha `a71a7bbe47723ff9`) flattens via BookAudit `RCTFLATTEN 26899008`, patches the launcher, stops the Five Percent terminal, clears Experts, writes `retire-26899008.report.txt`, unregisters itself. Closed-market test of `RCTFLATTEN 26899008` earlier: `FAILED_CLOSE ... no_live_quote`, 21 `FAILED_REMOVE ... no_live_quote`, no state change.
- **BookAudit v1.20 on 26899211** (chart09, expert BookAudit, `PurgeKeepMagics=647900-647920`); audit CSV fresh; balance 5077.38 / equity 5071.23, positions 2 (`655135405` NAS100 0.02 magic 909150, `655206143` EURJPY 0.07 magic 760102), 0 pendings.
- **`daily_check.py` retargeted** to terminal `D0E8209F77C8CF37AD8BF550E51FF075` / `C:\Program Files\MetaTrader 5` / account `26899211`; symbol-aware `MAGIC_SYMBOLS` + Gold ladder `647900..647920`; start-log marker now `started for MetaQuotes Ltd.`; run printed `OK  no findings`. Stale `daily_check_state.json` deleted.
- **Not done (next)**: fresh-quote gate for the remaining Index Book EAs (VaultBreak, OBR, NQPrecisionBot, OpeningShockContinuation, SigmaBreakout, FlashTriggerORB, NoiseBandMomentum, FVG Duo, VWAPPullback) per `QUOTE_FRESHNESS_STANDARD.md` §5; `purge_stale.py` docstring constants still mention the old terminal.
- **Untouched on purpose**: `analysis/build_live_and_prop_reports.py` carries a 4-line uncommitted edit from another session and was left out of `fa6ce45`.

## 2026-12-25 (15:55 local) — Log audit after check: GotobiFix close flood, Gold_X9 DD latch, Moneta clean

- **26899008 (main live 5ers book) — GotobiFix close retry flood since 01:55:01 server (fix_0955, Christmas closed).** Both positions due for fix close: `655206446` USDJPY 0.07 @161.873 and `655206536` EURJPY 0.07 @173.344. MQL5 log `20261225.log` at 15:50: 25,297,500 B, **99,600 `GF_CLOSE_RETRY ... retcode=10018 detail=Market closed`** lines; terminal journal `logs\20261225.log` 45,982,032 B, 99,600 `failed market sell 0.07 ... [Market closed]` + 99,600 attempts. Normal days 6–18 KB. Still retrying at last read. Disk free 16.7 GB (safe). Positions remain open; expected to close on first quotes after FX reopen (~Sun 23:00 local). Environmental (market holiday), not a loss/breach. **Do not touch terminal.**
- **26899211 — GotobiFix close guard active.** 11:25:39 close attempt failed `[Request rejected due to absence of network connection]` during a network drop; terminal re-authorized 11:25:42 (`Access Server UK2`); since then `GF_CLOSE_UNRESOLVED position=655206143 awaiting proof of prior close request; NO duplicate sent` about once per minute. Position 655206143 EURJPY 0.07 @173.346 still open (same market-closed holding). Guard working; no flood there.
- **26899211 — Gold_X9 total-DD latch tripped 12-23 14:46:58.** `[X9_DD] TOTAL DD BREACH: Drop 4.02% >= Max 4.00% | RefBasis=5291.23 -> Current=5078.34 | LatchedID=0`; chart01 inputs `MaxDailyDDPercent=2.0, MaxTotalDDPercent=4.0, DDAction=0` (`DD_ACTION_NO_NEW_TRADES`), `InpTotalDDResetID=0`. Consequence: X9 pendings cancelled and **no new Gold_X9 entries since** (0 `Placed` 12-24/12-25); lock persists across restarts until owner bumps `InpTotalDDResetID`. Other tools/EAs on 26899211 still trading (TokyoCoil 0.13 USDJPY 12-24, FVG_Duo 0.02 NAS100, GotobiFix EURJPY 0.07). Self-guard, not a The5ers rule breach (eval 5% static step loss; balance ~5077 vs 5000 start). **Owner decision: re-arm or leave latched.**
- 26899211 12-23 14:46:38–39 one-off: 3× `failed sell stop 0.01 XAUUSD at 3585.21 sl: 3656.96 tp: 3560.10 [Invalid price]` before the DD breach. Benign.
- 26899008 / 811057: no other error lines 12-22..25; 811057 Moneta 12-25 logs 542 B journal / 1.5 KB MQL5, only network scans at 04:18/10:18, 0 errors. `157.180.99.120` (Hetzner Helsinki) logins are the known non-VPS machine from 12-07 report.
- Correction: earlier 15:15 entry "20261225 logs 0 bytes" was wrong path/stat; AppData logs were already large.
- Parity plan (answer to owner): SOP weekly parity still runs after NY close tonight (~23:00 local), not conditional on suspicion. Call out in report: GotobiFix fix-close deferred to market reopen (environmental class) on 26899008/26899211; 26899211 X9 DD latch (26899211 not part of main parity per week3 report). No ad-hoc replay needed for these.
- No VPS change, no edit to sets/charts. Next: owner decisions on (a) 26899211 `InpTotalDDResetID` re-arm, (b) whether to silence 26899008 GotobiFix close loop before reopen, (c) stale `daily_check.py` expectations; wait Moneta session reply; run weekly parity after NY close.

## 2026-12-25 (15:15 local) — Mid-weekly VPS/terminal check (read-only)

- VPS `77.90.8.38` local 15:06–15:15 +01. All three terminals up and Responding: `10CE…` 26899008 pid 2336 (since 12-21 13:16:34, TCP est 212.117.171.21), `D0E8…` 26899211 pid 5232 (since 12-21 13:24:09, TCP est 212.117.171.20), `D7B0…` 811057 pid 4588 (since 12-21 09:41:11, TCP est 166.117.11.250). `MT5-Start-Terminals` Ready, last run 12-21 22:55:55 result 0; no FTM process.
- Journals active 2026-12-22..24 for all 3; 0 error lines in 20261224 logs; 20261225 logs 0 bytes at check time.
- 26899008 `book_audit.csv` 15:10–15:15: balance **5064.80**, equity **5065.78**, margin 483.20, free 4581.60; 2 positions (USDJPY 0.07 @161.873 +3.54; EURJPY 0.07 @173.344 −1.21, both GotobiFix `GF L 20261225`); 21 pending XAUUSD.
- **`daily_check.py --quiet` rc=2 (findings, not a blow-up):**
  - 11 stale armed XAUUSD pending orders with magic **647901–647909 / comments X9S1–X9S9** (tickets 653407941–653407963) — outside live Gold_X9 range. Live `chart01` is `Gold_X9` v6.4 **InpMagic=760101** (initialized 12-21 13:17:46); `chart08` BookAudit `PurgeKeepMagics=760101-760121`. Not purged (needs owner approval via `book_command.txt`).
  - "sleeve(s) not attached: Gold_X9_v6_3" = **stale script** (live expert name is `Gold_X9`; attached list: BookAudit, FlashTriggerORB, Gold_X9, GotobiFix, OpenDrive, OvernightBiasRangeBreakout, TokyoCoil). Not edited this turn.
- 26899211: last Gold_X9 `[LOT_AUDIT]` 2026-12-24 19:00:01 **Bal=5077.38 USD**; 0 error lines in 20261224. 811057 Moneta: last journal 12-24 22:19:01, order **#11749157 sell stop 0.02 XAUUSD @3570.22 sl 3586.17 tp 3457.82** placed 12-24 00:00:01; balance/equity not in logs → **unverified**. Moneta session `ses_d6cbba864ffeSBBfdLkKeUmIt7` prompted (delivered) to check its terminal.
- No VPS changes, no restart, no set changes. Next: weekly parity trigger after Friday 2026-12-25 NY close (post-rollover ~23:00 local); owner decide on purging 11 stale XAUUSD pendings + updating `daily_check.py`; wait Moneta session reply.

## 2026-12-25 — Contract-spec gate published

- Committed as `3ffa199` and pushed to `origin/main`; `HEAD == origin/main` verified.
- Rebase preserved newer `origin/main` commit `fc3d07d` and unrelated unstaged edit in `analysis/build_live_and_prop_reports.py`. That unrelated edit remains uncommitted.
- Mid-week VPS/terminal check and Moneta session check have not run in this turn.
- Next: run read-only mid-week state check; prompt Moneta session `ses_d6cbba864ffeSBBfdLkKeUmIt7` to check account 811057 terminal.

## 2026-12-22 — Mandatory per-asset contract spec check before book sizing and deployment

- `research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md`: verified target execution specs for every planned asset per firm/product/stage, server and account before Stage 5b sizing. Compare fresh target-account evidence with the sizing spec before deploy/rearm; missing, stale or mismatched evidence blocks release.
- Linked from Stage 5b SOP, live preflight, both runlog templates, prop-firm methodology, relevant book/deployment records, and generated deployment sheets. Local `Deplotments/AGENTS.md` also points to it. Prior deployment evidence is not retroactively certified.
- Verified: 33 checklist links resolve, 72 set-folder files in sync (only 8 Markdown outputs changed), sizing guard self-check passes, both generators compile. No live spec capture, account access, deployment, or VPS changes this session.
- Next: capture one verified checklist row per asset on the target account before approving the next book or deployment. This is an operator gate, not a live runtime interlock.

## 2026-12-21 (23:40) — structural sizing guard: spec-derived contract multiplier + worst-trade ceiling

- `analysis/build_set_files.py`: removed the hand-typed `ftm_unit_scale` dict. The multiplier now comes
  from `reports/prop-firms/<firm>/reports/symbol_specs.json` via `firm_specs()` / `spec_scale()`
  (deployed `contract` / `ledger_contract`), and `build_firm()` refuses to build when the deployed
  symbol has no spec (`SystemExit`, not an assumed 1x).
- New `check_sleeve_risk()`: per stage, worst measured losing trade per sleeve (`native_pnl/quantity`,
  ledger) × spec scale × deployed lots must stay under the firm's daily limit from
  `account_rules.json` (`daily_loss_usd` / `funded_daily_pause_usd`); single sleeve and book sum both
  checked, `SystemExit` on breach. The 2026-12-21 0.09-lot FTM book fails it (Flash ORB USD 478.69 vs
  USD 200); the fixed 0.01-lot book passes.
- Captured specs (verified this session, from live journals): FTM `US100 contract=20`, minlot 0.01;
  Moneta `USTEC contract=1`, minlot 0.10; The5ers `USTEC contract=1`. XAUUSD/EURJPY/USDJPY entries are
  marked `verified: false` (assumed standard contracts, no `*_SPEC` line captured yet).
- Evidence this session: `py_compile` exit 0; generator rc 0 into a temp dir; output byte-identical to
  `set-files/` (15 dirs, 0 diffs); `sync_set_files.py --check` = 72 files in sync;
  `analysis/test_set_file_guard.py` prints `test_set_file_guard OK`.
- Temp dirs `setchk_*` removed. VPS untouched (still awaiting owner approval for the FTM set copy).

## 2026-12-21 (23:05) — FTM 386370 closed; terminal removed from the VPS automation

- Account **386370 is dead** — daily drawdown breached by the one over-sized US100 trade. Owner
  confirmed. Written up in
  `reports/prop-firms/FundedTraderMarkets-5K-2Step/live/2026-12-21-386370-account-closed.md`
  (lockout sequence, removal record, why the contract-20 fix is still not enough for this firm).
  `2026-12-20-ops-plan.md` header now carries a CLOSED banner.
- Lockout evidence, verified from the journals this session: `AutoTrading disabled by server` at
  **15:45:00.180** (5 min after the loss closed at 15:39:49) and again 16:15:01, then
  `authorization … failed (Invalid account)` at 16:30:44, last journal write 16:33:08. The
  `INIT_FAIL … account is not a hedging account` spam from 16:31 is downstream of the failed login,
  not a real account-type change.
- VPS automation cleaned (verified): FTM target line removed from
  `C:\ProgramData\mt5-automation\start-terminals.ps1` (11235 B, SHA256
  `F1083A29D5405CDD6CEC3D900FEC46135CE7492063742868A7FEA5B39BCA34CA`, parse errors 0);
  live FTM terminal pid 5032 killed; **WMI relaunch loop proven not to restart it** — the stop
  subscription fired, launcher ran 22:55:46, only the other three came back. `ftm-login.ini`,
  `start-ftm.ps1`, `start-ftm.log` deleted. No task or WMI consumer referenced FTM.
  Local mirror `Deplotments\vps_automation\start-terminals.ps1` synced to the same hash
  (pre-change copies kept as `.bak-2225-preftm` on both sides).
- Still launching: 26899211, 811057, 26899008 (parked, password missing). Re-verified after the
  change: 4 services Stopped/Disabled, power Balanced, three `terminal64` BelowNormal,
  `MT5-Start-Terminals` `Last Result: 0`.
- Do **not** re-buy an FTM $5k account for this book: at the 0.01-lot floor the residual worst trade
  is Flash ORB USD 81.38 / Open Drive USD 56.28, both over the USD 50 Shield trigger.
- UNVERIFIED: 386370 final balance/equity and the broker's breach text — terminal cannot authorise,
  `.dat` encrypted, journal never prints balance. Needs the FTM dashboard.

## 2026-12-21 (21:45) — FTM US100 contract-size fix committed

- `analysis/build_set_files.py` `unit_for()`/`unit_scale` + the regenerated FTM sets are now committed and pushed: `d773ef6` (27 files). `sync_set_files.py --check` = 72 files in sync.
- VPS `...\MQL5\Presets\FundedTraderMarkets-5K-2Step\*` still holds the old 20x fixed-lot files; copy needs owner approval (FTM 386370 is `Invalid account`).

## 2026-12-21 (21:30) — FTM 386370 US100 blow-up: contract-size error, report written, sets fixed

- Verdict written to `reports/prop-firms/FundedTraderMarkets-5K-2Step/live/2026-12-21-us100-contract-size-blowup.md`:
  mismatch class **EA logic / set-file contract-size**, not fill-price, not environmental. Open Drive
  buy 0.09 US100 27983.70 → sell 27842.60 (−141.10 pts) = **−USD 253.98** in 4 m 45 s at 15:35–15:39
  (deals #26343172 / #26347428). FTM `US100` = tick 0.01, tickvalue 0.20, **contract 20** (USD 20/pt/lot);
  the ledger index unit is MT5 `USTEC`, contract 1 (USD 1/pt/lot). So 0.09 lots carried 20× the risk:
  1R USD 68.29 modelled 3.41, stop risk USD 244.85, deployed book 1R USD 214.21 = 4.28% of USD 5,000
  against a USD 25.00 target (0.583%). Daily USD 200, static USD 500 and Shield USD 50 all fail at that size.
- `Risk: 0.00%` in the EA line is not a bug (`UseFixedLots && FixedLots>0` → `appliedRiskPct=0.0`,
  `ExecutionRuntime.mqh` 1671–1676). Gold 0.01 / GotobiFix 0.03 / Tokyo Coil 0.02 were contract-neutral.
- Verified this session (read-only, no VPS change): only FTM serves the index at contract 20 —
  811057 Moneta `USTEC contract=1.000000`, 26899211 `contract=1.000000`, 26899008 `NAS100 contract=1.000000`.
  No other live account was exposed.
- Fix present in the working tree (other session's, **uncommitted**): `analysis/build_set_files.py`
  `unit_for()` + `unit_scale={"Flash ORB":20,"Open Drive":20,"Overnight Bias ORB":20}` and regenerated
  FTM sets Phase-1/Phase-2/Funded → index sleeves 0.01 lot, book 1R USD 52.32 (1.05%). I did not write it.
  Verified it: `py_compile` exit 0, and a fresh build into a temp dir is byte-identical to
  `set-files/FundedTraderMarkets-5K-2Step/**` (72 files, 0 differing). Deploy to the VPS Presets folder
  still needs owner approval; nothing on the VPS changed.
- Residual measured on the ledger at the 0.01-lot floor: worst single losing trade Flash ORB −USD 81.38,
  Open Drive −USD 56.28, OBR −USD 25.66 — Flash ORB and Open Drive can still exceed the USD 50 Shield
  trigger. Owner decision whether to drop them from the FTM book.
- UNVERIFIED: 386370 final balance/equity and the broker's breach reason. Terminal stopped authorising
  at 16:30:44 `Invalid account`; `.dat` exports are encrypted; the journal never prints balance.
  Server-side `AutoTrading disabled by server` starts 15:45:00. Needs the broker dashboard or a statement export.
- Flag for owner: `Deplotments\VPS-ACCESS.md` line 20 says FivePercent **26899008 PARKED 2026-12-21 07:31**
  — falsified. The terminal is running and trading (authorized 13:17:41, deals to 15:47 incl.
  `deal #458316147 buy 0.19 NAS100 at 27943.74`). Not edited, awaiting the owner's intent.
- Committed the report only; left the other session's 27 dirty files alone.

## 2026-12-21 — weekly SOP moved into repo; raw terminal trade exports committed as portfolio proof

- Repo is private. `WEEKLY-LIVE-PARITY-SOP.md` (v1.1) now lives at the repo root; the local
  `Deplotments\Trades\WEEKLY-LIVE-PARITY-SOP.md` is a pointer stub only. Iron rule 7/7a rewritten:
  raw terminal exports (`deals_*.dat`, `history_*.dat`, `book_audit.csv`, statement export) are the
  portfolio proof and are committed; live-vs-tester parity is forward-test verification only.
- New `live-evidence/` tree: `live-evidence/The5ers-20K-Bootcamp/` with 5 captures
  (`week1-20261206`, `week2-20261214`, `week3-20261215`, `week3-20261218`, `week3-20261219`),
  30 files, 1.38 MB — raw `.dat` pairs for 26899008 and 26899211, `book_audit.csv`,
  round-trips JSON, `capture-manifest.json`, `Week1.xlsx` + week-1 audit note.
- `README.md` and `REPO-SESSION.md` point at the SOP and `live-evidence/`; `VPS-ACCESS.md` and
  `vps_automation/` stay local.
- Verified: files copied byte-for-byte from the local evidence dirs; `git diff --cached --stat`
  34 files, 2,504 insertions.

## 2026-12-21 — machine-local paths removed from repo docs/code (sanitize pass)

- `analysis/build_set_files.py`: `DEFAULT_OUT` is now `<repo>/set-files` (pass a dir as argv[1] to
  write elsewhere); docstring updated. `analysis/sync_set_files.py`: repo copy always written,
  machine-local copy only via `PROP_SET_FILES_DIR` or `--out`. Both `py_compile` clean; `DESTINATIONS`
  prints repo path, and appends `PROP_SET_FILES_DIR` when set.
- `REPO-SESSION.md`: clone path, MT5 data dir, Set-Files dir and Python path are placeholders; new
  rule bullet that the live-parity SOP, `VPS-ACCESS.md` and `vps_automation/` stay local and repo docs
  name them by role.
- `README.md`, `analysis/README.md`, Moneta + FTM `2026-12-20-ops-plan.md`, FTM `README.md`,
  The5ers week1/week3 parity reports, `strategies/mt5/AI-HANDOFF.md`: absolute local paths replaced
  by role names.
- Commits: `e62cc55` (main pass) and this handoff commit, pushed to `origin/main`; rebased over the
  FTM report commit `710bc6d` and the equity-report bot refresh. Untracked scratch scripts
  `analysis/_*.py` and `AI-HANDOFF.md` history entries still carry old local paths (not rewritten).
- Answer to owner question: making the repo private does not remove the need — secrets/IDs stay out
  of git history regardless, and a private repo can be widened later.

## 2026-12-21 — cold-start proof on VPS; data root moved to install-root portable mode (pass 53)

- Terminals now use their install-root (portable) data dirs (`C:\Program Files\...`) after the
  AppData trees were synced there by the other interface; `start-terminals.ps1` passes `/config:`
  for all four. Pass-52 binaries verified in each install root.
- Cold-start proof (VPS journals): Moneta 811057 authorized 07:02:58.366 hedging, Gold_X9 `[INIT]`
  07:03:02, OBR ready `Lots 0.4000` 07:03:42, 0 EA BLOCK; FivePercent 26899211 authorized
  07:13:37.769 hedging, `GF_INIT`, `TC_INIT_CHECK connected=1`, OBR ready `Lots 0.1200` 07:13:48,
  0 EA BLOCK; FTM 386370 hedging 07:13:09.878, `GF_INIT` x2, `TC_INIT_CHECK`, FlashTriggerORB
  and OBR ready `Lots 0.0500`, 0 EA BLOCK.
- Blocked: FivePercent 26899008 never authorizes (no valid credential; 26899211's password fails
  `Invalid account`); guards wait ~60 s then refuse as designed. Owner must supply the 26899008
  password for `C:\ProgramData\mt5-automation\5ers_26899008.ini`, then restart 10CE. Details:
  `strategies/mt5/AI-HANDOFF.md` pass 53.

## 2026-12-21 — MT5 cold-start hedging guard fixed across remaining init paths (pass 52)

- Fixed the remaining init-time `ACCOUNT_MARGIN_MODE` guards (8 EAs: TokyoCoil, VaultBreak,
  NQPrecisionBot, OpeningShockContinuation, SigmaBreakout, FlashTriggerORB, VWAPPullback,
  GotobiFix) with the 60 s `TERMINAL_CONNECTED`/`ACCOUNT_LOGIN` wait already used by Gold_X9/OBR;
  compiled 0 errors, 0 warnings, deployed binaries to VPS terminal trees where installed.
- Updated EA standard (`MT5_Strategy_Architecture_Standard.md` §1 + failure-mode §6) and
  `Experts/AGENTS.md` §2/§10. Details: `strategies/mt5/AI-HANDOFF.md` pass 52.

## 2026-12-20 (later 5) — The5ers funded book switched on owner approval: Gold X9 (Low) 0.02 + OBR + GotobiFix EURJPY + Tokyo Coil

- Owner approved the recommended funded book: **Gold X9 (Low) 0.02 + Overnight Bias ORB 0.49 + GotobiFix EURJPY 0.28 + Tokyo Coil 0.17** (Flash ORB dropped). Book 1R USD 107.25, first payout 97.0%, funded breach 0.14%, median 103 days, expected first payout USD 265.
- `analysis/analyze_the5ers_sizing.py`: `FUNDED_APPROVED_BOOK` + `FUNDED_APPROVED_LOTS`; plan_switch, the stage schedule row for $20,000 and the stage_sizing.md narrative now use it (re-run exit 0; CRLF-only CSV churn reverted). funded_gold_books.csv first row relabelled "no-gold 4 (previous book)".
- `analysis/build_set_files.py`: The5ers Funded pulls the same constants; `stage_alloc` supports explicit per-sleeve lots; The5ers notes rewritten. `set-files/The5ers-20K-Bootcamp/Funded` now `01. Gold X9 Low.set` (0.02), `02. Overnight Bias ORB.set` (0.49), `03. GotobiFix EURJPY.set` (0.28), `04. Tokyo Coil.set` (0.17); magics 760401-760404 in that order. `set-files/The5ers-20K-Bootcamp/{README,DEPLOY-VPS}.md` and `set-files/README.md` regenerated; same files published to `C:/Users/Administrator/Documents/Portfolio/Set-Files` and copied to the VPS set folder `MQL5\Experts\Set-Files\The5ers-20K-Bootcamp` (all 31 files sha256-matched).
- This commit also carries earlier uncommitted hunks in `build_set_files.py` from the other session (chart-template section in DEPLOY-VPS, Moneta funded notes, `Gold_X9` exe stem). Moneta/FTM regenerated set folders were NOT published from this session.
- Live account 26899008 is still Phase-1 evaluation, so the VPS chart profile was left untouched (no EA swap, no restart). Funded sets take over at the switch.
- `reports/prop-firms/The5ers-20K-Bootcamp/README.md` status line + funded plan paragraph updated; decision note records the approval.

## 2026-12-20 (later 4) — The5ers funded: Gold X9 decision note; funded-book table in stage_sizing; rules re-verified

- New `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-20-gold-x9-funded-decision.md` (read-only analysis; no set/VPS change).
- Funded book comparison at the deployed fixed-dollar funded sizing ($30/sleeve = 0.15% of $20k, whole 0.01 lots; eval seven-sleeve 0.15% seed+91, funded seed+1): deployed no-gold 4 = 96.1% payout / 1.77% funded breach / 110 d; gold 0.01+OBR+Gotobi+Tokyo = 96.9% / 0.08% / 106 d; gold 0.02 = 97.0% / 0.14% / 103 d; gold 0.03 = 96.9% / 0.76% / 101 d; gold+Flash books 2.41% breach (worse than deployed). 7-seed robustness same ordering. Verified this session.
- `analysis/analyze_the5ers_sizing.py`: new "Gold X9 in the funded book (fixed dollars, deployed lots)" section + `reports/.../funded_gold_books.csv`; `stage_sizing.md` regenerated (exit 0). The old "drop Gold X9 from the funded book" bullet now scoped to the percentage sweep.
- `reports/.../account_rules.json` refreshed from primary The5ers pages (2026-12-20): leverage **1:30 all accounts** (was 1:25 metals); 3% daily pause = 3% of the higher of balance or equity at 00:00, closes open trades, next-day resume (pause, not breach); 4% equity stop-out floor $19,200 while profits kept.
- Recommendation (not applied, owner decision): funded book Gold X9 (Low) 0.02 + OBR 0.49 + GotobiFix EURJPY 0.28 + Tokyo Coil 0.17, drop Flash ORB. Ratings 8/8/6/7.

## 2026-12-20 (later 3) — DATA-04 IC-only seam/coverage evidence + raw .hcc hash manifest (read-only; rebuild not executed)

- Admin ruling withheld rebuild pending DE40/USDJPY seam evidence and restricted MetaQuotes to earlier dates only (never a tail). Read-only fresh decode of MT5 `.hcc` caches (ICMarketsSC-Demo + MetaQuotes-Demo) shows IC Markets starts earlier than MetaQuotes for every symbol or at the same instant (DE40), so no cross-provider seam exists in any of the six planned canonicals; MetaQuotes prefix yields nothing.
- Evidence doc: `data/DATA-04/reports/DATA-04-IC-ONLY-REBUILD-EVIDENCE-2026-12-20.md` (sections: fresh coverage, no-seam conclusion, IC internal sparse→dense transitions 2016→2017-01-02 18:00 NY for XAUUSD/USTEC/DE40 and 1998→1999-01-04 for JPY pairs with zero overlap, 2016 ~22 bars/day not M1, pre-1998 row exclusion, 2026 CopyRates cross-check and live-vs-VSS snapshot decode equality, terminal spec table, planned outcome).
- Hash manifest: `data/DATA-04/reports/DATA-04-RAW-HCC-HASHES-2026-12-20.json` (257 raw `.hcc` files, 4,846,950,816 bytes, per-file SHA-256; nothing modified/deleted).
- Committed/pushed: `d0e6b32` on `EricOsas/Portfolio-Research` main, merged with origin/main bot refresh at `cd14f5e` (`HEAD == origin/main`). Unrelated modified `analysis/` + `reports/normalized-live` files in the worktree were left untouched.
- Open blockers awaiting admin: (1) green light to rebuild/verify/prune; (2) sparse-region handling (keep and label vs start at first dense bar); (3) whether pre-1998 daily rows stay excluded.
- Existing scripts untouched in this pass; `data04_verify.py` already carries finite/non-positive OHLC checks from the earlier audit; `README_DATA.md` stale FDAX numbers remain for the audit-fix batch.

## 2026-12-20 (later 2) — removed stray stock MT5 Experts folders from working tree

- `strategies/mt5/Advisors` (8), `Examples` (34), `Free Robots` (56) deleted from the working tree. They were **untracked and never committed**: `git log --all -- strategies/mt5/Advisors|Examples|Free Robots` empty, not in `git ls-tree -r origin/main`, and absent from the terminal `MQL5\Experts` mirror source (`D0E8209F77C8CF37AD8BF550E51FF075`) — so they were never pushed.
- Added them to `.gitignore` (`e835726`) so a stray copy cannot be staged again. Tree clean, `origin/main...HEAD` = `0 0`.

## 2026-12-20 (later) — prop-firm README statuses: Moneta live-not-deployed, week labels fixed

- Moneta $10k 2-Phase Standard account purchased 2026-12-20 (owner; no trades deployed yet). `analysis/build_live_and_prop_reports.py` write_readmes: Moneta status note + `reports/prop-firms/README.md` table row now say **live**, purchased 2026-12-20, not yet deployed.
- The5ers live-note link labels now derived from the filename `weekN-...` (week 2 and week 3 were both labelled "Week 1 live vs backtest"); live notes are enumerated for any firm that has `live/*.md`, not just The5ers.
- The5ers status cites captured live chart inputs (2026-12-19, `week3-evidence-20261219/parsed-chart-inputs.json`): RiskMoney 7.19 / 7.34 / 6.67 = 0.144-0.147% of the $5,000 Step-1 balance, so the 0.15%/sleeve dial is confirmed live; 0.30% is the retired pack only.
- Evidence: `py_compile` OK on the generator; the three generated READMEs hand-updated to match what the generator now emits; full Monte Carlo rebuild not run locally (CI rebuild fires on this `analysis/*.py` push). Commit `3fd5bd2`, pushed after rebase on bot `bfe1d14`.
- Two new prop accounts have their own sessions (Moneta, Funded Trader Markets) with briefs in `Documents\Portfolio\Deplotments\prop-firm-briefs\`.

## 2026-12-20 — DATA-04 read-only audit/reconciliation pass (admin follow-up; files updated, datasets frozen)

- Portfolio-Research main after push: `34a2763e621cfe9c4acd65d7952dd8fd1eabb9a6` (commit only docs/scripts under `data/DATA-04/`; 12 canonical CSV rows/sha/bytes identical to previous committed manifest, confirmed by diff; no dataset/cache/NT8 file modified, no terminal launched, no backtest, no EdgeOS commit/deploy).
- Scripts: `data04_verify.py` hardened (non-finite/non-positive OHLC, high/low bounds, integer volume, duplicate timestamps, malformed rows; vectorized chunk scan, `--jobs` parallel) and rerun clean over all 12 datasets; `data04_overlap.py` now keeps IC per-file parser conflict/anomaly counts; `data04_manifest.py` separates 12 M1 datasets from pre-existing `USTEC_TICKS` (OUT OF SCOPE, built 2026-11-29) and rewrites source-selection rationale (USTEC composite = BLOCKED/unapproved composite candidate; EURJPY/DE40 MQ = owner preference not coverage winner); `marketdata.py` adds streaming `validate_csv`; `build_metaquotes_cfd.py` validates full staged CSV before `os.replace` and writes per-file `.sources.json` audit (not re-run, no rebuild).
- New read-only `data04_provenance.py` + `DATA-04-provenance.json/.md`: source/cache dirs and server identity per CFD dataset; observed price decimals (CFD digits/tick/contract/calc/session = UNKNOWN, binary `symbols-*.dat`, no terminal); NT8 specs read from local `db/NinjaTrader.sqlite` (NQ 20/0.25, GC 100/0.1, FDAX 25/1, 6J 12500000/5e-7); timeframes present (M1 only); clock rules; before/after workspace inventory; raw `.hcc`/`.ncd` hashes (NT8: 4835+5457+5080+2275 `.ncd` files match recorded `.sources.json`, 0 mismatch/missing); per-file read-only `.hcc` re-decode stats (USTEC_ICMarkets 9 conflicts, USDJPY MQ 76 conflicts, others 0; anomalies 0); USTEC seam rows.
- Scope authorization recorded: OpenCode owner message `msg_29009e20e0014e3Z6zgTlTgVl2` (2026-12-19T20:41:38Z) item 5 authorizes NQ, 6J, FDAX, GC NT8 extraction; issue #56 body still says separate expansion (owner to update issue text).
- Limitations: CFD specs UNKNOWN; no earlier raw `.hcc` hash snapshot existed to compare; repo `test_marketdata.py` pre-existing import error (`build_nq_continuous_native`); admin ChatGPT thread (14) report sent, reply not yet received when this entry was written.
- Next: wait for admin review; owner decision on USTEC (keep IC-only vs composite); DATA-04 not complete; persistent ingestion design-only.

## 2026-12-20 — DATA-04 local completion mirrored to data/DATA-04

- Mirrored `engine` builder/verifier/overlap scripts and DATA-04 reports from
  `Building & Testing\engine` into `data/DATA-04/{scripts,reports}` (no large CSVs).
- 12 canonical datasets verified by full re-read, all index rows/SHA match; FDAX rebuilt after
  fixing the zero-OHLC validator hole (5 rows removed, quarantined 6, new sha `d0c599c7115046b7`).
- Key facts: `data/DATA-04/reports/DATA-04-coverage.md`, `DATA-04-overlap.json`.
- Not run: no backtest, no promotion, no EdgeOS ingestion.

# AI handoff — Portfolio-Research

Newest entry first. Only what was verified in this session is recorded here.

## 2026-12-19 - PR #4 merged; CI trigger narrowed to engine inputs

- Merged PR #4 (`docs/full-validation-sop-v2.4-2026-12-17` -> `main`), commit `36f6603`. `research-standard/VALIDATION-SOP-v2.4.md`, MODEL/RUNLOG v2.4 templates, VARIABLE-* and migration manifest now on `main`.
- Narrowed `.github/workflows/build-equity-reports.yml` `push.paths` to engine inputs only: `trades/**`, `analysis/*.py`, `analysis/strategies.json`, `analysis/requirements.txt`, `strategies/mt5/**`, the workflow file itself. Removed the `analysis/**` and `.github/workflows/**` broad patterns.
- Updated `README.md` (CI trigger boundary section), `REPO-SESSION.md`, `analysis/ADDING-A-STRATEGY.md`. No engine code or directory moves: every script resolves paths from `Path(__file__).resolve().parents[1]`, unchanged.
- Verified: workflow YAML parses via PyYAML; `analysis/build_equity_reports.py` AST-parses. Did not run the 180-minute Monte Carlo rebuild (GitHub-only).
- Next: none.

## 2026-12-19 — Experts mirror synced; X9 mirror replaced; v2 panel standard in force

- `analysis/sync_experts.py` mirrored terminal `MQL5\Experts` -> `strategies/mt5`: 34 changed files across all 15 EAs (explanatory tooltips, canonical toggle click contract, X9 v2 panel) plus rebuilt `.ex5`.
- `strategies/mt5/1. X9` deleted and replaced with terminal `1. X9`: `Gold_X9_v6_3.mq5/.ex5` -> `Gold_X9.mq5/.ex5`, `docs/ChartVisuals.mqh`, retained `docs/README.md`.
- Pushed commit `56a5914` to `origin main` (`a09dfe3..56a5914`). Lint `16/16 files PASS`, 0 FAIL, 1 WARN (stale X9 docs copy).
- Not run: no backtest, live deployment, trades, or screenshot audit. Next: visual pixel-scan audit of X9 v2 panel.

## 2026-12-19 — Week 3 closeout (12.16–12.18) replayed and appended

- Captured complete week-3 closeout evidence `Documents\Portfolio\Deplotments\Trades\MT5\Five Percent\acc 1\week3-evidence-20261219` (2026-12-19 06:04 local / 07:04 server, after Friday NY close; 80 files incl. tester reports, `capture-manifest.json`); partial `week3-evidence-20261218` kept labelled.
- Live 12.16–12.18 main 26899008: 17 trips gross +141.53 (12.16 -6.66, 12.17 +114.35, 12.18 +33.84). Final `book_audit.csv` 12.19 06:04 local: balance 5171.13, equity 5171.13, 0 positions, 12 pending XAUUSD. 12.18 OBR `653015474` closed 21:41:08 local @27803.97 (+36.15) after main terminal restored from a restart outage (21:28:57–21:40:41 local).
- Replay (isolated portable, deployed `.ex5` SHA256 matched all 6, Model=0, exact 12.15 main chart inputs): windows `2026.12.16–2026.12.18` and `2026.12.17–2026.12.19` (12.17–12.18 used for GotobiFix 12.18 closes). 12.16 entry minute+dir 6/6, lots 6/6, exits 4/6, sign 6/6; 12.17 entry 6/6, lots 6/6, exits 4/4 closed, sign 4/4 closed; 12.18 entry 7/7, lots 7/7, exits 6/7, sign 6/7. Unique 12.16–12.18 trips 17: entry minute+dir 17/17, lots 17/17, exits 14/17, P&L sign 16/17. Tester 12.16–12.18 total +142.08 vs live gross +141.53.
- Classified mismatches: 12.16 X9 #3 trailing exit 1.5 min apart (generated ticks); 12.16 Flash ORB live exit 24 min earlier than tester (unexplained, `WriteTradeLog=false`); 12.18 OBR exit delayed by VPS terminal restart; 12.18 GotobiFix USDJPY short sign flip from fill-price gap; 12.18 OD/Flash/OBR entry price drift 30/15.5/5.9 pts (live fills 1–3 s after minute open).
- Appended Week 3 closeout to `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-15-week3-live-vs-backtest.md` (Status table updated; SOP path now `Deplotments\Trades\WEEKLY-LIVE-PARITY-SOP.md`); SOP §8 addendum updated. No EA code changed; no deploy/restart. Temp portable tester/helper/VPS cache deleted; no portable MT5 processes.
- Next: next weekly trigger after Friday 12.25 NY close; replay window must include prior-day GotobiFix opens; watch if Flash ORB early exits repeat.

## 2026-12-17 — Research Standard repository entry point established

- Added `research-standard/` as the agent entry point for hypothesis-to-strategy construction, autonomous variable discovery and validation.
- Added the initial variable marketplace and family definitions for entry, stops/targets, trailing/management, filters, session/frequency, risk and execution.
- Agents may add new variable types and templates through stable IDs and reviewed PRs. Validation gates, trial accounting, protected-period rules, data-consumption rules and owner hard constraints remain owner-controlled.
- Updated root README, REPO-SESSION, analysis README and existing-export registration instructions to distinguish new-strategy research from registering an existing export.
- SOP-only files remain outside the existing expensive report-build workflow path filters.
- **Migration limitation:** the full approved Validation SOP v2.4 stage/gate text and exact MODEL/RUNLOG templates are not yet mirrored in this repository. The repository's `research-standard/VALIDATION-SOP.md` explicitly records this; agents must not execute missing gates from memory. Migrate the approved working bundle before treating this repo as the complete SOP source.
- Branch: `docs/research-sop-entrypoint-2026-12-17`. PR pending.

## 2026-12-16 (later) — Week-3 12.15 replay appended; 12.14 exits now matched

- Appended 12.15 replay to `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-15-week3-live-vs-backtest.md` (isolated `/portable` MT5, deployed hashes, exact week-3 chart inputs, history synced through 12.15).
- 12.14 re-run with 12.15 history: entry minute+direction 4/4, lots 3/4 (Tokyo spread model), exits 4/4 matched (GotobiFix exits now reproduce at 12.15 02:55 server), P&L sign 4/4.
- 12.15 live trips (GotobiFix USDJPY short, GotobiFix EURJPY short, TokyoCoil news-flatten, OpenDrive short 15:35 local from VPS journals): entry minute+direction 4/4, lots 3/4 (Tokyo 0.05 vs 0.06), exits 3/4 (Tokyo `NEWS_FLATTEN` inert in tester — `NewsGuardIsTester()`; tester exits 19:00 time), P&L sign 4/4. Live gross +21.82, tester +16.34.
- Research TokyoCoil `647200790` final exit verified: 12.15 18:00:00 local `reason=time` @161.930, gross ≈ +1.43 (config difference, not missed main trade).
- No EA code changed; no deploy/restart. 12.16 replay pending after 12.17. Next: rebuild portable tester, run 12.16 replay, append report, commit/push docs.

## 2026-12-16 — Torch passed to new session based in `Documents\Portfolio\Deplotments`

- Verified this session: `Documents\Strategies` no longer exists; sources under `Documents\Portfolio\Strategies`; SOP/VPS/Trades/automation now under `C:\Users\Administrator\Documents\Portfolio\Deplotments` (`WEEKLY-LIVE-PARITY-SOP.md` 167 lines, `VPS-ACCESS.md`, `vps_read.py`, `vps_automation\`, `Trades\MT5\Five Percent\acc 1\week2-evidence-20261214` and `week3-evidence-20261215`). Repo `main` clean at `30467bd`.
- Verified missing since 2026-12-15: isolated tester `Temp\opencode\mt5-wk2-portable`, `wk3_tools.py`, `wk3_replay_results.json`, and `C:\ProgramData\mt5-deploy-backup-20261215`. Must rebuild portable tester before replay.
- New session continuity brief: `C:\Users\Administrator\Documents\Portfolio\Deplotments\AI-HANDOFF.md` (newest entry 2026-12-16 has full carried-over state, guardrails, key paths, next actions: read-only VPS check, research TokyoCoil `647200790` exit, OBR `OBR_SIGNAL_WAIT`, 12.15 replay now unblocked on 12.16).
- No EA code changed; no live check or deploy performed this session.

## 2026-12-15 — OBR/Flash fixes deployed to both VPS terminals; week-3 partial capture/replay; TokyoCoil research-account config note

- `ac65bfa` (OBR ADX read-before-consume + OnDeinit invalidation; Flash CT-day `SetRange`/entry key) compiled clean and pushed. Deployed all 82 `.ex5/.mq5/.mqh` files to both VPS terminals; SHA256 verified zero mismatches; backup `C:\ProgramData\mt5-deploy-backup-20261215`. Restarted research 15:05 UTC, main 15:07 UTC; all 7 sleeves + BookAudit loaded; main 0 positions, 11 pending, balance 5020.47. Main OBR chart `WriteTradeLog=true`.
- Week-3 partial capture `week3-evidence-20261215` (12.14–12.15 to 15:20 local). Main live 7 trips gross +43.12: Tokyo 2 +13.22, OpenDrive 1 +8.37, Gotobi USDJPY 2 +12.32, Gotobi EURJPY 2 +9.21; X9/OBR/Flash 0. Report `2026-12-15-week3-live-vs-backtest.md`.
- TokyoCoil research `26899211` still long `647200790` (0.11 @161.909) while main flat: main took `647200786` (0.06 @161.909) and closed 14:25 local `NEWS_FLATTEN`; research chart has `News_Flatten_Before=false` (main true), `RiskPct=0.25`, `MagicC1=26093001`. Config difference, not missed main trade.
- Tester replay 12.14 only: MT5 tester history sync caps at last completed day (12.14); `ToDate=2026.12.16` still ran 12.14 only; `FromDate=2026.12.15` returned `set mode to math calculations or adjust testing dates`. 12.14 parity: 4/4 entry minute+direction, 3/4 lots, 2/4 exits (Gotobi truncated at 23:59:58 end-of-test), P&L sign 4/4. 12.15 replay pending after 12.16.
- Updated week-2 report with post-fix/deploy section; SOP addendum §8. Next action: after 12.16 run 12.15 replay and append week-3 report; watch main OBR log for `OBR_SIGNAL_WAIT`/first post-fix trade.

## 2026-12-15 — Week-2 tester parity produced; 3fb4eb6 presentation-only; Flash restart/UTC-date hazard; weekly parity SOP

- Updated `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-14-week2-live-vs-backtest.md` with the isolated `/portable` MT5 replay of 2026.12.07–12.12 (Model=0, exact week-2 chart `.chr` inputs, VPS-deployed X9/GotobiFix binaries) and per-trade parity. Result: live 21 trips vs tester 22; strict entry-minute+direction 19/21 (90.5%, below 95% Stage 7 gate), direction 20/21, exact size 18/21, exit matched 20/21, P&L sign 20/21. Classes: Tokyo lot drift from tester spread model (0.028 vs live 0.003; lots 0.04/0.05 vs 0.05/0.06 and 12.09 entry 06:28:38 vs 06:31:01 server); generated-tick price/trail on X9 (`+44.28` tester vs `+27.36` live, stop-price fills vs live gaps), Gotobi, OD, OBR; Flash 12.08 state/restart hazard; OBR Friday main-only skip.
- Verified `git diff 3fb4eb6^ 3fb4eb6` for the seven sleeves: presentation/test-harness only (Flash `StrategyEngine` comments/encoding + tester-only panel repaint in `ExecutionRuntime`; OpenDrive indicator attach moved to `ODEnsureIndicators`; OBR fixture state-key hash; FVG Duo dashboard init; ChartVisuals/X9 panel). No order, sizing, stop or gate logic changed.
- Flash 12.08 divergence root cause: live restarted at 01:39/01:54 local 12.08 (after UTC midnight, still CT day 12.07); `SetRange()` derives the target from the UTC date of `now`, so the 12.07 target was lost. Tester (no restarts) kept it, took the 05:45 server overnight buy, consumed UTC date 12.08 in `flashLastEntryUTCDate`, then skipped live's 22:15 server entry (logged `FLASH LATE_BREAK_IGNORED`). Code hazard identified; NOT fixed.
- OBR Friday tester (current on-disk build) buy 17:30 server 0.12 @26158.59 → 22:30 server @26242.32 +10.05, matches backup `26899211` order `#646286292` (entry 16:30 local = 17:30 server @26159.17, exit 21:30 local = 22:30 server, gross +9.59). Main `26899008` Friday skip still bounded to its pre-10:31 loaded instance; exact gate unproven (`WriteTradeLog=false`, build overwritten).
- Wrote `C:\Users\Administrator\Documents\Strategies\WEEKLY-LIVE-PARITY-SOP.md` v1.0 (autonomous weekly trigger: capture → isolated replay → per-trade compare/classify → report/handoffs → cleanup; read-only live terminals, ask before deploy/restart).
- VPS cleanup verified: deleted shadow copy `{2D2AEE2A-DF5D-4AFE-B21F-2910BCE2138B}` via `vssadmin delete shadows /Shadow=... /Quiet` and removed staging `%LOCALAPPDATA%\Temp\wk2-hist` (176,288,478 bytes); both gone.
- No code/set/binary changed on VPS or repo besides report/handoff/SOP; report and this handoff to be committed/pushed. Next: owner decision on fixing Flash `SetRange()` UTC-date vs CT-day keying (and optionally enabling OBR `WriteTradeLog` on main); run next week via the SOP.

## 2026-12-14 — The5ers week-2 live review (uncommitted); Friday OBR gate open; replay not run

- Added `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-14-week2-live-vs-backtest.md`. Not committed, nothing else in the tree changed.
- Main `26899008` week 2 (12.07–12.11, capture ends 12.11 18:19 server): 21 closed round trips, reconstructed gross −10.16; balance 4993.32 → 4979.57. Sleeves: X9 +27.36, GotobiEUR +9.19, GotobiUSD +2.53, Flash −6.59, OpenDrive −21.78, Tokyo −1.84, OBR −19.03.
- Friday OBR split: backup VPS terminal was on research `26899211` and filled 0.12 (`#646286292`); main's 0.11 fill (`#646286330`) is Flash. Main OBR state: `entries=0 pending=0 blocked=0`; backup: `entries=1 risk=276.10 poslo=646286292`. Both OBR instances loaded before the 10:31:44 recompile and init logs differ (backup prints `CLK_ANCHOR_AUDIT`/`CLK_RESOLVED`; main does not), so the Friday build is not the on-disk source. Gate unproven; `WriteTradeLog=false`.
- Raw capture: `Documents\Portfolio\Trades\MT5\Five Percent\acc 1\week2-evidence-20261214` (temp copy lost on host restart).
- Not done: no week-2 tester replay (temp replay lost, local API initialize −10003); no code, set or VPS change.
- Next: turn on OBR `WriteTradeLog` on main; then run the week-2 replay with the recorded chart inputs.

## 2026-12-06 (night) — X9 drift mirrored and pushed (8b610f3)

**Drift.** `sync_experts.py --check` reported `0 new, 2 changed, 0 removed` - both in
`1. X9`: `Gold_X9_v6_3.mq5` and its rebuild `Gold_X9_v6_3.ex5` (234638 -> 234548 bytes).
Between two checks in the same session the count went 1 -> 2 changed, so the terminal
compiled again mid-turn; the mirror captured the newer pair.

**Change, source side.** One line inside `OnInit()`: `ChartSetInteger(0,CHART_SHOW_GRID,false)`
now runs unconditionally instead of being skipped under `MQL_TESTER`. Chart visual only;
no order, sizing, stop, guard or pending-send code touched.

**Pushed.** `python analysis/sync_experts.py` -> `mirrored 113 files`; commit `8b610f3` on
`main`, pushed `36b8a79..8b610f3`. Post-mirror `--check` prints `in sync: 113 files`, exit 0.
`git rev-list --left-right --count origin/main...HEAD` prints `0 0`.

**Build captured.** `Gold_X9_v6_3.ex5` mtime 2026-12-06 22:19:17 (source 22:18:21); oldest
`.ex5` in the mirrored tree 2026-11-28 15:41, so this is a single-file rebuild on top of the
20:47-20:53 tree, not a full recompile.

**Not done.** No `.ex5` on the VPS changed - nothing was deployed. `1. X9` is owned by
another session: mirrored, not edited. Holdout 2024-01-01..2026-08-31 still frozen.

**Next action.** Owner decides whether the X9 grid-visual build ships to the VPS; otherwise
next repo task is the Tokyo Coil 2026.11.30-12.04 tester replay (no live evidence yet).

## 2026-12-06 (evening) — dedicated repo session; Experts re-synced; VPS access documented

**Repo session.** `REPO-SESSION.md` at the repo root is the brief for a dedicated OpenCode session
that owns every commit and push from now on. `analysis/sync_experts.py` is now the only supported way
to move EA sources terminal -> repo.

**Experts re-synced.** `python analysis/sync_experts.py` reports `in sync: 113 files` after the
20:47-20:53 rebuild. Working tree clean, `origin/main` at `cb6f31b`, 0 ahead / 0 behind.

**VPS access (owner-side, not in this repo).** Host is `77.90.8.38` / HostBrr, Windows Server, MT5
under the authenticated user. RDP 3389 is open, SSH 22 still closed, so OpenSSH Server is not enabled
yet. Local runbook with the enable script, key, firewall rule and the log-reading commands:
`C:\Users\Administrator\Documents\Portfolio\VPS-ACCESS.md`. The agent key was generated here; the
private half never leaves the machine. No credential is recorded in this repo.

**`analysis/sync_set_files.py`.** The brief could not be followed without it: the generator writes
one directory, but `set-files/` and `Documents/Portfolio/Set-Files` both have to stay identical, and
the VPS zip has to be rebuilt from the same manifest. It regenerates into a temp dir, mirrors both
destinations, deletes only files the generator owns (`*.set`, `manifest.csv`, `README.md`,
`DEPLOY-VPS.md`), and rebuilds `The5ers-20K-Bootcamp-VPS.zip` (37 entries, byte-identical on repeat).
`--check` reports drift. 46 files per destination, both in sync.

**Nothing deployed.** No file was copied to the VPS and no terminal was restarted.

## 2026-12-06 (later) — Experts tree mirrored; risk dial moved to 0.15%/sleeve

**Repo now mirrors the compiled tree.** `strategies/mt5` is a byte-exact copy of
`%APPDATA%\MetaQuotes\Terminal\D0E8209F...\MQL5\Experts` as of the 2026-12-06 18:02-19:38
rebuild: 113 files, 18 `.mq5` / 46 `.mqh` / 24 `.md` / 4 `.set` / 2 `.docx` / 1 `.pdf` and the 18
`.ex5` of that build (force-added against the sources-only rule because the VPS is deployed from
this tree). `mt5_mcp_config.txt` stays untracked - it carries the terminal MCP token. Removed the
stale `9. FVG_Duo` spelling and the un-retired `6. SigmaBreakout/ADXPane.mq5`.

**Risk dial: 0.15%/sleeve.** `analysis/build_set_files.py` now sets `T5_EVAL_PCT = 0.15`
(warning: was 0.30), so every stage sizes off 0.15% of its own starting balance. Regenerated and
synced to `set-files/` and `Documents/Portfolio/Set-Files`.

| stage | target/sleeve | plan lots (X9, GE, GU, Flash, Tokyo, OD, OB) | realised book 1R |
|---|---:|---|---:|
| Phase-1 | USD 7.50 | 0.01, 0.07, 0.07, 0.11, 0.04, 0.19, 0.12 | USD 52.78 |
| Phase-2 | USD 15.00 | 0.01, 0.14, 0.14, 0.22, 0.08, 0.39, 0.24 | USD 96.03 |
| Phase-3 | USD 22.50 | 0.02, 0.21, 0.21, 0.34, 0.13, 0.59, 0.36 | USD 151.49 |
| Funded | USD 30.00 | Flash 0.45, GE 0.28, Tokyo 0.17, OB 0.49 | USD 116.86 |

Frontier row: 97.0% reach funded, 3.0% evaluation breach, 96.1% payout, 109-day median
(`reports/prop-firms/The5ers-20K-Bootcamp/reports/cadence_plan.csv`). The retired 0.30% pack was
76.4 / 23.6 / 75.9 / 68. Realised book 1R exceeds or misses target only because Gold X9 sits on
the 0.01-lot floor. In-sample worst day of the Phase-1 book at these lots: **-USD 111.2 = 44.5%**
of the USD 250 static step floor (the retired 0.30% pack: -USD 224.6 = 89.8%). No sleeve sizing,
stop or guard was changed beyond the lot count.

**Deploy sheet.** `build_set_files.py` now also writes `<firm>/DEPLOY-VPS.md` - upload table
(source -> `MQL5\Experts` path for each `.ex5`), per-stage load table (file, symbol, lots, magic,
comment), verify-before-enabling list, daily five-minute check, restart check. It is generated
from the same allocation as the `.set` files, so it cannot drift from them.

**Not done.** No live deployment, no VPS change. Holdout 2024-01-01..2026-08-31 still frozen.
`1. X9` was copied into the repo as part of the mirror and not otherwise touched.

## 2026-12-06 — The5ers week 1: live vs backtest parity (26899008)

**Verified.** Six Phase-1 sleeves replayed in MT5 6380 (`Model=0`, same `.set`, 2026.11.30-12.04,
deposit 5000). 25 live trades, 27 test trades, **25/25 live trades reproduced on the same entry
minute and direction**, 23/25 match through the exit, 24/25 match in P&L sign. Live gross +$2.41,
commission -$5.60, net -$3.19. Per sleeve: X9 6/6, Gotobi EUR 4/4, Gotobi USD 4/4, Flash 4/4,
Open Drive 5/5, Tokyo 2/4 (two backtest signals never armed live). All remaining P&L differences
are lot drift (plan 0.12/0.32 vs set 0.14/0.39) plus broker price.

**Two open gaps.**
1. Tokyo Coil: no `TokyoCoil C1` order before 12.01 06:00 (not armed on 11.30); on 12.02 both legs
   armed at 06:00:00 and canceled in the same second, while the backtest filled that exact sell stop
   (160.651) at 06:52:18. The `TC_WINDOW_ARMED` / `TC_WINDOW_SKIP` logging in `915b8c8` will name it.
2. Open Drive 11.30 is the only sign flip: live +$26.83 (trail to 27071), test -$35.51 (stopped
   17:00:14 @26893.83), and Exness live reproduces the tester (trail 26819.98 -> 26911.71, stopped
   16:00:11). Two independent runs agree, so the live 5ers stop-modify return is the missing evidence.

**Log bundle.** `Documents/Portfolio/Trades/MT5/Five Percent/acc 1/Logs` holds no FivePercent
session — only Exness-MT5Real21 (161809005) and MonetaFunded-Live (803945). It cannot close either
gap for 26899008, but it does show the mixed book's mechanism: six expert reloads on 11.30 and three
logins inside 25 minutes on 12.02 with `automated trading is disabled because the account has been
changed`.

**Set files.** `analysis/build_set_files.py` now writes
`; Book 1R at plan lots = USD <sum> (target USD <t> at <p>%/sleeve); this sleeve USD <x> (... ) = 1R per trade, not a max loss`
(book figure sums the rounded per-sleeve values, so header, manifest and README agree), and the
The5ers README gained "What risk_usd means" and a VPS load checklist (one folder per stage, magic
ranges 7601xx-7604xx, comment prefixes, per-stage lot table, re-check after restart). Regenerated
and synced to both `set-files/` and `Documents/Portfolio/Set-Files`; only the header line changed,
no lot moved. Audit and parity report live in
`reports/prop-firms/The5ers-20K-Bootcamp/live/`.

**Open: repo sources lag the terminal.** `strategies/mt5` is at the 2026-11-30 state; the compiled
tree in `%APPDATA%\MetaQuotes\Terminal\D0E8209F...\MQL5\Experts` was rebuilt 2026-12-06 18:02-19:38
with the day's panel/DPI work, the init timeframe-jump standard (`ChartSetSymbolPeriod` on every EA
except `1. VaultBreak`) and a rewrite of TokyoCoil's pending-send path (GTC fallback, per-side retry,
both-refused abort, fill history from 23:00 NY). That work is recorded only in
`Documents/Strategies/Other/FVG Duo/AI-HANDOFF.md` (entries 2026-12-06, -b, -c). Until it is committed,
GitHub does not describe the code the terminal compiles, and the TokyoCoil change is trading logic that
the week-1 parity run did not cover.

**Not changed.** No sleeve sizing, no `RiskMoney` on Open Drive (fixed 0.39 is the validated
configuration), holdout 2024-01-01..2026-08-31 still frozen, `1. X9` untouched.

## 2026-11-24 (latest) — Repository layout flattened; EA runtime re-uploaded

**Layout.** The root now holds seven directories: `analysis/`, `data/`, `reports/`, `set-files/`,
`strategies/`, `trades/` (and `.github/`). Previous names map as follows:

| Was | Now |
|---|---|
| `Source Codes/MT5` | `strategies/mt5` |
| `Source Codes/NT8` | `strategies/nt8` |
| `Trades/MT5 Trades` | `trades/mt5` |
| `Trades/NT8 Trades` | `trades/nt8` |
| `Trades/MT5 Presets` | `trades/presets` |
| `MT5` | `reports/mt5` |
| `NT8` | `reports/nt8` |
| `Normalized-Live` | `reports/normalized-live` |
| `Prop-Firms` | `reports/prop-firms` |
| `Set-Files` | `set-files` |

The engines, the workflow path filter/commit step and every hand-maintained link use the new paths;
`.tmp_moneta10k.py` and `analysis/__pycache__` were removed. The live trading copy is still written
to `Documents/Portfolio/Set-Files`, and `set-files/` remains its committed mirror.

**EA re-upload.** `strategies/` is now a straight mirror of the machine, replacing the previous
hand-curated copies:

- MT5: `MQL5/Experts` folders `1. X9`, `2. RBE`, `3. TokyoCoil`, `4. Index Book` (all eleven
  sub-strategies) and `5. GotobiFix`, plus the root `AGENTS.md`, `AI-HANDOFF.md`,
  `EA_STRUCTURE.md`. Omitted: `Other Bots`, `.claude`, `mt5_mcp_config.txt`, compiled `.ex5`,
  the spreadsheets/PDF/DOCX in the folders. The thirteen `ExecutionRuntime.mqh` files include one
  change since the last upload (server-clock reference anchoring, +19 lines each).
- NT8: `bin/Custom/Strategies` folders `1. RBE_NT`, `2. TokyoCoil_NT` and `3. Index Book`
  (ten `_NT` strategies). Omitted: `Others`, `validation`, `.git`/`.claude`/`.remember`/
  `.superpowers`, and the `obj/` build artifacts.

The old flat MT5 folders (`6. OpenDrive` … `13. GotobiFix`) and flat NT8 folders are gone.
The MT5 tree was re-uploaded from the cleaned terminal `MQL5/Experts` (91 files) after the user's
own tidy-up: `docs/validation` SOP exports now ship, the obsolete `.set` copies and
`docs/tests/test_exposure_bound.py` are gone, and the EA sources are the newer revisions
(X9 clock adapter 1.12). Compiled `.ex5` and `mt5_mcp_config.txt` are excluded — the latter holds
a live bearer token and is now gitignored.

The NT8 side was re-synced once more after the machine moved several notes into `docs/` and
`tests/`: the repo now matches `bin/Custom/Strategies` file for file (25 files), with the stale
root-level `README.md`/`MODEL.md`/`VALIDATION.md` copies and the Python test scripts removed.
`1. X9/Part 3` was removed at the user's request (an experiment, never deployed); `EA_STRUCTURE.md`,
`AGENTS.md` and the X9 manual now describe only the fifteen shipped MT5 EAs.
`SOURCE` in `build_set_files.py` now points at the new nesting, so the manifest `source` column
reads e.g. `strategies/mt5/4. Index Book/7. FlashTriggerORB/FlashTriggerORB`.

## 2026-11-23 — Gold X9 ingested as a five-preset family

**Delivered.** Five X9 exports (2020.01.01-2026.11.01, XAUUSD M1 OHLC, USD 100k deposit) plus a
preset registry: Extremely low (freq 0, strategies 1-3, 558 trades / 1,117 deals), Low (1, 1-5,
1,871 / 3,743), Moderate (2, 1-7, 4,147 / 8,295), High (3, 1-8, 5,525 / 11,051), Very high (4, 1-9,
13,403 / 26,807). Exports copied to `Trades/MT5 Trades/`; the registry workbook sits in
`Trades/MT5 Presets/` so the preflight does not flag it. The legacy single `MT5 X9 Trades.xlsx`
(left the repo; it was the Very-high run) is still in `Documents/Portfolio/Trades/MT5`.

**Registry.** "Gold X9" replaced by five entries; MT5 is now 19 exports and all 19 parse.

**Mutual exclusion.** `strategy_family()` in `build_equity_reports.py` (selection screen) and
`build_live_and_prop_reports.py` (book enumeration) drops any book with two X9 presets.
`GOLD_X9` in `analyze_the5ers_sizing.py` is the single place naming the standard preset.

**Preset fact.** One EA at five `TradeFrequency` settings: R/day rises 0.31 -> 1.34 from Extremely
low to Very high while the worst validation day falls from -9.6R to -30.1R (High). Measured 1R at
0.01 lot: Extremely low $10.15, Low $9.90, Moderate $11.65, High $11.02, Very high $13.09.

**Standard preset = `Low`**, chosen by measurement: The5ers phase book 89.6% reach / 5.9% breach /
80.9% payout, Moneta phase book 99.7% both phases / 0.0% breach / 98.8% payout. High was rejected
despite the best R/day (33% Moneta evaluation breach).

**Rebuilt with Low.** The5ers: phase 4-sleeve USD 50 target = **USD 46.83** (gold 0.01, GotobiFix
0.12/0.12, Open Drive 0.32), funded no-gold USD 100 = **USD 97.68**; 89.6% reach, 5.9% breach,
80.9% payout, 90.4% conditional, 0.5% funded breach, 174 median days, USD 183 expected. Moneta
$10k: phase X9(Low)+OBR USD 50 = **USD 44.26** (gold 0.02 = USD 19.80, OBR 0.40), funded no-gold
USD 100 = **USD 97.68**; 99.7% both phases, 0.0% breach, 98.8% payout, 99.1% conditional, 0.4%
funded breach, 116 median days, USD 249 expected.

**Set files.** Gold X9 now writes `TradeFrequency` (0-4), `Lotsizing_Method=0`, `FixedLots`,
`SepLotSize=false`; filenames carry the preset (`01. Gold X9 Low.set`). Repo copy and
`Documents/Portfolio/Set-Files` both regenerated.

**EA sources re-synced.** `ExecutionRuntime.mqh` updated for VaultBreak, OvernightBias,
NQPrecision, OpeningShock, Sigma and FlashTriggerORB after the user's latest edits.

**Verified.** CI run `45189645268` on `e3ed2fc` green, bot commit `b1d6bad`. Checked the published
`book_rankings.csv`: 808 The5ers rows, **zero** books holding two X9 presets.

**Follow-up fixed and verified.** The training-score ranking shortlisted `Very high` (338 of 808
rows) because it scores raw return, not breach risk. `run_platform` now screens **only the standard
preset** for MT5 prop candidates, so ranking and execution cannot disagree; the other four presets
stay in the per-sleeve and normalized-live reports. CI run `45367919124` (commit `fe08768`, bot
`985a783`) was green in 21m40s: both `book_rankings.csv` are 1,940 rows and name only
`Gold X9 (Low)` (470 each, no book holds two presets), and the generated Moneta README says $10,000.

**Plan-switch fix.** The hand-written The5ers figures were not reproducible from the generated
reports, and the "real switch" the report describes was never simulated on one path set.
`analyze_the5ers_sizing.py` now draws a single joint matrix, sizes the 4-sleeve phase book to USD 50
and the no-gold funded book to USD 100, and writes `plan_switch.csv` plus a report section:
**89.6%** reach, **5.9%** evaluation breach, **80.9%** first payout, **90.4%** conditional,
**0.5%** funded breach, **174** days, **$183** expected. `reports/strategy_suitability.md`,
`Prop-Firms/methodology.md` and `analysis/README.md` quote those numbers. CI run
`45407716850` (commit `8f2a51b`, bot `1804a23`) reproduced every figure exactly and was green in
21m48s; repo and live `.set` files still match (manifests differ only in path separators).

## 2026-11-23 — Moneta $10k 2-Step added; plug-and-play EA set files built

**Ask.** Include the Moneta account the user is about to buy (**USD 10,000**, corrected from
$25k mid-task), and create a folder under `Documents/Portfolio` with pre-configured EA set
files per firm per stage.

**Moneta rules recorded** (support clarification 2026-11-21; the firm says website/dashboard/
FAQ/Terms are authoritative): Phase 1 +5% (USD 500), Phase 2 +10% (USD 1,000), 4% daily loss
(USD 400) and 8% static max loss (USD 800) — 5%/10% with the wider option — three profitable
days of at least 0.5% (USD 50) per phase and per payout cycle, **no consistency rule**, 88%
split, 14-calendar-day payout cycle, own EAs allowed, incidental opposing positions from
independent EAs on one account allowed, cross-account hedging prohibited, news restricted 5
minutes either side of high-impact releases **in evaluation too**, IP/VPS switching not
blanket-approved.

**Engine.** `simulate_moneta()` in `build_live_and_prop_reports.py` (2 phases + funded,
`MONETA_SIZE = 10000`, `MONETA_RISKS = [12.5, 25, 50, 75, 100]`, base `$50`,
`funded_paths`/`funded_risk` switch the book at funding). Moneta Monte Carlo rows, a recovery
block (8% floor = USD 800, 4% daily = USD 400), `account_rules.json`, generated README and the
Prop-Firms index link are wired in. Two bugs found and fixed: Phase 1 passing jumped straight
to the funded state, and `reached_funded` read the Phase-1 marker.

**Sizing (`analysis/analyze_moneta_sizing.py`, new CI step).** Whole-lot sizing plus an
end-to-end plan with the funded switch → `Prop-Firms/Moneta-2Step-10K/reports/`
`stage_sizing.{md,csv}`, `plan_switch.csv`, `ea_allocation.json`.

Verified locally on the $10k account: phase book **Gold X9 + Overnight Bias ORB** at a USD 50
target = **USD 37.41** (0.37%; gold 0.01 lot = USD 12.96, OBR 0.40 lot = USD 24.46); funded
book **Flash ORB + GotobiFix EURJPY + Tokyo Coil + Overnight Bias ORB** at USD 100 =
**USD 97.68** (0.98%), no gold. Plan: **97.4%** reach funding, **2.5%** evaluation breach,
**97.3%** first payout (**99.8%** conditional, **0.7%** funded breach), median **88** trading
days, expected first payout **USD 250**. Phase 2 is the binding constraint (10% target against
an 8% static budget, Phase 1 profit reset away).

**Set files (`analysis/build_set_files.py`, new CI step).** Writes `Set-Files/<firm>/<stage>/`
with one MT5 `.set` per sleeve, a per-stage `manifest.csv` (EA, symbol, lots, USD risk, magic)
and per-firm READMEs, plus a Tradeify NT8 settings README. Whole-lot sizing with explicit magic
numbers (The5ers base 760000, Moneta 770000). Generated locally into
`C:/Users/Administrator/Documents/Portfolio/Set-Files` and committed under `Set-Files/`.
Input names read from the terminal-tree sources, including `Lotsizing_Method=0`
(`Manual_Lotsize`) for Gold X9 and `InpSizingMode=0` for FVG Duo.

**Moneta presets:** Phase 1 `770101` Gold X9 0.01 / `770102` Overnight Bias 0.40; Phase 2 the
same sizes with `770201/770202`; Funded `770301-04` Flash 0.38, GotobiFix EURJPY 0.24, Tokyo
Coil 0.14, Overnight Bias 0.40.

**Docs.** `Prop-Firms/methodology.md`, `reports/strategy_suitability.md`, `analysis/README.md`,
root `README.md`, CI workflow (`analyze_moneta_sizing.py`, `build_set_files.py Set-Files`).

**Status — verified in this session.** CI run `45168585423` on commit `0f3e07f` completed green;
the bot commit is `20d2edd`. The generated Moneta README and `stage_sizing.md` in the repo match
the local run (phase book USD 37.41, funded book USD 97.68, 97.3% first payout, 0.7% funded
breach). The live copy at `C:/Users/Administrator/Documents/Portfolio/Set-Files` was regenerated
after the last code change and matches `Set-Files/` in the repo. Two further fixes landed after
the first commit: stage folders are wiped before writing (the $25k-to-$10k resize had left stale
GotobiFix files beside the new phase book), and the `.set` header now prints the 0.01-lot 1R
rather than the per-1.0-lot unit.

**Next action.** Nothing blocking on Moneta or the set files. The only open item is the user's
Gold X9 preset exports (`Phase 1/2/3` variants by `TradeFrequency`/`TieredLot`/`RiskScaling`),
still not delivered into `Trades/MT5 Trades/`; when they land, register the preset family with
mutual exclusion and rebuild the Moneta and The5ers phase books against the chosen preset.

## 2026-11-23 — NT8 contract sizing for Tradeify

**Why.** The The5ers sizing fix has an NT8 counterpart: a "0.5% per sleeve" rule is meaningless on a micro contract that already risks USD 127-182.

**New artifact.** `analysis/analyze_tradeify_sizing.py` (also a CI step) enumerates 1-10 micros per sleeve for the challenge book, funded book and lower-risk pair, enforces the four-mini cap, and writes `Prop-Firms/Tradeify-50K-Growth-Futures/reports/stage_sizing.{md,csv}`.

**Verified numbers (5,000 paths, validation bootstrap)**
- 1R per micro: FVG Duo 168.44, Sigma ORB 182.13, Overnight Bias 139.12, Gold ORB (RBE) 134.03, Opening-Shock 129.52, Flash ORB 127.04, NQ Precision 75.36, VWAP 67.60, Vault 98.90.
- Four-sleeve challenge book at 1 micro/sleeve: USD 511.97 per trade (1.02% of 50k), 3.91R to the 2,000 trail; pass 67.4%, payout 45.6%, funded breach 40.0%.
- Funded book at 1 micro/sleeve: USD 475.65, 4.20R; payout 57.4%, funded breach 34.5%.
- Lower-risk pair (Flash + Overnight) at 1 micro/sleeve: USD 237.63, 8.42R, zero clip-binding days; pass 86.4%, payout 64.1%, funded breach 19.0%. This is the only allocation the model evaluates exactly.
- 2 micros/sleeve doubles risk to ~2% and ~2R to the trail; the simulator's USD 1,250 daily clip then binds on 3-21% of days and hides losses, so rows above one micro are scale illustrations, not odds. Flagged in the report and docs rather than silently published.

**Settings recorded (NinjaScript sources in `Documents/NinjaTrader 8/bin/Custom/Strategies/`)**: `FixedContracts=1` on MNQ/MGC per sleeve for both stages; keep `UseFixedContracts=true` on Flash/FVG/OpenDrive so `RiskPercent` cannot scale the book. Only the book changes at funding (FVG Duo out, Opening-Shock in). The 4-mini cap is not binding; the USD 2,000 trail is.

**Docs:** `reports/strategy_suitability.md` (new minimum-contract subsection with the allocation table), `Prop-Firms/methodology.md` (contract-floor section), generated Tradeify README now links the report and explains the micro constraint.

**CI verified (run 45134849886, commit b1930a0).** Success in ~20 min; the bot commit `24b9747` regenerated the Tradeify README with working `stage_sizing.md`/`stage_sizing.csv` links and re-ran both sizing steps. Committed table matches the local run: challenge book 1 micro/sleeve $512, 3.9R, 67.4% pass, 45.6% payout, 40.0% funded breach; Flash+Overnight pair $238, 8.4R, 86.4% pass, 64.1% payout, 19.0% funded breach, 0.0% clip-binding days.

**Next action:** none. Both sizing reports regenerate on the next `analysis/` or `Trades/` change.

## 2026-11-22 (latest) — minimum-lot sizing: the published The5ers odds were optimistic

**What triggered it.** The published The5ers ladder sizes the book in continuous dollars (USD 25 total = USD 6.25/sleeve). On XAUUSD the broker minimum is 0.01 lot, whose mean losing trade in the Gold X9 export is USD 20.02, so the equal split is not placeable. Every continuous-dollar number for The5ers is therefore an idealisation, and the funded-breach figures (0.14% / 0.05%) are not reachable with these EAs.

**New artifact.** `analysis/analyze_the5ers_sizing.py` (wired into CI). It models `risk_i = max(pct x balance, 0.01-lot 1R_i)` per sleeve, the real mid-account switch from the evaluation book to the funded book, and writes `Prop-Firms/The5ers-20K-Bootcamp/reports/stage_sizing.{md,csv}`.

**Verified numbers (5,000 paths, validation block bootstrap)**
- 0.01-lot 1R: Gold X9 USD 20.02; GotobiFix EURJPY 1.05; GotobiFix USDJPY 1.14; Open Drive 0.04; Flash ORB 0.73; Tokyo Coil 0.13; Overnight Bias 0.08.
- Physical minimum, no scaling (A): stage risk 0.44% / 0.22% / 0.15% of $5k / $10k / $15k, funded 0.11%; reach funded 63.4%, evaluation breach 36.6%, first payout 60.8%, funded breach 44.6% (because the funded book still held Gold X9).
- 0.125%/sleeve scaling both stages (C): 65.2% reach funded, 57.7% funded breach. 0.25%/sleeve (D): 57.3% / 88.3%. 0.5%/sleeve (E): 44.5% / 96.3%. So scaling with the balance is worse, not better.
- Minimum-lot evaluation + funded book without Gold X9 at 0.125%/sleeve (F): 65.0% reach funded, 35.0% evaluation breach, 64.9% first payout, **1.0% funded breach**, 99.8% conditional payout. At 0.25%/sleeve (G): 26.1% funded breach.
- 1%/sleeve is impossible: 4% of the step per trade against a 5% static limit is a 1.25R buffer.

**EA settings verified in the terminal tree** (`.../MQL5/Experts/`): Gold X9 uses tiered sizing whose budget at $5k is ~USD 1.50 per strategy, below the 0.01-lot floor, so it min-lots regardless; GotobiFix is fixed-lot only; Flash ORB / Overnight Bias / Vault / Sigma are `RiskMoney` (fixed cash); only Open Drive (`RiskPercent`) and Tokyo Coil (`RiskPct`) support percentage risk. Recommended: challenge = X9 manual 0.01, GotobiFix 0.05 per pair, Open Drive RiskMoney 8 (held unchanged through all three steps); funded = Flash 25, GotobiFix EURJPY 0.24, Tokyo Coil 25, Overnight Bias 25, and no Gold X9.

**Docs updated:** `reports/strategy_suitability.md` (executive bullet, configuration bullet, new minimum-lot subsection), `Prop-Firms/methodology.md` (lot-floor subsection), generated The5ers README now links the sizing report, workflow runs the sizing script.

**CI outcome (run 45130586210, commit 78d95d8).** The first attempt failed in 0s: the The5ers extra-links patch had written a raw newline into `build_live_and_prop_reports.py` (SyntaxError at import), which also meant the committed tree held a broken build script. Fixed in `78d95d8` by building the separator with `chr(10)`; `py_compile` passes for both scripts. The rerun succeeded in ~20 min and its commit `48aa30c` regenerated the The5ers README with working `stage_sizing.md`/`stage_sizing.csv` links and re-ran the sizing step. The committed numbers match the local run (A: 63.4% reach funded, 36.6% eval breach; F: 65.0% / 1.0% funded breach).

**Next action:** none outstanding. The sizing report regenerates automatically on the next `analysis/` or `Trades/` change.

## 2026-11-22 (later) — instrument correction and The5ers replaces FTMO

**Corrections to the entry below**
- **FVG Duo is an NQ strategy, not GC.** The export is `NinjaTrader FVGDuo Trades.csv`, instrument `NQ DEC26`, 1,407 trades. The "GC" line in the previous README was a documentation error; no FVG Duo GC backtest exists, so there is no GC-vs-NQ comparison to report. GC belongs only to NT8 Gold ORB (RBE). Fixed in `README.md`, `Source Codes/NT8/10. FVGDuo_NT/MODEL.md`, and regenerated `NT8/README.md` instrument coverage.
- **FTMO was the wrong firm.** The medium-horizon prop model is now **The5ers $20,000 Bootcamp**; `Prop-Firms/FTMO-10K-2Step-CFD/` was removed and replaced by `Prop-Firms/The5ers-20K-Bootcamp/`.

**The5ers model implemented** (`simulate_the5ers` in `analysis/build_live_and_prop_reports.py`)
- Steps on $5,000 / $10,000 / $15,000, each 6% target and 5% static max loss; no evaluation daily limit; no time limit.
- Funded $20,000: 4% static max loss ($19,200 floor), 3% daily pause modeled as a closed-PnL clip, 50% split, payouts every 14 calendar days approximated as 10 trading days, balance resets to $20,000 after withdrawal.
- No consistency rule. 5% funded scale-up ladder, fees and inactivity are not modeled.
- Risk ladder USD 10/25/50/100, base case USD 25 (was USD 50 for FTMO). Funded-stage book is chosen as the best training-funded-score book among the ten best training challenge books so it can realistically reach funding.

**Evidence from the completed rebuild**
- Challenge book Gold X9 + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive at USD 25: Step-1 93.38%, Step-2 conditional 99.10%, Step-3 conditional 93.60%, reach funded 86.62%, evaluation breach 7.46%, conditional funded breach 0.14%, first payout 83.96%, median 164 trading days, expected first payout USD 69.08.
- Funded-stage book Flash ORB + Gold X9 + GotobiFix EURJPY + Tokyo Coil: reach funded 87.16%, conditional first payout 96.3%, conditional funded breach 0.05%.
- USD 50 rung: 78.0% reach funded, 21.9% evaluation breach, 13.8% conditional funded breach. USD 100: 57.9% / 42.1% / 69.0%.
- Recovery from a USD 100 cushion: Gold ORB (RBE) + Gold X9 at USD 5 gives 89.0% recovery / 7.3% breach; from USD 250 it clears the 50%/5% screen (98.3% / 0.38%).
- Tradeify account size confirmed: **USD 50,000** Growth (evaluation target USD 3,000; EOD trailing DD USD 2,000; funded floor USD 50,100; payout balance threshold USD 53,000). Tradeify results were unchanged by this work.

**Docs updated:** `README.md`, `analysis/README.md`, `Prop-Firms/methodology.md`, `Normalized-Live/methodology.md`, `reports/strategy_suitability.md` (all FTMO sections replaced with The5ers numbers). `Prop-Firms/README.md` and both firm READMEs were regenerated.

**CI verified (run 45072819532, commit acda6e2)** — success in 17.9 min total: equity build 1.2 min, schema inspect 0.2 min, prop build 16.1 min, all steps green under the 180-min job / 150-min prop timeouts. The CI-generated commit ecffc9c reproduces the local The5ers numbers exactly (challenge 86.6% reach funded / 84.0% challenge-to-payout, funded candidate 96.3% conditional payout), so the 1,940-book prop universe fits comfortably in CI.

**Next action:** Nothing outstanding; next rebuild happens automatically on the next `Trades/` or `analysis/` change.

## 2026-11-22 — new systems registered, engine + docs rebuilt

**Changed**
- Registered all three new systems in `analysis/strategies.json` (already present, now complete): Gold X9, FVG Duo, GotobiFix EURJPY/GBPJPY/USDJPY. Registry is the single source of truth for both engines; 10 NT8 + 15 MT5 exports.
- `analysis/build_equity_reports.py`: added generated platform READMEs (`NT8/README.md`, `MT5/README.md`) so they cannot go stale; added an unregistered-export preflight (build fails if a file sits in `Trades/` without a registry entry); added a position-size-over-time warning derived from the data (flags Gold X9 and Tokyo Coil as balance-compounding exports).
- `analysis/build_live_and_prop_reports.py`: MT5 cash flows are now divided by traded volume before the R unit is calibrated (per-lot normalization). Without this, Gold X9's balance-compounding run (~0.46 → 51.47 lots) produced an $82M raw PnL and dominated every normalized/prop book. Also added candidate progress logging and fixed a regex escape warning.
- New `analysis/ADDING-A-STRATEGY.md`: six-step onboarding procedure, generated-vs-hand-maintained doc list, edge cases.
- New `Source Codes/MT5/12. FVGDuo/MODEL.md`, `Source Codes/MT5/13. GotobiFix/MODEL.md`, `Source Codes/NT8/10. FVGDuo_NT/MODEL.md`.
- Removed the unreferenced `design-workflow templates/` folder (superseded NQ-era scripts; recoverable from git history).
- `.github/workflows/build-equity-reports.yml`: timeout raised 20 → 180 min because the prop engine now screens 1,940 MT5 books (was 385).
- Updated by hand: `README.md`, `analysis/README.md`, `reports/strategy_suitability.md`, `Normalized-Live/methodology.md`, `Prop-Firms/methodology.md`.

**Evidence (run in this session)**
- `python analysis/build_equity_reports.py` → NT8 10/10, MT5 15/15 parsed. Shortlists: NT8 Overnight Bias ORB, Sigma ORB, Vault Break, Gold ORB (RBE); MT5 Gold X9, GotobiFix EURJPY, GotobiFix USDJPY, Gold ORB (RBE).
- `python analysis/inspect_mt5_headers.py` → 15 files.
- `python analysis/build_live_and_prop_reports.py` → completed; wrote `Normalized-Live/` and both `Prop-Firms/` folders plus `Prop-Firms/reports/build_summary.json` (generated 2026-11-22T18:27Z).
- New selected books: MT5 live Gold X9 + GotobiFix EURJPY + GotobiFix USDJPY + Tokyo Coil (Sharpe 4.12, 68.78% P(10R DD)); FTMO challenge Gold X9 + GotobiFix EURJPY + GotobiFix USDJPY + Open Drive (98.48% pass both, 1.4% combined breach); Tradeify challenge FVG Duo + Flash + Gold RBE + Sigma (46.1% challenge-to-payout at USD 512 effective risk).

**Caveats recorded in the docs, not hidden**
- Gold X9's raw export compounds from USD 100k to USD 80.1M. Raw platform totals are still reported at exported sizing, labelled as a compounding tester run; only the normalized/prop layers are per-lot.
- NT8 `10. FVGDuo_NT/` is missing the referenced `FvgDuoCore.cs`, so that source drop is not compilable as-is (stated in its MODEL.md).
- Prop-firm results are closed-PnL simulations: FTMO's 98% pass rate is an upper bound because floating-loss breaches are invisible.
- The docs' FTMO/Tradeify recovery and monthly tables were regenerated by hand from the fresh CSVs; the authoritative values remain the CSVs.

**Blocked / awaiting approval**
- Nothing blocking. Local full prop rebuild takes ~50 minutes; CI is now allowed 180 minutes.

**Next action**
- Commit and push this state, then confirm the GitHub Action completes within the new timeout (first scheduled rebuild will exercise 1,940 MT5 books).
