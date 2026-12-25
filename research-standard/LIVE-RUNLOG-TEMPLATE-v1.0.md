# LIVE-RUNLOG-TEMPLATE — Forward and live maintenance index

Live evidence only counts if you write it down. One row per review, one row per incident, no silent edits. If the account did something and it is not in this log, you cannot claim it happened.

**Aligned to:** LIVE-VALIDATION-AND-MAINTENANCE v1.0 and Validation SOP v2.4  
**Storage:** private approved workspace for completed records. This blank template may remain in the public methodology repository.  
**Rule:** append-only. One row per review or material event. Never overwrite a prior deployment, daily capture, weekly review or incident.

---

## 1. Record header

| Field | Value |
|---|---|
| Live review ID | |
| Record type | PREFLIGHT / DAILY / WEEKLY / MONTHLY / INCIDENT / CHANGE / RETIREMENT |
| Created / completed UTC | |
| Account alias (private) | |
| Firm/product/rule revision | |
| Demo or live | |
| Platform / trade server | |
| Terminal installation alias | |
| Strategy / Implementation / Version | |
| Config ID | |
| Deployment ID / revision | |
| Binary SHA-256 | |
| Effective inputs / chart-profile SHA-256 | |
| Symbol / timeframe / magic-comment mapping | |
| Review period / trading-day boundary | |
| Source records and hashes | |
| Evidence completeness | COMPLETE / PARTIAL / RECONSTRUCTED / SNAPSHOT-ONLY / LOG-ONLY / UNATTRIBUTED / UNVERIFIED |
| Research Run ID / OOS Run ID | |
| Prior review ID | |
| Reviewer | |

## 2. Evidence inventory

| Evidence ID | Source | Scope/time range | Captured at UTC | Source timezone | Hash | Complete? | Limitation |
|---|---|---|---|---|---|---|---|
| | | | | | | | |

## 3. Daily account and deployment status

| Check | Observed | Expected | Status | Evidence / note |
|---|---|---|---|---|
| Account/server identity | | | | |
| Terminal connected | | | | |
| EA/chart instances | | | | |
| Binary/config hashes | | | | |
| Effective chart inputs | | | | |
| Symbol specifications | | | | |
| Quote/spread freshness | | | | |
| News/calendar status | | | | |
| Open orders/positions | | | | |
| Pending orders | | | | |
| Daily/overall rule allowance | | | | |
| Runtime errors/restarts | | | | |
| Statement/history completeness | | | | |
| Strategy attribution | | | | |

For each deployment/rearm entry, attach one [contract spec checklist](BOOK-CONTRACT-SPEC-CHECKLIST.md) evidence row per execution instrument on the target account. Do not record deployment clearance when any row is missing, stale or mismatched.

## 4. Account reconciliation

| Measure | Source A | Source B | Difference | Reconciled? | Limitation |
|---|---:|---:|---:|---|---|
| Opening balance | | | | | |
| Closing balance | | | | | |
| Opening/closing equity | | | | | |
| Deposits/withdrawals | | | | | |
| Gross realized P&L | | | | | |
| Commission | | | | | |
| Swap/financing | | | | | |
| Other fees | | | | | |
| Net realized P&L | | | | | |
| Floating P&L | | | | | |
| Unmatched deals | | | | | |

## 5. Live-vs-reference replay

| Replay input | Value |
|---|---|
| Isolated tester/runtime path | |
| Platform/build | |
| Tester model | |
| From/to dates and inclusivity | |
| History source and coverage | |
| Binary hashes | |
| Chart-profile / effective-input hashes | |
| Deposit / leverage / currency | |
| Spread / costs / fill assumptions | |
| News/calendar behavior | |
| Restart/state behavior reproduced? | |
| Trade export status | |
| Known limitations | |

## 6. Per-trade reconciliation

| Live trade/deal ID | Strategy/deployment | Tester match | Entry/time/direction | Size | Exit/reason | Gross/net P&L | Primary divergence class | Evidence |
|---|---|---|---|---|---|---|---|---|
| | | | | | | | | |

## 7. Weekly parity summary

| Measure | Live | Reference/tester | Matched / difference | SOP Stage 7 threshold | Verdict |
|---|---:|---:|---:|---:|---|
| Trade/opportunity count | | | | | |
| Entry + direction | | | | | |
| Direction only | | | | | |
| Size | | | | | |
| Exit | | | | | |
| P&L sign | | | | | |
| Aggregate P&L | | | | | |
| Equity deviation | | | | | |

Weekly verdict: PARITY-PASS / PARITY-FAIL / PARITY-LIMITED / PARITY-INSUFFICIENT / PARITY-UNRESOLVED / NO-TRADE.

## 8. Health, ranking and book status

| Dimension | Current result | Reference/basis | Sample/coverage | Status |
|---|---|---|---|---|
| Live expectancy | | | | |
| Live PF | | | | |
| Live trade hit rate | | | | |
| Live drawdown / recovery | | | | |
| Spread/slippage/cost drift | | | | |
| Runtime reliability | | | | |
| Attribution completeness | | | | |
| Account/firm compliance | | | | |
| Book overlap/concentration | | | | |
| Live MC evidence | | | | |
| Live strategy ranking | | | | |

Historical, OOS, HOLDOUT, demo, actual live and book Monte Carlo samples must stay separate.

## 9. Divergence and incident register

| Incident ID | Severity | Time UTC | Affected deployment | Primary class | Observed evidence | Confirmed cause? | Owner decision / next test | Closure evidence |
|---|---|---|---|---|---|---|---|---|
| | | | | | | | | |

## 10. Verdict and next review

| Dimension | Verdict | Reason | Evidence |
|---|---|---|---|
| Historical validation | | | |
| Platform parity | | | |
| Demo/live forward | | | |
| Account reconciliation | | | |
| Operational health | | | |
| Account/firm constraints | | | |
| Book fit | | | |

Overall deployment state (descriptive only): DEMO-FORWARD / LIVE-VALIDATION / LIVE-STABLE / WATCH / RESTRICTED / PAUSED / RECOVERY / REJECTED / RETIRED.

Next review date:
Owner decision required:
Approved action (if any):
Rollback reference:
Reviewer sign-off:

---

## 11. Append-only entry format

```text
review_id | created_utc | record_type | account_alias | deployment_id | strategy_version | config_id | window | evidence_class | parity_verdict | live_health | account_reconciliation | operational_state | manifest_hash | artifact_ref | supersedes
```

## 12. Fixed labels

- `OBSERVED`: directly present in a source.
- `CALCULATED`: produced deterministically from identified source fields.
- `INFERRED`: plausible explanation not yet proven.
- `UNRESOLVED`: evidence does not establish cause/result.
- `NOT AVAILABLE`: required source field/data is absent.
- `UNMATCHED`: actual execution has no reliable strategy mapping.
- `INSUFFICIENT`: sample or coverage cannot support a conclusion.