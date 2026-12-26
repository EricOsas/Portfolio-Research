# MT5 EA Panel Standard (v2)

**Applies to:** every EA in `MQL5\Experts\**` that draws an on-chart info panel (`ChartVisuals.mqh`).
**Normative implementation:** [`PanelKit.mqh`](PanelKit.mqh) (v2 primitives) and the runnable
[`PanelTemplate.mq5`](PanelTemplate.mq5) / [`PANEL_TEMPLATE.md`](PANEL_TEMPLATE.md).
**Reference EA implementation:** Gold X9 `1. X9\ChartVisuals.mqh` (2026-12-19, `RenderInfoPanel`,
`PanelThemeApply` and the helper block above `RenderInfoPanel`).
**Gate:** `python tools/panel_lint.py <ChartVisuals.mqh>` or `--all <root>` must print `PASS`.
**Status:** v2 introduced in Gold X9 on 2026-12-19 (compile `0 errors, 0 warnings`; pixel-scan
screenshot audit pending). The other fourteen panels keep their existing v1 body layout until ported,
but every panel must satisfy the shared contracts: theme input, plot reserve, resize refit,
explanatory tooltips, canonical toggle click and idempotent namespaced drawing (§2, §4, §7, §8, §10).

**Scope:** display only. Nothing in this standard touches signals, orders or risk values.

A panel is a card, not a text dump. It must be legible at a glance, never clip, never overrun its
frame, never stretch across the chart, and be re-creatable from scratch on any tick without leaking
a single object. v2 replaces v1's ragged two-column prose rows with four fixed sections: status
row, account grid, risk block, strategy table.

Changes versus v1, in one list: body font `Segoe UI Semibold` 9 pt → `Consolas` 8 pt (title stays
`Segoe UI Semibold` 9 pt); vertical rhythm fixed at `PanelDpi(20)` with only horizontal spacing
scaling (`PanelS`); palette re-tinted into theme globals; status line becomes a coloured badge;
money gains thousands separators and loses the in-cell currency prefix; captions shortened and
sentence-cased; risk meter gains a tiered bar; toggle becomes flat (border = header band); the
session clock drops its own `NY` suffix and gains a display-only timezone input; object names become
semantic `Row_<key>` with a per-pass sweep; the every-row frame fit and the `Rule` object are gone.

---

## 1. Anatomy and fixed layout (v2)

All chrome uses the standard header: shadow pair, card, 32 px header band, 1 px hairline, 9 pt title
and a flat 22×22 toggle. Coordinates are pixels at 96 DPI wrapped in `PanelDpi()` or `PanelS()`.

| Part | Object key | Geometry | Fill / border token |
|---|---|---|---|
| Shadow 2 | `SHD2` | `(x+5, y+5, w, h)` | `PK_SHADOW2` |
| Shadow 1 | `SHD1` | `(x+2, y+2, w, h)` | `PK_SHADOW1` |
| Card | `BG` | `(x, y, w, h)` | `PK_PANEL_CARD` / `PK_PANEL_BORDER` |
| Header band | `HDR` | `(x, y, w, 32)` | `PK_PANEL_BG` / `PK_PANEL_BORDER` |
| Hairline | `HAIR` | `(x, y+32, w, 1)` | `PK_PANEL_BORDER` |
| Title | `Header` | `(x+8, y+8)` | 9 pt `Segoe UI Semibold`, `PK_TEXT_BODY` |
| Toggle | `PanelToggle` | `(x+w-29, y+5, 22, 22)` | bg `PK_PANEL_BG`, border `PK_PANEL_BG`, `-` / `+` |
| Dynamic rows | `Row_<key>` | key semantics, not numeric slots | see §3–§6 |

- `x = y = 15` from the chart's upper-left corner.
- The toggle is flat: its border colour equals the header band colour, so only the `+/-` glyph shows.
- There is no `Row_0..255` numeric convention and no retired `<prefix>Rule` object. Every dynamic
  object is `<prefix>Row_<semantic-key>` and every pass sweeps `<prefix>Row_` objects it did not
  draw in that pass (§7).
- The frame is not fitted from every row label's painted extent; only the header label keeps the
  cached extent fit so a collapsed/expanded title never crowds the toggle.

### 1.1 Four sections

Sections are separated by 1 px `PK_RULE` rules inset 1 px from the border. Vertical rhythm is fixed:
header band 32 + hairline 1; status row 36; body row pitch `PanelDpi(20)`; section padding
`PanelDpi(8)`. Horizontal spacing scales with the body font: `PanelS(px)` is
`PanelDpi(round(px × font / 9))`:

| Token | Value | Notes |
|---|---:|---|
| side padding | `PanelS(12)` | left/right inner edge |
| column gap | `PanelS(20)` | gap between the two cells of a grid |
| caption-to-value gap | `PanelS(8)` | inside one KV cell |
| clock caption-to-value gap | `PanelS(6)` | gap between the zone caption and its value |
| text bottom line | `row top + PanelDpi(18)` | lower anchor shared by captions and values |
| status badge height | `PanelDpi(20)` | horizontal padding `PanelS(16)` |
| risk bar height | `PanelDpi(4)` | 2 px below risk row, 8 px above the grid; omitted when not tiered (grid then starts 4 px below the risk row) |
| section padding | `PanelDpi(8)` | top/bottom of the account and risk grids |
| table header | `rowH` then a 1 px rule and 2 px | then one `rowH` per strategy row (Gold X9: nine rows) |
| total row | 2 px + 1 px rule + 2 px, `rowH` | Magic cell stays blank and is skipped |
| bottom padding | `PanelDpi(8)` | below the total row |

