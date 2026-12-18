# Utilities Stage B: Supply and Demand backbone (final spec)

Status: ready for sim work (systems-designer, 2026-12-18). Parent: `design/utilities/00-supply-demand-web.md` s3, s4, s6; plan: `09-build-plan.md` Stage B. Tunables: `assets/data/supply_demand.json`. Balance: NOT ASSESSED.

## 1. Scope
Needs that exist today: **meals** (office workers only), **lift** (all tenant kinds), **clean** (hotel rooms). Hotel meals and resident lunches do not exist in the sim (`simulation.json` schedules: only `office_worker` has `lunch`), so they are out of B. No new room, line, shop or wish code. `enabled` = master; `productivity_enabled` = office rent loss only.

## 2. Formulas
`fill_n = served_n / demanded_n` per facility per day (1 when demanded < `min_demand_per_day`).
`fill_s_n = a*fill_n + (1-a)*fill_s_n(prev)`, a = `fill_alpha`; starts at 1.
`c_n`: consecutive days with `fill_s_n < watch_fill`, reset to 0 otherwise. `scale_n = clamp((c_n - need_grace_days) / ramp_days, 0, 1)`.
`U = sum_n w_n * (1 - fill_s_n) * scale_n` (w by consumer kind). The report uses unscaled `1 - fill_s_n`.
Effects: `stress_add = min(shortage_stress_cap, stress_per_U*U)` added to the facility stress average A; `service_pts = 100*service - svc_pen_per_U*U` (floor 0); `rent_mult = max(rent_mult_floor, 1 - prod_loss_max*U)` (offices only).

| Symbol | Type | Range | Description |
|---|---|---|---|
| served_n, demanded_n | int | 0+ | Daily counters (s3) |
| fill_n, fill_s_n | float | 0-1 | Daily and smoothed fill |
| c_n | int | 0+ | Days under `watch_fill` |
| scale_n | float | 0-1 | Grace then ramp |
| U | float | 0-0.8 | Shortage score (office max 0.6+0.2) |
| stress_add | float | 0-24 | Points on A (cap 25) |
| rent_mult | float | 0.85-1 | Office rent factor |

Ranges: office U max 0.8 gives stress +24, service -32, rent x0.88. Hotel max 0.4.
Timing: with fill_s under 0.9 from day 1, effects are 0 through day 3, 25 % day 4, 50 % day 5, 75 % day 6, full day 7. Recovery: fill_s >= 0.9 resets c at once.

## 3. Signals (exact hooks, `src/sim/simulation.gd`)
- **meals demanded**: each office-worker call of `_lunch(p, t)` (line 1434), counted on `facility_state(p.home_uid)`. **served**: `_on_served` (1653, fires `lunch_served`). **Not served**: `_desk_lunch` (1535) and the turn-away branch of `_lunch_seated` (1501-1507), where `fs.turned_away` already counts. `penalty == false` (out of reach, `lunch_trip_max_minutes`) is counted in a separate `meals_unreach`, shown in the report, excluded from effects. No snack bar placed anywhere: need inactive, U 0 (tutorial safety). New fields on `FacilityState`: `meals_demanded`, `meals_served`, `meals_unreach`.
- **lift demanded**: each phase of a person with `route.lift_legs > 0` (`_begin_route` 1527, `_lunch` 1477, `_start_run`). **served**: `_on_phase_end` (1621) with `not ev.failed and ev.lift_wait <= lift_wait_ok_minutes`. `ev.failed` and `ph.lift_wait` already exist. Needs a `lift_trip` bool on `Ev`/`Phase` or counting in `_start_run`; gameplay-programmer picks.
- **clean demanded**: a room turning DIRTY in `_guest_done` (2467). **served**: `_on_cleaned` (2794) when `dirty_age <= clean_ok_minutes` (`dirty_since`, 2265). A room still DIRTY past the limit at midnight is unserved once. Infested rooms and rush orders (`rush_room_uid`, `jf.unservable`) are excluded when `exclude_event_blocked`.
- **Update point**: `_on_midnight(day)` (761), in sorted uid order, before counters reset. Pure counters, no RNG, so 1x and 16x agree. Report is rebuilt from stored `fill_s` at the 06:00 tick, never stored.
- **Where effects plug in**: stress: `stress_add` is added to the evaluation average A (not to per-person stress), so the recovery model is untouched; if the director wants it visible on people, use `apply_stress_delta(p, x, "need")` (2958) once per day instead (open question). Evaluation: `Evaluation.evaluate*` (evaluation.gd 23, 49, 65) take `stress_add` and `svc_pen`. Rent: `_settle_quarter` (966) line 988, times mean daily `rent_mult` over `occupied_days` (new `FacilityState.rent_mult_sum`).

