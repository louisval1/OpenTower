# Quick Spec: M4 Prestige and Tier II

> Status: draft for director review. Owner: systems-designer. Scope: roadmap row 4 (population tiers, hotel rooms,
> Cleaning Crew, service lift, Security Post, Tower report, finance report). Done when: tier III is reached in a normal
> session. GDD sections 4, 5, 6, 9, 11 and `loops/core-loops.md` 4.3 (census, quarterly tier check, grants) win on any
> conflict; M2 (`m2-people-and-time.md`) and M3 (`m3-lifts.md`) are extended, not replaced. Every number is a **default in
> data**. Tenant Wishes are not built; hooks they need are kept open (3.8). Events (fire, pests, scares), express and sky
> lobbies, visitors and tier IV/V build requirements are out of scope (M5, M6). Open decisions are marked **[D]**, collected in 11.

## 1. Overview

Once per quarter, after evaluation and settlement, a **tier check** reads four tower numbers (Size, Content, Wait, Mix) plus
a build list. A tier is awarded after `tier_hold_quarters` (2) consecutive qualifying quarters with the build list met.
Tier II unlocks hotel rooms, Cleaning Crew, Service Lift and Security Post; tier III needs a **Security Post** (presence
only in M4). **Hotel guests** are a third income stream: a room is booked once a day by a deterministic roll, a guest checks
in, sleeps, checks out; the room becomes **dirty** and cannot be sold until a **cleaner** (staff person) has serviced it. Cleaners
move with the M2/M3 trip model but may only use stairs and **service shafts** (staff-only lifts, same per-floor segment rule
as M3). Two report windows (Tower, Finance) read data the sim already keeps. No new per-frame logic: hotel and cleaning run on
the minute step and the M3 5-second sub-steps only where a staff car moves. Results depend only on clock and uids.

**Implementation split (20-turn limit per implementer):** Part A1 = sections 2, 3.1-3.2, FT1-FT4, finance ledger lines, tests
`test_prestige_*`, `test_census`, `test_tier_*`, `test_finance_ledger`. Part A2 = 3.3-3.6, FH1-FH3, FC1, hotel/cleaning/service/security
tests. Part A3 = integration test and calibration (section 7). Part B1 = Tower report window and top-bar tier badge. Part B2 = Finance
report window. B needs only the read-only models listed in 3.7, so B1 can start after A1.

## 2. Data layout

- New `assets/data/prestige_tiers.json` (tier rows, hold, grants, census, peak windows; schema in 8).
- `assets/data/facilities.json`: new tabs `hotel` and `services`; new entries `hotel_single`, `hotel_double`, `hotel_penthouse`,
  `cleaning_crew`, `service_lift` (`kind: "shaft"`, `staff_only: true`), `security_post`, all `tier: 2`. Existing entries keep `tier: 1`.
  `rules.start_funds` retuned (section 7). The build controller's existing LOCKED result is returned when `facility.tier > TierState.current`.
- `assets/data/simulation.json`: new `hotel`, `cleaning`, `staff` sections (8). New roles `guest` and `staff`; `guard` is not a person in M4.
- New runtime object `TierState` (`current`, `hold_count`, `history[]`, `awarded_quarter[]`), saved with the tower, plus `QuarterReport`
  records (kept `finance_history_quarters` = 12) read by the two windows.

## 3. Detailed rules

### 3.1 Population census (loops 4.3, with one change **[D]**)
Daily at `census_minute` **1320 (22:00)** (loops say 14:00; guests are in the house at night only). `Population = workers in occupied offices +
residents in occupied apartments + guests holding a booking tonight (rooms in BOOKED or OCCUPIED state, times guests per room)`. Workers and
residents count by roster, not by presence (weekends do not dip). Staff, guards and visitors are not counted (visitors arrive in M5; the
column exists and is 0). The four role counts are stored per census for Mix.

