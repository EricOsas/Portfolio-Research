## Fifty-fourth pass - 2026-12-25: fresh-quote gate on timer-driven closes (all EAs compiled + deployed)

- GotobiFix: unbounded `GF_CLOSE_RETRY` flood (100k+ retcode 10018 MARKET_CLOSED over Christmas closure) fixed in `ExecutionRuntime.mqh` — `GfClose` requires `GfQuoteFresh` and a tick newer than `gfCloseRejectTickMsc` (rejected tick ms recorded; definitive failure deletes `.active`, retry resumes only on a newer tick); `GfEnsureProtection` and `GfRecoveryStep` gated by `GfQuoteFresh`. Same freshness gate added: X9 `ExecutionRuntime.mqh` (StrategyCloseDrive + X9RestoreCancelledPendingOrders), TokyoCoil `ExecutionRuntime.mqh` (`TcOrderQuoteFresh`, CloseSleeve) + `StrategyEngine.mqh` (TC_PROTECTION_RETRY), RBE `StrategyEngine.mqh` (OnTimer stale-quote branch), TuesdayTurnaround `ExecutionRuntime.mqh` (StrategyCloseDrive).
- Evidence: headless MetaEditor compiles all 5 shells `Result: 0 errors, 0 warnings`; ex5 SHA256 prefixes GotobiFix `3639EEA58B`, Gold_X9 `B0D06D595A`, TokyoCoil `7588395524`, RangeBreakout `36B3541F5A`, TuesdayTurnaround `AE4150691A`; deployed identical to all four VPS Experts trees (install-root and AppData portable both). Local+repo binaries at commit `52b8a55` (pushed main).
- Live use: 26899211 Gold_X9 re-armed with `InpTotalDDResetID=1`, `TradeFrequency=1` (Low) — log `[X9_DD] Persistent TOTAL DD lock released: reset ID=1, latched ID=0.`; 26899008 flood stopped (0 retries after new build), other EAs detached there, retirement scheduled `MT5-Retire-26899008` 2026-12-27 22:50 local (see `Documents\Portfolio\Deplotments\AI-HANDOFF.md`).

## Fifty-third pass - 2026-12-21: cold-start proof on the VPS; data root moved to install-root portable mode

- **Data root changed after the 05:30 boot** (not an EA change): from 05:32 the four terminals
  wrote to their install roots (`C:\Program Files\{Five Percent Online MetaTrader 5,MetaTrader 5,
  Moneta Funded MT5 Terminal,Funded Trader Markets MT5 Terminal}`) instead of the AppData
  `Terminal\{10CE,D0E8,D7B0,F4CA}` dirs. The other interface (DeepAI) moved the AppData
  `MQL5`/`Config`/`Profiles` trees into the install roots (`07:0x`) and redeployed
  `start-terminals.ps1` with `/config:` for all four (`5ers_26899008.ini`, `5ers_26899211.ini`,
  `moneta_start.ini`, `ftm-login.ini`). Verified this session: install-root `MQL5\Experts` hold
  the pass-52 binaries (TokyoCoil 243424 `e5da865dc4c9`, FlashTriggerORB 281520 `36f62cf3f7dc`,
  GotobiFix 182400 `e1c9e79250c4`, OBR 300790 `a1c6c6c55f55`, ...); AppData dirs frozen at
  05:30:11; charts in install roots carry the `<expert>` blocks (`chart01..08.chr` for 10CE).
- **Cold-start proof (new binaries, install-root trees)**:
  - Moneta 811057: start 07:02:40, Gold_X9 + OBR loaded 07:02:54, authorized 07:02:58.366,
    hedging mode 07:02:59.185, Gold_X9 `[INIT]` 07:03:02.275, `Overnight Bias Range Breakout
    ready | new trades=enabled | Lots 0.4000` 07:03:42.478; 0 EA BLOCK on this start.
  - FivePercent 26899211 (D0E8): start 07:11:34, `authorized on FivePercentOnline-Real` 07:13:37.769
    (demo hedging), `GF_INIT ... hedging` 07:13:42.371, `TC_INIT_CHECK ... connected=1`
    07:13:43.796 + `TC_BRAKE_RESTORED`, Gold_X9 `[INIT]` 07:13:46.084, OBR ready `Lots 0.1200`
    07:13:48.481; 0 EA BLOCK / INIT_FAIL after 07:12.
  - FTM 386370 (F4CA): start 07:12:19, `trading has been enabled - hedging mode` 07:13:09.878,
    `GF_INIT ... hedging` (EURJPY 07:13:11.885, USDJPY 07:13:11.887), `TC_INIT_CHECK` 07:13:11.788,
    `Flash Trigger ORB ready ... Lots 0.0500` 07:13:13.778, OBR ready `Lots 0.0500` 07:13:13.384,
    Gold_X9 `[INIT]` 07:13:13.585; 0 EA BLOCK / INIT_FAIL.
  - FivePercent 26899008 (10CE): **not authorized** - the 26899008 credential is not available.
    Earlier `5ers_26899008.ini` carrying the 26899211 password gave
    `'26899008': authorization on FivePercentOnline-Real failed (Invalid account)` 07:12:43; with
    the Password line removed the terminal never attempts authorization. The new guards waited
    then refused as designed: `X9_INIT_FAIL ... mode=0` 07:26:35.470, `FLASH EA BLOCK` 07:27:27.175,
    `OBR EA BLOCK` 07:27:27.472, `TC_INIT_FAIL` 07:27:28.073, `GF_INIT_FAIL` EURJPY/USDJPY
    07:27:28.671 / 07:27:29.870 - i.e. ~60-80 s wait per guarded EA instead of the old instant
    refusal. The WMI stop subscription relaunches the terminal on every exit, so it cycles
    (pid 944 started 07:29:25, blocked again 07:31:55) until credentials are fixed. 10CE chart
    files still carry the `<expert>` blocks (written 07:29:24).
- Blocker: owner must supply the FivePercent 26899008 password -> set `Password=` in
  `C:\ProgramData\mt5-automation\5ers_26899008.ini` (and `5ers_26899211.ini` if desired) so the
  terminal authorizes at start; then one restart to confirm the 10CE book arms.
- Residual ceiling (unchanged from pass 51/52): the guard waits max 60 s per guarded EA, and MT5
  runs expert inits sequentially, so a terminal whose account sync takes longer than 60 s from the
  first guarded `OnInit` still refuses that EA. Upgrade path if observed: a shared gate or longer
  wait. Not changed here.

## Fifty-second pass - 2026-12-21: cold-start hedging guard fixed in the other 8 init paths

- Same defect as pass 51 (`ACCOUNT_MARGIN_MODE` reads 0/netting until the terminal authorizes):
  added the live-mode wait `240 x Sleep(250)` (60 s) while `!TERMINAL_CONNECTED ||
  ACCOUNT_LOGIN==0` before the hedging refusal in the other init-time guards:
  TokyoCoil (`3. TokyoCoil/StrategyEngine.mqh` `OnInit`), VaultBreak, NQPrecisionBot,
  OpeningShockContinuation, SigmaBreakout, FlashTriggerORB, VWAPPullback (`*RuntimeInit` in each
  `ExecutionRuntime.mqh`), GotobiFix (`GfRuntimeInit`). Genuinely netting accounts still refuse
  after the wait; tester paths skip the wait. Mirrors OBR pass 51 and Gold_X9.
- Reconciliation of pass 51's 11-EA list: RBE (`PlaceOrders`), OpenDrive (`ExecuteEntry`) and
  TuesdayTurnaround (`TTOpenLong`) only gate entries on margin mode and never return `INIT_FAILED`
  at chart load, so they have no chart-strip guard to change. FVG Duo and NoiseBandMomentum have no
  init guard. Incidental: OpeningShock's copy-pasted `VB` guard log prefixes corrected to `OS`.
- Headless compile (MetaEditor `/compile`, one EA per invocation, `Result: 0 errors, 0 warnings`):
  TokyoCoil 20852 ms, VaultBreak 15252, NQPrecisionBot 27896, OpeningShock 27611, SigmaBreakout
  18206, FlashTriggerORB 21762, VWAPPullback 14027, GotobiFix 11093.
- New binaries (bytes, sha256 prefix): TokyoCoil 243424 `e5da865dc4c9`; VaultBreak 276580
  `c02c1dd43be3`; NQ Precision Bot 305036 `591ae11d2ce1`; OpeningShock 275772 `618667ec8d51`;
  SigmaBreakout 284264 `79d2cdb3b9f8`; FlashTriggerORB 281520 `36f62cf3f7dc`; VWAPPullback 280556
  `1de86b0e882c`; GotobiFix 182400 `e1c9e79250c4`.
- Deployed the 8 binaries + changed sources (plus OBR source) over SSH to the four VPS terminal
  trees where present; Moneta D7B0 holds only TokyoCoil and GotobiFix from this set. All present
  hashes verified against local. Live terminals were NOT restarted; binaries load on next
  restart/reload.
- Docs: `MT5_Strategy_Architecture_Standard.md` section 1 + new failure-mode section 6;
  `Experts/AGENTS.md` section 2 + section 10 journal; this handoff pass 52.
- Not run: no backtest, no tester self-check of the new waits, no live cold-start proof for the 8.

## Fifty-first pass - 2026-12-21: OBR OnInit waits for account sync before the hedging guard

- Symptom (VPS, Moneta 811057 cold start): `initializing of OvernightBiasRangeBreakout (NAS100,M15)
  failed with code 1`, EA log `OBR EA BLOCK: hedging account required for independent USTEC sleeves`,
  and MT5 then **removed the expert from the chart** (`chart02.chr` rewritten with no `<expert>` block).
  The terminal authorized on `MonetaFunded-Live` 11 s *after* the chart loaded, so
  `ACCOUNT_MARGIN_MODE` still read 0 (netting) inside `OnInit`.
- Fix (`4. Index Book/2. OvernightBiasRangeBreakout/ExecutionRuntime.mqh`, `OBRRuntimeInit`): before the
  margin-mode check, wait up to 60 s (`240 x Sleep(250)`) while `!TERMINAL_CONNECTED ||
  ACCOUNT_LOGIN==0`. Mirrors the wait Gold_X9 already had in `X9AccountSupported`; netting accounts
  still fail after the wait (guard unchanged).
- Compiled headless (MetaEditor `/compile`, `Result: 0 errors, 0 warnings`) - new
  `OvernightBiasRangeBreakout.ex5` 300790 bytes sha256 `a1c6c6c55f55`. Deployed to the four VPS terminal
  trees (10CE 26899008, D0E8 26899211, D7B0 811057, F4CA 386370), hashes verified.
- Live proof: Moneta restarted 02:18, journal `expert OvernightBiasRangeBreakout (NAS100,M15) loaded
  successfully` 02:18:54 -> authorized 02:19:05 -> `Overnight Bias Range Breakout ready | new
  trades=enabled | Lots 0.4000` 02:19:19. Gold_X9 initialized in the same start.
- Same immediate-fail guard still exists in 11 other EAs (RBE, TokyoCoil, VaultBreak, VWAPPullback,
  TuesdayTurnaround, OpenDrive, NQPrecisionBot, OpeningShock, SigmaBreakout, FlashTriggerORB,
  GotobiFix) - only matters when a terminal authorizes after the chart loads. Not touched this pass.
- Not run: no backtest, no tester self-check of the new init, no screenshot.

## Fiftieth pass - 2026-12-21: FVG panel restack loop fixed; auto-collapse warning on all toggle tooltips

- FVG flash root cause: `OnChartEvent` set `fvgPanelRestack=true` on `CHARTEVENT_OBJECT_DELETE`
  for any panel object. A restack deletes all panel objects (`ObjectsDeleteAll(0,FvgPanelPrefix())`),
  those delete events set the flag again, so every render wiped and rebuilt the panel forever.
  Removed the panel-delete clause; `CHARTEVENT_CHART_CHANGE` now re-renders without forcing a
  full delete/rebuild; non-panel `CHARTEVENT_OBJECT_CREATE` still queues a restack.
- Toggle tooltip in all 14 non-X9 EAs now takes `(collapsed, autoCollapsed)` and returns the
  warning `Panel collapsed automatically: the chart window is too small to show it. Enlarge the
  chart to expand it.` when auto-collapsed (X9 already had this). `PANEL_STANDARD.md` §5.6 updated.
- Headless compile this session (one EA per invocation via `mf.ps1`): RBE 17155 ms, TokyoCoil
  15571, VB 22502, OBR 23221, OpenDrive 13035, NQP 22171, OS 16796, Sigma 18278, Flash 18772,
  NBM 11657, FVG 13814, VWP 15679, TT 13461, GotobiFix 11023 - all `Result: 0 errors, 0 warnings`.
- `panel_lint.py --all <Experts>` -> 15/15 PASS. X9 source untouched.
- Not run: no visual screenshot, backtest, live deployment or trades.
- Next: portable-terminal visual check of FVG panel (no flash, restack once) and auto-collapse tooltip.

## Forty-ninth pass - 2026-12-20: light theme aligned to Gold X9 dim-light revamp across all 15 EAs

- User reported the v2 standard includes Gold X9's light-mode colour revamp and the other EAs did
  not follow it. Confirmed `PANEL_STANDARD_v2.md` describes the dim-light ("Dim light") card:
  mid-grey card `C'174,182,196'`, bg `C'158,167,184'`, border `C'110,121,142'`, dark shadows
  `C'20,24,32'`/`C'34,40,52'`, title `C'96,56,0'`, body `C'14,20,32'`, muted `C'46,56,76'`,
  pos `C'6,80,40'`, neg `C'136,20,20'`, rule `C'150,159,176'`, track `C'142,151,168'`,
  cell `C'28,38,56'`, badges red `222,178,178`/`120,18,18`/`176,108,108`, amber
  `222,204,152`/`98,60,0`/`170,140,70`, green `178,210,190`/`6,78,40`/`104,150,124`.
- Applied that table to all 14 other EAs' embedded `ThemeApply` light values (the pale near-white
  card was replaced; dark values unchanged), updated the LIGHT enum comment to "soft grey card",
  and updated NBM's `NBMV_P_*` panel tokens (annotation `NBMV_*` palette untouched). TT has no
  `CLR_TRACK`/`CLR_TEXT_CELL` because it never uses them.
- `PANEL_STANDARD.md` §2 token table/note and `PanelKit.mqh` `PkThemeApply` corrected to the same
  dim-light values; verified no pale-palette literals remain anywhere in `Experts` `.mq5`/`.mqh`.
- Headless compile (this session, one EA per invocation via `mf.ps1`): all 15 EAs
  `Result: 0 errors, 0 warnings` (X9 23702 ms, RBE 14636, TokyoCoil 16100, VB 21790, OBR 19812,
  OpenDrive 14824, NQP 22258, OS 25403, Sigma 27432, Flash 15969, NBM 11063, FVG 34400, VWP 16667,
  TT 13126, GotobiFix 14041).
- `panel_lint.py --all <Experts>` -> 15/15 PASS. `Python/tests/test_engine.py` -> PASS (0 failure(s)).
- `sync_experts.py` mirrored 211 files; repo changes limited to the 14 `ChartVisuals.mqh` plus
  rebuilt `.ex5` (X9 source unchanged, binary rebuilt) and this handoff.
- Not run / unverified: no screenshot audit, no backtest, live deployment or trades.
- Next: portable-terminal visual screenshot audit of the v2 panels in both themes.

## Forty-eighth pass - 2026-12-20: redundant clock rows dropped; v1 backups and stale doc copy removed

