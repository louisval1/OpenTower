# Realism density: economy side

Scope: money and pacing only. k = new occupants / old occupants (0.75, 0.5, 0.33). GUESS = unverified. Sources: assets/data/facilities.json, prestige_tiers.json, simulation.json, src/sim/simulation.gd (lines 706, 1331, 2106, 2420), src/sim/visit_model.gd, production/balance/run-007/008/009.md. I cannot run code; no new bot results are claimed.

## 1. What income depends on
- Office rent: `rent_per_quarter` 5,000 is per ROOM (simulation.gd:706, rent x occupied days), not per worker. Apartment/condo: one-off `sale_price` per room. Hotel: `price_per_night` per room x occupancy. None of these read `occupants`.
- Worker-driven income: snack bar `price_per_visit` 30 x lunches (simulation.gd:1331), so it scales with workers.
- Visitor shops: `price_per_visit` x visits; visits = `v_day` x pull, pull = pop / `pop_ref` (1,200), clamped 0.3-2.0 (visit_model.gd:8). So visits fall with pop.
- Upkeep growth: 1 + 0.05 x (pop - 1,200) / 1,000 (visit_model.gd:41), so it falls with pop.

Occupants cut with prices and gates UNCHANGED:
- Rent, sales, hotel: unchanged per room. Snack/visit income: x k. Upkeep growth: smaller.
- Population: x k per tower. Run-007 office tower: 753 offices x 6 = 4,518 pop at 99 floors, about 7.6 offices/floor (derived). Tier IV (4,000) needs 667 offices at k=1.
- Unscaled, pure-office max pop is 3,389 (k 0.75), 2,259 (0.5) or 1,506 (0.33). Tier IV (4,000) is unreachable at every factor; tier III (1,200) is reachable at 0.75 and 0.5 but costs 1.33x and 2x the rooms. Run-008 mixed reached 4,639 at k=1, so mixed has about 15% headroom only.
- Tier timing slips (more rooms to buy for the same gate). GUESS: tier II q3 becomes about q4-5 at 0.5; tier III q13 becomes q20+ or fails. Grants cannot close this, since the rooms cap is physical.

## 2. Rescaling rule
Rule: scale every pop-denominated number by k, keep rooms, prices and mix fractions.
- Gates: size x k. Rooms to reach each tier stay the same, so funds, rent and quarter pacing stay the same (run-007/008: tier II q3, III q13).
- `visits.pop_ref` x k keeps pull.
- `growth_free_pop` and `plant_pop` x k.
- `growth_rate` x 1/k, so upkeep growth per room is unchanged.
- Rent compensation (x 1/k) fixes income per worker but not the room cap, so it cannot replace gate scaling.
- Grants stay as they are: building costs are unchanged.

| Gate | Old | k 0.75 | k 0.5 | k 0.33 |
|---|---|---|---|---|
| Tier II | 250 | 190 | 125 | 85 |
| Tier III | 1,200 | 900 | 600 | 400 |
| Tier IV | 4,000 | 3,000 | 2,000 | 1,350 |
| Tier V | 8,500 | 6,400 | 4,250 | 2,850 |
| Landmark | 9,500 | 7,100 | 4,750 | 3,200 |

Occupants (office / condo / apartment): 6/8/2 becomes 4.5 (use 5 or mix 4 and 5) / 6 / 1.5 at 0.75; 3 / 4 / 1 at 0.5; 2 / 3 (2.67) / 1 at 0.33. Apartments floor at 1, so their effective k is 0.5 at the two deepest cuts. Compute weighted effective k per tower mix and take the gates from that, not the nominal k. Integer occupants make 0.75 awkward: recommend 0.5 or 0.33 as clean steps.

## 3. Implied tower (rooms unchanged by the rule)
Rooms per tier = old gate x worker share / old occupants (GUESS at 55/45 workers/residents from run-008):
- Tier II: about 42 offices (about 6 floors).
- Tier III: about 200 offices (about 26 floors); run-007 hit it at q13.
- Tier IV: about 367 offices + 225 condos (high 50s floors of mixed use).
- Tier V: about 780 offices + 478 condos. Run-008/009 topped out at 4,639 pop on 99 floors, so tier V and the Landmark exceed any tower the bots have built. GUESS: roughly 1.8x denser rooms-per-floor than the bots managed. Flag for the director: tier V/Landmark are already unreached; scaling gates by k does not change that.
Visual win: at k 0.5, the same rooms hold half the people, so the sardine look goes away and lift load roughly halves (GUESS). That may ease the open wait gate (98-114 s vs 50 s in run-009) and content collapse (run-007/008).

## 4. Hotel, shops, food
- Hotels: guests already 1-2 per room and income is per room-night, so no change. Check whether guests count toward tier pop (unverified).
- Snack bar `seats` 24: scale x k (12 / 8). Revenue per bar then tracks lunches, which fall with workers; bars per tower are tied to workers, so it holds.
- Visitor shops: scale `visit_seats` and `v_day` x k for believable crowds (bistro 40, cinema 120, event hall 150, sky garden 200). Visits x k cuts per-shop income x k. Options: (a) accept it (visitor income is small, GUESS); (b) raise `price_per_visit` x 1/k (breaks realism of prices); (c) keep `v_day`, spread over more windows. Recommend (a), revisit after a bot run.
- `visitors_max_concurrent` 400 and `visitor_pop_weight` 0.25: scale x k.
- Car park / hub `spaces`: leave; they are not density.

## 5. Risks
- Frozen sessions and unit tests that assert tier timing or pop: tests/integration/sim/tier3_session_test.gd, events_session_test.gd; tests/unit/sim/tier_check_test.gd, tier_iv_v_award_test.gd, landmark_check_test.gd, prestige_config_test.gd, sim_config_test.gd, visits_facility_test.gd, hotel_fixtures.gd, sim_fixtures.gd; tests/unit/tower/condo_test.gd, glow_model_test.gd; tests/unit/perf/big_tower_test.gd; tests/unit/ui/landmark_ui_test.gd. (Found by grep for occupants/gate numbers; contents not reviewed.)
- Seeded RNG (`rng_seed` 20261217): fewer occupants shift draw order, so session replays change even when gates are scaled.
- Bots: tools/balance/balance_rules.gd, strategy_office.gd, strategy_mixed.gd (`mixed_resident_target` 0.45), strategy_residential.gd hold occupant or gate constants; unverified.
- Runs 005-009 are invalid baselines after the change; re-run office and mixed (L2) to q24 before locking.
- Change in one data patch: gates + pop_ref + growth_free_pop + plant_pop + growth_rate + occupants, or tiers drift apart.
