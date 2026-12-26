# Panel standard v2 (introduced in Gold X9, `ChartVisuals.mqh`)

Status: written but NOT yet compiled or run in MT5 by the author of this spec. The agent that ports it must compile and compare against a live screenshot.

Scope: display only. Nothing here touches signals, orders or risk values. Source of truth for exact code: `ChartVisuals.mqh` from Gold X9 (`RenderInfoPanel`, `PanelThemeApply`, and the helper block above `RenderInfoPanel`).

## 1. What changed versus the old standard

1. Layout: the ragged two-column account block is replaced by four fixed sections: status row, account grid, risk block, strategy table. Captions sit on the left edge of each cell, values on the right edge (labels use `ANCHOR_RIGHT_LOWER`, no text-width guessing for right alignment).
2. Font: all body text is `Consolas` (was `Segoe UI Semibold`). The title in the header band is unchanged (`Segoe UI Semibold`, 9 pt).
3. Text size: fixed constant `X9_PANEL_FONT_PT = 8` (not an input; nothing is added to the EA's parameter list). Captions and values use the same size, forced to at most 8 when the chart plot is narrower than 500 px. Old standard was 9 pt body.
4. Vertical rhythm: row pitch is fixed at `PanelDpi(20)` regardless of font size. Only horizontal spacing scales with the font (`PanelS(px)` = `PanelDpi(px * font / 9)`, with font = `X9_PANEL_FONT_PT`).
5. Palette: dark theme re-tinted (slightly blue-grey) and light theme redesigned, both now defined in one place, `PanelThemeApply()`. Section rules, risk-bar track, table-cell colour and the status-badge colours moved into theme globals so no colour is hard-coded in the render code.
6. Status line is now a coloured badge (see section 5).
7. Number format: thousands separators, no currency prefix in cells (currency is in tooltips), "+" on positive P/L (`X9Money`).
8. Captions shortened and sentence-cased (see section 6).
9. Risk meter gets a bar when sizing is tiered.
10. Toggle button is flat: its border colour is the header band colour (`CLR_PANEL_BG`), so only the +/- glyph shows, not a box. Changed in `CreatePanelButton`.
11. The session clock value no longer carries its own "NY" suffix: a trailing " NY" is stripped from `GetNYTimeString()` (inside `X9PanelClock`) before display, because the caption already names the zone. If a per-EA clock string differs, adjust that strip.
12. Panel clock timezone (display only): new input `InpPanelTimezone` (`ENUM_PANEL_TZ`), group "Panel", default New York. Options: New York (EST/EDT) default, Lagos (WAT, UTC+1), Local / PC time, London (GMT/BST), Frankfurt (CET/CEST), Dubai (GST, UTC+4), Kolkata (IST, UTC+5:30), Shanghai (CST, UTC+8), Tokyo (JST, UTC+9), Sydney (AEST/AEDT). The caption on the status row shows the city name ("Lagos", "Local", ...), the value shows `HH:MM`, and the tooltip shows the zone tag (for example "WAT, UTC+1"). New York keeps using the EA's own `GetNYTimeString()` so the default is unchanged. Sessions, news logic and signals still use New York time; nothing else reads `InpPanelTimezone`.
13. Responsive width: the panel picks the first of four tiers whose widest block fits `chart plot width - 30` (the plot width is `PanelPlotW()`, which already excludes the price scale). Tier 0: normal (8 pt, 12 px side padding, 20 px column gap). Tier 1: tighter spacing (8 / 10 / 6 px). Tier 2: tier 1 with 7 pt text. Tier 3: tier 2 with single-column cells: Balance, Equity, Open P/L, Realized P/L stacked, the drawdown and settings pairs stacked, and the session clock on its own row under the status badge. Table columns still drop first-to-last in the order Magic, Win, Trades, Lots, #, Net (minimum three). Wide charts always get tier 0 with the 380 px design width. Previously the frame was clamped to the chart but the content kept its full-size two-column layout, so text overlapped on narrow charts.
14. Automatic collapse: when even the smallest layout does not fit, the panel collapses to the title bar by itself. It tests both width (the widest block of the chosen tier against `chart plot width - 30`) and height (`y + panelHeight + 10` against the plot height). The user's own collapse choice (`g_panelCollapsed`) is never changed by this; a separate flag `g_panelAutoCollapsed` is set and cleared by the renderer. It is re-tested on every timer and chart-change pass and expands again the moment it fits. An earlier version required 24 px of extra room to re-expand; on a chart only slightly taller than the panel that margin could never be met, so the panel stayed collapsed until the EA was reloaded. It was removed. While auto-collapsed the button shows "+", its tooltip says the chart is too small, and clicking it does nothing. If the user had collapsed the panel by hand, a click expands the user's choice and the renderer then decides whether it fits. The collapsed drawing is now one function, `X9DrawCollapsedPanel`.
15. Drawing: object names are semantic (`<prefix>Row_<key>`), and after each pass every `<prefix>Row_` object that was not drawn in that pass is deleted. The old numeric `Row_0..255` cleanup loop and the `<prefix>Rule` object are gone. The old post-draw "fit the frame to label extents" pass (`PanelAccLabel` on every row) is gone. Only the header label is still fitted, from the previous pass's cached extent.

## 2. Palette (all in `PanelThemeApply`)

| Token | Dark RGB | Light RGB |
|---|---|---|
| `CLR_PANEL_CARD` | 13,17,24 | 174,182,196 |
| `CLR_PANEL_BG` (header band) | 21,27,38 | 158,167,184 |
| `CLR_PANEL_BORDER` | 40,50,68 | 110,121,142 |
| `CLR_SHADOW2` / `CLR_SHADOW1` | 6,6,6 / 12,12,12 | 20,24,32 / 34,40,52 |
| `CLR_TEXT_TITLE` (amber, table headings) | 240,180,41 | 96,56,0 |
| `CLR_TEXT_BODY` (key values, title) | 228,234,244 | 14,20,32 |
| `CLR_TEXT_MUTED` (captions, dashes) | 122,135,156 | 46,56,76 |
| `CLR_TEXT_POS` (green) | 61,220,132 | 6,80,40 |
| `CLR_TEXT_NEG` (red) | 255,92,92 | 136,20,20 |
| `CLR_RULE` (new) | 30,38,52 | 150,159,176 |
| `CLR_TRACK` (new, risk bar track) | 30,38,52 | 142,151,168 |
| `CLR_TEXT_CELL` (new, table cells) | 196,206,222 | 28,38,56 |

Badge sets (arrays `CLR_BADGE_BG/TX/BD[3]`, index 0 red, 1 amber, 2 green):

| Set | Dark bg / text / border | Light bg / text / border |
|---|---|---|
| 0 red | 58,21,23 / 255,122,122 / 107,34,38 | 222,178,178 / 120,18,18 / 176,108,108 |
| 1 amber | 52,40,12 / 240,180,41 / 100,78,20 | 222,204,152 / 98,60,0 / 170,140,70 |
| 2 green | 16,48,34 / 61,220,132 / 30,90,60 | 178,210,190 / 6,78,40 / 104,150,124 |

The light theme is called "Dim light" in the dropdown. It is a mid-grey theme: the card's relative luminance is 0.46, about half of the previous near-white (0.97), so it no longer glares on a dark chart. The shadow rectangles are dark in both themes (light shadows read as a bright halo on a dark chart). Every text colour meets at least 4.5:1 contrast on the card, and the badge texts about 6:1.

Badge set is chosen from the status colour: `CLR_TEXT_POS` -> green, `CLR_TEXT_TITLE` -> amber, anything else -> red.

## 3. Geometry (px at 96 DPI, all wrapped in `PanelDpi`)

- Header band 32 + 1 hairline, 22x22 toggle button, title 9 pt: unchanged (`X9PanelFrame`, `X9PanelTitle`).
- Minimum width `PanelS(380)` (tier 0 only); grows to the widest block (status row, 2-column grids, risk row, table, header + toggle); clamped to the chart plot width minus the left/right margin (x = 15). Narrower charts use the tiers in item 13 of section 1.
- Horizontal (scaled by font/9): side padding 12, column gap 20, caption-to-value gap 8, badge padding 16, gap between "New York" and its value 6.
- Vertical (not scaled): status row 36, badge height 20, section padding 8, row pitch 20, text bottom line = row top + 18, risk bar 4 high (2 below the risk row, 8 above the grid; without a bar, 4 below the risk row), table: header row 20 + 1 rule + 2, nine rows, 2 + 1 rule + 2, total row, 8 bottom padding.
- Sections are separated by 1 px rules inset 1 px from the border.
- Table: six columns (`#`, Magic, Trades, Win, Net, Lots), first column left-aligned, the rest right-aligned, columns spread evenly across the inner width, last column flush right. Narrow charts drop columns in the order Magic, Win, Trades, Lots, #, Net (unchanged logic, minimum three columns).

## 4. Section content

A. Status row: badge on the left, session clock on the right ("New York" in body colour, then a middle dot and the value in muted; amber when the value contains the text `unresolved`).
B. Account grid, row-major: Balance | Open P/L, Equity | Realized P/L. P/L green when above +0.005, red below -0.005, body colour otherwise.
C. Risk block: full-width caption/value row; bar only when `Lotsizing_Method == Tiered_Lotsizing` (fill = `TieredLotEff` clamped 0..100, always green); then grid Max allowed DD | Current DD, Frequency | Lot sizing.
D. Strategy table with total row (Magic cell blank on the total row).

## 5. Status badge text (exact mapping in `X9BadgeText`)

| `GetStatusText()` / override | Badge |
|---|---|
| Algo trading off (toolbar) | ALGO OFF · toolbar |
| Algo trading off (EA settings) | ALGO OFF · EA settings |
| Trading disabled (account) | DISABLED · account |
| Market closed | MARKET CLOSED |
| Trading active | ACTIVE |
| TOTAL DD BREACH, DAILY DD BREACH, NEWS UNAVAILABLE, PRE-NEWS FLATTEN, NEWS BLACKOUT | unchanged, upper case |

The middle dot is `ShortToString(183)`. Keep it that way so the file encoding cannot break it.

## 6. Text and colour rules

- Captions (sentence case): Balance, Open P/L, Equity, Realized P/L, Risk meter / Risk scaling / Fixed lots, Max allowed DD, Current DD, Frequency, Lot sizing.
- Values: frequency "Extremely low / Low / Moderate / High / Very high / Manual"; lot sizing "Fixed lots / Tiered / Risk scaling"; both drawdown limits shown as "daily% / total%" in the cell (full text stays in the tooltip).
- Max allowed DD: muted when disabled, amber when a limit is set. Current DD: body colour when no limit is set, otherwise green, or red above 66 percent of the limit (previous logic).
- Table cells: `CLR_TEXT_CELL`, dashes muted, Net green/red, total row `CLR_TEXT_CELL` except Net.
- Tooltips: every cell keeps the existing `X9Tip` / `X9CellTip` text. Rectangles get `"\n"` as tooltip so they show no tooltip.

## 7. Symbols added or changed (port these)

Inputs: `InpPanelTimezone` (enum `ENUM_PANEL_TZ`).
Constants: `X9_PANEL_FONT_PT`.
Globals: `g_panelAutoCollapsed`, `CLR_RULE`, `CLR_TRACK`, `CLR_TEXT_CELL`, `CLR_BADGE_BG[3]`, `CLR_BADGE_TX[3]`, `CLR_BADGE_BD[3]`, `g_x9Seen[]`, `g_x9SeenN`, `g_x9Scale`.
Functions: `X9DrawCollapsedPanel`, `X9SundayOfMonth`, `X9EuDstActive`, `X9SydneyDstActive`, `X9PanelTzName`, `X9PanelZoneNow`, `X9PanelClock`, `X9Mono`, `X9RowName`, `PanelS`, `PanelTextWidthF`, `PanelTextH`, `PanelLabelAt`, `PanelRectAt`, `PanelKV`, `X9Money`, `X9BadgeText`, `X9FreqShort`, `X9LotShort`, `X9RiskCap`, `X9RiskTipField`.
Rewritten: `PanelThemeApply`, `RenderInfoPanel` (everything after the status colour logic).
Unchanged and still used: `X9PanelFrame`, `X9PanelTitle`, `CreatePanelRect`, `CreatePanelButton`, `PanelAccLabel` (header only), `X9Tip`, `X9CellTip`, `X9ColumnMeaning`, `X9FieldMeaning`, collapse/restack/delete logic.

## 8. Per-EA adaptation points

- Object prefix: `X9PFX()` becomes each EA's own prefix. Keep the `Row_` infix because restack/delete code uses it.
- Data sources: status string (`GetStatusText`), `GetNYTimeString`, `TradeFrequencyLabel`, `Lotsizing_Method` enums, `RiskRowValue`, `TieredLotEff`, `MaxDailyDDPercent` / `MaxTotalDDPercent`, `StratEnabled`, `StrategyLots`, magic range. EAs with other names or fewer than nine strategies need those mapped, and the table row count (9) and `stratTrades[9]` arrays adjusted.
- EAs without a tiered sizing mode: drop the bar (the non-tiered path already exists) and map `X9RiskCap` / `RiskRowValue`.
- Timezone: non-New-York zones use `TimeGMT()` plus an offset. Daylight saving is hard-coded: EU rule (last Sunday of March 01:00 UTC to last Sunday of October 01:00 UTC) for London and Frankfurt, Sydney rule (first Sunday of October to first Sunday of April). Dubai, Kolkata, Shanghai, Tokyo and Lagos have no daylight saving. The rule logic was checked against the IANA database for 2026 and 2027 (hourly) using a Python mirror; the MQL5 itself is not compiled. If a government changes its rules, edit `X9PanelZoneNow`. `TimeGMT()` and `TimeLocal()` follow the simulated clock in the Strategy Tester. "Local" is the PC clock when live.
- The `unresolved` colour test assumes `GetNYTimeString()` returns text containing "unresolved" when the clock fails. Confirm per EA.
- Enum names in `X9FreqShort` / `X9LotShort` are Gold X9's. Rename for each EA.

## 9. Known limits and checks

- Not compiled by the author. First compile in MetaEditor 5 and check for warnings.
- Verify on a live chart: dark and light themes, collapsed and expanded, tester visual mode, a 125 percent or 150 percent Windows scale, chart width under 500 px, Fixed lots and Risk scaling modes (no bar), each status string, a negative P/L, a strategy column drop.
- Height now triggers the automatic collapse (item 14): a chart window shorter than the panel (about 450 px in tier 0, about 550 px in tier 3) collapses it instead of cutting off the bottom.
- Captions and values are bottom-aligned (anchor lower) at the same y, which approximates a shared baseline. Check that mixed-size text still looks aligned on the target machines.
- Colours were tuned by eye against screenshots on one machine. Adjust only in `PanelThemeApply`.