### 3.2 Tier check and unlocks
At quarter end, after evaluation and settlement (M2 3.1 order), `TierCheck` runs once. A quarter **qualifies** for tier `T = current + 1` if
Size, Content, Wait and Mix meet row `T` (FT1-FT3); `hold_count` +1 on qualifying, reset to 0 otherwise. When `hold_count >= tier_hold_quarters`
and the Build list is met (checked now), `current = T`, `hold_count = 0`, facilities of tier `T` unlock at once, the grant is credited at
the next 06:00 as ledger line `grant` of the new quarter, the sim auto-pauses with an unlock panel. One tier per check; the awarding quarter
does not count toward the next. No demotion in M4 (loops OQ-3 assumption) **[D]**. Build list: tier II none; tier III `security_active`
(3.6). Rows IV and V exist in data with Size, Content, Wait and Mix numbers; their Build lists name facilities that do not exist yet and
evaluate to **unmet** until M5-M7 (the checklist shows them as locked, never as errors).

### 3.3 Hotel rooms and the stay cycle
Rooms are fixed footprints (GDD 4): single 4 m, double 6 m, penthouse 10 m, 1 floor, placed with one click on any floor with structure.
A room is a facility with state `CLEAN`, `BOOKED`, `OCCUPIED`, `DIRTY` (and `CLEANING` while a cleaner is inside). Daily timeline (data, minutes):

1. **Booking roll** at `booking_minute` 960 (16:00), for each room in `CLEAN` state and reachable from the lobby: success per FH1 sets `BOOKED`
   and spawns `occupants` guests. A successful roll on a room that is `DIRTY` or `CLEANING` is a **lost night** (counter, no income). Unreachable
   rooms are skipped and show "No guests: unreachable".
2. **Check-in**: guest arrival event at `1020 + jitter(300)` (17:00-22:00). The guest walks a normal trip lobby to room (public lifts allowed). Success: room `OCCUPIED`,
   guest `using` (offsite-visible, not drawn inside). Failed trip (no route, gave up): stay cancelled, room back to `CLEAN`, guest removed, `F = 1` stress is
   irrelevant (guest leaves) but the failure is counted for the room's evaluation (`failed_checkins`).
3. **Check-out**: next day at `540 + jitter(120)` (09:00-11:00), including the weekend day. Guest walks room to lobby and leaves (removed). On arrival at the lobby: income
   `price_per_night` posts to ledger line `hotel_stays`, room becomes `DIRTY`. A failed checkout trip still ends the stay (income posted, guest removed).
4. **Cleaning** (3.4) turns `DIRTY` to `CLEAN`. Rooms never skip a state; a bulldozed room removes its guests and posts no income.

Penthouse rules are identical in M4 (the Critic visit is M6; the field `critic_ready` = room CLEAN and vacant is exposed for it).
Weekend guests behave the same; day-type changes only demand (FH1). Guest stress uses M2/M3 F2 on arrival and departure trips; guest stress starts at `guest_start_stress` 0.

### 3.4 Cleaning Crew
The crew is a facility (14 m, 1 floor) with `cleaners` 4 staff persons homed in it. Shift `shift_from` 480 to `shift_to` 1020; staff are `offsite` outside it.
Each minute step in shift, idle cleaners (uid order) take the next job: the unassigned `DIRTY` room minimising `(|floor - cleaner.floor|, |x - cleaner.x|, uid)` among
rooms with a staff route (staff planner, 3.5). No staff route: room is `unservable` (problem feed line, skipped, rechecked on `version` change). The cleaner walks
the route (analytic trip, M2 timeline, waits in service-lift queues), enters (`CLEANING`) for `clean_minutes` (single 20, double 30, penthouse 45), room becomes `CLEAN`, then the
next job; with no job it walks home. At `shift_to` it finishes the current room, then goes home. Cleaners accumulate stress by F2 like anyone (stress reduces by `home_recovery`); a cleaner is
never tinted by hotel guests. Several crews share jobs by the same rule (uid order across crews). Crew evaluation (M2 F4): `A` = mean daily peak stress of its cleaners;
`S_svc` = rooms cleaned before the next booking roll / rooms dirty at checkout.
Crew **capacity aid** (FC1, editor tooltip, never used by sim).

