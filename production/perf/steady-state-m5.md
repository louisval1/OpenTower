# Steady-state running cost, big tower (2026-12-17)

Question: why does a RUNNING frame cost about 15 ms more than a paused one (1x, 100 floors, 9,650 people), and what causes the hitches?

## Method

Throwaway copy of the repo (not committed) with `Time.get_ticks_usec` wrappers around `Simulation.step_minute` phases, `people_view_rows`, every `_process` and `_draw` in `src/`, and each `minute_ticked` handler. Run native, headless (dummy renderer, so GPU submission is NOT included), Godot 4.8, `res://src/main.tscn -- --evidence-bigtower --evidence-speed=N --fixed-fps 60`, 300-frame windows starting at the 08:30 rush. Native desktop numbers; the browser measured about 1x as fast, same order. One run per speed, no repeats: treat figures as +/- 20%.

## Per frame at 1x (0.2 game minutes per frame)

Window 2 (rush, 60 steps in 300 frames) of the 1x run. Third column is the 3x run (0.6 min/frame).

| Rank | Where | 1x ms/frame | 3x ms/frame |
|---|---|---|---|
| 1 | `PeopleView._draw` (src/tower/people_view.gd:275), runs EVERY frame while time moves because `_process` (people_view.gd:104) calls `queue_redraw` whenever the smooth clock changes | 7.1 (of which `people_view_rows` 3.8) | 10.2 (rows 6.0) |
| 2 | `GlowLayer._process` (src/tower/glow_layer.gd:101): loops all placements every frame, per placement `_target` (:145) calls the occupancy callable and `_day_night.sample(t)` (same value for every placement); also first `present_count` after each minute triggers `Simulation._rebuild_present` (simulation.gd:340, loops all 9,650 people) | 6.0 | 12.0 |
| 3 | `Simulation.advance` -> `step_minute` (simulation.gd:198), 19.6 ms per game minute at the rush, 22.5 at 3x | 3.9 | 13.5 |
| - | all UI/HUD `_process` and `_draw`, LiftView `_draw` | under 0.5 together | about 1.2 |

Sum at 1x about 17 ms native, matching the browser's roughly 15 ms running-minus-paused gap. Paused, all three vanish (clock constant, no redraw, no steps), which is why paused is 5 ms.

## Per game minute (step_minute phases, rush window)

| Phase | ms per minute (mean) | Max | Line |
|---|---|---|---|
| `_process_events` | 9.9 (3x: 10.9) | 36 | simulation.gd:228 |
| `_dispatch_cleaners` (in shift only) | 5.8 (7.0) | 11 | simulation.gd:230 |
| `lifts.run_minute` | 2.1 (2.5) | 6 | simulation.gd:231 |
| `_handle_lift_events` | 1.5 (1.7) | 5 | simulation.gd:232 |
| `refresh_reachability` (every REACH_TICK_MINUTES) | 3.2 per call | 37 | simulation.gd:202 |
| `minute_ticked` emit, all handlers (main, lift_view, hud, events_overlay, tower_view, audio) | 0.05 | 5.7 | simulation.gd:234 |
| `events.tick`, `refresh_closed_floors`, sync | under 0.01 | 5 | |

Signal handlers and UI are NOT a factor (each under 0.02 ms per call; the HUD only sets a dirty flag). Off-rush (daytime, first window) a minute costs about 4.9 ms, so the sim cost is rush-weighted.

## Hitches

- `_run_tenancy` (simulation.gd:213): 150 ms once per game day (measured at the tenant-check minute). This is the biggest single-minute spike; it is also the 159 ms max step.
- `refresh_reachability`: up to 37 ms, several times per day.
- `_settle_quarter` and midnight: below 1 ms measured here (no quarter boundary inside the windows; quarter settle and autosave NOT measured, the 0.9 s browser hitches at 10x may still include them).
- At 3x and 10x one frame runs 2 to 6 steps at 20 ms each (40 to 120 ms native, several times that in wasm), so a frame is never shorter than steps x per-minute cost; with the 0.1 s style cap on the clock this explains why the clock reaches only 78 to 88% of nominal speed. The cap itself was not read in this session.

## Not measured

GPU and canvas submission cost of the per-frame redraw (headless), quarter settlement, autosave, wasm-vs-native ratio (browser run 4x throttle: 380 ms/frame at 1x, 20x the native 17 ms, so wasm-on-throttled-CPU is far worse than the native figure suggests).

## Recommendations (owner)

1. Glow layer: hoist `_day_night.sample(t)` out of the per-placement loop, skip placements whose inputs did not change (engine-programmer / gdscript owner of src/tower/glow_layer.gd). Only run the per-placement pass when the minute changes, with the 15-minute fade interpolated.
2. PeopleView: redraw rate is the issue, not row building alone; cap redraws (for example every 2nd to 3rd frame at 1x, or when the smooth time moved at least 1/20 of a minute) and bucket `people_view_rows` visibility (engine-programmer / technical-artist for batching).
3. Spread `_run_tenancy` over several minutes or frames; look at `_process_events` (10 ms/min) and `_dispatch_cleaners` (6 ms/min, scans per call) for per-minute caching (gameplay programmer owning sim).
