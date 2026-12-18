# Quick Spec: M3 Lifts

> Status: draft for director review. Owner: systems-designer. Scope: roadmap row 3 (standard lifts, cars,
> stops, waiting, dispatch, lift editor, lift overlay). Done when: a 25-floor tower runs with lifts and
> tuning stops visibly fixes queues. GDD sections 4, 6, 7 and 11 win on any conflict; M2 spec
> (`m2-people-and-time.md`) is extended, not replaced. Every number is a **default in data**.
> Express, service and sky-lobby lifts, hotel guests and visitors are out of scope (M4, M5).
> Open decisions for the director are marked **[D]** and collected in section 9.

## 1. Overview

A **shaft** is a vertical run of lift segments (4 cells wide, 2-30 floors tall) holding 1-8 **cars**. Each car is a small
integer state machine ticked in **sub-steps of 5 game seconds** (12 per game minute) and only while its
shaft is *active* (someone waiting, a car moving, or a car heading home), so an idle shaft costs nothing.
People are not simulated while riding: a rider is an integer in the car's list. Walking to the shaft and from
it stays analytic as in M2. The route planner gets lift edges into the same floor graph; routes stay cached per
`TowerModel.version`. Results depend only on the step counter and uids, never on speed or frame rate.

## 2. Data layout

- `assets/data/simulation.json`: new `"lifts"` section (section 8). Time blocks and peak modes live here.
- `assets/data/facilities.json`: new entry `lift` (`kind: "shaft"`, `tab: "transport"`, width 4, `floors_tall` 1 (one segment),
  `floors_min` 2, `floors_max` 30, `cost` **per segment**, plus a `sim` object). `width: 4` is in cells, the same unit as
  office 9 and stairs 6, so GDD "4 m" = 4 cells.
- Per-shaft editor state is stored on the placement as a `config` dictionary (saved with the tower, see 3.5).

## 3. Detailed rules

### 3.1 Shaft build rules (GDD 4: shafts are built per floor served, never resized)
- A lift is placed as one **fixed segment**, 4 cells x 1 floor, one click per floor (no drag sizing). Segments in
  the same column (same `x`) on vertically adjacent floors form **one shaft**: placing a segment next to a shaft
  extends it, placing between two shafts merges them (cars add up, capped at 8, excess refunded at full price;
  stops, depart wait and modes come from the lower shaft). Bulldozing a middle segment **splits** the shaft: the
  lower part keeps the uid, the upper gets a new one, cars are shared out (lower gets the odd car; a one-car
  split gives the upper part a free car, known gap), stops are cut at the break. Undo of a placement restores
  both shafts exactly. Config edits clear the undo history (M1 rule).
- Total height 2-30 floors: a merge or extension that would exceed 30 fails with `TOO_TALL`. A single lone
  segment is allowed but is **not usable** (no cars run, no routes) until a second segment joins it.
- Support: each segment needs a structure cell under all 4 columns and no other facility there (same check as
  stairs, per segment). Failure reasons reuse `NO_FUNDS`, `OCCUPIED`, `NO_FLOOR`/`NO_SUPPORT`, plus `TOO_TALL`.
- Cost = `cost_per_segment` per placed segment, plus one car (`car_cost`) when the segment starts a new shaft
  (a lone segment owns its car). Extending or merging costs only the segment; extra cars cost `car_cost` each.
  Bulldoze refunds 50 percent of the segment, plus its cars when it is the last segment of a shaft.
- Stops default to every segment floor (a new segment becomes a stop); the stop list is an editable subset and
  its lowest and highest floors always stay stops. A reshape (merge, split, extend) rebuilds the shaft in the
  simulation: riders and queued people abort as in 4.3 below.
- Anchor = `cell.x + 2.0` (people enter and leave at the shaft centre). Floors 0 to any floor are allowed.
- Walking may pass over the shaft cells (cutaway), as for every facility.

### 3.2 Shaft config (the lift editor data)

| Key | Type | Default | Range | Meaning |
|---|---|---|---|---|
| `cars` | int | 1 | 1-8 | Cars in the shaft |
| `stops` | sorted int[] | all floors | >= 2 entries, within the shaft | Floors where doors open. Lowest and highest shaft floor are always stops |
| `depart_wait_s` | int | 10 | 0-60, step 5 | Doors stay open this long after the last boarder before closing |
| `modes` | map block -> mode | see 3.4 | `normal`/`up_peak`/`down_peak` | Mode per time block |

