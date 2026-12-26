# Research engine, parity and journal

Reusable Python core, parity harness, evidence and the data-build journal. Nothing here is needed
to run an EA: an EA is MQL5 only and rebuilds from its own strategy root. This is where a strategy
is researched, validated and compared, and where the data and parity evidence is kept.

```
research/
  engine/        the reusable core (import this, do not copy it)
    clock.py     CLK-CORE 1.2 twin: rules NONE/US/EU, segments, folds/gaps, evidence inference
    money.py     account currency + cent accounts: cash-per-unit derivation, risk_volume, tick snap
    costs.py     commission/slippage/spread in an explicit unit; verified futures fee table
    bars.py      canonical bars, MT5 server-wall import through the clock, session slicing
    ledger.py    the one trade record every platform writes and every comparator reads
    parity.py    compare two trade lists, separate rule parity from cost parity
    mt5.py       headless compile + tester launch + log/report parsing (exit code is not evidence)
    nt8.py       NinjaTrader trade-list import into the same ledger
  tests/
    test_engine.py                  13 tests; run: python research/tests/test_engine.py
  parity-kit/    fixed fixture kit: replay.py, compare.py, ReplayParity.mq5, Parity (C#)
  parity/        per-run parity evidence (live ledger, tester ledger, report, repro zip)
  journal/       runs.jsonl.gz: append-only data build / audit journal
  data_index.json, LIVE_REVIEW_QUEUE.json
  test_parity.py parity-kit self-check (unittest; run: python research/test_parity.py)
```

Data build scripts live under `data/DATA-04/scripts/`; the per-EA research suites stay beside the
strategies under `strategies/`.

## Contracts worth knowing before you write a strategy

* **Clock.** `server = UTC + baseMin*60 + dst(rule, utc)`. Never `TimeGMT()-TimeCurrent()`. Convert at
  the boundary, decide in UTC, convert back only for chart objects and expirations. `clock.infer_clock`
  proves the rule and every mid-sample change from weekly stamps; only the absolute base is assumed.
* **Money.** Money reported by the platform is already account cash, so `equity × pct` is correct on
  every currency and on cent accounts. A factor exists only for inputs declared in a fixed unit, and
  it is derived (`tickValue / (tickSize × contractSize)`), never tabulated. Underivable → refuse.
* **Volume.** Floor to the broker step; a budget below the minimum lot is skipped and logged, never
  silently rounded up (`risk_volume` returns the reason).
* **Ledger.** Every platform writes the same 21 columns (`ledger.COLUMNS`). A missing fact stays
  empty; a fill price is never replaced by a model price.
* **Parity.** `parity.compare` reports differences by kind, and `same_rule_outcome` separates "the
  rules disagree" from "only pricing disagrees". Compare rules first, then re-price both sides with
  one cost model.
