# Quick Spec: M2 People and Time

> Status: draft for director review. Owner: systems-designer. Scope: roadmap row 2
> (clock, days and quarters, schedules, walking and stairs, stress, evaluations, quarterly income).
> GDD sections 3, 4, 6 and 9 win on any conflict. Every number below is a **default in data**, not in code.
> Lifts, hotel guests, visitors, rent levels and events are out of scope (M3 and later).

## 1. Overview

People are cheap schedule-driven records. A person has no per-frame logic: at each scheduled
event the sim plans a route once (cached), computes the trip's timeline analytically, and the view
interpolates the position from the clock. The sim steps in whole **game minutes**, so results do not
depend on speed or frame rate. Stress comes from four sources (waiting, long trips, crowding, unreachable
floors). Once per quarter each facility is graded green/amber/red, income is settled, and tenants of a
facility that is red twice in a row leave.

Open decisions for the director are marked **[D]** and collected in section 9.

## 2. Data layout

- New `assets/data/simulation.json`: global time, walking, stress, evaluation and settlement keys (section 8).
- `assets/data/facilities.json`: each facility gets an optional `"sim"` object (per-facility numbers).
  Defaults are used when absent (a facility with no `sim` has no people, no income, no upkeep).
- Loaded by a new `SimConfig` (same pattern as `FacilityCatalog`). Schema is the tables below.

## 3. Detailed rules

### 3.1 Clock
- 1 day = 1440 game minutes. Day index `d` = 0, 1, 2 ...; `day_of_quarter = d mod 4`; days 0-2 are weekdays, day 3 is the weekend day. `quarter = d div 4`.
- Speeds: pause (0), 1x, 3x, 10x. At 1x one day = `real_seconds_per_day` (120) real seconds, so 12 game minutes per real second.
- Game starts day 0, 06:00 (`start_minute_of_day` 360), so quarter 0 is 3.75 days long (accepted; settles at the first day-4 midnight).
- Sim advances only in whole minutes via an accumulator; at most `max_steps_per_frame` (240) steps per frame, surplus accumulator is discarded (clock slows, never freezes the frame).
- Pause stops the sim; building, bulldozing and undo still work. Edits are picked up at the next minute step.
- Quarter end fires when the clock reaches minute 0 of a day with `day mod 4 == 0` (d > 0): evaluate, settle, then emit `quarter_ended(q)`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| speed | int | {0,1,3,10} | Speed multiplier |
| real_seconds_per_day | float | 30-600 | Real seconds per game day at 1x |
| minutes_per_real_second | float | 0-120 | `speed * 1440 / real_seconds_per_day` (1x = 12, 3x = 36, 10x = 120; pause = 0) |

### 3.2 Floors, walking band, stairs
- A floor cell `(x, f)` is walkable if a structure cell exists there. Walking may pass over any facility (cutaway). A walking leg from `x0` to `x1` on floor `f` needs every cell between to be walkable (a gap in the floor breaks the route).
- **Anchor** of a placement = `cell.x + width / 2.0` (float). Offices, apartments and snack bars are entered at their anchor. A placement's stairs link floors `cell.y` and `cell.y + 1` (stairs are 2 floors tall) at their anchor.
- Street entrances span the whole lobby: a person entering or leaving walks the lobby from the lobby cell closest to the first waypoint (the lobby can have gaps; use the nearest lobby cell, then plain walking rules).
- **Stairs limit**: one trip (origin to destination) may traverse at most `stairs_max_floors` (4) floors of stairs in total. Floor 4 is reachable from the lobby, floor 5 is not. No lifts in M2, so floors 5 and up are unreachable from the lobby.
- **Walking lane (art-agnostic)**: every floor row reserves a clear *walking band* along the floor line, `band_height_frac` (0.30) of the floor-cell height, with `lane_count` (3) lanes. Furniture and facility art must not occupy the band; people are drawn in front of furniture, inside the band. Lane = `person_uid mod lane_count` (lane 0 nearest the viewer); a lane changes only visual depth, never speed or crowding. Using a facility = standing/sitting at a **use slot** inside the band: `slot_x = cell.x + (slot + 0.5) * width / capacity`.
- Person states the view must support: `walking`, `climbing`, `queuing`, `using`, `offsite` (not drawn). Stress tint buckets: calm < `tint_uneasy` (30), uneasy < `tint_angry` (60), angry otherwise.

