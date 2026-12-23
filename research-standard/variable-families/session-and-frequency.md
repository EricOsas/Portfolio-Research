# Session, Time and Frequency Variables

Time is a feature, not a decoration. A session filter that only exists because you looked at the results is curve-fitting with a clock. Define the window from market structure, then test it.

| Variable ID | Definition | Research notes |
|---|---|---|
| SESSION.WINDOW | Allowed entry or management window | Store IANA timezone, DST, holidays and exact boundary semantics. |
| SESSION.DAY_FILTER | Weekday/session exclusions | State market calendar and whether close/entry date governs. |
| SESSION.OPENING_RANGE | Opening range length and definition | Define session open, bar inclusion and range freeze. |
| FREQ.MAX_TRADES | Maximum trades per period | Define reset boundary and whether rejected signals count. |
| FREQ.COOLDOWN | Minimum wait after trade/exit | Define trigger event and bars/time. |
| FREQ.REENTRY | Re-entry eligibility | Define same-direction/opposite-direction and reset rules. |
| FREQ.LOSS_PAUSE | Pause after losses | Define loss unit, count, reset and whether partial exits count. |
