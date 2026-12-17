# Sim regression, milestone 5 (headless native, Godot 4.8)

Bench: `tests/perf/sim_bench.gd` (added a 100-floor / 9,650 target scenario; `--only=9650 --spikes`), BigTower tower
(actual population 8,382 by end of day 2: the move-in is still ongoing, the browser's 9,650 is the target).
Cloud CPU, native headless; web is 2-4x slower. Method as in baseline-sim.md. Wall time 3 min.

## Per-step ms (one step = one game minute)

| Window | Steps | mean | p50 | p95 | max | events | lift run | lift events |
|---|---|---|---|---|---|---|---|---|
| day1_all (move-in day, what a fresh New tower shows) | 1440 | 116.9 | 3.12 | 570.7 | 1013.9 | 112.7 | 3.36 | 0.38 |
| day2_all | 1440 | 4.08 | 1.89 | 18.06 | 54.5 | 1.40 | 2.21 | 0.17 |
| day2 rush 07:30-09:30 | 120 | 12.60 | 14.43 | 19.66 | 24.0 | 2.35 | 8.68 | 1.25 |
| day2 lunch | 90 | 9.83 | 12.22 | 14.88 | 18.8 | 4.63 | 4.89 | 0.00 |
| day2 evening 17-19 | 120 | 14.33 | 7.39 | 36.89 | 54.5 | 10.44 | 3.11 | 0.52 |

Worst steps all on day 1 (09:26-09:45, 12:19): 700-1014 ms, of which `_process_events` is 98-99%.
Day 2 steady state is in line with milestone 4 (3-8 ms mean at rush), so the regression is the move-in day, in `_process_events`.
Browser: 36 steps/frame at 3x with ~55 ms/step mean matches the day-1 mean (117 ms native mean is the same order, web diff is partly the browser run covering other windows).
