# Balance gate: utilities stage B (supply and demand backbone), seeds 20261217 to 20261219

**Status: RESULT PASS on every checked criterion. Two criteria not checked (below).** No value in `supply_demand.json` was changed.

Gate: `design/utilities/09-build-plan.md` section 3, Stage B. Baseline = the same main commit with `supply_demand.json` `enabled` false (throwaway worktree, not committed). B = stage B on (PR 216). Bots: office, residential, hotel, mixed. Seeds 20261217, 20261218, 20261219, `event_rate_scale` 0 and 1 = 48 runs. Mixed runs up to 40 quarters (ends at the Landmark); the others 12 quarters. All figures come from a comparison script over `quarters.csv` and `summary.json`.

| Criterion | Result | Verdict |
|---|---|---|
| Award quarters within +1 of baseline | Identical in all 24 pairs where both ran | PASS |
| No negative funds | None in any B run | PASS |
| q8 funds >= 70% of baseline | B/baseline 0.94 to 1.04 (lowest: office seed 20261218, scale 1) | PASS |
| Landmark population margin >= 8% | Reached on all 3 seeds at scale 1; B peak 938, 934, 1,001 vs 620 gate = 51% to 61% (same as baseline) | PASS |
| `util_share_pct` in 03's band | Not checked: introduced with power and water in stage D, no column yet | OPEN |
| No single need at fill 0 turns a 70+ facility red (00 s6.3) | Not checked: needs a sim-level unit test | OPEN |

## Awards (scale 1, B = baseline)
- Mixed seeds 20261217 and 20261218: II q1, III q3, IV q8, V q12. Seed 20261219: IV q10, V q13.
- Office III q3. Residential IV q8. Hotel III q3.

## Peak population at 12 quarters (B / baseline)
- Office 507/501, 501/491, 503/501.
- Hotel 314/305, 305/310, 328/334. Differences are at noise level.

## Scale 0
The mixed bot cannot earn tier IV in either B or baseline (the critic visit is a natural event). Its awards II q1 and III q3 match. The three baseline mixed runs at scale 0 were stopped early (q28, q33, q15) and compared on their quarters so far.

## Observation
Stage B effects look small in these bot towers: funds and awards match baseline. `svc_pen_per_U` and `stress_per_U` do not need retuning for the gate.

## Open for the stage B thread
1. Unit test for "no single need at fill 0 turns a 70+ facility red" (sim level, not a bot check).
2. `util_share_pct` check moves to stage D.

## Caveats
- Three seeds. Bots rarely let a need fall to fill 0, so the small effect says little about a stressed tower.
- No `run-017.md` exists in this folder, so the layout follows `run-016-events.md`.

## Tuning proposal
None. No tuning proposal: no knob change is needed for the gate.