### 3.5 Service lift
`service_lift` is the M3 shaft with `staff_only: true`: same segment rule (4 cells x 1 floor per click, vertical neighbours of the **same id** merge, 2-30 floors, cost per
segment plus a car for the first segment, support under all 4 cells, same refusal reasons), same car state machine, stops, depart wait, editor (modes default `normal` in all
blocks). Differences: data costs (8), tab `services`, grey-blue art. Routing: each edge has `access` in {`public`, `staff`}; persons of role `staff` may use stairs and `staff` shafts
only; every other role may use stairs and `public` shafts only. So a cleaner cannot reach floor 5 or higher without a service shaft (stairs limit 4 still applies). Staff queues and car
stats are tracked separately and **never feed Wait** (3.2 FT3). A service shaft without a car or with under two stops adds no edges (M3 rule).

### 3.6 Security Post
14 m, 1 floor, `sim.role: guard`, `occupants` 2 (**not simulated persons**, not in Size), upkeep per quarter. `security_active` = at least one Security Post exists with a completed
footprint and a public route from the lobby (same reachability as an office). It is **Not rated** (excluded from Content). M4 effect: the tier III build flag and a Tower report line.
Hook for M6: `SecurityState.posts[]` with floor and x (fire and scare response will read distance).

### 3.7 Reports (read-only models, no sim logic)
- **TowerReport model** (updated at each census and each quarter end): population by role (worker, resident, guest, visitor 0, plus `staff` shown apart and marked "not counted"),
  current tier, `hold_count`, per-requirement rows `{id, value, gate, status}`. Status: **green** meets the gate with latest values; **amber** within `amber_band` (Size >= 85 %
  of gate, Content within 10 points, Wait <= 1.25 x gate, Mix within 5 points) or Build placed but inactive; **red** otherwise. The nearest unmet requirement is flagged. Live
  values: Size = last census, Content = latest evaluation, Wait = quarter to date, Mix = last census.
- **FinanceReport model**: per quarter `income` {rent, apartment_sales, snack_sales, hotel_stays, grants}, `costs` {construction (placements minus refunds), upkeep by class: work,
  living, food, hotel, transport (stairs, lifts, service lifts), services (crew, security)}, `net`, `closing_funds`. Construction spending and refunds become ledger lines **from M4** (M2 had only
  settlement lines) **[D]**. History of `finance_history_quarters` (12) quarters is saved; the trend graph plots `net`, `income_total`, `costs_total`.
- Tier badge and progress bar (top bar) read `TowerReport`: progress = `min(1, Size / gate)` while Size is the nearest unmet item, else the next unmet item's fraction.

### 3.8 Wish hooks kept open
No wish code. Kept stable so wishes can attach later: the single stress entry `apply_stress_delta(person, amount, tag)` is used by guest and staff trips; the facility to occupants index
includes guests and cleaners; hotel rooms and crew expose `neighbour_dislikes()` returning an empty list in M4; the wish RNG stream is not touched (booking rolls use the integer hash, 7 below).

## 4. Formulas

### FT1 Size, FT2 Content, FT3 Wait, FT4 qualify (per quarter, at quarter end)
`Size_q = mean(census_d for d in the quarter's 4 days)`; `Content_q = green / rated`; `Wait_q = 5 * sum_wait_steps_peak / boardings_peak`;
`Mix_q = max(role_share)`, `role_share_r = mean_r / mean_total`;
`qualifies = Size_q >= size_T and Content_q >= content_T and (wait_T = none or Wait_q <= wait_T) and (mix_T = none or Mix_q <= mix_T)`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| census_d | int | 0-unbounded | Population at 22:00 of day d (3.1) |
| green, rated | int | >= 0 | Facilities graded green; facilities graded green/amber/red this quarter among `content_types` (office, apartment, snack_bar, hotel_*, cleaning_crew). Grey (no data), vacant, stairs, lifts, Security Post are excluded |
| sum_wait_steps_peak, boardings_peak | int | >= 0 | M3 lift boarding stats on **public** shafts, weekday windows 07:00-09:30 and 16:30-18:30 (`peak_windows`), quarter to date; M3's block-based `lift_wait_peak_avg_s` is replaced by this window sum |
| Size_q | float | >= 0 | Population value |
| Content_q | float or n/a | 0-1; n/a when rated = 0 | n/a never qualifies |
| Wait_q | float or n/a | >= 0 s; n/a when boardings_peak = 0 | n/a fails a row that has a Wait gate |
| role_share_r | float | 0-1 | r in {worker, resident, guest, visitor}; tier II and III have no Mix gate |