`car_capacity` is a facility constant (10 persons), not a per-shaft setting. All times are stored in seconds
and converted to steps by `ceil(s / step_seconds)`.

### 3.3 Car state machine
Steps are numbered `t = minute * 12 + k`, `k` in 0-11. A car has `floor` (int), `dir` in {up, down, none},
`state`, `timer` (int steps) and `riders` (list of person uids with destination stop). States:
`IDLE`, `MOVING` (timer counts `floor_steps` per floor), `DOORS_OPENING`, `LOADING`, `DOORS_CLOSING`, `RETIRING` flag.

Per active shaft, per step, cars are ticked in car-index order:
1. **IDLE**: if a hall call is pending and this car is chosen by dispatch (3.4), set the target and go `MOVING`;
   if the mode has a home floor and the car is not there, go `MOVING` toward it; else stay.
2. **MOVING**: `timer += 1`; after `floor_steps` the car is on the next floor. It **stops** there if the floor
   is a stop and (a rider's destination is this floor, or a hall call for the car's `dir` exists here and the car
   is not full, or it is the target). Otherwise it continues. At the last needed floor in `dir` it reverses
   (collective / SCAN): continue while any rider destination or hall call lies ahead, else turn toward the
   nearest call, else `IDLE`.
3. **DOORS_OPENING** (`door_steps`) then **LOADING**: each step first alights up to `alight_per_step` riders
   whose destination is here, then boards up to `board_per_step` from the head of the queue
   `(shaft, floor, dir)`. Each boarding resets `dwell`. If the car is full, or both queues and riders are empty
   of work, it goes straight to closing; otherwise it closes when `dwell >= depart_wait_steps`.
4. **DOORS_CLOSING** (`door_steps`), then `MOVING` or `IDLE`. A call for the same floor arriving during closing
   is served after the next full cycle (doors never reopen mid-close, keeps the machine small).
5. Boarding direction: a car with no riders takes the direction of its first boarder. A car committed to `dir`
   only boards queue `dir`. A person whose route needs the opposite way presses the other button.

A **hall call** is `(shaft, floor, dir)` and exists exactly while that queue is non-empty (no separate state
to desync). Queue = FIFO ring of uids; a person who gives up leaves a tombstone skipped on pop.

### 3.4 Dispatch and modes
Dispatch is visible and uses no scoring beyond distance. Each step, for each hall call `(f, d)` that no car is
already committed to serve (a car is *committed* if it is moving in direction `d` with `f` ahead of it and not
full, or it is the current target of another idle car):
1. **Nearest car already moving the right way**: minimal `|car.floor - f|` among cars with `dir == d` and `f` ahead
   (a car with doors open at `f` and `dir == d` has distance 0).
2. Else **nearest idle car**: minimal `|car.floor - f|`.
3. Else the call waits and is re-evaluated next step.
Ties go to the lowest car index. Calls are visited in floor order, up before down.

Time blocks (data): `weekday_morning` [360, 600), `weekday_midday` [600, 960), `weekday_evening` [960, 1140),
`weekday_night` [1140, 360 next day), `weekend` (all of the weekend day). A mode change applies at the next step
after the block boundary; cars mid-trip finish the current stop first.

| Mode | Idle cars | Behaviour |
|---|---|---|
| `normal` | stay where they are | 3.3 and the dispatch above |
| `up_peak` | park at the **lowest** stop, doors open | Cars 1..N-1: load at the lowest stop, wait `peak_depart_wait_s` (20 s) or until full, then serve riders upward; after the last rider alights they return to the lowest stop **non-stop** (ignore down calls). Car 0 runs `normal` as the sweeper, so down calls are still served |
| `down_peak` | park at the **highest** stop | Mirror: cars 1..N-1 go up empty and non-stop to the highest stop that has a down call (else the highest stop), then sweep down loading, ignoring up calls. Car 0 normal |

A shaft with one car always behaves as `normal` (the sweeper is the only car). Defaults: morning `up_peak`,
evening `down_peak`, others `normal` **[D]**.

### 3.5 Routing (extends M2 F1, PathPlanner stays edge-based)
- Per shaft the planner adds one hub node `(shaft)`: **enter** edge from each stop floor `a` (cost = walk to the
  anchor + `W_est`) and **exit** edge to each stop floor `b` (cost = `R_est(a, b)`), so edges grow as 2S not S^2.
  Shafts with 0 cars or fewer than 2 live stops add no edges.
