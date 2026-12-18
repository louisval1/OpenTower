# Quick Spec: Two-Clock Pace (movement pace and calendar rate)

Status: PROPOSED. technical-director, 2026-12-18. Supersedes the clock parts of
`realtime-pace-architecture.md` (§2 "Clock", "Pacing"; risk 3). Its tick engine (R1) and fixed-point
lift motion (R2) stay and are the base of this spec.

**Director decision (Tsuda, after the 20x playtest):** at the default speed, (1) people and lifts move
at the on-screen pace they have today at 15x, and (2) one game day lasts 5 real minutes. Nothing may
teleport. "Real time at 1x" is retired.

## 1. The numbers

Today at 1x, 1 game minute = 60 real s, so 15x = **15 game s per real s**. A 5-minute day is 86,400 /
300 = **288 game s per real s** (4.8 game min/s). Ratio **k = 288 / 15 = 19.2**: every motion duration
measured in game time becomes 19.2x longer than today's data.

| Motion | On screen at default (real s) | Game time (new) | Today's data |
|---|---|---|---|
| Walk | 18.75 cells/s | 3.906 cells/game min | 75 cells/min |
| Stairs climb | 1.0 s/floor | 4.8 game min/floor | 0.25 min |
| Escalator climb | 0.333 s/floor | 1.6 game min/floor | 0.0833 min |
| Lift floor (local) | 0.167 s | 48 game s | 2.5 s |
| Lift floor (express) | 0.053 s | 15.36 game s | 0.8 s |
| Door open or close | 0.267 s | 76.8 game s | 4 s |
| Board/alight, per person | 0.067 s | 19.2 game s | 1 s |
| Depart wait (normal / peak) | 0.667 / 1.333 s | 192 / 384 game s | 10 / 20 s |

Trips in game minutes: a 40-cell walk ~10 min; a 30-floor non-stop ride 24 min (+ doors 2.6 min); a
99-floor local ride 79 min; 99 floors by express ~26 min. A 30-floor local car with 12 stops has a
round trip of 38.8 real s = **186 game min** (today 9.7 min). See §6: this is the central consequence.

## 2. Architecture decision: one clock, motion derived from a pace block (option a)

**Decision.** Keep a single deterministic sim clock in game minutes, divided into ticks. Movement data
is authored as **screen seconds at the default speed** in a new `pace` block; `SimConfig` / `LiftConfig`
convert it once at load into today's game-time fields (`walk_speed`, `climb_minutes_per_floor`,
`floor_seconds`, ...) using

    G = minutes_per_day * 60 / (real_seconds_per_day / default_speed)   # game s per real s at default; 288

so `walk_speed = walk_cells_per_s * 60 / G`, `climb_minutes_per_floor = climb_s * G / 60`, lift
seconds = `screen_s * G`. All consumers (`route_planner.gd`, `stress_model.gd`, `simulation.gd`
1150/1306/1708, `lift_shaft.gd`, `lift_editor.gd`/`hud_format.round_trip_s`) keep reading the same
fields and need no change.

Why (a) and not (b) a separate physical clock:
- **Determinism and hashes.** One clock means one ordered tick sequence; `tick_slicing_test` and every
  `state_hash` golden keep working unchanged in kind (values are repinned once, in R3). Two clocks need
  a merge order between their events at every speed and frame slicing; that is a new source of
  desyncs for no visual gain.
- **Existing code.** Trip seg lists, the planner, lift queues, schedules and saves are all in game
  minutes. Under (b) every trip segment would straddle two time bases (walk in physical s, schedule in
  calendar min) and each consumer would convert. Under (a) nobody converts except the loader.
- **The director's intent is a ratio.** "Move at 15x pace in a 5-minute day" is fully expressed by
  `G`. If the day length is retuned later (say 6 min), motion keeps its on-screen pace automatically.
- (b) would only win if motion had to stay constant while the calendar is paused or scrubbed
  independently, which nobody asked for.

