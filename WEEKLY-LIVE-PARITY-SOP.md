# WEEKLY-LIVE-PARITY-SOP — Weekly live-correctness + live-vs-tester parity check

Owner: Eric
Applies to: The5ers Bootcamp live book (`26899008`, seven sleeves) and the VPS research/backup terminal (`26899211`)
Modeled on: `VALIDATION-SOP.md` Stage 7 (parity replay, per build)
Version: 1.1 — 2026-12-21 (moved into the repo; raw terminal trade exports are committed evidence)

---

## 0. Iron rules (agent must enforce every week)

1. **Read-only on live terminals.** Never restart, reconfigure or kill the live VPS/local terminals during the weekly check. Tester replay runs only in an isolated `/portable` MT5 copy. Ask before any deploy or terminal restart.
2. **No code, set, binary or VPS change from this check.** Findings go to the report and handoff; fixes are separate approved work. The holdout `2024-01-01..2026-08-31` stays frozen; no historical re-fit.
3. **Judge per trade**, never on aggregates. Compare entry minute, direction, size, exit, P&L sign for every live trade.
4. **Every mismatch is classified.** Allowed classes: `lot drift` (tester spread model), `broker/generated-tick price`, `EXECUTION BUG` (code does not do what MODEL.md says, incl. state/restart hazards), `unexplained`. "Unexplained" is a failed gate, never rounded into a pass.
5. **Evidence over memory.** After a restart, resume from verified artifacts; if a fact is carried from another session mark it unverified. Never claim a run you did not perform.
6. **Report honestly.** A failed gate is stated as failed, with counts and causes. Partial live capture is labeled partial (state exact cut-off server time).
7. **No credentials in chat/output; no secrets or local-only automation committed.** `vps_automation/` and `VPS-ACCESS.md` stay local; temp paths stay out. Everything that proves live performance — the raw terminal trade exports, the weekly report and the handoff — is committed to the repo.
7a. **Raw terminal exports are the portfolio proof.** The deals/history files copied straight out of the terminal (`deals_YYYY.MM.dat`, `history_YYYY.MM.dat`, a terminal statement export when produced, `book_audit.csv`) are the primary record of what the live accounts actually traded. Live-vs-tester parity is **forward-test verification only** — it shows the bots still behave as modelled; it is not the proof of portfolio performance and never replaces the raw exports.
8. **Timezones are derived, not assumed.** Tester reports/logs use broker server time; live journal uses VPS local time (UTC+1 on this box, server UTC+2, verify per run via `serverAheadOfNYMinutes` and journal lines). Convert live +1 h to server, and re-verify around DST changes.
9. **Never kill a terminal you did not start.** For the isolated tester, kill only its own `terminal64.exe` / `metatester64.exe` processes by path.
10. **One attempt per weekly trigger, no polling loops.** A weekly check runs after Friday NY close (server Saturday morning) or on the next working session; if a run fails, diagnose, record, and retry only against the isolated copy.

---

## 1. Weekly trigger and outputs

Run once per completed trading week (Mon–Fri, server date). Expected outputs:

