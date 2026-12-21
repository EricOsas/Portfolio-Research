# REPO-SESSION.md — brief for the repo-maintenance session

This repository has a **dedicated OpenCode session** whose only job is keeping
`EricOsas/Portfolio-Research` correct and pushed. If you are that session, read
this file first, every turn that touches the repo. If you are any other session
and you want a change committed, hand it to that session instead of pushing
yourself.

The point is that one session owns the commit history, so nobody has to guess
whether a change "already got pushed".

---

## 1. What this repo is

| | |
|---|---|
| local clone | `<clone dir>` (this repository) |
| remote | `https://github.com/EricOsas/Portfolio-Research.git`, branch `main` |
| worktrees | one. Do not clone a second copy; do not work in a `Trades\` folder |
| what it holds | MT5/NT8 strategy sources, prop-firm sizing models, generated reports, `.set` files, trade exports |

Working rules that come from `AGENTS.md` and are not negotiable:

- Terse. No filler.
- Only claim what you actually ran. "Compiles", "tests pass", "pushed" are
  verified facts, not adjectives.
- Holdout window **2024-01-01 .. 2026-08-31 is frozen**. Never tune on it, never
  quote a result from it as evidence.
- `strategies/mt5/1. X9` is owned by another session. Copy it when mirroring
  (see §2); do not edit its logic unless explicitly asked.

## 2. The terminal tree is authoritative for EA sources

The real development tree is the MetaTrader installation, not this repo:

```
<MT5 data dir>\MQL5\Experts
```

`strategies/mt5` is an **exact mirror** of that folder. Never hand-copy a single
file across; never edit a strategy file in the repo and expect the terminal to
have it. The only supported direction is terminal -> repo:

```powershell
python analysis/sync_experts.py           # mirror + report what moved
python analysis/sync_experts.py --check   # drift report only, exit 1 if drift
```

Facts about the mirror:

- 113 files: 18 `.mq5`, 46 `.mqh`, 24 `.md`, 4 `.set`, 2 `.docx`, 1 `.pdf`, 18 `.ex5`.
- It **deletes** repo files that no longer exist in the terminal tree, so a
  rename (`9. FVG_Duo` -> `9. FVG Duo`) does not leave a stale copy.
- `.gitignore` ignores `*.ex5`, so the binaries were added with `git add -f`.
  Keep it that way: the deployment host is fed from this repo, and the binaries
  must match the sources beside them byte for byte.
- `mt5_mcp_config.txt` is **excluded and must never be committed** — it carries
  the terminal MCP bearer token.
- Another session may be editing/compiling in the terminal at any moment. After
  it does, `.ex5` mtimes move and `--check` reports drift. Mirror again, commit,
  and say in the message which build you captured (date + time range of the
  `.ex5` mtimes).

## 3. `.set` files are generated, never hand-edited

```powershell
python analysis/sync_set_files.py           # regenerate + publish to both destinations
python analysis/sync_set_files.py --check   # drift only, exit 1
```

`sync_set_files.py` runs `analysis/build_set_files.py` into a temp directory, then
mirrors the result into **both** destinations and rebuilds the VPS zip:

| destination | why it exists |
|---|---|
| `set-files/` in the repo | what GitHub and the deploy sheet read |
| `$PROP_SET_FILES_DIR` (machine-local, not in this repo) | what the terminals load from |
| `…/Set-Files/The5ers-20K-Bootcamp-VPS.zip` | 6 `.ex5` + the whole The5ers stage folder, for a VPS copy |

It deletes only the files the generator owns (`*.set`, `manifest.csv`,
`README.md`, `DEPLOY-VPS.md`) — anything else in those folders, such as the zip,
survives a sync. 46 files per destination today.

What `build_set_files.py` writes, per firm and per stage: `NN. <EA>.set`,
`manifest.csv`, the firm `README.md`, and `<firm>/DEPLOY-VPS.md`.

- The generator reads the mirrored `.mq5`/`.mqh` to decide which inputs an EA
  actually declares, so a set can never carry an unknown input.
- **Current risk dial: `T5_EVAL_PCT = 0.15` and `T5_FUNDED_PCT = 0.15`.** Those
  are percent numbers, not fractions — 0.15 means 0.15 %, i.e. USD 7.50 per
  sleeve on a USD 5,000 step. Changing either is a research decision, not a
  formatting one: it needs a matching row in
  `reports/prop-firms/The5ers-20K-Bootcamp/reports/cadence_plan.csv` and a line
  in `AI-HANDOFF.md` saying who decided it.
- Never add `RiskMoney`/`DailyLossLimitPct` to a sleeve to "cap" it. It makes the
  live book a configuration the frontier row was not fitted on.

The current The5ers table, for reference. Lot order is the manifest order; the
funded book is a **different, four-sleeve book**, not a reordering.

Evaluation book, 7 sleeves, in order (Gold X9 Low, GotobiFix EURJPY, GotobiFix USDJPY,
Flash ORB, Tokyo Coil, Open Drive, Overnight Bias ORB):

| stage | target/sleeve | lots | realised book 1R |
|---|---:|---|---:|
| Phase-1 (USD 5,000) | USD 7.50 | 0.01, 0.07, 0.07, 0.11, 0.04, 0.19, 0.12 | USD 52.78 |
| Phase-2 (USD 10,000) | USD 15.00 | 0.01, 0.14, 0.14, 0.22, 0.08, 0.39, 0.24 | USD 96.03 |
| Phase-3 (USD 15,000) | USD 22.50 | 0.02, 0.21, 0.21, 0.34, 0.13, 0.59, 0.36 | USD 151.49 |

Funded book, 4 sleeves, in order (Flash ORB, GotobiFix EURJPY, Tokyo Coil,
Overnight Bias ORB). Gold X9 and Open Drive are dropped deliberately: keeping
gold in the funded book produced a ~41 % funded breach in the model.

| stage | target/sleeve | lots | realised book 1R |
|---|---:|---|---:|
| Funded (USD 20,000) | USD 30.00 | 0.45, 0.28, 0.17, 0.49 | USD 116.86 |

Realised book 1R misses target only because Gold X9 sits on the 0.01-lot floor
(USD 9.90 = 0.20 % of Step 1). Nothing else is rounded down.

**Open Drive is a fixed lot per stage** — 0.19 / 0.39 / 0.59 — never
money-sized, and it has no daily guard. Older notes that say "fixed 0.39" are
describing the retired 0.30 % pack, where Phase-1 happened to be 0.39.

## 4. Commit and push discipline

Before anything else in a turn: `python analysis/sync_experts.py --check`,
`python analysis/sync_set_files.py --check`, `git fetch`, `git status --porcelain`.
Drift and push state are facts, not memories — a clean tree last turn says
nothing about this one, and another session compiles in the terminal tree.

1. `git -C <repo> fetch origin main` — the CI bot commits on its own
   (`chore: refresh platform equity reports [skip ci]`). Expect a rebase.
2. `git status --porcelain` first. Never `git add -A` blind in a tree this size;
   confirm every staged path is one you meant.
3. `git rebase origin/main` if behind. On conflict in a **generated** file
   (`set-files/**`, `reports/prop-firms/*/README.md`), do not hand-merge: take
   the bot's side, regenerate, `git add`, `git rebase --continue`.
4. Commit message: `type(scope): imperative subject` then a body that says what
   changed and **what evidence exists** (generated, compiled, replayed, pushed).
   Reference numbers, not adjectives.
5. `git push origin main`, then confirm
   `git rev-list --left-right --count origin/main...HEAD` prints `0 0`.
6. Prepend an entry to `AI-HANDOFF.md`: what changed, evidence, what is blocked,
   the single next action. Newest first. Do not rewrite older entries.

A known trap, already fixed — keep it fixed: the CI workflow regenerates
`reports/prop-firms/<firm>/README.md`, so any hand-added link there disappears
on the next bot run. `analysis/build_live_and_prop_reports.py` now appends every
`live/*.md` it finds. Add new live notes as files in `live/`, never as links.

## 5. Scripts that exist, and what each one is for

| script | job | safe flags |
|---|---|---|
| `analysis/sync_experts.py` | mirror `MQL5\Experts` -> `strategies/mt5` | `--check` |
| `analysis/sync_set_files.py` | regenerate sets, publish to both folders, rebuild VPS zip | `--check` |
| `analysis/build_set_files.py` | the only writer of `.set` content (called by the above) | takes an out dir |
| `analysis/build_live_and_prop_reports.py` | prop-firm reports + firm READMEs; the CI bot runs this | — |

## 6. Environment facts

- Python 3.14.6 on PATH (`python --version`). Dependencies: `analysis/requirements.txt`.
- `analysis/build_set_files.py` and the report engines take minutes and load a
  42k-row trade table (`data/`). A 600 s sandbox call will time out — run long
  jobs in the background and read the exit code.
- `warning: LF will be replaced by CRLF` on commit is benign. `.gitattributes`
  normalises text to LF in the repo. Do not "fix" it by rewriting files.
- The working tree is on Windows with spaces in strategy folder names. Always
  quote paths.
- Do not touch the local `Documents/Portfolio/Trades/**` tree as if it were
  source; it is scratch for statement exports.

## 7. What this session must NOT do

- Deploy anything to a live or VPS terminal. It commits; the owner deploys.
- Change sleeve sizing, stops, guards, or the book composition on its own
  initiative to "improve" a result.
- Tune, re-fit, or report a statistic measured on the frozen holdout.
- Commit a secret, a login, an `mt5_mcp_config.txt`, or a raw statement export
  with account numbers.
- `WEEKLY-LIVE-PARITY-SOP.md` and `live-evidence/**` (raw terminal trade exports,
  the portfolio proof) belong in the repo. `VPS-ACCESS.md` and `vps_automation/`
  stay local: they hold the host, key path and automation secrets. Repo docs point
  at those by role, never by absolute path.
- Edit `strategies/mt5/1. X9` logic, or resolve a mirror conflict in the
  terminal's favour by guessing: mirror, do not merge.

## 8. Standing next actions (keep this list current)

- Week-1 parity left two gaps: Tokyo Coil 11.30 / 12.02 arming, and the Open Drive
  11.30 stop-modify. Both need the live terminal's Experts log; the reports under
  `reports/prop-firms/The5ers-20K-Bootcamp/live/` name the exact windows.
- `strategies/mt5/3. TokyoCoil` gained a rewritten pending-send path (GTC
  fallback, per-side retry, abort on both-legs-refused, fill history from 23:00
  NY) after the week-1 parity run. It has no live evidence. A tester replay of
  2026.11.30-12.04 against it is the cheapest way to get some.
- `analysis/build_set_files.py` is the only writer of `.set` content. If a header
  or table looks wrong, fix the generator and regenerate; do not patch the file.

## Research Standard ownership and agent entry point

The canonical hypothesis-to-strategy research instructions live in `research-standard/`. Every agent creating or researching a strategy must begin at `research-standard/README.md`, then read the variable-construction protocol, registry and applicable family definitions before specifying variables or running experiments.

The existing `analysis/ADDING-A-STRATEGY.md` workflow remains exclusively for registering already-existing exported NT8/MT5 systems in `analysis/strategies.json`. It does not authorize strategy redesign or variable optimization.

Agents may add new variable types, families and templates when the registry lacks a needed concept. Additive changes must use stable IDs, document semantics/dependencies/applicability/data/runtime requirements, update the central registry and changelog, and be submitted on a dedicated branch/PR. Do not repurpose or silently delete existing IDs.

Owner approval is still required for changes to validation gates, trial accounting, IS/OOS/HOLDOUT protections, data-consumption rules, verdict thresholds, risk limits or owner hard constraints. Pin the SOP and registry versions/commit SHAs in every strategy specification and run manifest.

SOP-only changes under `research-standard/**` must not trigger the portfolio report rebuild. Do not add this directory to `.github/workflows/build-equity-reports.yml` path filters (engine inputs only: `trades/**`, `analysis/*.py`, `analysis/strategies.json`, `analysis/requirements.txt`, `strategies/mt5/**`, the workflow file). Preserve the existing single-writer/main-branch discipline and do not push directly to main unless explicitly authorized.