### 3.3 People and schedules
- Roles: `office_worker` (`workers_per_office` = 6 per Office Suite), `resident` (`residents_per_apartment` = 2 per Apartment). Persons are created when a facility gets tenants and removed when it is bulldozed or its tenants leave.
- **Move-in**: at each day start (06:00 event, `tenant_check_minute` 360) an empty office/apartment with a completed footprint moves tenants in only if its anchor is **reachable from the lobby** (route exists within the stairs limit). An apartment is **sold at move-in** (once per placement, `sold` flag). Unreachable ones stay vacant and are rechecked daily.
- Times are minutes since midnight. Each scheduled time = `base + jitter` where `jitter = hash_range(seed, person_uid, day, slot, 0..jitter_span)` (integer hash, not the engine RNG, so tests are deterministic).

| Role | Day type | Event | base | jitter_span |
|---|---|---|---|---|
| office_worker | weekday | arrive (offsite to office) | 480 (08:00) | 60 |
| office_worker | weekday | lunch (office to snack bar) | 720 (12:00) | 60 |
| office_worker | weekday | leave (office to offsite) | 1020 (17:00) | 60 |
| office_worker | weekend | none | | |
| resident | weekday | go out (home to offsite) | 450 (07:30) | 90 |
| resident | weekday | come home | 1080 (18:00) | 180 |
| resident | weekend | go out | 600 (10:00) | 240 |
| resident | weekend | come home | 1020 (17:00) | 240 |

- Lunch: stays `lunch_minutes` (30) at the chosen snack bar, then walks back (a normal trip). Snack bar choice = reachable bar with minimal `route_minutes + expected_seat_wait`; ties by lowest uid. No reachable bar, or seat wait > `seat_wait_max` (15): lunch at the desk (no relief, `no_lunch_stress` added) and the bar records a *turned away*.
- If a person is still travelling or in a facility when the next scheduled departure fires, that event is skipped (no stress, not counted).

## 4. Formulas

### F1 Trip time
`T = walk_minutes + climb_minutes + wait_minutes`; `walk_minutes = distance_cells / walk_speed`; `climb_minutes = stair_floors * climb_minutes_per_floor`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| distance_cells | float | 0 - 120 | Sum of floor walking distances along the route |
| walk_speed | float | 0.25 - 4, default 1.0 | Cells per game minute |
| stair_floors | int | 0 - 4 | Floors of stairs on the route |
| climb_minutes_per_floor | float | default 3.0 | Minutes per stair floor |
| wait_minutes | float | 0 - `queue_giveup_minutes` (30) | Time queued for stairs/seats |
| T | float | >= 0 | Trip minutes |

Stairs are a server: each Stairs placement has `stairs_capacity` (6) slots, each held `climb_minutes_per_floor` minutes. `wait_minutes = max(0, earliest_free_slot_time - now)`. If wait would exceed `queue_giveup_minutes` the person **gives up**: trip failed (see F2). Route choice = minimum `T` estimate (Dijkstra over floors, edge cost = climb + walk). Routes are cached per `(origin floor, origin x, dest placement uid)` and invalidated when `TowerModel.version` changes (add `version: int`, incremented wherever `changed` is emitted).

Worked example: stairs chain at anchor x = 36.0 on floors 0-1, 1-2, 2-3, office on floor 3 with anchor 40.5. Ground walk 0, climb `3 * 3 = 9`, floor-3 walk `4.5 / 1.0`, wait 0: `T = 13.5`.

### F2 Stress delta per trip
`dS = wait_rate * W + long_rate * max(0, T - trip_comfort) + crowd_rate * C + unreachable_stress * F`

| Symbol | Type | Range | Description |
|---|---|---|---|
| W | float | 0-30 | Minutes waited (stairs, seats) |
| wait_rate | float | default 1.5 | Stress per waited minute |
| T | float | >= 0 | Trip minutes (F1), failed trips use `F=1` and skip other terms except W |
| trip_comfort | float | default 25 | Minutes that cost nothing |
| long_rate | float | default 0.4 | Stress per minute over comfort |
| C | float | >= 0 | Crowd excess: sum over walking legs of `max(0, bucket_count - crowd_comfort)` weighted by the leg's share of minutes (see below) |
| crowd_rate | float | default 0.8 | Stress per crowded person-equivalent |
| F | int | {0,1} | 1 when the trip failed (no route, gave up, or aborted by an edit) |
| unreachable_stress | float | default 60 | Flat penalty for a failed trip |
| dS | float | >= 0 | Added stress, applied at trip end; stress then clamped to 0-100 |

Crowding: floors are split into buckets of `crowd_bucket_cells` (8) cells; the sim keeps a count of walking people per `(floor, bucket)`. When a person starts a walking leg, `crowd_excess = max(0, count - crowd_comfort)` (`crowd_comfort` = 6); `C += crowd_excess * leg_minutes / T`. Counts are updated on leg start/end events, never per frame.

