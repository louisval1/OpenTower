# Quick Spec: Real-Time Pace Architecture (Option A)

Status: PROPOSED. technical-director, 2026-12-17. Implements Option A of `realism-density-options.md`.

## 1. Engine change: one sim tick = one lift step

Today `Simulation.advance` -> `clock.advance` returns whole minutes; `step_minute` runs minute work, then `lifts.run_minute(_now)` runs 12 x 5 s steps covering [M, M+1) while the view draws M + acc, so cars run up to a minute ahead. Lift events are drained once per minute (`_handle_lift_events`), so a transfer join (`_run_legs`, `join_step = ceil(t*spm)`) that falls in a step already run is pushed by `request_ride` (`maxi(join_step, _next_step)`) into the next minute.

Change:
- **Tick unit = `lifts.steps_per_minute()`.** SimClock counts ticks (`tick`, `minute = tick / tpm`); `advance()` returns ticks, `time_minutes()` = `tick/tpm + acc/tpm`.
- **`Simulation.step_tick()`**: if `tick % tpm == 0`, run today's minute body (everything in `step_minute` before `lifts.run_minute`: sync, reachability, midnight, tenancy, census, `events.tick`, `_process_events`, cleaners, `minute_ticked`); then `lifts.step_once()`; then `_handle_lift_events()` **every tick**. `step_minute()` stays as a wrapper that runs ticks to the next minute boundary (tests keep working).
- `LiftSystem.run_minute` is retired; its offline branch (re-key `_pending` past the outage) moves into `step_once`. `seek_minute` is unchanged.
- **Lag gone:** cars are at most one tick ahead of the drawn time; `car_floor_pos(car, sub)` interpolates within the tick using `clock.sub_fraction()`. The `_visual` sample ring (not in this checkout) is deleted.
- **Determinism:** all state changes happen in `step_tick`; `advance` only decides how many run. 1x and 240x slicing run the same tick sequence and give the same `state_hash`. The frame budget defers ticks (`defer_steps`) and never skips them.
- **Stays minute-granular:** schedules, `_process_events`, census, tenancy, bookings, events, reachability, `present_count`, overlay bins. Trip start times at whole minutes are fine, with one fix: add a deterministic sub-minute offset per person (`hash(uid, minute) % 60` seconds) so departures do not leave in a burst every 60 real s.
- **People trip model unchanged.** Seg lists are already float time; WALK/CLIMB legs are laid out ahead; LIFT_WAIT/LIFT_RIDE stay open-ended and are closed by tick-exact BOARDED/ALIGHTED. A person reaching a lift mid-minute joins at `ceil(t*tpm)`, which is now always in the future. `_enq_floor = _now + 1` stays valid (the minute queue runs at tick 0).
- **Riders in cars:** `people_view_rows` keeps skipping LIFT_RIDE. `lift_view` draws up to `car_capacity` small figures from `car.riders.size()` at the interpolated car position (the cab textures stay as the fallback above 5x).

## 2. Lift timing and clock ladder

- **Lift step 1 s** (`step_seconds 1`, tpm 60). Travel uses fixed-point progress: `LiftCar.progress` in milli-floors; each MOVING tick adds `1000 / floor_s` (400 normal, 1250 express at 0.8 s); crossing 1000 advances a floor via `_arrive`; a stop clamps progress to 0. This replaces `floor_ticks()`/`floors_per_step()` (FX1 `speed_mult` becomes `express_floor_s`). Doors 4 ticks, `board_per_step 1`, `alight_per_step 1`. Integers only, so it stays deterministic.
- **Clock:** `real_seconds_per_day 86400`, `speeds [0,1,5,20,60,240]`. The current `minutes_per_real_second()` formula holds: 240x = **4 game min per real s** (not 240), so 240 ticks/s, 4 per frame at 60 fps. Today's 10x is 120 min and 1,440 lift steps per s, so 240x is cheaper. `max_steps_per_frame` becomes `max_ticks_per_frame 120` (2 game min; covers 240x down to 2 fps). Keep `frame_budget_ms 9`.
- **Pacing:** `days_per_quarter 4 -> 2` (quarter windows halve; designer confirms `relet_days`).
- **HUD:** five buttons from `config.speeds`; keys 1-5 (`_choose_by_digit` takes 1-9); `speed_glyph` rank cap 3 -> 5; the tooltip shows the day length.
- **Save:** `SaveSystem.current_version 2`. A v1 -> v2 migrator maps speed {3->20, 10->60}, sets clock acc 0, drops lift `pending`/riders and calls `seek_minute`, and aborts in-flight trips (people replan). If that runs over budget, refuse v1 saves instead (the game is pre-release).

