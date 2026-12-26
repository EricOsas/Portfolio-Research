# Panel Template EA (v2)

`PanelTemplate.mq5` + `PanelKit.mqh` are the working reference for `PANEL_STANDARD.md` (v2). The EA
draws a complete adaptive panel on the current chart: themed shell, flat toggle, status badge,
display-timezone clock, account grid, risk block with optional tiered risk bar, six-column strategy
table with total row, explanatory tooltips, semantic `Row_<key>` keys, per-pass stale sweep and
plot-aware resize refit. No trades are ever placed.

## Files

| File | Role |
|---|---|
| `PanelTemplate.mq5` | Minimal EA shell: theme/timezone inputs, timer refresh, chart-event handling, one `RenderPanel()` pass, demo data only |
| `PanelKit.mqh` | v2 primitives: palette/theme, DPI and `PanelS` scaling, plot reserve, clock/timezone helpers, explanatory tooltip helpers, semantic rows, badge, KV cells, table layout/drop, money formatting |
| `PANEL_STANDARD.md` | Normative rules this template implements |
| `tests/mql5/PanelKitProbe.mq5` | Compile-only probe that exercises every v2 primitive |

## What it demonstrates

1. **Theme and timezone inputs** — `input group "Panel"` holds
   `ENUM_PANEL_THEME InpPanelTheme = PANEL_THEME_DARK` and
   `ENUM_PANEL_TZ InpPanelTimezone = PANEL_TZ_NY` with display-only comments. The first statement of
   `RenderPanel()` is `PkThemeApply(InpPanelTheme)`, so a theme switch repaints shell, header, badge,
   risk bar, table cells and toggle with identical geometry.
2. **Typography** — title `Segoe UI Semibold` 9 pt; body, captions, values, headings and cells
   `Consolas` at fixed constant `PK_FONT_BODY = 8` (`PkSetBodyFont`; never an input). Measurement
   uses `TextSetFont(font, -fontSize * 10)` and a +2 px glyph allowance; no percentage margin.
3. **Plot reserve and resize** — `PkPlotW()`/`PkPlotH()` subtract the right price scale and bottom
   time scale. `PkResized()` is checked before the timer's same-second early return, and
   `CHARTEVENT_CHART_CHANGE` re-renders in the same event.
4. **Fixed layout** — four sections: A status badge + clock, B account grid (Balance | Open P/L,
   Equity | Realized P/L), C risk row + tiered bar + drawdown/settings grid, D six-column strategy
   table (`#`, `Magic`, `Trades`, `Win`, `Net`, `Lots`) with a total row whose blank Magic cell is
   skipped. Captions use `ANCHOR_LEFT_LOWER`; values use `ANCHOR_RIGHT_LOWER` at the same baseline.
5. **Semantic keys and sweep** — every dynamic object is `TPLT_PANEL_Row_<key>`; `PkFinish()` calls
   `PkSweepRows()` to delete any `Row_` object this pass did not draw (dropped columns, removed risk
   bar, shorter render) and then `ChartRedraw(0)`. Collapsed mode deletes all body rows.
6. **Number and colour rules** — `PkMoney` adds thousands separators, two decimals, no currency
   prefix in cells, `+` only where requested; account P/L green/red thresholds ±0.005; untraded
   table rows use `-` and muted metrics; Net is coloured only for a real result.
7. **Status badge and clock** — `PkBadgeIndex` selects red/amber/green palette sets from the status
   colour; `PkBadgeText` applies the exact mapping (`ACTIVE`, `MARKET CLOSED`, `ALGO OFF · toolbar`,
   …). `PkPanelClock` renders `InpPanelTimezone` (New York default, Lagos, Local, London, Frankfurt,
   Dubai, Kolkata, Shanghai, Tokyo, Sydney), strips a trailing `" NY"` for New York, and carries the
   zone tag in the explanatory tooltip.
8. **Explanatory tooltips** — every caption/value cell uses `PkTip(field, value)` →
   `<field>: <meaning>\nCurrent: <value>`; table headings and cells use `PkColMeaning` /
   `PkCellTip(field, strategy, value)`; title and toggle state their purpose and action; decoration
   rects use `"\n"` to suppress hover tooltips. Empty label text is skipped before object creation
   so an empty `OBJ_LABEL` can never paint `Label`.
9. **Canonical toggle** — one `CHARTEVENT_OBJECT_CLICK` handler matches only
   `PkName("PanelToggle")`, clears `OBJPROP_STATE` immediately, flips `pkCollapsed` once, re-renders
   and calls `ChartRedraw(0)`. No live timer polling for collapse.
10. **Restack and cleanup** — foreign object creation triggers a delete-and-rebuild of only the
    panel's own prefix; `OnDeinit` calls `PkWipe()`. Never sweeps empty prefix or other EA objects.

## Using it as a starting point

1. Copy `PanelKit.mqh` beside the EA (or embed its primitives) and replace `TplPrefix()` with a
   unique prefix.
2. Keep both `Panel` inputs (`InpPanelTheme`, `InpPanelTimezone`); do not add a font-size input.
3. Replace the demo data and `rowCount` with the EA's real state:
   - status string/colour, account values, max drawdown limits and risk mode/value;
   - strategy rows array, trade counts, wins, net and lots; adjust `rowCount` and table height;
   - `tiered` controls whether the risk bar exists.
4. Keep frame-first section drawing; use `PkRectAt`/`PkLabelAt`/`PkKV` with semantic keys and
   explanatory tooltips. Never call `ObjectCreate` unconditionally or delete a foreign prefix.
5. Keep `PkResized()` before any same-second refresh return and `PkFinish()` at the end of the pass.
6. Verify resizing narrow → wide → narrow, collapse/expand, theme switch, each timezone option and
   narrow chart column drops; the frame must return to the same width/height and nothing clips.

Compile check: open `PanelTemplate.mq5` with `PanelKit.mqh` beside it in MetaEditor; it must report
`Result: 0 errors, 0 warnings`. `PanelKitProbe.mq5` must compile clean the same way.
