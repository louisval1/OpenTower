# Population capacity options (tier V 8,500, Landmark 11,000)

> **DECIDED: option C (condo plus Landmark 9,500), 2026-12-17, by Tsuda.** Tier V stays 8,500; other gates unchanged. Propagated to GDD.md (sections 4, 5) and loops/core-loops.md (0.3 C-8, 3.5, 4.3, 4.4, 4.6, OQ-1). The 11,000 figures below are the original analysis, kept as history.

## Finding
6,870 (`production/perf/after-sim.md`) is a bench value: 348 offices x30 + 68 apts x10 scaled in memory, not what `facilities.json` allows. Shipped densities: office 9 wide x6 = 0.67/cell, apartment 14 x2 = 0.14/cell, hotel double 6 x2 = 0.33/cell.
Model: lot 120 cells x 100 floors, minus 8 (shafts) and 6 (stairs) = 106 usable; 15% for food, lobbies, services, so P = 100 x 106 x 0.85 = **9,010 pop cells**.
The mix gate (tier V: no role above 0.50 [GDD]) is the binder. With office o and residence r per cell, max pop = 9,010 x 2or/(o+r).
Today: 9,010 x 2(.67)(.14)/(.81) = **~2,100** (+ guests and visitors, unmeasured). Office-only (no mix cap) = 6,010, close to the bench figure. Tier IV (4,000, mix 0.60) is also out of reach (~2,400).
Current apartments cost $15,000 per person against the $3,000-4,500 anchor [core-loops 4.4], so they are a poor tool anyway.

## Options (all keys in `assets/data/`)
**A. Lower gates.** `prestige_tiers.json` tiers[IV].size 4000->2000, tiers[V].size 8500->3000 (keys `landmark_*` are not in the file yet; add `landmark_population` 4000).
Changes [GDD] 4,000 / 8,500 / 11,000. Pacing: V in about Q20-26, a total retreat from the Q34-46 and Q48-64 bands. Lifts: no change. Hollows out IV to Landmark. Reject.

**B. Densify existing rooms.** `facilities.json` apartment `sim.occupants` 2->5, office 6->8 (0.89/cell). Max = 9,010 x 2(.89)(.36)/(1.25) = **~4,600**. Still 54% of V. Changes no [GDD] number. Lifts: 1.9x people per floor. Insufficient alone.

**C. New dense residence `condo`** (tier 3, tab living, role resident): width 8, occupants 8 (1.0/cell), cost 32,000 ($4,000/person), sale_price 45,000, upkeep_per_quarter 450.
Mix-capped max = 9,010 x 2(.67)(1.0)/(1.67) = **~7,200**, plus guests and visitors (about 1,300 needed for V). Landmark with no mix cap: 9,010 (all condo), which is short of 11,000.
Changes: none for V. Landmark 11,000->9,500 (`landmark_population`, range 8,500-15,000). Pacing: V holds at Q34-46 (IV to V +280/quarter at $4,000/person is affordable). Landmark holds at Q48-64 with the lower gate. Lifts: about 80 people per floor, 3.4x today's mixed floor. Add shafts (8->12, 30-floor `floors_max` kept) and more Sky Lobbies (core-loops 4.4 says lifts must keep up).

**D. Wider lot** (120->150 cells after tier IV, a land purchase; lot width is not in data, add `lot_width` to `facilities.json` `rules`). Pop cells = 100 x 136 x 0.85 = 11,560 (+28%). With C: V ~9,250, Landmark no-mix 11,560. Changes the [GDD] 120-cell lot. Lifts: same density, longer walks. Adds scope (camera, art, save format).

## Recommendation
**C plus Landmark 9,500.** It fixes the real cause (residence density) at the anchor cost per person and leaves every pacing band and gate except one unchanged. D is the fallback if Landmark must stay 11,000.

## Open items
- Visitors and guests (hotel 22:00 census, rolling 4-day visitor mean) are not in the bench: measure before trusting the +1,300.
- Re-run `tests/perf/sim_bench.gd` with condos and 12 shafts, checking wait gates 50/45 s.
- Does Landmark hold the tier V mix gate? Core-loops 4.3 says "tier V held". Needs a ruling.