**Tick length: 5 game s (`step_seconds 5`, 12 ticks per game minute).** At default that is 57.6 ticks
per real s, about one per frame at 60 fps; drawing interpolates inside a tick (`sub_fraction`). A lift
moves 0.104 floor per tick (`progress_per_tick` = 1000*5/48 = 104; express 326), so cars glide, never
jump. 1 game s ticks (tpm 60) would cost 288 ticks/s at default and 4,600/s at the top speed for no
visible gain. The 12-tick calibration is the old `step_seconds 5` path, already supported by
`LiftConfig`.

Two engine changes are needed for 5 s ticks:
- **Boarding accumulator.** `board_per_step` is an integer (`floor(5 / 19.2)` -> clamped to 1, i.e.
  4x too fast). Replace it with milli-boardings like `LiftCar.progress`: `board_progress +=
  1000*step_s/board_s` (260) per tick; each 1000 boards or alights one person. Saved per car.
- **Rounding rule.** Doors and depart waits convert with `roundi`, not `ceil` (door 76.8 s -> 15
  ticks = 75 s, depart 192 s -> 38 ticks); all within 3%.

`departure_jitter_seconds` becomes a per-person tick offset inside the departure minute,
`hash(uid, minute) % ticks_per_minute`; it no longer needs to be a visual spreader (a game minute is
0.21 real s; the schedule `span` values do the spreading).

## 3. Speed ladder and HUD

Speeds stay integers (save format, `set_speed`, HUD keys). Data: `real_seconds_per_day 1200` (speed 1 =
20-minute day), `speeds [0, 1, 4, 8, 16]`, new `default_speed 4`. Labels are relative to the default.

| Key | Speed | HUD label / tooltip | Day lasts | Game min per real s | Ticks per real s | On-screen motion vs today |
|---|---|---|---|---|---|---|
| Space / 0 | 0 | Pause | - | 0 | 0 | - |
| 1 | 1 | Slow (x0.25) | 20 min | 1.2 | 14.4 | 3.75x |
| 2 | 4 | Normal (x1), default | 5 min | 4.8 | 57.6 | 15x |
| 3 | 8 | Fast (x2) | 2 min 30 s | 9.6 | 115 | 30x |
| 4 | 16 | Very fast (x4) | 75 s | 19.2 | 230 | 60x |

New games, loaded games and the tutorial start at `default_speed`. `speed_tooltip` already prints the
day length; `speed_glyph` ranks 1-4. `events.json global.auto_slow_to` becomes 4 (it is 3 today, which
is not on the current ladder either: an existing bug). An x10 "ultra" (speed 40, 30 s day, 576 ticks/s,
walkers 1.25 cells per frame, still no teleport) is **not** shipped unless the R8 bench passes at
4k people.

**Perf budget (100 floors, 4k people, ~40 shafts / 120 cars) at speed 16:** 230 ticks/s = 3.8 ticks
and 0.32 minute-works per frame at 60 fps. Keep `frame_budget_ms 9` and `max_steps_per_frame 2` (it is
in game minutes: 24 ticks, so the backlog covers 60 fps down to 10 fps). Per game day the sim now runs
17,280 ticks instead of 86,400, so headless runs (tests, balance bots) get ~5x cheaper. The risk is the
morning departure burst: at speed 16 a 2-hour window lasts 6 real s and `max_cold_plans_per_minute 25`
allows 480 plans per real s. Acceptance: `scale_perf_test` p95 sim time per frame <= 9 ms at speed 16
and <= 3 ms at speed 4, sustaining >= 95% of the nominal game rate over one full day, on the CI
container. If it fails, lower `max_cold_plans_per_minute` before touching the ladder.

## 4. Constant classes and retuning rule

Every time constant belongs to exactly one class. The class fixes the rule.

- **M, motion (derived, never hand-tuned in game time).** Moved to the `pace` block in screen seconds;
  game values derived by `G` (§2): `walk_speed`, `climb_minutes_per_floor`, `escalator.climb_min_floor`,
  `lifts.floor_s`, `express_floor_s`, `door_s`, `board_s`, `default_depart_wait_s`,
  `peak_depart_wait_s` (the lift editor shows and edits screen seconds; the shaft stores game s).
  `concourse_walk_mult`, `street_approach_cells`, `stairs_max_floors` unchanged.
