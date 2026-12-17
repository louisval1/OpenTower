# Quick Spec: M5 Tier III Facilities, Sky Lobbies and Neighbours

> Status: draft for director review. Owner: systems-designer. Scope: roadmap row 5 (sky lobbies, express lifts, escalators,
> bistro, boutique, event hall, cinema, clinic, recycling plant, car park, neighbour likes and dislikes, rent levels). Done when:
> a 60-floor tower with sky lobbies works. GDD sections 4, 5, 7, 8, 9 and `loops/core-loops.md` win on any conflict; M2, M3 and M4
> specs are extended, not replaced. Every number is a **default in data**. Tenant Wishes are not built; hooks M2-24..27 stay
> compatible (3.9). Events (fire, pests, scares), Critic visit, Transit Hub, Sky Garden and tier IV/V awards are out of scope (M6, M7).
> Open decisions are marked **[D]**, collected in 11. Test file names follow `.claude/rules/test-standards.md` (`[system]_[feature]_test.gd`).

## 1. Overview

Tier III (unlocked at the M4 award) opens four things. **Vertical transport** grows: **sky lobbies** (drag-sized concourse runs on
floors 15, 30, 45 ...), **express lifts** (6 wide, full height, stops only at lobby and sky lobbies, faster) and **escalators**
(6 floors per trip). The planner gains **lift transfers** (`max_lift_legs` 3) so a person rides express to a sky lobby, walks across
the concourse and takes a local shaft. **Visitor facilities** (bistro, boutique, event hall, cinema, clinic, car park) bring a fourth
role, `visitor`: external persons who arrive at the lobby in opening windows, walk a normal trip, spend dwell time and pay per visit.
The Recycling Plant lowers upkeep growth. **Neighbours** become real: every facility has likes and dislikes read from one data matrix;
adjacency changes occupant stress and rent (and visit demand). **Rent levels** (low, normal, high) trade income against stress per
facility. No new per-frame logic: visits run on the minute step, cars on the M3 5-second sub-steps, neighbour values are computed on
build and bulldoze events only. Results depend only on clock and uids (integer hash slots 8-10, never the engine RNG).

**Implementation split (20-turn limit each):** **A1** = sky lobby structure, planner transfers (`max_lift_legs`, layered search,
concourse walk, queue crowd), tests `sky_lobby_*`, `planner_transfer_*`. **A2** = express lift, escalator, tests `express_*`, `escalator_*`.
**A3** = six visitor facilities, visitor persons, visit income, census and evaluation hooks, ledger lines, `visits_*` tests.
**A4** = neighbour matrix and index, stress and rent effects, rent levels, upkeep growth, `neighbour_*`, `rent_*` tests. **A5** =
60-floor integration test and calibration (section 7). **B1** = placement UI (build bar, sky lobby drag, express and escalator
ghosts, neighbour hint on ghost). **B2** = inspector UI (rent level control, likes and dislikes, visit stats, sky lobby panel, neighbour overlay).
A1 and A2 are independent; A3 and A4 need A1 data only for the fixture; A5 needs A1-A4; B1 can start after A1, B2 after A4.

## 2. Data layout

- `assets/data/facilities.json`: new tabs `transport` additions and `visitors`; new entries `sky_lobby` (`kind: "structure"`),
  `express_lift` (`kind: "shaft"`), `escalator`, `bistro`, `boutique`, `event_hall`, `cinema`, `clinic`, `recycling_plant`, `car_park`,
  all `tier: 3` except `escalator` (tier 1, GDD 4, **[D]** 5). Footprints are fixed (GDD 4): bistro 20, boutique 12, event hall 24,
  cinema 30 x 2 floors, clinic 24, recycling 24, car park 14; escalator 6 x 2 like stairs; express 6 per floor; only sky lobby is drag-sized.
  Each rent-paying entry gets `sim.rent_levels: true`. Each entry gets `sim.group` for the neighbour matrix (section 8).
- New `assets/data/neighbours.json` (matrix, weights, rates) and `assets/data/rent_levels.json` (level table). `simulation.json`
  gets `lifts.max_lift_legs` 3 and sections `sky`, `escalator`, `visits`, `upkeep_growth`.
- Runtime: `NeighbourIndex` (per placement `D`, `L`, `rent_mult_n`, `visit_mult_n`, rebuilt incrementally on `TowerModel.version`),
  `VisitState` per visitor facility (quarter counters: wanted, served, lost, gave_up), placement `config.rent_level` (saved).
  Rent level edits bump `econ_version`, **not** `version` (no route re-plan) and clear the undo history (M3 3.1 rule).

## 3. Detailed rules

### 3.1 Sky lobby (structure, drag-sized run)
A sky lobby is drawn as a run of lobby-type cells on a **sky floor**: `floor % sky_lobby_every == 0` and `floor >= sky_lobby_every`
(15, 30, 45 ..., top at lot height). Min run width `sky_lobby_min_width` 20, max the lot width. It is placed on empty cells or **converts
slab cells** of that floor (slab cost refunded in full). Refusals: `BAD_FLOOR` (not a sky floor), `TOO_NARROW`, `NO_FUNDS`,
`NO_SUPPORT` (no structure below, same as slab). Cost per cell `cost` 400, upkeep per cell per quarter 2. A sky lobby counts as a
lobby cell for support and for express stop validity (3.2); facilities may stand on remaining slab of the same floor. Bulldoze refunds 50 %,
cells under a shaft stop that stands on the lobby type remove that stop (M3 edge 3, riders and queues abort, `F = 1`).
`sky_lobby_active` = at least one sky lobby cell run whose floor is a stop of a public shaft reachable from the ground lobby (tier V
build id `sky_lobby` reads it). A sky lobby that no shaft serves shows the problem line "Sky lobby unserved".
**Crowd:** walking persons on a sky floor are counted by the M2 crowd buckets (8 cells, `crowd_comfort` 6, so 0.75 persons per cell
is comfortable). On sky floors **queued persons also count** toward the bucket at their shaft anchor (`queue_counts_in_crowd_on:
["sky_lobby"]`), so a narrow concourse with a busy transfer queue stresses people (FS1). **Concourse walking** on sky floors is
`concourse_walk_mult` (3.0) times `walk_speed` **[D]**; ground lobby and all other floors are unchanged.

