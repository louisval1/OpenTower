# After milestone 5b sim pass (native headless, Godot 4.8, 100 floors, pop 8,382)

Bench: `tests/perf/sim_bench.gd --only=9650 --spikes`. Changes on this branch: cleaner dispatch cache (staff roster and sorted
state keys), and `refresh_reachability` skips the per-placement planner calls when `model.version` is unchanged (answers cannot
change; it only re-applies `_reach` to facility states). Before = `after-m5.md`.

| Metric (ms per game minute) | before (after-m5.md) | after |
|---|---|---|
| day-2 rush mean | 12.402 | 6.622 |
| day-2 rush p95 | 19.559 | 10.804 |
| day-2 all mean | 3.922 | 2.029 |
| day-2 lunch mean | 9.914 | 4.518 |
| day-2 evening mean | 11.529 | 9.936 |
| day-2 max | 62.198 | 40.425 |
| day-1 mean | 12.710 | 8.342 |
| day-1 p95 | 53.348 | 47.423 |
| day-1 max | 182.194 | 125.451 |

Single run each; run-to-run noise on the cloud CPU is several percent.

## Sim step cost, ms per game minute (day 2, steady weekday)

| Floors / pop | Window | Steps | mean | p50 | p95 | max | events | lift run | lift events |
|---|---|---|---|---|---|---|---|---|---|
| 100 / 8382 | day2_all | 1440 | 2.029 | 0.143 | 10.237 | 40.425 | 1.014 | 0.782 | 0.153 |
| 100 / 8382 | day2_rush_0730_0930 | 120 | 6.622 | 6.994 | 10.804 | 14.526 | 2.076 | 3.410 | 1.054 |
| 100 / 8382 | day2_lunch_1200_1330 | 90 | 4.518 | 6.156 | 8.411 | 9.332 | 4.357 | 0.132 | 0.001 |
| 100 / 8382 | day2_evening_1700_1900 | 120 | 9.936 | 6.437 | 22.799 | 32.421 | 6.398 | 2.957 | 0.537 |
| 100 / 8382 | day2_night_0000_0600 | 360 | 0.180 | 0.118 | 0.272 | 17.830 | 0.001 | 0.119 | 0.001 |
| 100 / 8382 | day1_all | 1440 | 8.342 | 0.670 | 47.423 | 125.451 | 6.621 | 1.212 | 0.310 |