Range: min 0 (short, empty, no wait); with defaults one trip tops out near 60 + (the cap 100 clamp). Worked example: a 54-minute trip with 6 minutes of stair wait and crowd excess 2: `1.5*6 + 0.4*(54-25) + 0.8*2 = 9 + 11.6 + 1.6 = 22.2`.

### F3 Recovery
`S_after = clamp(S - home_recovery_per_hour * hours_offsite_or_home - idle_decay_per_hour * hours_idle - lunch_relief * served, 0, 100)`
Defaults: `home_recovery_per_hour` 3.0 (offsite for workers, in the apartment for residents), `idle_decay_per_hour` 0.5 (using a facility, not travelling), `lunch_relief` 12 (once per served lunch), `no_lunch_stress` 5. Applied lazily when the person next acts (elapsed minutes known), not per tick.

### F4 Facility evaluation (per quarter)
`A = mean(daily_peak_stress(p, d))` over tenants p and days d in the quarter where p had at least one scheduled trip; `S_svc = completed / scheduled`; `score = w_stress * (100 - A) + w_service * 100 * S_svc`; grade by `score`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| daily_peak_stress | float | 0-100 | Max stress of a person during the day |
| completed / scheduled | int | >= 0 | Office/apartment: trips finished vs scheduled (failures and gave-ups count as scheduled). Snack bar: `served / (served + turned_away)` |
| w_stress, w_service | float | defaults 0.6, 0.4 | Weights, must sum to 1 |
| score | float | 0-100 | 0 when A = 100 and S_svc = 0; 100 when A = 0 and S_svc = 1 |
| green_min, amber_min | float | defaults 65, 40 | `score >= 65` green, `>= 40` amber, else red |

Snack bar's A = mean stress of its customers at the end of their visit (before relief). If samples < `min_samples` (3 person-days or visits) the grade is **grey (no data)**: streak unchanged. Worked example: office, A = 35, attendance 100 percent: `0.6*65 + 0.4*100 = 79` green. Unreachable after an edit: A = 60, attendance 0: `0.6*40 = 24` red.

`red_streak`: +1 on red, reset to 0 on green or amber, unchanged on grey. At `red_streak >= 2` (`red_quarters_to_leave`): all tenants leave, persons removed, facility vacant (grade grey, rent stops). An office is re-let after `relet_days` (4) via the normal move-in check with streak 0; an apartment re-fills without a second sale. Snack bars have no tenants; red only shows.

### F5 Quarterly settlement (posted at quarter end)
`net = sum(rent_i) + sum(sales) - sum(upkeep_j)`; `rent_i = rent_per_quarter * occupied_days_i / days_per_quarter`

| Symbol | Type | Range | Description |
|---|---|---|---|
| occupied_days_i | int | 0-4 | Days (day rollovers) the office had tenants |
| rent_per_quarter | int | default 5000 per Office Suite | Rent at the only rent level in M2 |
| sales | int | >= 0 | Snack: `snack_price` (30) per served lunch, accumulated in the ledger. Apartments: `sale_price` (42000) credited immediately at move-in (ledger line, funds change at once) |
| upkeep_j | int | per placed facility | Office 600, Apartment 300, Snack Bar 400, Stairs 100, structure 0 (lobby/floor free at tier I) |
| net | int | unbounded, may be negative | Funds may go negative; building is blocked by the existing NO_FUNDS check; no game over in M2 **[D]** |

Ledger lines per quarter (rent, snack sales, apartment sales, upkeep, net) are kept for the later finance report. Payback sanity: an Office Suite (18000) repays in 3.6 quarters (about 7 real minutes at 1x) before upkeep, 4.1 quarters after. An apartment (30000 cost, 42000 sale) nets +12000 and then costs 300 a quarter.

## 5. Edge cases

1. **Edit during a trip** (bulldoze stairs, floor cells, or the target): any active trip whose route is no longer valid is aborted, the person goes offsite at once, `F = 1`. People never teleport into a facility.
2. **Unreachable at completion**: office/apartment stays vacant, shows "No tenants: unreachable" (no stress, no rent, no sale). Becoming unreachable later (bulldozed stairs) produces failed trips and a red quarter.
3. **Gap in a floor** disconnects the walk; the planner treats the two runs as separate.
4. **Bulldozed facility** removes its persons and gives no rent for the current quarter. Undo of a placement does the same. Ledger sales already earned stay.
5. **Facility built mid-day**: tenants arrive at the next day start. Mid-quarter rent is prorated by `occupied_days`.
6. **Weekend**: workers do not appear; evaluation counts only days with scheduled trips; upkeep still paid.
7. **Overnight trips**: schedules finish before 24:00 with defaults; a trip crossing midnight completes, then the next day's events apply.
8. **Full stairs queue / no seat**: give up (F2 with F = 1 for stairs, lunch at desk for seats).
9. **Zero samples** (new tenants, vacant): grey, no streak change.
10. **Speed change/pause** never changes outcomes (whole-minute steps); verified by test.
11. Determinism: all tie-breaks by uid; no use of Godot's global RNG in the sim.