### 3.2 Express lift (shaft, per floor served)
Same segment machine as M3 (one 6 x 1 click per floor, vertical neighbours of the same id merge, support under all 6 cells, same refusal
reasons plus `TOO_TALL` above `floors_max` 100, cost per segment plus a car for the first segment, 1-8 cars, config `cars/stops/depart_wait_s/modes`).
Differences (data): `floors_min` 15, `floors_max` 100, cost 4,000 per segment, car 14,000, `speed_mult` 3.0 (a car crosses 3 floors per
5-second step; stop-to-stop timing otherwise as M3), `car_capacity` 16, anchor `cell.x + 3.0`, default `depart_wait_s` 10.
**Stop rule:** a floor can be a stop only if the segment's 6 cells on that floor are **lobby or sky lobby** cells (`stop_floor_kind`).
The stop list defaults to all valid floors, the lowest and highest shaft floors must be valid and stay stops (placement of the first or last
segment on a non-lobby floor is allowed but the shaft is **not usable** until both ends are valid). Passing segments on ordinary slab
are decoration; the car does not stop. Express shafts add planner edges exactly as M3 3.5 (hub per shaft, 2S edges).
Modes, dispatch, queues, giving up (30 min) and overlay stats are M3's; express boardings count toward Wait (public).

### 3.3 Planner transfers (extends M3 3.5)
- `max_lift_legs` is **3** (data; M3 default 2). The planner searches over states `(node, legs_used)`; a transfer is a walk on the
  stop floor from the arrival anchor to the next shaft anchor (analytic, `concourse_walk_mult` on sky floors) plus that shaft's `W_est`
  (already in its enter edge). Each lift leg beyond the first adds `transfer_bias_min` 0.5 to break ties toward fewer legs (FP1).
- Stairs limit 4 (M2) is per trip and unchanged. A shaft-only tower with 4 zone legs is **unreachable** above the third zone: that is the
  design pressure to build express lifts.
- Route cache, alternatives (2 different first shafts) and `T_live` are M3's; a transfer queue length is **not** included in `T_live`
  for later legs (planning stays static, known gap).
- A person whose second or third shaft loses its stop or car while they wait in a sky lobby re-plans from where they stand; no route
  gives a failed trip (`F = 1`, offsite), as M3 edge 2.
- Planner cost budget: a cache miss at most 2 ms for the 60-floor test tower (about 60 hubs); misses only on `version` change.

### 3.4 Escalator
A fixed 6 x 2 piece like stairs (links floors `y` and `y+1`... the same two-floor rule as stairs) with its own server: capacity 20
persons per piece, 1.0 minute per floor. Per trip the stairs budget (4 floors, M2) and the **escalator budget `escalator_max_floors` 6** are
counted **separately** **[D]**, so floor 10 is reachable from the lobby by 6 escalator plus 4 stair floors without a lift. Floor 7 and above
need a lift if there are no escalators. Queue and give-up rules are M2 stairs rules with the escalator's capacity (the 21st person waits one
slot of `2 * climb_min`). Planner cost uses `climb_minutes_per_floor` of the piece type.

### 3.5 Visitors and visits (visitor facilities)
Bistro, Boutique, Event Hall, Cinema and Clinic are **visit facilities**; Car Park and Recycling Plant are services (3.7, 3.8).
- **Opening windows** (data, per day type): a window is `{from, to, weight}`; visitors arrive uniformly inside it.
- **Daily demand** per visit facility, decided at the window start with the integer hash (slot 8): `V_w = min(cap_w, round(V_day * weight_w))` (FV1).
  Each of the `V_w` visits gets arrival `from + hash_range(seed, uid, day, 9, 0..(to - from - 1))`.
- **A visitor** is a person of role `visitor`, spawned `offsite` at arrival, walks the normal trip lobby to facility (all public lifts, stairs,
  escalators, transfers), is `using` for `dwell_min`, walks back, is removed at the lobby. Start stress 0. A failed trip (no route or gave up) is a
  **lost visit** (counted, no income). Stress at or above `giveup_threshold` 100 on the way makes the visitor leave unserved (no income).
  **Income** posts at the end of dwell at `price_per_visit * rent_level_mult` to ledger line `visit_sales`; relief (`relief` per facility,
  e.g. bistro -10) is applied through `apply_stress_delta(person, -relief, "service")` before departure and is recorded for the facility's A.
- **Pull** (FV1): demand scales with the last census Size, so a tower earns more visits as it grows.
- **Evaluation**: M2 F4 with `A` = mean daily peak stress of the facility's visitors, `S_svc` = served visits / wanted visits; grey below
  `min_samples_visits` 20 per quarter; grade multiplies next quarter's demand (`grade_mult`). Red twice does **not** vacate (no tenants);
  it scales demand only. Visit facilities join the `content_types` list (Content denominator grows).
- **Census** (M4 3.1): visitors count as `visitor_pop_weight` (0.25) times distinct visitors served that day **[D]**; role count stored for Mix.
  They are counted in Wait (boardings) like anyone using public shafts.
- Concurrent visitor persons are capped at `visitors_max_concurrent` 400 (extra arrivals that minute are deferred to the next minute, uid order).

### 3.6 The six new facilities (defaults, per quarter = 3 weekdays + 1 weekend day, `weekend_mult` below)

| Facility | W x H | Cost | Upkeep | Seats | Dwell | Price | Relief | `V_day` | Windows (weekday) | Weekend mult |
|---|---|---|---|---|---|---|---|---|---|---|
| Bistro | 20 x 1 | 24,000 | 1,200 | 40 | 50 | 36 | -10 | 40 | lunch 690-840 (0.45), dinner 1050-1290 (0.55) | 1.2 |
| Boutique | 12 x 1 | 16,000 | 700 | 10 | 25 | 40 | -8 | 24 | 600-1140 (1.0) | 1.5 |
| Event Hall | 24 x 1 | 52,000 | 2,400 | 150 | 120 | 30 | -15 | 100 | 1080-1170 (1.0); weekend 840-930 (0.5) and 1140-1230 (0.5) | 1.5 |
| Cinema | 30 x 2 | 70,000 | 2,600 | 120 | 110 | 25 | -15 | 150 | 750-810 (0.25), 960-1020 (0.35), 1170-1230 (0.40); weekend adds 630-690 (0.2, others scaled 0.8) | 1.4 |
| Clinic | 24 x 1 | 50,000 | 1,800 | 12 | 30 | 60 | -12 | 20 | 480-1020 (1.0), weekdays; weekend 0.3 | 0.3 |

