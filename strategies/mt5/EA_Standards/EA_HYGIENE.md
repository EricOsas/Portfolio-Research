# EA ORIGINALITY & NAME HYGIENE - skill for any agent touching an EA

**Rule of one sentence: an EA names things only in its own name, and never carries another EA's, broker's, prop firm's or vendor's identity.**
When you read another EA to learn from it, you take its *idea*, never its *text*.

## 0. Prompts the user can paste

**A. Clean one existing EA**
> Read `EA_HYGIENE.md` fully. Clean the EA in `<path>` (work on a copy). Establish its identity (name, prefix, allowed externals) and pass it to the linter on the command line
(`--own-name`, `--own-prefix`, `--allow`) - **never** by adding a file to the EA folder, which breaks the
four-file rule. Run `tools/ea_lint.py <path> --strings`, review every finding and every string literal by meaning (not just by tool hit), rename or rewrite everything that belongs to another EA, a broker, a prop firm or a vendor so that it speaks only in this EA's own name, handle persisted identifiers per section 6, keep behaviour identical, then re-run the linter until it says CLEAN. Report per section 8.

**B. Audit every EA (report only, no edits)**
> Read `EA_HYGIENE.md` fully. For every EA folder under `<root>` (a folder containing a `.mq5`): take its identity from the folder name and the .mq5 stem (no file is written), run `tools/ea_lint.py <folder> --own-name <Name> --own-prefix <Px> --strings --json`, and give me one table: EA, own prefix, number of findings by category (foreign EA name, foreign prefix, broker/firm/vendor, user-facing string, comment, file name), the three worst offenders with file:line, and your confidence that each finding is real. Also list every EA whose default Magic number equals another EA's. Do not modify anything.

**C. Build a new EA that learns from another**
> Read `EA_HYGIENE.md` fully. Build `<NewEA>` as specified. You may read `<OtherEA>` only to understand `<feature>`. Follow section 4 (Understand, Specify, Rebuild): first write the behaviour spec of the feature in your own words, then implement from the spec with names that belong to `<NewEA>`. Do not paste code from `<OtherEA>`. Standard blocks (`CLK-*`) are the only allowed verbatim code. Before finishing run `ea_lint.py` and report.

## 1. What counts as contamination
Contamination = any appearance of an identity that is not the EA's own:
- another EA's **name, acronym, prefix, or casing variant** (`ORB`, `Orb`, `Tc`, `TC_`, `FvgDuo`, ...),
- a **broker / prop firm / data vendor / signal provider** name (any spelling),
- a stale **description of another strategy** (comments, headers, tooltips, README text),
- identifiers whose *style* is another EA's brand (`TcPanelDraw`, `OrbJournal`) even if the word itself seems generic.

Not contamination:
- shared **concepts and domain words** (range, session, breakout, gap, spread, trail),
- **MQL5 API names** and constants,
- the **author/copyright/link lines** that the user's architecture standard requires in every file,
- the **standard blocks** `CLK-CORE` / `CLK-ADAPTER` (neutral `Clk`/`CLK_` namespace, shared by design, verbatim),
- a firm or broker name when the EA's **declared purpose** is that firm's rules (declare it with `--allow` on the linter command line), and only where the firm's rules are actually implemented.

## 2. Where it hides (check all, not just code)
| Vector | Examples |
|---|---|
| Identifiers | function/global/struct/enum/class names, constants, `#define` guards (`TC_STRATEGY_ENGINE`) |
| Inputs | identifier, label comment, `input group` titles, default values, example values in comments |
| Chart objects | object-name prefixes (`ORB_PANEL.`), label texts, panel titles, button captions, **tooltips**, legend/dashboard rows |
| User-facing text | `Comment()`, `Alert()`, `Print`/`PrintFormat` tags (`ORB_CLOSE_`), notification text, error messages |
| Persistent keys | `GlobalVariable` names, file names (journals, locks, lease, state), CSV headers, order **comment tags**, magic number defaults |
| Metadata | `#property description/copyright/link/version`, file header comments, doc comments, README, `.set` preset names/keys |
| Folder/file names | the EA folder, `.mq5` name, include names |
| Logic wording | comments like "same as X", "ported from X", "X convention", "verified on <broker>" |

