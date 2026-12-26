# MT5 live vs Strategy Tester — 23–27 November 2026

**Tester issues fixed; execution parity is not universal.** All three previously blocked Exness index EAs now trade in MT5 on `USTECc`. The Moneta runs completed on `MonetaFunded-Live`, including both GotobiFix pairs. No live orders were placed or modified; no EAs were reattached to live charts.

## Live exports

The consolidated export covers all 65 closed positions, including earlier rows outside the replay week. Deal fees were zero in both workbooks. Amounts below are after broker commission and swap.

| Broker | Positions | Net in account currency | By EA |
|---|---:|---:|---|
| Exness | 44 | +2,767.42 USC (about $27.67) | X9 +3,531.80; Flash +82.19; TokyoCoil −36.46; OpenDrive −109.54; FVG_Duo −700.57 USC |
| Moneta | 21 | +$3,406.60 | X9 +$3,414.41; OvernightBiasRangeBreakout +$2.48; GotobiFix −$10.29 |

## Same-broker replay results

New runs: MT5 build 6230, **Every tick based on real ticks** (`Model=4`), November 23 00:00 through November 28 00:00 server time, one EA and symbol per run. Timestamps in the ledger use the broker's server clock. Prices and times shown as differences are **tester minus live**.

| Broker / EA | Live / tester positions in comparison | Matched entries | Sum of net R, live → tester | What differed |
|---|---:|---:|---:|---|
| Exness · OpenDrive `USTECc` | 5 / 5 | 5 | −1.0027 → −1.0061 | Every entry and exit within 1 second. Maximum entry price difference 18.23 index points; maximum exit difference 0.23. |
| Exness · FVG_Duo `USTECc` | 3 / 3 | 3 | −3.0000 → −2.9950 | Every entry within 5 seconds; all three stops closed at the same second. Maximum entry difference 17.25 points; maximum exit difference 0.37. The Nov 17 position is outside this week. |
| Exness · FlashTriggerORB `USTECc` | 2 / 3 | 1 | +0.1598 → +0.1529 on the matched trade | Nov 27 entry and exit matched to the second. The Nov 25 21:30 live trade was unmatched. Tester-only entries: Nov 24 and Nov 25 at 15:00. |
| Moneta · Gold X9 `XAUUSD` | 14 / 14 | 14 | +3.8328 → +3.4959 | All entries matched to the second, 12 of 14 at the exact price. Thirteen exits were within 1 second. Nov 25 S7 exited 153 seconds later in tester: +0.6407R live vs +0.2519R tester. |
| Moneta · OvernightBiasRangeBreakout `NAS100` | 1 / 1 | 1 | +0.0221 → +0.0423 | Both entered short Nov 24 at 17:30:00, 4.75 points apart. The tester closed at 22:30:00 vs 22:35:54 live. Broker net +$2.48 → +$4.78. |
| Moneta · GotobiFix `USDJPY` | 2 / 2 | 2 | N/A — no initial stop | All times matched to the second. Short entry 1.0 pip apart. Net +$9.67 → +$11.68. |
| Moneta · GotobiFix `EURJPY` | 2 / 2 | 2 | N/A — no initial stop | Long entered 5 seconds earlier in tester; the other entry and both exits matched to the second. Net −$19.96 → −$18.76. |

- **R = broker net P&L ÷ cash loss from the actual entry price to the original opening-order stop.** Broker net includes recorded commission, fee, and swap. Pairs use same broker, symbol, strategy/slot and side, with a bounded time window. Tester partial exits are linked to the opening order by native position-routing evidence, not by FIFO. Price differences are shown, not used to erase a matched signal. R is blank where the original stop or its cash value cannot be established. It is not inferred from a trailed stop or an arbitrary stop for GotobiFix.
- **Flash is not a parity pass.** Its replay had already used the EA's one-entry-per-UTC-day allowance at 15:00 on Nov 25. The export alone cannot establish why the live instance did not take that earlier trade. The Flash tester also reports a separately modeled cost-adjusted P&L (−$8.72 total) vs broker-simulated P&L (−$0.74); the R comparison uses broker net on both sides.
- **X9 Moneta sample:** the 14 slot-tagged live positions start at 13:58:46 on Nov 25. Two earlier live rows with the old comment and five earlier tester positions were excluded from that comparison. The closest matching entry before the first observed fill would be allowed within the matching window. The actual live deployment timestamp was not established from the export.
- **Sizing was not validated.** Moneta tests used $100,000 deposit, X9 `TieredLot=35`, OBR fixed 0.4 lots, GotobiFix both legs at 0.32 lots. Exness tests used an $18 deposit on the cent symbols, Flash `RiskMoney=4.0`, FVG_Duo `InpSizingMode=1` at 15% for historical reproduction only, and OpenDrive's default sizing. The runs used tester leverage 1:100, no artificial execution delay and no live news feed. Full original chart inputs and portfolio-level balance/exposure were not available. The funds, costs, and allocations in independent EA runs are not a portfolio backtest or a recommendation for live risk.

