# Quick Spec: Automated Balance Simulator

> Status: draft for lead review. Owner: systems-designer. Implementation: gameplay/GDScript programmer + QA.
> Source of numbers: `design/loops/core-loops.md` 4.4 (pacing), 4.6 (knobs), 3.5 (economy); shipping data in `assets/data/` (`facilities.json`, `simulation.json`, `prestige_tiers.json`, `room_variants.json` is art-only and irrelevant here).
> Precedent: `tests/integration/sim/tier3_session_test.gd` (headless session, `step_minute()` loop, `quarter_settled` signal, `tier_state.awarded_quarter`).

## 1. Goal and non-goals

**Goal.** A headless bot plays whole sessions with 3 fixed strategies (S1 office-heavy, S2 residential, S3 hotel/leisure) against the shipping data, records quarterly metrics, compares the quarter in which each tier is awarded with the 4.4 bands, and emits (a) a metrics file per run, (b) a verdict table, (c) a tuning-proposal file. It exists to find pacing problems (too fast, too slow, stuck) before a human playtest.

**Non-goals.**
- Not an optimal player or a solver. The policies are fixed, simple and readable; they model a competent but unexceptional player.
- No rendering, UI, audio, saves, or `advance(real_delta)`. Only `Simulation.step_minute()`.
- Does not edit `assets/data/*.json`, GDDs, or code. It never applies a tuning change (section 5).
- Does not judge fun, feel, or art. It judges only money, pacing and gates.
- Does not cover systems that do not exist yet (see 4.3 coverage table).

## 2. Build policies (deterministic decision rules)

### 2.0 Shared harness rules

Session setup (as in the tier-3 test): `TowerModel.new(FacilityCatalog.load_from_file(...))`, `SimConfig.load_from_file`, `PrestigeConfig.load_from_file`, `Simulation.new(model, cfg, prestige)`. Start state: `rules.start_funds` 1,000,000, lobby x 30..89 on floor 0. The lot is 120 cells wide (`TowerGrid.LOT_CELLS`).

**Decision cadence.** The bot acts only at the start of each day (minute % 1440 == 360 is not used; use `day_changed`, i.e. 00:00) and never mid-day, so every run is a pure function of data + seed. At most `ACTIONS_PER_DAY = 40` `place`/`place_many` calls per day (cap keeps runtime bounded).

**Allowed API only:** `model.check_place`, `place`, `place_many`, `place_shaft`, `bulldoze`, `set_shaft_cars`, `set_shaft_stops`, `set_shaft_depart_wait`, `set_shaft_mode`, `model.funds`, `model.tier`(read), `sim.tier()`, `sim.population()`, `sim.tier_progress()`, `sim.facility_state(uid)`, `sim.lift_avg_wait_s(floor)`, `sim.unservable_rooms()`, `sim.dirty_count()`. Never write `model.funds`/`model.tier` (the tier-3 test does so as a fixture; the simulator must not, or pacing is meaningless).

**Reserve cash rule (all strategies).** Before any purchase, require `funds - cost >= RESERVE`, where `RESERVE = 1.0 x last_quarter_upkeep + 0.5 x quarter_construction_queue` and at minimum `RESERVE_MIN = 40,000` (about 2 office suites). Last quarter upkeep is the sum of `sim.upkeep_per_quarter` for placed facilities plus `model.shaft_upkeep`. Exception: the first quarter (no ledger yet) uses `RESERVE_MIN` only. If `funds < RESERVE` the bot buys nothing and waits (no selling, no bulldozing for cash).

**Floor and column geometry.**
- Floors: build a floor slab as a contiguous run over only the x range the plan will occupy (`place_many("floor", cells)`, 150 per cell); extend a floor only when a room is about to be placed that needs it. Do not pre-build empty slabs above the working floor.
- Lift columns: shaft x positions `SHAFT_XS = [24, 48, 72, 96]` (4 wide each), taken in that order. Rooms fill the gaps (x 0..23, 28..47, 52..71, 76..95, 100..119) left to right, as in the tier-3 fixture. A floor of offices therefore holds 10 offices (9 wide) with 4 shafts, 11 with 3.
- Service lift `service_lift` at `x = 112` (4 wide), only after the first `cleaning_crew` placed.