- **T, trip-relative (patience and stress compare against trip length).** Trips are 19.2x longer in
  game minutes, so to keep today's per-trip meaning: durations x k, per-minute rates / k.
  - x k: `movement.queue_giveup_minutes` 30 -> 576; `lifts.lift_giveup_minutes` 30 -> 576;
    `stress.trip_comfort` 25 -> 480; `lifts.transfer_bias_min` 0.5 -> 9.6;
    `lifts.overlay.wait_s` [30,60,120] -> [576,1152,2304] (the overlay legend shows screen s);
    `events fire.evac_floor_min` 0.125 -> 2.4; `critic.trip_free_min` 4 -> 77.
  - / k: `stress.wait_rate` 1.5 -> 0.078; `long_rate` 0.4 -> 0.021; `crowd_rate` 0.8 -> 0.042;
    `lifts.stress.lift_wait_rate` 2.0 -> 0.104; `ride_rate` 0.3 -> 0.0156.
  - Unchanged: per-event lumps (`unreachable_stress`, `lunch_relief`, `no_lunch_stress`, evac stress),
    capacities (`crowd_comfort`, `car_comfort`), tints.
  - Note: 576 game min of patience is 9.6 game hours (120 real s at default, the same as today at 15x).
    That is correct for the stress model but collides with the calendar; §5 and decision D1.
  - Implementation: store these as data (pre-multiplied values), not as a runtime `k` multiply; the
    economy designer owns them after R5. The rule above is the starting point.
- **C, calendar (unchanged, in game minutes).** Schedules, `tenant_check_minute`, hotel booking/checkin/
  checkout, `cleaning` shift, lift `blocks`, `lunch_minutes`, `seat_wait_max`, `home_recovery_per_hour`,
  `idle_decay_per_hour`, overlay `bin_minutes` (raise to 15 so 12 bins cover 3 hours), day/night keys,
  `days_per_quarter`, `relet_days`, all event cooldowns/rolls, `snooze_game_hours`.
- **R, player-reaction windows (calendar class, checked in real seconds).** Event timers the player must
  react to: fire `spread_min` 30 (6.3 s), `brigade_arrival_min`, `security_try_min`, scare
  `deadline_min` 120 (25 s), power cut `warning_min` 30 (6.3 s), `outage_min` 60, critic `stay_min`.
  They were tuned at the old 720x (30 min = 2.5 s), so every one is now slower on screen and stays
  as is, **except where motion must fit inside**: fire `burn_destroy_min` 180 must exceed the stairs
  evacuation of the tallest burning floor (`evac_floor_min` 2.4 x 60 floors = 144 min fits; 100 floors
  = 240 min does not). Rule: `burn_destroy_min >= 1.25 * evac_floor_min * max_floor`; at 100 floors set
  300, or evacuate by lift too (designer call in R6).

## 5. Schedules: what fits in a 5-minute day

Trips now take tens of game minutes, so schedule events become **arrive-by** targets: the person
departs at `base + offset - est_route_minutes * 1.2` (planner warm cost; clamp to >= `commute_earliest`
= 300, 05:00, new key). Today's events fire at `base + offset` and arrival is late by the trip length.

| Trip | Typical game minutes | Fits? |
|---|---|---|
| Office worker, floors 1-30, morning | 20-60 + lift wait | Yes, arrive-by from 06:30-07:30 |
| Office worker, floors 60-99, morning | 80-180 incl. waits | Only by leaving 05:00-06:30; fails at peak if lifts are undersized (§6) |
| Lunch inside 10 floors | 10-40 each way | Yes, if the lunch window widens: `lunch` span 60 -> 120 |
| Lunch crossing > ~15 floors by lift | 60-120 each way | **No.** Cannot fit a 30-minute lunch in a midday window |
| Leave 17:00, come home 18:00 (span 180) | any | Yes; late arrival home has no deadline |
| Hotel checkout 09:00 +-2 h, checkin 17:00 +-5 h | any | Yes |
| Critic visit, stay 120 | 30-120 travel | Only if `trip_free_min` is retuned (class T) |
| 99-floor local ride | 79 + stops | Fits a day, fits no window shorter than ~3 game h |

Lunch rule (new key `lunch_trip_max_minutes`, start 40): the planner only offers seats whose warm
route cost <= the limit; with none, the person eats at their desk and `no_lunch_stress` does **not**
apply (it would punish height itself). Options in D2.