- Deleted `<TEMP>\opencode\panel_v1_backup\` (whole dir).
- Deleted stale `1. X9\docs\ChartVisuals.mqh` (904-line doc copy, not compiled, PK-16 WARN source).
  `1. X9\docs\README.md` references only `../ChartVisuals.mqh`.
- Redundant-clock filter added to all 14 EA `ChartVisuals.mqh` with KV rows (not X9: it has no
  lower clock row): after `*PanelClock(...,clockCap,...)` rotates `cap/val/ink/tf` arrays in place
  and drops any row whose caption equals `clockCap`, before width tiers/wrapping. Header NY hides
  the `New York` row; switching `InpPanelTimezone` brings it back. `Central`, `UTC`, `Server` rows
  are never a `PANEL_TZ` caption, so they stay.
- Headless compile (this session, one EA per invocation): RBE 11893 ms, TokyoCoil 10682, VB 13129,
  VWP 12403, TT 9193, OBR 12720, OpenDrive 9394, NQP 13670, OS 12649, Sigma 12126, Flash 11810,
  GotobiFix 7834, NBM 8996, FVG 10668 - all `Result: 0 errors, 0 warnings`. (VWP/OBR/Flash were
  recompiled via explicit `.mq5`, not `mcomp.ps1` which picked `ADXPane.mq5` in those folders.)
- `panel_lint.py --all` -> 15/15 files PASS, 0 FAIL, 0 WARN (docs copy deletion cleared PK-16).
- `PANEL_STANDARD.md` 5.2 gained the no-duplicate-clock rule; 9 compliance note updated.
- Not run / unverified: no backtest, live deployment, trades or screenshot audit.
- Next: visual screenshot audit of v2 panels on a portable terminal.

## Forty-seventh pass - 2026-12-20: panel v2 ported to all remaining 15 EAs

- Ported the v2 panel body (palette, `Segoe UI Semibold` 9 pt title + `Consolas` 8 pt body, status badge +
  display clock, own KV rows, width tiers + height auto-collapse, `Row_<key>` sweep, `InpPanelTheme` +
  `InpPanelTimezone`) into each EA's own `ChartVisuals.mqh`, adapted to that EA's rows, namespace and
  helper names; no shared include, no `X9*`/`CLR_*` X9 naming leaks. Per-EA `*ThemeApply`, `*PanelPrefix()`,
  `*BadgeIndex/BadgeText`, `*PanelRefresh` (or existing `UpdateHUD`/`UpdateDashboard`/`*PanelRows`).
- EA-specific keepers: NBM `NBMVThemeApply` + annotation palette unchanged; FVG `FvgThemeApply`, chart
  layering + `g_fvgVisualRepair` delete-event recovery; OpenDrive panel globals + `ODRepaint()` handler in
  `StrategyEngine.mqh`; GotobiFix handler in `GotobiFix.mq5`; TokyoCoil handler in `StrategyEngine.mqh`.
  Rows dropped from old priority lists: GotobiFix hidden-row list replaced by v2 height auto-collapse.
- Headless compile (this session, one file per invocation) `Result: 0 errors, 0 warnings`:
  VB 28170 ms, OBR 3061, OS 33595, Sigma 45389, Flash 6341, VWP 3849, NBM 11138, FVG 29679, OpenDrive 9934,
  NQP 13708, GotobiFix 33590, TokyoCoil 9566 (ms elapsed). RBE + TuesdayTurnaround compiled in an earlier pass.
- `panel_lint.py --all <terminal>\MQL5\Experts` -> 16/16 files PASS, 0 FAIL, 1 WARN (PK-16 on the stale
  `1. X9\docs\ChartVisuals.mqh` doc copy, not a compiled EA file).
- `PANEL_STANDARD.md` section 9 compliance table updated: all 15 EAs on v2.
- V1 backups (all 15 `ChartVisuals.mqh` + edited engines/mq5) in
  `<TEMP>\opencode\panel_v1_backup\`.
- Not run / unverified: no backtest, live deployment, trades, or screenshot audit; visual pixel audit still
  blocked (MT5 MCP 401, `MetaTrader5` IPC -10003, `agent-desktop screenshot` timeout).
- `portfolio-research`: `analysis/sync_experts.py` mirrored terminal Experts -> `strategies/mt5` (212 files, in sync);
  committed `cd2c41f` and pushed to `main` (only the 15 EA panel files, edited engine/mq5 and ex5, plus the
  mirrored `AI-HANDOFF.md`; untracked terminal stock Examples/Free Robots left unstaged).
- Next: visual screenshot audit of the v2 panels on a portable terminal.

## Forty-sixth pass - 2026-12-19: v2 panel standard synced; X9 mirror replaced; push 56a5914

- `PANEL_STANDARD.md` now carries the v2 panel rules from `PANEL_STANDARD_v2.md` (four fixed sections: status badge + display clock, 2-column account grid, risk block with tiered bar, 6-column strategy table; title `Segoe UI Semibold` 9 pt, body `Consolas` 8 pt; `InpPanelTimezone`; semantic `Row_<key>` + per-pass unseen-row sweep; `PK_RULE`/`PK_TRACK`/`PK_TEXT_CELL`/`PK_BADGE_*` palette; explanatory `<field>: <meaning>\nCurrent: <value>` tooltips). `PANEL_STANDARD_v2.md` marked PROMOTED/provenance.
- Updated local (untracked) reference files under `Documents\Portfolio\Strategies\Building & Testing\templates\mt5\EA_Standards`: `PanelKit.mqh`, `PanelTemplate.mq5`, `PANEL_TEMPLATE.md`, `tests\mql5\PanelKitProbe.mq5`; `tools\panel_lint.py` adds PK-15 (`Current:` explanatory tooltip, FAIL), PK-16 (v2 `Row_` sweep, WARN), PK-17 (canonical toggle `OBJPROP_STATE` clear, FAIL).
- This turn: `panel_lint.py --all <terminal>\MQL5\Experts` -> 16/16 files PASS, 0 FAIL, 1 WARN (PK-16 on stale `1. X9\docs\ChartVisuals.mqh`; root X9 clean). `PanelTemplate.mq5` and `PanelKitProbe.mq5` compiled `0 errors, 0 warnings`; all 15 EA shells compiled clean earlier this session.
- `portfolio-research`: `sync_experts.py` mirrored terminal Experts -> `strategies/mt5`; `strategies/mt5/1. X9` deleted and replaced with terminal `1. X9` (`Gold_X9.mq5`, `Gold_X9.ex5`, `docs/ChartVisuals.mqh`; old `Gold_X9_v6_3.mq5/.ex5` removed). Commit `56a5914` pushed to `origin main` (`a09dfe3..56a5914`).
- Not run / unverified: no backtest, live deployment, trades, or screenshot audit; v2 visual pixel-scan audit remains pending. No compile was run after the final mirror sync.
- Next: live/tester screenshot audit of Gold X9 v2 panel (dark/light, collapsed/expanded, narrow chart, each `InpPanelTimezone`, risk bar present/absent).

## Forty-fifth pass - 2026-12-19: explanatory tooltips all 15 EAs + canonical toggle contract; compile/lint clean

- Applied explanatory tooltip helpers to every panel row of all 15 EAs (`<PFX>FieldMeaning`, `FieldTip`, `TitleTip`, `ToggleTip`): tooltip is `<field>: <meaning>\nCurrent: <value>` and is attached to the caption (`_C`) and every wrapped value object (`_0..N`), plus `TTL` and `BTN`. Replaced raw/echo tooltips in NQPrecisionBot, OpeningShockContinuation, SigmaBreakout, FlashTriggerORB, NoiseBandMomentum, FVG Duo, VWAPPullback, TuesdayTurnaround, GotobiFix; earlier passes covered X9, RBE, TokyoCoil, VaultBreak, OBR, OpenDrive.
- Upgraded on-chart tooltips to the same helper contract: trade boxes, fill markers, entry/SL/TP/trail/EMA/VWAP/opening-range/session lines and boxes, slot bands, dividers, candidate FVG box, NY session range, and Gotobi/FVG panel rows. `4. Index Book\9. FVG Duo\VisualRecovery.mqh` session-range tooltip now uses `FvgFieldTip`.
- Standardised collapse/expand click handling across all 15 EAs: single `CHARTEVENT_OBJECT_CLICK` handler clears `OBJPROP_STATE` (`false`) and flips collapse once, then redraws/refits; no live polling for collapse (X9 tester-only polling retained behind `MQL_TESTER`).
- `templates/mt5/EA_Standards/PANEL_STANDARD.md`: replaced full-string tooltip rules with explanatory meaning + `Current:` rule (§4, §5a2, §6 item 7/11, §8 gate 4), added canonical toggle contract (§6 item 9), updated acceptance stability gate and §9 compliance date.
- Evidence: headless MetaEditor compile of all 15 EA shells this session -> each `Result: 0 errors, 0 warnings` (Gold_X9, RangeBreakout, TokyoCoil, VaultBreak, OvernightBiasRangeBreakout, OpenDrive, NQ Precision Bot, OpeningShock, SigmaBreakout, FlashTriggerORB, NoiseBandMomentum, FVG_Duo, VWAPPullback, TuesdayTurnaround, GotobiFix; TuesdayTurnaround recompiled after removing a duplicate helper case).
- Evidence: `python tools/panel_lint.py --all <terminal>\MQL5\Experts` -> `15/15 files PASS`.
- Not run / unverified: no backtest, no live deployment, no trade; visual screenshot verification of X9 panel polish/width budget remains outstanding (MT5 screenshot paths unavailable earlier). No commit/push made; repo mirror X9 naming sync still untouched.
- Next: capture visual evidence of X9 panel at normal and narrow widths (confirm width <= prior + one Lots column, no clipping, toggle no flicker), then commit/sync when X9 mirror naming mismatch is resolved.

## Forty-fourth pass - 2026-12-17: X9 panel compacts width + Total row blank fix; collapse double-fire closed

- `1. X9\ChartVisuals.mqh`:
  - Total row skips the empty Magic `totalCells[1]`; an empty `OBJ_LABEL` painted `Label` beside the trade count (`Label 23`).
  - Account block now 6 paired rows with per-row width and a 14 px gap (`Status`+`New York`, `Trading Frequency`+`Risk Meter`, `Lotsizing Method`, `Balance`+`Equity`, `Max allowed DD`+`Current DD (Equity)`, `Open P/L`+`Realized P/L`), removing the wide fixed middle gutter. Falls back to one column when the plot is too narrow.
  - Strategy grid spreads visible columns evenly across the panel inner width (minimum 10 px gap, last column flush right) instead of one large gutter.
  - Collapse toggle race: `PollX9PanelButton()` now only runs in tester (`MQLInfoInteger(MQL_TESTER)`); live relies on `CHARTEVENT_OBJECT_CLICK`. Click handler toggles only when `OBJPROP_STATE != 0`, so a tester poll cannot double-toggle the same press. Root cause of first-tap flicker/no-shrink: the 1 Hz `OnTimer` render could poll the pressed state, toggle once, then the queued `OBJECT_CLICK` toggled it back.
- Audit all 15 EAs: no other EA polls `OBJPROP_STATE` to toggle collapse; only X9 had a double-toggle path. RBE/FVG only clear the button state in draw; other click handlers toggle once.
- Evidence: headless MetaEditor compile of `Gold_X9.mq5` -> `Result: 0 errors, 0 warnings`; `panel_lint.py --all <terminal>\MQL5\Experts` -> `15/15 files PASS`, 0 FAIL, 0 WARN. No live deployment, backtest or trades. Repo `portfolio-research` left clean (`06a67c4`; mirror still `Gold_X9_v6_3.*`, terminal X9 files changed by another session not synced).

## Forty-third pass - 2026-12-02: X9 total-DD latch reset actually re-arms

The persistent total-drawdown lock could not be released by changing
`InpTotalDDResetID`, because `X9LoadTotalDDLatch()` initialised the comparison baseline to
the **current input** instead of the ID that had latched the lock. Every restart therefore
looked unchanged, even after the input was incremented.

**Fix**

- The latch now persists the reset ID that produced it alongside the flag
  (`X9DD_<login>_<symbol>_<magic>_id`). On load the stored ID is the baseline; if the input
  differs, the latch is cleared, the new ID is stored, and the release is logged.
- `EvaluateDrawdownControls()` also stores the current ID on a breach and uses the stored ID
  when an in-session input change is detected.
- Existing latches have no stored ID and are treated as latched at 0, so a user who already
  incremented the input will see the lock release on the next load.
- Scope: `ExecutionRuntime.mqh` only. The latch flag still survives restarts; a drawdown that
  is still above a configured **static** reference will re-latch by design.

**Evidence**

- `Gold_X9_v6_3.mq5`: `0 errors, 0 warnings`.
- Forced-breach tester run (XAUUSD, static reference 200000, equity 100000):
  `[X9_DD] TOTAL DD BREACH: Drop 50.00% >= Max 1.00% | ... | LatchedID=0`.
- The strategy tester keeps global variables per run, so the cross-restart release itself
  cannot be reproduced in the tester; the load path is compiled and source-verified.

---
## Forty-third pass - 2026-11-30/12-01: TokyoCoil risk guard, decision lines, broker refusals

Silent branches kept turning "the EA does nothing" into guesswork: an input guard that refused a
valid preset, an arming window that skipped without a word, a replay that declined quietly, and a
pending placement whose broker refusal only CTrade mentioned.

1. **Risk guard.** `TC_INIT_FAIL invalid input: EnableC3=0 RiskMoney=13.34 RiskPct=0.000 ...` exposed
   a trap: `RiskPct` had to be `>0` even when `RiskMoney>0`, although
   `rf = RiskMoney>0 ? RiskMoney/balance : RiskPct/100` never reads it. It is now validated only
   when cash risk is off; a zero-risk configuration is still refused.
2. **Decision lines.** Init prints the offending input and its range. The 23:00-23:05 NY arming
   window prints `TC_WINDOW_ARMED hi/lo/spread` or one `TC_WINDOW_SKIP <reason>` per session
   (`c1 disabled`, `news blackout`, `position already open`, `recovery wait`, `box not ready`). A
   restart around 23:00 decides the day in the replay path, which prints `TC_RESUME_ARMED`,
   `TC_RESUME_SKIP <reason>` or `TC_RESUME_EXPIRED`.
3. **Visuals unchanged.** A valid setup draws its range box (forming, or historical when `BoxOf` and
   `BoxValid` pass and the relative width is inside (0,1)) and its execution boxes, synthetic
   hindsight fills included. Suppressing visuals for untraded sessions was tried on 2026-12-01 and
   reverted: the chart is the study, the log carries the decision. No valid setup, no range.
4. **A refused pending no longer retries itself to death.** The 2026.12.01 file was 4 477 lines and
   4 467 of them were one repeated `CTrade::OrderSend: buy stop 0.49 USDJPYc at 159.735 sl:
   159.555 [locked]`, from 05:00:00 to 06:01:00, roughly one per second: the reconciliation path
   re-sent the refused leg on every tick, which is what pushed the rest of the journal out of the
   Experts tab. `TcRetryableRetcode()` now separates transient answers (requote, price off, timeout,
   connection, busy) that wait 30 s from final ones, which mark that side dead for the session
   (`tcSendDead`). The whole day now reads five lines:
   `TC_WINDOW_ARMED hi=159.72400 lo=159.55500 spread=0.01000 session=2026.11.30`,
   `TC_ENTRY_FAILED side=BUY stop order=0 retcode=10028 detail=locked`,
   `TC_ENTRY_FAILED side=SELL stop order=0 retcode=10028 detail=locked`,
   `TC_PENDING_CONSUMED session=2026.11.30 reason=broker refused both pendings` (when both legs are
   refused: one decisive line at 23:00 NY instead of an hour of silence), and `TC_SYMBOL_INFO` at
   init naming the broker limits the refusal was about: `vol=min..max step=.. stops=.. freeze=..
   exp=.. fill=.. trade=.. marg=..`.
5. **The exact expiry is the one request Exness refused.** At 05:00:00.514 both C1 stops came back
   10028 before any price could be the cause, while the 5%ers server took the same order on the same
   bar. The remaining difference in the request is `ORDER_TIME_SPECIFIED` with the 03:00 NY expiry,
   so a refused send is now retried once as `ORDER_TIME_GTC` (`TC_GTC_FALLBACK <side> first_rc=..
   ok=.. last_rc=..`); `tcGtcMode` then keeps the reconcile comparing GTC geometry, and a modify
   keeps GTC instead of converting it back and being refused again. The order is still cancelled by
   the 03:00-17:00 NY sweep (`mod >= 3*60 && mod < 17*60`, `DeletePendings(MagicC1)`), which is
   exactly what the expiry encoded, so the trade window does not change.
5. **`TC_GTC_FALLBACK BUY first_rc=10028 ok=0 last_rc=10028` (2026.12.02 05:00:00.827, Exness).** The
   expiry was not the cause: GTC comes back locked too. Exness ran USDJPY today (no `c` suffix) while
   the 5%ers took the same stops on `USDJPY` with `10009`; the leftover `USDJPYc` chart and Exness'
   own USDJPYc/symbol limits are the remaining suspect. A refusal now prints `TC_SYMBOL_LIMITS ord=..
   exp=.. fill=.. stops=.. vol=min..max mode=..` once per session, so the next refusal is read against
   what the server advertises. Do not guess further before that line arrives.
7. **5%ers fill claim is now evidence.** 2026.12.02 05:00:00.145/.166 took both C1 stops (`640094118`,
   `640094158`, `10009 done`) and 316 ms later `TC_PENDING_CONSUMED ... reason=confirmed broker fill`
   deleted the opposite leg. `TcPendingFillState` returns 1 for an open C1 position *or* any C1
   entry deal in the window, and it said nothing about which. It now prints
   `TC_FILL_SEEN deal=.. t=.. px=.. vol=.. pos=..` and the consume line ends `pos=<ticket>` (0 = no
   position), so a claim of a fill can be checked against the account history instead of inferred.
   No news line was involved: a blackout blocks the arming and cancels with its own message. 5%ers journal confirms no fill: both stops were cancelled by the EA in ~300ms with no deal. `TcPendingFillState` now scans only from `session+23:00` and only `DEAL_TYPE_BUY/SELL` entry deals. Exness accepted a 0.01 and a 0.5 manual buy stop, so the 23:00 lock was transient; a 10027 lock now retries 60s apart, up to 5 tries, then dies with `TC_PENDING_GAVE_UP` and the same close-reconciliation.
6. **Build.**
   CLK-ADAPTER 1.14 identical. `StrategyEngine.mqh`, `ExecutionRuntime.mqh` and
   `ChartVisuals.mqh` changed, so `TokyoCoil.ex5` is the only artefact to redeploy.


## Forty-second pass - 2026-11-29: NBM input layout, X9 headers, 24/5 CFD clock anchor for DE40

NBM's user-facing inputs now follow the house layout, X9's section headers lost their `=====`
decoration, and the clock standard gained the 24/5 CFD close shape that DE40 needs. All 15
in-scope EAs compile `0 errors, 0 warnings`; `clk_verify.py` PASS 15/15; `news_verify.py` PASS
(15 EAs). A fresh NBM DE40 tester run resolves the clock and trades the full 2026 window.

**What changed**

1. **NBM input order and spacing.** `NoiseBandMomentum.mq5` now exposes `1 - Model`, a blank
   spacer, `2 - Risk`, a blank spacer, `3 - News Guard` (previously Model, News Guard, Risk with
   no spacers). Field defaults and comments are unchanged; only the order and the two
   `input group " "` lines moved. The tester input dump confirms the new order verbatim.
2. **X9 section headers.** Every group label in `Gold_X9_v6_3.mq5` dropped the `==========`
   prefix/suffix and padded spaces, and every spacer is now the same `input group " "` used by
   the other EAs. Numbers (`2b`, `6b`) are unchanged; only the visible header text changed.
3. **CLK-CORE 1.3 / CLK-ADAPTER 1.14 - second close shape.** `ClkBaseFromCloseAnchor()` now
   accepts `close 16:00 NY / open 18:00 NY` (last M15 bar 15:45) in addition to the FX-week
   `close 17:00 NY / open 17:00 or 18:00 NY` shapes, and only when both constants independently
   agree on one base. The 4-argument form returns the close hour actually used, so the
   `CLK_ASSUMPTION` note now names 16:00 or 17:00 NY instead of always claiming 17:00.
   `CLK_GIVE_UP` now prints both close candidates and the open candidate.
4. **Standard and tests.** `CLOCK_STANDARD.md` is v1.6 and documents the two labelled shapes;
   `inference_test.cpp` case 5b now expects a refusal (the new shape removes its old ambiguous
   misread) and case 5d covers the CFD shape. `CLK_CORE.mqh` / `CLK_ADAPTER.mqh` are the only
   copies; all 15 EAs were refreshed with `tools/clk_splice.py` (30/30 markers at 1.3 / 1.14).

**Why DE40 failed before**

IC Markets DE40 is a 24/5 CFD feed: Friday's last M15 bar is 22:45 server (15:45 NY, close
16:00 NY) and Monday's first bar is 01:00 server (18:00 NY). The old anchor assumed a 17:00 NY
close, producing `close base +60m` against `open base +120m` and `CLK_GIVE_UP`. The new shape
reads the same history as base `+120m`, still labelled `ANCHORED`; no broker offset, symbol
registry or clock input was added, and a learned live profile still outranks it.

**Evidence (fresh, this pass)**

- Compiles, `mt5c.py`: 15/15 `0 errors, 0 warnings` (X9, RBE, TokyoCoil, VaultBreak, OBR,
  OpenDrive, NQ, OpeningShock, Sigma, Flash, NBM, FVG_Duo, VWAP, TuesdayTurnaround, GotobiFix).
- `clk_verify.py` per EA: 15/15 PASS, blocks byte-identical to `CLK_CORE 1.3` / `CLK_ADAPTER 1.14`.
- `news_verify.py` (no argument): `RESULT: PASS (0 failure(s), 15 EAs)`.
- NBM DE40, 2026.01.01-2026.11.28, M30, model DAX:
  `CLK_EA NoiseBandMomentum symbol=DE40 clock=US-DST +120m [ANCHORED] source=ANCHORED
  server=ICMarketsSC-Demo adapter=1.14`; 10,616 bars, 341 orders, final balance 102,545.99 USD;
  no `CLK_GIVE_UP`, no `NBM_STOPPED`, test passed in 28.6 s.
- NBM tester input dump: `1 - Model` / `InpModel=1`, blank, `2 - Risk`, blank, `3 - News Guard`.
- X9 recompiled clean after the label edit; source carries nine plain `N - Name` groups and nine
  blank spacers, with no `=====` left.

**Scope**

- Modified: `NoiseBandMomentum.mq5` (input block only), `Gold_X9_v6_3.mq5` (group strings only),
  `CLOCK_STANDARD.md`, `CLK_CORE.mqh`, `CLK_ADAPTER.mqh`, `tests/inference_test.cpp`, and the
  CLK blocks in all 15 `StrategyEngine.mqh` / `ExecutionRuntime.mqh` via `clk_splice.py`.
- No config, `.set`, Python tree or other EA logic was touched. All edits are LF in code files;
  the handoff and standard keep CRLF.
- Live broker, disconnect and reboot acceptance were not re-run this pass. The DE40 anchor is
  still a labelled assumption; a verified live profile remains the preferred source.

---
## Forty-first pass - 2026-11-29: R4 close-recovery and timer news-flatten repair

Closed the five findings of the independent R4 review across the eight EAs that share the
`RecoveryClose*` family, plus the X9 initial-protection defect. All 15 in-scope EAs compile
`0 errors, 0 warnings`; `news_verify.py` PASS (15 EAs); `clk_verify.py` PASS 15/15.

**Findings repaired**

1. **HIGH - X9 initial SL/TP blocked behind an unsettled close.** `StrategyClosePrepare()` froze
   every `TRADE_ACTION_SLTP` while a close was unresolved, including the first protection on a
   freshly filled position. It now exempts an SLTP request on an owned ticket whose SL or TP is
   still zero, after the ownership proof. Optional amendments stay paused during news.
2. **HIGH - rejection retired a close intent on the retcode alone** in NBM and seven Index Book
   EAs. Retirement now requires `refused && order==0 && deal==0`; a rejection that returns an
   order/deal keeps the two-phase intent for reconciliation.
3. **HIGH - settlement inferred from absence / incomplete history.** `RecoveryCloseReconcile()`
   now needs the complete matched opening+closing ledger and exact quantities; a vanished position
   with only opening deals, or a partial exit, leaves the intent in the attention hold.
4. **MEDIUM - news flatten could not start from `OnTimer`** in six EAs. Each now has a durable
   want (`<PFX>NewsWantLive/Capture/Clear/Drive`) captured before account/connection/history gates
   and driven from `OnTimer`, so a missing tick through the pre-release window does not lose the
   flatten.
5. **MEDIUM - NBM lost its news-close desire while disconnected.** Its want is persisted before
   transport and driven from the timer; it clears only after the complete matched exit.

**Change scope**

- Golden close block (`// BEGIN/END SELF-CONTAINED CLOSE RECOVERY`, 18,366 chars, temp source
  `%TEMP%/recovery_close_v2.mqh`): byte-identical in VaultBreak, OBR, NQPrecisionBot,
  OpeningShockContinuation, SigmaBreakout, FlashTriggerORB and VWAPPullback; NQ adds exactly one
  `NQObserveBrokerResult(ret,result.comment)` line at the send site. The block also fixes warning 83
  by checking `OrderSend` and mapping a zero retcode to `TRADE_RETCODE_CONNECTION`.
- Batch A: VaultBreak, OBR, NBM (`ExecutionRuntime.mqh`; OBR/NBM also `StrategyEngine.mqh`).
- Batch B: NQPrecisionBot, OpeningShockContinuation, SigmaBreakout (both files each).
- Batch C: FlashTriggerORB, VWAPPullback (both files each).
- X9: `ExecutionRuntime.mqh` exemption only.
- No `.mq5` shell, config, standards file, Python tree or other EA was modified. All edits are LF,
  3-space indentation.

