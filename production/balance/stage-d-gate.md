# Balance gate: utilities stage D (power and water lines), seeds 20261217 to 20261219

**Status: RESULT FAIL.** Awards slip, q8 funds miss 70% for the growth strategies, and Landmark cannot be tested. No value was changed.

Gate: `design/utilities/09-build-plan.md` line 50. Baseline = main just before stage D (commit 4339192, same bots). D = main at PR 226 (stage D is PRs 222-226). Bots: office, residential, hotel, mixed. Seeds 20261217, 20261218, 20261219. `event_rate_scale` 1 for all four bots; scale 0 for office, residential, hotel (mixed at scale 0 skipped: tier IV needs the critic event). Mixed 22 quarters, others 12. 42 runs.

| Criterion | Result | Verdict |
|---|---|---|
| Award quarters within +1 of baseline | Mixed and residential miss (below); office and hotel match | FAIL |
| No negative funds | None in any run | PASS |
| q8 funds >= 70% of baseline | Mixed 0.63, 0.68, 0.67; residential 0.65-0.68; office 0.81-0.87; hotel 0.86-0.88 | FAIL |
| Landmark margin >= 8% | Mixed never reaches tier V in 22 quarters | NOT TESTABLE |
| `util_share_pct` in band | Not in the bot columns yet | OPEN |

## Awards (D vs baseline)
- Mixed, scale 1: tier IV at q16, q12, q12 (baseline q8, q8, q10). Tier V never in 22 quarters (baseline q12, q12, q13).
- Residential, scale 1 and 0: tier IV not reached in 12 quarters (baseline q9, q8, q10).
- Office: II q1, III q3, match. Hotel: match.

## Peak population (D vs baseline)
- Mixed 836 / 747 / 770 vs 980 / 927 / 992.
- Residential 582-584 vs about 680. Office 350-392 vs about 500. Hotel 256-289 vs about 300-336.

## Unserved rooms
- Mixed climbs to 274, 325, 309 by q21 with `util_expansions` stuck at 10. This is a bot-side layout limit, confirmed earlier, not a game-rule problem.
- Residential peaks at 53-58 early and is 0 by q11. Hotel 0.

## History
1. First run: starter-core plant-to-shaft link capped at 60/40, mixed stuck at tier II (fixed PR 223).
2. 3-plant cap and bot limits (PR 224).
3. `cap_riser` 1600/1100 (PR 225).
4. Bot layout fixes: expansion frozen on an upper shaft; `util_cols` 22 blocked the 24-wide gap (PR 226).

## Findings
Stage D costs growth. Lines and plants take cash early (q8 funds 63-68% of baseline for the two growth strategies), and the bot's wiring lags, so rooms stay shed late. Unresolved: whether the lag is a bot limit or a pricing problem. The unserved rooms at q12-21 follow expansion stalling at 10.

## Tuning proposal (not applied; Tsuda decides)
- Lower line and plant prices, or enlarge the starter core, so q8 funds reach 70%; or
- Move the tier IV/V pacing bands later.
- First: the stage D owner fixes expansion stalling at 10 and re-runs, so the bot limit is separated from the price effect.