Sections in order:

1. **A — status row.** Coloured status badge on the left; display clock caption on the right, then a
   middle dot (`ShortToString(183)`) and the value in muted (amber when the value contains
   `unresolved`).
2. **B — account grid, row-major.** `Balance | Open P/L` on row 1; `Equity | Realized P/L` on row 2.
3. **C — risk block.** Full-width caption/value risk row; a horizontal bar only when
   `Lotsizing_Method == Tiered_Lotsizing` (fill `TieredLotEff` clamped 0..100, always `PK_TEXT_POS`);
   then the grid `Max allowed DD | Current DD`, `Frequency | Lot sizing`.
4. **D — strategy table.** Six columns `#`, `Magic`, `Trades`, `Win`, `Net`, `Lots`; one row per
   strategy; then rule and totals row.

Captions sit on the left edge of each cell with `ANCHOR_LEFT_LOWER`; values sit on the right edge
with `ANCHOR_RIGHT_LOWER` at the same bottom line. No text-width guessing is used for right
alignment. Font size and row pitch are fixed constants, never inputs.

---

## 2. Palette and theme (v2)

Themes are presentation-only; geometry, fonts, paddings and sizes never change with the theme.
DARK (default) is the charcoal card; LIGHT is the dim-light card. `PanelThemeApply()` /
`PkThemeApply()` must be the **first statement of every paint pass**, before any chrome is drawn.

### 2.1 Tokens

Any deviation is a defect.

| Token | DARK | LIGHT | Used for |
|---|---|---|---|
| `PK_PANEL_CARD` | `C'13,17,24'` | `C'174,182,196'` | card fill |
| `PK_PANEL_BG` | `C'21,27,38'` | `C'158,167,184'` | header band, toggle fill and flat border |
| `PK_PANEL_BORDER` | `C'40,50,68'` | `C'110,121,142'` | border, hairline |
| `PK_SHADOW2` | `C'6,6,6'` | `C'20,24,32'` | outer shadow |
| `PK_SHADOW1` | `C'12,12,12'` | `C'34,40,52'` | inner shadow |
| `PK_TEXT_TITLE` | `C'240,180,41'` | `C'96,56,0'` | table headings, amber badge/limit text |
| `PK_TEXT_BODY` | `C'228,234,244'` | `C'14,20,32'` | title, key values |
| `PK_TEXT_MUTED` | `C'122,135,156'` | `C'46,56,76'` | captions, dashes, disabled limits |
| `PK_TEXT_POS` | `C'61,220,132'` | `C'6,80,40'` | positive results, risk bar fill, active badge |
| `PK_TEXT_NEG` | `C'255,92,92'` | `C'136,20,20'` | negative results, red badge |
| `PK_RULE` | `C'30,38,52'` | `C'150,159,176'` | section hairlines, table rules |
| `PK_TRACK` | `C'30,38,52'` | `C'142,151,168'` | risk bar track |
| `PK_TEXT_CELL` | `C'196,206,222'` | `C'28,38,56'` | strategy table cells |

Badge sets (`PK_BADGE_BG[3]`, `PK_BADGE_TX[3]`, `PK_BADGE_BD[3]`, index 0 red, 1 amber, 2 green):

| Set | DARK bg / text / border | LIGHT bg / text / border |
|---|---|---|
| 0 red | `58,21,23` / `255,122,122` / `107,34,38` | `222,178,178` / `120,18,18` / `176,108,108` |
| 1 amber | `52,40,12` / `240,180,41` / `100,78,20` | `222,204,152` / `98,60,0` / `170,140,70` |
| 2 green | `16,48,34` / `61,220,132` / `30,90,60` | `178,210,190` / `6,78,40` / `104,150,124` |

The light theme is called "Dim light" in the dropdown and follows the Gold X9 revamp
(2026-12-19): a mid-grey card (relative luminance about 0.46, not the earlier near-white
0.97) so it no longer glares on a dark chart. The shadow rectangles stay dark in both
themes (light shadows read as a bright halo on a dark chart). Every text colour meets at
least 4.5:1 contrast on the card; badge texts about 6:1.


The badge set is chosen from the status colour: `PK_TEXT_POS` → green (2), `PK_TEXT_TITLE` → amber
(1), anything else → red (0).

**Token names.** Gold X9's embedded implementation keeps the original `CLR_*` names
(`CLR_PANEL_CARD`, `CLR_PANEL_BG`, `CLR_PANEL_BORDER`, `CLR_SHADOW2`/`CLR_SHADOW1`,
`CLR_TEXT_TITLE`/`BODY`/`MUTED`/`POS`/`NEG`/`CELL`, `CLR_RULE`, `CLR_TRACK`,
`CLR_BADGE_BG`/`TX`/`BD[3]`); `PanelKit.mqh` exposes the identical tokens as `PK_*`
(`PK_PANEL_CARD`, …, `PK_BADGE_BG`/`TX`/`BD[3]`). Values and usage are identical; only the prefix
differs. The light/dark values above are the single source of truth in `PanelThemeApply()` /
`PkThemeApply()`.

### 2.2 Wiring