## 6. Tuning knobs (all in data)

Time: `real_seconds_per_day` 120 (60-300), `start_minute_of_day` 360. People: `workers_per_office` 6, `residents_per_apartment` 2, schedule bases and spans. Movement: `walk_speed` 1.0, `climb_minutes_per_floor` 3.0, `stairs_max_floors` 4, `stairs_capacity` 6, `queue_giveup_minutes` 30. Stress: `wait_rate` 1.5, `long_rate` 0.4, `trip_comfort` 25, `crowd_rate` 0.8, `crowd_comfort` 6, `crowd_bucket_cells` 8, `unreachable_stress` 60, `home_recovery_per_hour` 3.0, `idle_decay_per_hour` 0.5, `lunch_relief` 12, `no_lunch_stress` 5. Evaluation: `w_stress` 0.6, `w_service` 0.4, `green_min` 65, `amber_min` 40, `min_samples` 3, `red_quarters_to_leave` 2, `relet_days` 4. Facility `sim`: rent, sale price, snack price, upkeep, seats (12), `lunch_minutes` 30, `seat_wait_max` 15.

Pacing risk: with 1 minute per real second of walking at 60-cell lobbies, long floors cost stress. Tune `walk_speed` and `trip_comfort` first; tune money via rent and upkeep, not stress.

## 7. Dependencies

- `TowerModel`: add `version` counter, `population()` returning live person count; read-only access to `placements()`, `structure_at`. No other change to M1 behaviour.
- `FacilityCatalog`/`FacilityDef`: read the optional `sim` dictionary.
- View (M2 art): people sheet (walk, climb, wait, using, stress tints) and the walking band per section 3.2. The inspector must show each facility's cause counters (`wait_minutes`, `long_stress`, `crowd_stress`, `failed_trips`) so the playtest question "why are they unhappy" is answerable.
- M3 replaces the stairs-only planner by adding lift edges to the same floor graph; keep `PathPlanner` edge-based.

## 8. Data schema (defaults)

```json
// assets/data/simulation.json (all keys required; units in comments of the schema doc)
{
  "time": {"real_seconds_per_day": 120, "minutes_per_day": 1440, "days_per_quarter": 4,
           "weekend_day_index": 3, "start_minute_of_day": 360, "speeds": [0, 1, 3, 10],
           "max_steps_per_frame": 240},
  "movement": {"walk_speed": 1.0, "climb_minutes_per_floor": 3.0, "stairs_max_floors": 4,
               "stairs_capacity": 6, "queue_giveup_minutes": 30,
               "band_height_frac": 0.30, "lane_count": 3},
  "stress": {"wait_rate": 1.5, "long_rate": 0.4, "trip_comfort": 25, "crowd_rate": 0.8,
             "crowd_comfort": 6, "crowd_bucket_cells": 8, "unreachable_stress": 60,
             "home_recovery_per_hour": 3.0, "idle_decay_per_hour": 0.5,
             "lunch_relief": 12, "no_lunch_stress": 5, "tint_uneasy": 30, "tint_angry": 60},
  "evaluation": {"w_stress": 0.6, "w_service": 0.4, "green_min": 65, "amber_min": 40,
                 "min_samples": 3, "red_quarters_to_leave": 2, "relet_days": 4},
  "schedules": {
    "rng_seed": 20261217, "tenant_check_minute": 360, "lunch_minutes": 30, "seat_wait_max": 15,
    "office_worker": {"weekday": [{"event": "arrive", "base": 480, "span": 60},
                                  {"event": "lunch", "base": 720, "span": 60},
                                  {"event": "leave", "base": 1020, "span": 60}], "weekend": []},
    "resident": {"weekday": [{"event": "go_out", "base": 450, "span": 90},
                             {"event": "come_home", "base": 1080, "span": 180}],
                 "weekend": [{"event": "go_out", "base": 600, "span": 240},
                             {"event": "come_home", "base": 1020, "span": 240}]}
  }
}
```