## 3. Establish the EA's identity first
Identity is given on the command line; no file is added to the EA folder (an EA is exactly four files):

    python tools/ea_lint.py "4. Index Book/6. SigmaBreakout" ^
        --own-name SigmaBreakout --own-prefix SB --allow Inp CLK Clk NF News NEWS
## 4. Learning from another EA: Understand, Specify, Rebuild
When told to "look at / learn from / use the structure of" another EA:
1. **Understand.** Read it for behaviour: what it guarantees, which edge cases it handles, why. Note the failure modes it guards against.
2. **Specify.** Write the feature's behaviour spec in your own words: inputs, outputs, invariants, edge cases, failure handling. The spec must contain no names from the source EA.
3. **Rebuild.** Implement from the spec, in the target EA's naming, structure and wording. Choose names from the target EA's domain.
4. **Copy budget.** Verbatim code is allowed only for: (a) the standard `CLK-*` blocks via `clk_splice.py`, (b) MQL5 API calls and idioms. Anything else you would have pasted must be re-expressed. If you catch yourself copying a block, stop and write the spec instead.
5. **Check.** Run the linter. Read your own diff for: prefixes you did not invent, comments that explain another EA's strategy, tooltips or labels about features this EA does not have, default values (server names, magic numbers, file names) carried over.
6. **Do not import behaviour you were not asked for.** Copying a feature drags unrelated guards, inputs and UI along; include only what the target's spec requires.
Structure reuse is fine when the user's architecture standard defines it (the four-file layout, panel layout rules): follow the *rule*, not the source file's text.

## 5. Clean an existing EA (procedure)
1. Work on a copy. Keep the original untouched until the end.
2. Pass the identity on the command line (section 3). If the identity is unclear, ask the user; do not guess.
3. Run `python3 tools/ea_lint.py <ea_dir> --strings`. Read **every** finding and **every** string literal in the `--strings` dump; the tool finds names, you judge meaning (a tooltip describing a feature this EA lacks has no name for the tool to hit).
4. Triage each finding: *real contamination* / *shared concept* / *legitimate allow*. Add legitimate ones to `allow=` with a one-line reason in the report. Be conservative: when unsure, ask.
5. Rewrite, do not just rename: if a comment explains another EA, replace it with a correct statement about this EA or delete it. If a string describes another strategy, rewrite it for this one. Identifiers with a foreign prefix take this EA's prefix (check for collisions first).
6. Persistent identifiers: follow section 6 before renaming any.
7. Re-run the linter until `SUMMARY: CLEAN` (or only declared `allow=` items remain). Search manually for names the registry cannot know: ask the user for any EA/broker/firm not yet in `tools/ea_registry.txt` and add it.
8. Prove behaviour unchanged: compile (MetaEditor, zero errors) and a Strategy Tester run on the same data before and after must give an identical trade list. A rename-only change must not move a single trade.
9. Report (section 8).

## 6. Renaming persisted identifiers safely
Renaming can orphan live state. Treat these as migrations, never casual edits:
| Item | Risk | Rule |
|---|---|---|
| `GlobalVariable` keys, lock/state file names | running EA loses its saved state (leg state, close intents) | rename only when the account is flat and the EA is detached; note it; do not leave old keys behind |
| Order/deal **comment tags** | recovery or reconciliation may match on them | find every comparison first; rename tag and matcher together |
| **Magic number** | positions stop being recognised | never change a deployed magic; if the default equals another EA's, change the *default* only and tell the user which deployed charts must be set explicitly |
| Input **identifiers** | existing `.set` presets stop loading | rename identifier + update the folder's `.set` files, or keep the identifier and fix only its label; say which |
| Journal CSV names/headers | downstream tools (Python, sheets) break | keep stable unless the user agrees; otherwise change the name and give a migration note |
When in doubt, do the safe half (label/comment/string) and list the risky half for the user to approve.

## 7. Defaults that must be unique per EA
Magic number defaults, journal/lock file names, `GlobalVariable` key stems, chart-object prefixes, log tags. Two EAs sharing any of these can collide on one account/terminal. Check against every other EA in the user's folder.

