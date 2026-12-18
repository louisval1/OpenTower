# Quick Spec: Two-Clock Occupancy, Tier Gates and Population-Keyed Constants (D1 "Fewer people per tower")

Status: PROPOSAL for the R6 data part of `design/quick-specs/two-clock-pace.md` (decision D1, option 1, chosen by Tsuda). Nothing here is applied. Author: economy-designer, 2026-12-18.

**Every number below is a starting point for the balance bots, not a tuned value.** Run-011/012 baselines (pre two-clock) cannot confirm or refute any of it; the first bot run after R6 decides the final gates. Sources read: `assets/data/{facilities,prestige_tiers,simulation,events}.json`, `design/quick-specs/{two-clock-pace,realism-density-options,realism-density-economy,m5-tier3-facilities,m2-people-and-time}.md`, `production/balance/run-012.md`, `tests/integration/sim/scale_perf_test.gd`, and the census/visit/event code (`simulation.gd` `_count_roles`, `visit_model.gd`, `event_director.gd`). Claims marked UNVERIFIED were taken from a spec, not re-read in code. No `design/registry/entities.yaml` entries exist for these items.

## 0. Decision: 2 per office (D-office, director, 2026-12-18)

Office occupants 1 -> **2** (apartment and condo stay 1). The cap rises to about 1,100 and gates and lift cars about 1.45x. Applied values (sections 4 and 5 below show the 1-worker numbers they replace):

| Key | 1 per office | 2 per office |
|---|---|---|
| Tier II / III / IV / V size | 20 / 85 / 280 / 600 | **30 / 120 / 400 / 870** |
| `landmark_population`, `landmark.size` | 640 | **930** |
| Wait gates III / IV / V (game s) | 1150 / 1920 / 1730 | unchanged |
| events `size_free` | 85 | **123** (`size_slope` 2.6 unchanged) |
| visits `pop_ref` | 85 | **123** (`park_ref` 60, `visitors_max_concurrent` 40 unchanged) |
| upkeep_growth `growth_free_pop` / `plant_pop` | 85 / 280 | **123 / 400** (`growth_rate` 0.14 unchanged) |
| Tutorial seed `s_tier2_ready` | 44 workers, 44 offices | **88 workers**, 44 offices; T15 text "reach 30 people" |


## 1. Basis and scale factor

- Today's shipped cap (run-012): about 2,100-2,200 people on 99 floors for a mixed tower (mixed bot peak 2,200; office 2,021; residential 2,108; hotel 1,914). The 3,891 figure is the all-condo fixture (13 condos x 100 floors x 3, less sky-lobby gaps), a worst case no real tower reaches.
- Target: a full 100-floor mixed tower holds about **750-800**. That is k = 800 / 2,200 = **0.36** of today's cap, about 2.8x fewer people than the real cap (it is ~5x only against the fixture).
- Rule (from `realism-density-economy.md` section 2, reused): **keep rooms, prices-per-room and mix fractions; scale every population-denominated number by k = 0.35; scale every rate that multiplies a population by 1/k.** Rooms-to-reach-each-tier then stay the same as in run-012, so funds, rent and quarter pacing (tier II q2, III q7, IV q18 for the mixed bot) carry over to first order.
- Integer occupants force the step: office 3 -> 1, condo 3 -> 1, apartment 2 -> 1 (effective k 0.33 / 0.33 / 0.5). Hotels cannot go below 1 guest per room and stay as they are (section 7, risk 1).
- Estimated mixed 100-floor tower with the new occupants (about 55% worker rooms, 40% residential, guests and visitors the rest; UNVERIFIED mix from run-008): workers ~400 + residents ~290 + guests/visitors ~60 = **about 750** (+/- 15%). This is the cap the gates below are set against; measure it in the first bot run.

## 2. Per-facility occupancy (assets/data/facilities.json)

Geometry used for people per floor (floor width ~104 cells, from the 13-condo fixture row): office 11 rooms/floor, condo 13, apartment 7, hotel single 26.

