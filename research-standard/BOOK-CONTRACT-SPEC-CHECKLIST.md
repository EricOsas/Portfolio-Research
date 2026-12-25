# Contract spec checklist — book analysis and deployment

**Mandatory from 2026-12-22.** Applies to every planned asset, for every firm, product/stage, trade server and target account. Use the exact execution symbol or futures contract, not its underlying, alias or backtest proxy. One verified row per target and instrument; record excluded instruments and why.

## Before Stage 5b sizing

1. Capture dated specs from the intended broker/server or official exchange and firm sources. Record source, capture time (UTC), account currency, exact execution symbol and backtest/ledger symbol. For futures, include exchange, contract variant and expiry/roll mapping. Keep private account identifiers and raw evidence in approved private storage.
2. Record contract size/multiplier, tick size, loss-side tick value, cash per full price point per lot/contract in account currency, minimum/step/maximum size and margin. Record currency conversion and fees separately. Check cash economics with an independent platform calculation for a known adverse move in both directions (MT5: `OrderCalcProfit`; futures: exchange tick value × ticks, checked against the platform instrument). Resolve discrepancies; do not assume `1×` or transfer another firm's spec.
3. Reprice the ledger to target cash units; recompute sleeve and combined book risk at executable sizes, including the minimum size. Check binding daily, drawdown and floating-loss limits (e.g. Shield where applicable). If minimum size exceeds the approved risk budget, exclude the sleeve; never round it up to force it into the book. Log evidence and outcome in the Stage 5b manifest and firm book record.

## Before deployment or rearm

With trading disabled for the planned deployment, compare the verified sizing spec against fresh evidence from the exact target account/platform. Check the actual chart instrument and loaded sizing inputs, not only the preset filename. Repeat on redeploy and after changes to account, firm/product, server, exact symbol/expiry, preset or broker specs. Record evidence, sizing revision, reviewer and `VERIFIED`, `MISMATCH` or `UNVERIFIED` in the deployment log. **Missing, stale or mismatched evidence blocks deploy/rearm.** Correct and re-size before proceeding. Do not alter an already-live terminal without owner approval.

A generated preset, broker-name match, historical report or passing historical loss screen is not proof of target-account verification. This checklist is a research and deployment requirement, not a runtime guard or proof that losses cannot exceed limits.

| Firm/product/stage | Server and private account ref | Ledger → execution instrument | Currency and cash economics | Volume grid and margin | UTC evidence ref | Sizing revision, reviewer, verdict |
|---|---|---|---|---|---|---|
| | | | | | | |