`cap_w = seats * max(1, floor((to - from) / dwell))`. Minutes are since midnight. Payback at pull 1.0 (net per quarter / cost, A5 verifies):
bistro `(40*36*4.2 - 1,200) = 4,848`, 4.9 quarters; boutique `24*40*4.5 - 700 = 3,620`, 4.4; event hall `100*30*4.5 - 2,400 = 11,100`, 4.7;
cinema `150*25*4.4 - 2,600 = 13,900`, 5.0; clinic `20*60*3.3 - 1,800 = 2,160`, 23 (a required service for tier IV, not an investment).
Office payback is 4.1 (M4), so visitor facilities are comparable and scale with Size.

### 3.7 Car Park and Recycling Plant (services)
- **Car Park** (14 x 1, cost 40,000, upkeep 800, `spaces` 60, `fee_per_visit` 12): raises visit demand: `park_mult = 1 + park_bonus * min(1, spaces_total / park_ref)`
  (FV1), `park_bonus` 0.25, `park_ref` 120. The extra share of visits `V * (1 - 1/park_mult)` pays the fee, ledger line `parking_fees`. It must
  be reachable from the lobby (same rule as offices) to count. Not rated, not in Content, not simulated persons.
- **Recycling Plant** (24 x 1, cost 70,000, upkeep 3,000): lowers **upkeep growth** (FU1). Not rated. Reachable from the lobby to count
  (service route for waste is the lobby). Every neighbour group dislikes it strongly (section 8), so its position is a puzzle.
- The tier IV build ids `clinic` and `recycling_plant` now evaluate to "placed and reachable" (M4 rule: unknown ids stay unmet; `penthouse_critic`
  and `transit_hub` stay unmet until M6/M7).

### 3.8 Neighbours (likes and dislikes)
One matrix in `neighbours.json`: for an owner group `i` and a neighbour group `j` an integer strength `s_ij` in -2..+2 (negative dislikes, positive likes;
the matrix is **not** symmetric on purpose: offices dislike snack bars, snack bars like offices). Each facility info panel lists its likes and dislikes (GDD 8).
- **Neighbour weight** `w` (FN1) from the geometry of two placements: same floor edge-to-edge gap <= 12 cells: 1.0; gap 13-30: 0.5; adjacent floor with x-overlap:
  0.75; adjacent floor gap 1-12: 0.35; two floors apart with overlap: 0.25; else 0. A two-floor facility uses the nearest floor row.
- `D = min(dislike_cap 3, sum |s_ij| * w for s_ij < 0)`, `L = min(like_cap 2, sum s_ij * w for s_ij > 0)`, over all placements of every group. Cached per placement,
  updated when a placement is added or removed within the window (same floor +-2 floors, +-30 cells), never per minute.
- **Active from tier III** (`neighbours.active_from_tier` 3) **[D]**: before the award the matrix is ignored so M2-M4 numbers and frozen test baselines hold.
  Dislike effects apply to **all** placed facilities from then on.
- **Effects (FN2):** (1) occupant stress per day, applied when a person leaves their unit (exposure minutes capped at 480): office workers, residents, hotel guests
  (and visitors per visit, exposure = dwell); tag `"neighbour"` via `apply_stress_delta`. (2) **Rent factor** `rent_mult_n` on office rent, apartment sale
  price and hotel night price. (3) **Visit factor** `visit_mult_n` on visit demand. A facility with no occupants (car park, recycling, security, crew) has
  no stress effect but is still a neighbour to others.
- **Matrix defaults** (owner row, neighbour column; Off=office, Apt=apartment, Htl=hotel_*, Snk=snack_bar, Bis=bistro, Bou=boutique, Evt=event_hall, Cin=cinema,
  Cli=clinic, Rec=recycling, Car=car_park, Sec=security_post, Crw=cleaning_crew):

| Owner | Off | Apt | Htl | Snk | Bis | Bou | Evt | Cin | Cli | Rec | Car | Sec | Crw |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Office | 0 | -1 | -1 | -1 | -2 | -1 | -2 | -2 | +1 | -2 | -1 | +1 | 0 |
| Apartment | -1 | 0 | -1 | -1 | -2 | -1 | -2 | -2 | +1 | -2 | -1 | +1 | 0 |
| Hotel | -1 | -1 | 0 | -1 | -1 | -1 | -2 | -1 | +1 | -2 | -1 | +1 | +1 |
| Snack Bar | +1 | +1 | +1 | 0 | 0 | 0 | 0 | 0 | 0 | -1 | +1 | 0 | 0 |
| Bistro | +1 | +1 | +1 | 0 | 0 | +1 | +1 | +1 | 0 | -2 | +1 | 0 | 0 |
| Boutique | +1 | +1 | +1 | 0 | +1 | 0 | +1 | +1 | 0 | -2 | +1 | 0 | 0 |
| Event Hall | 0 | -1 | 0 | 0 | +1 | +1 | 0 | +1 | 0 | -1 | +2 | 0 | 0 |
| Cinema | 0 | 0 | 0 | 0 | +1 | +1 | +1 | 0 | 0 | -1 | +1 | 0 | 0 |
| Clinic | +1 | +1 | +1 | 0 | 0 | 0 | -1 | -1 | 0 | -1 | 0 | 0 | 0 |

Car Park, Recycling Plant, Security Post and Cleaning Crew hold no opinions (zero rows). GDD 8 is honoured (offices and homes dislike food, retail and
commerce; hotels dislike offices and commerce). The shop-and-office asymmetry is the intended puzzle (a food floor every few floors, M2 loops 2.7).

### 3.9 Rent levels and hooks
Each rent-paying placement has `config.rent_level` in {low, normal, high} (default normal, Inspect panel control). Level table (`rent_levels.json`):