- The planner minimises `T` as in M2. Stairs are chosen when `stair_floors <= 4` and cheaper; lifts have no
  floor limit. At most `max_lift_legs` (2) lift legs per trip, so shaft-to-shaft transfers work **[D]**.
- A floor without a stop is not a lift exit: the planner can use a stop 1-4 floors away plus stairs.
- Routes are cached per `(origin floor, origin x, dest uid)` and invalidated by `TowerModel.version`. The cache
  keeps up to `route_alternatives` (2) routes with different first shafts; at trip start the person picks the
  lower `T_live = T + queue_len(first stop) / car_capacity * RT_min / cars` (integer math on the live queue),
  ties by lower shaft uid. This spreads load across parallel shafts without re-planning each tick.
- A lift trip is a list of legs. Walk legs are analytic; a lift leg is event-driven: arrival at the anchor at step
  `t_arr = ceil(minute*12 + walk_steps)` joins the queue; boarding and alighting are step events; alighting
  starts the next walk leg at that step. Events within one step are processed in `(step, uid)` order.
- Move-in reachability (M2 3.3) uses the same planner, so floors 5+ become reachable through lifts.

### 3.6 Queues, giving up, overlay stats
- Queue length is unbounded in logic; the view draws at most `queue_draw_max` (12) figures plus a "+N" label.
- A person waiting more than `lift_giveup_minutes` (30) leaves the queue; the trip fails (M2 F2, `F = 1`).
- Each boarding records `wait_steps = board_step - join_step` into a ring of `overlay_bins` (12) bins of
  `overlay_bin_minutes` (5): per `(shaft, floor)` `sum_wait_steps` and `count`. Bins older than 60 game minutes are
  dropped, so the overlay always shows the last hour.
- **Overlay colour** per floor: count-weighted mean wait over all shafts stopping there, in seconds:
  grey (no boardings), green `< 30`, yellow `< 60`, orange `< 120`, red otherwise (`overlay_wait_s`).
  Colour-blind palette from options replaces hue with the same four lightness steps plus hatching.
- `lift_wait_peak_avg_s` (mean wait of boardings during `weekday_morning` and `weekday_evening`, quarter to date)
  is exposed for the tier "Wait" requirement (M4).

## 4. Formulas

### FL1 Planning estimates (static, so route caches stay valid)
`t_stop = 2*door_s + depart_wait_s`; `RT = 2*H*floor_s + 2*K*t_stop` with `K = min(S-1, 1 + wait_stop_frac*(S-2))` expected stops per one-way trip (`wait_stop_frac` optional, default 1 = every stop; shipping data 0.22, tuned so the estimate is 1.05-1.35x the measured lunch wait, measured 1.5-6 stops per 14-stop leg); `W_est = RT / (2*N)`;
`R_est(a,b) = |a-b|*floor_s + n_mid(a,b) * t_stop * stop_prob`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| floor_s | float | default 5 | Seconds per floor of travel (`floor_steps * 5`) |
| door_s | float | default 5 | Seconds to open or to close (`door_steps * 5`) |
| depart_wait_s | float | 0-60 | Shaft config |
| H | int | 1-29 | Floors between lowest and highest stop |
| S | int | 2-30 | Number of stops |
| N | int | 1-8 | Cars in the shaft |
| n_mid | int | 0-28 | Stops strictly between a and b |
| stop_prob | float | default 0.5 | Chance a car stops at a given intermediate stop |
| RT | float | > 0 s | Estimated round trip of one car |
| W_est | float | > 0 s | Mean wait at a stop = half the headway `RT/N` |
| R_est | float | >= 0 s | Estimated ride time |

Output is unbounded above but finite (max `RT` = 2*29*5 + 2*29*20 = 1450 s). Worked example, 25 floors
(0-24), N = 4, defaults: all 25 stops: `RT = 240 + 960 = 1200 s`, headway 300 s, `W_est = 150 s`. Stops on 0 and
even floors only (S = 13): `RT = 240 + 480 = 720 s`, headway 180, `W_est = 90 s`. Same with N = 6: headway 120,
`W_est = 60 s`. `R_est(0,12)` with all stops = `60 + 11*20*0.5 = 170 s`.

### FL2 Stress (extends M2 F2)
`dS = wait_rate*W_o + lift_wait_rate*W_l + long_rate*max(0, T-trip_comfort) + crowd_rate*C + ride_rate*R*(1 + ride_crowd_mult*max(0, L - car_comfort)/(1 - car_comfort)) + unreachable_stress*F`

