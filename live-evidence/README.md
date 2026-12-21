# live-evidence — raw terminal trade exports (portfolio proof)

The files under this folder are copied straight out of the live MetaTrader terminals:
`deals_YYYY.MM.dat` and `history_YYYY.MM.dat` from the terminal bases, `book_audit.csv`,
the parsed round-trips, the capture manifest and any terminal statement export.

This is the **primary record** of what the live accounts actually traded. The weekly
live-vs-tester parity reports (`reports/prop-firms/<firm>/live/`) are forward-test
verification only — they show the bots still behave as modelled; they are not the proof
of portfolio performance and never replace these files.

Layout: `live-evidence/<firm>/<weekN>-YYYYMMDD/{main,other}/...`, matching the capture
manifest in that folder. Procedure: [`WEEKLY-LIVE-PARITY-SOP.md`](../WEEKLY-LIVE-PARITY-SOP.md).