| Level | Income mult | Start-of-day stress | Lease-up / demand mult |
|---|---|---|---|
| low | 0.75 | -4 | 1.15 |
| normal | 1.00 | 0 | 1.00 |
| high | 1.30 | +10 | 0.80 |

Applies to office rent, apartment **sale price at move-in** (a sold flag stays; later changes do nothing), hotel `price_per_night`, snack_sales and `price_per_visit`,
`fee_per_visit`. Start-of-day stress is `apply_stress_delta(person, delta, "rent")` at 06:00 for workers and residents, at check-in for guests, at arrival for visitors
(clamped at 0). Lease-up probability and visit demand are multiplied by the last column (capped at the existing `p_max`). **Normal is 0** (not the loops' 10) so M2-M4 are unchanged **[D]**.
**Hooks for wishes:** `apply_stress_delta(person, amount, tag)` tags `neighbour`, `rent`, `service`, `crowd`; `neighbour_dislikes(uid)` returns a sorted list of the offending placement uids
(M4 returned empty); `facilities_within(uid_or_group, floors, cells)` query (M2-26); the occupants index includes visitors only while present; the wish RNG stream is never touched
(visit rolls use hash slots 8 count, 9 jitter, 10 spare).

## 4. Formulas

### FP1 Planner cost with transfers
`T_route = sum over legs of (walk_i + W_est_i + R_est_i) + transfer_walk_k + climb + (legs - 1) * transfer_bias_min`, minimised over states with `legs <= max_lift_legs`.
`transfer_walk = |anchor_a - anchor_b| / (walk_speed * concourse_mult)` on a sky floor, `/ walk_speed` elsewhere.

| Symbol | Type | Range | Description |
|---|---|---|---|
| legs | int | 1-3 | Lift legs in the route (`max_lift_legs`) |
| concourse_mult | float | 1.0-6.0, default 3.0 | Walk speed factor on sky floors |
| transfer_bias_min | float | 0-2, default 0.5 | Tie-break minutes per extra leg |
| W_est, R_est | float | >= 0 s | M3 FL1 estimates (express uses FX1) |
| T_route | float | > 0 min | Planning cost; unreachable = no route |

Worked example (lobby to office on floor 50, anchors 5 cells from X1, local zone 45-60, transfer on floor 45 anchors 55 to 66): walk 5 + `W_x` 0.5 + `R_x` 1.58 + transfer `11/3`
rounded 4.0 + `W_l` 1.04 + `R_l` 1.08 + walk to office 10 = 23.2, plus bias 0.5 = **23.7 min** (below `trip_comfort` 25, so no long-trip stress). Range: unbounded above, each
recorded wait <= 30 min; with `max_lift_legs` 1 the route does not exist (floor unreachable).

### FX1 Express estimate (extends M3 FL1)
`RT_x = 2*H*floor_s/speed_mult + 2*(S-1)*t_stop`; `W_est = RT_x / (2*N)`; `R_est(a,b) = |a-b|*floor_s/speed_mult + n_mid(a,b)*t_stop*stop_prob`; capacity `16`.
Variables as FL1, plus `speed_mult` 1-6 (default 3). Worked: 61 floors (H = 60), S = 5 stops (0, 15, 30, 45, 60), N = 6, `t_stop = 2*5 + 10 = 20`: `RT_x = 200 + 160 = 360 s`,
`W_est = 30 s`; `R_est(0,45) = 75 + 2*20*0.5 = 95 s`. Design aid (FL3): `throughput = 8 * 16 * 0.7 / 6 = 14.9` persons/min per 8-car express. Range: `RT_x` max (S = 61, H = 100,
all legal stops) is bounded because stops are limited to sky floors (at most 7 sky floors + lobby).

### FS1 Sky lobby crowd and capacity aid
Crowd uses M2 F2 with queued persons added to the bucket count: `C_leg = max(0, count_bucket - crowd_comfort) * leg_minutes / T`; capacity aid (inspector only) `comfort_capacity = cells * (crowd_comfort / crowd_bucket_cells)`.
Worked: 34-cell sky lobby: `34 * 6/8 = 25.5` persons comfortable; 40 persons at one anchor bucket (8 cells) gives excess 34; a 40-cell lobby changes only the count per bucket. Range: `C >= 0`,
stress clamped by the M2 cap of 100.

### FE1 Escalator flow
`flow_per_min = capacity / (floors_per_piece * climb_min_floor)`; stairs 6 / (2*3) = 1.0 persons/min per piece; escalator 20 / (2*1.0) = **10.0**. Climb time for 6 floors = 6.0 min (stairs: 4 floors
= 12 min, the floor-5 wall remains). Variables: `capacity` int 6-40, `climb_min_floor` float 0.5-5, `floors_per_piece` 2. Cost 20,000 per piece, upkeep 500 per quarter **[D]**.

### FV1 Visit demand and income
`V_day = round(V_base * pull * day_mult * grade_mult * visit_mult_n * park_mult * level_demand)`; `V_w = min(cap_w, round(V_day * weight_w))`;
`pull = clamp(Size_last / pop_ref, pull_min, pull_max)`; `visit_income = V_served * price * level_income`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| V_base | int | 0-400, per facility | Visits per day at pull 1.0 and weekday |
| Size_last | float | >= 0 | Last census population (M4 3.1) |
| pop_ref, pull_min, pull_max | float | 1200, 0.3, 2.0 | Reference tower size and clamp |
| day_mult | float | weekday 1.0, weekend per facility | Day type |
| grade_mult | float | green 1.0, amber 0.85, grey 0.95, red 0.5 | Previous quarter grade |
| visit_mult_n | float | 0.70-1.16 | FN2 neighbour factor |
| park_mult | float | 1.0-1.25 | Car Park effect |
| level_demand | float | 0.8, 1.0, 1.15 | Rent level (inverted: high price, fewer visits) |

Worked (bistro, Size 1,300, weekday, green, no neighbours, no car park): `pull = 1.083`, `V_day = round(40*1.083) = 43`, lunch `round(43*0.45) = 19`, dinner `round(43*0.55) = 24`
(cap 120 each), income `43 * 36 = 1,548`. With a Recycling Plant 6 cells away (`D = 2`): `visit_mult_n = 1 - 0.10*2 = 0.80`, `V_day = 35`. Output min 0 (pull 0.3 x red 0.5 x 0.7 floors to 0 for small
`V_base`), max `cap_w` per window; cap protects seats. Car park: `park_mult = 1 + 0.25 * min(1, 120/120) = 1.25`; extra share `1 - 1/1.25 = 0.2`; fee `0.2 * 43 * 12 = 103` per day.

### FN2 Neighbour effects
`dS_day = (nuisance_rate * D - like_rate * L) * min(exposure_min, 480)`; `rent_mult_n = clamp(1 + rent_like_step * L - rent_dislike_step * D, 0.88, 1.06)`;
`visit_mult_n = clamp(1 + 0.08 * L - 0.10 * D, 0.70, 1.16)`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| D, L | float | 0-3, 0-2 | FN1 weighted dislike and like sums (capped) |
| nuisance_rate, like_rate | float | 0.015, 0.008 stress per min per unit | Rates (loops 0.05 rejected, see 6) |
| exposure_min | int | 0-480 | Minutes the person used the unit that day |
| rent_like_step, rent_dislike_step | float | 0.03, 0.04 | Rent change per unit |
| dS_day | float | -3.84 to +21.6 | Daily stress delta, then clamped through `apply_stress_delta` |

Worked: apartment with an office at gap 8 (s = -1, w = 1.0), a bistro one floor up overlapping (s = -2, w = 0.75) and a clinic on the same floor at gap 20 (s = +1, w = 0.5):
`D = 1 + 1.5 = 2.5`, `L = 0.5`; `dS_day = (0.015*2.5 - 0.008*0.5) * 480 = 16.1`; `rent_mult_n = 1 + 0.015 - 0.10 = 0.915`, sale price `42,000 * 0.915 = 38,430`. Range min -3.84 (L = 1 cap
... `L = 2`: `-0.008*2*240`), max +21.6 (D = 3, 480 min). In evaluation terms (M2 F4) 16.1 stress is about 9.7 score points, enough to turn a green home amber (intended, visible in the info panel).

### FR1 Rent level income and stress
`income_q = base_income * level_income * rent_mult_n`; `A_level = A_normal + start_stress(level)`; `score = 0.6*(100 - A) + 0.4*S_svc` (M4 FH3).
Worked: office rent 5,000, `L = 1`: normal `5,000*1.0*1.03 = 5,150`, high `5,000*1.3*1.03 = 6,695` (+1,545). With `A_normal = 28`, `S_svc = 80`: normal `0.6*72 + 32 = 75.2`, high (`A = 38`)
`0.6*62 + 32 = 69.2`: with the M2 green cut at 70 the office drops green to amber (the rent decision costs a grade, not tenants). Low: `3,750`, `A = 24`, `0.6*76 + 32 = 77.6`. Crossing red twice
vacates (M2); lease-up `0.8` makes a vacated high-rent unit slower to refill. Monotonic: income and A are non-decreasing in level at fixed neighbours.

### FU1 Upkeep growth and Recycling Plant
`upkeep_mult = 1 + growth_rate * max(0, Size - growth_free_pop) / 1000 * (1 - recycling_cut)`; `recycling_cut = 0.5 * min(1, plants * plant_pop / Size)`.
Defaults `growth_rate` 0.05, `growth_free_pop` 1200, `plant_pop` 4000. Worked: Size 5,000, no plant: `1 + 0.05*3.8 = 1.19`; one plant: `cut = 0.5 * min(1, 0.8) = 0.4`, `mult = 1 + 0.19*0.6 = 1.114`.
Output 1.0 at Size <= 1,200 (no effect on the tier III test tower), grows slowly. Applies to all facility and shaft upkeep except the plant itself **[D]**.

## 5. Edge cases

1. Sky lobby on floor 14 or 16: `BAD_FLOOR`. Tower shorter than 15: sky lobby never placeable, express `floors_min` 15 refuses.
2. Express shaft without two valid stops (lobby cells missing at one end) adds no edges and shows "Express: no stop at an end"; bulldozing sky lobby cells under a stop drops the stop, riders abort (`F = 1`), waiting persons re-plan.
3. A person in a sky lobby whose onward shaft loses its car: waits to the 30-minute give-up or re-plans on `version`; no teleport; failed trip counts for `failed_trips` of the facility they were going to.
4. Transfer to the same shaft is never a leg; ping-pong routes are impossible (legs strictly advance in the layered search).
5. 4-leg need (shaft-only 60-floor tower): floors above the third zone unreachable ("No tenants: unreachable"); control case in the integration test.
6. Escalator and stairs chained: independent budgets 4 and 6 (**[D]**); a route using a 3-piece escalator chain plus stairs counts floors per type, not per piece.
7. Visitor facility bulldozed with visitors inside: visitors removed at once (offsite), no income, population conserved (M4 edge 6).
8. No lift route to a visit facility: its window rolls still count as wanted visits, all lost, grade falls (reversible).
9. Neighbour change mid-day: new `D, L` apply from the next exposure; income uses the factor at the transaction time; no retroactive change.
10. Cinema spans 2 floors: both floor rows count for neighbours and for blocking (placement needs the second floor's slab).
11. Rent level change mid-stay or mid-visit applies to the next stay or visit; the sold apartment never reprices.
12. `neighbours.active_from_tier` 3: tier loaded below 3 with a saved tier III placement set: effects off until the award (no demotion in M4/M5).
13. Car park at capacity: `spaces` limit only the bonus (min 1), it never blocks a visit.
14. Visitor cap 400: deferred arrivals go to the next minute in uid order, counted as `deferred` (not lost).
15. Express car fills at lobby: M3 full-car rule; many sky lobby passengers wait; nothing is dropped.
16. Determinism: hash slots 8-10, ties by uid, route ties by lower shaft uid, no engine RNG; 1x versus 10x slicing identical.
17. Performance: planner layered search only on cache miss; neighbour index touched only on edits; visits O(visit facilities) once per day plus O(visitors) events; express cars tick like any car.

## 6. Tuning knobs (all in data)

Sky: `sky_lobby_every` 15, `sky_lobby_min_width` 20, cost 400 per cell, upkeep 2, `concourse_walk_mult` 3.0, `queue_counts_in_crowd_on`. Express: `speed_mult` 3, `car_capacity` 16, cost 4,000 per segment, car 14,000, upkeep 20 per
floor and 250 per car. Planner: `max_lift_legs` 3, `transfer_bias_min` 0.5. Escalator: `capacity` 20, `climb_min_floor` 1.0, `escalator_max_floors` 6, cost 20,000. Visits: the table in 3.6, `pop_ref` 1200, `pull_min` 0.3, `pull_max` 2.0,
`grade_mult`, `min_samples_visits` 20, `visitor_pop_weight` 0.25, `visitors_max_concurrent` 400, `park_bonus` 0.25, `park_ref` 120. Neighbours: matrix, weights, `dislike_cap` 3, `like_cap` 2, `nuisance_rate` 0.015,
`like_rate` 0.008, `rent_dislike_step` 0.04, `rent_like_step` 0.03, `active_from_tier` 3. Rent: level table. Upkeep growth: `growth_rate` 0.05, `growth_free_pop` 1200, `plant_pop` 4000.
**Order of tuning:** first lift hardware (stops, cars, `concourse_walk_mult`), then neighbour strengths, then stress rates, then prices. The loops' `nuisance_rate` 0.05 and baseline 5/10/20 were calibrated for the old
stress model and are replaced (0.015 and -4/0/+10) because 0.05 would give 24 stress per disliked neighbour per workday; this changes the loops table and needs the director's yes.

## 7. Pacing and the integration test

Tier III arrives per M4 (about quarter 9-11 from 1M start funds); the M5 content is built **after** the award, so nothing here changes the M4 pacing. Visit facilities should repay in about 4.5-5 quarters, offices stay the baseline; the cap on
`pull` (2.0) stops runaway visit income.

**Integration test** `tests/integration/sim/sky_tower_session_test.gd` (60-floor tower with sky lobbies; prebuilt fixture as `tier3_session_test.gd`: structure, shafts, facilities placed in one stage at quarter 0 with funds preset 40,000,000, `model.tier = 3`
and `tier_state.current = 3` set by the fixture, then the real simulation runs; tier IV is never awarded because Size < 4,000):
- Lot x 0-119; lobby floor 0 x 0-119; slab on floors 1-60 at x 16-103 (88 cells). **Sky lobbies** on floors 15, 30, 45, 60 at x 40-73 (34 cells).
- Core shaft cluster (all cells within x 44-71): even-zone locals E1 x=44, E2 x=48 (zones 0-15 and 30-45), **express** X1 x=52, X2 x=58 (floors 0-60, stops 0, 15, 30, 45, 60, 8 cars each), odd-zone locals O1 x=64, O2 x=68
  (zones 15-30 and 45-60). Locals 6 cars each; stop lists zoned (every second floor plus the sky floors) with one stair flight; the final stop lists and car counts are calibrated in A5 and frozen here.
- Floors by use (non-sky floors 1-59): offices 3 on x 16, 25, 34 and 3 on x 72, 81, 90 (6 per floor) on floors 1-19 and 32-59 except special floors; **apartments** (14 wide, 2 left, 2 right) on floors 20-25 (24 apts); **hotels** floors 26-27 (20 rooms each);
  **services** floor 28 (cleaning crew x2, security post) with a service lift column at x=104 floors 26-29; clinic floor 29 (x=16); recycling plant on floor 59 (x=16); car park on floor 1 (x=100, after offices x=72, 81, 90 on floor 1 only 2 are used).
  Sky floors: bistro x=16 and boutique x=76 on 15; event hall x=16 and cinema x=74 on 30; clinic stays on 29, bistro x=76 on 45; boutique x=16 on 60. Totals about 230 offices (1,380 workers), 48 residents, 40 rooms, 6 visit facilities; Size about 1,500.
- Run 5 quarters (20 days, 28,800 minute steps) headless at the real minute step; the test records `Time.get_ticks_msec()` and fails if the run exceeds **90 s** (expected 45-60 s); a second determinism test runs 1 quarter twice (about 20 s).

Assertions: (a) after day 4 at least 95 % of offices and apartments are occupied (all floors reachable) and the lift route from the lobby to floor 50 and to floor 22 exists with `legs <= 3` (2 expected);
(b) control run (1 day): bulldoze both express shafts, floors above the third zone become unreachable (legs 4 needed), proving the express lift is required; (c) sky lobby floors have transfers: `transfer_minutes_p90 <= 15`
for the last 2 quarters, Wait (public peaks) `<= 60 s`, `gave_up <= 2 %` of boardings, failed trips `<= 3 %`; (d) every visit facility has `V_served > 0` and ledger lines `visit_sales > 0` and `parking_fees > 0`;
(e) neighbour check: an office on floor 58 beside nothing and an office on floor 59 beside the recycling plant: `D(59) >= 2`, `rent_mult_n(59) < 1.0`, `A(59) > A(58)` in the last quarter; (f) rent: switching floors 1-10 to `high` before
quarter 2 in a second run raises `rent` income and mean A and never lowers either; (g) funds never negative, tier stays 3; (h) two runs of the 1-quarter determinism test give identical ledger, trace, `state_hash`, 1x vs 10x slicing identical.
**Risk, flagged:** local zone capacity is the unproven piece: 15 floors x 6 offices x 6 workers = 540 workers per zone arriving in a 60-minute window is about 9 persons/min against a 2-shaft zone (FL3 about 6.7/min at S = 16). The implementer
calibrates stop lists, cars (up to 8) and `concourse_walk_mult` on the first run and freezes them here; the last-resort levers are `car_capacity` and a third local shaft per zone, never stress numbers.

## 8. Data schema (defaults)

```json
// assets/data/simulation.json : additions
"lifts": {"max_lift_legs": 3, "transfer_bias_min": 0.5},
"sky": {"sky_lobby_every": 15, "sky_lobby_min_width": 20, "concourse_walk_mult": 3.0, "queue_counts_in_crowd_on": ["sky_lobby"]},
"escalator": {"capacity": 20, "climb_min_floor": 1.0, "escalator_max_floors": 6},
"visits": {"pop_ref": 1200, "pull_min": 0.3, "pull_max": 2.0, "min_samples_visits": 20, "visitor_pop_weight": 0.25, "visitors_max_concurrent": 400,
  "grade_mult": {"green": 1.0, "amber": 0.85, "grey": 0.95, "red": 0.5}, "park_bonus": 0.25, "park_ref": 120, "hash_slots": {"count": 8, "jitter": 9}},
"upkeep_growth": {"growth_rate": 0.05, "growth_free_pop": 1200, "plant_pop": 4000, "recycling_cut_max": 0.5}
```
```json
// assets/data/rent_levels.json
{"levels": {"low": {"income": 0.75, "start_stress": -4, "demand": 1.15}, "normal": {"income": 1.0, "start_stress": 0, "demand": 1.0}, "high": {"income": 1.3, "start_stress": 10, "demand": 0.8}}}
```
```json
// assets/data/neighbours.json
{"active_from_tier": 3, "dislike_cap": 3, "like_cap": 2, "nuisance_rate": 0.015, "like_rate": 0.008, "rent_dislike_step": 0.04, "rent_like_step": 0.03,
 "weights": {"same_floor_near": [12, 1.0], "same_floor_far": [30, 0.5], "adjacent_overlap": 0.75, "adjacent_near": [12, 0.35], "two_floors_overlap": 0.25},
 "groups": {"office": "office", "apartment": "apartment", "hotel_single": "hotel", "hotel_double": "hotel", "hotel_penthouse": "hotel"},
 "matrix": {"office": {"apartment": -1, "hotel": -1, "snack_bar": -1, "bistro": -2, "boutique": -1, "event_hall": -2, "cinema": -2, "clinic": 1, "recycling_plant": -2, "car_park": -1, "security_post": 1}}}
```
```json
// assets/data/facilities.json : new entries (tier 3 unless noted; the other rows of 3.6 abbreviate identical fields)
{"id": "sky_lobby", "kind": "structure", "tab": "structure", "tier": 3, "width": 1, "floors_tall": 1, "cost": 400, "floors": "sky", "sim": {"upkeep_per_cell_per_quarter": 2}},
{"id": "express_lift", "kind": "shaft", "tab": "transport", "tier": 3, "width": 6, "floors_tall": 1, "floors_min": 15, "floors_max": 100, "cost": 4000, "floors": "any",
 "sim": {"cars_min": 1, "cars_max": 8, "car_cost": 14000, "speed_mult": 3.0, "car_capacity": 16, "stop_floor_kind": ["lobby", "sky_lobby"],
  "upkeep_per_floor_per_quarter": 20, "upkeep_per_car_per_quarter": 250}},
{"id": "escalator", "tab": "transport", "tier": 1, "width": 6, "floors_tall": 2, "cost": 20000, "sim": {"upkeep_per_quarter": 500}},
{"id": "bistro", "tab": "visitors", "width": 20, "floors_tall": 1, "cost": 24000, "sim": {"group": "bistro", "seats": 40, "dwell_min": 50, "price_per_visit": 36, "relief": 10, "v_day": 40,
  "weekend_mult": 1.2, "windows": [{"from": 690, "to": 840, "weight": 0.45}, {"from": 1050, "to": 1290, "weight": 0.55}], "upkeep_per_quarter": 1200, "rent_levels": true}},
{"id": "cinema", "width": 30, "floors_tall": 2, "cost": 70000, "sim": {"seats": 120, "dwell_min": 110, "price_per_visit": 25, "v_day": 150}},
{"id": "car_park", "width": 14, "cost": 40000, "sim": {"group": "car_park", "spaces": 60, "fee_per_visit": 12, "upkeep_per_quarter": 800}},
{"id": "recycling_plant", "width": 24, "cost": 70000, "sim": {"group": "recycling_plant", "upkeep_per_quarter": 3000}}
```
(Ledger: income lines `visit_sales`, `parking_fees`; upkeep classes `retail` (bistro, boutique, event hall, cinema), `civic` (clinic, recycling, car park), `transport` now includes express, escalator, sky lobby.
`content_types` adds bistro, boutique, event_hall, cinema, clinic. Comments are for this spec only; JSON carries none. The implementer writes all fields.)

## 9. Acceptance criteria and unit tests

Location `tests/unit/sim/` (gdUnit4, deterministic, fixtures from dictionaries). A1-A5 each list their files; one part writes its tests before code.

| Test file | Cases |
|---|---|
| `sky_lobby_rules_test.gd` | Floors 15/30 accepted, 14/16 `BAD_FLOOR`; width 19 `TOO_NARROW`, 20 ok; slab conversion refunds slab; cost 400 per cell; `sky_lobby_active` needs a serving shaft; bulldoze under a stop removes the stop and aborts riders |
| `sky_lobby_crowd_test.gd` | Queued persons count in the sky floor bucket only; excess 34 example; narrow versus wide concourse; concourse mult 3.0 on sky floors only |
| `planner_transfer_test.gd` | Express plus local route to floor 50 has 2 legs and T = 23.7 (FP1 example); `max_lift_legs` 1 gives unreachable, 3 allows 3 legs, 4-leg shaft-only tower unreachable; fewer legs wins ties; cache invalid on `version`; transfer on sky floor uses faster walk; alternatives keep two first shafts |
| `express_lift_test.gd` | Stop valid only on lobby or sky lobby cells; first or last invalid blocks use; FX1 numbers (RT 360, W 30, R 95); cars cross 3 floors per step; capacity 16 boards; segment merge to 100; `TOO_TALL` at 101; cost 4,000 per segment plus 14,000 per car |
| `escalator_test.gd` | 6 floors reachable, 7 not; stairs 4 plus escalator 6 reaches floor 10; FE1 flow 10 versus 1; 21st person waits one slot; climb 6 min; bulldoze aborts trips |
| `visits_facility_test.gd` | FV1 example 43 -> 19 + 24, cap_w holds, weekend mult, pull clamp 0.3 and 2.0, grade multiplier from previous quarter, rent level demand, car park mult and fee 103, deterministic hash slots 8 and 9 |
| `visitor_trip_test.gd` | Arrival at jitter minute, dwell and income at end of dwell, failed trip lost with no income, stress 100 leaves unserved, relief applied once, cap 400 defers, bulldoze removes visitors, population conserved, visitors weight 0.25 in census |
| `visits_eval_test.gd` | Score with relief, grey under 20 samples, red twice does not vacate, grade lowers demand, Content denominator includes the five visit types, Car Park and Recycling not rated |
| `neighbour_matrix_test.gd` | Matrix loads, asymmetric office versus snack bar, FN1 weights at 12/13/30/31 cells and floors 0/1/2, D and L caps, 2-floor cinema nearest row, `active_from_tier` 3 (off at tier 2, on at tier 3), `neighbour_dislikes(uid)` order |
| `neighbour_effects_test.gd` | FN2 worked example: D = 2.5, L = 0.5, dS 16.1, rent 0.915, sale 38,430; clamp bounds 0.88 and 1.06; exposure cap 480; stress tag `neighbour`; incremental index equals full rebuild; bulldoze updates neighbours |
| `rent_levels_test.gd` | Level table, income 6,695 at high with L = 1, start stress -4/0/+10 clamped at 0, lease-up and demand mult, apartment sold flag unaffected by later change, `econ_version` bump without re-plan, undo cleared, monotonic income and A (rent versus stress), score 69.2 example |
| `upkeep_growth_test.gd` | FU1 1.19 and 1.114 examples; 1.0 at Size <= 1,200; plant not scaled itself; unreachable plant does not count |
| `sky_ledger_test.gd` | Lines `visit_sales`, `parking_fees`, upkeep classes retail, civic, transport sum to net; M4 ledger tests still pass |
| `sky_determinism_test.gd` | Same ledger, route set and `state_hash` twice; 1x versus 10x slicing identical |

Integration `tests/integration/sim/sky_tower_session_test.gd` as section 7. Acceptance: all pass in CI, the M4 `tier3_session_test.gd` baselines are unchanged (neighbours inactive below tier III), a 1,500-person tower with 60 floors holds
60 fps at 10x, no sky, express, visit, neighbour or rent number exists outside the data files.

## 10. UI list (Part B; mockups to be added by ux-designer if missing)

- **B1 Build bar**: tabs Transport (express, escalator), Visitors (bistro, boutique, event hall, cinema, clinic, car park, recycling plant), Structure (sky lobby); locked items show "Tier III". **Sky lobby**: drag run only on valid sky floors, the floor
  rows 15, 30, 45 are highlighted in the tower margin, width counter with "min 20", conversion cost shown. **Express** ghost: 6 wide, valid stop cells (lobby cells) marked, invalid ends flagged. Room ghosts show the fixed footprint (GDD 4); the **ghost neighbour hint**
  shows coloured links (green likes, red dislikes) to the facilities that would change, with predicted `D, L` and `rent_mult_n`.
- **B2 Inspector** (right dock): **rent level control** (Low / Normal / High segmented, with predicted income and stress change from FR1); likes and dislikes lists naming offenders (`neighbour_dislikes`); visit facilities show wanted, served, lost, gave up,
  last grade, today's windows; sky lobby shows comfort capacity, current crowd and transfer counts; express shows stops and FX1 aid. **Neighbour overlay** toggle (loops 1.2): floors tinted by `D - L`; colour-blind palette as lift overlay.
- Problem feed lines: "Sky lobby unserved", "Express: no stop at an end", "Visit lost: no route to bistro", "Neighbour: office beside recycling plant", "Rent high: stress rising".
- Top bar and Tower report: unchanged except visitor row now non-zero. Final art is out of scope; placeholder rectangles and tinted sprites.

## 11. Evidence screenshots (`production/qa/evidence/`) and decisions for sign-off [D]

Screenshots: sky lobby drag placement on floor 15; express shaft with valid and invalid stop cells; a sky lobby with a transfer queue and crowd; route to floor 50 shown in the inspector; escalator chain; each visit facility with visitors; ghost neighbour hint;
neighbour overlay; rent level control with prediction; the 60-floor tower frame from the integration run (zoomed out) and its lift overlay.

Decisions needed (recommended option first):
1. Sky floors every 15 floors from 15, min run 20, **recommended**; alternative every 10 (more transfers, more cost).
2. `max_lift_legs` 3 (M3 had 2) **recommended**; alternative 2 (express plus local only, forbids local chains).
3. Concourse walk x3 on sky floors only **recommended**; alternatives x1 (transfer walk dominates) or x2.
4. Express rule: stops on lobby and sky lobby cells only, 3x speed, capacity 16, 4,000 per segment and 14,000 per car (placeholders for the pacing playtest).
5. Escalator stays tier I as in GDD 4 (**recommended**) with independent budgets stairs 4 and escalator 6; alternatives tier II or III gating, or one shared budget.
6. Neighbours active only from tier III so M2-M4 baselines hold **recommended**; alternative tier I (offices beside snack bars would turn red in M4 towers, re-baseline the M4 integration test).
7. Replace the loops' neighbour rate 0.05 and rent baseline 5/10/20 by 0.015 (+0.008 likes) and -4/0/+10 so normal rent is neutral **recommended**; alternative keep the loops values (gives about 24 stress per disliked neighbour per workday).
8. Rent income multipliers 0.75/1.00/1.30 with demand 1.15/1.00/0.80 and stress -4/0/+10; these make high rent profitable only while its grade holds.
9. Visitors count 0.25 in Population (tier IV Size and Mix will see them) **recommended**; alternative 0 (visitors never help tiers) or 1.0 (shops grow Size fast).
10. External visitors only in M5; residents and workers using shops stay as snack bar lunch (M2); resident evening visits are an option for M6.
11. Visit facility numbers in 3.6 aim at about 4.5-5 quarters payback, clinic and car park are services; calibrated in A5.
12. New mechanic FU1 (upkeep growth above 1,200 reduced by Recycling Plant) from GDD 8: accept at the proposed small values or defer to M6.
13. Registry candidates (need a yes): `sky_lobby_every`, `max_lift_legs` (now 3), `concourse_walk_mult`, `escalator_max_floors`, `rent_level` table, formulas `neighbour_weight`, `rent_mult_n`.