| Symbol | Type | Range | Description |
|---|---|---|---|
| W_o | float | 0-30 | Minutes waited for stairs and seats (M2 W) |
| W_l | float | 0-30 | Minutes waited in lift queues (measured, not estimated) |
| lift_wait_rate | float | default 2.0 | Stress per lift-wait minute (above `wait_rate` 1.5: queues are the puzzle) |
| R | float | 0-20 | Minutes inside cars |
| ride_rate | float | default 0.3 | Stress per ride minute |
| L | float | 0-1 | Car load fraction `riders / car_capacity` when the person boarded (after boarding) |
| car_comfort | float | default 0.75 | Load below which a car is not crowded |
| ride_crowd_mult | float | default 1.0 | Extra ride-stress multiplier at a full car |

`T` now includes lift wait and ride: `T = walk + climb + W_o + W_l + R`. Output >= 0, clamped 0-100 after
applying at trip end. Worked example (section 3.5 route, lobby to floor 12): `W_l = 2.5`, `R = 2.83`, `T = 8 + 2.5 + 2.83 + 5.5 = 18.83`
(below comfort), `L = 0.6`: `dS = 2.0*2.5 + 0 + 0.3*2.83*1 = 5.85`. Same trip in a full car: factor
`1 + 1.0*(1-0.75)/0.25 = 2`, `dS = 5 + 1.70 = 6.70`. A 20-minute lift wait costs 40 stress, near the 60 flat penalty of failing.

### FL3 Capacity design aid (shown in the editor, never used by the sim)
`throughput_per_min = N * car_capacity * fill / (RT/60)`, `fill` default 0.7. Example: N = 4, 10, RT 1200 s:
`4*10*0.7/20 = 1.4` persons per minute; with S = 13 (RT 720): `2.33`. This explains why the test tower queues.

### FL4 Overlay value
`avg_wait_s(floor) = (sum over shafts of sum_wait_steps * 5) / (sum over shafts of count)`; undefined (grey) when count = 0.

## 5. Edge cases

1. **Add a car**: appears `IDLE` at the lowest stop at once, cost charged. **Remove a car**: if idle and empty it goes
   at once; otherwise it is flagged `RETIRING`: no new boarders, it delivers its riders at their stops, then goes
   (50 percent refund, M1 ratio). Nobody is ejected mid-shaft **[D]**.
2. **Remove a stop**: its queue is re-planned from where each person stands (route cache invalid); no route means
   failed trip (`F = 1`, offsite). Riders whose destination vanished get the next stop in the travel direction
   (or the nearest if none ahead), alight there and re-plan. Adding a stop only changes future routes.
   Lowest/highest shaft floors cannot be removed from the stop list.
3. **Bulldoze the shaft** (or undo its placement): all riders and queued people abort (M2 edge case 1: offsite,
   `F = 1`), cars vanish, refund as M1. Bulldozing floor cells under a shaft floor follows the existing support
   rule; if allowed, that floor's stop is treated as removed.
4. **Full car**: queue head is skipped for that car and the call stays, so dispatch sends another car. No
   overtaking inside a queue (FIFO).
5. **Nobody can reach**: shaft without cars, with under two live stops, or whose stop floors are unreachable from
   the lobby adds no routes; offices behind it stay vacant ("No tenants: unreachable") as in M2.
6. **Mode switch while loading**: cars finish the open-door cycle, then act under the new mode; riders are always
   delivered.
7. **Arrival during door closing**: person waits for the next cycle; the same-step ordering is `(step, uid)`.
8. **Single stop pair, one car**: works as a shuttle; `H >= 1` keeps `RT > 0`.
9. **Zero depart wait**: car leaves as soon as nobody boards in a step; allowed.
10. **Speed change/pause**: sub-steps are nested inside whole-minute steps; pause stops them; outcomes identical
    across speeds (tested).
11. **Overnight**: block `weekday_night` wraps midnight; mode lookup uses `minute_of_day` and day type.
12. **Determinism**: no engine RNG; schedule jitter keeps M2 integer hash; ties by lowest car index, then uid.
13. **Performance**: per step cost is O(active cars) plus O(1) per boarding or alighting; idle shafts are skipped.
    Planner runs only on cache miss. Target 10k people (about 150 busy cars) at 10x = 1440 steps per real second
    well under 1 ms per step.

## 6. Tuning knobs (all in data)