```json
// per-facility "sim" objects added to assets/data/facilities.json
"office":    {"sim": {"role": "office_worker", "occupants": 6, "rent_per_quarter": 5000, "upkeep_per_quarter": 600}},
"apartment": {"sim": {"role": "resident", "occupants": 2, "sale_price": 42000, "upkeep_per_quarter": 300}},
"snack_bar": {"sim": {"seats": 12, "price_per_visit": 30, "upkeep_per_quarter": 400}},
"stairs":    {"sim": {"upkeep_per_quarter": 100}}
```
(The comment lines are for this spec only; JSON files carry no comments, so the schema lives in this doc until a schema file is added.)

## 9. Open decisions for the director [D]

1. Tenants only move in when the facility is reachable (recommended, stops free apartment sales) vs. always move in and fail.
2. Funds may go negative at settlement with no game over in M2 (recommended: no bankruptcy until finance report exists).
3. Trip aborted by an edit: person vanishes offsite (cheap, recommended for M2) vs. walks to nearest exit.
4. Rent 5000 and apartment sale 42000 pace the first 3 quarters at about 20 real minutes to a 10-floor tower; confirm in playtest, per the roadmap's "long waits to save money" risk.

## 10. Acceptance criteria and unit tests

Location `tests/unit/sim/` (gdUnit4, deterministic, no file I/O except via fixture dictionaries):

| Test file | Cases |
|---|---|
| `test_sim_config.gd` | Defaults load from the dictionary; missing `sim` gives no people and zero upkeep; weights sum to 1 (validation error otherwise); schedule spans keep events before 1440 |
| `test_game_clock.gd` | 1x gives 12 min/s, 3x 36, 10x 120, pause 0; 120 real seconds at 1x = 1 day; day 3 is weekend; quarter boundary fires exactly once at d=4,8; start 06:00 gives first quarter 3.75 days; frame spike capped at `max_steps_per_frame`; same sim state after 1 day at 1x vs 10x-sliced steps |
| `test_schedule.gd` | Jitter is in `[0, span)`, identical for same `(seed, uid, day, slot)`, differs across uids; weekday vs weekend event lists; workers have no weekend events; skipped event when still travelling |
| `test_path_planner.gd` | Lobby to floor 4 reachable, floor 5 unreachable; chained stairs sum floors; stairs limit counts per trip (floor 3 office to floor 7 snack bar = 4, allowed); floor gap breaks a walk; picks cheaper of two stairs; cache invalidates when `version` changes; bulldozed stairs make the route fail; F1 worked example gives 13.5 |
| `test_stress_model.gd` | F2 terms individually and combined (22.2 example); comfort threshold gives 0; failed trip adds 60; clamp at 100 and 0; F3 recovery lazy over elapsed minutes; stairs server wait with capacity 6 (7th person waits one slot); give-up above 30 min; crowd bucket count increments/decrements on leg events |
| `test_tenancy.gd` | Reachable office/apartment gets tenants at next 06:00; unreachable stays vacant; apartment sold once (second move-in after leaving pays 0); bulldoze removes persons; population() matches |
| `test_evaluation.gd` | Score boundary cases (65, 40 exact); grey below `min_samples`; amber resets streak, grey keeps it; two reds vacate; relet after 4 days; snack bar `served/(served+turned_away)`; example scores 79 and 24 |
| `test_settlement.gd` | Prorated rent (3/4 days = 3750); upkeep for all placements; snack sales accumulate and post at quarter end; apartment sale posted at move-in; net negative allowed; bulldozed facility pays no rent; ledger lines sum to net |
| `tests/integration/sim/test_tower_run.gd` | Scripted 10-floor tower (offices, apartments, snack bar, stairs to floor 4) simulated 3 quarters headless: same ledger twice (determinism); same ledger at different step slicing; removing the stairs turns floor-4 offices red and vacant after two quarters; a second snack bar improves the first bar's served ratio |

Playtest-gate evidence (retained in `production/qa/evidence/`): screenshots of people walking in the band at 1x, a stairs queue, an amber/red facility with its cause counters, and the quarter settlement ledger.

Acceptance: all tests above pass in CI; 10-floor tower with about 80 people holds 60 fps at 10x on the dev machine (cost-per-event, not per-frame); every number above exists only in `simulation.json` or `facilities.json`.

## 11. Registry note

Cross-system facts introduced here, not yet added to `design/registry/entities.yaml` (needs the director's yes): constants `stairs_max_floors` (4), `ticks_per_day` (1440), `days_per_quarter` (4), `red_quarters_to_leave` (2); formulas `trip_stress`, `facility_score`, `quarter_net`.