## 3. Parts (in order; each ~20 turns)

- **R1 Tick engine** (gdscript-programmer). Files `sim_clock.gd`, `simulation.gd` (`advance`, `step_tick`, `step_minute` wrapper), `lift_system.gd`. Old lift data (5 s). Tests: new `tick_slicing_test` (same hash for `advance(1/60)` x N vs `advance(big)` at 1x and 240x); a transfer join lands in the same minute; `sim_clock_test` repinned.
- **R2 Lift fixed-point motion** (gdscript-programmer). `lift_car.gd`, `lift_shaft.gd` (`_tick_car`, `floor_s`), `lift_config.gd`, `simulation.json` lifts, `lift_view.gd` (interpolation, riders). Tests: 30 floors in 75 s ±1 tick, express 24 s, door 4 s, 13 board in 13 s; lift_* suite green.
- **R3 Clock ladder + HUD + save** (gdscript + ui-programmer). `simulation.json` time, `sim_config.gd`, `hud.gd`, `hud_format.gd`, `main.gd` (perf query speeds), `save_system.gd`. Tests: `hud_hooks_test`, `sim_config_test`, v1 save migrates or is refused cleanly.
- **R4 Walking + street approach + departure offset** (gameplay-programmer). `walk_speed 75`, `climb_minutes_per_floor` (designer value, ~0.25), `concourse_walk_mult`; `fire_event` evacuation formula; street segment from off-screen to `_lobby_entry` added in trip building (not planner cost, so routes stay equivalent). Tests: `route_planner_test`, schedule, sky lobby crowd.
- **R5 Occupancy table** (gameplay-programmer, data). `facilities.json` column A, `v_day` scaled, car cap 13/20.
- **R6 Scaled gates** (game-designer data + gameplay-programmer). `prestige_tiers.json` 60/250/800/1,700/1,900, `landmark.size`; `visits.pop_ref`, `visitors_max_concurrent`, `growth_free_pop`, `plant_pop` scaled.
- **R7 Balance + bot** (economy-designer, qa). Stress rates per real minute, lunch, trip comfort; rerun the balance bot (S1 determinism, new run-010 baseline).
- **R8 Test repin sweep** (qa-tester): leftovers; fixtures read config.
- **R9 Run-and-observe** (qa). Screenshots in `production/qa/evidence/`: 1x car between floors with riders, 5x lobby, 240x, HUD ladder.

## 4. Tests pinned to old values

- Clock/speeds: `sim_clock_test`, `sim_config_test`, `sim_fixtures`, `hud_hooks_test`, `incremental_save_test`, `event_guard_test`, `tutorial_stager_test`, `tutorial_playthrough_test`, `tower_run_test`.
- Lift timing: `lift_ride_flow_test`, `lift_config_test`, `express_lift_test`, `lift_determinism_test`, `lift_tuning_test`, `sky_tower_session_test`, `save/sim_entities_state_test`, `perf/sim_bench`.
- Walk: `schedule_test`, `sky_lobby_crowd_test`, `legacy_route_planner` (inject the old speed), `route_planner_equivalence_test`.
- Occupants: `condo_test`, `tier45_rooms_test`, `build_card_test`, `card_detail_popup_test`, `big_tower_test`, `lunch_seat_rebook_test`, `critic_event_test`, fixtures.
- Gates 9,500 etc.: `landmark_check_test`, `tier_check_test`, `tier_iv_v_award_test`, `prestige_config_test`, `landmark_ui_test`, `menu_model_test`, `main_menu_test`, `finance_ledger_test`, `hud_format_finance_test`, `save_system_test`.
- Golden hashes: `sim_equivalence_test`, `balance_s1_determinism_test`, `scale_perf_test`, `tier3_session_test`, `events_session_test`.
- days_per_quarter: `settlement_test`, `save_session_test`, `balance_metrics_test`, `critic_schedule_test`, `perf/quarter_bench`.

## 5. Risks and cuts

1. **Balance (biggest).** Every rate, schedule and gate was tuned at 720x with 5 s lift steps; runs 005-009 become invalid. R7 is open-ended. Mitigation: ship R1-R3 first behind the old data (pure engine change, hashes stable across slicing), then change the data.
2. Lift rewrite in `lift_shaft.gd` (932 lines) plus ~10 lift tests. Mitigation: R1 keeps 5 s data; R2 alone changes motion.
3. A 1x day lasts 24 real hours. Default new games to 60x (designer call).
4. Save break. Cut: refuse v1 saves.

Cut first, in this order: riders drawn in cars (keep cab textures), street approach, departure offset, exact 0.8 s express (accept 1.0 s), save migration.
