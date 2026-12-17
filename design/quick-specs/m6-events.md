# Quick Spec: M6 Events and Problem Feed

> Status: draft for director review. Owner: systems-designer. Scope: roadmap row 6 (fire, pests, security scare, critic visit, power cut, time capsule; problem feed). Done when: each
> event can be handled or lost. GDD sections 4, 5, 6, 10, 11 and `loops/core-loops.md` (1.4 feed rules, 2.5 events, 4.3 critic) win on any conflict; M2 to M5 specs are extended, not
> replaced. Every number is a **default in data** (`assets/data/events.json`, new). Tenant Wishes are not built. Transit Hub, Sky Garden, tier V and Landmark are out of scope (M7).
> Open decisions are marked **[D]**, collected in section 11. Test names follow `.claude/rules/test-standards.md`.

## 1. Overview

M6 adds six events plus a ranked **problem feed** and an **Events log**. Design stance (pillar 3, "no twitch pressure"): every event has a **warning phase**, at least one **player order**
(build ahead, pay, or order), and ends in a recorded outcome **handled** or **lost** with a stated cost. Events are rolled once per day at 06:00 from the **deterministic integer hash**
(`SimHash.hash_range(seed, uid, day, slot, span)`, new slots 11-15, never the engine RNG), so a saved game, a replay and 1x versus 10x slicing give identical events. The Security Post
(M4 "presence only") gets its first effect: it is the fire and scare responder, read through `SecurityState.posts[]`. No per-frame logic: events advance on the minute step.
Orders are given while paused and stamped at the current clock minute; the simulation never pauses itself (the UI may, section 10).

**Event classes.** *Major* (fire, security scare, power cut): at most **one active at a time**, pinned Urgent. *Minor* (pests, critic visit, time capsule): may overlap a major, except the
critic (section 3.1 guard 5).

**Implementation split (20-turn limit each):** **A1** = `EventDirector` framework (rolls, guards, lifecycle, orders, log, save), `ProblemFeed` model, `events.json`, ledger lines, tests
`event_roll_*`, `event_guard_*`, `problem_feed_*`. **A2** = fire and security scare (+ Security Post effect, closed floors, evacuation walk). **A3** = pests (+ exterminate job) and power cut
(+ Plant Room, lifts offline). **A4** = critic visit (+ critic person, `critic_good`) and time capsule. **A5** = integration test and calibration (section 7). **B1** = problem feed UI and
Events log window. **B2** = event drawing and FX hooks (fire glow, dim floors, emergency lighting, pests, critic). A2, A3, A4 each need A1 only; A5 needs A1-A4; B1 can start after A1;
B2 after A2-A4 data hooks exist.

## 2. Data layout

- New `assets/data/events.json` (section 8): `global` (grace, caps, slots, auto-slow), `events.<type>` blocks, `feed`, `log`.
- `facilities.json`: new `plant_room` (tier III, `tab: services`, 20 x 1, cost 90,000, upkeep 2,500 per quarter, `sim.group: plant_room`, zero neighbour row, not rated, not in Content) **[D]**.
  Loops C-7 flagged the Plant Room missing from the section 4 table; this adds it.
- Runtime: `EventDirector` (owned by `Simulation`, ticks in `step_minute`), `EventRecord` (one per event), `ProblemFeed`, `EventLog`. `FacilityState` gains `income_last_q` (sum of postings keyed by placement uid,
  needed by scare and power cut losses), `closed_until` (minute or -1), `burning` (bool), `infested` (bool, hotel rooms), `scorched`. `TowerModel` gains a `closed_floors` overlay set (not saved, rebuilt from active events).
- Ledger: income `event_bonus` (capsule); expense lines `event_costs` (brigade, police, generator, exterminator, repairs), `event_losses` (scare, power cut). Upkeep class `civic` includes plant room.
- Hash slots: 11 `roll`, 12 `target`, 13 `response` (security and spread attempts), 14 `schedule` (critic delay, pest spawn), 15 `capsule`. (M5 used 8-10.) `uid` argument is the event type index for global
  rolls, the placement uid for per-facility rolls; for per-minute rolls the `day` argument carries the **absolute minute** (`day * 1440 + minute`).

## 3. Detailed rules

### 3.1 Roll and fairness guards (all events)
At the 06:00 daily tick, for each **rolled** type in fixed order (fire, scare, power_cut), compute `p_day` (EV1); the event fires iff `hash_range(seed, type_index, day, 11, 10000) < round(10000 * p_day)`.
A roll that fires but fails a guard is **skipped, not deferred** (no hidden catch-up, no stacking). Guards, evaluated in this order:
1. **Grace**: `day < grace_quarters * 4` (default 4 quarters) blocks all events except time capsule; each type also has `min_tier` and `min_quarter`.
2. **One major at a time**: any active major blocks new majors; at most one new major per day (the first in type order that passes).
3. **Cooldown**: `cooldown_days` per type (fire 6, scare 6, power cut 12) since the last event of that type ended; and `major_gap_days` 2 after any major ends.
4. **Quiet days**: no new major on a day with a pending tier ceremony (loop-feel: a tier-up never lands inside an Urgent event) or on the day of a scheduled critic and the day before.
5. **Target eligibility**: fire and scare need a target facility placed at least `min_age_days` 2, not a lift, structure, Security Post, Plant Room or other service shell; none eligible: skip.
6. **Money**: no event cost or loss may take funds below `funds_floor` -50,000 (GDD loops 2.5): the amount charged is `min(amount, max(0, funds - funds_floor))`, the log shows the full and the charged amount.
7. `event_rate_scale` 0 turns rolls off (sandbox, tests); rolls still consume nothing (they are pure functions of the day).