Output: Size, Content and Mix are bounded by definition; Wait is unbounded above (giving-up people leave the queue at 30 min, so each recorded wait <= 1800 s). Gates are inclusive
(Size, Content >=; Wait, Mix <=). Worked example, tier III: census 1180, 1215, 1240, 1250 gives `Size = 1221.25 >= 1200`; green 130 of 190 rated gives `Content = 0.684 >= 0.60`;
20,000 wait steps over 2,000 boardings gives `Wait = 5*20000/2000 = 50 s <= 60`: qualifies. With Content 114/190 = 0.60 exactly it still qualifies; 113/190 does not.

### FH1 Booking probability and roll
`P = clamp(base_occupancy * grade_mult(g) * day_mult(d), 0, p_max)`; booked iff `hash_range(seed, room_uid, day, slot_booking, 0..99) < round(100 * P)`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| base_occupancy | float | 0.1-0.95, default 0.60 | Share of nights a clean room of a green hotel is sold |
| grade_mult(g) | float | green 1.0, amber 0.75, grey 0.9, red 0.4 | Room's grade from the **previous** quarter (grey = no data yet): bad evaluations drop bookings |
| day_mult(d) | float | weekday 1.0, weekend 1.25 | Day type |
| p_max | float | default 0.95 | Cap |
| P | float | 0 to 0.95 | Output min 0.6 * 0.4 * 1.0 = 0.24 (red weekday), max 0.60 * 1.0 * 1.25 = 0.75 (green weekend) with defaults |

Worked example: amber room on the weekend day: `P = 0.60 * 0.75 * 1.25 = 0.5625`, threshold 56; hash value 41 books, 70 does not. Expected income of a green single per quarter at
3 weekday nights + 1 weekend night: `(3*0.60 + 0.75) * 600 = 1,530`.

### FH2 Stay income and FH3 room evaluation
`income_stay = price_per_night(type)` posted at check-out. Room score uses M2 F4 with `A` = mean daily peak stress of the room's guests that day, `S_svc = booked_nights / (booked_nights + lost_nights)`
where `lost_nights` counts successful rolls on a dirty room, and `failed_checkins` count as booked but incomplete (`S_svc = completed_stays / (booked_nights + lost_nights)`). Grey below
`min_samples_hotel` (2) successful rolls in the quarter (pooled over its 4 nights; rooms are small). Example: `A = 30`, 4 successes of which 1 lost: `S_svc = 3/4`; `score = 0.6*70 + 0.4*75 = 72`
green. Red twice does **not** vacate a room (no tenants): grade only scales FH1 (red 0.4).

### FC1 Crew capacity aid
`rooms_per_crew = cleaners * floor(window_min / (clean_avg + 2 * travel_avg))`, `window_min = booking_minute - checkout_end = 960 - 660 = 300`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| cleaners | int | 1-8, default 4 | Staff persons per crew |
| clean_avg | float | 20-45 | Mean `clean_minutes` of the room mix (single 20, double 30, penthouse 45) |
| travel_avg | float | 0-30 | Mean one-way staff trip minutes (service-lift wait included) |
| rooms_per_crew | int | >= 0 | Rooms cleaned before the booking roll |

Example: `clean_avg = 25`, `travel_avg = 8`: `floor(300/41) = 7` per cleaner, 28 rooms per crew; the test hotel (40 rooms) needs 2 crews (section 7). Rooms still dirty at the roll lose that night.

### FF1 Finance rows and trend
`income_total = sum income lines`; `costs_total = construction_net + sum upkeep lines`; `net = income_total - costs_total`; `closing_funds = previous closing + net + grants`; `trend_i = net_i - net_{i-1}` (shown as arrow up/flat/down with `flat_band` 2 % of |net_{i-1}|).
All integers, unbounded, may be negative. Example: income rent 195,000 + hotel 41,000 + sales 24,000, costs construction 310,000 + upkeep 38,000 gives `net = 260,000 - 348,000 = -88,000`.

## 5. Edge cases