## 8. Final report (always this shape)
```
EA: <name>   prefix: <p>   allow: <list>
Findings before: <n> (by category)    After: CLEAN | <remaining with reasons>
Changed: <files>   Renamed identifiers: <old -> new, count>   Rewritten text: <count + examples>
Persistent items touched: <none | list with migration note>
Behaviour proof: compile <ok/log>, tester trade list before/after <identical | differences explained>
Not verified: <what you could not check and why>
Registry additions suggested: <names>
```

## 9. Tools (in `tools/`)
- `ea_lint.py <ea_dir> [--strings] [--json] [--own-name N --own-prefix P --allow T ...]` - finds registry names (EA/broker/vendor) in code, strings, comments and file names; flags foreign recurring prefixes; `--strings` dumps every string literal by sink (chart text, alerts, logs, files, globals) for semantic review.
- `ea_registry.txt` - USER-OWNED list of EAs, brokers, firms, vendors (`kind,match,token`). Keep it current: every new EA or broker the user mentions gets a line (name, acronym, prefix variants).
- `clk_verify.py` / `clk_splice.py` - clock standard (see `CLOCK_STANDARD.md`).
The linter is a lead generator with real limits: it cannot know a name that is not in the registry, nor judge that a sentence describes the wrong strategy. You must read the `--strings` dump and the comments yourself.

## Reading `ea_lint.py` output

`CODE`, `STRING`, `COMMENT` and `FILE` findings are defects: another EA's name, a broker/firm/vendor, a
foreign file. Fix them.

`SUSPECT_PREFIX` is **informational**: it lists any identifier prefix that is not the EA's single declared
prefix. These are expected and not defects:

- `Inp` — the input convention every EA uses.
- `NF`, `News`, `NEWS` — the shared news feed (`NEWS_FEED.mqh`).
- `CLK`, `Clk` — the shared clock (`CLK_CORE.mqh`, `CLK_ADAPTER.mqh`).
- A second house prefix where the EA genuinely has one (`Tc`/`TC`, `Gf`/`GF`, `TT`/`tt`, `Fvg`/`Fdg`,
  `OS`/`OSC`, `TSL` on RBE, `Run`/`DD` on X9).

A prefix belonging to **another EA** is a real defect wherever it appears. Session finding of exactly that
kind: `OpeningShockContinuation` was carrying `VB*` identifiers and `gt*` globals from `VaultBreak`; renamed
to `OS*`/`os*`, recompiled 0/0, ledger unchanged (134 deals, 26312.64, identical).

## Why there is no `ea_identity.txt` any more

An EA folder holds exactly four files: `<Strategy>.mq5`, `StrategyEngine.mqh`, `ExecutionRuntime.mqh` and
(only if it draws) `ChartVisuals.mqh`. A fifth file that exists only to tell a linter who the EA is has no
place in a live `Experts` tree, so the identity is passed as arguments. `SUSPECT_PREFIX` lines are then
expected noise (they list every prefix that is not the EA's single declared one, including `Inp`, `NF`,
`News`, `CLK`); `CODE`/`STRING`/`COMMENT`/`FILE` findings remain the real ones.

## The custom ADX pane follows the EA, not the chart

`ADXPane.mq5` is an indicator, not an EA file; it is the one accepted extra in an EA folder because the panel
reads ADX. The invariant: **the pane must read the timeframe the EA decides on**, and the period the EA passes.

| EA | decision TF | pane TF | status |
|---|---|---|---|
| OvernightBiasRangeBreakout | M15 | M15 | correct |
| FlashTriggerORB | M15 | M15 | correct (pane was missing from the folder - shipped) |
| SigmaBreakout | M30 | M15 -> M30 | **fixed**: the pane showed a different timeframe than the panel |
| VWAPPullback | M1 | M1 (own Wilder engine) | correct |

The pane's level 20 matches the panel's `ADX: x / 20` text; no strategy branches on ADX - it is display only in
all four, so a wrong pane timeframe was a display defect, never a trading one.