**Targets**: `idx = hash_range(seed, type_index, day, 12, N)` over the eligible list sorted by uid. **Warning** is the first phase of every event (toast, pinned feed line, log entry "started") and is
never shorter than the first possible loss: fire 180 min to first destruction (>= 120 required), scare 120 min, power cut 30 min brownout, pests days, critic one day.

### 3.2 Fire (major, tier II+)
- **Ignition** at the roll (06:00 plus `ignition_offset_min` hashed 0-719 so fires start at 06:00-18:00 and never in the night, FF1). Target facility `burning`, floor added to `closed_floors` (cars skip the stop, M3 edge-3
  abort for riders heading there, persons destined there abort without a failed trip; the planner cache is invalidated once at ignition and once at clear).
- **Evacuation walk**: persons inside a burning facility or on its floor row switch to `EVACUATING`: they walk horizontally to the building's fire stair (analytic, `walk_speed`) and descend one floor per `evac_floor_min` 1.5,
  to floor `f - 1` (below the closed set), then resume normal routing to the lobby. Stress +`evac_stress` 15 once, tag `event`. People are always fine (loop-feel).
- **Spread**: every `spread_min` 30 minutes after ignition one new facility ignites: the lowest-uid non-burning, non-scorched neighbour (same floor edge-to-edge gap 0, or adjacent floor with x-overlap), at most `max_burning` 4.
  No eligible neighbour: no spread (a bulldozed firebreak works, no refund).
- **Burn-down**: a facility burning `burn_destroy_min` 180 min is destroyed (removed, occupants vacate, people removed, **no refund**, slab stays).
- **Responses**: (a) **Security Post** (automatic): every `security_try_min` 10 minutes each post makes one attempt with `p = max(0.2, 1 - 0.04 * d)`, d = floor distance to the nearest burning facility (hash slot 13, uid = post uid, absolute minute);
  success extinguishes the whole fire (FF1). (b) **City brigade** (order, button, `brigade_cost` 20,000, `brigade_arrival_min` 30): extinguishes everything burning on arrival; arrival is processed **before** that minute's spread.
  The brigade can be called at any time before the last facility's destruction; it is always sufficient. (c) **Firebreak**: bulldoze a neighbour not yet burning. (d) Build a post nearer (build ahead).
- **Outcome**: *handled* = extinguished with 0 facilities destroyed; *lost* = at least one destroyed (cost: lost facility, no refund, plus `repair_pct` 5 % of build cost for each scorched survivor and `repair_closed_min` 240 of closure).
  Extinguished facilities become `scorched` (closed for `repair_closed_min`, then reopen; repair charged at extinguish to `event_costs`).
- **Auto-brigade** is an option (`auto_brigade_min`, default 0 = off): calls the brigade after N minutes for players at 10x **[D]**.

### 3.3 Security scare (major, tier II+)
- A suspicious package is reported in the target facility. Closed: nothing yet. Warning window `scare_deadline_min` 120. Feed line "Suspicious package, floor 12" with a countdown, Urgent.
- **Responses**: (a) **Search by Security Post** (automatic, if a post exists with `d <= scare_post_range` 20 floors): found at `t_found = 30 + 4.5 * d` minutes (FS1); `d = 20` gives exactly 120. Found at or before 120: **handled**.
  (b) **Police call** (order, `police_cost` 5,000): police find it `police_arrival_min` 60 minutes after the order; handled if that is at or before 120 (order by minute 60). (c) **Evacuate** (order): floors `f - 1 .. f + 1` close
  immediately for `evac_closed_min` 180, everyone files out (stress +10 once, tag `event`), loss = `evac_ordered_loss_mult` 0.6 x 0.25 x quarter income of facilities on those floors (a day of income, scaled to 60 %); outcome *lost*.
  (d) Do nothing: at minute 120 a **forced evacuation** closes the same floors for 180, stress +20, loss 1.0 x 0.25 x quarter income; outcome *lost*.
- First of (a), (b) found, or (c) ordered, ends the event; later orders are ignored. A post found at minute t closes nothing (no floors closed on a handled scare). No ransom, no weapon imagery.

### 3.4 Power cut (major, tier III+)
- **Brownout warning** `warning_min` 30 minutes (lights flicker, feed "Brownout expected in 30 min"), then **outage** `outage_min` 60: all lift cars freeze (riders stay inside), shafts add no planner edges (one version bump at start and one at end),
  escalators act as stairs (`climb_min_floor` 3, capacity 6), the day-night light layer is forced dark (B2 `power_cut` flag; windows and lobby dark, emergency tint). Persons plan stairs (4-floor limit) or wait; riders are released at the next stop when power returns
  (loops edge). Wait stress accrues normally; stress and failed trips inside the window plus `stress_excluded_min` 120 afterwards are flagged `event` and **excluded** from evaluation peaks (fairness P3).