```mql5
enum ENUM_PANEL_THEME {
   PANEL_THEME_DARK  = 0,   // Dark - charcoal card, pale text
   PANEL_THEME_LIGHT = 1    // Dim light - soft grey card, dark text
};
input group " "
input group "Panel"
input ENUM_PANEL_THEME InpPanelTheme = PANEL_THEME_DARK; // Dashboard theme; display only, never affects signals
```

Contract:

1. **No colour literals on panel objects.** Rects, labels, buttons and rows take palette tokens;
   chart annotations (trade boxes, levels, session fills) keep their own palette.
2. **Apply before chrome.** Theme application runs before the first chrome rect/label of the pass.
3. **Geometry is theme-invariant.** A theme never triggers re-measure or re-fit.
4. **No per-theme branches at the draw site.** Rows ask for a token; the palette decides.

---

## 3. Typography and measurement (v2)

- **Title / chrome:** `Segoe UI Semibold`, **9 pt** (`Header` label only).
- **Body, captions, values, table headings and table cells:** `Consolas` at fixed constant
  `X9_PANEL_FONT_PT = 8` (`PK_FONT_BODY = 8` in `PanelKit.mqh`). Captions and values use the same
  size. The constant is not an input; never add a font-size EA parameter.
- Narrow charts: `bodyFont = MathMin(bodyFont, 8)` when the plot is under 500 px, so text never
  enlarges on a narrow chart.
- `OBJPROP_FONTSIZE` takes points. `TextSetFont()` takes tenths of a point as a **negative** number:

```mql5
int PanelTextWidthF(string text, int fontSize, string font) {
   uint w = 0, h = 0;
   if(!TextSetFont(font, -fontSize * 10) || !TextGetSize(text, w, h) || w == 0)
      return PanelDpi((int)(StringLen(text) * fontSize * 0.75));
   return PanelDpi((int)w) + 2;   // exact at 96 DPI; 2 px covers glyph overhang only
}
```

A positive `TextSetFont` size is interpreted as a pixel height and under-measures by roughly half;
that defect under-sized every v1 panel. Percentage width margins (`* 108/100`) are forbidden: they
produce visible dead space and hide bad measurement.

Height helper: `PanelTextH(fontSize) = PanelDpi(round(fontSize * 1.75))`.

---

## 4. Sizing, plot reserve and resize

**Panel width (v2).** The expanded panel width is the maximum of:

- the header requirement (`title + gap + 22 px toggle + inset`, gap ≥ 10 px),
- `PanelS(380)` minimum design width,
- status row requirement,
- widest KV grid row (`caption + kvGap + value`) plus side padding and column gap,
- risk row requirement,
- table visible width plus `2 × padX`.

Then clamp to `chartPlotWidth - 2 × x` so the card never reaches the price scale. Width is computed
from content each pass, never latched. A shorter render cannot inherit a longer width; a shrunk and
re-expanded chart returns to the same frame.

**Collapsed.** Header-only card: `titleWidth = measured title + 8 + 29 + 8`; the label's cached
painted extent may widen it and the toggle slides clear of the title. Height is 32 px + hairline;
body `Row_` objects are deleted, not hidden.

**Plot reserve.** Width and height fit the *plot*, not the raw chart window:

```mql5
PanelPlotW() = chartWidth  - (56 + (_Digits > 3 ? (_Digits - 3) * 9 : 0));
PanelPlotH() = chartHeight - 26;
```

Status row, toggle and table must stay inside `chartPlotWidth - 2*x`; rows never sit under the
price scale or time scale.

**Resize.** `CHARTEVENT_CHART_CHANGE` clears the refresh cache and re-renders/refits in the same
event. Any second-based refresh includes plot dimensions in its cache key (`LastPanelSecond == now`
plus `lastPW`/`lastPH`, or `PkResized()` before the same-second return).

**Vertical guard.** Never emit a row that would cross the bottom of the plot; if a layout is
clamped, section heights and the frame must be computed for the visible geometry, and the final row
sweep must remove anything omitted.

**Caps and wrapping (legacy v1 rows).** When a panel still uses prose/caption rows, body text is
capped (`max(200, min(plotWidth × 3/5, 320))`), wrapped on word boundaries and hard-split for an
over-long token. v2 cells are abbreviated rather than widened.

---

## 5. Content contract (v2)

### 5.1 Status badge

Exact `X9BadgeText` / `PkBadgeText` mapping (the middle dot is `ShortToString(183)` so the file
encoding cannot break it):

| `GetStatusText()` / override | Badge |
|---|---|
| Algo trading off (toolbar) | `ALGO OFF · toolbar` |
| Algo trading off (EA settings) | `ALGO OFF · EA settings` |
| Trading disabled (account) | `DISABLED · account` |
| Market closed | `MARKET CLOSED` |
| Trading active | `ACTIVE` |
| `TOTAL DD BREACH`, `DAILY DD BREACH`, `NEWS UNAVAILABLE`, `PRE-NEWS FLATTEN`, `NEWS BLACKOUT` | unchanged, upper case |

Badge text uses the body font, text colour `PK_BADGE_TX[set]`, fill/border from the same set.
Tooltip on badge rect (with `"\n"` only for no-tooltip decoration; badge carries `PkTip("Status",
statusStr)`) and badge label both explain the status field with its current value.

### 5.2 Display clock (display-only timezone)

New input in the `Panel` group: `input ENUM_PANEL_TZ InpPanelTimezone = PANEL_TZ_NY;` — **display
only**; sessions, news and signals still use New York time. The enum options and captions:

New York (EST/EDT) default, Lagos (WAT, UTC+1), Local / PC time, London (GMT/BST), Frankfurt
(CET/CEST), Dubai (GST, UTC+4), Kolkata (IST, UTC+5:30), Shanghai (CST, UTC+8), Tokyo (JST, UTC+9),
Sydney (AEST/AEDT).

- Caption on the status row shows the city name (`New York`, `Lagos`, `Local`, …). Value is `HH:MM`
  (trailing `" NY"` stripped before display because the caption names the zone).
- Tooltip: New York uses `PkTip("New York", value)`; other zones show the zone tag, e.g.
  `WAT, UTC+1`, via `PkTip("Panel clock", caption + " " + value + " (" + tag + ")")`; unresolved
  clocks show `clock unresolved` and amber text.
- New York keeps using the EA's own resolved clock string (e.g. `GetNYTimeString()`) so the default
  is unchanged. EAs with a different clock string adjust the strip.
- Non-New-York zones use `TimeGMT()` plus a hard-coded offset: EU rule (last Sunday March 01:00 UTC
  to last Sunday October 01:00 UTC) for London/Frankfurt; Sydney rule (first Sunday October to
  first Sunday April) for Sydney; no DST for Dubai, Kolkata, Shanghai, Tokyo, Lagos. `TimeGMT()` and
  `TimeLocal()` follow the simulated clock in the Strategy Tester; Local is the PC clock when live.
  If a government changes a rule, edit the zone helper.
- **No duplicate clock on the panel.** A lower KV row whose caption equals the header clock's zone
  caption (`clockCap`, e.g. a `New York` row while the header shows `New York`) is dropped from
  the row arrays right after the header clock resolves and before width tiers and wrapping. The row
  returns as soon as `InpPanelTimezone` selects a different zone. Rows naming a zone the header can
  never show (`Central`, `UTC`, `Server`) are unaffected. Gold X9 has no lower clock row, so it
  needs no such filter.

### 5.3 Account grid and number format

- Row-major: `Balance | Open P/L`, `Equity | Realized P/L`.
- Captions are sentence case: `Balance`, `Open P/L`, `Equity`, `Realized P/L`, `Risk meter` /
  `Risk scaling` / `Fixed lots`, `Max allowed DD`, `Current DD`, `Frequency`, `Lot sizing`.
- Formatting (`X9Money` / `PkMoney`): thousands separators, two decimals, **no currency prefix in
  cells** (currency is in the tooltip), `+` on positive P/L where sign is requested, negative values
  carry `-`, values rounding to 0.00 have no sign.
- P/L colours: green above `+0.005`, red below `-0.005`, otherwise body colour. Formatting and
  colour thresholds are exact.
- Account tooltip values include the account currency, e.g. `USD 5,012.50`.

### 5.4 Risk block

- Risk caption is mode-dependent: `Risk meter` (Tiered), `Risk scaling` (risk-scale), `Fixed lots`
  (manual); value is `RiskRowValue()`.
- Bar is drawn **only** when `Lotsizing_Method == Tiered_Lotsizing`: track `PK_TRACK`, fill
  `PK_TEXT_POS` at `TieredLotEff` clamped 0..100 %, `PanelDpi(4)` high. Track and fill carry the
  `Risk Meter` tooltip (no tooltip on decoration rects elsewhere: `"\n"`).
- `Max allowed DD` shows `daily% / total%` when both limits are set, otherwise the configured limit
  or `Disabled`; full text stays in the tooltip. Colour: muted when disabled, amber when a limit is
  set.
- `Current DD` shows one decimal plus `%`; body colour when no limit is set, otherwise green, or red
  above 66 % of the limit.
- `Frequency` values: `Extremely low`, `Low`, `Moderate`, `High`, `Very high`, `Manual`.
- `Lot sizing` values: `Fixed lots`, `Tiered`, `Risk scaling`.

### 5.5 Strategy table

- Columns: `#`, `Magic`, `Trades`, `Win`, `Net`, `Lots`. First column left-aligned, all other
  columns right-aligned (`ANCHOR_RIGHT_LOWER`). Columns are spread evenly across the inner width
  with a minimum 10 px gap and the last column flush with the right inner edge. Do not distribute
  slack across every gap in a v1 two-group layout; v2 spreads evenly.
- Cells: `S1`…`S9` (not `Strategy 1`), magic integer, whole trade count, whole percent (`0%`,
  `100%`) or `-`, net money with two decimals or `-`, lots two decimals or `-`.
- An untraded row keeps `PK_TEXT_CELL` for identity/count cells, uses `PK_TEXT_MUTED` for dashes and
  result, and never shows `0.00`/`0%` as a result. `Net` is green/red/body only for a real result.
- Total row: `Total` in column 0, **Magic cell blank and skipped** (an empty `OBJ_LABEL` paints the
  literal word `Label`), aggregated trades, win %, net and lots. `Net` uses total-result colour;
  other total cells use `PK_TEXT_CELL`; dashes are muted.
- Narrow width drops whole columns by priority: Magic (1st), Win (2nd), Trades (3rd), Lots (4th),
  `#` (5th), Net (last). Never restack a record across two lines; minimum three columns remain.
- Tooltips: every heading and every cell explains its column (`X9CellTip` /
  `PkCellTip(field, strategyName, value)`) with the strategy identity and `Current: value`; total
  row cells use `Total Trades` / `Total Win` / `Total Net` / `Total Lots` tooltips.

