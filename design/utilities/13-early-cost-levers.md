# 13. Early cost levers for the stage D gate

Status: proposal, data only. Not verified against the bot: PR 229's body was not readable (no shell), so the gate numbers (63-68% vs 70%) are taken from the brief, and bot counts below are assumptions to be replaced by quarters.csv values.

## Current data
Branch 30/cell. Riser power 200 + water 160 = 360/floor beyond 8 starter floors. Power station 45,000 (upkeep 1,800/q), pumphouse 40,000 (1,500/q), pair 85,000 and 3,300/q. Shaft 900 + 8/floor/q. Per-plant caps: facilities.json 400/300, utilities.json plant_cap 800/500 (inconsistent; check which the code reads).

## Assumed bot at q8
About 25 floors, about 15 branch cells per floor per utility (~750 cells), 17 riser floors past the starter 8, second plant pair near cap. Cost to q8: branch 22.5k, risers 6.1k, second pair 85k, plant upkeep about 30k. Plants dominate (about 80%); cell prices are noise.

## Options
| | Change | Funds saved by q8 (rough) | Gate effect | Risk to "utilities must matter" |
|---|---|---|---|---|
| A. Cheaper cells | branch 30->15; riser 200/160->120/100 | 11k + 4k = ~15k | Less than 1-2 points of q8 funds. Does not fix 63-68%. | Low, but cells stop being a decision |
| B. Waive early plant cost | starter_riser_floors 8->16; first-pair upkeep waived through tier II (about q1-q4) | 3k + 13k = ~16k | Fixes q1-q4 dips (the Section 8 item 0 check); small at q8 | Low. Tier I/II is the tutorial |
| C. Fewer/later plants | raise plant_cap ~25% (power 800->1000, water 500->625; scale facilities.json to match) and cut upkeep ~1/3 | defers second pair: 85k + upkeep, plus ~9k = ~95k | The only lever big enough for q8 funds and tier IV q12-16 timing | Medium: fewer forced expansions. Plant price stays, so the sink remains |

Tier V never reached in mixed is a cash-to-q18 problem; only C moves it. Re-check after.

## Recommendation: C plus light A (about 110k saved by q8)
Paste into `assets/data/utilities.json`:
```
"branch_cost_per_cell": 20,
"riser_cost_per_floor": {"power": 140, "water": 110},
"plant_cap": {"power": 1000, "water": 625},
"starter_riser_floors": 14,
```
`assets/data/facilities.json` (the `sim` blocks):
- power_station: `"plant_cap": 500`, `"upkeep_per_quarter": 1200` (cost stays 45000)
- water_pumphouse: `"plant_cap": 375`, `"upkeep_per_quarter": 1000` (cost stays 40000)

Keep: plant build cost, strain_pct, cap_riser, cap_branch (the real constraints), enforce on. Utilities still matter: every room needs a wired branch, the second pair is still 85k, and caps still bind, just about 3 quarters later.

## Verify
Rerun mixed, residential and tier IV baselines, 3 seeds. Target q8 funds at or above 70% of baseline (aim 75%), tier IV in q12-16. If still short, the next step is upkeep waived through tier II (B), not cheaper plants. If it overshoots (above 90%), back off plant_cap to 900/560.