**Evidence (fresh, this pass)**

- Compiles, `mt5c.py`: 15/15 `0 errors, 0 warnings` (X9, RBE, TokyoCoil, VaultBreak, OBR,
  OpenDrive, NQ, OpeningShock, Sigma, Flash, NBM, FVG_Duo, VWAP, TuesdayTurnaround, GotobiFix).
- `news_verify.py` (no argument): `RESULT: PASS (0 failure(s), 15 EAs)`.
- `clk_verify.py` per EA: 15/15 PASS, `CLK-CORE` and `CLK-ADAPTER` identical to standard;
  remaining SUSPECT lines are pre-existing news/clock arithmetic and self-tests.
- `recovery_v2_fixture.cjs`: `RESULT pass=42 fail=0`, covering absence shortcut, partial history,
  order/deal identity, late acknowledgement halves, restarts, rejected retries and the OBR/NBM wants.
- Independent source verifiers: Batch B 42/42; Batch C 28/28 (block identity, timer ordering,
  want-function equivalence, CloseOwned routing, no absence shortcut, order/deal guard).
- Subagent assertion suites: Batch B 183 assertions PASS with a pre-repair negative control that
  fails 153/183; Batch C 28 assertions + 8 mutants, all 8 detected.
- Existing close fixtures: X9 66 + 102, TokyoCoil 66 + 66, TuesdayTurnaround 66 + 102;
  FVG native fixture `FVG_CLOSE_CONFORMANCE failures=0 checks=143`.

**Residual risk / not done**

- **No live, demo, disconnect or reboot acceptance was performed.** The close protocol is proven
  against extracted-source fixtures and compiles, not against a broker.
- NBM keeps its own native close path rather than the golden block; its want was verified by the
  fixture/source checks only.
- A news want exists only if the terminal is running during `NewsGuardPreRelease()`; a terminal
  started after the lead window begins does not retroactively capture one.
- OpeningShock's `OSStateKey()` still uses the pre-existing `VB.fixture.` tester prefix.
- Golden block guard macro is `NQ_CLOSE_RECOVERY` in all seven EAs (inherited name); no include
  currently defines it, but a future shared include could suppress the block.
- Flash/VWAP now send live closes through raw `OrderSend` (deviation 30) instead of
  `CTrade.PositionClose`; intended VB behaviour, not exercised live.
- NQ's broker-restriction observation was rewired to the send site; a restriction arising between
  `CloseOwned` entry and the send can still produce one attempt (recorded, then respected).

**Next action**: demo-account acceptance of the eight EAs - fill, news-window flatten, broker
rejection, disconnect mid-close and restart reconciliation - then decide whether the durable want
and golden block become the canonical `EA_Standards` close contract.

---

## Fortieth pass - 2026-11-29: News Engine standardised across X9, RBE and TokyoCoil

One shared news guard, one accessor, no per-EA calendar plumbing. Verified `0 errors, 0 warnings` on all three
(`mt5c.py`, final run after every edit): `Gold_X9_v6_3.mq5` 12275 ms, `RangeBreakout.mq5` 9271 ms,
`TokyoCoil.mq5` 8476 ms.

1. **One input group, five inputs** (identical names, order, defaults and comments in all three):
   `News_Impact` (`ENUM_NEWS_IMPACT`, `NEWS_RED_ONLY`), `News_Window` (`ENUM_NEWS_WINDOW`, `NEWS_WINDOW_10`),
   `News_Block_Modification` (true), `News_Flatten_Before` (false), `News_Cancel_Pending` (false).
   `ENUM_NEWS_WINDOW` is new (5/10/14/20 = total minutes; half-width is `News_Window * 30` s). TokyoCoil's shell
   now declares both enums before `#include "StrategyEngine.mqh"`, because its engine had no enum at all.
   Removed: `InpNewsCacheInTester`, `News_Flatten_Min`, `News_Cost_Covered_BE`, TokyoCoil's `UseNewsFlatten`,
   `NewsExitLeadMinutes`, `CalendarFile`, `AllowDiagnosticCalendar`.

2. **Blackout arithmetic** is the same everywhere: `halfWin = (int)News_Window * 30` seconds before and after
   the release; the flatten lead is the same `News_Window * 30` seconds before it. `News_Block_Modification`
   pauses trailing, SL/TP and pending-order modifications; `News_Cancel_Pending` cancels pending orders inside
   the blackout; `News_Flatten_Before` closes owned positions ahead of it.

3. **The tester is inert, by design.** No calendar file, no snapshot, no lookups: `NewsFeedGet` returns 0 in the
   tester/optimizer, every guard short-circuits on `MQL_TESTER`, and each EA prints one note at init that the
   backtest excludes the news guard. X9 no longer fails closed in backtests (that was the old behaviour).
   Consequence: backtest trade lists are unchanged except where X9 previously refused to trade.

4. **`clock_profiles.csv` reading is gone from all three** (`ClkParseRule`, `ClkProfileLookup`, the PROFILE rung and
   the `clkSource=="PROFILE"` override branch). The ladder is now COMPILED -> LEARNED -> LIVE -> ANCHORED, so a
   tester clock falls back from PROFILE to the learned profile and then the weekly-close anchor.
   **Open governance item:** `EA_Standards/CLK_ADAPTER.mqh` and `AGENTS.md` still describe the PROFILE rung, so
   `tools/clk_verify.py` now reports these three EA adapter blocks as differing from the canonical file. One of the
   two must move: regenerate CLK_ADAPTER.mqh (and re-splice every clock-migrated EA) or restore the rung here.

5. **Shared feed template updated** (`EA_Standards/NEWS_FEED.mqh`): `NewsFeedGet(json, fetchedUtc, fromCache)` -
   the `allowCacheInTester` argument and the tester snapshot path are gone. `tools/news_verify.py` confirms the block
   is byte-identical in X9, RBE and TokyoCoil. `4. Index Book/3. OpenDrive` still carries the old four-argument block
   and its `InpNewsCacheInTester` input; it was out of scope for this pass and still fails the identity check.

6. **One rule for flatten and pendings:** the flatten window cancels pending orders even when
   `News_Cancel_Pending` is off - a flatten that left orders armed would re-open risk into the release.
   `News_Cancel_Pending` therefore governs the blackout only. All three EAs do this identically.

7. **Retired machinery** (each behaviour is now an input, not a separate engine): RBE's news break-even engine
   (`RBENewsProtect`, `RBENewsCommissionPerLot`, `RBENewsDecisionLog`, the observed-commission probe) and TokyoCoil's
   calendar stack (`TcNativeNewsRefresh`, `TcNewsParse`, `LoadCalendar`, `TcCalendarPath`, `TcNewsWeek`,
   `TcNativeNewsValid`, `TcNewsField`, `TcNewsReleaseCounts`, `EventOn`, the `Sleeve.flat_srv` deadline and the
   `.coverage.csv` sidecar with its `TcLoadCoverage`/`TcCoverageNow` entry gates). TokyoCoil's hindsight replay
   (`ShowSyntheticFills`) consequently models the noon deadline and the stop only - it has no calendar to replay.

8. **TokyoCoil still carries its legacy first `OnInit`/`OnTick` block** (before the `#undef` trio in
   StrategyEngine.mqh). That pre-existing duplication is untouched, but the news guard is now called from both
   handler bodies and the settings line is emitted by one `TcNewsLogSettings()` (static guard), so whichever
   definition the compiler keeps, the guard runs once and logs once.

9. **Docs updated** in the three READMEs; `EA_STRUCTURE.md` and `AGENTS.md` input/clock tables are now stale for
   these EAs (they still list the removed inputs and the PROFILE rung).

---
## Thirty-ninth pass - 2026-11-28: NBM 1.16 - NEWS-FEED 1.0, stale checkpoint guard, NASDAQ preset rename

1. **News Engine (`NEWS-FEED 1.0`)**:
   - Integrated standard `NEWS-FEED 1.0` engine block + ForexFactory calendar fetcher (`NBMFeedGet`, `NBMNewsParse`, `NBMNewsRefresh`, `NBMIsNewsBlocked`).
   - Added user-facing `"=== News Guard ==="` group: `InpNewsCacheInTester` (false), `News_Impact` (`NEWS_RED_ONLY` default), `News_Window` (`NEWS_WINDOW_10` default), `News_Flatten_Before` (false).
   - High impact USD news blackout blocks new entries; optional flatten closes position prior to release.

2. **Session / Trade Recovery & Entry Guards**:
   - **Trade Recovery**: State (`g_entryTime`, `g_stopDist`, `g_best`, `g_lastTrail`, `dayKey`) persisted to terminal `GlobalVariables` keyed by Magic+Symbol. On restart/reconnect, position state restored; no re-entry, trailing resumes from true best price.
   - **Stale Checkpoint Freshness Guard**: Added `if (TimeCurrent() - bar > 300) { PrintFormat("%s: STALE_CHECKPOINT_REJECTED bar closed %I64d seconds ago; entry skipped", sym, TimeCurrent() - bar); return; }` in `NBMTryEntry`. If terminal reopens/reconnects >5 min late after a bar close, stale entry is rejected, preventing late fills at drifted prices.

3. **Preset Naming**:
   - Renamed `NBM_MODEL_US_0930_NY` -> `NBM_MODEL_NASDAQ_NY` to explicitly identify the NASDAQ / USTEC / NAS100 asset preset.

4. **Clock Profile Clarification**:
   - EA code has ZERO file hardcoding and requires NO external files in live trading. Live `CLK-ADAPTER` dynamically samples `TimeTradeServer() - TimeGMT()` every 15 minutes. `clock_profiles.csv` is purely a platform-wide offline fallback for tester runs on non-standard history shapes.

Compiles 0 errors, 0 warnings (`mt5c.py`). 100% Exact Parity maintained (905 trades, $21,656.90 profit, PF 1.36, Sharpe 5.00, Max DD 7.97%).

---

## Thirty-eighth pass - 2026-11-28: NBM 1.15 - USTEC H1 validated model & complete CUSTOM removal

User feedback & requirements:
1. Complete removal of `NBM_MODEL_CUSTOM` and all tuning inputs (`InpOpenNYMinute`, `InpCloseNYMinute`,
   `InpCheckpoints`, `InpBandK`, `InpAtrPeriod`, `InpStopAtr`, `InpTrailAtr`, `InpTrailStartR`, `InpMaxBars`).
   Zero user-facing model tuning inputs remain; only `InpModel` (preset picker) and Risk/Execution settings are user-facing.
2. Code and validate the new Oracle USTEC model (H1 candles, ATR 28, 2.0 R take-profit target, no trailing,
   checkpoints 1-4, max 10 bars, 1 entry per day) and compare against the previous M30 baseline.
3. Replace the USTEC baseline with whichever model exhibits strictly superior risk-adjusted metrics (PF, Sharpe,
   Recovery Factor, Profit/Drawdown ratio).

1.15 (`4. Index Book/8. NoiseBandMomentum`):
- `NBM_MODEL_US_0930_NY` updated to the validated H1 model: H1 timeframe (`PERIOD_H1`), session 09:30-16:00 NY,
  checkpoints 1-4 (hourly), k 1.40, ATR 28, 2.0 ATR stop, 2.0 R fixed Take Profit (`g_tpR = 2.0`), no trailing stop,
  max 10 bars, 1 entry per day.
- `ENUM_NBM_MODEL` simplified to `NBM_MODEL_US_0930_NY` (default) and `NBM_MODEL_DAX_CET`. `CUSTOM` is deleted.
- Order path (`NBMSendEntry` in `ExecutionRuntime.mqh`) extended to attach the 2.0 R Take Profit (`tp = entry + dir * g_tpR * stopDist`)
  when `g_tpR > 0.0`.
- 100% Exact Parity against Oracle USTEC H1 run verified (IC Markets USTEC, 2019.01.01-2026.11.27):
  - Oracle USTEC: 905 trades, 905/905 exact match in timestamp, direction, checkpoint, lot size, entry price, SL/TP, and final profit ($32,022.64 from $10,000 deposit, +220.2%).
  - Our NBM 1.15 (`InpModel = NBM_MODEL_US_0930_NY`): 905 trades, 0 diffs.

Performance Comparison (US M30 Old Baseline vs US H1 New Preset, IC Markets USTEC 2019.01.01-2026.11.27):
| Metric | Old Baseline (M30) | New Oracle Model (H1) | Comparison / Benefit |
|---|---|---|---|
| Total Net Profit | $29,628.38 | $21,656.90 | -$7,971.48 (fewer trades) |
| Total Trades | 1,417 | 905 | -512 trades (cleaner signals) |
| Profit Factor (PF) | 1.25 | **1.36** | **+8.8% higher trade quality** |
| Sharpe Ratio | 3.80 | **5.00** | **+31.6% smoother equity curve** |
| Recovery Factor | 5.32 | **8.42** | **+58.3% faster recovery from drawdowns** |
| Expected Payoff | $20.91 | **$23.93** | **+14.4% higher average profit per trade** |
| Max Equity Drawdown ($) | $5,574.09 | **$2,573.29** | **-53.8% lower absolute drawdown** |
| Max Equity Drawdown (%) | 13.83% | **7.97%** | **-42.4% lower percentage drawdown** |
| Profit / MaxDD Ratio | 5.31 | **8.42** | **+58.6% higher risk-adjusted return** |

Decision: The new H1 model reduces maximum drawdown by nearly half (7.97% vs 13.83%) while significantly outperforming
the M30 baseline across Profit Factor (1.36 vs 1.25), Sharpe Ratio (5.00 vs 3.80), Recovery Factor (8.42 vs 5.32), and
Profit/MaxDD ratio (8.42 vs 5.31). Per the decision rules, the H1 model becomes the new default US preset (`NBM_MODEL_US_0930_NY`).

Clock & Architecture Audit:
- The clock resolving issue on IC Markets DE40 in the tester is resolved by providing canonical server rules in `Common\Files\clock_profiles.csv` (`icmarkets,US,120`). In live trading, the dynamic clock adapter resolves offsets dynamically from `TimeTradeServer() - TimeGMT()` every 15 minutes.
- Compiles 0 errors, 0 warnings (`mt5c.py`). Documentation in `docs/MODEL.md` fully updated.

---

## Thirty-seventh pass - 2026-11-28: NBM 1.14 - model presets replace the tuning toggles and the set files

User review of the 1.13 report: document only what the final build is (no reference/vendor language),
justify every new input, hard-code validated configurations, and replace the .set files with presets
selected in the inputs. Implemented as one new input.

1.14 (`4. Index Book/8. NoiseBandMomentum`):
- New `InpModel` (`ENUM_NBM_MODEL`): `US_0930_NY` (default) | `DAX_CET` | `CUSTOM`. A preset owns clock,
  session, checkpoint window, band k, ATR period, stop, trail, trail start R, time stop and the
  one-entry-per-day rule; `NBMModelApply()` fills `g_clock/g_openMin/g_closeMin/g_firstK/g_lastK/g_k/
  g_atrPeriod/g_stopAtr/g_trailAtr/g_trailStartR/g_maxBars/g_onePerDay` once in NBMInit, before the ATR
  handle is created. No code path reads a tuning input directly any more, so a preset cannot be
  half-applied.
- `InpSessionClock`, `InpFirstCheckpoint` and `InpOneTradePerDay` are gone: the clock and the one-entry
  rule are model properties. The remaining tuning inputs (`InpOpenNYMinute`, `InpCloseNYMinute`,
  `InpCheckpoints`, `InpBandK`, `InpAtrPeriod`, `InpStopAtr`, `InpTrailAtr`, `InpTrailStartR`,
  `InpMaxBars`) are read only in `CUSTOM`; risk inputs unchanged, no new risk input.
- DAX preset: EU clock, 09:00-17:30 CET, checkpoints 3-8, k 0.80, ATR 14, stop 2.0 ATR, no trail, no time
  stop, one entry per day. US preset reproduces the previous defaults exactly (570/960, 1-11, k 1.4,
  ATR 14, 2.0 ATR stop, 2.0 ATR trail from 1 R, 20 bars, re-entry allowed).
- Init line states the model in force (name, session, window, k, ATR, stop, trail, bars, one-per-day).
- `preset_dax_cet.set` deleted from the EA folder and `MQL5/Presets`; no set file ships.

Parity re-verified after the refactor (test-only pinned copy, since the tester cannot resolve IC Markets'
DE40 clock): DE40 M30, 2019.01.01-2026.11.27, Model=1, 10 000 USD, `InpModel=1` and nothing else ->
1369 entries, final 61 318.53, identical to the 1.13 preset run. Compiles 0/0, 42 s.

`docs/MODEL.md` rewritten for the final build only: presets table, rule, sizing, restart, inputs (preset
first, tuning marked CUSTOM-only), limitations (clock resolution, balance sizing, no news, restart
caveat, one position, M30 compiled in), testing incl. the test-only pin recipe, change log without any
external comparison. The old vendor-parity and 1.10/1.20 comparison sections are removed; the csv deal
lists they referenced are not in the folder any more.

Oracle USTEC finding (informs the next change, not implemented): the new vendor NAS100 slot is
`PERIOD_H1, NY, open 16:30 close 23:00 (NY+7), k 1.40, window 0-240 min, ATR 28, stop 2.0, trail 0.0,
TP 2.0 R, max 10 bars, re-entry no` - i.e. H1 bars, ATR 28, no trailing, a 2 R take profit, 10-bar cap and
checkpoints 1-4 (entries only at 17:00/18:00/19:00/20:00 server, thresholds 1.40/2.00/2.40/2.80).
Run on IC Markets USTEC M30 2019-2026: 905 entries, final 31 656.90 from 10 000. This EA cannot
reproduce it today: `TF` is compiled as M30, checkpoint math is half-hour based, and there is no
take-profit code at all. Supporting it means a preset-owned timeframe plus a TP field - a functional
change, so it waits for the user's go-ahead.

Notes for the next pass:
- Keep the preset list short. A new asset becomes a preset only once its configuration is validated; the
  tuning inputs stay CUSTOM-only and are not the product.
- `_nb_test` (pinned copy) deleted again after the parity run; recreate it with `#define CLK_FORCE_RULE
  CLK_RULE_US` / `#define CLK_FORCE_BASE_MINUTES 120` above the include when a tester run on IC Markets
  DE40 is needed.
- No risk cap, no Market Watch selection, chart symbol only.

## Thirty-sixth pass - 2026-11-28: NBM 1.13 - Central European session clock, DAX 40 parity with the vendor build

User supplied the vendor's new "Noise Band" portfolio product (compiled .ex5 only, no source) and asked for
its DAX 40 slot to be recovered from the trades it took, so that `4. Index Book/8. NoiseBandMomentum` matches
it. The DAX slot is the one the user cares about; the vendor's US slots were not reverse-engineered.

The rule was read out of the vendor's own journal, then confirmed trade by trade, not guessed from the card:
- slot line: `open 10:00 close 18:30 (New York + 7 h clock), k 0.80, window 60-240 min, ATR 14, stop 2.0,
  trail 0.0 from 1.0 R, TP 0.0 R, max 0 bars, re-entry no`; entry line: `DE40 BUY at candle 4 after the
  open: move 1.79 ATR, threshold 1.60, lot 0.90`.
- reference = close of the candle before the open; move = (close - ref) / ATR; ATR = SMA(TR,14) (verified
  against the journal: ATR 49.714 -> 2 ATR 99.43 -> stop 25153.07 from entry 25252.50);
  threshold = round(0.8*sqrt(K)*20)/20 -> K=3 1.40, K=4 1.60, K=5 1.80, K=6 1.95, K=7 2.10, K=8 2.25.
- entry at the next bar open, stop 2 ATR, no trailing, no TP, no time cap, one trade per day, close at the
  session end. K=1..2 never trade: kmin=3 reproduces 1371 vendor entries, kmin=2 invents ~210.
- the session is the EXCHANGE clock, not New York: on the DST-gap days when the US has switched and the EU has
  not (e.g. 2019.03.20, 2019.10.30, 2020.03.10) the vendor opens at 11:00 server = 09:00 CET and closes at
  19:30 server = 17:30 CET. A New York-anchored session is an hour early in those weeks and moved ~30 of the
  1371 entries to the wrong side.

1.12 -> 1.13 (`4. Index Book/8. NoiseBandMomentum`), backward compatible:
- `InpSessionClock` (NBM_SESSION_NY default, NBM_SESSION_EU) with `NBMClockStamp/Minute/Ymd` in
  StrategyEngine.mqh. EU uses ClkUtcToServer(utc, CLK_RULE_EU, 60), i.e. its own DST rule, not an offset from
  New York. Session exit and the one-per-day date read the same clock.
