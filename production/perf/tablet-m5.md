# Tablet-class sim pass (milestone 5/6/7 main, native headless, Godot 4.8)

Goal: the 100-floor big tower (`src/perf/big_tower.gd`, bench label 9,650, actual pop 8,382 after move-in) must run
the game clock at 12 game min/s on a 4x-throttled browser. Browser measure: 250-270 ms/frame at 1x, ~3.7 game min/s,
GDScript interpreter ~72% of wasm samples. So the target is fewer interpreted GDScript operations per game minute.

## 1. Profile of current main (before any change)

Method: throwaway instrumented subclass of `Simulation` (every hot method overridden with `Time.get_ticks_usec`
begin/end around `super()`, self time = inclusive minus children) plus temporary timers in `LiftShaft.tick` and around
`events.tick` / `lifts.run_minute`; neither is committed. Window: day-2 rush 07:30-09:30 (120 game minutes), 100 floors,
pop 8,382. Timer overhead inflates the sum (total step 8.8-10.1 ms vs 6.6 ms uninstrumented in `after-sim-m5b.md`), so read
the table as a ranking and as relative shares.

| Rank | ms/game min (incl) | ms self | calls/min | Where |
|---|---|---|---|---|
| 1 | 3.75 | - | 1 | `lifts.run_minute` (`src/sim/lift_system.gd:236`), 12 sub-steps x active shafts |
| 1a | 1.70 | | | `LiftShaft._tick_car` over all cars (`src/sim/lift_shaft.gd` `_tick_car`, `_arrive`, `_work_beyond`) |
| 1b | 0.67 | | | `LiftShaft._dispatch` (`lift_shaft.gd:412`): builds a floors array + sort every step even with no free car |
| 1c | 0.64 | | | `LiftShaft._expire` (`lift_shaft.gd:392`): `_sorted(keys)` allocations every step per direction |
| 1d | ~0.7 | | | `cars.duplicate()`, step overhead, `sync()` per step (`lift_shaft.gd:386`) |
| 2 | 3.97 | 0.44 | 1 | `_process_events` (`simulation.gd:1001`) -> `_dispatch` 3.53 incl / 0.58 self, 182 events/min |
| 2a | 2.13 | 0.13 | 70 | `_on_schedule` (`simulation.gd:1045`) -> `_street_trip` 1.99 incl / 0.69 self (`:1082`) |
| 2b | 1.03 | 0.40 | 70 | `_start_run` (`simulation.gd:1583`) |
| 2c | 0.78 | 0.58 | 66 | `_on_phase_end` (`simulation.gd:1293`) |
| 3 | 1.95 | 1.09 | 1 | `_handle_lift_events` (`simulation.gd:1703`) incl. `_run_legs` 1.12 incl / 0.80 self (91 calls, `:1602`) |
| 4 | 0.41 | 0.14 | 68 | `_run_finish` (`simulation.gd:1656`) |
| 5 | 0.27 | 0.20 | 68 | `_emit_phase` (`simulation.gd:1251`) + `_enqueue_leg` 0.22 + `_enqueue` 0.15 |
| - | 0.20 | 0.20 | 70 | `_begin_event` (`:1072`) |
| - | 0.15 | 0.15 | 66 | `_apply_trip_stress` (`:1337`) |
| - | <0.1 each | | | `_leave_leg_bucket`, `_pick_hub`, `_leave_bucket`, `refresh_reachability` (cached), `refresh_closed_floors`, `_dispatch_cleaners` (0.003: idle staff early-out works), `events.tick` (0.003), `sync_with_model` |

Findings against the m5 docs: `_dispatch_cleaners` and `refresh_reachability` are no longer visible (caches hold). The
event queue (`_process_events`) is already event-driven; no per-person per-minute scan of idle people exists, so there is
no scan to remove. The largest remaining block is the lift sub-stepping (12 steps/min x shafts x 8 cars), dominated by
allocation in `LiftShaft._dispatch`, `_expire`, `_work_beyond` and `cars.duplicate()`.

Caveat: `big_tower` reaches pop 8,382, not 9,650 (the label is the target the scaler aims at).

## After lift step change

Commit `perf: lift shaft step skips idle expiry/dispatch passes and allocations`. `sim_bench.gd --only=9650 --spikes`, 100 floors, pop 8,382, same machine as `after-sim-m5b.md`. Review of the diff found no behaviour risk (expiry order, floor order and car order are unchanged whenever a pass runs; skipped passes cannot assign or expire); `tests/unit/sim` 470/470 pass.

| Window | before mean (m5b) | after mean | before p95 | after p95 |
|---|---|---|---|---|
| day2_rush_0730_0930 | 6.62 | 6.39 | 10.8 | 10.89 |
| day2_all mean | n/a | 1.95 | n/a | 9.94 |
| day2_evening_1700_1900 | n/a | 9.23 | n/a | 21.75 |

Rush mean improves about 3.5% (lift run 2.81 ms/min); p95 is within run noise (10.8 vs 10.9). A single run, so treat the gain as small. The lift sub-stepping is no longer the dominant allocation source.

## After `_street_trip` / `_start_run` / `_run_legs` review

Read the three functions: no per-call Array/Dictionary allocation beyond the required `route.legs.duplicate()` (the planner may share routes, so the copy is needed) and the `Run`, `Phase`, `Trip` objects the run keeps. The only repeated lookups were `config.queue_giveup_minutes` and `config.lifts.steps_per_minute()` (an integer division) inside the `_run_legs` loop. Hoisting them into locals passed `tests/unit/sim` (470/470) but the bench gave rush mean 7.11 ms / p95 12.4 ms against 6.39 / 10.9 for the previous run, i.e. run-to-run noise (about 10%) is larger than any gain. The change was not kept. The cost of these functions is object creation (`Trip`, `Seg`, `Phase`, `Run`) and the planner calls, not lookups; reducing it needs a design change (pooled segs or a lighter trip record) that is not behaviour-identical by inspection alone. Bench variance also means single-run comparisons under about 10% are not conclusive; use several runs.