### 5.6 Explanatory tooltips

Every panel label, caption, value, wrapped line, heading, title and toggle carries a tooltip that
states the meaning and the current value:

```text
<Field>: <what the field means>\nCurrent: <current value>
```

For table cells: `<Column> for <Strategy>: <column meaning>\nCurrent: <cell value>`.
A tooltip that only repeats the label or raw displayed text is a defect. On-chart tooltip objects
(trade boxes, fills, lines, zones, spread indicator) follow the same descriptive contract with
current prices/times/state. Decoration rectangles are explicitly no-tooltip via `"\n"`. v1
convenience helpers `TitleTip(collapsed)` remain valid; the toggle tooltip takes
`ToggleTip(collapsed, autoCollapsed)` and, when the panel auto-collapsed because the chart is too
small, must warn `Panel collapsed automatically: the chart window is too small to show it. Enlarge
the chart to expand it.` Direct descriptive title/toggle tooltips in Gold X9 v2 state the action
and current collapsed/expanded state.

---

## 6. Idempotency contract

`RenderInfoPanel()` / `RenderPanel()` may be called on every tick, timer tick and chart event; it
must be safe to call any number of times, in any order and after a partial failure.

1. **Namespaced names.** Every object starts with the EA's own prefix (`X9PFX()`, `PkPrefix()`).
   The prefix function/string is the single source of truth; no literal names scattered in code.
2. **Create-or-update.** `ObjectFind → ObjectCreate (once) → ObjectSet* (always)`. Never assume the
   previous pass happened. `PkCreateRectRaw`, `PkCreateLabelRaw` and `PkButton` implement this.
3. **Semantic stale sweep.** Every dynamic object is `<prefix>Row_<semantic-key>` and registers
   itself when drawn. At the end of the pass delete every `<prefix>Row_` object not drawn in that
   pass. Delete old rule objects / `Rule` retired key explicitly. A shorter render, dropped column
   or removed risk bar cannot leave the tail of a longer pass behind.
4. **Paint order.** Frame → title → rows → end of pass; creation order is paint order in MT5.
   Re-issuing shell properties does not move the card above rows. Restacking (when foreign chart
   objects appear) deletes and re-emits only the panel's own prefix, never foreign objects.
5. **Namespace isolation.** A panel deletes only its own prefix. `ObjectsDeleteAll(0, "")` and
   namespace-wide sweeps are forbidden; they delete other EAs' panels and user drawings.
6. **Empty label rule.** Never create/update an `OBJ_LABEL` with an empty text; an empty label
   paints `Label`. Skip it at the helper and in the table total row before constructing a name.
7. **Collapsed state is EA state, not object state.** `g_panelCollapsed` / `pkCollapsed` lives in
   the EA and survives re-render; it is persisted only if the EA already persists inputs.
8. **Canonical toggle click contract.**
   - The single `CHARTEVENT_OBJECT_CLICK` handler matches only the EA's own toggle object name.
   - Immediately clear `OBJPROP_STATE` (`false`) before/while flipping, so the button cannot stay
     latched or double-fire.
   - Flip collapsed state exactly once (`collapsed = !collapsed`), redraw/refit in the same event,
     and call `ChartRedraw(0)`.
   - Geometry is derived from the boolean each pass; no object property is read back as truth.
   - No live tick/timer polling for toggles. X9's tester-only `PollX9PanelButton()` is a documented
     exception because the Visual Tester does not reliably deliver `OnChartEvent` clicks; it is
     gated by `MQLInfoInteger(MQL_TESTER)` and never runs live.
9. **Tooltip helper rule.** Every label's tooltip is set through the explanatory helper; every
   table cell and heading uses the column helper; title/toggle carry their own descriptive tip.
10. **Cleanup.** `OnDeinit` wipes the whole own prefix once (`PkWipe()` / `ObjectsDeleteAll(0,
    prefix)`), restores any chart properties it changed (event flags, foreground) and deletes
    retired rule keys.
11. **No hidden state in objects.** Geometry is recomputed from content every pass; only the
    header extent cache (§4) is read back and it self-corrects.

---

## 7. Adoption and migration

New panel: copy `PanelKit.mqh` beside the EA or embed its primitives, then:

```mql5
#include "PanelKit.mqh"

input group " "
input group "Panel"
input ENUM_PANEL_THEME InpPanelTheme = PANEL_THEME_DARK; // Dashboard theme; display only, never affects signals
input ENUM_PANEL_TZ    InpPanelTimezone = PANEL_TZ_NY;   // Dashboard clock timezone; display only, never affects signals

int OnInit() {
   PkSetPrefix("MYEA_PANEL_");
   PkSetOrigin(15, 15);
   EventSetTimer(1);
   ChartSetInteger(0, CHART_EVENT_OBJECT_CREATE, true);
   RenderPanel();
   return INIT_SUCCEEDED;
}
void OnDeinit(const int reason) { EventKillTimer(); PkWipe(); }
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam) {
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == PkName("PanelToggle")) {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      pkCollapsed = !pkCollapsed;
      RenderPanel();
      ChartRedraw(0);
      return;
   }
   /* chart resize, object restack, etc. */
}
void RenderPanel() {
   PkThemeApply(InpPanelTheme);   // first statement of the pass
   PkSetBodyFont(PK_FONT_BODY);
   PkBegin("My EA | " + _Symbol, pkCollapsed);
   PkFrame(15, 15, 380, PkDpi(200));
   PkHeader(15, 15, 380, "My EA | " + _Symbol, titleTip, toggleTip, pkCollapsed);
   PkKV("a0", 27, 170, 60, "Balance", "5,000.00", PK_TEXT_BODY, PK_FONT_BODY, PK_FONT_BODY,
        "Balance", "USD 5,000.00");
   PkFinish();   // sweep unseen Row_ objects, ChartRedraw
}
```