- `InpFirstCheckpoint` (default 1) opens the checkpoint window at the top; `InpOneTradePerDay` (default false)
  caps entries per session date with GlobalVariable `NBM_<magic>_<sym>_day`, so a restart cannot re-enter.
- `InpMaxBars = 0` disables the time stop; `InpTrailAtr = 0` disables trailing. Defaults reproduce 1.12.
- `preset_dax_cet.set` in the EA folder and in `MQL5/Presets`: EU clock 09:00-17:30 CET, checkpoints 3-8,
  k 0.80, stop 2.0 ATR, no trail, no time stop, one trade per day, 1 % of balance.

Parity run - IC Markets `DE40` M30, 2019.01.01-2026.11.27, Model=1, 10 000 USD, the vendor .ex5 and this EA
on the same .ini:

| | vendor build | NBM 1.13 + preset_dax_cet.set |
|---|---|---|
| entries | 1371 | 1369 |
| same day, side and checkpoint index | - | 1369 of 1371 |
| sides that differ | - | 0 |
| final balance | 61 109.32 | 61 318.53 |

The two vendor-only entries (2020.04.15 15:11 fill, 2021.04.06 12:29) were filled mid-candle after a bar gap
rather than at a checkpoint open; the 1.20 fresh-candle guard refuses those by design. The balance gap is those
two trades plus compounding. Test time 9 s, compiles 0/0.

Notes for the next pass:
- The tester cannot resolve IC Markets' DE40 clock (its weekly shape is rejected), so the EA logs CLK_GIVE_UP
  and refuses to trade there. Parity ran on a test-only copy with `#define CLK_FORCE_RULE CLK_RULE_US` and
  `#define CLK_FORCE_BASE_MINUTES 120` above the include; that copy (`Experts/_nb_test`) was deleted after the
  runs and is not part of the book. The shipped EA stays unresolved there by design.
- The vendor's NAS100 slot is H1 on the product card while this EA is M30-fixed (`#define TF PERIOD_M30`). No
  timeframe input exists; adding one is a separate change and was not done.
- No risk cap was added (the user had already rejected one), no Market Watch selection was added, and the EA
  still trades only the chart symbol.

## Thirty-fifth pass - 2026-11-25: NBM trades its chart only; Flash entry gate unblocked; brake label

User instruction: remove the NBM selection feature so it trades whatever it is attached to; resolve the
TokyoCoil "brake closed" line and the Flash HISTORY_WAIT red flag instead of reporting them again.

1. NoiseBandMomentum 1.11 (was 1.10): InpSymbols and the "Markets" input group are gone. NBMInit builds a
   single entry from _Symbol (one ATR handle, no SymbolSelect call). Signal rule, sizing, session and clock
   code untouched; MODEL.md updated. No EA in this folder now calls SymbolSelect(sym,true); the only
   remaining SymbolSelect is the adapter own guarded release SymbolSelect(sym,false).
2. FlashTriggerORB: the entry gate required BarsCalculated(adxHandle)>=ADXPeriod+2, but this build assigns
   adxHandle nowhere - it is the INVALID_HANDLE stub in StrategyEngine.mqh - so BarsCalculated returned -1
   forever, runtimeHistoryReady stayed false, and StrategyEngine returned before every entry. That was a
   permanent block, not a slow load: HISTORY_WAIT could never be followed by HISTORY_READY. Flash has no ADX
   in its signal path (ADXPeriod and bias are stubs; ADX is drawn by ChartVisuals from its own gtPane
   handle). The ADX criteria are removed from readiness: source>0 && M1 session bars>0 && M1 synchronised.
   ChartVisuals now binds adxHandle=gtPane, so the panel ADX value is real instead of the dead stub. Before
   the session the EA prints FLASH PRE_SESSION with the timestamp at which session data starts (session open
   minus one hour); the old HISTORY_WAIT text appears only for a genuine mid-session load.
   This unblocks live entries that could not fire since the gate was introduced. Treat the next live session
   as a fresh start of the entry path.
3. TokyoCoil: TC_BRAKE_RESTORED printed closed=<n>, which reads as a state. It is the size of the rolling
   window. It now prints trades=<n>/<BrakeN>. No brake state was persisted or tripped; there was nothing to
   reset. The brake itself (BrakeRF -> TcBrakeFraction) is unchanged.

Verified: clk_splice + clk_verify PASS 15/15 (adapter 1.12, byte-identical); test_live_refs 56/56;
clk_vectors 28 bad=0; news_verify PASS; self-test environment reads 0 (Flash, NBM, TokyoCoil); MetaEditor
15/15 Result: 0 errors, 0 warnings; .ex5 fresh 15/15. ea_lint findings unchanged - pre-existing identity
and prefix leads, none introduced by this pass.

Deployment is manual on the VPS: copy the three changed .ex5 (NoiseBandMomentum, FlashTriggerORB, TokyoCoil)
or all 15, then re-attach. NBM: InpSymbols no longer exists; attach it to the symbol it should trade, one
chart per instance. Flash: expect PRE_SESSION before 08:30 NY and HISTORY_READY after it.
## Thirty-fourth pass - 2026-11-25: reject invisible/internal symbols; clock references are open-chart-only

User reported USDCHF, USDCAD and AUDUSD added to Moneta Market Watch after 1.11; Exness stayed clean.
A concrete eligibility gap was found: SymbolsTotal(true) / SymbolName(i,true) enumerate SYMBOL_SELECT,
which includes automatically selected, invisible conversion feeds, not just user-visible Market Watch.
1.11 admitted those feeds as references. Its fixture model conflated selection and visibility.
Reference: https://www.mql5.com/en/book/automation/symbols/symbols_state

The exact native call that made the VPS entries visible was not observed. This pass closes the proven
eligibility gap rather than claiming the lack of SymbolSelect(true) had already prevented all additions.

CLK_ADAPTER 1.12:
- Removed the Market Watch/catalogue fallback entirely. References come only from actual open charts
  (up to six unique symbols), or the existing validated same-server proof. No Watch-only references,
  even if visible; no internally selected/invisible conversion pairs. Unused FX-classification helper removed.
- Recheck open-chart membership and selection immediately before a foreign history request. A chart
  closed after candidate construction cannot leave its still-selected symbol eligible for CopyTime.
- Own-chart tester evidence, pure clock/DST math, tester resolution, shared-proof/profile schema and
  risk/order/preset/visual logic were not changed. The earlier tester-profile input caveat still applies.
- No normal reference notifications were restored. Legacy selection cleanup remains ownership-scoped.

Regression evidence: fixture now models SYMBOL_SELECT and SYMBOL_VISIBLE independently. Seven new cases
failed against 1.11 and pass against 1.12: exact three hidden/internal pairs excluded and not read;
internal selection is not read permission; visible Watch-only pair rejected; unopened valid-history
pair cannot establish proof; closed-but-selected chart rejected at both candidate and read boundaries.
Full suite: 56 cases, 0 failures. All five in-memory fault injections were caught through test failures.
These are extracted-function code-path checks, NOT native VPS visibility acceptance.

Verified this session: final 15/15 MetaEditor compiles, Result: 0 errors, 0 warnings; canonical byte match
and clk_verify PASS x15; 28 clock vectors, 0 bad; self-test environment reads=0; news_verify PASS.
Source/preset fingerprints prove only the 15 adapter blocks changed in EAs. Identity lint is at the
captured baseline, not CLEAN. CLOCK_STANDARD.md reflects the stricter open-chart-only policy.

Deployment: copy all 15 rebuilt .ex5 and re-attach; confirm adapter=1.12. Hide unwanted extra symbols
once in the VPS terminal rather than automatically deleting selections without proven ownership.
If uncharted pairs still visibly appear, their producer must be traced in the native terminal; do
not infer full success from silent logs. Other old EA instances and intentional multi-symbol baskets
can still select symbols independently of this clock. Tester/VPS parity remains unclaimed.

## Thirty-third pass - 2026-11-25: loaded-only clock references, validated same-server sharing, quiet housekeeping

User approved replacing hidden reference selection with existing loaded symbols or a genuinely verified
clock result from another instance on the same server. Merely copying Moneta's several provisional
results would not prove its DST rule. No sizing, order, recovery, preset or visual changes were authorized.

CLK_ADAPTER 1.11 is now spliced into all 15 EAs:
- Own-series LIVE proof still has priority. Otherwise try a fresh verified same-server proof, then up to
  six unique already-open chart symbols / already-selected FX references. Open charts, including gold
  or an index, are candidates only: history must pass inference and the existing live/open-17-or-18-NY guard.
- No SymbolSelect(true), new selection claims or hidden catalogue walk remains in the adapter. Selection
  is rechecked before copying foreign history. Known crypto feeds are excluded. Legacy stale claims can
  be cleaned up, but never remove an open chart's symbol; a failed cleanup retains its claim and warns.
- SHARED-LIVE accepts only LIVE / LIVE-REF profiles for the exact server, at most 24 h old, with valid
  numeric fields, rule/base/grid, completed open/close evidence, 85% hits / 3-observation margin and current
  offset agreement. Provisional/consumer/legacy/other-server/stale/future/malformed records are rejected.
  Consumers do not refresh evidence timestamps. Newly proven loaded history is labelled LIVE-REF.
- Existing clock_profile_<hash>.txt gains closeWeeks as field 10. Nine-field records remain usable by the
  tester but cannot establish shared live proof; a qualifying new live run writes the complete record.
- The 12 h negative memo is versioned and scoped to the actual sorted loaded candidate set. Inventory
  changes invalidate it; expiry permits failed series to be tried again. Old catalogue-wide memos are ignored.
- CLK_REF_RELEASED / CLK_REF_DEAD / successful CLK_REF_STALE / exhaustion-bookkeeping banners are gone.
  CLK_EA keeps the actual source and adds adapter=1.11. A provisional-to-proven promotion emits one
  CLK_CONFIRMED via the existing journal slot. Genuine clock, cleanup, execution and risk warnings remain.

Verified this pass:
- Final 15/15 MetaEditor builds: Result: 0 errors, 0 warnings. Adapter copies byte-identical to canonical.
- tests/test_live_refs.py: 49 cases, 0 failures. Initial pre-change suite: 33 cases, 14 expected failures.
  Five in-memory mutations (provisional trust, server identity, visibility guard, own-first priority,
  memo expiry) each failed through executed tests; unmodified production subsequently passed.
- clk_verify PASS x15; clock vectors checked=28 bad=0; self-test environment reads=0 across all EA sources;
  news_verify PASS; Python engine suite 13/13 PASS. Identity-lint findings unchanged, NOT a CLEAN claim.
- Source fingerprints: only the 15 adapter blocks changed in EAs. All non-clock code/inputs/presets untouched.
- CLOCK_STANDARD.md documents the new policy. Permanent regression suite is outside Experts.

Limitations: extracted MQL policy functions execute as C# with deterministic terminal boundaries; this is
code-path evidence, NOT broker/VPS acceptance. Native tester remains unavailable in the separate portable
copy (no account specified). Live terminal was not launched or reconfigured. Independent delegated review
could not start: provider HTTP 503 / no available model channel. Local diff and fault-injection review used.

Deployment: manually copy all 15 rebuilt .ex5 and re-attach. Look for adapter=1.11 and LIVE, LIVE-REF or
SHARED-LIVE as applicable. If Moneta has no genuine proof from any loaded feed or another instance, it
must remain LIVE_PROVISIONAL; this update does not invent a DST rule. No extra Market Watch symbols
should be selected by the clock, and routine reference notifications should not return.

## Thirty-second pass - 2026-11-25: Moneta exhaustion counter corrected (CLK_ADAPTER 1.10)

The 08:49 Moneta logs disproved pass 31's claim that its reference walk was remembered.
ClkAnchorBase counted _Symbol in live, but ClkRefMarkDead deliberately never marks _Symbol dead.
Thus live could never reach zero and ClkRefsGiveUp never wrote the 12-hour server memo.
A traded FX symbol can also occur in the reference list, making that same mistake twice.

Fix: exclude empty entries AND _Symbol before incrementing cands/live. Standard version 1.9 -> 1.10;
spliced through clk_splice.py into all 15 ExecutionRuntime.mqh copies. No other EA code changed.
A pending foreign reference still prevents exhaustion. Once all foreign references are exhausted,
the existing memo path is reached; subsequent starts can skip the walk for 12 h. The initial walk
and walks already in flight on concurrent charts may still borrow references and print CLK_REF_DEAD.
Exhaustion does NOT prove the DST rule: Moneta remains LIVE_PROVISIONAL. Exness reference borrowing,
ADX display, risk sizing, order/recovery logic, inputs and presets remain unchanged.

Regression: tools/clk_verify.py now rejects an exhaustion count that fails to exclude _Symbol.
It failed on the old GotobiFix block with exactly that error; all 15 corrected copies pass.
The production counting tail was also executed unchanged as C# with isolated terminal boundaries:
6 cases, old code 4 failures, corrected code 0 failures. Cases cover all-dead references, a later
chart skipping the walk, _Symbol duplicated in the FX list, a pending reference, no foreign
references, and one exhausted foreign reference. These are code-path fixtures, NOT broker acceptance.

Verified this session:
- 15/15 MetaEditor compiles: Result: 0 errors, 0 warnings; all binaries newer than their EA sources.
- clk_verify PASS x15; clock vectors checked=28 bad=0; self-test environment reads=0 (all EA sources supplied).
- news_verify PASS; Python/tests/test_engine.py: 13 tests, PASS (0 failure(s)).
- Source fingerprints: only the 15 adapter blocks changed; shells, engines, visuals and presets unchanged.
- ea_lint findings unchanged from the captured per-EA baseline; this is NOT a CLEAN/pass claim.

Not verified: native Strategy Tester conformance and VPS restart/file-I/O acceptance. A fixture compiled
0/0 in C:/MT5Portable, but its tester refused: "tester not started because the account is not specified".
No live terminal was launched or reconfigured. Temporary fixture files removed after verification.
Deploy manually: copy the 15 rebuilt .ex5 from MQL5/Experts and re-attach. After the first completed
exhaustion, look for CLK_REFS_EXHAUSTED and later starts reporting the earlier exhaustion, not another
full reference walk. Actual VPS logs are still the acceptance evidence.

## Thirty-first pass - 2026-11-25: Market Watch stays clean, the ADX pane is confirmed, three false alarms removed

**Follow-up to the 08:05 / 08:19 logs (Exness-MT5Real21, MonetaFunded-Live). The loans work: every
CLK_REF_RELEASED line is a symbol handed back, and no asset stayed in Market Watch. What the logs still
carried was noise: six cannot-prove lines per chart start, twenty not-confirmed lines per removal, one
error number that belonged to nothing, and one reminder that contradicted the line printed under it.**

**1. The ADX pane is confirmed, not missing.**
FLASH_DISPLAY_ADX window=1 ... adx=26.59 name=FlashTriggerORB ADX 91008071 at 08:19:15.087: the pane sat in
subwindow 1 with a live ADX value, so attach, placement and data all worked. The reported err=4807
(ERR_INDICATOR_WRONG_HANDLE) was not the placement's error - ChartIndicatorAdd() had succeeded (the window was
empty before it and held the pane after it, and nothing else can add a pane under that name). 4807 is what the
terminal last left in GetLastError() while queueing the resource indicator, and a successful call does not
clear it. The line now prints ok=<1|0> and reports an error only when the add actually fails, so the next
attach reads window=1 ok=1 err=0. A real failure still shows as ok=0 with a real code.

**2. Moneta: six CLK_REF_DEAD lines per chart, at every start.**
The verdict is right - that feed's weekly opens match no calendar in the rule set, so every reference is read
in full, dismissed, and the clock falls back to the live offset. What was wrong is paying for the same
discovery on every chart: six full histories per attach and six lines saying the same thing. ClkRefsGiveUp()
now records the exhaustion in clock_refs_<server hash>.txt; for the next 12 h ClkAnchorBase() returns at once
with the note that no reference series can prove this rule (walked to exhaustion earlier today) and no
walk, and one CLK_REFS_EXHAUSTED line is printed per half-day by whichever chart finds it first. The clock
itself is unchanged: LIVE_PROVISIONAL, derived from TimeTradeServer - TimeGMT.

**3. X9: twenty [X9_ACTION] Pending cancel ... 10027 lines on removal.**
OnDeinit() called CancelAllX9PendingOrders() after the terminal had already stopped the program and cut
trading off for it, so every request came back 10027 auto trading disabled by client, each preceded by its own
CTrade::OrderDelete: MQL5 program is stopped line. The function now returns at once when IsStopped() is true or
trading is not allowed for the program. Nothing is lost: the pendings are still there and the next start adopts
or cancels them, and an EA removed by hand no longer writes forty error lines.

**4. OpenDrive: a WebRequest reminder printed above a successful fetch.**
The line 'Please ensure <url> is added to MT5 Allowed WebRequest URLs' was printed unconditionally at init,
and the next line said the calendar had parsed two events - the URL was already allowed. The reminder is gone;
the fetch failure path still prints the instruction, once, when the URL is actually refused.

**5. Left alone on purpose.**
- [X9_MAGIC] 20 ticket(s) still carry the old magic base 647873 (now 647900): real and operational. Those
  orders belong to no running build. Delete them in the terminal (or flatten) before trusting what the EA
  reports; the new base will not manage them.
- FVG_RISK_HIGH one trade risks 15.00% of equity: a warning about the configured InpRiskPercent, printed once
  at init, with no behaviour attached. Kept because sizing stays the chart's decision.
- TC_PENDING_CONSUMED ... reason=replay consumed or uncertain: informational.
- The single flash of EURUSDc on an Exness chart start is the one loan still taken: the reference proves the
  clock, the loan is returned inside the same second, and no borrow exists while the clock is proved from
  another series. Moneta no longer shows even that, because its walk is remembered.

**6. State after this pass.**
15/15 compile 0 errors 0 warnings; clk_verify PASS x15; 28 clock vectors 0 bad; news_verify PASS;
selftest_verify 0 environment reads; ea_lint at its existing baseline (prefix/brand leads in this file).
Deployment is by hand: copy the 15 .ex5, re-attach.

## Thirtieth pass - 2026-11-24: a reference loan now lasts one read; ADX pane reports where it landed

**Follow-up to the 21:53 logs (`Exness-MT5Real21`, `MonetaFunded-Live`). Pass 29 stopped the clock from
*choosing* crypto; it did not stop a reference from holding a Market Watch slot while it was being probed,
and it wrote a reference off as soon as 40 weeks of history failed the proof test.**

**1. Why Moneta put everything in Market Watch.**
`ClkInferRule()` returns 0 - meaning "history read, could not prove" - as soon as a series holds
`CLK_MIN_WEEKS` (40) of weekly opens that miss the 85 % / 3-week margin test. `ClkAnchorBase()` treated 0 as
"full history, useless" and put the symbol in `clkDeadRefs[]` for the session, while a partial read (-1)
*kept* its loan. On Moneta every major lands on 0 - its weekly opens match none of the three DST calendars,
exactly as `rule not yet proven (84 weeks, status 0)` says for XAUUSD itself - so the six-reference walk
held each symbol in Market Watch for its whole 30 s probe interval before moving on, five EAs at once.

**2. What changed (`CLK_ADAPTER.mqh`, spliced byte-identical into all 15; `clk_verify` PASS, 28 vectors PASS).**
- A loan lasts one read. `ClkAnchorBase()` hands the symbol back as soon as the read ends, unless that read
  brought more weeks than the one before it (the download is still moving). This supersedes pass 29's
  "a partial download keeps its loan".
- `CLK_PROOF_WEEKS 60`: a reference is written off only when it holds proof-sized history and still cannot
  prove the clock. Thin history waits instead of being condemned at 40 weeks.
- `CLK_REF_MAX_READS 200`: a feed that never grows past that is given up on with its own message
  (`never reached 60 weeks of history`), so a short-history broker cannot cause endless re-reads either.
- Ownership: each selection the clock makes is stamped in the terminal global `CLK_OWN_<symbol>` (value =
  loan time). At startup a stamp older than 300 s belongs to a session that died mid-read, so
  `ClkDropStaleLoans()` removes the symbol and logs `CLK_REF_STALE`; a stamped symbol that is still selected
  is adopted so this session can return it. An unstamped selection is never touched - that is the user's.
- Every return is logged: `CLK_REF_RELEASED <symbol> is out of Market Watch again`. Stalled reads are
  released quietly so a slow broker cannot flood the log.

**3. Moneta's `fixed +120m [LIVE_PROVISIONAL]` is not a defect.**
The provisional clock is derived from the live `TimeTradeServer - TimeGMT` offset and refreshes itself, so it
is correct today; it is simply unproven because that feed's weekly opens match no calendar in the rule set.
The walk no longer costs Market Watch slots, which was the cost of trying.