**Lift rules (all strategies).** A lift is `place_shaft("lift", Vector2i(x, 0), floors)` plus `set_shaft_cars`. Costs from data: segment 2,500, first car 8,000 (`car_cost`), cars 1..8, car capacity 10.
- Open shaft 1 when the first non-ground room would be placed above floor 3 (stairs, `stairs_max_floors: 4`, handle floors 1-3: build `stairs` between floors 0-2 and 2-4 for the first 4 floors; no lifts needed until floor 5).
- Add cars: at each daily decision, per shaft, if `max(sim.lift_avg_wait_s(f) for f in shaft stops) > WAIT_ADD_CAR_S` (= 0.8 x current tier wait gate; default 45 s while tier I, since tier II has no wait gate) and cars < 8 and reserve rule passes, `set_shaft_cars(uid, cars+1)`.
- Add shaft: when all existing shafts have 8 cars and the wait trigger still fires, open the next shaft x from `SHAFT_XS` (full height to current top).
- Zoning (when 2+ shafts exist): split stops as in the fixture: shaft i serves lobby + floor band `[1 + (i-1)*H/n .. i*H/n]` where H = top floor, n = shafts; re-apply `set_shaft_stops` whenever H grows by 6 floors or a shaft is added. Shaft top floor is always added by the model.
- Set `set_shaft_depart_wait` to `peak_depart_wait_s` 20 for all shafts once population > 600 (otherwise leave the default 10).
- Sky lobbies and express lifts: NOT in the data yet (`sky_lobby` is a tier V build item in `prestige_tiers.json` but absent from `facilities.json`). Rule is specified for when it exists: when H >= 30 (the `floors_max` of `lift`), place a `sky_lobby` at floor 30 (and every 25 floors after), and a second lift stack starting there. Until then the policy caps height at `H_MAX = 29` (lift `floors_max` 30 means floors 0..29), as the tier-3 fixture does. Towers that are lift-bound at H_MAX are reported as `stuck_cap`.