## 6. Central consequence: lift capacity per day falls 19x

A car's handling capacity per **game** day is 19.2x lower (7.7 round trips per day for a 30-floor
12-stop local, vs ~148). Doors and depart waits dominate (29 of the 38.8 s round trip). Today a 4k
tower needs ~8 such cars per day of traffic; under the decision as written it needs ~150, and no
morning window shorter than ~3 game hours can be served above floor 30. This is a design decision,
not an engine one, and blocks R5/R6 data, not R1-R4. See D1.

## 7. Other systems

- **Rent / quarter pacing.** `days_per_quarter 2` = 10 real min per quarter at default. Keep it; rent,
  settlement and evaluation are calendar class. `relet_days 4` = 20 real min (designer may lower to 2).
- **Move-in.** Arrivals from the street are trips like any other: `street_approach_cells 8` is 2 game
  min of walking; a move-in to floor 80 takes 1-2 game hours. Move-in checks must test "arrived" by
  state, never by a fixed minute; any timeout must be class T (x k).
- **Day/night.** Keyed in game hours; no data change. Dawn (06:30-08:30) lasts 25 real s at default.
- **Save.** `SaveSystem.current_version 3`. v2 -> v3: speed map {0->0, 1/5/20->4, 60->8, 240->16};
  clock acc 0; car `board_progress` 0; lift pending/riders dropped and `seek_minute` called;
  in-flight trips aborted (people replan; the old seg times are in the old pace). Pre-release cut:
  refuse v2 with a clear message if the migrator exceeds R7's budget.
- **Tutorial.** `tutorial.json` waits are calendar: 780 game min = 162 real s at default (cap 25 s),
  4,560/5,760 min = 16-20 real min. Rule: no tutorial wait may exceed 1 game day; waits over
  `cap_real_s` run at speed 16 (75 s/day). Steps at 4,560/5,760 must be redesigned to one day or a
  skip (ux-designer). `stuck_s`, `skip_after_s`, `camera_settle_s` are real seconds: unchanged.
- **Events.** See class R. Power-cut outage re-keys lift `_pending` past the outage (in `step_once`)
  in ticks; unchanged logic.
- **Balance bots (`tools/balance`).** They drive `step_minute`, so they are pace-agnostic and ~5x
  cheaper per game day. All baselines (runs 005-010) are invalid after R3. Strategy heuristics that
  assume lift capacity (`max_cars_per_day 3/4`, peak sampling) must be re-derived after D1.
  `actions_per_day 40` means 40 actions per 5 real min of player time: plausible, keep.

## 8. Parts (in order; each fits one subagent, 20 turns)