| Facility | Occupants / seats now | New | Visible people per room | Note |
|---|---|---|---|---|
| office | 3 | **1** | 1 worker (art: keep 2-3 desks as props so the room does not read empty) | 11 people per full office floor (was 33) |
| apartment | 2 | **1** | 1 | 7 per floor (was 14) |
| condo | 3 | **1** | 1 | 13 per floor (was 39) |
| hotel_single / double / penthouse | 1 / 2 / 2 | unchanged | 1-2 | see risk 1 |
| penthouse_critic | 2 | unchanged | 2 | one suite |
| cleaning_crew | 3 | 2 | 2 | staff, not in population; stairs and staff shafts only |
| security_post | 2 | unchanged | 2 | staff |
| snack_bar seats | 10 | **6** | up to 6 | lunch seats; tracks 1 worker per office |
| bistro visit_seats | 18 | 10 | up to 10 | visitors |
| boutique visit_seats | 5 | 3 | up to 3 | |
| event_hall visit_seats | 50 | 25 | up to 25 | |
| cinema visit_seats | 50 | 25 | up to 25 | |
| clinic visit_seats | 6 | 4 | up to 4 | |
| car_park spaces | 24 | 12 | abstract counter | |
| transit_hub spaces | 50 | 25 | abstract counter | |
| sky_garden spaces / visit_seats | 80 / 80 | 40 / 40 | up to 40 | placeholder values; revisit when art lands |
| plant_room, recycling_plant | none | none | none | |

A 30-floor tower: about 26 populated floors x 9-10 people = **~250 people** (tier III, near IV), versus ~700 today. On screen that is ~9 people per floor plus visitors and the lobby flow. It reads alive only if the schedules keep people out of their rooms (lunch, go_out, commute); with 1 occupant per room, a worker at lunch leaves the room empty. That is the cost of D1; the art brief should add desk and furniture props so an empty office still reads as occupied-but-away.

## 3. Income coherence

- **Rents, sale prices and hotel nightly prices do NOT need to rise.** They are per room, not per head (`realism-density-economy.md` section 1, citing `simulation.gd:706`; UNVERIFIED in this pass). Office 5,000/quarter, apartment 42,000, condo 45,000, hotel 600/1,000/3,000/4,500 all unchanged. Income per head rises about 3x (office 5,000 per worker), which is fine: the tower pays for itself exactly as before (office payback 18,000 / 5,000 = 3.6 quarters, M2 F5). No rent rise of 5x is required, and one would inflate funds 3-5x against unchanged build costs and grants.
- **Head-driven lines must be raised:**
  - Snack bar `price_per_visit` 30 -> **60** (x2). Break-even lunches per quarter = 400 upkeep / 60 = 6.7 (3.3 per day over 2 days; it was 13 per quarter at 30). A bar serving 9 offices now sees ~9 lunches a day (was ~27), so income per bar falls to ~2/3 of today (540 -> ~1,080 per quarter against 400 upkeep, positive). x3 (90) would keep per-bar income exactly but would price a snack above a bistro meal; x2 chosen. Decision D2 below.
  - Visitor shops: `v_day` x0.5 and `price_per_visit` x2 so income per shop is unchanged (cinema: 62 x 2 x 25 = 3,100/day before, 31 x 2 x 50 = 3,100 after, at the pull cap 2.0). Visitors load the lifts as much as residents do, which is why their count falls with population.
  - Car park / hub / garden `fee_per_visit` x2, `spaces` x0.5.
- Upkeep: per facility, unchanged. Upkeep growth `growth_rate` rises x2.86 so the per-room surcharge is unchanged (section 5).
- Events and costs (brigade 20,000, police 5,000, `loss_cap` 150,000, generator 8,000): room-based, unchanged.
- Net effect to expect in the bot run: funds per quarter within about +/-15% of run-012 at the same room count; the per-head lines (snack, visits) may need a second pass.

## 4. Tier gates (assets/data/prestige_tiers.json)

Population gates scale x0.35 (rooms preserved). Content, mix, hold, grant, amber band, census minute: unchanged.