Existing panel: keep the EA's own prefix and helpers when renaming is risky, but satisfy the shared
contracts in this order — measurement (`-fontSize*10`, `+2`), plot reserve/resize, semantic keys and
sweep, empty-label guard, explanatory tooltips, toggle click state clear, theme. `PanelTemplate.mq5`
and `PANEL_TEMPLATE.md` are the runnable v2 reference; `PanelKitProbe.mq5` is the compile-only probe.

### Reference symbol map (Gold X9 -> PanelKit)

- **Inputs:** `InpPanelTimezone` (enum `ENUM_PANEL_TZ`).
- **Constants:** `X9_PANEL_FONT_PT` (8); `PanelKit.mqh` uses `PK_FONT_BODY`.
- **Globals:** `CLR_RULE`, `CLR_TRACK`, `CLR_TEXT_CELL`, `CLR_BADGE_BG[3]`, `CLR_BADGE_TX[3]`,
  `CLR_BADGE_BD[3]`, `g_x9Seen[]`, `g_x9SeenN`, `g_x9Scale` (`PK_*` equivalents in the kit).
- **Functions:** `X9SundayOfMonth`, `X9EuDstActive`, `X9SydneyDstActive`, `X9PanelTzName`,
  `X9PanelZoneNow`, `X9PanelClock`, `X9Mono`, `X9RowName`, `PanelS`, `PanelTextWidthF`, `PanelTextH`,
  `PanelLabelAt`, `PanelRectAt`, `PanelKV`, `X9Money`, `X9BadgeText`, `X9FreqShort`, `X9LotShort`,
  `X9RiskCap`, `X9RiskTipField`.
- **Rewritten:** `PanelThemeApply`, `RenderInfoPanel` (everything after the status colour logic).
- **Unchanged and still used:** `X9PanelFrame`, `X9PanelTitle`, `CreatePanelRect`, `CreatePanelButton`,
  `PanelAccLabel` (header only), `X9Tip`, `X9CellTip`, `X9ColumnMeaning`, `X9FieldMeaning`,
  collapse/restack/delete logic.

### Per-EA adaptation points

- **Object prefix:** replace `X9PFX()` / `PkPrefix()` with the EA's own prefix. Keep `Row_` in the
  name because sweep/restack uses it.
- **Data sources:** map status string (`GetStatusText()`), EA New York clock (`GetNYTimeString()`),
  frequency (`TradeFrequencyLabel`), lot-sizing enums (`Lotsizing_Method`), risk value
  (`RiskRowValue`), `TieredLotEff`, `MaxDailyDDPercent` / `MaxTotalDDPercent`, `StratEnabled`,
  `StrategyLots`, magic range. Gold X9 has nine strategy rows (`stratTrades[9]`); EAs with other
  names or fewer rows adjust the table row count and arrays.
- **No tiered sizing:** drop the bar (the non-tiered path already exists) and map risk caption/value
  appropriately.
- **Timezone:** non-New-York zones use `TimeGMT()` plus offsets and the hard-coded DST rules above.
  The zone/DST helpers were checked against the IANA database for 2026 and 2027 (hourly) using a
  Python mirror; if a government changes its rules, edit the zone helper. Confirm the per-EA
  `unresolved` test: `GetNYTimeString()` must return text containing `unresolved` when the EA clock
  fails.
- **Enums:** `X9FreqShort` / `X9LotShort` names are Gold X9's; rename values for each EA.
- **Do not port the old X9 v1 ragged two-column rows or five-column table** into new EAs; v2 is
  status badge → account grid → risk block → six-column table with total row.
- **Old drawing conventions removed:** the numeric `Row_0..255` cleanup loop and the
  `<prefix>Rule` object are gone; every dynamic object is `<prefix>Row_<semantic-key>` and each
  pass sweeps unseen keys. The old post-draw pass that fitted the frame to every row label's extent
  is gone too; only the header label keeps the cached extent fit.

---

## 8. Acceptance gates

A panel is done when all gates pass:

1. **Compile:** headless MetaEditor `Result: 0 errors, 0 warnings` for the EA's `.mq5`. (Compile one
   file per invocation; read the UTF-16LE log.)
2. **Lint:** `python tools/panel_lint.py <ChartVisuals.mqh>` prints `PASS` with no FAIL findings.
3. **Geometry on screen** (pixel scan of a real screenshot, 32 bpp `LockBits`):
   - ink stays inside the card; padding left/right/top/bottom ≥ 6 px;
   - card width fits content + padding; no dead right gutter;
   - right padding is uniform so numbers form columns;
   - captured evidence must cover dark and light, expanded and collapsed, narrow (< 500 px) and
     normal chart widths, the risk bar present/absent (including Fixed lots and Risk scaling
     modes), 125% and 150% Windows scaling, Strategy Tester visual mode, each status string, a
     negative P/L and a strategy column drop.