**Rebuild trigger (red facilities).** At each quarter settlement (`quarter_settled`) read every placement's grade via `sim.facility_state(uid).grade` (RED = `FacilityState.Grade.RED`).
1. If a facility is RED for 1 quarter: no action (grade streak is the sim's "final warning"; `red_quarters_to_leave` = 2).
2. If RED and its floor's lift wait (`sim.lift_avg_wait_s(floor)`) > 60 s: apply lift rules above (add car, then shaft, then rezone) before anything else.
3. If still RED a second quarter with wait <= 60 s: `bulldoze` that facility (refund 50 % via `refund_ratio`) and re-place the same id on the nearest floor with the lowest `lift_avg_wait_s`, at most `REBUILD_PER_QUARTER = 3`. Count each rebuild in metrics (`rebuilds`).
4. Hotel rooms with `sim.room_state` dirty and `sim.unservable_rooms()` non-empty: add a `cleaning_crew` (or a `service_lift` if the shaft is the problem) before building more hotel rooms.

**Tier unlocks.** Check `model.check_place(id, cell) != LOCKED` (do not read tier directly). Hotel rooms, `cleaning_crew`, `service_lift`, `security_post` are `tier: 2` in `facilities.json` and unlock on tier II award. Tier-III Build gate needs `security_post` placed AND `security_active()`; the bot must place one `security_post` before the tier III check (build it when sim tier == 2 and population >= 0.7 x 1200).

**Purchase priority loop (per decision).** Evaluate the strategy's ordered list top to bottom; execute the first rule whose precondition holds and `check_place == OK` and the reserve rule passes; repeat until `ACTIONS_PER_DAY` or no rule fires.

### 2.1 S1 Office-heavy (`office`, `snack_bar`)

Target mix after tier I: workers dominate (>= 85 % of population), so S1 is the expected mix-gate failure at tier IV (mix 0.60) and tests the pillar against it.

Rules, in order:
1. If floors < 4 usable: build floor run + `stairs` (x 100, 2 floors tall) to floors 1-4.
2. If `office` count on top working floor < 10 (floor full): place next `office` (18,000; 6 workers; rent 5,000/q; upkeep 600).
3. Food: if `snack_bar` seats (24 each) < 0.08 x workers (lunch capacity), place `snack_bar` (12,000) on the working floor, then every 4th floor. Max 3 per floor.
4. If lift triggers (2.0) fire, buy lifts/cars. Lifts take precedence over rule 2 when the wait trigger is red (as above).
5. Next floor: when the working floor is full, extend slab and start the next floor.
6. From tier II: add 1 `security_post` (25,000) and 1 `cleaning_crew` only if S1 owns hotels (S1 owns none; skip cleaning). `security_post` as described above for the tier III build gate.
7. Apartments: none. Hotels: none.
8. No cash left over rule: if `funds > 3 x RESERVE` and no rule fires (all floors at H_MAX), do nothing and log `idle_rich`.

### 2.2 S2 Residential (`apartment`, `office`, `snack_bar`)

Target: residents ~60 % of population, workers ~35 %. Apartments sell once on move-in (`sale_price` 42,000 vs cost 30,000, 2 occupants), so S2 is cash-positive per apartment but has low steady rent income.

Rules, in order:
1. Stairs to floor 4 as in S1.
2. Ratio rule: maintain `apartments : office = 3 : 1` by room count. If ratio < 3, place `apartment` (width 14; 7 per floor with 4 shafts), else `office`.
3. Food: `snack_bar` when seats < 0.10 x (workers + residents) (residents lunch out too, `go_out`/`come_home` schedule).
4. Lift rules as 2.0. Residential floors go above office floors: apartments on floors 5+ only (stairs reach 4), offices on 1-4.
5. Re-let sale is $0 by design (C-5): do not rebuild RED apartments (skip rebuild step 3); only fix lifts.
6. Tier II+: `security_post` for tier III as 2.0; no hotels.

### 2.3 S3 Hotel/leisure (`hotel_single`, `hotel_double`, `hotel_penthouse`, `office`, `snack_bar`, `cleaning_crew`)

Hotels are `tier: 2`, so S3 plays a small office+food opening exactly as S1 until tier II is awarded, then converts. Guests count in population only via `booked tonight` (census 22:00, `census_minute` 1320).

Rules, in order:
1. Phase A (tier I): follow S1 rules 1-5 (no apartments).
2. Phase B (tier >= 2): split new floors 60 % hotel / 40 % office by floor count. Hotel floor fill: alternate `hotel_single` (4 wide, 6,000) and `hotel_double` (6 wide, 10,000) until the gap is full; at most 10 singles + 10 doubles per floor as in the fixture; `hotel_penthouse` (10 wide, 28,000) only above floor 20, one per hotel floor.
3. Cleaning: for every 20 hotel rooms, 1 `cleaning_crew` (20,000; upkeep 2,400/q). Place the first before the first hotel floor. Place `service_lift` (x 112, floors from the crew floor to top; cost 2,000/segment + 6,000/car) with the first crew.
4. `snack_bar` as S1 (seats >= 0.08 x workers) plus 1 per hotel floor.
5. `security_post`: place right after the first hotel floor (needed for tier III Build gate).
6. Lift rules 2.0; hotel guests arrive 17:00-22:00 (`checkin` base 1020, span 300), so test weekday evening wait (`down_peak` block) as the red signal.
7. Rebuild: dirty/unservable rule 4 above takes precedence.

## 3. Metrics sampled per quarter and schema

Sample on `Simulation.quarter_settled(quarter, ledger)` (after tier check; `quarter` = the ended quarter, 0-indexed in code). Store `q = quarter + 1` (1-indexed, matches 4.4 "Q1"). Confirm the indexing against the tier-3 test: `awarded_quarter` is compared with bands such as (3,6) and frozen at 4 and 9, so use `tier_state.awarded_quarter` directly with the same convention as that test. State this once in the harness: `q_report = quarter` with the test's convention, and add a unit test of the convention.

| Field | Source | Notes |
|---|---|---|
| `q` | signal arg | quarter index as in tier-3 test |
| `population` | `last_census()["total"]`, `sim.population()` | census total (gate basis) and live persons |
| `pop_worker/resident/guest/visitor` | `last_census()` | for mix |
| `size_gate` | `tier_state.history.back().size` | mean census total over the quarter |
| `funds` | `model.funds` | after settlement |
| `closing_funds` | `ledger.closing_funds` | |
| `income`, `expense` | `ledger` fields (rent, sale, grants; upkeep, construction) | programmer reads `Ledger` for names; record rent, sales, grant, upkeep, construction separately |
| `net` | income - expense | |
| `content` | `history.back().content` | green/rated; -1 = NA |
| `wait_s` | `history.back().wait` | peak-window average, -1 = NA |
| `mix` | `history.back().mix` | largest role share, -1 = NA |
| `tier` | `sim.tier()` | |
| `awarded_q` | `tier_state.awarded_quarter` | map tier -> quarter, empty if none |
| `hold_count`, `qualifies`, `build_met` | `history.back()` | |
| `lift_wait_max_s`, `lift_wait_mean_s` | `sim.lift_avg_wait_s(f)` over served floors | |
| `red_count`, `amber_count`, `green_count`, `grey_count` | `facility_state(uid).grade` over placements | |
| `negative_funds` | `model.funds < 0` | bool |
| `bankrupt` | funds < 0 for 2 consecutive quarters, or `funds < -overdraft` once the economy file exists | stops the run, verdict `bankrupt` |
| `floors`, `shafts`, `cars`, `n_<id>` | model | counts of placed facilities by id |
| `rebuilds`, `idle_rich`, `actions` | bot | |
| `wall_ms` | harness | time to simulate this quarter |

**Files** (written to `production/balance/runs/<run_id>/`; `run_id = <strategy>_s<seed>_<datahash8>`, where `datahash8` is the first 8 hex chars of SHA-1 of the concatenated three JSON files plus overrides):
- `quarters.csv`: one row per quarter, columns in the order above, UTF-8, `\n`, no quotes, floats with 3 decimals, `-1` for NA.
- `summary.json`:
```json
{"run_id": "...", "strategy": "S1", "seed": 20261217, "data_hash": "...", "quarters_run": 52,
 "end_reason": "complete|stuck|bankrupt|timeout|tier_cap",
 "awards": {"2": 4, "3": 9}, "first_size_met_q": {"2": 2, "3": 7},
 "peak_population": 1500, "min_funds": -12000, "max_negative_streak": 0,
 "verdicts": {"2": "on_target", "3": "too_slow"}, "wall_seconds": 412.3}
```
- `verdict.csv` (aggregated across runs): `strategy, seed, tier, award_q, band_lo, band_hi, verdict, delta_q`.

## 4. Pass/fail bands and verdicts

### 4.1 Bands (from 4.4)

| Tier | Band lo..hi (award Q) | Size first met (info only) | Slow limit `hi + slack` | Stuck |
|---|---|---|---|---|
| II | 3..5 | 1..3 | 3..5 +2 = 7 | not awarded by Q12 |
| III | 9..13 | 7..11 | 13 + 3 = 16 | not awarded by Q22 |
| IV | 20..28 | 18..26 | 28 + 6 = 34 | not awarded by Q44 |
| V | 34..46 | 32..44 | 46 + 8 = 54 | not awarded by Q64 |
| Landmark | 48..64 | 44..60 | 64 + 10 = 74 | not awarded by Q80 |

Slack = `ceil(0.15 x hi)` rounded, then rounded to integers above. The "Stuck" column is the run-length limit for that tier (section 6).

### 4.2 Verdict table (per strategy, per tier)

| Verdict | Condition | Meaning |
|---|---|---|
| `too_fast` | `award_q < band_lo` | Money/pacing too easy; tier gates not binding |
| `on_target` | `band_lo <= award_q <= band_hi` | Pass |
| `too_slow` | `band_hi < award_q <= slow_limit` | Gate or growth too hard, but reachable |
| `stuck` | not awarded by the stuck quarter, or run ends `bankrupt`, or `stuck_cap` (height cap, no growth for 8 quarters: population change < 2 % and funds growing) | Fail; blocker identification required |
| `not_implemented` | next tier needs data/facilities that do not exist (`sky_lobby`, `transit_hub`, `penthouse_critic`, `clinic`, `recycling_plant`, `visitors`) | Skip, not a failure |

**Stuck cause classifier** (reported with every `stuck`): the gate with the largest relative shortfall in the last `history` row: `size`, `content`, `wait`, `mix`, `build:<id>`, or `money` (funds < RESERVE for 8 quarters). This reuses the `nearest_unmet` logic of `tier_progress()`.

**Run-level pass.** The balance pass for a tier is: at least 2 of 3 strategies `on_target` and none `stuck`. If a strategy is structurally unable to pass a gate (S1 mix at tier IV by design), record it `expected_fail` in a config list rather than `stuck`; the list is explicit and reviewed (see ambiguities).

### 4.3 Coverage right now

Shipping data covers tiers I-III only: `prestige_tiers.json` has rows for tiers 2-5, but facilities for IV/V gate lists (`penthouse_critic`, `clinic`, `recycling_plant`, `transit_hub`, `sky_lobby`) are absent from `facilities.json`, `visitor` census is always 0, and there is no Landmark data. Until they exist, tier IV+ verdicts are `not_implemented`, and the bot stops at tier III with `end_reason = tier_cap`.

## 5. Tuning-proposal procedure

**Hard rule.** The simulator never writes to `assets/data/`, `design/`, or `src/`. Every run executes on in-memory copies of the three JSON files (load, apply an override dictionary, pass to `SimConfig`/`FacilityCatalog`/`PrestigeConfig` factories; if the loaders only take paths, write the overridden copy under `production/balance/tmp/<run_id>/`). Any change is output as a proposal file and applied by a human after director approval.

**Proposal file**: `production/balance/proposals/<date>_<tag>.md` (and `.json` mirror):
```
knob: assets/data/facilities.json -> facilities[id=office].sim.rent_per_quarter
current: 5000   proposed: 5500   step: +10 %
gdd_number: yes|no  (yes if the value is tagged [GDD] in core-loops 0/3.5/4.6 or GDD.md; also yes for any 4.4 target)
evidence: runs <ids>, strategies, awards before/after, verdict change
side_effects: other tiers/strategies whose verdict worsened
needs_decision_by: game-designer | creative-director (if gdd_number yes or pillar P3 affected)
```

**Knob classes and steps** (data-only knobs; file -> key):

| Group | Keys | Step | Hard range |
|---|---|---|---|
| Money | `facilities.json` `rules.start_funds` (GDD C-1), `rules.refund_ratio` | 100k / 0.05 | 500k-5M / 0.3-0.8 |
| Build costs | `facilities[id].cost` (`office` 18000, `apartment` 30000, `snack_bar` 12000, `hotel_*`, `cleaning_crew` 20000, `security_post` 25000), `sim.car_cost` of `lift` 8000 | 5 % | +-30 % |
| Income | `sim.rent_per_quarter` (office 5000), `sim.sale_price` (apartment 42000), `sim.price_per_night` (hotel 600/1000/3000), `sim.price_per_visit` (snack_bar 30) | 5 % | +-30 % |
| Upkeep | `sim.upkeep_per_quarter`, lift `upkeep_per_floor_per_quarter` 15, `upkeep_per_car_per_quarter` 150 | 10 % | +-50 % |
| Occupancy | `sim.occupants` (office 6, apartment 2), `hotel.base_occupancy` 0.60, `p_max` 0.95 (simulation.json) | 1 / 0.05 | office 4-10; 0.4-0.8 |
| Lift capacity | `lifts.car_capacity` 10, `peak_depart_wait_s` 20, `board_per_step` 2 | 1 / 5 s / 1 | 6-14 / 10-40 / 1-4 |
| Stress/eval | `evaluation.green_min` 65, `amber_min` 40, `stress.wait_rate` 1.5, `lift_wait_rate` 2.0 | 2 / 2 / 0.1 / 0.2 | +-20 % |
| Gates | `prestige_tiers.json` `tiers[].size` / `content` / `wait` / `mix`, `tier_hold_quarters` | 5 % / 0.02 / 5 s / 0.02 / 1 | within 4.6 ranges |
| Grants | `tiers[].grant` | 10 % | 0-5M |

Preference order for fixes (cheapest, least GDD-intrusive first): income/upkeep/costs, grants, lift capacity, then stress/eval, then gates. Gates and `start_funds` are GDD numbers (4.6 tags `[GDD]`); they may be proposed only when no non-GDD knob inside its range can move the verdict (state this in the proposal).

**Procedure.**
1. Baseline: run S1, S2, S3 with seeds `[base, base+1, base+2]`; produce the verdict table.
2. Identify the first tier (lowest) whose verdict fails; fix tiers in order (an early tier shift moves all later ones).
3. Sensitivity: for each candidate knob in the preference order, run one step up and one step down on the failing strategy (one knob at a time, same seeds). Record delta award quarter per step: `sens = dQ / step`.
4. Pick the knob with the largest `|sens|` whose sign fixes the verdict and whose side effects do not flip another strategy/tier worse.
5. Bisect on that knob: `lo = current`, `hi = current +/- hard range`; evaluate the mid-point; keep the half in which the verdict crosses into `on_target`; stop when the award quarter is in the middle third of the band, the interval width < one step, or after 6 evaluations. Round the final value to one step.
6. Re-run the full 3x3 grid with the proposed value; require pass (4.2 run-level) and no new `too_fast`/`stuck` on lower tiers.
7. Two-knob sweeps only if a single knob cannot pass within its range: grid of 3x3 steps, max 9 runs.
8. Emit the proposal file with before/after tables. Stop. A human applies it.

Max proposals per session: 5. Each proposal is independent; do not chain unreviewed proposals.

## 6. Determinism, seeds, limits, runtime

- **Determinism.** `simulation.json` `schedules.rng_seed` (20261217) is the only RNG source named in data; the tier-3 test asserts identical traces and `lifts.state_hash()` for the same inputs. The bot uses no RNG: all tie-breaks are by lowest x then lowest floor then lowest uid. Iterate only sorted keys.
- **Seeds.** Seed list `[20261217, 20261218, 20261219]`; the harness overrides `schedules.rng_seed` in the in-memory copy. A run's identity is `(strategy, seed, datahash)`. The CI determinism check runs one strategy twice and compares `quarters.csv` byte for byte plus `lifts.state_hash()`.
- **Run length limits.** Per run: `MAX_QUARTERS = 80` (Landmark stuck limit) and per tier the "stuck" column in 4.1; early exit when the next tier is `not_implemented` (end_reason `tier_cap`) or on `bankrupt`. At the data coverage of 4.3 the effective limit is 22 quarters.
- **Stepping.** Loop `for i in range(total_minutes): sim.step_minute()` with the bot hooked on `day_changed`; never `advance()`. Total minutes = quarters x `days_per_quarter` (4) x `minutes_per_day` (1440) = 5,760 per quarter.
- **Runtime budget.** Measured precedent: the tier-3 test runs 14 quarters in about 2 minutes (~9 s per quarter at 1-1,200 population). Cost grows with population (people, lift events), so expect 30-60 s per quarter near 4,000 population; a full 64-quarter run could exceed hours. Budgets: `WALL_LIMIT_RUN = 25 min`, `WALL_LIMIT_SESSION = 3 h` on 2-4 cores. Run one process per (strategy, seed), at most `cores - 1` in parallel (Godot headless: `godot --headless --script res://tools/balance/run_sim.gd -- --strategy S1 --seed 20261217 --out production/balance/runs`). On `WALL_LIMIT_RUN` the run ends `timeout`, partial CSV is kept, verdict `incomplete` (not `stuck`).
- **Quick mode** (for sweeps): tiers II and III only, seed list reduced to 1, `MAX_QUARTERS = 22`; about 3-4 min per run. Full mode (3 seeds x 3 strategies) only for baseline and final verification.
- Runner location: `tools/balance/` (script) and `tests/integration/sim/balance_smoke_test.gd` (a 6-quarter S1 run asserting determinism, schema columns, and no writes under `assets/`).

## Open points for the lead

See the report accompanying this spec (ambiguities listed there).