| Gate | Old | New | Share of est. cap 750 (old: share of 2,100) | Tower at the gate (floors, people) |
|---|---|---|---|---|
| Tier II size | 60 | **20** | 3% (3%) | ~3 floors, ~20 rooms |
| Tier III size | 250 | **85** | 11% (12%) | ~10 floors, ~85 rooms |
| Tier IV size | 800 | **280** | 37% (38%) | ~33 floors, ~280 |
| Tier V size | 1,700 | **600** | 80% (81%) | ~70 floors, ~600 |
| Landmark `landmark_population` and `landmark.size` | 1,800 | **640** | 85% (86%) | ~75-80 floors, ~640 |

Floors are people / ~8.5 per floor over a mixed tower (commerce floors and gaps included); they match the Option A table in `realism-density-options.md` section 2 because the room counts are unchanged.

**Wait gates** (`tiers[].wait`) are game seconds of peak-window average lift wait (`lifts.lift_wait_peak_avg_s`). The lift timing keys are 19.2x longer in game seconds at the new pace (floor 2.5 -> 48 s, door 4 -> 76.8 s, depart 10 -> 192 s, peak depart 20 -> 384 s; `simulation.json` already holds the `pace` block, and `lifts.overlay.wait_s` [576, 1152, 2304] and `queue_giveup_minutes` 576 are already x19.2). The same screen-experience wait therefore needs x19.2:

| Gate | Old (game s) | New (game s) | In screen seconds at default speed (G = 288) | Note |
|---|---|---|---|---|
| Tier III wait | 60 | **1,150** | 4.0 s | ~6 default depart waits |
| Tier IV wait | 100 | **1,920** | 6.7 s | PR 143 value x19.2 |
| Tier V wait | 90 | **1,730** | 6.0 s | PR 143 value x19.2 |

A car at a landing alone adds up to 192 game s (384 at peak) of depart wait, so the old values (60-100 s) would be unreachable at the new pace. Mean wait with n cars on a shaft is about half the interval: interval ~38.8 screen s / n for a 30-floor local, so 4 cars -> ~5 s mean (1,400 game s), inside the gates. `amber_band.wait_mult` 1.25 unchanged. The UI should show wait in screen (real) seconds at the current speed; open item for ux-designer (D4).

## 5. Population-keyed constants

| Key | Old | New | Rule |
|---|---|---|---|
| events.json `global.size_free` | 240 | **85** | x0.35 |
| events.json `global.size_slope` | 0.9 | **2.6** | x1/k; `size_mult = clamp(1 + slope x (size - free)/1000, 1, 1.5)` still reaches 1.5 at size 85 + 0.5/2.6 x 1000 = 277 (old 795 x 0.35 = 278) |
| simulation.json `visits.pop_ref` | 240 | **85** | x0.35; pull still saturates at 2 x pop_ref (170) |
| simulation.json `visits.visitors_max_concurrent` | 80 | **40** | x0.5 (matches v_day), not x0.35: visitors are what makes the lobby busy |
| simulation.json `visits.visitor_pop_weight` | 0.25 | 0.25 | unchanged; visitors served fall x0.5 so census visitors fall with it |
| simulation.json `visits.park_ref` | 120 | **60** | x0.5 with car park spaces (UNVERIFIED how `park_mult` reads it; check `visit_model.gd`) |
| simulation.json `upkeep_growth.growth_free_pop` | 240 | **85** | x0.35 |
| simulation.json `upkeep_growth.plant_pop` | 800 | **280** | x0.35 (one plant room still covers the same rooms) |
| simulation.json `upkeep_growth.growth_rate` | 0.05 | **0.14** | x1/k, so surcharge per room at a full tower is unchanged (`1 + rate x (size - free)/1000`) |

Unchanged on purpose: `stress.crowd_comfort` 12 (people per 8-cell bucket; crowds will simply be rarer, which lowers crowd stress, noted for the bots), `visits.giveup_threshold` 100, `movement.max_cold_plans_per_minute` 25, `lifts.car_capacity` 13, express `car_capacity` 20, `hotel.*`, `schedules.*`.

## 6. Change table (old -> new)

