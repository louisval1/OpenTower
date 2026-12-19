# Balance gate 2: utilities stage D final, seeds 20261217 to 20261219

**Status: RESULT FAIL on pacing; Landmark PASSES.** No value was changed. Tuning pending Tsuda's decision card.

Gate: `design/utilities/09-build-plan.md` line 50. Baseline = main just before stage D (4339192, same bots). D = main at 2b60239 (PRs 259-262 on top of 222-258). Bots: office, residential, hotel, mixed. `event_rate_scale` 1 for all four; 0 for office, residential, hotel (mixed at 0 skipped). Mixed ends at the Landmark, others 12 quarters. 42 runs.

| Criterion | Result | Verdict |
|---|---|---|
| Award quarters within +1 of baseline | Mixed and residential miss; office and hotel match | FAIL |
| No negative funds | None in any run | PASS |
| q8 funds >= 70% of baseline | Mixed 0.54/0.55/0.58; residential 0.65/0.66/0.66; office 0.70-0.75 (0.70 borderline); hotel 0.82-0.87 | FAIL |
| Landmark margin >= 8% | Mixed peak pop 803/788/824 vs gate 620 = 27% to 33% | PASS |
| `util_share_pct` in band | Not in the bot columns yet | OPEN |

## Awards (D vs baseline)
- Mixed, scale 1: tier IV q9/q8/q12 (baseline q8/q8/q10: +1, 0, +2). Tier V q14/q15/q15 (baseline q12/q12/q13: +2, +3, +2). Landmark reached on all 3 seeds, Transit Hub built.
- Residential, scale 1: tier IV q10 on seed 2 only (baseline q8-10); seeds 1 and 3 none in 12 quarters.
- Office: II q1, III q3, match. Hotel: match.

## Stalls and unserved rooms
- Residential seed 1 (scale 1) stalled at 30 floors, 255 people. At scale 0, seeds 2 and 3 also stalled at 30 floors, 255 people (new, to investigate; possibly the concourse or hub area). Scale 0 seed 1 reached 63 floors.
- Mixed unserved rooms at q17: 110/102/57 with 93-96 floors (still open; returning above floor 85).
- Office 0 unserved.

## History since gate 1
PR 223 trunk edges and caps, 224 plant overflow, 225 riser cap, 226 layout, 234 cheaper early utilities, 244 expansion ahead of placement, 253 upper stacks, 254 plant upkeep waived through tier II, 259/260 clinic and recycling reserves, 261 solver reroutes shed rooms (game), 262 hub reserve (bot).

## Open
1. Early cash gap of 30 to 46 points for mixed, 35 for residential. Decision card with Tsuda: cut early utility costs further, relax the gate, or move the bands later.
2. Residential stall at 30 floors.
3. Mixed unserved rooms returning above floor 85.
4. Visitor and lift load check for PR 250 not measured (no bot columns).

## Tuning proposal
None applied; pending Tsuda's card.