## 4. Severity and report row
Per (facility kind, need): 0 OK `fill_s >= 0.9`; 1 Watch under 0.9 while `c < 3`; 2 Short `fill_s < 0.6` or `c >= 3`; 3 Critical `fill_s < 0.3`. Rows sort by `severity * people * w`, top `report_rows_max`. Row shape per 00 s4: `{need_id, class, severity, affected{kind, facilities, people, floors[]}, amount{demand, capacity, unmet, unit}, reach_floors, root_cause, since_day, trend, fix{build_id, hint_floors}}`. `capacity` = served (observed), unit "meals", "lift trips", "rooms". Root cause: lift row above meals row on the same floors (downstream tagged `caused_by`, no extra penalty). Fix: meals -> `snack_bar`; lift -> `lift`; clean -> `cleaning_crew`. Severity 3 pins one feed line.

## 5. Complaints and wishes
Real complaint system: `src/sim/complaints.gd` plus `assets/data/complaints.json` (`kinds_for`). Aliases (old kind -> new key): `turned_away` -> `need.meals.short`; `long_waits` -> `need.lift.short`; `dirty_unservable`, `failed_checkin` -> `need.clean.short`; critical or exposed variants as `need.<id>.critical`. Old kinds stay for non-need causes (`no_route`, crowding).
**Wishes are not built**: no `wish_system.gd`, no `tenant_wishes.json` (`tutorial.json` capability `tenant_wishes` points at a missing probe; hooks are documented in `quick-specs/m4`, `m5`). Stage B does not build them. Reuse of wishes is deferred to the Wishes milestone; the Shortage Report and complaint list carry the feedback.

## 6. Acceptance tests (tests/unit/ + one integration)
1. 11 offices (22 workers), one Snack Bar (15 served): fill 0.682, steady fill_s 0.68, U 0.191 (0.19 +-0.005), rent x0.971, quarterly loss about 1,600 (11 x 5,000 x 0.029).
2. Timing: scale 0 day 3, 0.25 day 4, 1.0 day 7; recovery resets in one day.
3. Spec correction: that example costs about **-6.4 evaluation points** (stress +5.7 x 0.6 = -3.4, service -7.6 x 0.4 = -3.0), not -3.1. A 70 facility scores about 63.6: **amber** (`green_min` 65). 00 s5 says "stays green"; fix the doc or tune.
4. No bar placed: meals inactive, U 0. Bar present but out of reach: U 0, report row shows unreach.
5. `enabled=false`: all outputs identical to pre-B run. `productivity_enabled=false`: rent x1.0, stress and eval effects stay.
6. Determinism: 1x vs 16x and save-load give the same `fill_s` table.
7. No single need at fill 0 turns a 70+ facility red: office meals 0.6 gives about 49.6 (amber) before existing lunch stress; all needs at 0 (0.8) gives about 42.8 (above `amber_min` 40, margin thin). Run in sim with the existing `no_lunch_stress` included.
8. Report: 9 rows in, 8 out; severity 3 pins once; row shape fields all present.

## 7. Risks
- **Events**: lift outage, pest and rush orders change lift and clean fill; `exclude_event_blocked` removes that demand. Events frequency x2 in the balance test makes this matter; BG run must cover it.
- **Double counting**: lift wait already adds stress (`lift_wait_rate`, `trip_stress`). Lift weight 0.2 stacks on it; recommend BG compare lift weight 0.2 vs 0.
- **Saves**: new `FacilityState` fields; `from_dict` requires fixed keys (facility_state.gd 110). Make the new keys optional with defaults (fill_s 1, counters 0, c 0) to avoid a bump of `current_version` 3 / `min_version` 3. No global sim `state_hash` exists (only `lifts.state_hash()`); digests in `pace_speed_equivalence_test` and `save_pace_roundtrip_test` must add `fill_s`, else drift goes unseen. With `enabled=false` serialize nothing new.
- Rent: quarterly settle uses the mean of daily `rent_mult`; a mid-quarter fix recovers rent only over the days it holds.


## Builder decisions (stage B, 2026-12-18)
- Lift need: report-only (`lift_in_effects` false) to avoid double counting `lift_wait_rate`; flip after a balance comparison.
- No Snack Bar built anywhere: meals U = 0 until the first one exists (tutorial-friendly, 00 s6.2); the 00 s5 'no bar, U 0.6' example applies once one bar exists.
- Out-of-reach lunches stay out of U (`count_out_of_reach_in_effects` false). Stress applies to the facility evaluation average, not per person.
- Finding: 00 s5's evaluation figure is wrong (about -6.4, a 70 facility lands amber at about 63.6); the doc is not edited here, the balance run decides retuning `svc_pen_per_U`/`stress_per_U`.
- Assumed card answers: productivity rent loss on (recommended, key decision 4).
