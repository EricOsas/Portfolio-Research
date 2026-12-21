# Prop-firm portfolio simulations

Separate account-rule simulations using normalized strategy R-multiples and block-bootstrap Monte Carlo.

| Account | Status | Risk dial |
|---|---|---|
| [The5ers $20,000 Bootcamp](The5ers-20K-Bootcamp/README.md) | **live**, Phase 1 | 0.15%/sleeve, evaluation and funded |
| [Moneta Funded $10,000 2-Step Standard](Moneta-2Step-10K/README.md) | **live**, Phase I deployed 2026-12-20 (account 811057, Gold_X9 + OBR; funded sleeves unarmed) | per-run ladder, see stage sizing |
| Funded Trader Markets $5,000 2-Step Plus | **live**, Phase 1 armed 2026-12-21 02:39 (account 386370, hedging, 7 sleeves; index symbol `US100`). Reports: `FundedTraderMarkets-5K-2Step/` | per-run ladder, see stage sizing |
| [Tradeify $50,000 Growth futures](Tradeify-50K-Growth-Futures/README.md) | **simulation only** — no account held | whole micros, see stage sizing |

Everything here is rebuilt from the trade exports by `analysis/build_live_and_prop_reports.py`,
`analysis/analyze_the5ers_sizing.py`, `analysis/analyze_moneta_sizing.py` and
`analysis/analyze_tradeify_sizing.py` on every push that touches `analysis/**` or `trades/**`, so the
numbers, the frontier and the set-file model cannot drift apart. The generated CSVs are tracked on
purpose: they are the evidence the reports quote.

Results are conditional on historical export distributions and the assumptions in each account folder. They are not guarantees of passing, funding, payout or survival.