4. **Content:** status badge text/colour mapping exact; account grid and risk grid captions/values
   match §5; no row starts lowercase; every label's tooltip explains the field and includes
   `Current: <value>`; table rows show `-` not zeros for untraded metrics; total row Magic cell is
   blank, not `Label`.
5. **Stability:** toggle collapse → expand → collapse twice; each click flips once, clears
   `OBJPROP_STATE`, refits with no leftover rows or duplicate objects; foreign object creation
   restacks only own prefix; no namespace-wide deletion.
6. **Theme:** switching DARK → LIGHT repaints shell, header, badge, risk bar, table cells and toggle
   with no literal colour left behind, no re-measure and identical geometry. Both themes keep the
   §3 type and §4 dimensions.
7. **Resize and plot fit:** shrink → expand → shrink in one session restores the complete content,
   frame width and height on every cycle inside the same resize event; no row ink or toggle lies
   under the price or time scale; the table drops whole columns in §5 priority order.
8. **Timezone display:** each `InpPanelTimezone` option renders the expected caption/value/tag,
   default New York is unchanged, and the unresolved clock state is amber and readable. Sessions and
   signals are unaffected by the display input.

Recorded v1 reference measurements (1440×852 screen, three charts, 2026-12-08; v2 screenshot audit
pending):

| EA | card | size | padL | padR | padT | padB |
|---|---|---|---|---|---|---|
| Gold X9 (XAUUSD H1) | `24,121–262,552` | 238×432 | 7 | 9 | 10 | 12 |
| OvernightBiasRangeBreakout (NAS100 M15) | `499,126–758,355` | 259×230 | 7 | 11 | 10 | 9 |
| TokyoCoil (USDJPY M5) | `979,126–1157,357` | 178×232 | 7 | 11 | 10 | 7 |

### Known limits

- Captions and values are bottom-aligned (`ANCHOR_LEFT_LOWER` / `ANCHOR_RIGHT_LOWER`) at the same
  y, which approximates a shared baseline. Check mixed-size text alignment on the target machines.
- Colours were tuned by eye against screenshots on one machine. Adjust only in `PanelThemeApply()` /
  `PkThemeApply()`.

---

## 9. Compliance

All 15 panels are on v2 as of 2026-12-20: palette tokens, typography contract (title
`Segoe UI Semibold` 9 pt, body `Consolas` 8 pt), status badge + display clock band, own KV rows,
width tiers and height auto-collapse, semantic `Row_<key>` names with per-pass sweep, plot-aware
resize refit, explanatory tooltips with `Current:` and the canonical toggle click handler.
Every EA exposes `input ENUM_PANEL_THEME InpPanelTheme` (DARK default, LIGHT dim-light) and
`input ENUM_PANEL_TZ InpPanelTimezone` (default `PANEL_TZ_NY`) under `Panel`; both are display-only.
Each EA keeps its own object namespace, helper names and rows; no shared include.

| EA | Folder | apply fn | notes |
|---|---|---|---|
| Gold X9 | `1. X9` | `PanelThemeApply` | reference implementation: badge + account grid + risk block + table |
| RBE | `2. RBE` | `PanelThemeApply` | KV rows; toggle handler in `StrategyEngine.mqh` |
| TokyoCoil | `3. TokyoCoil` | `PanelThemeApply` | KV rows; handler in `StrategyEngine.mqh` (`TcPanelRefresh`) |
| VaultBreak | `4. Index Book\1` | `PanelThemeApply` | KV rows; `gtVisualChart` |
| OvernightBiasRangeBreakout | `4. Index Book\2` | `PanelThemeApply` | KV rows; `gtVisualChart` |
| OpenDrive | `4. Index Book\3` | `PanelThemeApply` | KV rows; `gPanelCollapsed`/`gPanelRestack` live in `StrategyEngine.mqh`, handler there via `ODRepaint()` |
| NQPrecisionBot | `4. Index Book\4` | `PanelThemeApply` | KV rows; `nqvVisualChart` |
| OpeningShockContinuation | `4. Index Book\5` | `PanelThemeApply` | KV rows; `osVisualChart` |
| SigmaBreakout | `4. Index Book\6` | `PanelThemeApply` | KV rows; `gtVisualChart` |
| FlashTriggerORB | `4. Index Book\7` | `PanelThemeApply` | KV rows; `gtVisualChart` |
| NoiseBandMomentum | `4. Index Book\8` | `NBMVThemeApply` | KV rows; EA state machine drives the badge; annotation palette untouched |
| FVG Duo | `4. Index Book\9` | `FvgThemeApply` | KV rows; keeps chart layering + `g_fvgVisualRepair` delete-event recovery |
| VWAPPullback | `4. Index Book\10` | `PanelThemeApply` | KV rows; `gtVisualChart`; `ADXPane.mq5` indicator out of scope |
| TuesdayTurnaround | `4. Index Book\11` | `PanelThemeApply` | KV rows |
| GotobiFix | `5. GotobiFix` | `PanelThemeApply` | KV rows; `GF_PANEL.<symbol>.<magic>.` namespace, handler in `GotobiFix.mq5` |

