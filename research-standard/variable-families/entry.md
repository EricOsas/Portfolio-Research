# Entry and Signal Variables

These are the knobs that decide when a trade is born. Each one must be defined precisely enough that two different people reading it build the same signal. If a definition still contains the word "confirmation" without a rule, it is not finished.

| Variable ID | Definition | Research notes |
|---|---|---|
| ENTRY.BREAKOUT_BUFFER | Offset beyond the exact trigger level | Express in ticks/points; define whether measured from bid, ask, last or bar OHLC. |
| ENTRY.RETEST_REQUIRED | Require price to revisit a trigger zone | Define zone width, expiry and whether touch or close qualifies. |
| ENTRY.CONFIRMATION | Confirmation rule after setup | Enumerate exact bar/price conditions; avoid ambiguous "confirmation". |
| ENTRY.SIGNAL_EXPIRY | Maximum age of a valid setup | Express in bars or time; specify reset/cancel behaviour. |

New entries follow VARIABLE-CONSTRUCTION.md.