### Previously reviewed Exness X9 and TokyoCoil

The prior Exness X9 run used **generated ticks**, not the new real-tick method. In the week it still pairs 21/21 slot-identifiable entries; opening stops support R on 11 pairs only (+1.1296R live vs +2.5129R tester). The legacy `...Eric9` and newer `X9S9` tags identify a slot, not an identical deployed binary. On the Nov 25 spike the nine matched live positions made +199.00 USC ($1.99); native tester deals total **+$42.22**, correcting the earlier negative sign from the short P&L estimate. The lot sizes were different and S4 was −0.8468R live vs +0.2713R in tester. No X9 strategy changes were made.

TokyoCoil was left unchanged. The two live exits you manually closed are not an EA exit-parity sample. The Nov 23 tester-only entry does not establish that a live trade was ever placed.

## Fixes and verification

1. **Clock:** The index's weekly history could not prove the broker clock; that did not prove missing prices. The documented [Exness UTC+0 server clock](https://get.exness.help/hc/en-us/articles/360014390760) is recorded in the canonical registry and in MT5 `Common/Files/clock_profiles.csv` for `Exness-MT5Real21`. All three repaired runs logged `fixed +0m [PROFILE]`. OpenDrive now refreshes the shared clock after startup, no longer exposes an unused manual override, and never converts an unresolved timestamp into a session time. All three distinguish a clock-invalid test from a valid zero-trade test. The Moneta reruns used a temporary +120-minute winter profile because the USDJPY baseline could not infer a rule despite having 84 weeks; that test profile was removed afterward. This verifies the November mapping, not year-round Moneta DST behavior.
2. **Flash:** The two corruption warnings came from deliberately damaged *self-test fixtures*, not the broker recovery journal. The fixtures are now labeled as such; real recovery warnings and the safety checks remain. The native self-test passed and the patched tester exported all three trades with `WriteTradeLog=false`. This replay did not exercise cross-day Flash exports or live restart recovery.
3. **Presets:** `Building & Testing/Python/engine/mt5.py` generates a named `.set` referenced explicitly by `ExpertParameters` instead of relying on `[TesterInputs]` or the last-used preset. The native USDJPY journal confirmed 0.32 lots with a deliberately conflicting 1.00-lot preset in the isolated profile. Existing user presets were left in place. Each accepted run was checked against its broker, expert, symbol, dates, tick mode and named input values. Initial EURJPY and OpenDrive attempts with aborted history downloads were discarded and rerun.
4. **Verification:** MetaEditor compiled all three changed EAs with 0 errors and 0 warnings; their canonical clock blocks still match. Native clock conformance: 153 checks, 0 failures. Adapter reference-policy tests: 56 passed. Python engine suite: 14 passed. The verified builds are in the local MT5 Experts folders; no VPS deployment or live restart was done.

**Next test before scaling:** freeze the exact binaries and presets for one unattended week and retain the live Experts journal, particularly for Flash's first daily signal and OBR's exit cutoff. This week is execution evidence, not proof of edge or live readiness.

## Files

- [Per-position parity ledger](execution_parity_2026-11-28.csv) — 49 matched positions, 1 live-only and 2 tester-only; 35 matched pairs with R on both sides. This supersedes the earlier X9 comparison's estimated P&L.
- [Consolidated live history](live_ledger_2026-11-28.csv) — use for fills and account-currency P&L; its older `risk` and `R` estimates are superseded by the original-stop method above.
- [Native tester evidence](mt5_tester_evidence_2026-11-28.zip) — accepted reports, agent logs, presets and compile/conformance evidence. To replay a captured `.ini`, use an isolated terminal, adjust the EA path to the installed folder, and provide the verified profile in its environment. The archive has no credentials.