1. Tier check with 0 rated facilities or 0 peak boardings: n/a values, no qualification; `hold_count` resets.
2. Size met only by hotel guests booked for one night (fluke): the quarterly mean and the 2-quarter hold absorb it; Content is the second line.
3. Security Post bulldozed after tier III: tier stays (no demotion); Build list is only read at the award check.
4. Facility `tier` locked while already placed (loading older save): kept, upgrades blocked; placement refused with LOCKED.
5. Room built mid-day: first booking roll at the next 16:00; room starts `CLEAN` (no free dirty state).
6. Guest still checked in when the room is bulldozed: guest removed at once (`offsite`), no income, population conserved.
7. Check-out falls on day change: the guest trip completes first (M2 edge 7); check-out jitter keeps it before 11:00 so the 06:00 tenant tick never overlaps.
8. Cleaning job on a floor whose service shaft loses a stop or is bulldozed: staff trip aborts like M3 edge 3, cleaner goes home, room returns to the dirty pool, no teleport.
9. All rooms dirty, crew absent: lost nights accumulate, grade drops, FH1 shrinks; reversible by building a crew (grade recovers a quarter later).
10. Cleaners with a `staff` route but queue wait over 30 min give up as any trip (F = 1, stress 60).
11. Tier award in the same quarter that a room turns red: Content already read at the check; no recomputation.
12. `hold_count` while the Build list fails: tier stays pending at `hold_count >= 2`; the next quarter must also qualify (loops 4.8).
13. Staff and guests never counted twice: a cleaner's role is `staff`; a guest ceases to exist at checkout.
14. Determinism: booking uses `hash_range(seed, room_uid, day, 7, 0..99)` (slot 7 is new); jitter uses the M2 slots; ties by uid; no engine RNG.
15. Performance: hotel adds O(rooms) once per day and O(guests) events; cleaning O(idle cleaners) per minute; census O(1) from counters.

## 6. Tuning knobs (all in data)

Tier: `tier_population` 250/1200/4000/8500, `tier_content_min` .50/.60/.70/.75, `tier_wait_max_seconds` -/60/50/45, `tier_mix_max_share` -/-/.60/.50, `tier_hold_quarters` 2, `tier_grant` 150k/400k/1.2M/2.5M,
`census_minute` 1320, `peak_windows`, `amber_band`. Hotel: `base_occupancy` .60, `grade_mult`, `day_mult`, `booking_minute` 960, check-in base 1020 span 300, check-out base 540 span 120, `min_samples_hotel` 2,
prices 600/1000/3000, `clean_minutes` 20/30/45. Crew: `cleaners` 4, shift 480-1020. Money: room cost 6,000/10,000/28,000, upkeep 150/250/600; crew 20,000, upkeep 2,400; service lift 2,000 per segment, car 6,000,
upkeep 12 per floor and 120 per car; Security Post 25,000, upkeep 1,500; `finance_history_quarters` 12. Tune `base_occupancy` and prices before cleaner counts; tune cleaner counts before shift length. Payback
check: single 6,000 cost, `(3*0.6+0.75)*600 = 1,530` minus 150 upkeep gives 1,380 per quarter, 4.3 quarters (office 4.1 after upkeep): hotel is a comparable, not a better, investment.

## 7. Pacing and the integration test

**Retune proposed [D]:** `start_funds` 2,000,000 to **1,000,000** (loops C-1). With 2M the tower of the recipe is almost fully fundable in quarter 0 and tier III falls near
quarter 7 (about 19 min at 3x). With 1M the capital grows about 22 percent per quarter (office net 4,400 per 18,000; an apartment nets +12,000 at move-in): about 5.3M of tower from 1M takes 8 quarters, plus lease-up and
two hold quarters gives **tier II about quarter 4, tier III award at the settlement of about quarter 11 (12 quarters, 12 x 160 s = 32 real minutes at 3x)**, inside loops 4.4 (Q9-Q13) and the 30-40 minute target.
M2 occupancy (6 per office, 2 per apartment) and rent 5,000 are **not** changed. Calibration lever order if the first green run misses: start funds (+-200k about 1.3 quarters), then office rent (4,500-5,500), then hotel prices.

