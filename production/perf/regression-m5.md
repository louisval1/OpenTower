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

## Phase breakdown, moving in (throwaway instrumentation, native headless, 100 floors, pop 8,382, game minutes 360..2880)

Method: subclass of `Simulation` overriding `_dispatch`, `_process_events`, `sync_with_model`, `refresh_reachability`,
`_dispatch_cleaners`, `_handle_lift_events` etc. with `Time.get_ticks_usec` (script not committed). `minute_ticked`
and other signals have no listeners headless, so UI/redraw cost is NOT in these numbers. Total step time 186.1 s over 2,520 steps (73.8 ms mean).

| Rank | Phase | Total ms | Calls | ms/call | % of step time | Location |
|---|---|---|---|---|---|---|
| 1 | SCHEDULE "arrive" that triggers a cold route plan | 153,509 | 7,878 | 19.5 | 82.5% | `Simulation._on_schedule` simulation.gd:818 -> `_street_trip` :855 -> `RoutePlanner.plan` route_planner.gd:147 -> `_search` :437 |
| 2 | SCHEDULE "leave" with cold plan | 10,422 | 4,022 | 2.6 | 5.6% | same path (home -> street) |
| 3 | SCHEDULE "come_home" with cold plan | 9,667 | 504 | 19.2 | 5.2% | same |
| 4 | `_dispatch_cleaners` | 3,283 | 1,080 | 3.0 | 1.8% | simulation.gd:192 |
| 5 | SCHEDULE "go_out" with cold plan | 1,780 | 504 | 3.5 | 1.0% | same |
| 6 | "lunch" (`_lunch` loops all placements, simulation.gd:878-890) | 736 | 7,878 | 0.09 | 0.4% | |
| 7 | `refresh_reachability` | 606 | 169 | 3.6 | 0.3% | simulation.gd:167 |
| 8 | `_handle_lift_events` | 580 | 2,520 | 0.23 | 0.3% | simulation.gd:194 |
| - | `_run_tenancy` (once, day 0 06:00) / `_on_midnight` | 123 / 116 | 1 / 2 | 123 / 58 | 0.1% each | |

Cold plans: 12,908 in total, all of them under "SCHEDULE" events. `_process_events` is 96% of all step time; every other phase is under 2%.

## Diagnosis

Each cold `RoutePlanner._search` costs ~19 ms native for street<->home trips in the 100-floor tower (~40-80 ms in a browser). The route cache key is
`from_floor|from_x|to_floor|to_x|staff`, and the destination is a person's `home_x`, so almost every resident is a distinct key: the move-in
day does one full Dijkstra per resident (12.9k). The search is a layered Dijkstra with a linear-scan open list (route_planner.gd ~L477-486, O(open) per pop) over
`n * layers` states, with `dist/prev/done/queued` arrays reallocated and `fill`ed per search (L458-470) and `nf/nx/ns/nl/nst.append_array` copies of
every graph node per call (L440-449). With 100 floors the node count (n) is large, so the per-search cost is dominated by array setup and the linear open scan.
`max_cold_plans_per_minute = 25` (assets/data/simulation.json:8) only defers events (re-enqueued next minute, simulation.gd:781), it does not make them cheaper;
that limit is exactly why the move-in drags on (8,382 of 9,650 placed by day 2) and why each minute that hits the cap costs ~25 x 19 ms = ~500 ms.
Day 2 steady state (4 ms mean) is fine because the cache is warm; it is cold again after every tower edit (`model.version` bump clears `_cache`, route_planner.gd:268-271).

## Suggested fixes (not applied; src/sim untouched this pass)

1. Biggest win, engine-programmer/gameplay-programmer: stop doing one search per resident. Street<->home routes depend only on (home_floor, nearest-entry x), so
   run one single-source search from the street (reverse for home->street) and read the route for every destination, or key the cache by
   (floor, snapped waypoint/column) instead of the raw `home_x`. Expect ~12.9k cold searches to fall to a few hundred (one per room or per floor/lift-group). Projected: move-in step cost from ~117 ms to day-2-like 4 ms.
2. Make `_search` cheaper: replace the linear open-list scan with a binary heap (or bucket queue), and keep `dist/prev/done/queued` as reused member arrays reset via a touched list (no per-call `resize`+`fill` of n*layers). 3-10x per call.
3. Do not clear the whole route cache on every `model.version` bump when the edit cannot affect connectivity (placing a room that is not a lift/stairs/floor).
4. Spread/pre-warm: compute home routes when the tenant is created (tenancy at 06:00) rather than at the person's first arrival, behind the cold-plan budget, so the 08:00 rush does not pay for it.
5. Secondary: `_dispatch_cleaners` 3 ms/call and `_lunch` scanning every placement per person (cache snack-bar list), each under 2% but they would be next.
6. Browser follow-up: the headless run omits redraw/UI signal costs; the native-to-web ratio on the measured ~2 s/frame at 3x (36 steps/frame) is consistent with this phase, so fix 1 first, then re-measure in the browser.