| # | File | Path | Old | New |
|---|---|---|---|---|
| 1 | facilities.json | facilities[office].sim.occupants | 3 | 1 |
| 2 | facilities.json | facilities[apartment].sim.occupants | 2 | 1 |
| 3 | facilities.json | facilities[condo].sim.occupants | 3 | 1 |
| 4 | facilities.json | facilities[cleaning_crew].sim.occupants | 3 | 2 |
| 5 | facilities.json | facilities[snack_bar].sim.seats | 10 | 6 |
| 6 | facilities.json | facilities[snack_bar].sim.price_per_visit | 30 | 60 |
| 7 | facilities.json | facilities[bistro].sim.visit_seats / v_day / price_per_visit | 18 / 18 / 36 | 10 / 9 / 72 |
| 8 | facilities.json | facilities[boutique].sim.visit_seats / v_day / price_per_visit | 5 / 12 / 40 | 3 / 6 / 80 |
| 9 | facilities.json | facilities[event_hall].sim.visit_seats / v_day / price_per_visit | 50 / 33 / 30 | 25 / 17 / 60 |
| 10 | facilities.json | facilities[cinema].sim.visit_seats / v_day / price_per_visit | 50 / 62 / 25 | 25 / 31 / 50 |
| 11 | facilities.json | facilities[clinic].sim.visit_seats / v_day / price_per_visit | 6 / 10 / 60 | 4 / 5 / 120 |
| 12 | facilities.json | facilities[car_park].sim.spaces / fee_per_visit | 24 / 12 | 12 / 24 |
| 13 | facilities.json | facilities[transit_hub].sim.spaces / fee_per_visit | 50 / 8 | 25 / 16 |
| 14 | facilities.json | facilities[sky_garden].sim.spaces / visit_seats / v_day / fee_per_visit / price_per_visit | 80 / 80 / 48 / 15 / 15 | 40 / 40 / 24 / 30 / 30 |
| 15 | prestige_tiers.json | tiers[tier 2].size | 60 | 20 |
| 16 | prestige_tiers.json | tiers[tier 3].size / wait | 250 / 60 | 85 / 1150 |
| 17 | prestige_tiers.json | tiers[tier 4].size / wait | 800 / 100 | 280 / 1920 |
| 18 | prestige_tiers.json | tiers[tier 5].size / wait | 1700 / 90 | 600 / 1730 |
| 19 | prestige_tiers.json | landmark_population, landmark.size | 1800, 1800 | 640, 640 |
| 20 | events.json | global.size_free / size_slope | 240 / 0.9 | 85 / 2.6 |
| 21 | simulation.json | visits.pop_ref / visitors_max_concurrent / park_ref | 240 / 80 / 120 | 85 / 40 / 60 |
| 22 | simulation.json | upkeep_growth.growth_free_pop / plant_pop / growth_rate | 240 / 800 / 0.05 | 85 / 280 / 0.14 |

Everything else (hotel occupants, penthouse_critic, security_post, rents, sale prices, nightly prices, costs, upkeep, dwell, windows, relief, weekend_mult) is unchanged. Hotel rows are in section 7.

Tests and fixtures to repin with this data patch (names from `realism-density-economy.md` section 5, contents NOT reviewed): `tier_check_test`, `tier_iv_v_award_test`, `landmark_check_test`, `prestige_config_test`, `sim_config_test`, `visits_facility_test`, `hotel_fixtures`, `sim_fixtures`, `condo_test`, `glow_model_test`, `landmark_ui_test`, `tier3_session_test`, `events_session_test`, `big_tower_test`. `scale_perf_test.gd` `PEOPLE_TARGET` 3800: the all-condo fixture at 1 occupant holds ~1,300; keep a 3-occupant variant as the worst-case perf stress and add a mixed ~750 fixture as the shipping case. Seeded RNG draws shift, so session replays change even where gates are right.

## 7. Expected tower per tier, normal play, and the Landmark check

| Tier | Gate | Floors | Pop | Cars (est.) | Real minutes at default speed (quarter = 10 min, run-012 q index) |
|---|---|---|---|---|---|
| II | 20 | ~3 | 20 | 1 (stairs) | q2 = ~30 min |
| III | 85 | ~10 | 85 | 2-4 | q7 = ~80 min |
| IV | 280 | ~33 | 280 | 8-12 | q18 = ~3 h (mixed bot, rooms preserved) |
| V | 600 | ~70 | 600 | 20-25 | not yet reached by any bot even at today's pace |
| Landmark | 640 | ~75-80 | 640 | 25-30 | unproven (content 0.80 for 4 quarters) |