**Recipe** (`tests/integration/sim/test_tier3_session.gd`, funds from a fixture, builder script is greedy and deterministic: each 06:00 it builds the next item in `recipe_order` while `funds >= cost + 50,000`):
- Lot x 0-119. Lobby 120 wide. Every slab 120 wide. Three public shafts at x = 37, 58, 79 (0-27, 28 floors), cars 2 each, then 4 when the next office floor is built (stops: 0 and every floor).
- Floors 1-27: **food** floors 6 and 13 (8 snack bars each); **apartment** floor 21 (6 apartments); **service** floor 22 (Cleaning Crew x2, Security Post, built the day tier II unlocks); **hotel** floors 26 and 27
  (10 singles + 10 doubles each = 40 rooms); all other 21 floors are **office** floors with 10 offices (floors 23-25 with 9, where a service shaft column at x = 112 runs 22-27, 6 segments, 1 car, built at tier II).
- Totals at completion: 207 offices (1,242 workers), 6 apartments (12 residents), 40 rooms (about 0.6 x 60 = 36 guests booked), population about 1,290 against gate 1,200.
- Stairs: floors 1-4 reached by stairs before lifts exist; floor 5+ only via shafts (M3 rule).
- Run: up to 14 quarters (56 days) headless at the real minute step.

Assertions: (a) `TierState.current == 2` at an award quarter in **[3, 6]** and `== 3` at an award quarter in **[9, 13]** (the exact quarter is recorded on the first green run, then frozen; band stays as a sanity check);
(b) the award quarter has `hold_count` reached 2 and `security_active`; (c) every unlock fires once and `LOCKED` is returned for tier II items before the award; (d) at the award, Size >= 1,200, Content >= 0.60,
Wait <= 60 s for the two quarters before; (e) two runs give an identical ledger, tier history and population trace; different step slicing gives identical results; (f) the run takes at most `quarters * 160 s`
of simulated real time at 3x (`game_minutes / (36 * 60)`), i.e. between 27 and 37 minutes at 3x for the frozen quarter.
**Risk, flagged:** lift capacity is the unproven piece. 1,242 workers arriving in a 60-minute jitter window is about 20 per minute against three 28-stop shafts; M3 FL3 gives about 1.4 persons/min per 4-car shaft with all stops, so the
recipe needs zoned stops (shaft A stops 0 and 1-13 only, B 0 and 14-27 skipping 1-13 with `up_peak`, C all). The implementer calibrates the stop lists and car counts on the first run (cost of 3 shafts x 8 cars is only 192,000) and freezes them
here; if Wait <= 60 s is unreachable at 1,200 with 3 shafts the levers are `tier_wait_max_seconds`, `car_capacity` and a 4th shaft, **not** stress numbers.

## 8. Data schema (defaults)