- **Plant Room** (built and reachable): the event becomes "Backup power holds": no outage, `plant_fuel_cost` 1,500 to `event_costs`, outcome *handled*. The roll still happens (the player sees the plant earn its keep).
- **Generator hire** (order, `generator_cost` 8,000, `generator_arrival_min` 20): outage ends at `min(outage_end, order_minute + 20)`; ordering during the warning gives zero outage.
- **Outcome**: handled if outage minutes <= `handled_max_min` 30 (order by minute +10 of the outage, or Plant Room); otherwise *lost*, loss `unmitigated_loss_day_frac` 0.25 x one day of tower income (last quarter income / 4) to `event_losses` (tenants' compensation, ledger text "Outage rebates").

### 3.5 Pests (minor, tier II+, hotel exists)
- **Spawn** (daily 06:00, per hotel room): a room `DIRTY` for at least `dirty_age_min` 1,440 minutes (M4 states) becomes `infested` iff `hash_range(seed, room_uid, day, 14, 100) < round(100 * spawn_p)` (`spawn_p` 0.15), at most `max_spawn_per_day` 2 (uid order).
  Only neglected rooms breed pests, so pests are a **visible consequence** of a thin Cleaning Crew (fair by construction; a crew with a route keeps rooms under a day).
- **Effects**: an infested room is unrentable (booking roll on it is a lost night; a booked guest checks out at once, stress +`pest_guest_stress` 25, tag `event`); a guest in a room within +-1 floor and 12 cells takes +`pest_nearby_stress` 4/day.
  **Spread** daily: each infested room infests its lowest-uid adjacent hotel room (same floor gap 0, or adjacent floor overlap) with `hash(...) < spread_p` 0.5 (slot 14, different uid keying), cap `max_infested_total` 12.
  **Vacancies**: an apartment adjacent (same rule) to a room infested for `apartment_notice_days` 3 consecutive days gives notice and vacates via the M2 vacate path (one per day, the lowest uid); visible warning from day 1.
- **Responses**: (a) **Cleaning Crew** (automatic): infested rooms are the highest-priority job, `exterminate_min` 60 per room, same assignment rule and route need (service lift) as cleaning. (b) **Exterminator** (order, `exterminator_cost` 4,000):
  clears all infested rooms at the next 06:00. (c) Build ahead: more crews.
- One **pest event** per outbreak: opens when the first room is infested, closes when none remain. *Handled* = closed with 0 apartments vacated and at most `lost_nights_handled` 4 lost nights; otherwise *lost* (cost: vacancies and lost nights, no direct fee).

### 3.6 Critic visit (minor, scheduled, tier IV candidate)
- **Schedule** (M4 `critic_ready` hook): when Clinic and Recycling Plant are placed and reachable, a Penthouse is `CLEAN` and vacant, and the latest quarter's Size met the tier IV gate, a visit is scheduled at the next quarter-aligned 06:00 tick
  `delay = 1 + hash_range(seed, 0, day, 14, 3)` days ahead (1-3). **One day notice** feed line (Warning) names what is judged. `critic_retry_quarters` 2 after a poor visit; never again once `critic_good`.
- **Visit**: at `arrival_minute` 600 the critic (role `critic`, not in census, not in Size or Mix, a normal public lift user, stress 0) rides lobby to Penthouse via the planner. Reached: scored (FC1). Gave up or no route: `R = 0` poor ("could not reach").
  Stays `stay_min` 120, then leaves. Stress on this trip counts **fully** (not event-excluded). No other major starts on the visit day and the day before (guard 4); a major already active at notice is not interrupted, the visit moves one day later.
- **Outcome**: good = `R >= critic_pass_score` 60: sets `critic_good = true`, saved, shown in the tier IV Build checklist (`penthouse_critic` now evaluates to this flag; M4: unknown ids stay unmet until now). Poor: review card lists components.
  No cash prize; the prize is the tier.
- Player options: keep the Penthouse clean (Cleaning Crew; or order **Rush clean**, `rush_clean_cost` 2,000, puts the Penthouse first in the crew queue), shorten the trip (express, sky lobbies), move disliked neighbours (neighbour index, M5), speed the lift mode.

### 3.7 Time capsule (minor bonus, always positive)
A one-off cash bonus found when a **basement floor is first built** (hook `basement_first_built(floor)`, floors < 0). Roll `hash_range(seed, floor, day, 15, 100) < round(100 * capsule_p)` (`capsule_p` 0.02, GDD loops 2.5), with a
**pity**: the `pity_floor` 4th distinct basement floor ever built is guaranteed. Bonus `capsule_bonus` 20,000 to ledger `event_bonus`, Info line and a log entry, at most `max_capsules` 3 per tower. Not subject to guards 1 to 6 (no downside).
Fallback if the director confirms basement building is not reachable in M6 **[D]**: `milestone` trigger, one capsule when the tower first reaches 20 floors and another at 40.

### 3.8 Problem feed and Events log (models; UI in section 10)
- **`ProblemFeed`** (pure model, no nodes): entries `{key, kind, severity (3 urgent, 2 warning, 1 info), source {floor, x, uid}, text_key, params, created_min, deadline_min or -1, merge_key, pinned, snoozed_until}`.
  Any system pushes with `push(...)` and clears with `resolve(key)`; M3-M5 lines ("Sky lobby unserved", "room dirty", "tier requirement met") use the same API. Events own one entry per event, resolved at end (UI strikes through 3 s).
- **Ranking** (FP2): pinned urgent first, then severity, then soonest deadline, then older first, then key (stable). Merge by `merge_key` ("Hotel rooms dirty x6"). Capacity `feed.capacity` 50 (lowest rank dropped; urgent never dropped).
  Snooze 24 game hours hides non-urgent entries, urgent entries cannot be snoozed. Jump returns `source` for the camera.
- **`EventLog`**: append-only record per event `{event_uid, type, started_min, ended_min, floor, outcome (handled, lost, found, pending), cost_full, cost_charged, loss, destroyed, note_key}`; capacity 200 (oldest dropped); filter by type.
- Auto-slow: when a major starts and speed is above `auto_slow_to` 3, `Simulation.set_speed(3)` (knob `auto_slow_on_event`, default on) **[D]** (loop-feel says 1x as option; loops 1.4 says 3x).

## 4. Formulas

### EV1 Daily event chance
`p_day = clamp((rate_q / 4) * event_rate_scale * size_mult * ramp, 0, p_day_max)`; `size_mult = clamp(1 + size_slope * (Size - size_free) / 1000, 1, size_mult_max)`; `ramp = min(1, 0.5 + 0.5 * quarters_since_min_tier / ramp_quarters)`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| rate_q | float | 0-0.5, fire 0.08, scare 0.06, power cut 0.03 | Chance per quarter at Size <= size_free |
| event_rate_scale | float | 0-3, default 1.0 | Global scale, 0 = off |
| Size | float | >= 0 | Last census population (M4 3.1) |
| size_free, size_slope, size_mult_max | float | 1200, 0.18, 1.5 | Bigger towers burn a little more (design lever: rates, not stress) |
| quarters_since_min_tier | int | >= 0 | Quarters since the event's `min_tier` was awarded |
| ramp_quarters | int | 2 | Soft start after the tier award |
| p_day | float | 0 to `p_day_max` 0.10 | Hash threshold `round(10000 * p_day)` |

Worked (fire, Size 2,400, 3 quarters since tier II): `size_mult = 1 + 0.18 * 1.2 = 1.216`; `ramp = 1`; `p_day = 0.02 * 1.216 = 0.0243`, threshold 243 of 10,000; expected 0.097 fires per quarter, about 0.5 over 5 quarters.
Range: min 0 (scale 0), max 0.10 (clamp). Without the tier, `p_day` is 0 by guard.

### FF1 Fire response
`p_try(d) = max(0.2, 1 - 0.04 * d)`; `P_ext(T) = 1 - prod over posts (1 - p_i)^floor(T / 10)`; destroyed facilities `= number of facilities burning for >= 180 min`; spreads by time T `= min(max_burning - 1, floor(T / 30))`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| d | int | 0-110 floors | Floor distance, post to nearest burning facility |
| p_try | float | 0.2-1.0 | Per attempt chance (d = 20 and beyond: 0.2) |
| T | int | 0-180 min | Minutes since ignition |
| brigade | int | cost 20,000 | Always extinguishes at call + 30 |

Worked: one post at d = 5 (`p = 0.8`): `P_ext(30) = 1 - 0.2^3 = 0.992`; a post at d = 20: `P_ext(30) = 1 - 0.8^3 = 0.488`, `P_ext(180) = 1 - 0.8^18 = 0.982`. No post, brigade called at T = 60: burning facilities at arrival 1 + 2 spreads = 3, none destroyed (arrival T = 90 < 180): handled, cost 20,000 + 3 x 5 % x build cost (office 6,000 scorch ... about 900 each in the test tower). Call at T = 160: arrival 190, origin destroyed at 180: lost.
Range: `P_ext` 0 to 1; with no post `P_ext = 0` and handled requires the brigade by T = 150.

### FS1 Scare search time
`t_found = search_base_min + search_per_floor_min * d`, handled iff `d <= scare_post_range` and `t_found <= scare_deadline_min`. Defaults 30, 4.5, 20, 120. d integer 0-20. Worked: post 4 floors away `t_found = 48`; at d = 20 exactly 120 (handled, zero margin).
Loss on evacuation `L_evac = mult * 0.25 * sum(income_last_q of facilities on floors f-1..f+1)`; `mult` 0.6 ordered, 1.0 forced. Worked: three floors earning 90,000 last quarter: ordered `0.6 * 22,500 = 13,500`; forced 22,500; police 5,000 (cheapest if ordered by minute 60). Range 0 to `event_loss_cap` 150,000, then the funds floor.

### FP2 Feed rank key
`rank = (-pinned, -severity, deadline_or_inf, created_min, key)` ascending. Deterministic total order. Worked: fire (pinned, 3, deadline 180) above scare (pinned, 3, deadline 120)? No: scare ranks first (smaller deadline); then queue (2) then info.

### FC1 Critic score
`R = clamp(100 - trip_penalty * max(0, T_trip - trip_free_min) - S_arrive - clean_penalty * [not clean] - neighbour_penalty * [disliked within 2 floors], 0, 100)`; defaults 6, 4, 25, 15; pass 60.

| Symbol | Type | Range | Description |
|---|---|---|---|
| T_trip | float | 0-90 min | Lobby spawn to Penthouse arrival |
| S_arrive | float | 0-100 | Critic stress on arrival (M2 model) |
| clean | bool | CLEAN at arrival | Penthouse room state |
| disliked within 2 floors | bool | `neighbour_dislikes(uid)` offender within +-2 floors | M5 index |
| R | float | 0-100 | Pass at 60; gave up or no route = 0 |

Worked: T = 6.5, S = 22, clean, no dislike: `100 - 15 - 22 = 63` good. T = 8, S = 30, not clean: `100 - 24 - 30 - 25 = 21` poor. Max 100, min 0 by clamp.

### FD1 Day income and outage loss
`day_income = ledger income last quarter / 4`; `L_power = 0.25 * day_income` when outage > 30 min. Worked: quarter income 400,000: 100,000 per day, loss 25,000 against generator 8,000 (a Plant Room at 90,000 repays after about 3 lost outages).

## 5. Edge cases

1. **Event during pause**: the sim does not advance, so no roll, spread or timer runs; orders given while paused are stamped at the current minute and apply on the next step; the UI may auto-pause on `event_started` (options setting), the sim never does.
2. **10x and 1x**: all timers are whole-minute counters, rolls happen at 06:00; 1x versus 10x slicing identical. Speed above 3 auto-slows on a major start.
3. **Save and load**: `EventDirector.to_dict/from_dict` (versioned): active events (phase, timers, burning set, orders), cooldowns, per-type last end day, log, capsule counters and `basements_built`, critic schedule, `critic_good`, retry quarter, pest outbreak. Rolls are pure functions of seed and day, so no RNG state is saved.
   After load `closed_floors` and the planner overlay are rebuilt and one `version` bump taken.
4. **Event on an unreachable floor**: fire, scare and pests happen regardless of reachability (an unreachable facility is still on fire); Security distance is by floors, the brigade ignores reachability. Pests on a room without a crew route can only be cleared by the exterminator.
   Critic with no route to the Penthouse: `R = 0`, poor, "could not reach".
5. **Target bulldozed mid-event**: fire at the target: that facility stops burning; other burning facilities continue; scare target bulldozed: scare resolves *handled* (note "site removed"); pest room bulldozed: infestation removed; Plant Room or Security Post bulldozed mid-event: effects recomputed at the next minute.
6. **Closed floor and lifts**: cars skip closed stops, a rider destined there exits at the next stop and routes home, no teleport and no failed trip count (`event` flag); a closed floor with the **only** stop of a shaft: shaft stays usable for others.
7. **Evacuating persons** pass through the lobby, count in M2 census only while present; population is conserved (M4 edge 6); a person evacuated and not yet home is `offsite` at the lobby end.
8. **Critic and major clash**: guard 4 plus move-one-day rule; a critic whose Penthouse is bulldozed after notice leaves "nobody to review" (`R` not scored, rescheduled after `critic_retry_quarters`).
9. **Funds floor** (guard 6): the brigade or generator order is **refused** (disabled button, reason "Not enough funds") only if funds < cost and the charge would pass -50,000; otherwise charged. A refused order is the one case an event can become unhandleable; the rule is explicit in the tooltip.
10. **Two fires**: impossible (one major). A fire spreading into the facility of a pending scare: not possible (scare is major too).
11. **Plant Room built mid-warning**: counts if completed before the outage begins. **Plant Room unreachable**: does not count.
12. **Grace and tier**: loading a save with tier II placements at day < 16 still has no events until the grace ends; the capsule ignores grace.
13. **Event log full**: oldest dropped; log text keys never use player-entered text.
14. **Determinism**: rolls by hash slots 11-15, ties by uid, route ties by lower uid, no engine RNG, no `Time` calls in the director. 1x versus 10x identical.
15. **Performance**: the director is O(1) per minute plus O(burning) during a fire, O(infested) during pests; planner re-plan only at the two `version` bumps per major event.

## 6. Tuning knobs (all in `events.json`)

Global: `grace_quarters` 4, `event_rate_scale` 1.0, `major_gap_days` 2, `funds_floor` -50,000, `auto_slow_on_event` true, `auto_slow_to` 3, `p_day_max` 0.10. Fire: `rate_q` 0.08, `min_tier` 2, `spread_min` 30, `burn_destroy_min` 180, `security_try_min` 10,
`brigade_cost` 20,000, `brigade_arrival_min` 30, `max_burning` 4, `repair_pct` 0.05, `repair_closed_min` 240, `evac_stress` 15, `evac_floor_min` 1.5. Scare: `rate_q` 0.06, `scare_deadline_min` 120, `scare_post_range` 20, `search_base_min` 30,
`search_per_floor_min` 4.5, `police_cost` 5,000, `police_arrival_min` 60, `evac_ordered_loss_mult` 0.6, `evac_closed_min` 180, `event_loss_cap` 150,000. Power: `rate_q` 0.03, `min_tier` 3, `warning_min` 30, `outage_min` 60, `generator_cost` 8,000, `generator_arrival_min` 20,
`handled_max_min` 30, `unmitigated_loss_day_frac` 0.25, `plant_fuel_cost` 1,500. Pests: `spawn_p` 0.15, `dirty_age_min` 1,440, `spread_p` 0.5, `apartment_notice_days` 3, `exterminate_min` 60, `exterminator_cost` 4,000, `max_infested_total` 12. Critic: `critic_pass_score` 60,
`critic_retry_quarters` 2, `critic_max_trip_min` 4 (= `trip_free_min`), penalties 6/25/15, `rush_clean_cost` 2,000. Capsule: `capsule_p` 0.02, `capsule_bonus` 20,000, `pity_floor` 4, `max_capsules` 3.
**Order of tuning:** first warning lengths (fairness), then rates, then costs, then losses. Never tune by weakening stress rules; event stress is excluded from evaluation by flag, not by number.

## 7. Pacing and the integration test

Pacing: events begin after 4 quarters and tier II (about quarter 4-5), so the first fire arrives roughly when the player has a Security Post (M4 tier III build flag). Expected majors at Size 2,400 per quarter: 0.097 + 0.073 + 0.036 = about 0.2, so
about one major every 5 quarters, rarely two in a year: tense but not constant. A fire's expected cost with a nearby post is near 0; without any post it is the brigade 20,000 or a lost facility.

**Integration test** `tests/integration/sim/events_session_test.gd` (deterministic: natural rolls are replaced by the director's `force(type, day, target_uid)` test hook, which uses the same code path after the roll; a 20-floor tier III fixture,
prebuilt in one stage, funds 5,000,000, Size about 600, `event_rate_scale` 0 for natural rolls). Two worlds from one fixture, same seed:
- **World H (handled)**: Security Post on floor 12, Cleaning Crew with service lift, Plant Room, clean Penthouse with express route, orders given on schedule.
- **World L (lost)**: no post, no Plant Room, no orders, crew removed, Penthouse dirty with a recycling plant two floors above.
For each of the six events, run in sequence with 3-day gaps (about 30 simulated days, 43,200 steps; budget **60 s**, the test records `Time.get_ticks_msec()`):
(a) fire: H extinguished by the post, 0 destroyed, handled; L burns, 3 facilities ignite, the origin is destroyed at T = 180 and the log shows lost; both: feed pinned from ignition until resolved, floor stop closed, lifts skip it; (b) scare: H found at `t_found = 30 + 4.5 * 4 = 48`, handled, no closed floors; L forced evacuation at 120, floors closed 180, loss equals FS1;
(c) power cut: H "Backup power holds", no outage; L outage 60 minutes, all cars frozen, loss recorded, evaluation peaks unchanged by the event window; (d) pests: H extermination clears within 3 days, handled; L spreads, an apartment gives notice on day 3, lost; (e) critic: H `R >= 60`, `critic_good` true;
L `R < 60`, flag false, retry scheduled; (f) capsule: building basement floors 1-4 pays exactly one 20,000 on the pity floor at most; (g) ledger lines sum to net funds, funds never below -50,000, one major active at any minute (checked per step), same `state_hash` across two runs and 1x versus 10x slicing.
A second test runs natural rolls (scale 1.0, Size forced to 2,400) for 10 quarters twice and asserts identical event logs, no event before day 16, minimum cooldowns respected.

## 8. Data schema (defaults)

```json
// assets/data/events.json
{"version": 1,
 "global": {"grace_quarters": 4, "event_rate_scale": 1.0, "major_gap_days": 2, "funds_floor": -50000, "p_day_max": 0.10, "size_free": 1200, "size_slope": 0.18, "size_mult_max": 1.5,
   "ramp_quarters": 2, "min_age_days": 2, "stress_excluded_min": 120, "auto_slow_on_event": true, "auto_slow_to": 3, "auto_brigade_min": 0,
   "hash_slots": {"roll": 11, "target": 12, "response": 13, "schedule": 14, "capsule": 15}, "log_capacity": 200},
 "events": {
  "fire": {"class": "major", "min_tier": 2, "rate_q": 0.08, "cooldown_days": 6, "ignition_window": [360, 1080], "spread_min": 30, "burn_destroy_min": 180, "security_try_min": 10, "security_floor_slope": 0.04, "security_p_min": 0.2,
    "brigade_cost": 20000, "brigade_arrival_min": 30, "max_burning": 4, "repair_pct": 0.05, "repair_closed_min": 240, "evac_stress": 15, "evac_floor_min": 1.5},
  "security_scare": {"class": "major", "min_tier": 2, "rate_q": 0.06, "cooldown_days": 6, "deadline_min": 120, "post_range": 20, "search_base_min": 30, "search_per_floor_min": 4.5, "police_cost": 5000, "police_arrival_min": 60,
    "evac_radius_floors": 1, "evac_ordered_loss_mult": 0.6, "evac_forced_loss_mult": 1.0, "loss_quarter_frac": 0.25, "evac_closed_min": 180, "evac_stress_ordered": 10, "evac_stress_forced": 20, "loss_cap": 150000},
  "power_cut": {"class": "major", "min_tier": 3, "rate_q": 0.03, "cooldown_days": 12, "warning_min": 30, "outage_min": 60, "generator_cost": 8000, "generator_arrival_min": 20, "handled_max_min": 30,
    "unmitigated_loss_day_frac": 0.25, "plant_fuel_cost": 1500, "escalator_climb_min_floor": 3.0, "escalator_capacity": 6},
  "pests": {"class": "minor", "min_tier": 2, "spawn_p": 0.15, "dirty_age_min": 1440, "max_spawn_per_day": 2, "spread_p": 0.5, "max_infested_total": 12, "apartment_notice_days": 3, "exterminate_min": 60,
    "exterminator_cost": 4000, "pest_guest_stress": 25, "pest_nearby_stress": 4, "lost_nights_handled": 4},
  "critic": {"class": "minor", "min_tier": 3, "delay_days": [1, 3], "arrival_minute": 600, "stay_min": 120, "pass_score": 60, "retry_quarters": 2, "trip_free_min": 4, "trip_penalty": 6, "clean_penalty": 25,
    "neighbour_penalty": 15, "neighbour_floors": 2, "rush_clean_cost": 2000, "quiet_days_before": 1},
  "time_capsule": {"class": "minor", "triggers": ["basement_first_built"], "p": 0.02, "pity_floor": 4, "bonus": 20000, "max": 3, "milestone_floors": [20, 40]}},
 "feed": {"capacity": 50, "snooze_game_hours": 24, "resolved_strike_s": 3, "severity": {"fire": 3, "security_scare": 3, "power_cut": 3, "pests": 2, "critic": 2, "time_capsule": 1}}}
```
```json
// assets/data/facilities.json : new entry
{"id": "plant_room", "tab": "services", "tier": 3, "width": 20, "floors_tall": 1, "cost": 90000, "sim": {"group": "plant_room", "upkeep_per_quarter": 2500, "rated": false}}
```
(Comments are for this spec only. The implementer writes all fields; every value above is read from data, none is a constant in code.)

## 9. Acceptance criteria and unit tests

Location `tests/unit/sim/` (gdUnit4, deterministic, fixtures from dictionaries).

| Test file | Cases |
|---|---|
| `event_roll_test.gd` | EV1 example: threshold 243, same hash twice, different days differ, scale 0 gives none, clamp 0.10, ramp 0.5 then 1.0, uses slot 11 only, no engine RNG |
| `event_guard_test.gd` | Grace blocks days < 16 (capsule exempt); one major at a time; cooldown and `major_gap_days`; ceremony day and critic quiet days block; ineligible target skips; funds floor charges `min(amount, headroom)` and logs full amount; skipped roll never retried |
| `fire_event_test.gd` | Ignition at hashed offset 360-1080; spread every 30 min to lowest uid neighbour; max_burning 4; FF1 p_try 1.0, 0.8, 0.2 floor; post attempt every 10 min; brigade at call + 30 before that minute's spread; destroyed at 180 without refund; scorched closure and 5 % repair; firebreak bulldoze; closed floor skipped by cars, riders abort without failed trip; evacuation walk and stress 15 once; handled versus lost labels |
| `scare_event_test.gd` | FS1: d = 4 gives 48, d = 20 gives 120 (handled), d = 21 not; police by minute 60 handled, 61 not; ordered evacuation loss 13,500 example and forced 22,500; floors f-1..f+1 closed 180; handled scare closes nothing; later orders ignored; loss cap and funds floor |
| `power_cut_test.gd` | Brownout 30 then outage 60; cars freeze, shafts offline one `version` bump each side; riders released at power return; Plant Room gives zero outage and 1,500 cost; generator order in warning gives zero, at +10 handled (30 min), at +15 lost; loss 25,000 example; stress flagged and excluded from peaks; escalators as stairs |
| `pest_event_test.gd` | Spawn only on rooms dirty >= 1,440; 0.15 hash threshold; max 2 per day; spread 0.5, cap 12; unrentable and lost night; crew exterminate job first priority 60 min; exterminator clears at next 06:00; apartment notice day 3 vacates one per day via M2 path; outbreak handled versus lost |
| `critic_visit_test.gd` | Schedule 1-3 days after conditions, notice a day ahead, FC1 examples 63 and 21, `critic_good` set and saved, M4 `penthouse_critic` evaluates to it, retry 2 quarters, no route gives R 0, critic not in census or Size, stress counted fully, rush clean order, postponement on a major |
| `time_capsule_test.gd` | 2 % threshold by hash slot 15, pity on 4th basement floor, `max_capsules` 3, ledger `event_bonus` 20,000, milestone fallback at 20 and 40 floors, exempt from grace |
| `problem_feed_test.gd` | FP2 rank order, merge by key, capacity 50 with urgent never dropped, snooze hides non-urgent only, resolve removes, jump source, M3-M5 pushes accepted, deterministic order |
| `event_log_test.gd` | Record fields, outcomes, capacity 200, filter by type, save and load round trip, full versus charged cost |
| `event_save_test.gd` | `to_dict/from_dict` mid-fire, mid-outage, mid-scare resumes identically; `closed_floors` rebuilt; 1x versus 10x identical `state_hash` |
| `event_ledger_test.gd` | Lines `event_costs`, `event_losses`, `event_bonus` sum to net; M5 ledger tests still pass |

Acceptance: all pass in CI; M2-M5 integration baselines unchanged when `event_rate_scale` is 0 (events add no state to the hash then); no event number exists outside `events.json`; 1,500-person tower holds 60 fps at 10x during a fire.

## 10. UI list (Part B; mockups from ux-designer if missing)

- **B1 Problem feed** (left dock 320 px, ux-spec 3.3): header "Attention" with badge, chips All / Urgent / Lifts / Tenants / Services; 64 px rows with shape-coded icon, headline, floor chip, age, Jump, Snooze (hidden for urgent); Urgent hatched edge pinned on top;
  event rows show a **countdown** (scare deadline, fire time to first loss, brownout) and **order buttons** inline (Call brigade 20,000, Call police 5,000, Evacuate, Hire generator 8,000, Call exterminator 4,000, Rush clean 2,000), disabled with reason when funds are short;
  states new (slide-in or fade), hover highlights, resolved strike 3 s, snoozed muted in badge; "All quiet" empty state.
  **Events log window** (ux-spec 5e, 640 x 600): rows icon, type, floor, time, outcome (Handled, Lost, Found, Pending), cost, Jump; filter by type; detail line from `note_key`.
  Toasts: Urgent stay until acknowledged, max 3 stacked; options: auto-pause on events (Fire, Security scare, none), auto-slow, auto-brigade. Review card for the critic (components listed). Tower report checklist shows critic status. Minimap problem dots, floor ruler pips.
- **B2 Drawing and FX hooks** (placeholders in M6, final art by art direction): `FacilityView` flags `burning`, `scorched`, `infested`, `closed`; closed floors dimmed with hatch; fire glow plus smoke on burning facilities; evacuating people file out (walk-only, no panic); package marker on scare target (generic box);
  emergency lighting layer for power cut (day-night `power_cut` override, lifts frozen indicator); pest critters in infested rooms; critic person sprite variant and review card; capsule toast. Reduce-motion variants; colour never the only cue.
- Evidence screenshots (`production/qa/evidence/`): feed with each event type and a countdown; fire with closed floor and glow; scare with dimmed evacuated floors; power cut with dark windows and stuck cars; pest rooms; critic arriving and review card;
  Events log with mixed outcomes; order buttons disabled by funds; tower at 10x after auto-slow; the integration run frame (World L and World H side by side).

## 11. Decisions for director sign-off [D] (recommended option first)

1. Grace of 4 quarters and `min_tier` 2 for fire and scare, 3 for power cut **recommended**; alternative 6 quarters (gentler) or tier II only at quarter 3 (earlier tension).
2. One major at a time plus 2 day gap and critic and ceremony quiet days **recommended**; alternative allow stacking at tier V (a Landmark-era challenge).
3. Plant Room as a new tier III facility (90,000, prevents outages, cost 1,500 per cut) **recommended**; alternative no Plant Room (generator hire only; GDD 10 and loops C-7 then edited).
4. Fire spread is guaranteed (not a roll) and the brigade needs a player order; alternative automatic brigade after 60 min (safer, less tension) or the `auto_brigade_min` option only for 10x **recommended** as an option, default off.
5. Scare options: Security search, Police call 5,000, Evacuate (60 % loss), do nothing (forced 100 % loss) **recommended**; alternative the loops original (search or evacuate only).
6. Power cut loss is a 25 % day rebate (25,000 example) only when unmitigated for over 30 minutes **recommended**; alternative no loss, stress only (an outage is then pure atmosphere).
7. Pests spawn only from neglected (over 1 day dirty) rooms and can empty an adjacent apartment on day 3 **recommended**; alternative pests only block rooms (no vacancies, roadmap line "vacancies" weakened).
8. Critic: R formula from loops 4.3 kept (pass 60, retry 2 quarters), no cash prize, rush clean order 2,000 as a build-up option **recommended**; alternative a small prestige or cash reward on a good review.
9. Time capsule: found on first build of a basement floor (2 % with pity on floor 4, 20,000) **recommended**; alternative the milestone fallback (floors 20 and 40) if basement building is not playable in M6, or both.
10. Auto-slow on a major start to 3x (loops 1.4) **recommended**; alternative 1x (loop-feel rung 3) or off. Loops and loop-feel disagree; needs one answer.
11. Event stress is excluded from evaluation by flag for 120 minutes after the event (fairness P3) **recommended**; alternative count it (harsher, makes power cut change grades).
12. Rates scale slightly with Size (up to 1.5x); alternative flat rates (simpler, but a 5,000-person tower then sees the same absolute event count).
13. Registry candidates (need a yes): `grace_quarters`, `funds_floor` -50,000, `brigade_cost`, `critic_pass_score`, `critic_good`, `plant_room`, formulas `event_daily_chance`, `fire_response_p`, `critic_score`.