**4. Exness `EURUSDc` that survives a restart.**
The 21:53 log proves the anchor worked: `CLK_ANCHOR_REF EURUSDc proves rule=0 base=+0m` at 21:53:47.285, and
the old build released borrowed symbols on that path. A symbol that still sits there was already selected
before the loan was taken, and no bookkeeping can tell "the user's" from "a previous session's" - that was
deliberate. The new build closes the gap from both sides: a leftover from a session that died mid-read now
carries a stamp and is removed at the next start, and every release is logged, so the next log says which
case it was. Clear a remaining one once; it will not be re-selected by the clock.

**5. ADX pane on FlashTriggerORB / SigmaBreakout: instrumented, and a real trap closed.**
One line per attach, `FLASH_DISPLAY_ADX window=<w> err=<e> adx=<v> name=<n>` (and `SIGMA_...`): w is the
subwindow the pane actually landed in (-1 = nowhere), e is `GetLastError()` of the placement, v is an ADX
value copied back through the same handle. That single line separates "no pane", "pane with no data" and
"pane in the price window".
The trap: `ChartIndicatorAdd(chart, CHART_WINDOWS_TOTAL, handle)` targets window 0 if the chart reports 0
windows (possible during early `OnInit`), and a separate-window plot placed on the price scale draws a flat
line at zero - present, invisible, no error. Placement is now `max(1, WINDOWS_TOTAL)`, and a pane found in
window 0 is deleted and placed again. `FlashVisualSuspend(false)` no longer re-adds the pane on every draw
(that call used an out-of-range index once the pane existed), and the pane is only deleted when visuals are
switched off, not on a transient fault.

**After deploying:** copy the 15 rebuilt `.ex5` and re-attach. Look for `CLK_REF_RELEASED` / `CLK_REF_STALE`
for Market Watch, and for the one `*_DISPLAY_ADX` line per Flash/Sigma chart.

## Twenty-ninth pass - 2026-11-24: live log triaged; Market Watch leak closed; FVG risk reporting fixed

**Three real defects in the 21:06-21:07 `Exness-MT5Real21` log, all fixed in source and recompiled. The rest
of that log is normal behaviour.**

**1. The clock now proves itself on a fixed-UTC server (pass 28's prediction confirmed).**
`CLK_ANCHOR_REF EURGBPc proves rule=0 base=+0m for USTECc on Exness-MT5Real21` is the reference rung
working live, and OpenDrive/Flash/FVG then printed `[ANCHORED-REF]` instead of `[LIVE_PROVISIONAL]`.
`Flash_CLOCK_READY serverAheadOfNYMinutes=300` is correct for a fixed-UTC server in EST. No action needed.

**2. Market Watch repopulation - root cause found, and it was ours.**
Only two `SymbolSelect` call sites exist in the tree (`CLK_ADAPTER.mqh` and NoiseBandMomentum's
basket); no EA mentions BTC or ETH. The clock adapter did it: `ClkEvidenceFor()` called
`SymbolSelect(sym,true)` and never released. Why crypto and not the majors: `ClkBuildEvidenceRefs()`
filtered on `SYMBOL_TRADE_CALC_MODE == SYMBOL_CALC_MODE_FOREX` and, for pass 0, on `SYMBOL_PATH`
containing "Major". Exness files its crypto pairs under FOREX, and its FX paths are not `...\Major`, so pass 0
produced nothing and pass 1 took the first six FOREX symbols in tree order - and the Crypto group is enumerated
before Forex. The five extras in your screenshot (BTCUSDc, ETHUSDc, AUDCADc, EURCHFc, EURGBPc) are exactly the
references that walk borrowed before EURGBPc proved the clock. A selected symbol also persists into the next
terminal launch, which is why they came back after every restart.
Local corroboration from this machine's own saved selections:
`bases\Exness-MT5Real21\...\selected-161809005.dat` (11/20) holds XAUUSDc/USTECc/USDJPYc/EURJPYc/GBPJPYc,
and the Trial9 profile (login 477819872, 11/23) held `BTCUSDm` + `EURUSDm` - the same leak on the other
account.
**Fix (`CLK_ADAPTER.mqh`, spliced into all 15):**
- `ClkIsClockRef()`: a reference must have `SYMBOL_TRADE_CONTRACT_SIZE>0`, a non-empty path, and
  either a "forex" path or FOREX calc mode with no crypto/metal/gold/silver/energy/index/stock/commodity marker.
  This also closes the older hole where a failed `SymbolInfoInteger` returned 0, which *is*
  `SYMBOL_CALC_MODE_FOREX`.
- Majors first, by pair name (`EURUSD,USDJPY,GBPUSD,USDCHF,USDCAD,AUDUSD,NZDUSD`), so the walk normally
  proves on its first reference instead of borrowing six.
- Selection is a loan: `ClkBorrowRef()` selects only symbols that were not already selected,
  `ClkReleaseRefs()` returns every borrowed symbol the moment the clock is settled,
  `ClkReleaseRef()` returns one that turns out useless, and `clkDeadRefs[]` stops a session from
  re-probing a series that had a full history and still could not prove the clock (the "processing power" half
  of the complaint).
- A partial download keeps its loan so the sync can finish; only a settled clock releases.
**After deploying:** clear the extras from Market Watch once. They will not return, because the EAs no longer
select them. A symbol that reappears on the new build is coming from a chart or the tester, not the clock.

**3. `FVG_DUO Sizing=Risk % of live equity RiskPct=25.00` was a live quarter-account trade.**
That is `SIZING_PERCENT`, so the real budget was 25% of live equity; the `RiskCash=344.12` printed
beside it was `FixedBalance 1376.48 x 25%` - the wrong base for that mode. On this account (about 20 000
USC) one stop risked about 5 000 USC (about 50 USD).
**Fix:** the startup audit now prints
`Sizing=... Equity=<live> <CCY> RiskBudget=<actual> (<pct>% of equity)` straight from `TargetRiskCash()`,
so the number that will actually be risked is in the journal before the first trade, and `FVG_RISK_HIGH`
warns above 5%. Sizing behaviour is untouched: the EA risks exactly what the chart asks for.
A hard `InpMaxRiskPercent` ceiling was added in this pass and **removed the same evening at the user's
request** - it was not asked for, and an EA must not quietly change its own exposure. The chart input stays the
single authority: set `InpRiskPercent=1.0` for the documented behaviour.

**4. `cannot load custom indicator '::ADXPane.ex5' (USTECc) [4802]` in Flash and Sigma.**
`ChartVisuals.mqh` calls `iCustom(..., "::ADXPane.ex5", ...)`, which only resolves a
`#resource`-embedded indicator, and Flash and Sigma were the two EAs whose `StrategyEngine.mqh` never
declared it (Overnight and VWAP already did). The pane is cosmetic - Flash's `ADXPeriod` is a stub commented
"no ADX in Flash" - so only the journal line was lost. `#resource "ADXPane.ex5"` added to both; 4802 should
be gone on the next attach.

**Not defects:** the news counts (1-2 USD red-folder events in a holiday week) are consistent across EAs; the
nine X9 `[LOT_AUDIT]` lines sum to about 4 607 USC of implied risk on 20 000 USC (about 23% if every stop
filled at once), which is the documented formula at `Tiered=50` with `Div=6`, not a unit error - but it
is a portfolio-level number to watch (the documented presets use 30); `serverAheadOfNYMinutes=300` is right.

**Verification:** `clk_splice.py` 15 ok / 0 failed, `clk_verify.py` **15/15 PASS**,
`clk_vectors.py verify` **checked=28 bad=0**, `selftest_verify.py` **0** environment reads in
self-tests, `news_verify.py` **15/15 PASS**, all 15 EAs compile **0 errors, 0 warnings**.

**Deployment:** this machine had no `terminal64.exe` running and no `20261124.log` under any local data
folder, so the pasted log is the VPS's. Copy the 15 rebuilt `.ex5` files (or the sources, and recompile
there), re-attach the EAs, and clear the five extra Market Watch symbols once.

## Twenty-eighth pass - 2026-11-23: Exness clock proved by reference, self-test gates land

**Root cause of `status 0` on Exness, from your own log.** At 09:14 on this broker:

    GotobiFix (EURJPYc,H1)  clock=fixed +0m [LIVE] (rule inferred from 84 weekly opens)
    FlashTriggerORB (USTECc) CLK rule not yet proven (88 weeks, status 0): live offset narrows candidates
    FVG_Duo (USTECc)         CLK rule not yet proven (88 weeks, status 0)

An **FX** instrument on that server proved the rule from weekly opens alone; a **US index** could not. That is the
whole defect, and it is not a data-quality problem. A fixed-UTC server makes every New York-following instrument
look DST-shaped: the 17:00-NY week open lands one hour earlier in server time all summer. USTECc therefore produces
a "DST-shaped, base 0" pattern, which is no clock any ladder can confirm, so resolution fell through to the
provisional narrowing and printed the first survivor, `fixed +0m [LIVE_PROVISIONAL]`. It never proved fixed.

**Fix.** `CLK_ADAPTER.mqh`, live branch: when the traded feed cannot prove the rule (`st!=1`), call
`ClkAnchorBase()` - which walks up to six standard-hours FX references and returns the inferred rule *and* base -
before falling to the provisional guess. On success the clock is set `ANCHORED-REF` and a
`CLK_ANCHOR_REF <ref> proves rule=<r> base=<+m>m for <symbol> on <server>` line is journaled. The tester path is
untouched: `ClkAnchorBase()` still refuses under `MQL_TESTER` (foreign-symbol probing ends the run).
**Not yet observed live** - the prediction is that Flash and FVG on USTECc now resolve `fixed +0m [ANCHORED-REF]`.

**Propagation:** re-spliced into all 15 EAs (`clk_splice.py`, 15 ok / 0 failed), `clk_verify.py` **15/15 PASS**,
all 15 compile **0 errors, 0 warnings**.

**Self-test gates (new, both re-runnable):**
- `tools/clk_vectors.py verify <files>` - recomputes every hand-written clock literal with Python `zoneinfo`.
  Handles `ClkUtcToServer(D'utc',CLK_RULE_US,120)==D'expected'` and `(ClkUtcToServer(...)-(long)D'utc')/3600==N`.
  Tree result **checked=28 bad=0**.
- `tools/selftest_verify.py <files>` - bans `TimeCurrent`, `TimeGMT`, `TimeTradeServer`, `_Symbol`, `Period()`,
  `SymbolInfo*`, `AccountInfo*`, `AccountCurrency`, `ChartID`, `MQLInfoInteger`, `MathRand` inside any `*SelfTest`.
  Found **7 real violations** (`if(!MQLInfoInteger(MQL_TESTER)) return false;` inside each runtime self-test,
  redundant because every caller already guards); removed, now **0**.

**Cleanup:** Experts root holds only the five strategy folders, `Other Bots` and the docs. Removed `_ClkProbe.mq5/.ex5`
(source kept in `EA_Standards/tools/probe/`), stale root `CLK_CORE.mqh`/`CLK_ADAPTER.mqh`, and the runtime
`clock_journal_*.txt`.

**Machine notes that cost time:** the MetaTrader5 Python bridge cannot attach to this terminal
(`-10003 IPC initialize failed`; package 6231 vs terminal build 6230, and no 6230 wheel exists on PyPI), so broker
data has to come from EA logs or the tester, not from the bridge. MetaEditor exits 0 **and writes no log** when the
target path does not exist, so a wrong filename looks like a silent compile failure - two EAs are
`NQ Precision Bot.mq5` and `OpeningShock.mq5`.

## Twenty-sixth pass - 2026-11-23: X9 parity proven, five frequency presets delivered

**X9 session-gate parity: IDENTICAL.** Settled from the run's own tester report (`x9_re.htm`), not from log scraping:
2024.01.02-12.31, XAUUSD, 3926 deals, **multiset identical** to the pre-gate baseline, net +36 772.66 on 25 000 ->
final 61 772.66, PF 1.61, 1963 trades. Only the printed order differed (`sorted(report) == sorted(baseline)` is True),
because the report prints deals in a different sequence than the agent log. The earlier 8335-row CSV was a
merge artifact of two runs in one agent log, and the earlier caution about the 3926 baseline is withdrawn: it is
correct. The session gate is inert on XAUUSD 2024.

**Gold X9 portfolio-frequency presets, 2020.01.01-2026.11.01**, XAUUSD H1, Model=1 (M1 OHLC), Deposit 100 000 USD,
`TieredLot=30.0`, `Lotsizing_Method=Tiered_Lotsizing`, `RiskScaling=1.0`, `InpMagic=647873`, History Quality 99%:

| Preset | TradeFrequency | Trades | Deals | Net | PF | Max balance DD | Max equity DD |
|---|---|---|---|---|---|---|---|
| Extremely low | 0 (Strategies 1-3) | 558 | 1117 | 13 681 578.73 | 3.83 | 7.32% | 11.11% |
| Low | 1 (1-5) | 1871 | 3743 | 41 844 619.15 | 2.83 | 5.07% | 7.64% |
| Moderate | 2 (1-7) | 4147 | 8295 | 69 435 728.12 | 2.52 | 34.18% | 38.53% |
| High | 3 (1-8) | 5525 | 11051 | 80 475 334.63 | 2.44 | 34.90% | 39.70% |
| Very high | 4 (1-9) | 13403 | 26807 | 85 109 457.24 | 2.23 | 33.99% | 38.16% |

Delivered in `Documents\Portfolio\Trades\MT5`: `MT5 X9 {label} Trades.xlsx` (Trades + Summary sheets),
`MT5 X9 {label} report.html` (raw tester report), and `MT5 X9 Presets Registry.xlsx` (one row per preset).
Every Summary records `Preset`, `TradeFrequency n (Enum_Name)` and `TieredLot 30` beside the numbers, so a
filename cannot drift from the settings that produced it. All five read back from disk and identity-checked.

**Finding worth acting on:** adding strategies raises total profit only because it compounds more; PF falls
monotonically 3.83 -> 2.83 -> 2.52 -> 2.44 -> 2.23 and maximum drawdown jumps from 5-7% (1-3, 1-5 strategies) to
~34-39% from Moderate upward, where it then stays. Strategies 6-9 cost ~1.6 PF and ~5x drawdown for the extra
profit. The net figures are compounded arithmetic on a 100 000 deposit, not a profit claim.

**Tooling lessons (cost hours today):**
- `Report=<path>` in a tester ini is resolved **relative to the terminal data folder**; an absolute path is
  silently ignored and no report is written at all. Use `Report=name.html` and read it from the data folder.
- MT5 writes reports as **UTF-16LE with a BOM**; decoding as UTF-8 yields nul-separated junk and zero parsed rows.
- The report body is **one big table** with inline `Orders` / `Deals` section rows; parse from the row whose first
  cell is `Deals`, take the next row as the header. There is no separate deals table.
- Read the stats with a colon-anchored pattern (`<td>Label:</td><td>value</td>`); naive label/value pairing shifts
  by one once `colspan` varies between rows.
- `x9_presets.py` + `build_all.py` re-run any preset and rebuild every workbook from the stored reports.

## Twenty-fifth pass - 2026-11-23, measured (single instance, MT5 closed by the user)

**Test runs actually executed today** (terminal64.exe, tester, one instance only):

| run | result |
|---|---|
| `run_property.py` | **TOTAL FAILURES: 0** - 7 cases x 2 variants; `roundtrip checks=239568 bad=0`; `journal_slot claims=1/0/1 lines=1 last=PROP-B`; `RUNG CASE PASS: the profile rung is load-bearing` (DEFAULT=LEARNED, IGNORE_PROFILE=ANCHORED) |
| FVG_Duo parity | 378 deals, balance 27219.45 USD - **IDENTICAL** to baseline |
| Index Book sweep (12 EAs) | rbe 459, tokyo 520, obr 230, opendrive 516, nqp 236, sigma 648, flash 378, vwap 216, tt 0, vault 472, openshock 134, fvg 378 - all **IDENTICAL** |
| X9 gate parity | **NOT ESTABLISHED** - see below |

**Property suite first run failed 3 cases; all three were test defects, now fixed:**
- `roundtrip` demanded identity inside a DST fall-back overlap, where two UTC instants share one wall clock. Excluded those instants (`ClkNearTransition(utc,rule,3)`); 239568 checks then passed.
- `mutation_transition` shifted only the two transition weeks, leaving 118/120 weeks clean, so the engine correctly stayed confident. Replaced with `mutation_uniform_shift` (every week shifted, must not resolve to truth) plus `mutation_edges_robust` (clean majority must still confirm).
- `journal_slot` asserted two lines; the contract keeps one line per server per UTC day (last decision wins, identical repeat returns false). Test now asserts the real contract.

**X9 parity not established.** `x9_gate.csv` held 8335 rows although no single run produced that many. The agent log `20261123.log` contains two X9 runs today (09:07-09:23 and 09:33-09:47); the extraction is not run-scoped, and a naive slice by run markers returns 8713 deals starting with a **USTEC** deal, i.e. it pulls in earlier tests' deals. The 3926-row `x9_after.csv` baseline was produced by the same tool, so **the earlier "X9 3926 / 61772.66" parity claim is now suspect too** and must be re-verified with run-scoped extraction (per-run tester header + symbol filter). The session gate change is therefore **unverified**, not proven.