Every row above compiled headless to `Result: 0 errors, 0 warnings` and passed
`tools/panel_lint.py` (PK-01..PK-17) on 2026-12-20: 15/15 files PASS, 0 FAIL, 0 WARN (the stale
`1. X9\docs\ChartVisuals.mqh` doc copy was removed). All EAs with an own clock row apply the
redundant-clock filter of §5.2. Visual screenshot audit is still pending:
MT5 MCP `127.0.0.1:22345` returns 401, the `MetaTrader5` Python IPC fails `-10003`, and
`agent-desktop screenshot --app terminal64` times out on this host.

`ADXPane.mq5` files are indicators, not EAs, and are out of scope.

---|---|---|---|
| Gold X9 | `1. X9` | **v2**: status badge + account grid + risk block + 6-column table | reference implementation; `InpPanelTimezone`; compile clean 2026-12-19; visual audit pending |
| RBE | `2. RBE` | v1 prose rows | narrative state lines |
| TokyoCoil | `3. TokyoCoil` | v1 prose rows | box/session lines |
| VaultBreak | `4. Index Book\1` | v1 prose rows | |
| OvernightBiasRangeBreakout | `4. Index Book\2` | v1 prose rows | |
| OpenDrive | `4. Index Book\3` | v1 prose rows | |
| NQPrecisionBot | `4. Index Book\4` | v1 prose rows | |
| OpeningShockContinuation | `4. Index Book\5` | v1 prose rows | |
| SigmaBreakout | `4. Index Book\6` | v1 prose rows | |
| FlashTriggerORB | `4. Index Book\7` | v1 prose rows | |
| NoiseBandMomentum | `4. Index Book\8` | v1 prose rows | `NBMVThemeApply` |
| FVG Duo | `4. Index Book\9` | v1 prose rows | `VisualRecovery.mqh` session range |
| VWAPPullback | `4. Index Book\10` | v1 prose rows | `ADXPane.mq5` indicator out of scope |
| TuesdayTurnaround | `4. Index Book\11` | v1 prose rows | |
| GotobiFix | `5. GotobiFix` | v1 caption/value pairs | clock rows collapsed to one row per zone |

`ADXPane.mq5` files are indicators, not EAs, and are out of scope. Legacy v1 rows remain legal
until migrated; new panels and future migrations use v2. Prose rows are allowed only when every row
is genuinely narrative ("Session forming | waiting for completed source data") and capitalized;
numeric comparison data belongs in a table, never prose.

---

## 10. Failure modes that produced this standard

| Symptom | Cause | Fix |
|---|---|---|
| `Label 23` in the Total row | blank Magic cell created as an empty `OBJ_LABEL` | skip empty cell before naming/creating (`if(text=="") return`) |
| Ragged two-column account block / huge middle gutter | free-form prose rows and fixed middle gutter | v2 four fixed sections with per-cell left/right anchors |
| Row text looks cramped / wrong weight | body font not monospaced for numeric columns | body `Consolas` 8 pt; title only `Segoe UI Semibold` 9 pt |
| Panel too wide after adding a column | width latched or fixed minimum without clamping | recompute max of blocks each pass, clamp plot room; keep 380 px design min |
| Panel jitters or clips on font/DPI change | spacing scales both axes, or positive `TextSetFont` | horizontal `PanelS(px)` only; fixed `PanelDpi(20)` vertical rhythm; `-fontSize*10` |
| Old rows survive shorter render | rows deleted only on collapse or by numeric slot | semantic `Row_<key>` + per-pass sweep of unseen prefix rows |
| Stale bar/rules remain after mode change | missing sweep of non-row decoration keys | sweep `Row_` keys; delete retired `Rule` explicitly |
| Leftover `Rule` or numeric rows from v1 | old naming kept alongside new names | remove old naming; sweep only new semantic Row_ keys plus retired Rule |
| Theme switch leaves a black/coloured object | literal colour at draw site or theme applied after chrome | tokens only; `PanelThemeApply()` first statement |
| Card resizes on theme change | light palette carries different paddings/fonts | geometry theme-invariant; only tokens change |
| Collapsed title crowds toggle | width from cached wrong extent or hard-coded header | `titleWidth = measured + gap + 22 + inset`, header extent cache fit |
| Shrink → expand leaves stale width/clipping | resize missing from cache key | `CHARTEVENT_CHART_CHANGE` refits immediately; plot dimensions in cache key |
| Panel slips under price/time scale | fit to raw chart pixels | `PanelPlotW()/PanelPlotH()` reserve and 6 px margin |
| Toggle toggles twice on first tap (tester/live race) | live poll consumes press before click event | tester-only poll gated `MQL_TESTER`; click clears `OBJPROP_STATE` and flips once |
| Tooltip only echoes displayed value | raw text assigned to `OBJPROP_TOOLTIP` | explanatory helper `field: meaning\nCurrent: value`; cell helper for tables |
| Badge colour wrong or status text truncated | badge set not derived from status colour / no badge | `PkBadgeIndex`, badge bg/tx/border sets and exact `PkBadgeText` mapping |
| Clock ambiguous or wrong zone | panel clock shows bare time or uses broker server offset | caption names zone, `InpPanelTimezone` display-only, tag in tooltip, NY keeps EA clock |
| Narrow chart table becomes unreadable | restacking records or overflowing | drop columns in Magic/Win/Trades/Lots/#/Net order, minimum three |
| Bit/Lots column lost | non-v2 five-column table | v2 six-column table includes `Lots`, spread evenly with minimum 10 px gap |
| Header/table border lines uneven | section rules wrong inset or missing | rules inset 1 px, table header rule after `rowH`, total rule after `2 px` |