**Landmark sanity (assumptions: 13 per local car, 20 per express car, 5 s ticks, pace block as in `simulation.json`, 300 s day, 100 floors, sky lobbies every 15).**
- Population: 640 is 85% of the est. 750 cap, the same margin as 1,800 / 2,100 today (86%). Room demand: ~640 occupied rooms, about 55 full residential/office floors plus ~20 commerce/service floors, so 75-80 of ~84 usable floors. Reachable, but not slack; it is exactly as tight as today. Tell the bots to report the real cap.
- Ticks: floor 48 s = 9.6 ticks, express floor 15.4 s = 3.1 ticks (rounds to 3, 2.5% fast), door 76.8 s = 15.4 ticks. Rounding error under 10% of any stage.
- Morning up-peak: workers arrive over 05:00-09:00 (`commute_earliest` 300, arrive 480 + span 60), 4 game h = 50 screen s. Demand ~400 up-riders (350 workers + hotel + visitors). Express (to lobby/sky-lobby stops, 6 stops, avg 45 floors): round trip ~ 2 x 45 x 0.0533 + 6 x 0.93 + boarding = ~11 screen s -> 4.5 trips x 20 = ~90 riders per car in the window; with a 2x peak factor ~9 express cars (2 shafts). Local zones (15 floors, ~8 stops): round trip ~17 s -> ~2.9 trips x 13 = ~38 riders per car; ~70 workers per zone x 5 zones -> 2 cars per zone with margin 3 -> ~15 local cars. Total ~25 cars, in line with the "about 30 cars" in two-clock-pace section 11 D1.
- Evening: workers leave 17:00 + span 60 (not arrive-by, so no early spread). A 2-hour effective down-peak gives ~19 riders per local car and ~46 per express car: ~290 + ~410 capacity against ~350 workers plus residents coming home. Passable, but the leave span is the likely first bottleneck; suggest the bots try `office_worker.leave.span` 60 -> 120 (schedule knob, game-designer's call).
- 30-floor tower: ~250 people, ~140 workers; one local car does ~1.3 round trips in the 4 h window = ~17 riders, so ~8-10 cars across 2 shafts. Feasible with the 8-car cap, tight.
- Verdict: Landmark is reachable at the new pace with ~25-30 cars if the player zones with sky lobbies; unreachable with a single 30-floor local shaft. Not proven by any bot.

## 8. Risks and open items

1. **Hotels do not scale.** A hotel-only tower still holds ~1,000-1,200 guests (26 singles/floor x booked occupancy 0.6-0.95 over ~75 floors), about 1.6x the mixed cap, and guests count toward `size` (`_count_roles`). The tier IV and V mix gates (max role share 0.60 / 0.50) stop it from reaching tier V and the Landmark, so no exploit through the Landmark, but it can race tiers II-IV. Options: accept (Recommended), a code key `guest_pop_weight` (programmer work, outside this data patch), or widen hotel rooms.
2. Visit `cap_w` derivation and `park_ref` use were not read in `visit_model.gd`; seats were scaled with `v_day` on the assumption that seats never bound at the pull cap. Verify before the data patch.
3. The 750 cap estimate rests on the run-008 mix; the bots must log the real cap (population at 99 floors) before gates are locked.
4. Pull saturates at 2 x pop_ref = 170 (tier III), so visits stop growing from there (same as today's behavior at 480); no change, noted for the bots.
5. All run-005..012 baselines are invalid after R3/R6 (already stated in `two-clock-pace.md` section 7).

## 9. Decisions for Tsuda

- **D1a. Office occupants.** 1 worker per office (cap ~750, Recommended) or 2 (cap ~1,100; gates and car count x1.45; offices look fuller; contradicts the 800 target).
- **D1b. Snack bar price.** 60 (Recommended, per-bar income ~2/3) or 90 (income held, price above bistro).
- **D1c. Hotels.** Accept the hotel exception (Recommended) or ask for a guest weight key.
- **D1d. Wait display.** Show the three wait gates in screen seconds (4 / 6.7 / 6) rather than game seconds (1,150 / 1,920 / 1,730) in the tier report (Recommended; needs ux-designer).