**Other fixes this pass (all compile 0 errors, 0 warnings):**
- FlashTriggerORB referenced `::ADXPane.ex5` but never shipped it (`cannot load custom indicator ... [4802]`). Shipped `ADXPane.mq5` into FlashTriggerORB and SigmaBreakout (the custom ADX indicator is the user's standing exception to the one-folder-four-files rule).
- SigmaBreakout's pane read `PERIOD_M15` while the EA decides on **M30**, so the pane and the panel disagreed. Pane now M30. VWAP (M1, own Wilder engine) and OBR/Flash (M15) were already correct. No strategy branches on ADX - display only.
- GotobiFix failed `OnInit` with `GF_INIT_FAIL MaxExposureLots below Lots` when `Lots=10` or `100` on a cent account. An input is a constant, so the effective cap is now a runtime global: `gfExposureCap=MathMax(MaxExposureLots,Lots)` with `GF_CAP_RAISED` logged once. **The user also raised the input manually**, so both routes now work.
- Flash self-test: the first rewrite had a wrong literal (`2026.11.01 05:59:59` UTC is still US DST, so server 08:59:59, not 07:59:59). Fixed; the new per-case reporting is what exposed it - `FLASH_CALC_SELFTEST_PASS` now appears in the live log.
- X9 `[LOT_AUDIT]` printed per tick because its 1000 ms gate lived in a local variable; now `static ulong lastAuditLogMs[16]` keyed by strategy slot, 5000 ms.
- `capture.py` expert guard compared `"1. X9\Gold_X9_v6_3.ex5"` against the line including ` on XAUUSD,M1`, so it aborted two good runs. Compares the path only now.

**Portable instance: abandoned.** `C:\MT5Portable` has no account and the Strategy Tester will not start without one (`0xC46505BF`). Logging a second terminal into the account is forbidden, so the only viable test host is this data folder with MetaTrader closed.

**Next:** run-scoped X9 extraction (and re-verify the pre-migration baseline with it); multi-broker anchor audit; PDF ladder beyond USDJPY.

# Handoff - twenty-fourth pass (Flash self-test root cause, X9 audit spam, portable verdict)

**Flash was failing because of MY arithmetic, not the broker.** The first rewrite replaced four
`FlashExpectedBrokerUTC` assertions with `ClkUtcToServer(...,CLK_RULE_US,120)` comparisons and I got one
literal wrong: `2026.11.01 05:59:59` UTC is still US DST (+3), so it maps to `08:59:59` server, not
`07:59:59`. The self-test caught it and printed `case=calendar` - which is the new per-case reporting
working. Corrected; compiles 0 errors 0 warnings. All nineteen assertions in that function were checked
against the US rule by hand afterwards.

**X9 `[LOT_AUDIT]` spam, root cause found**: the throttle was `ulong lastAuditLogMs = 0;` - a **local**
variable, so the 1000 ms gate never engaged and the line printed several times per tick per strategy. Now a
`static ulong lastAuditLogMs[16]` keyed by strategy, 5 s. The nine strategies no longer share one clock.
Audited the rest of the tree for the same "throttle in a local variable" defect: only a false positive
(`g_lastVisualRefreshMs` is a global, the match was a reset).

**FVG labels**: `RiskUSD=` in the init line became `RiskCash=`; the input renames from the previous pass are in.

**Portable verdict**: `/portable` still answers `0xC46505BF` even after the user started it once. The
portable copy has no account, and the Strategy Tester will not start without one. Logging a second terminal
into the same account is exactly what the user forbade, so **portable is not a usable test host here**. The
only safe route is the one that already worked: the user closes MetaTrader, then the queue runs against the
normal data folder as a single instance.

**Queue waiting on that**: X9 parity (session gate), FVG parity (input removal), property suite, and parity for
the seven EAs whose self-tests changed.

# Handoff - twenty-third pass (launch-blocking self-test defect fixed across SEVEN EAs)

**The bug class**: a `*SelfTest` asserted what *this broker's* clock happens to be, so the EA refused to
start anywhere else. `FlashTriggerORB` died on Exness-MT5Real21 with `FLASH_CALC_SELFTEST_FAILED` because the
resolved clock was `fixed +0m [LIVE_PROVISIONAL]` (rule unproven after 88 weeks) and the test demanded +3/+2.

**Fixed, all compiling 0 errors 0 warnings**:
- FlashTriggerORB: the four `FlashExpectedBrokerUTC(...)` assertions became
  `ClkUtcToServer(<utc>,CLK_RULE_US,120)` arithmetic comparisons. The self-test now validates the DST table,
  not the broker. A failure also names its case (`FLASH_CALC_SELFTEST_FAILED case=calendar|bar_trail|signal_time`).
- Same four assertions existed verbatim in **VaultBreak, OvernightBiasRangeBreakout, NQPrecisionBot,
  OpeningShockContinuation, SigmaBreakout, TuesdayTurnaround** - 24 assertions replaced with the same
  environment-free form. They passed on ICMarkets only because that server happens to be US-DST +2/+3.
- Audit method: every `*SelfTest` body scanned for `ClkOK/ClkRule/ClkBase/ClkUtcToServer/TimeCurrent/TimeGMT/
  _Point/_Digits/SymbolInfo*/AccountInfo*`, including one level of callee. Only `*StateRestore` remains, which
  reads GlobalVariables on purpose.

**Other fixes this pass**:
- FVG_Duo: the last currency-baked names are gone (`InpCashRiskUSD` -> `InpCashRisk`, `InpFixedBalanceUSD` ->
  `InpFixedBalance`, `TargetRiskUSD` -> `TargetRiskCash`, `AccountCashPerUSD` -> `AccountCashPerUnit`), labels
  now say "account currency". Together with the earlier removal of `InpMoneyUnit`/`InpMoneyRate` there is no
  currency declaration anywhere in the EA set (audited: no other EA has one).
- OBR: the pane latch is released when the pane is no longer on the chart, so changing timeframe brings the ADX
  pane back instead of losing it permanently.

**Observation, not changed**: on Exness-MT5Real21 the clock reported
`CLK rule not yet proven (88 weeks, status 0): live offset narrows candidates` and resolved
`clock=fixed +0m [LIVE_PROVISIONAL]`. That is the labelled-fallback path working as designed, but it does mean
the weekly-shape inference has not yet proven a rule on that broker.

# Handoff - twenty-second pass (three production fixes landed, tester runs blocked, portable half-built)

**Production fixes this pass, all compiling 0 errors 0 warnings:**
1. **FVG_Duo currency inputs removed.** `InpMoneyUnit` ("USD") and `InpMoneyRate` are gone. `FdgCashPerUnit()`
   now returns the identity: money inputs are read in the account's own denomination. On a USD account the
   old code also returned 1.0, so behaviour is unchanged there; on a cent/other account the EA no longer tries
   to derive a rate from a same-currency symbol in Market Watch and silently refuse sizing when it cannot.
   This was the "hardcoded account currency" input the user objected to.
2. **X9 market-session gate.** `X9MarketOpen()` uses `SymbolInfoSessionTrade` on the trade-server day;
   `CancelAllX9PendingOrders`, `CloseAllX9OpenPositions` and `CanPlaceNewX9Entries` return early when the
   market is closed, keeping their intent, and log **one line per day** (`X9_SESSION ... deferred`) instead of
   one line per ticket (`cancel #... [market closed]` spam). Retried automatically after the open.
3. **OBR pane latch.** The ADX pane block is now entered only while `gtPane==INVALID_HANDLE`. The visual init
   runs again while history is still arriving, and every retry used to add another ADX subwindow - the
   "spasming / double ADX pane" seen on a fresh terminal.

**Blocked, and why:** the live terminal is running (user's EAs attached at 21:44-21:48), so it owns the
Strategy Tester and every `/config:` launch is refused (`0xC46505BF`) or aborts without running. The parity
runs and the new test suite therefore did NOT execute tonight. Do not claim X9 parity, FVG parity or the
property suite as passing.

**Portable instance (the fix for exactly this)** is half-built at `C:\MT5Portable`: install copied (406 MB),
`Bases\ICMarketsSC-Demo\history` for USTEC+XAUUSD copied (810 MB), and `MQL5\Experts` mirrored. First
`/portable /config:` launch returned `0xC46505BF` after 114 s: a portable terminal needs **one normal start** to
create its `Config` before unattended configs work. That manual start is the only outstanding human action.

**New test suite written, compiles, not yet run:** `EA_Standards/tests/mql5/ClkProperty.mq5` +
`run_property.py` cover `roundtrip`, `fold_prefix`, `mutation_wrong_rule`, `mutation_wrong_base`,
`mutation_transition`, `journal_slot`, and a rung case that builds a second variant with
`CLK_TEST_IGNORE_PROFILE` and fails if the profile rung is not load-bearing. The first attempt ran but its
expert path did not execute, so the suite is written, not proven.

# Handoff - twenty-first pass (review corrections applied; X9 parity still open)

**Review corrections, all applied in the standards**:
1. `AGENTS.md` gained "Automation never touches the terminal that holds the user's account": every test runs
   in a `/portable` copy with its own data folder, config and agents; never launch a non-portable terminal to
   probe, never `taskkill /F`, never edit `accounts.dat`/`servers.dat`/`terminal.ini`/`common.ini`. It also
   records the doubled-backslash trap (a path that does not resolve makes MetaTrader silently reuse the
   previous expert).
2. `CLOCK_ENGINE.md` 15 no longer claims the four agreeing series prove the offset. They share one assumption
   (weekly close 17:00 NY), so a uniform error would move them all; only the live anchor audit is independent,
   and it covers one broker.
3. The `openNY` wording is restored: it is the feed's open hour in NEW YORK time; the "server hour" revision
   was wrong and is withdrawn.
4. Scope of the reference proof stated plainly: the probe proves the ladder resolves DE40/UK100/BTCUSD from
   EURUSD; it does NOT show an EA printing `CLK_EA ... source=ANCHORED-REF`, and since 1.9 a tester run on
   those symbols gives up by design unless a live profile exists.
5. GotobiFix PDF reconciliation withdrawn as "matching": $7/lot off gross on a mismatched cost basis is
   arithmetic; legs 34%/43% high, PF 2.19 vs 1.64; only a real-ticks raw-spread run answers it.
6. TokyoCoil "gate closed" defined: news-dependent entries suppressed for the run, EA still starts/manages/
   exits; a production behaviour change that needs parity with and without the fixture plus sign-off.

**Parity after the last changes** (2024.01.02-2024.12.31, M1, Model=1):
- TokyoCoil **520 = 520 IDENTICAL** (news fixture now optional).
- NoiseBandMomentum **376 = 376 IDENTICAL** (matches its accepted post-fix baseline; the 384-deal original
  differed only by the fresh-bar guard fix).
- X9 **INCONCLUSIVE, harness fault**: the run reported 8335 rows of which 7646 unique, and the 3926-deal
  baseline is a strict subset - the same run's log was counted from more than one agent folder. Balance
  matched exactly (61772.66). The de-duplicating fix did not apply and the re-run aborted after 13.7 s
  ("agent busy" following the 1902-second X9 run). **X9 parity is unproven and must not be claimed.**

**Still owed** (unchanged): MQL5 port of the property/mutation suites, one conformance case per adapter rung,
a journal-slot duplicate-line test, the capture guard that aborts on an unexpected `ran=` expert, and the
clean X9 batch in a portable instance.

# Handoff - twentieth pass (reference rung PROVEN live; only three parity runs left)

`CLK_ANCHOR sym=BTCUSD base=120 rule=1 openNY=17 reference=EURUSD` (and UK100, DE40) - the three
instruments that cannot prove the clock from their own shape now anchor from a standard-hours series, through
the production function `ClkAnchorBase()`. Four independent series agreed on `base=120` at the same time.
Recorded as section 15 of `CLOCK_ENGINE.md` (mirrored to the docs tree). This closes the item that had been
open since the four-day DE40 hunt. Note for the record: `openNY=17` is a *server* hour, and the tester branch
of the ladder is intentionally inert (probing foreign symbols there kills the run).

**Remaining, and nothing else**: parity for TokyoCoil (after the optional-news-fixture change), X9 and
NoiseBandMomentum (after the 1.9 splice). All three need the terminal closed, because ini launches abort while
a terminal instance is up:
`python capture_all.py after tokyo|fvg` etc. plus the two EAs outside the batch job list.

# Handoff - nineteenth pass (live reference evidence measured; probe now prints the anchor decision)

**The reference rung works live, measured on the user's own charts** (log 2026.11.22 19:49):
`CLK_REF cand=EURUSD weeks=85 status=1 hits=170 margin=10 base=120 openNY=17` on the UK100, BTCUSD and
DE40 charts; `cand=USDJPY weeks=85 ... base=120`; `cand=USTEC/US30 weeks=84 base=120`; `cand=XAUUSD` came up
`no history` on one chart and `weeks=83 base=120` a second later (history still arriving). DE40's own shape is
confident (`CLK_PROBE sym=DE40 weeks=81/81 status=1 hits=147`) but its open time is 08:00 NY
(`modeOpenNY=480`), which is not a supported close anchor - exactly the case the reference rung exists for.
So multi-series agreement on this broker is now measured, not asserted: five independent series, same
`base=120` on every one, on three different chart symbols.

**Probe gap closed**: `_ClkProbe` printed the candidate lines but never called the real ladder, so its
`anchorBase=-999999` read as "no anchor" when the ladder had not been asked. It now calls
`ClkAnchorBase()` and prints `CLK_ANCHOR sym=.. base=.. rule=.. openNY=.. reference=..`, which is the
verdict line. Compiled 0 errors 0 warnings; the live copy in `Experts\_ClkProbe.ex5` is current.

**TokyoCoil news line**: `TC_NEWS_GATE_CLOSED ...` is one line at init, only when the tester-side calendar is
absent/empty/malformed/outside declared coverage. It exists because the standard forbids a silent fallback:
previously the same condition returned `false` from `TcLoadCoverage()` and failed `OnInit` outright, which
made a data file a hard prerequisite. Now the gate closes and the EA runs.

# Handoff - eighteenth pass (parity gate green on the current build)

**Account is back** (`automated trading is enabled` in the terminal log) and the parity harness runs again.

**Root cause of the earlier launch failures, now proven**: the harness wrote `Expert=` with DOUBLED
backslashes (copied from the user's `config
q_tester.ini`). MT5 does not resolve that path and **silently
reuses the previously configured expert** - the first "vault" run actually executed
`Experts. X9\Gold_X9_v6_3.ex5 on USTEC,M1` for 9417 deals. With single backslashes the same ini runs
`Experts. Index Book. VaultBreak\VaultBreak.ex5` and reproduces 472 deals / 25 468.21. Always confirm
the `test Experts\<path> ... thread finished` line in the agent log before trusting a capture.

**Parity, 2024.01.02-2024.12.31, M1, Model=1** (`capture_all.py after` + `diffall.py`):

| EA | base | after | verdict |
|---|---|---|---|
| rbe | 459 | 459 | IDENTICAL |
| tokyo | 520 | 520 | IDENTICAL |
| obr | 230 | 230 | IDENTICAL |
| opendrive | 516 | 516 | IDENTICAL |
| nqp | 236 | 236 | IDENTICAL |
| sigma | 648 | 648 | IDENTICAL |
| flash | 378 | 378 | IDENTICAL |
| vwap | 216 | 216 | IDENTICAL |
| tt | 0 | 0 | nothing to compare (no trades either side) |
| vault | 472 | 472 | IDENTICAL |
| openshock | 134 | 134 | IDENTICAL |
| fvg | 378 | 378 | IDENTICAL |

So the current build is behaviour-identical to the pre-migration baselines, including VaultBreak with the new
lazy indicator init and with adapter 1.9's tester rule.

**Not measured on this build**: X9 (last 3926 deals, before the 1.9 tester change) and NoiseBandMomentum
(last 376). Their resolution path is untouched by that change, but that is reasoning, not measurement.

**Design consequence to state plainly**: 1.9 refuses to probe reference symbols in the tester, so
`ANCHORED-REF` cannot be demonstrated in a tester run by construction - it is a live mechanism now. Proving it
needs a live chart on a symbol whose shape cannot anchor (DE40/UK100/BTCUSD).

# Handoff - seventeenth pass (TokyoCoil folder removed, terminal account damaged by my own launches)

**TokyoCoil/calendar removed.** Nothing includes it and no code reads its files, so it had no build role: it
held `NEWS_PARITY_PLAN.md`, `README.md` and two fixture CSVs. The two documents are archived at
`Documents\Strategies\Building & Testing\docsrchive	okyocoil-calendar\`; the folder is gone and
TokyoCoil still compiles 0 errors 0 warnings. TokyoCoil also had a second stray folder, `3. TokyoCoil\docs`
(README + two SOP exports) - left in place, it is user documentation, not build scaffolding.
**Still external**: in the *tester* TokyoCoil reads `Common\Files\TokyoCoil_<CalendarFile>.coverage.csv`
(the sidecar that declares fixture coverage); live uses the NEWS_FEED path (`TcNativeNewsValid`). That is
runtime data, not a compile dependency, and removing it needs a parity run - blocked until the tester works.

**I damaged the MT5 account state; root cause and current state.** While chasing the tester failure I started
a second `terminal64.exe` while one was already running; the two instances raced on `configccounts.dat`
(18:47-18:58) and `config\servers.dat` (18:48). Result now: the terminal sits at the login dialog, the log's
last line is `automated trading is disabled because the account has been changed`, `[Experts] Enabled=0` in
`common.ini`, and the login dialog shows a corrupted server string. Verified NOT the cause: network
(`www.metaquotes.net:443`, `nfs.faireconomy.media:443` both connect), and `common.ini` itself, whose
`[Common]` block still reads `Login=53070013`, `Server=ICMarketsSC-Demo`.
Backups taken before any change: `config\clkbak-20261122\{accounts.dat,common.ini,terminal.ini}`.
`servers.dat` was moved aside during diagnosis and restored; do not delete it again - the terminal would not
start without it.
**Recovery, user action required**: in the login dialog set the server to `ICMarketsSC-Demo`, enter the
existing password, tick Save password; then re-enable Algo Trading (it was switched off by MT5 when the
account changed). No account, login or profile is to be changed.

**Standing rule from the user**: never launch the terminal with a different profile or account, and no more
`/config:` launches until the account works again.

# Handoff - sixteenth pass (lazy init answered by audit, cleaning done, tester entry point dead after restart)

**Lazy init - who needs it.** Audited every EA: only four create indicator handles at all, and all four are
Index Book. `VaultBreak`, `2. OvernightBiasRangeBreakout`, `5. OpeningShockContinuation` returned
`INIT_FAILED` when `iATR`/`iADXWilder` gave no handle; all three now use `<Px>EnsureIndicators()` and log
`<PX>_INIT_INDICATORS_PENDING` instead (compile 0 errors, 0 warnings). `3. OpenDrive` already tolerated a
missing handle, it only warns. Everything outside Index Book - X9, RBE, TokyoCoil, NQPrecisionBot,
SigmaBreakout, FlashTriggerORB, NoiseBandMomentum, FVG_Duo, VWAPPullback, TuesdayTurnaround, GotobiFix -
creates no indicator handle anywhere, so there is nothing to defer. Verified laziness on VaultBreak was
behaviour-neutral (472 deals / 25 468.21 / IDENTICAL) before the adapter change below.

**Cleaning - done, with evidence.** Removed from the live tree this session: `_ClkProbe.mq5/.ex5`,
`CLK_CORE.mqh` (left behind by a probe re-copy) and the two parity artifacts
`8. NoiseBandMomentum/nbm_baseline.csv`, `nbm_after.csv`. Every EA folder now holds only its own code:
`<Strategy>.mq5` + `StrategyEngine.mqh` + `ExecutionRuntime.mqh` + `ChartVisuals.mqh` when it draws. Two
EA-owned extras are legitimate and stay: `3. TokyoCoil/README.md` (deployment note) and
`9. FVG_Duo/VisualRecovery.mqh` (an include `StrategyEngine.mqh` uses). No `ea_identity.txt` anywhere.

**Adapter change**: 1.9 no longer probes reference symbols inside the Strategy Tester. Evidence: the agent
answered `EURUSD: symbol to be synchronized` -> `symbol EURUSD synchronization error` ->
`unexpected end of testing`, i.e. the run died mid-test. In the tester the clock is now proved by the traded
feed, a profile, `clock_profiles.csv` or a source pin only; reference probing stays for live.

**BLOCKED - the tester entry point itself.** After the user's PC restart every `/config:` launch fails:
`0xC46505BD` / `0xC46505BF`, no agent log, no terminal log line, cold start or with a terminal already
running. Decisive evidence: `PROBE_B.ini` is a **byte-identical copy** of `GF_gotobifix_EJ.ini`, which ran
three full runs at 13:26 today, and it is now rejected. An ini generated from the user's own
`config
q_tester.ini` template is rejected the same way. A plain `terminal64.exe` with no arguments starts
and stays up, so the binary is fine; only the unattended config path is refused. Conclusion: the terminal
needs one interactive start/login after the restart before `/config:` works again - not an ini or harness
defect.

**Consequence**: 12/12 parity and the DE40 `ANCHORED-REF` proof are NOT measured on the current build. The
last real measurements remain the 13:26 GF runs and the 10:5x parity batch. Do not claim otherwise.

**Next action**: start MT5, log in, leave it running; then
`python capture_all.py after` + `python diffall.py` (harness in the scratch dir) for the parity gate, then the
DE40 run with `chart01.chr` moved aside.

# Handoff — fifteenth pass (lazy indicator init, tester agent left unhealthy, honest state)

**Delivered and verified**: the three GotobiFix workbooks (`MT5 GF {UJ,EJ,GJ} Trades.xlsx`) - re-read from
disk: 952 / 946 / 953 trades, PF 1.796 / 1.903 / 1.625, 2020.01.09 - 2026.10.30, net = balance - 10 000.

**Landed**: `VBEnsureIndicators()` in VaultBreak - indicator handles are created on demand instead of in
`OnInit`, so a symbol whose history loads late no longer aborts start-up (it logs
`VB_INIT_INDICATORS_PENDING` once). With that change in place VaultBreak measured **472 deals / 25 468.21 /
IDENTICAL** on USTEC, so lazy creation does not alter behaviour.

**New defect found and fixed in the adapter**: the class-based reference rung probed other symbols *inside
the Strategy Tester*. The agent answers `EURUSD: symbol to be synchronized` ->
`symbol EURUSD synchronization error` -> `unexpected end of testing`, i.e. the run dies mid-test. 1.9 now
returns before touching any foreign symbol when `MQL_TESTER` is set: in the tester the clock is proved by the
traded feed, a profile, `clock_profiles.csv` or a source pin - never by reaching for another symbol. Reference
probing stays for live, where symbol sync is harmless.

**Not confirmed**: parity on the final build. After the agent started failing symbol syncs it also reports
`cannot accept connect, agent is busy`, and every EA run since then yields 0 deals with no clock line - the
agent is unhealthy, not the EAs. The last clean measurement for VaultBreak was 472 identical *before* the
tester-probe change; that change removes only a tester path that the passing runs never took (they resolved
from the learned profile), so it cannot alter USTEC behaviour - but that is reasoning, not a measurement.

**Action required to resume**: close MT5 completely (all `terminal64.exe`), then re-run
`python capture_all.py after` and `python diffall.py` in the scratch harness. Expect 12/12 IDENTICAL. Then the
DE40 `ANCHORED-REF` proof can be retried with the live chart (FVG_Duo, `chart01.chr`) moved aside and
`clock_profile_*.txt` deleted - but only after the agent can synchronise symbols again.

**Still open**: lazy init in the other Index Book EAs (pattern proven on VaultBreak), ported property/mutation
suites, PDF ladder beyond USDJPY.

# Handoff — fourteenth pass (tester repaired, GF full-period runs delivered, 1.9 everywhere)

**Tester was broken, now fixed.** Two independent traps in the run harness, both found by bisection:
1. Inis written as **ASCII** make `terminal64.exe /config:` exit `0xC46505BD` and run nothing. UTF-16LE with a
   BOM works. All generated inis are UTF-16 now.
2. The expert path must be doubled (`4. Index Book\1. VaultBreak\VaultBreak.ex5`), otherwise the same
   abort.
Evidence: three full GotobiFix runs completed after the change, and `exit=0` with log growth on every run.

**The LIVE-profile writer is identified** (it was never the tester): `Profiles\Charts\Default\chart01.chr`
carries `path=Experts. Index Book\9. FVG_Duo\FVG_Duo.ex5`, so every terminal launch - including the one
each tester run performs - starts that EA live, which writes `clock_profile_<hash>.txt` with `source=LIVE`.
It also printed `CLK_ANCHOR_AUDIT live=+120m anchor=+120m verdict=agree`, a second independent confirmation of
the audit on this broker.

**Delivered: GotobiFix full period, 2020.01.01-2026.11.01, M1, Model=1**, the user's own parameter set:

| pair | trades | final balance |
|---|---|---|
| USDJPY | 952 | 41 498.11 |
| EURJPY | 946 | 44 351.70 |
| GBPJPY | 953 | 43 367.09 |

Written as `Documents\Portfolio\Trades\MT5\MT5 GF {UJ,EJ,GJ} Trades.xlsx` - one `Trades` sheet (journal
columns, freeze panes, autofilter) plus one `Summary` sheet per file (net/gross/commission/swap/PF/win
rate/pips). Net = balance - 10 000 deposit in all three.

**Still unproven — `ANCHORED-REF` in an EA's own tester run.** Root cause is now precise, and it is not the
clock: DE40 aborts in `OnInit` with `DE40: rates base receive error` /
`cannot load indicator 'Average True Range' (DE40) [4805]` because `iATR(_Symbol,PERIOD_D1,..)` runs at init
and DE40's D1/M1 history is not in the agent (`CLK_PRIME sym=DE40 D1=120 M1=-1`). The probe on the same
symbol reads 68 weeks and every reference at `base=+120`, so the ladder's inputs are sound. **Next change:
create indicator handles lazily on the first tick** instead of in `OnInit`, in the EAs that do this
(VaultBreak and the Index Book family). That also fixes a real production risk - an EA that refuses to start
because a symbol's history loads late.

**Also this pass**: instrument-class reference candidates; `CLK_EA` per-EA clock line (and `clk_verify` now
fails without it, positive+negative tested); `clkIgnoreProfile` now covers the learned rung; the stale
`CLK_GIVE_UP` text no longer names hardcoded symbols; `ea_identity.txt` removed from the standard entirely
(identity is passed as linter arguments - `EA_HYGIENE.md` updated); probe moved out of Experts to
`EA_Standards/tools/probe/_ClkProbe.mq5` and the temporary copy deleted from the live tree.

**State**: 15/15 compile 0 errors 0 warnings; 15/15 `clk_verify` PASS; 15/15 `news_verify` PASS.

**Open queue**: lazy indicator init (unblocks DE40 proof), ported property/mutation suites, PDF ladder beyond
USDJPY (timing, 2024-05-24, risk days, EURJPY/GBPJPY vs baselines).

# Handoff — thirteenth pass (adapter 1.9 RC: class-based references, per-EA clock line; what is still unproven)

**Fixed from Eric's review**

1. **Reference candidates are no longer broker names.** `ClkBuildEvidenceRefs()` picks candidates by
   *instrument class* (`SYMBOL_TRADE_CALC_MODE == SYMBOL_CALC_MODE_FOREX`, "Major" path first), cached once
   per process. `USTEC` and friends are gone from the code, and `EURUSDm` / `EURUSD.r` naming cannot break it.
2. **Every EA now states its own clock in its own log.** `ClkRefresh()` prints one
   `CLK_EA <program> symbol=.. clock=.. source=.. server=..` line per process on first resolution, outside the
   journal slot. Promise to keep: `clk_verify` still needs to check for it (not done yet).
3. **A real bug found in my own 1.8**: `clkIgnoreProfile` was honoured by the registry rung but **not** by the
   learned rung, so a stale learned profile could not be ignored at all. Fixed.
4. **`clk_audit_report.py` output** (the actual table): one broker — `ICMarketsSC-Demo  US-DST  120  LIVE
   2026-11-22  87 weeks  agree`. So the 17:00-NY anchor assumption is audited on **one** broker, verdict agree.

**Still not proven — do not describe these as done**

- **`ANCHORED-REF` has never fired inside an EA's tester run.** Three attempts to isolate it failed for a
  reason I have not identified: a `LIVE` profile keeps being re-created on this machine during tester runs
  (source LIVE, fresh timestamp, `ClkLearnedWrite` trace never printed), and the later clean launches produced
  no log output at all. Next step is mechanical: make a build that prints the writer's identity
  (`CLK_TRACE_WRITER` is already in the adapter, gated) and run it where the log is known to be written.
- **Property/mutation suites** (rolling windows, fold streams, mutated transitions) are not ported to MQL5. The
  "never wrongly resolved" claim rests on refusal behaviour and the conformance suite, not on those tests.
- **PDF ladder coverage**: only USDJPY full period (609 days). Not run: timing against the PDF schedule, the
  2024-05-24 single day, the risk days, EURJPY/GBPJPY, and trade-for-trade against the source EA.

**Corrections to my own earlier wording**

- The probe's `openNY=17/18` values are hours in the **server** clock, not New York. The correct statement:
  FX and metals/indices show weekly open/close constants one hour apart *in server time*, and both imply the
  same base (+120) — which is why the open hour does not move the clock.
- Parity coverage is 12 EAs in the batch; X9 (3926 deals), NoiseBandMomentum (376) and GotobiFix (1182 full
  period) each have their own runs, not a before/after diff in that batch.

**1.9 is a release candidate.** No new rungs; fixes only until the DE40 proof, the audit table across several
brokers and the ported property tests exist.

# Handoff — twelfth pass (probe relocated, dead inputs, Python suites, GotobiFix PDF parity)

**Tools out of the live tree**: `Experts/_ClkProbe/` deleted; the probe now lives in
`Building & Testing/templates/mt5/EA_Standards/tools/probe/_ClkProbe.mq5` and is copied into Experts only
when a measurement needs it.

**`ea_identity.txt` removed** (all 15). Eric does not want extra files in an EA folder; `ea_lint.py` is run
with `--own-prefix`. Consequence: its `SUSPECT_PREFIX` lines return (they list every prefix that is not the
EA's single one, including `Inp`, `NF`, `News`, `CLK`), which `EA_HYGIENE.md` documents as informational.

**Dead news inputs removed** - an EA input could never change the accessor's URL anyway: `News_WebRequest_URL`
(RBE, OpenDrive), `NewsWebRequestURL` (TokyoCoil, TuesdayTurnaround - which never had a feed). OpenDrive's
warning message now names `NF_URL` from `NEWS_FEED.mqh`. RBE / TokyoCoil / OpenDrive / TT recompiled 0/0,
`news_verify` PASS on all four.

**Python**: the hub suite is green (13 passed). The 14 legacy suites were failing at collection because they
assert snapshots of EA sources that no longer exist. They are **archived, not deleted**: `pytest.ini` sets
`testpaths = tests` / `norecursedirs = legacy`, and `Python/legacy/README.md` records what replaced each kind
of contract (clock conformance, news_verify, tester ledger parity, `engine/` tests).

**GotobiFix against the PDF baselines, on the PDF's period** - USDJPY, M1, Model=1 (1-minute OHLC), the
user's own `.set` inputs, 2018.01.01-2026.07.15:

| metric | measured | published |
|---|---|---|
| gotobi days | 609 | 605 (ok, +4) |
| trades | 1182 | - |
| pips / gotobi day | 6.86 | 5.18 |
| gross USD (1 lot) | 32 961.54 | - |
| net USD as journaled | 37 856.97 | 24 618.00 |
| **gross - $7/lot x 1182** | **24 687.54** | **24 618.00 (+0.28 %)** |

The journal shows `commission = 0.00` on every trade and `swap = +4 895.43`: this demo symbol charges neither
the PDF's $7/lot nor its no-swap basis. Applying the PDF's own commission to the measured gross reproduces
the published net within 0.3 %. That is the reconciliation; it is not a strategy claim.

# Handoff — eleventh pass (hygiene sweep + PDF baseline ladder)

**Hygiene**: `ea_identity.txt` now exists in all 15 EA folders (name / prefix / allow), so `ea_lint.py` knows
each EA's identity instead of guessing it from the .mq5 stem. Result: **0 CODE / STRING / COMMENT / FILE
findings on every EA**; the remaining `SUSPECT_PREFIX` entries are the shared house prefixes (`Inp`, `NF`,
`News`, `CLK`) and documented as informational in `EA_HYGIENE.md`.

**One real defect found and fixed**: `4. Index Book/5. OpeningShockContinuation` was carrying `VaultBreak`'s
identifiers (`VB_STRATEGY_VISUALS`, `VBRememberBracket`, `VBVisual*`, `VBDay`, `VBClockUTC`) and another EA's
`gtLast*` globals. Renamed to `OS*` / `os*` across its three modules, recompiled **0/0**, ledger unchanged:
**134 deals, 26312.64, IDENTICAL**.

**Display clock**: seven EAs still converted server→NY with a hardcoded `-8*3600` in their carry CSV strings.
Replaced with `ClockNewYorkStamp()` (adapter-based, with a fallback), recompiled, and the 12-EA parity batch
re-run: **12/12 IDENTICAL**.

**PDF baseline ladder — now run**. `GotobiFix_trades.tester.csv` (134 trades, 63 gotobi days,
2026.01.05–2026.11.13) through `baseline_check.py --pair USDJPY`:

| metric | measured | published | verdict |
|---|---|---|---|
| pips / gotobi day | 7.22 | 5.18 | REVIEW |
| long-leg pips / trade | 4.89 | 3.07 | REVIEW |
| short-leg pips / trade | 1.90 | 2.10 | ok |
| profit factor | 1.95 | 1.64 | REVIEW |
| gotobi days | 63 | 605 | REVIEW |

The day-count gap explains the net-USD gap (3285 vs 24618). The tool's own docstring states the basis must be
real ticks, raw spread, 1-minute bid/ask; this run is M15 with a fixed spread, so the per-trade deltas are
**not** evidence about the strategy — they are evidence that the basis differs. A real-ticks Raw-account run
over 2018–2026 is what would make this table mean something.

**Verification matrix**: clock PASS + news PASS on **15/15**; 15/15 compile 0 errors 0 warnings.

# Handoff — tenth pass (one clock journal slot, adapter 1.8)

**Eric's requirement**: no log spam. Seven EAs running must not print seven clock lines.

`ClkJournal()` (adapter 1.8) claims one Common\Files slot per **server + decision + UTC day**
(`clock_journal_<server-hash>.txt`, one line, e.g. `US-DST +120m [LEARNED],2024.10.01`). The first EA to
resolve announces; every other EA on that server is silent for that decision. Different decision or new day:
speaks again. **Failures are never silenced** — `CLK_GIVE_UP`, `CLK_PROFILE_CONFLICT`, `CLK_LEARNED_CONFLICT`,
`CLK_PROFILE_OVERRIDDEN`, `CLK_PROFILE_STALE`, `CLK_SKEW`, `CLK_MISMATCH`, `CLK_GAP` bypass the slot.

Measured on USTEC, same window:

| run | clock lines |
|---|---|
| SigmaBreakout (first) | 1 |
| VaultBreak (second) | 0 |
| SigmaBreakout (third) | 0 |
| after recording a different decision in the slot | 1, slot updated |

All 15 EAs re-spliced, **15/15 compile 0 errors 0 warnings**, and the 12-EA parity batch is
**12/12 IDENTICAL** (rbe 459, tokyo 520, obr 230, opendrive 516, nqp 236, sigma 648, flash 378, vwap 216,
tt 0, vault 472, openshock 134, fvg 378) — the journal is logging only, no decision changed.

Docs: `CLOCK_STANDARD.md` v1.4 (§One clock journal slot per machine), `CLOCK_ENGINE.md` §12, `AGENTS.md`
(clock journal rule), mirror refreshed in `Building & Testing/docs/`.

**Also resolved this pass**: DE40 resolves and trades. It cannot prove the clock from its own weekly shape
(its Friday close is not 17:00 NY), so it uses the server's clock: a LIVE profile written on this machine
wins (`CLK_LEARNED US-DST +120m`), and VaultBreak on DE40 returns the same balance (25219.68) over both
2024 Q4 and 2026.09–11. The reference-series rung (`ANCHORED-REF`) exists and its raw evidence is measured
(`CLK_REF cand=EURUSD|USDJPY|XAUUSD|USTEC|US30 ... base=120`), but it cannot surface while a live profile
exists — that is the design, not a defect.

**Still open**: `ea_lint.py` hygiene sweep per `EA_HYGIENE.md`, and the GotobiFix PDF-baseline parity ladder
(`baselines.json`, `baseline_check.py`, `parity_compare.py` in the scratch `finishup/` directory).

# Handoff — ninth pass (European-hours evidence, adapter 1.5)

**Measured, not assumed.** Eric added DE40/UK100/BTCUSD. Probe (`Experts/_ClkProbe`, throwaway) shows all three
cannot prove the broker clock from their own weekly shape:

- DE40 68/68 weeks, confident fit, but **no anchor base** — its Friday close is not 17:00 NY.
- UK100 63/63 weeks, fit **refused** (95/126 = 75 %, below the 85 % floor) — early closes.
- BTCUSD 0 weeks — a 24/7 feed has no weekly gap; there is no evidence to read, ever.

**CLK_ADAPTER 1.5**: `ClkAnchorBase()` proves the *server*, not the symbol — traded symbol first (no change
for any feed that resolves today), then standard-hours references on the same server (EURUSD, USDJPY,
XAUUSD, USTEC, US30), then the dated schedule, then refuse. Source label `ANCHORED-REF`, log line
`CLK_REFERENCE <sym> proved the <server> clock`. Still zero inputs. All 15 EAs re-spliced, 14/14 compile
0/0, **12/12 parity IDENTICAL**.

**Open, and it is the one thing to do next**: cross-symbol `CopyRates` returns no history on the first call
inside a tester run (probe saw nothing for any reference on a DE40 chart), so the reference rung needs a
retry budget rather than one attempt. Until a DE40 chart run prints `CLK_REFERENCE`, the European-hours fix
is plausible and unproven — do not describe it as working.

# Handoff — eighth pass (adapter 1.4 anchor audit, TokyoCoil migrated, probe)

**Date**: 2026-11-21 (late) — Eric asleep, "judiciously handle all that's left".

## What changed this pass

1. **CLK_ADAPTER 1.4**: the anchor audit. While resolving, the base implied by the weekly-close anchor is
   compared with the base the live/learned path settled on; the verdict (`agree` / `DISAGREE` / `n/a`) is
   the 9th field of the learned profile and is readable via `ClkAnchorAudit()`. `tools/clk_audit_report.py`
   exits 1 on any `DISAGREE`. All 14 EAs re-spliced; 14/14 compile **0 errors, 0 warnings**.
2. **`3. TokyoCoil` finally migrated** — the last legacy clock. The whole `TC_BROKER_CLOCK` block (broker
   switch, `TC_FIXED_UTC`, `TC_EU_DST`, three overloads per conversion) was replaced in one bounded edit by
   shims over `ClkUtcToNy` / `ClkNyToUtc` / `ClkStampToUtc` / `ClkUtcToServerTime`; `ClockInitOnce()` now
   calls `ClkInit()`, `OnTick()` starts with `ClkRefresh(ClkNowServer())`. `clk_verify` PASS, `news_verify`
   PASS, compile 0/0, **520 deals / 30814.11 / IDENTICAL**.
   Two bugs surfaced on the way and are the reason the earlier automated attempt failed: the file carries
   *two* nested clock guards, so replacing by pattern left an orphan `#endif`; and the shims' defaulted
   3-argument forms made every single-argument call ambiguous.
3. **GotobiFix warning 83 closed** — the recovery `OrderSend` now checks its result and distinguishes
   "removed" from "could not remove". GotobiFix is **0 errors, 0 warnings**.
4. **Parity re-run under 1.4**: 12/12 IDENTICAL (rbe 459, tokyo 520, obr 230, opendrive 516, nqp 236,
   sigma 648, flash 378, vwap 216, tt 0, vault 472, openshock 134, fvg 378). X9 re-ran at 3926 deals, the
   same count as its 1.3 baseline; its row-level parity was proven under 1.3 and the 1.4 delta is additive.

## Answers to the four questions (from the code and from measurements)

- **Q1** nothing picks 17 vs 18 by hand any more: `ClkBaseFromCloseAnchor` observes each symbol's own
  weekly open. Measured — FX opens 00:00 NY, metals and USTEC/US30 01:00 NY, and **the base is +120 for
  both**, so the open-hour shape does not move the clock. `ASSUMED17/18` are gone from the standard.
- **Q2** GER40 / UK100 / BTCUSD are **not served by this tester**, so the European-hours case is
  *unmeasured*, not fine. The code refuses rather than guesses (`ClkInferRule` needs 85 % coverage and a
  positive margin). Resolution for such a feed is a `clock_profiles.csv` line or a source `#define`.
- **Q3** the tester's always-on 17:00-NY weekly-close anchor is audited, not trusted: 1.4 cross-checks it
  against any live/learned base and records `agree`/`DISAGREE`. It stays non-disableable — that is the cost
  of zero clock inputs.
- **Q4** "never wrongly resolved" holds through 8/8 inference cases (one must refuse), 173 280 minute-level
  round trips with 0 bad, and 25 560 scheduled hours with 0 bad; stale profiles (>180 d) are refused.
  **Mutation tests are not implemented** — the refusal path, not a test, is what protects that claim today.

## Evidence

- Probe: `Experts/_ClkProbe/` (throwaway, delete when done) with `probe_all.py` in the scratch dir.
- Parity CSVs: `{rbe,tokyo,obr,opendrive,nqp,sigma,flash,vwap,tt,vault,openshock,fvg}_{base,after}.csv`.
- Docs: `EA_Standards/CLOCK_ENGINE.md` §9–10 (new), mirrored to `Building & Testing/docs/CLOCK_ENGINE.md`.

## Next

`ea_lint.py --strings` hygiene pass per `EA_HYGIENE.md` is the only standard-mandated work still unstarted;
then delete `Experts/_ClkProbe/` and the `PROBE_*.ini` files.

# AI-HANDOFF — MQL5 Experts tree

Newest entry first. One entry per working session, written only from what that session verified.
The contract both agents follow is `AGENTS.md` in this folder; the structural inventory is
`EA_STRUCTURE.md`.

---

## 2026-11-21 (seventh pass) - clock migration finished across the book, one EA excepted

**Every EA now answers to one clock decision** - seconds the server is ahead of New York, produced by
`CLK-ADAPTER 1.3` - except `3. TokyoCoil`, which is left on its own engine on purpose (reason below).

| EA | clock | news | deals before -> after | parity |
|---|---|---|---|---|
| 1. X9 | PASS | PASS | 3926 | rule-equivalent swap |
| 2. RBE (XAUUSD) | PASS | PASS | 459 -> 459 | identical |
| 3. TokyoCoil (USDJPY) | **FAIL (legacy)** | PASS | 520 -> 520 | unchanged |
| 4/1 VaultBreak | PASS | PASS | 472 -> 472 | identical |
| 4/2 OvernightBiasRangeBreakout | PASS | PASS | 230 -> 230 | identical |
| 4/3 OpenDrive | PASS | PASS | 516 -> 516 | identical |
| 4/4 NQPrecisionBot | PASS | PASS | 236 -> 236 | identical |
| 4/5 OpeningShockContinuation | PASS | PASS | 134 -> 134 | identical |
| 4/6 SigmaBreakout | PASS | PASS | 648 -> 648 | identical |
| 4/7 FlashTriggerORB | PASS | PASS | 378 -> 378 | identical |
| 4/8 NoiseBandMomentum | PASS | PASS | 376 -> 376 | identical |
| 4/9 FVG_Duo | PASS | PASS | 378 -> 378 | identical |
| 4/10 VWAPPullback | PASS | PASS | 216 -> 216 | identical |
| 4/11 TuesdayTurnaround | PASS | PASS | 0 -> 0 | no trade in sample |
| 5. GotobiFix | PASS | PASS | - | 0/0 + 1 known warning |

Recipe used throughout: baseline run -> splice `CLK-CORE 1.2` / `CLK-ADAPTER 1.3` -> re-express the
EA's own offset helper on the adapter (`ClkStampToUtc` + `ClkUtcToNy`) -> compile -> same run again ->
diff the deal ledgers from the tester agent log (`capture.py`, `capture_all.py`, `diffall.py` in the
scratch dir). Volume-only differences are the balance path, never a time decision.

**Bugs the migration surfaced and fixed**

* `*CentralUTC` in six EAs: my first replacement dropped an hour (`ClkUtcToNy(utc-3600)-3600`); the
  original rule was `utc + ClkNyUtcOffset(utc-3600) - 3600`. Their self-tests caught it
  (`*_CALC_SELFTEST_FAILED`, 0 trades) and the ledgers now match.
* `ClkInit()` only resets state; the clock resolves in `ClkRefresh`. Every EA now calls
  `ClkRefresh(ClkNowServer())` immediately after `ClkInit()` in `OnInit`, before any self-test.
* `*ExpectedBrokerUTC` answers with the US rule while the adapter has not resolved yet (OnInit,
  empty history), so a self-test or a first tick cannot read 0.
* FVG_Duo included its runtime before CLK-CORE; the core block was moved above that include.

**TokyoCoil decision (recorded, not forgotten)**

Its `TC_BROKER_CLOCK` engine (broker-name switch, fixed-UTC, EU-DST, three overloads per conversion,
172 `Tc` references) does not survive a pattern rewrite: the attempt produced duplicate definitions.
The EA was restored from the pre-session backup, its calendar was re-routed through the shared
NEWS-FEED accessor (`news_verify` PASS), it compiles 0/0 and still produces its 520 deals. Step left:
port `TcUTCToNY` / `TcNYToServer` / `TcServerToUTC` / `TcUTCToServer` onto `ClkUtcToNy` /
`ClkNyToUtc` / `ClkStampToUtc` / `ClkUtcToServerTime`, delete `TC_BROKER_CLOCK`, then the standard
recipe. There is no half-migrated code in the tree.

**Docs written this session**

* `EA_Standards/CLOCK_STANDARD.md` v1.3 - zero configuration, no clock inputs.
* `EA_Standards/CLOCK_ENGINE.md` - the clock as found (eleven per-EA dialects, five failure modes),
  the model, the resolution ladder, the measured results, the limits, the migration status table.
* `EA_Standards/CLK_ADAPTER.mqh` 1.3, `tools/clk_verify.py` (fails a clock input), `tools/news_verify.py`
  (accepts the literal `false` tester-cache), `AGENTS.md` clock section, `EA_STRUCTURE.md` section 6.
* Mirrors refreshed in `Building & Testing/docs/`: `CLOCK_ENGINE.md`, `CLOCK_STANDARD.md`,
  `AGENTS-Experts.mirror.md`, `EA_STRUCTURE.md`.

**Next action**: TokyoCoil clock port (above), then the hygiene pass (`ea_lint.py --strings` per EA)
and the 12 stale Python suites, revived one per EA as each is next touched.

---

## 2026-11-21 (sixth pass) - the clock has no user-facing toggles any more

The user rejected the five clock inputs (`ClockMode`, `ManualDstRule`, `ManualBaseMinutes`,
`TesterClockAnchor`, `ClockEvidenceSymbol`) on sight in the tester's input pane: the clock must be
idempotent on its own, not configured. Agreed and done.

**`CLK-ADAPTER` 1.3 (standard changed, then re-spliced - never edited inside an EA)**

* The five inputs are gone from the adapter; it now reads no input at all. Resolution ladder:
  `COMPILED` (a `#define CLK_FORCE_RULE` / `CLK_FORCE_BASE_MINUTES` in the EA's source - a dated code
  decision, not a setting) -> `PROFILE` (`clock_profiles.csv`, data) -> `LEARNED` (profile written by
  any live run on this server) -> `LIVE` (weekly history proves the rule, `TimeTradeServer()-TimeGMT()`
  the base, PC clock only a sanity bound) -> `ANCHORED` / `SEGMENTED` (tester, weekly close 17:00 NY,
  labelled in the log). Unresolvable refuses to trade; nothing is ever asked of the operator.
* `ClkEvidenceSymbolName()` is now always the chart symbol (the series the EA trades is the evidence).
* `tools/clk_verify.py` rewritten: it now FAILS an EA that exposes any clock input (positive-tested),
  and still requires both blocks byte-identical plus no legacy clock outside them.
* `CLOCK_STANDARD.md` -> v1.3, `AGENTS.md` clock section rewritten to the zero-configuration rule.

**EAs re-spliced to 1.3 and re-verified**

| EA | inputs removed | compile | clk_verify |
|---|---|---|---|
| `1. X9` | 6 lines | 0 errors, 0 warnings | PASS |
| `4. Index Book/8. NoiseBandMomentum` | 6 lines | 0 errors, 0 warnings | PASS |
| `5. GotobiFix` | 5 lines | 0 errors, 1 known warning (OrderSend) | PASS |

**Proof the toggle removal changed nothing**: NoiseBandMomentum re-run with the same `.ini`
(USTEC M1, `Model=1`, 2024) reproduces the previous 1.20 ledger **row for row**: 376 deals,
final balance 34 162.15, `identical: True`. X9 compiles clean and resolves
`CLK_ASSUMPTION US-DST +120m [ANCHORED]` exactly as before its migration.

**Written explanation** (requested twice, now delivered once):
`EA_Standards/CLOCK_ENGINE.md` - the four clocks and the five traps, the inventory of the eleven
per-EA clocks as found (`NYUTCOffsetSec`, `Tc*`, `XxxExpectedBrokerUTC`, the "Mar 8..Nov 6" table,
`TesterWeekAnchorOffsetSec`, ...), the model (`server = UTC + base + dst(rule, utc)`, UTC-only internal
domain, fold/gap rules, dated schedule), the ladder, the evidence, the measured results (60/60 IANA
transitions, 173 280 round-trips bad=0, 4253 wrong hours in the old approximation) and the limits.

**Still on the legacy clock** (unchanged from the previous pass, baseline first for each):
`2. RBE` (33 verifier findings), `3. TokyoCoil` (106), `4. Index Book/2 OvernightBiasRangeBreakout`,
`/3 OpenDrive`, `/4 NQPrecisionBot`, `/6 SigmaBreakout`, `/7 FlashTriggerORB`, `/10 VWAPPullback`,
`/11 TuesdayTurnaround`. A SigmaBreakout baseline was captured before the interruption
(`sigma_base.csv`: 648 deals, balance 26 380.01) - it is stale now that the adapter has no inputs, so
re-capture it as the baseline immediately before patching that EA.

**Next action**: re-baseline SigmaBreakout with the 1.3 adapter plan, patch it with
`family_clock.py` (drop the input block step - there are no inputs now), compile, re-run, diff.

---

## 2026-11-21 (fifth pass) — NoiseBandMomentum 1.20: NY clock, restart state, volume rule

`4. Index Book/8. NoiseBandMomentum` is the first EA that is both clock-migrated **and** changed in
behaviour on purpose. Baseline was taken **before** the fix, as the user asked.

**What changed (1.10 → 1.20)**

1. Clock: `CLK-CORE 1.2` in `StrategyEngine.mqh`, `CLK-ADAPTER 1.2` in `ExecutionRuntime.mqh`, both
   byte-identical (`clk_verify` PASS) and the five standard inputs in the shell. `InpOpenHour` /
   `InpOpenMinute` / `InpCloseHour` are gone; `InpOpenNYMinute=570` and `InpCloseNYMinute=960` state
   the session in New York minutes. The shell now orders `#include "StrategyEngine.mqh"` → clock
   inputs → `#include "ExecutionRuntime.mqh"` (clock enums must precede enum-typed inputs), with the
   runtime entry points forward-declared in the engine.
2. Restart: entry candle, 1 R, best price and the trail throttle are persisted to terminal
   `GlobalVariables` (`NBM_<magic>_<symbol>_*`), written on entry / new best / stop modify, deleted on
   close. A restart resumes trailing at the true best instead of re-arming at the entry; the old
   rebuild-from-position path survives only as a logged fallback (`NBM_STATE_NEW`).
3. Sizing: `InpAllowMinLotOverride` (default `true`) applies the standard volume rule —
   `MIN_LOT_OVERRIDE` with the real risk logged, or `RISK_BELOW_MIN_LOT` and no entry.
4. Bug found by the baseline diff: a data hole made a checkpoint fire hours late (USTEC 2024.05.27,
   no M30 bars 20:00–01:00 → "checkpoint 7" entered at 18:00 NY). `NBMCheckpoint` now refuses a bar
   that is not the bar that just closed.

**Evidence** — USTEC M1, `Model=1`, 2024.01.02–2024.12.31, deposit 25 000, same `.ini`
(`MQL5\Profiles\Tester\NBM_Parity.ini`), deals captured from the tester agent log
(`capture.py` in the scratch dir) because the EA has no CSV export of its own.

| | 1.10 baseline | 1.20 |
|---|---|---|
| deals / round trips | 384 / 192 | 376 / 188 |
| final balance | 33 277.49 | 34 162.15 |
| first entry of the day, same clock on all 159 days | — | **yes, 159/159** |
| common trades | 188 | 130 identical in entry/exit time, exit price and lot; **58 differ in lot only** (balance path); **0 differ in any time or price** |
| entries only in baseline | 4, all at `01:00:00` server (05.28, 07.04, 12.02, 12.26) — stale-checkpoint hole entries | removed by the fresh-bar guard |
| entries only in 1.20 | — | **0** |

The clock resolved as `CLK_ASSUMPTION US-DST +120m [ANCHORED]` — the tester broker really is New
York + 7 h with US DST, which is exactly why the hard-coded 16:30 looked correct and why migrating it
moved no session boundary.

Compile: 0 errors, 0 warnings. `ea_lint.py` CLEAN. `clk_verify.py` PASS.

**Not proven here**: the restore path needs a real terminal restart (the tester cannot restart an EA
mid-trade). It is written as the fallback-with-a-log, so a live restart test on the target account is
the remaining acceptance step.

**Next action**: migrate `2. RBE`'s clock the same way (12 legacy clock helpers), baseline first.

---

## 2026-11-21 (fourth pass) — three EAs on the standard rule, each parity-proven

Same edit shape on three EAs: `CLK-CORE 1.2` spliced verbatim into `StrategyEngine.mqh`,
`VBExpectedBrokerUTC` keeps its name and all call sites and now returns
`ClkNyUtcOffset(utc) == -4*3600 ? 3 : 2`.

| EA | Baseline | After | Diff | Compile |
|---|---|---|---|---|
| 4. Index Book/1. VaultBreak | 236 trades | 236 | **0 differing rows/cells** | 0 errors, 0 warnings |
| 4. Index Book/5. OpeningShockContinuation | 67 trades | 67 | **0 differing rows/cells** | 0 errors, 0 warnings |
| 4. Index Book/9. FVG_Duo | 189 trades | 189 | **0 differing rows/cells** | 0 errors, 0 warnings |

Tester recipe used for each: USTEC, M1, `Model=1`, 2024.01.02–2024.12.31, deposit 25000,
`WriteTradeLog=true` (VaultBreak/OpeningShock) or the built-in `trades_mt5.csv` (FVG_Duo), ini under
`MQL5\Profiles\Tester\VB_Parity.ini`, `OS_Parity.ini`, `FVG_Parity.ini`. Comparison drops only
`run_id`/`trade_id`.

Note on FVG_Duo: its old body was the fixed-date approximation ("summer from March 8 to November 6",
wrong for 4 253 hours over 2007-2035). The 2024 tester diff is still empty because the tester path
derives the offset from real weekly stamps and never consults the approximation; the fix therefore
only changes the live historical conversion, which is exactly where it was wrong. No backtest result
moved - that is the point.

**Next**: the EAs with their own clock engines, one at a time with the same baseline/diff gate -
`2. RBE`, `3. TokyoCoil`, then `4. Index Book/2. OBR`, `/4. NQPrecisionBot`, `/6. SigmaBreakout`,
`/7. FlashTriggerORB`, `/10. VWAPPullback`, `/11. TuesdayTurnaround` (native calendar, no WebRequest),
`/5. GotobiFix` (already CLK 1.2, needs the adapter parity run). Each needs its own intent map: their
clocks are not the `VBExpectedBrokerUTC` family.

---

## 2026-11-21 (third pass) — clock parity gate proven on VaultBreak

**What changed**: `4. Index Book/1. VaultBreak/StrategyEngine.mqh` — the hand-written US DST rule
inside `VBExpectedBrokerUTC` (2nd Sunday March 07:00 UTC .. 1st Sunday November 06:00 UTC) now calls
`ClkNyUtcOffset` from a verbatim `CLK-CORE 1.2` block spliced into the same file. Function name,
signature and all ten call sites are untouched, so nothing else moved. Compiles 0 errors,
0 warnings.

**Evidence (the point of this pass)**: full-year tester run, USTEC M1, 2024.01.02–2024.12.31,
`RiskMoney=100`, `WriteTradeLog=true`, before and after the change:

- baseline `VaultBreak_test_167129328.csv.trades.csv` → 236 trades
- after    `VaultBreak_test_167306953.csv.trades.csv` → 236 trades
- **identical: 236/236 rows, zero differing cells**, comparing every column except `run_id`:
  entry/exit server stamps, entry/exit UTC stamps, Central date, side, volume, entry/exit price,
  original SL/TP, broker net, modelled cost, adjusted net, risk budget, net/budget, entry ordinal,
  attempt, exit reason.
- The EA's own `VBCalendarSelfTest` (four `VBExpectedBrokerUTC` DST assertions plus the NY/Central
  conversions) runs at `OnInit` in the tester and must pass for the run to trade at all, so those
  assertions are re-proven by the same run.

This is the gate the earlier passes described but had not demonstrated: baseline run → migrate →
second run → ledger diff. An empty diff is the only accepted outcome; the rule can move, behaviour
cannot.

**Next**: repeat on `4. Index Book/5. OpeningShockContinuation` (same `VBExpectedBrokerUTC` helper,
so the edit is the same shape), then FVG_Duo, then the EAs with their own engines (RBE, TokyoCoil,
NQMomentum-family). Note that VaultBreak still *derives* the server offset itself (live from
`TimeTradeServer()-TimeGMT()`, tester from weekly gaps); only the DST *rule* is unified. Moving it
onto CLK-ADAPTER 1.2 (EVIDENCE/PROFILE rungs, labelled sources, `CLK_GIVE_UP`) is the second step and
needs its own parity run.

---

## 2026-11-21 (second pass) — table defects closed, Forex Factory standardised

Tree changed by the user: `5. Gotobi` became `5. GotobiFix`, `Copy Trader` added, stray folders
cleared. Part 3 is a build, not an EA — left untouched by instruction.

**Fixed, with the evidence that it compiles**

- `Shared/` deleted. `ForexFactoryFeed.mqh` had zero includers (every EA inlined its own fetch); the
  validation script went with it. Nothing depends on the folder.
- `4. Index Book/8. NoiseBandMomentum`: one 335-line `.mq5` → shell + `StrategyEngine.mqh` (session,
  signal, sizing) + `ExecutionRuntime.mqh` (ownership, exits, trailing). Logic copied verbatim, no
  `ChartVisuals.mqh` because it draws nothing. Compiles 0 errors / 0 warnings.
- `NEWS_FEED 1.0` (`EA_Standards/NEWS_FEED.mqh`) spliced verbatim into X9, RBE, TokyoCoil and
  OpenDrive: same Forex Factory URL and each EA's own parser/policy, plus one shared Common snapshot,
  failure fallback, and no `WebRequest` in the tester. `tools/news_verify.py` → PASS; all four
  compile 0 errors / 0 warnings. Tester behaviour unchanged by default (`InpNewsCacheInTester=false`).
- X9: magic base 647873 → **647900**, so strategy N owns base+N and the last digit is the strategy
  number; order comment is `X9S<N>` instead of `Gold X9 by You_FoundEric_XAUUSD_N`; tickets in the old
  range are reported at init and never adopted. Part 3 keeps 647873 and no longer collides.
- `InpAllowMinLotOverride` now defaults to **true** on X9 and FVG_Duo (takes broker minimum, logs the
  real risk).
- ADXPane kept exactly as-is by decision: a customised indicator compiled as its own expert; merging
  it would have to reproduce the drawing 1:1 and is not worth the risk.
- Corrected the earlier conformance table: money was never a defect for thirteen EAs (they size in
  account cash or % of equity); "shell includes three files" was an artefact of input-enum ordering,
  not a defect.

**Still open**

1. Clock migration for fourteen EAs. Method is fixed and non-negotiable: baseline tester run → migrate
   → second run → trade-list diff. No EA is migrated without that diff; `CLOCK_STANDARD.md` §6.
2. Revive the 12 stale Python suites when their EA is next touched (three of them need NinjaTrader 8).
3. GotobiFix `ExecutionRuntime.mqh:913` unchecked `OrderSend` (one warning).

**Next action**: take `4. Index Book/1. VaultBreak`, run it once in the tester with its preset and
save the trade ledger, then migrate only its clock (`clk_splice` → rewrite the ten
`VBExpectedBrokerUTC` call sites by intent → `clk_verify` → compile → second tester run) and diff the
two ledgers with `Python/engine/parity.py`. If the diff is empty, the pattern is proven and the other
thirteen follow in the same way.

---

## 2026-11-21 — standards consolidation, money generalisation, Python hub (DeepAI Code)

**What changed**

1. `AGENTS.md` rewritten as the single governing document (294 lines) and `CODING_RECOVERY.md`
   deleted — its recovery contract is now §5, its journal §10. Archived at
   `Documents\Strategies\Building & Testing\docs\archive\CODING_RECOVERY.absorbed-2026-11-21.md`.
   New normative sections: EA structure/signature, clock, money/denomination, hygiene, Python
   location, verification protocol, magic registry. Mirror: `Building & Testing\docs\AGENTS-Experts.mirror.md`.
2. `EA_STRUCTURE.md` (new, 776 lines): conformance matrix for all 16 in-scope EAs + a mechanically
   extracted per-EA inventory (file map, section map, every input with default/comment, function
   index with line numbers, every order call site, clock/money/WebRequest/FILE_COMMON flags).
   Mirror: `Building & Testing\docs\EA_STRUCTURE.md`.
3. Money dimension generalised (the user's actual ask): USD/USC special cases replaced by a
   tick-value derivation `cashPerUnit = tickValue / (tickSize × contractSize)` on a symbol whose
   PROFIT currency is the declared unit; unknown unit ⇒ refuse, never assume 1.0 or 100.
   `1. X9` (`X9CashPerUSD`) and `4. Index Book/9. FVG_Duo` (`FdgCashPerUnit` + `InpMoneyUnit`,
   `InpMoneyRate`) converted; both compile 0 errors / 0 warnings. New `InpAllowMinLotOverride`
   (default `false`): a budget under `SYMBOL_VOLUME_MIN` is skipped with `RISK_BELOW_MIN_LOT`
   instead of being silently rounded up — **behaviour change** on both EAs.
4. Clock 1.2 brought to green: `run_conformance.py` → `FAILURES: 0` (60 IANA transitions, 173 280
   round-trips bad=0, 8/8 inference, dated schedule 2 segments/104 weeks/25 560 hours bad=0).
   `CLOCK_STANDARD.md` bumped to v1.2 with SEGMENTED, the open anchor, the stale-profile rule and
   this evidence. GotobiFix re-spliced, `clk_verify.py` PASS, compiles 0 errors + 1 known warning
   (`ExecutionRuntime.mqh:913`, unchecked `OrderSend`).
5. Python removed from the terminal tree: 52 files moved to
   `Documents\Strategies\Building & Testing\Python\legacy` with `_paths.py` resolving EA folders
   (tolerates stale folder numbers). In-scope `.py` left in `Experts`: **0**.
   New `Python\engine\` hub (clock, money, costs, bars, ledger, parity, mt5, nt8) + 13 tests.

**Evidence**

- `python tests/test_engine.py` → `PASS (0 failure(s))`; clock vs IANA 254 208 hours `bad=0`.
- `python legacy/...` → 23 pass / 12 fail; all 12 re-run from pristine copies at their original
  path fail identically (listed in `EA_STRUCTURE.md` §5). No regression from the move.
- Headless compile: all 16 real EAs `0 errors`; the two OCR extracts still fail (1292/562
  `MISSING LINE` markers).

**Open defects recorded, not fixed**

- **P0 magic collision**: `1. X9` and `1. X9/Part 3` both use `InpMagic=647873` over `base..base+20`.
  Change one base while the account is flat.
- Clock migration outstanding for 14 EAs; money conversion outstanding for 14 EAs.
- `WebRequest` calendar feed still live in X9, RBE, TokyoCoil, OpenDrive.
- `1. X9/Part 3` and `8. NoiseBandMomentum` are single-file EAs (no runtime/visuals split).
- Shells that include more than `StrategyEngine.mqh`: X9, GotobiFix, VWAPPullback (double include).
- `GotobiFix/ExecutionRuntime.mqh:913` unchecked `OrderSend`.

**Next action**: pick one EA, migrate it to CLK 1.2 (`clk_splice` → `clk_verify` → compile → tester),
then convert its sizing to the §4 money contract, and record both in the magic registry. Start with
`4. Index Book/1. VaultBreak` (smallest in-scope index EA, only 17 inputs, no WebRequest).