`step_seconds` 5 (fixed; changing it needs a test re-baseline), `floor_steps` 1 (5 s per floor, 3-8 s feels right),
`door_steps` 1, `board_per_step` 2, `alight_per_step` 3, `car_capacity` 10 (6-20), `depart_wait_s` 10 (shaft),
`peak_depart_wait_s` 20, `stop_prob` 0.5, `max_lift_legs` 2, `route_alternatives` 2, `lift_giveup_minutes` 30,
`lift_wait_rate` 2.0, `ride_rate` 0.3, `car_comfort` 0.75, `ride_crowd_mult` 1.0, overlay thresholds
`[30, 60, 120]`, block boundaries and default modes. Money: `cost_per_floor` 2500, `car_cost` 8000, upkeep
`15` per shaft floor and `150` per car per quarter (25-floor shaft with 4 cars: 94,500 and about 975 per quarter).
Tune stress rates before capacity; tune capacity before speed. Pacing risk (M2 note stands): walk speed 1 cell/min
makes the walk to the shaft dominate short trips, so shaft position is a real choice, which is intended **[D]**.

## 7. Dependencies

- `TowerModel`: shaft placements (merged segment runs, variable `floors_tall`) with `config`; `version` bump on every config edit.
- `FacilityCatalog`: `kind: "shaft"`, `floors_min/max`, per-floor cost. `SimConfig`: new `lifts` section.
- M2 `PathPlanner`, stress model, evaluation, settlement (lift upkeep joins the ledger) and the person
  timeline (lift legs are event legs).
- View/UI: shaft art, car sprites interpolated from `(floor, timer)`, queue figures, lift overlay toggle, lift
  editor window and right-dock info panel (mockup `design/ui/mockups/src/06-lift-inspector.html` already shows
  cars, mode and wait; this spec supplies the stops and depart-wait fields it lacks). Inspector counters:
  `avg_wait_s`, `boardings`, `gave_up`, `full_skips`.
- Registry candidates (need a yes): `step_seconds`, `car_capacity`, `lift_giveup_minutes`, `max_lift_legs`.

## 8. Data schema (defaults)

```json
// assets/data/simulation.json : new "lifts" section
"lifts": {
  "step_seconds": 5, "floor_steps": 1, "door_steps": 1, "board_per_step": 2, "alight_per_step": 3,
  "car_capacity": 10, "default_depart_wait_s": 10, "peak_depart_wait_s": 20, "stop_prob": 0.5,
  "max_lift_legs": 2, "route_alternatives": 2, "lift_giveup_minutes": 30,
  "stress": {"lift_wait_rate": 2.0, "ride_rate": 0.3, "car_comfort": 0.75, "ride_crowd_mult": 1.0},
  "overlay": {"bin_minutes": 5, "bins": 12, "wait_s": [30, 60, 120], "queue_draw_max": 12},
  "blocks": [
    {"id": "weekday_morning", "day": "weekday", "from": 360, "to": 600, "mode": "up_peak"},
    {"id": "weekday_midday",  "day": "weekday", "from": 600, "to": 960, "mode": "normal"},
    {"id": "weekday_evening", "day": "weekday", "from": 960, "to": 1140, "mode": "down_peak"},
    {"id": "weekday_night",   "day": "weekday", "from": 1140, "to": 360, "mode": "normal"},
    {"id": "weekend",         "day": "weekend", "from": 0, "to": 1440, "mode": "normal"}
  ]
}
```
```json
// assets/data/facilities.json : new entry
{"id": "lift", "name": "Lift", "kind": "shaft", "tab": "transport", "tier": 1, "width": 4,
 "floors_tall": 2, "floors_min": 2, "floors_max": 30, "cost": 2500, "floors": "any", "color": "#8A8FA3",
 "sim": {"cars_min": 1, "cars_max": 8, "car_cost": 8000, "upkeep_per_floor_per_quarter": 15, "upkeep_per_car_per_quarter": 150}}
```
(`cost` is per shaft floor for `kind: "shaft"`. Comments are for this spec only; JSON carries none.)

## 9. Open decisions for the director [D]