```json
// assets/data/prestige_tiers.json
{"tier_hold_quarters": 2, "census_minute": 1320, "amber_band": {"size_frac": 0.85, "content_pts": 0.10, "wait_mult": 1.25, "mix_pts": 0.05},
 "peak_windows": [{"from": 420, "to": 570}, {"from": 990, "to": 1110}], "finance_history_quarters": 12, "flat_band": 0.02,
 "content_types": ["office", "apartment", "snack_bar", "hotel_single", "hotel_double", "hotel_penthouse", "cleaning_crew"],
 "tiers": [
  {"tier": 2, "size": 250,  "content": 0.50, "wait": null, "mix": null, "build": [],                 "grant": 150000},
  {"tier": 3, "size": 1200, "content": 0.60, "wait": 60,   "mix": null, "build": ["security_post"],  "grant": 400000},
  {"tier": 4, "size": 4000, "content": 0.70, "wait": 50,   "mix": 0.60, "build": ["penthouse_critic", "clinic", "recycling_plant"], "grant": 1200000},
  {"tier": 5, "size": 8500, "content": 0.75, "wait": 45,   "mix": 0.50, "build": ["transit_hub", "sky_lobby"], "grant": 2500000}]}
```
```json
// assets/data/simulation.json : new sections
"hotel": {"base_occupancy": 0.60, "p_max": 0.95, "booking_minute": 960, "min_samples_hotel": 2, "guest_start_stress": 0,
  "grade_mult": {"green": 1.0, "amber": 0.75, "grey": 0.9, "red": 0.4}, "day_mult": {"weekday": 1.0, "weekend": 1.25},
  "checkin": {"base": 1020, "span": 300}, "checkout": {"base": 540, "span": 120}, "booking_slot": 7},
"cleaning": {"shift_from": 480, "shift_to": 1020, "problem_feed_unservable": true},
"staff": {"stairs_only_plus_staff_shafts": true}
```
```json
// assets/data/facilities.json : new tabs and entries (all tier 2; costs and upkeep per quarter)
{"id": "hotel", "name": "Hotel"}, {"id": "services", "name": "Services"}
{"id": "hotel_single", "name": "Hotel Single", "kind": "facility", "tab": "hotel", "tier": 2, "width": 4, "floors_tall": 1, "cost": 6000, "floors": "above", "color": "#C9A0DC",
 "sim": {"role": "guest", "occupants": 1, "price_per_night": 600, "clean_minutes": 20, "upkeep_per_quarter": 150}},
{"id": "hotel_double", "width": 6, "cost": 10000, "sim": {"role": "guest", "occupants": 2, "price_per_night": 1000, "clean_minutes": 30, "upkeep_per_quarter": 250}},
{"id": "hotel_penthouse", "width": 10, "cost": 28000, "sim": {"role": "guest", "occupants": 2, "price_per_night": 3000, "clean_minutes": 45, "upkeep_per_quarter": 600}},
{"id": "cleaning_crew", "tab": "services", "width": 14, "cost": 20000, "sim": {"role": "staff", "occupants": 4, "upkeep_per_quarter": 2400}},
{"id": "service_lift", "kind": "shaft", "tab": "services", "width": 4, "floors_min": 2, "floors_max": 30, "cost": 2000, "staff_only": true,
 "sim": {"cars_min": 1, "cars_max": 8, "car_cost": 6000, "upkeep_per_floor_per_quarter": 12, "upkeep_per_car_per_quarter": 120}},
{"id": "security_post", "tab": "services", "width": 14, "cost": 25000, "sim": {"role": "guard", "occupants": 2, "upkeep_per_quarter": 1500}}
```
(The hotel_double, penthouse, crew, lift and post rows abbreviate fields identical to `hotel_single`; the implementer writes all fields. Comments are for this spec only. `rules.start_funds`: 1000000.)

## 9. Acceptance criteria and unit tests

Location `tests/unit/sim/` (gdUnit4, deterministic, fixtures from dictionaries):

| Test file | Cases |
|---|---|
| `test_prestige_config.gd` | Defaults load; tier rows ascending; gates inclusive; unknown build id evaluates unmet; facility `tier` field read; LOCKED for tier above current |
| `test_census.gd` | Components counted at 22:00; workers counted on the weekend; booked guests counted, staff and guards not; role counts stored; quarter mean of 4 values (1221.25 example) |
| `test_tier_check.gd` | Tier gates: Size 249/250, Content 0.4999/0.50, Wait 60/61, exact-gate pass; hold 1 then miss resets; two quarters award; build unmet blocks award and keeps pending; one tier per check; no demotion; n/a content or wait fails; grant posts next 06:00 once; IV/V rows unmet without error |
| `test_wait_window.gd` | Only boardings inside peak windows and weekdays count; staff shafts excluded; mean seconds (50 s example); 0 boardings gives n/a |
| `test_hotel_booking.gd` | FH1 values (0.5625 -> 56, min 0.24, max 0.75 with defaults); same hash twice; different rooms differ; dirty room loses the night and counts; unreachable room skipped; grade multiplier from previous quarter |
| `test_hotel_stay.gd` | Full cycle: CLEAN, BOOKED, OCCUPIED, DIRTY, CLEAN with exact times; income once at check-out; failed check-in cancels without income; bulldoze mid-stay removes guests; guests removed at check-out; population conserved |
| `test_hotel_eval.gd` | Score 72 example; lost nights lower `S_svc`; grey under 2 samples; red does not vacate; red lowers next quarter bookings |
| `test_cleaning.gd` | Job order by floor distance then x then uid; 20/30/45 minute durations; shift start and end finishing the room; no route marks unservable; room needing floor 5+ blocked without service lift; FC1 gives 28; cleaners never count in Size |
| `test_service_lift.gd` | Segment rules and costs as M3 with staff data; same-id merge only; staff may use it, guests and workers may not; public shaft refused for staff; staff boardings excluded from Wait; no car adds no edges |
| `test_security_post.gd` | `security_active` needs completed footprint and reachability; Not rated and not in Content; guards not in population; two posts equal one for the tier build flag |
| `test_tower_report_model.gd` | Requirement rows green/amber/red at band edges; nearest unmet flagged; "Holding k of 2"; population by role matches census |
| `test_finance_ledger.gd` | Construction and refund lines; categories sum to net; closing funds chain; 12-quarter history trims oldest; trend arrow band; grant in the next quarter |
| `test_prestige_determinism.gd` | Same ledger, tier history, census trace twice; 1x vs 10x slicing identical |