- **R1 Pace block + derivation** (gdscript-programmer). `sim_config.gd`, `lift_config.gd`: read
  optional `time.default_speed` and `pace {...}`; when present derive M fields via `G`; when absent use
  today's keys (so data and hashes do not change in this part). Tests: new
  `tests/unit/sim/pace_derivation_test.gd` (G = 288; walk 3.906; climb 4.8; floor 48; door 76.8;
  legacy file without `pace` yields today's values exactly); `sim_config_test`, `lift_config_test` green
  unchanged.
- **R2 Lift engine at 5 s ticks** (gdscript-programmer). `lift_car.gd` (`board_progress`, saved),
  `lift_shaft.gd` (boarding accumulator, `roundi` conversions, `progress_per_tick` with 48 s floors),
  `lift_config.gd`. Tests: `lift_ride_flow_test`, `express_lift_test`, new cases in
  `lift_config_test` (30 floors in 1,440 game s +-1 tick; 13 boardings in 250 s +-1 tick; door 15
  ticks); legacy data still gives today's hashes (`lift_determinism_test` unchanged).
- **R3 Data flip + clock ladder + HUD** (gdscript-programmer, then ui-programmer for HUD). `simulation.json`
  (`pace` block, `step_seconds 5`, `real_seconds_per_day 1200`, `speeds [0,1,4,8,16]`, `default_speed
  4`, departure tick offset), `sim_clock.gd`, `hud.gd`, `hud_format.gd` (labels, keys 1-4, lift editor
  shows screen s), `main.gd` (start speed), `events.json` `auto_slow_to 4`. Tests: `sim_clock_test`,
  `hud_hooks_test`, `tick_slicing_test` (same hash at speeds 1 and 16), golden repin (§9).
- **R4 Arrive-by departures + lunch reach** (gameplay-programmer). `simulation.gd` schedule dispatch,
  `commute_earliest`, `lunch_trip_max_minutes`, desk-lunch rule. Tests: `schedule_test`,
  `lunch_seat_rebook_test`, new `tests/unit/sim/arrive_by_test.gd` (floor-60 worker departs early and
  arrives by 09:00 in an empty tower).
- **R5 Class T retune** (economy-designer for values, gameplay-programmer to apply). `simulation.json`
  stress, movement, lifts.stress, overlay; `events.json` evac/critic. Tests: `stress_model_test`,
  `sky_lobby_crowd_test`, `critic_event_test`, `lift_tuning_test`.
- **R6 Capacity resolution per D1 + fire timeline** (game-designer data, gameplay-programmer).
  Depends on Tsuda's D1 answer. Tests: `big_tower_test`, `fire_event` tests, `events_session_test`.
- **R7 Save v3 + tutorial** (gdscript-programmer; ux-designer for tutorial steps). `save_system.gd`,
  `tutorial.json`, tutorial stager. Tests: `save_system_test`, `incremental_save_test`,
  `tutorial_stager_test`, `tutorial_playthrough_test`.
- **R8 Perf bench + balance rebaseline** (performance-analyst, then economy-designer/qa-tester).
  `scale_perf_test` at speeds 4 and 16, 100 floors 4k people; `tools/balance` strategies, new run-011
  baseline, `balance_s1_determinism_test` repin.
- **R9 Run-and-observe** (qa-tester). Screenshots in `production/qa/evidence/`: a lift car between
  floors with riders at speed 4, a walker mid-corridor at speeds 1 and 16, HUD ladder with tooltips,
  morning lobby at 08:00.

Order: R1 -> R2 -> R3 (first hash change) -> R4 and R5 in parallel -> R6 (after D1) -> R7 -> R8 -> R9.
R1 and R2 are hash-neutral on today's data; they can merge before Tsuda answers D1.

## 9. Tests and constants repinned

- **Constants changed:** `time.real_seconds_per_day`, `speeds`, new `default_speed`; `lifts.step_seconds`
  1 -> 5; every class-M key (moved to `pace`); class-T keys (§4); `overlay.bin_minutes`;
  `auto_slow_to`; `burn_destroy_min` (R6); tutorial wait steps; `SaveSystem.current_version`.
- **Golden hashes (repinned once, in R3, then again in R5/R6 data):** `sim_equivalence_test`,
  `tick_slicing_test`, `lift_determinism_test`, `balance_s1_determinism_test`, `scale_perf_test`,
  `tier3_session_test`, `sky_tower_session_test`, `events_session_test`, `lift_tuning_test`,
  `lift_ride_flow_test`.
- **Clock / speed values:** `sim_clock_test`, `sim_config_test`, `sim_fixtures`, `hud_hooks_test`,
  `incremental_save_test`, `event_guard_test`, `tutorial_stager_test`, `tutorial_playthrough_test`,
  `tower_run_test`, `main.gd` guards (`minutes_per_day * days_per_quarter * 2` loops are minute-count
  based and stay valid).
- **Motion values:** `lift_config_test`, `express_lift_test`, `route_planner_test`,
  `route_planner_equivalence_test` and `legacy_route_planner` (inject the old speed), `schedule_test`,
  `sky_lobby_crowd_test`, `save/sim_entities_state_test`, `perf/sim_bench`.
- Rule for repins: fixtures read derived values from config; no test hardcodes 3.906 or 48 except
  `pace_derivation_test`, where the number is the point.

## 10. What to tell dependent threads

- **Balance simulator:** pause new baselines until R3 merges; afterwards every run before run-011 is
  invalid. The harness needs no time-base change (it steps minutes) and gets ~5x cheaper per day.
  Lift-capacity heuristics (`max_cars_per_day`) wait for D1. Keep S1 determinism; it will be repinned in R8.
- **Move-in, "Fix people not arriving at tower":** do not assert arrival by a fixed minute or rely on
  walk 75 cells/min; read `config.walk_speed` and route minutes. After R3 a street walk of 8 cells takes
  2 game min and a high-floor move-in 1-2 game hours; any give-up/timeout must be class T. If the fix
  lands before R3, add a test that passes under both pace values (run it with the legacy and `pace`
  config).
- **Regression suite, PR 144:** land before R3 if possible. Pin goldens through config-loading fixtures
  so the R3 repin is a value swap, and keep one fixture on the legacy (no `pace`) data so the engine
  path stays covered. Expect goldens to change at R3, R5 and R6; nothing else should move them.

## 11. Decisions for Tsuda

**D1. Lift capacity under the 5-minute day (blocks R6 only).**
1. Fewer, followable people (Recommended): cut occupancy per room ~5x (a 100-floor tower ~800 people);
   lifts and windows then work with ~30 cars. Trade-off: undoes the realism-density head-count of
   Option A's R5; prestige gates scale down again.
2. One figure = N people: each simulated person stands for N (e.g. 5) for rent, population and gates;
   the screen shows the same 4k-population tower with ~800 movers. Trade-off: abstraction the player
   can notice (13 figures in a car "are" 65).
3. Faster lifts only: lifts and doors at 60x-today pace (walking stays 15x); capacity x4. Trade-off:
   lifts look quick but stay followable; still not enough above ~50 floors without 1 or 2.
4. Longer day (e.g. 12 min): capacity x2.4. Trade-off: walks back toward the calendar complaint.

**D2. Lunch for high floors.** (a) Desk lunch, no penalty, when no venue is within reach
(Recommended); (b) lunch window 11:00-14:00 and a 60-minute lunch; (c) keep lunch strict and let height
cost stress (pushes players to place food on every ~15 floors, a design lever).

**D3. Ladder top.** Ship 0 / x0.25 / x1 / x2 / x4 (Recommended), or add x10 (30 s day) behind the perf
bench.

## Decision: f = 1.5 (director)

Movement runs a third slower (every motion duration x1.5, walk speed /1.5); the day stays 5 real
minutes. Applied constants (all data-driven, `assets/data/`):

| Constant | Old | New |
|---|---|---|
| walk_cells_per_s | 18.75 | 12.5 |
| climb_s / escalator_climb_s | 1.0 / 0.3333 | 1.5 / 0.5 |
| lift_floor_s / lift_express_floor_s | 0.1667 / 0.0533 | 0.25 / 0.08 |
| door_s / board_s | 0.2667 / 0.0667 | 0.4 / 0.1 |
| depart_wait_s / depart_wait_peak_s | 0.6667 / 1.3333 | 1.0 / 2.0 |
| queue_giveup_minutes, lift_giveup_minutes | 576 | 864 |
| transfer_bias_min | 9.6 | 14.4 |
| overlay wait_s | 576/1152/2304 | 864/1728/3456 |
| stress wait_rate / long_rate / crowd_rate | 0.078 / 0.021 / 0.042 | 0.052 / 0.014 / 0.028 |
| stress trip_comfort | 480 | 720 |
| lift stress lift_wait_rate / ride_rate | 0.104 / 0.0156 | 0.0693 / 0.0104 |
| events size_free / size_slope | 123 / 2.6 | 82 / 3.9 |
| visits pop_ref, upkeep growth_free_pop | 123 | 82 |
| upkeep growth_rate / plant_pop | 0.14 / 400 | 0.21 / 270 |
| fire burn_destroy_min / evac_floor_min | 180 / 2.4 | 450 / 3.6 |
| critic trip_free_min | 77 | 116 |
| tier gate sizes (T2..T5) | 30/120/400/870 | 20/80/270/580 |
| tier gate waits (T3..T5) | 1150/1920/1730 | 1725/2880/2595 |
| landmark size / landmark_population | 930 | 620 |
| express_lift sim constants | scaled with lift_express_floor_s | (see facilities.json diff) |

Golden hashes in `sim_equivalence_test.gd` re-recorded (sim 2135469010, lift 3680812008).
`arrive_by_test` passes: a floor-60 worker still arrives by 09:00 with the existing commute departure keys.