1. Shaft height is chosen by dragging (2-30) with a per-floor price (recommended) vs fixed-height pieces stacked.
2. Cars tick in 5-second sub-steps (recommended: visible, smooth, still cheap) vs whole minutes (cars too coarse to look right).
3. Car removal retires the car after it delivers riders (recommended) vs ejecting riders at the next stop.
4. Peak modes keep car 0 as a normal sweeper (recommended, prevents stranded opposite-direction calls) vs pure peak cars.
5. Defaults: morning up-peak, evening down-peak; lift wait stress 2.0 vs stairs 1.5; give-up at 30 minutes.
6. Shaft-to-shaft transfers allowed already in M3 (`max_lift_legs` 2) although sky lobbies are M5; set 1 to forbid.
7. No shaft resize in M3 (bulldoze and rebuild). Costs (2500 per floor, 8000 per car) are placeholders for the pacing playtest.
8. Slow walking (1 cell/min) makes shaft position matter; accept, or raise `walk_speed` for lobby walks only.

## 10. Acceptance criteria and unit tests

Location `tests/unit/sim/` (gdUnit4, deterministic, fixtures from dictionaries):

| Test file | Cases |
|---|---|
| `test_lift_config.gd` | Defaults load; blocks cover 24 h weekday and the weekend with no gap or overlap; invalid `stops`/`cars` rejected; seconds to steps by ceil |
| `test_lift_shaft_rules.gd` | 2 and 30 floors accepted, 1 and 31 rejected; support needed on every floor; occupied cell rejected; cost = floors*2500 + cars*8000; anchor x+2.0; new shaft has 1 car, all stops |
| `test_lift_car.gd` | One car 0 to 5, no other calls: arrival, door and dwell step counts exact; stops only at stops; full car leaves without waiting; `depart_wait_s` 0 and 60; reverse at last call; board 2 and alight 3 per step; retiring car delivers then goes |
| `test_lift_dispatch.gd` | Moving car with call ahead beats nearer idle car; nearest idle chosen; tie to lowest index; call behind a moving car goes to another; call re-evaluated when all busy |
| `test_lift_modes.gd` | Block lookup incl. midnight wrap and weekend; up-peak parks at lowest, loads until full or 20 s, returns non-stop; down-peak mirror; car 0 stays normal; single car equals normal |
| `test_lift_queue.gd` | FIFO order; opposite-direction queues separate; give-up tombstone at 30 min; call exists iff queue non-empty; draw cap does not change logic |
| `test_lift_planner.gd` | FL1 examples (150, 90, 60 s; R_est 170); floor 5+ reachable via lift; stairs chosen for 2 floors, lift for 6; non-stop floor uses nearby stop plus stairs; 0 cars adds no edges; two-shaft transfer within `max_lift_legs`; cache invalid on `version`; alternatives pick the shorter live queue |
| `test_lift_stress.gd` | FL2 examples 5.85 and 6.70; terms separately; lift wait uses 2.0 not 1.5; `T` includes wait and ride; clamp 100 |
| `test_lift_edits.gd` | Add car at lowest stop; remove car idle vs loaded; remove stop re-plans queue and re-targets riders; bulldoze shaft aborts riders and queue with `F = 1`; nobody lost or duplicated (population conserved) |
| `test_lift_overlay.gd` | Bin expiry after 60 min; count-weighted mean across two shafts; thresholds 30/60/120 colour; grey when empty; `lift_wait_peak_avg_s` counts only peak blocks |
| `test_lift_determinism.gd` | Same hash and ledger twice; 1x vs 10x slicing identical; step order independent of insertion order |

Integration `tests/integration/sim/test_lift_tuning.gd` (25 floors 0-24, headless, 3 weekdays plus the weekend day):
lobby 60 wide, one Office Suite on each of floors 1-24 (144 workers), a snack bar on floor 12, a 4-wide shaft at
x = 30. **Baseline**: 2 cars, all 25 stops, depart wait 10 s, `normal` always. **Tuned**: 4 cars, stops on floor 0 and even
floors (odd floors reached by 1 stair flight), `up_peak` in the morning, `down_peak` in the evening. Assertions:
(a) each run twice gives an identical ledger and mean wait; (b) different step slicing gives identical results;
(c) `tuned.mean_wait_s <= 0.6 * baseline.mean_wait_s` (ratio calibrated on the first green run, then frozen);
(d) tuned `gave_up` <= baseline `gave_up`; (e) the overlay's worst floor is orange or red in baseline and not red in tuned; (f) every office is reachable
(floors 5+ vacant without the shaft in a control run).

Playtest-gate evidence in `production/qa/evidence/`: screenshots of a queue at a shaft, the lift overlay baseline vs
tuned, the lift editor window, cars at a stop with open doors, and an up-peak lobby.

Acceptance: all tests pass in CI; 25-floor tower with about 150 people and 4 cars holds 60 fps at 10x; no lift number
exists outside `simulation.json` and `facilities.json`.