Integration `tests/integration/sim/test_tier3_session.gd` as section 7. Acceptance: all pass in CI; 1,300-person tower holds 60 fps at 10x; no tier, hotel or cleaning number exists outside the three data files.

## 10. UI list (Part B, mockups `design/ui/mockups/src/07-tower-report.html` and `08-finance-report.html`)

- **Top bar**: tier badge (numeral and name), progress bar to the next tier, tooltip with unmet items and "Holding k of 2"; auto-pause unlock panel at an award.
- **Tower report window**: population by role (worker, resident, guest, visitor; staff apart), tier progress meter with each requirement as a green/amber/red row (Size bar, Content %, Wait s, Mix,
  Build checklist with cost of the missing item), nearest unmet highlighted; jump-to buttons for unreachable or unservable items.
- **Finance report window**: per-quarter table (income and costs by category, net, closing funds), quarter selector, trend graph of the last 12 quarters (net, income, costs), colour-blind safe palette.
- **Build bar**: tabs Hotel and Services, locked items show "Tier II" and stay greyed with the LOCKED reason; room ghosts show their fixed footprint (GDD 4).
- **Right dock** (extends the facility panel): hotel room state, last grade, nights sold and lost; Cleaning Crew job list; Security Post status.
- **Problem feed** entries: "room dirty at booking time", "no staff route to room", "tier requirement met".
- Hotel room and cleaner art: M4 placeholder rectangles and tinted staff sprites; final art is out of scope.

## 11. Evidence screenshots (`production/qa/evidence/`) and decisions for sign-off [D]

Screenshots: build bar with tier II items locked then unlocked; tier-up unlock panel; Tower report with mixed green/amber/red rows and "Holding 1 of 2"; Finance report with a 6-quarter trend; hotel floor
with a booked, occupied and dirty room; a cleaner using a service-lift queue; Security Post info panel; the tier III award frame of the integration run.

Decisions needed:
1. Retune `start_funds` to 1,000,000 (loops C-1); M1-M3 tests that assume 2M set funds by fixture.
2. Keep M2 occupancy (6 per office, 2 per apartment) and Size 1,200; the tier III recipe needs 21 office floors on the full 120-cell lot.
3. Census at 22:00 and guests counted by tonight's bookings (loops: 14:00, checked-in).
4. Staff use only stairs and service shafts; public lifts are closed to cleaners.
5. Hotel numbers: 60 percent base occupancy, prices 600/1000/3000, booking roll at 16:00, red room does not vacate (bookings x0.4).
6. No demotion; grants 150k and 400k at tier II and III.
7. Wait measured in fixed peak windows (07:00-09:30, 16:30-18:30) rather than M3 time blocks; public shafts only.
8. Security Post is not simulated (guards are data only), Not rated, presence-only effect.
9. Construction and refunds appear as ledger lines from M4 (finance report needs them).
10. Lift capacity for 1,242 workers is unproven; the recipe's stop lists and cars are calibrated in Part A3 and frozen, with the Wait gate as a last-resort lever.
11. Registry candidates (need a yes): `tier_hold_quarters`, `census_minute`, `peak_windows`, `booking_minute`, formula `tier_qualifies`.