| output | location |
|---|---|
| Durable raw capture (ops PC) | local capture dir `weekN-evidence-YYYYMMDD\` (main + other, logs, EA logs, charts, gv state, trades) with `capture-manifest.json` — not in the repo |
| **Repo raw trade evidence** | `live-evidence/<firm>/<weekN>-YYYYMMDD/` — copies of the terminal trade files (`deals_*.dat`, `history_*.dat`, `book_audit.csv`, round-trips JSON, `capture-manifest.json`) |
| Weekly report | `reports/prop-firms/The5ers-20K-Bootcamp/live/YYYY-MM-DD-weekN-live-vs-backtest.md` (this report is the Stage 7 parity artifact) |
| Tester reports | isolated portable copy root `wkN_<sleeve>.htm`; parsed JSON in temp |
| Handoffs | newest entry prepended to repo `AI-HANDOFF.md` and `Other\FVG Duo\AI-HANDOFF.md` |
| Cleanup | VPS shadow copy + staging deleted once history transferred; portable temp may stay until report committed |

The run is autonomous: read the handoffs, capture, copy the raw trade exports into the repo evidence dir, replay, compare, write report, prepend handoffs, commit/push report + evidence + handoffs. Only stop to ask the user for actions outside this SOP (deploy, live restart, credential use, deleting non-temp data).

---

## 2. Evidence capture (before analysis)

1. Identify terminals and accounts, never infer from server name alone:
   - main live: VPS `10CE948A1DFC9A8C27E56E827008EBD4`, account `26899008`, install `C:\Program Files\FivePercent Online MetaTrader 5\terminal64.exe`.
   - backup/research: `D0E8209F77C8CF37AD8BF550E51FF075`, account `26899211` (research demo; check server/live flag each week); local PC terminal may be a different running session — do not touch.
2. Freeze the window: Mon 00:00 server through Fri 23:59 server (NY close). If capture time cuts the week short, record exact cut-off server time and mark partial.
3. Capture into durable evidence dir from both terminals:
   - `Logs\YYYYMMDD.log` (terminal journal) and `MQL5\Logs\YYYYMMDD.log` (EA prints), all days in the week plus capture day;
   - `charts\chart*.chr` (exact EA inputs + chart symbol/timeframe/magic);
   - `bases\gvariables.dat` (EA state keys) and `MQL5\Files\book_audit.csv`;
   - `bases\FivePercentOnline-Real\trades\<login>\deals_YYYY.MM.dat` + `history_YYYY.MM.dat` when present;
   - write `capture-manifest.json` with source host, terminal dirs, account logins, capture timestamp (server and UTC), file list/sizes/hashes.
3a. Copy the raw trade files into the repo evidence dir `live-evidence/<firm>/<weekN>-YYYYMMDD/` (same main/other split, trade files + `book_audit.csv` + `capture-manifest.json`; logs, charts and tester reports stay local). That copy is the committed portfolio proof; if a terminal statement export (HTML/XLSX from Toolbox → History) exists, commit it beside the `.dat` files.
4. Parse chart inputs into `parsed-chart-inputs.json` (symbol, period, every EA input incl. `WriteTradeLog`, magic family, fixed size/risk).
5. Reconstruct live round trips into `weekN-roundtrips.json`:
   - attribute by `(symbol, magic)` and journal order/deal tickets; map sleeves: X9 family `760101–760121` XAUUSD, OBR NAS100 `760107` fixed magic from source, OD NAS100 `760106`, Flash NAS100 `760104`, Tokyo USDJPY `760105`, Gotobi EURJPY `760102`, Gotobi USDJPY `760103`.
   - pair entries/exits by order/deal ticket, not naive FIFO: X9 can open multiple same-second positions; pair by ticket/time.
   - include day/time local, server (+1 h converted), volume, prices, gross reconstructed P&L, tickets. Separate capture-day trades outside the week (e.g. Monday Dec 14 after week 2) from the week.
   - note balance anchors and whether an account statement exists; gross is reconstructed, costs ≈ balance delta − gross.

---

## 3. Isolated tester replay

Prep:
1. Create/copy an isolated `/portable` MT5 tree under `AppData\Local\Temp\opencode\mt5-wkN-portable`. Never point the tester at the live data dir.
2. Use the deployed binaries actually running on the VPS (hash/size-check `.ex5` against VPS copies). If local and VPS copies differ (X9/Gotobi have differed), copy the VPS-deployed `.ex5` into the portable tree. Record hashes.
3. Obtain broker history for the window:
   - if live `*.hcc` history is locked, create a VPS VSS shadow copy (`[WMIClass]'root\cimv2:Win32_ShadowCopy'.Create('C:\','ClientAccessible')`), copy only needed symbol history to staging, transfer, then delete shadow/staging.
   - NAS100 M1 history is usually the blocker: confirm tester log shows bars covering the window (e.g. history loaded through the week before and appended).
4. Use exact **chart `.chr` inputs**, not published `.set` files, for parity. Published `.set` files use EA defaults and can differ from the live chart.
5. Write tester ini: `TestDate` = Mon date → Saturday date (ToDate is exclusive), `Model=0` every-tick generating, requested deposit = live balance anchor (tester log may round/ignore decimals), leverage tester hardcodes (record vs live). Run each sleeve on its chart symbol/timeframe.

Execution:
6. Before every run kill only portable `terminal64.exe`/`metatester64.exe` (stale `metatester64` from a previous run causes silent failure). Wait for report file up to 90 s; re-check report existence; do not rely on process exit alone.
7. Tester logs are UTF-16LE; reports are UTF-16LE HTML. Parse deal rows (`YYYY.MM.DD` time, deal, symbol, side, dir, lots, price, order, commission, swap, profit, balance, comment). Some EAs fail EA CSV export in tester (Flash prints `FLASH_TRADE_EXPORT_FAIL`) — then the HTML report is the source, note it.
8. Save parsed trips/rows to `wkN_tester_parsed.json` plus summary. Verify multi-position sleeves manually (X9 FIFO bug in generic parser: pair by order/time/deal).

Replay caveats to record every week:
- tester synthetic-tick spread differs from live broker spread (week 2: USDJPY/JPY 0.028 vs 0.003; X9 fills at stop price while live gaps);
- tester report time = server time; tester balance/leverage rounding;
- replay has no restarts; external live restarts can expose state/date hazards (week 2 Flash);
- recompiled-but-not-reloaded EAs: check load times vs compile time and loaded init lines (`CLK_ANCHOR_AUDIT`, `OBR_CLOCK_READY` etc.).

---

## 4. Per-trade comparison

For each sleeve build rows: live trip (local→server +1 h) vs tester trip matched by sleeve + first entry signal time/direction. Score:

- entry minute + direction match (primary Stage 7 gate);
- size match (exact lots);
- exit time match (report drift in seconds; same session/exit type; note trail timing);
- P&L sign match;
- price/P&L drift and class.

Classification rules:
- **lot drift** only when tester spread changes stop distance/risk-based lot (Tokyo week 2: 0.04/0.05 vs live 0.05/0.06);
- **broker/generated-tick price** when signal time/direction match but fill/exit price differs (X9 stop-price fill vs live gap; Gotobi/OD small drift; trail exit on synthetic ticks);
- **EXECUTION BUG** when code/state does not implement MODEL.md or live behaviour cannot be reproduced by the same build without a platform/state explanation: refused/rejected orders, silent skip, restart/date-key state loss, sign flip, wrong size for same spread conditions, missing order modification. Give file/line and a fix candidate, but do not edit under this SOP;
- **unexplained** only after checking log lines, state files, build/load times, chart inputs, history and time zones. Must count as failed gate.

Also inspect any same-week commit (`git show <sha>`) touching the seven engines/runtimes: separate presentation-only changes (comments, encoding, visuals/dashboard/indicator attach, tester-only panel repaint, tester fixture key) from real logic; record result in the report.

Scorecard (required):
```
Entry minute + direction: matched/liveTotal = x%  (gate >= 95%)
Direction: ...; size exact: ...; exit matched: ...; sign matched: ...
Unexplained mismatches: N (gate = 0)
Verdict: PASS/FAIL with named failing trades and classes
```
Week 2 example (2026-12-15): 19/21 = 90.5% strict minute+direction → FAIL on strict minute; classifications lot drift (Tokyo), generated-tick price (X9/Gotobi/OD/OBR), restart/UTC-date state hazard (Flash 12.08), main pre-10:31 skip (OBR Friday; backup + current build reproduce). No sizing change made or recommended for artifacts.

---

## 5. Special checks

- **Friday/session anomalies:** split main vs backup/research account by terminal data dir; verify order ownership by `(symbol, magic)`; check state keys (`entries/pending/blocked/signal/risk/poslo`) and init logs for loaded build differences. If `WriteTradeLog=false` hides the decision, say the gate is unproven — do not guess it as fact.
- **Restart-sensitive EAs:** list live EA/terminal restart times (init lines) and compare with missed/extra trades. Week 2 Flash: restarts at 01:39/01:54 local on 12.08 (after UTC midnight, inside CT session day) made `SetRange()` use the new UTC date and drop the Dec-7 target; tester without restarts took the 05:45 server overnight trade, consuming the per-UTC-date gate and skipping live's 22:15 server entry (`FLASH LATE_BREAK_IGNORED` mislabels the UTC-date refusal). Classify as state/restart code hazard, fix candidate: key target range to CT session day.
- **Local PC API:** if `MetaTrader5.initialize` fails (`-10003`), do not kill the local terminal; use the isolated portable tester path and VPS shadow history.

---

## 6. Reporting and closeout

1. Write/update the weekly report with: status table (capture completeness, tester replay, balance anchor, holdout), live reconstructed result by sleeve, per-sleeve evidence, Friday/attribution analysis if any, tester method + caveats, per-trade parity table, diff classifications, scorecard/verdict, what this does not establish.
2. Prepend a dated, evidence-only entry to repo `AI-HANDOFF.md` and the FVG Duo `AI-HANDOFF.md` (newest first; never overwrite another interface's entry). Include what changed, evidence paths, blockers/unverified, single next action.
3. Commit and push the report, the handoff and the raw trade evidence dir (`live-evidence/<firm>/<weekN>-YYYYMMDD/`). Do not commit credentials, `vps_automation/`, temp paths, or local-only files.
4. Cleanup: delete VPS shadow copy and `%LOCALAPPDATA%\Temp\wkN-hist` staging after history is transferred; verify no portable `metatester64` remains; leave live terminals untouched.

---

**Deployment/rearm:** use the [contract spec checklist](research-standard/BOOK-CONTRACT-SPEC-CHECKLIST.md) to compare each execution symbol with its Stage 5b sizing spec on the exact target account/server. A parity score does not substitute for this deployment check.

## 7. Stop conditions / escalations

- Live terminal not running, account changed, or chart/EA missing → record, do not restart; ask owner.
- Deploy needed to fix an EXECUTION BUG → report fix candidate; wait for explicit approval (VPS terminal restart rules apply).
- Holdout or sample altered → stop, amend preregistration first.
- Tester replay cannot produce history/report after 2 clean attempts → document exact failure and blocking evidence; never fabricate numbers.
- Never change sleeve sizing/risk parameters to chase parity differences; report artifacts and keep frozen config.

---

## 8. Operational addendum — 2026-12-15

- **Deploying EA files to the VPS:** stage a zip of the repo mirror
  (`strategies/mt5/**/*.ex5|*.mq5|*.mqh`), back up each terminal's
  `MQL5\Experts` and `MQL5\Profiles\Charts\Default`, stop both terminals by
  exact exe path, copy, verify SHA256 per file, then start via
  `schtasks /run /tn "MT5-Start-Terminals"`. The 2026-12-15 backup is at
  `C:\ProgramData\mt5-deploy-backup-20261215`. Check open positions/orders
  before stopping.
- **Tester history sync caps at the last completed day.** On 2026-12-15 the
  portable tester synced history only to 2026.12.14 and ran `12.14` only even
  with `ToDate=2026.12.16`; a `FromDate=2026.12.15` run returned
  `set mode to math calculations or adjust testing dates`. Replay the current
  day after the next server day, or record the day as pending.
- **Tokyo Coil account config differs by design.** Main `26899008` chart05:
  `News_Flatten_Before=true`, `RiskPct=0.0`, `RiskMoney=6.67`, `MagicC1=760105`.
  Research `26899211` chart05: `News_Flatten_Before=false`, `RiskPct=0.25`,
  `RiskMoney=0.0`, `MagicC1=26093001`. A research position held through the
  news window while main is flat is expected config behavior, not a missed
  main trade. Check the main EA journal for the entry/close before calling a
  miss.
- **OBR live logging:** main OBR chart now has `WriteTradeLog=true`; future
  OBR skips should name the gate directly. Do not turn it off for parity runs.
- **Week-3 partial capture:** `week3-evidence-20261215` includes 12.14–12.15
  to 15:20 local; main restarted 15:07 local and research 15:05 local. Re-run
  the 12.15 replay after 12.16 and append to the week-3 report.
- **Tester has no news calendar.** `NewsGuardIsTester()` in
  `ExecutionRuntime.mqh` makes the news guard inert in tester mode, so
  `NEWS_FLATTEN` exits never fire in replay (Tokyo Coil 12.15: live exit
  15:25 server, tester 19:00 time exit). Compare live news-flatten exits to
  the EA journal, not to tester exit time.
- **Portable tester history bootstrap (2026-12-16):** `preliminary downloading
  of M1 history` times out after ~13 s on first run; history keeps downloading
  in the background and the next run succeeds. XAUUSD/EURJPY needed several
  attempts; copying local research terminal
  `bases\FivePercentOnline-Real\history\XAUUSD\2025.hcc|2026.hcc` into the
  portable `Bases` tree fixed X9 immediately. Tester `ToDate` is exclusive
  (`FromDate 2026.12.14`, `ToDate 2026.12.17` ran 12.14–12.15).
- **12.15 replay result (2026-12-16):** 12.14 re-run with 12.15 history now
  matches GotobiFix exits at 12.15 02:55 server (12.14 exits 4/4 matched);
  12.15 live trips entry minute+direction 4/4, lots 3/4 (Tokyo spread model),
  exits 3/4 (Tokyo news-flatten inert), P&L sign 4/4. 12.16 replay pending
  after 12.17.
- **Cleanup:** delete the portable tree and temp replay helper/logs after the
  report is written; rebuild next week. Live local terminal untouched.
- **Week-3 closeout replay (2026-12-19):** 12.16–12.17 replayed with
  `FromDate 2026.12.16 ToDate 2026.12.18`; 12.18 rows taken from a
  `FromDate 2026.12.17 ToDate 2026.12.19` run (GotobiFix legs opened 12.17
  19:00 local must be in-window or the 12.18 02:55/03:30 server closes do not
  exist). Tester `ToDate` exclusive; a one-day 12.18 run is wrong for
  GotobiFix. Main entry: 12.16–12.18 live unique trips 17: entry minute+dir
  17/17, lots 17/17, exits 14/17, P&L sign 16/17. Details:
  `reports/prop-firms/The5ers-20K-Bootcamp/live/2026-12-15-week3-live-vs-backtest.md`.
- **VPS terminal restarts show up as exit mismatches.** On 2026-12-18 the
  main terminal stopped 21:28:57 local, restarted 21:40:41, `system shutdown`
  stopped it 21:44:15 and it restarted 22:42:29 (log in
  `week3-evidence-20261219/main/Logs/20261218.log`). OBR's scheduled 21:30
  local exit was missed; the EA flattened the stale position at 21:41:08
  local on recovery (live +36.15 vs tester +34.88). Classify delayed exits
  against this log before calling an EA defect. Also check `Logs\*.log` for
  `terminal stopped due to system shutdown` / `experts removed` on any day
  with an odd exit.
- **Capture after the server-day rollover.** Main `Logs\YYYYMMDD.log` and
  `MQL5\Logs\YYYYMMDD.log` flush at local ~23:00 (server midnight). A capture
  before that is partial and must be labelled with the cut-off server time
  (`week3-evidence-20261218` cut-off 20:35 server). The complete week-3
  capture is `week3-evidence-20261219` (06:04 local 12.19 = 07:04 server).
- **Tester history download quirks (2026-12-19):** NAS100 M1 download timed
  out after 10 min on first run and completed in the background; next run
  succeeded. GotobiFix E/U first launches stalled on `liveupdate
  terminal64.exe /update` with no tester start; re-running the same ini
  worked. Always re-run a 0-byte report once before investigating.
- **`daily_check.py` ownership fix (2026-12-18):** OBR fixed magic is
  `91008012` and FlashTriggerORB is `91008071` in source (`StrategyEngine.mqh`)
  — not the 76010x ladder. `MAGIC_SYMBOL` now maps `91008012: NAS100` (OBR),
  `91008071: NAS100` (Flash); `daily_check.py` re-ran clean RC 0. Do not
  re-add bogus 760104/760107 entries.
- **Charts profile capture:** `MQL5\Profiles\Charts\Default\chart01..08.chr`
  is the live profile set. 12.19 charts carry an extra `InpPanelTheme=0` on
  charts 01–04; trading inputs were unchanged. Use
  `parsed-chart-inputs.json` for replay inputs, not raw chart bytes.
- **SOP location note:** this file moved to
  `Documents\Portfolio\Deplotments\Trades\WEEKLY-LIVE-PARITY-SOP.md` on
  2026-12-18 17:29 local (with `Set-Files/`). Older references to
  `Documents\Strategies\WEEKLY-LIVE-PARITY-SOP.md` point to the old path.
