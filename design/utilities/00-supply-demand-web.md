# Utilities 00: The Supply and Demand Web (backbone)

Status: DRAFT for director review (systems-designer, 2026-12-18). Design only. Open choices **[D]** in section 8. Read: BRIEF, 01, 02, 06, 07, `facilities.json`, `simulation.json` (stress, evaluation, schedules), GDD s4/s5/s6/s8/s8b/s9, `realism-density-economy`, `two-clock-occupancy-gates`. Not read: 03, 04, 05. Balance: **NOT ASSESSED**, no bot data for any number here; every number is a data default in a new `assets/data/supply_demand.json` (shared curves only; room numbers stay in the sibling files).

Principle (Tsuda): it is a tycoon game. Every room **produces** something and **consumes** something; a gap in one place must visibly hurt someone in a place the player can trace.

## 1. Unifying model

Four need classes. One record per consumer and need: `fill` (0..1, served / demanded, 1 when nothing demanded).

| Class | Needs | What a gap means | Owned by |
|---|---|---|---|
| LINE | power, water (hard); gas, internet (soft) | room works or not | 01 (its own effects, **not** in U below) |
| SLOT | meals, shopping, groceries, entertainment, parking, lift capacity | people turned away or give up | this doc (lift: existing Wait) |
| ERRAND | cleaning round, laundry, parcels, concierge, valet, bell | errand late (S_svc) | 02, 06 |
| COVER | repair, security, fire | nothing daily; changes event outcome | 02, 07 |

Each room is a **node**: Needs (in), Provides (out), Capacity (per day, derived), Reach (floors, plus the existing `lunch_trip_max_minutes` 40 walk limit), Shortage consequence. Consumers pick the nearest supplier in reach with a free seat (existing behaviour); a supplier out of reach is a shortage even if it exists.

## 2. Node table (every room in `facilities.json` plus all new)

Cap = seats x (window span + `seat_wait_max` 15) / dwell, per window, from existing data. "U" = feeds the chronic shortage score (3.3).

| Node | Needs | Provides | Cap/day | Reach | Shortage consequence |
|---|---|---|---|---|---|
| lobby, floor, sky_lobby, stairs, escalator, lift, express_lift | power (escalator, lifts) | entry, trips, lift capacity | existing | 4 / 6 floors, shaft | existing Wait gate and stress; power loss freezes lifts (m6) |
| office | power, water (hard); net (soft); meals 0.6, floor round 0.2, parcel 0.1, concierge 0.1 (U) | rent, **footfall** (workers to shops) | demand 2 per room | meals 5 floors | stress, eval penalty, productivity loss (3.4) |
| apartment, condo | power, water; groceries 0.30, shopping 0.15, entertainment 0.20, round 0.10, laundry 0.10, parcel 0.10, concierge 0.05 (U) | sale once, residents (evening and weekend footfall) | demand 1 | groceries 8, shopping 12, ent. any | stress, eval penalty, move-out via existing red rule |
| hotel single/double/penthouse, critic | power, water; meals 0.25, clean/linen 0.25, bell 0.15, concierge 0.15, valet 0.10, ent. 0.10 (U) | nightly rate | per room | meals 5 | existing grade_mult (amber 0.75, red 0.4); rating |
| snack_bar | power, water; footfall | meals | 6 seats x 75 / 30 = **15** | 5 | quiet: income only (3.5) |
| bistro | power, water, gas (soft); footfall | meals, evening dining | 10 x 165 / 50 = 33 per window | 8 | gas missing: visit price x0.5 (01) |
| boutique (clothing) | power, water, net (soft); footfall | shopping | 3 seats, dwell 25 | 12 | quiet |
| event_hall, cinema, sky_garden | power, water; footfall | entertainment | 25, 25, 40 seats | any | quiet |
| clinic | power, water, net (soft); footfall | day services | 4 seats | any | quiet |
| car_park, transit_hub | power; drivers | parking 12 / 25 (valet x1.25) | 12 / 25 | street | drivers leave (06) |
| recycling_plant, plant_room | power, water (plant_room none) | upkeep cut; backup power (m6, 01) | n/a | tower | none new |
| cleaning_crew | power, water; lift | cleaning round, hotel clean, linen carry (4 Cleaners) | per shift | 40 | unserved floors scruffy (02) |
| maintenance_room | power, water; service lift | repair cover, 4 trade seats | jobs per shift | 20 | no cover: contractor at 1,440 min, *lost* (02) |
| security_post | power, water; service lift | response cover, 2 guards | per shift | 30 | burglary *lost* (07) |
| service_lift | power | staff trips | existing | shaft | staff delays; one Shortage row |
| power_station, water_pumphouse, gas_meter_room, data_hub | basement, shaft | line supply 400/300/100/200 | per 01 | network | rooms DOWN/SHED (01) |
| utility_shaft | none | line carriage | cap per edge | floors | rooms NONE |
| laundry | power, water; linen | wash, `clean_minutes` 30 to 20 | 3 Launderers | tower | cleans revert to 30 (06) |
| parcel_room, locker bank | power | parcels | 40 lockers | tower | door delivery loads lifts (06) |
| concierge, valet, bell desk, security_desk, info_kiosk (lobby items) | power; staff | errands, routing, prevention | queue 4 | lobby floor | missing/poor keys (06, 07) |
| decor (plant, bench, sculpture), cameras, locks, alarms, patrol (add-ons) | power for electrical ones | polish; deterrence and detection | n/a | 20 m / 3 floors | off in power cut (07) |
| **grocer** (proposed, tier II) | power, water; footfall | groceries | 8 seats, dwell 15, 1 window 180 min = 104 | 8 | residents' unmet groceries |
| **restaurant** (proposed, tier IV) | power, water, gas (soft); footfall | dinner, business meals | 16 seats, dwell 60 | 12 | quiet |
| **furniture store** (proposed, tier IV) | power, water; footfall | move-in spikes, shopping | 4 seats, dwell 40 | any | quiet |

Proposed rooms are sketches for the director's retail wish: placeholders cost 14,000 / 40,000 / 30,000 and upkeep 500 / 1,600 / 900; price per visit 40 / 110 / 260. Clothing is the Boutique relabelled; Lunch Counter is the Snack Bar (display only, ids stay).

## 3. Shared mechanics

### 3.1 Demand by schedule
Demand uses existing windows: office lunch `base 720 span 60`, `lunch_minutes` 30; residents `come_home` 1080 span 180 (groceries, shopping) and weekend `go_out`; shops use their own `windows`. Trips that are probabilistic use SimHash slots, not engine RNG. New: `grocery_trip_p` 0.5 per resident per day, `shop_trip_p` 0.3.

### 3.2 Capacity, queue, unserved
Capacity is physical seats and the existing queue: a person who waits more than `seat_wait_max` 15 or finds no supplier in reach is **unserved** (skips lunch, existing `no_lunch_stress` 5 to that person). Cap per window above is a **forecast** for the build preview only; the report uses **observed** counts.

### 3.3 Fill, U and effects
`fill_n = served_n / demanded_n`. `fill_s_n = a * fill_today + (1 - a) * fill_s_yesterday`, a = `fill_alpha` 0.5. `U = sum_n w_n * (1 - fill_s_n)` over the consumer's weights (section 2; weights sum to 1; absent suppliers contribute 0, see 6).

| Symbol | Type | Range | Description |
|---|---|---|---|
| fill_n | float | 0-1 | Served share of need n today |
| w_n | float | 0-1 | Weight per consumer kind (data) |
| U | float | 0-1 | Chronic shortage score of a facility |
| stress_per_U | float | 30 | Added to the facility's stress target |
| svc_pen_per_U | float | 40 | Service points removed before `w_service` 0.4 |
| prod_loss_max | float | 0.15 | Office rent loss at U = 1 |

Effects (all read the one `fill_s` table, nothing parallel):
1. **Stress** `+ min(shortage_stress_cap 25, stress_per_U * U)` into the existing per-person stress model, tag `need`. The existing per-person `no_lunch_stress` stays.
2. **Evaluation**: `service_score -= svc_pen_per_U * U` before `w_stress 0.6 / w_service 0.4`. Existing rule applies unchanged: red (below `amber_min` 40) for `red_quarters_to_leave` 2 quarters means the tenant leaves, `relet_days` 4. No new leave rule.
3. **Productivity** (offices): `rent_mult = 1 - prod_loss_max * U`, applied to the day's rent accrual, floor 0.85. Hotels and visitor shops already scale by `grade_mult`; keep that, add nothing. Range 0.85-1.00.
4. Output range: U 0-1; stress add 0-25; rent_mult 0.85-1.0. With every need at 0 fill, an office loses at most 15 % of rent and about 24 service points.

### 3.4 Shops: footfall
A shop's need is customers: `footfall_fill = clamp(visits_day / (0.5 * v_day), 0, 1)`. Low footfall changes **nothing mechanical** beyond the existing `visits` income and `grade_mult`; it shows as "Quiet" in the report and in the info panel with the cause (few workers or residents within reach). This keeps the existing visit pull and avoids a shop death spiral.

### 3.5 Reuse map
Wishes (8b): an unmet need above Short (`fill_s` < 0.6) spawns its wish type (existing "Snack Bar within 5 floors"). Complaint list: same keys (section 4). Feed lines and `event` flags: existing.

## 4. Shortage Report (one concept for the tower report and the complaint list)

A derived table, rebuilt each 06:00 tick, never stored state. One row per (need, cause):

`{need_id, class, severity 0-3, affected: {facility_kind, facilities, people, floors[]}, amount: {demand, capacity, unmet, unit}, reach_floors, root_cause, since_day, trend, fix: {build_id, hint_floors}}`

| Severity | Rule |
|---|---|
| 0 OK | fill_s >= 0.9 |
| 1 Watch | 0.6 to 0.9 for under `need_grace_days` 3, or a COVER need with exposed consumers |
| 2 Short | fill_s < 0.6, or Watch for 3 days |
| 3 Critical | fill_s < 0.3, hard line DOWN, or Failing service |

Rows sort by `severity * people * w_n`, top `report_rows_max` 8. **Exposure rows** (COVER): "12 floors, 24 offices have no repair cover within 20 floors": a warning with no penalty yet. **Root cause**: priority line > lift or service lift > supply; downstream rows are tagged `caused_by` and add no extra penalty. Complaint keys use `need.<id>.<short|critical|exposed>`; existing `svc.missing.*`, `svc.poor.*`, `complaint.burglary_*` are aliases (missing = Short with no supplier built, poor = supplier Failing). Strings belong to the writer; severity 2+ rows feed the complaint list, at most the existing `wish_open_cap` 5 open.

## 5. Worked examples

**One lunch counter, one office floor.** 11 offices x 2 = 22 workers, one Snack Bar (cap 15). `fill` = 15/22 = 0.68, 7 unfed. Weights: meals 0.6, others served. `U = 0.6 * 0.32 = 0.19`.
- Stress target +5.7; each of the 7 unfed also +5 once a day (average +1.6).
- Evaluation: service -7.7, eval about -3.1 points: stays green if it was 70+.
- Productivity: rent x(1 - 0.15 * 0.19) = 0.971; 11 x 5,000 x 0.029 = **-1,600 per quarter**.
- Report: Short? fill_s 0.68 is Watch for 3 days, then Short: "Meals: 22 wanted, 15 served, 7 unfed, floor 12, reach 5 floors; build: Snack Bar".
- Fix: second bar, cost 12,000, upkeep 400 per quarter, sells 7 x 60 x 2 days = 840 per quarter, recovers 1,600 rent. Net +2,040 per quarter, payback about 6 quarters.
- No bar at all: U 0.6, stress +18, eval about -9.6, rent -9 % (-4,950 per quarter). Never red from lunch alone.

**Food is a profit centre.** A bar sells 15 x 60 x 2 = 1,800 per quarter against 400 upkeep, so meeting demand pays and shortage costs stay moderate. Check: about 7 offices per bar means roughly 1 bar per 8 office rooms of floor space; if heavy, tune seats or dwell, not the penalty.

**Residents, groceries.** 290 residents x 0.5 = 145 trips a day vs one Grocer 104: fill 0.72, U = 0.30 * 0.28 = 0.084, stress +2.5. A second Grocer is a quiet upgrade, not an emergency.

## 6. Anti-frustration and guardrails

1. **Warn before penalty**: Watch for `need_grace_days` 3 (about 1.5 quarters) before any stress, eval or rent effect; then the effect ramps over `ramp_days` 4.
2. **Introduce slowly**: a need counts for a consumer only after its supplier room is **unlocked** and the player has seen one tooltip or feed line; `needs_intro_quarters` 2 after unlock at ramp 0.5. No penalty for something the player cannot yet build. Tutorial: only meals and lines at tier I, and a pinned Report row "Lunch" with fix hint. Power and water are hard line needs from tier I (Tsuda, 2026-12-18): they stop a room from opening, so they sit outside this need-grace rule and are eased in by the starter core (01 section 12); gas and internet (tier IV) follow this rule.
3. **No single-cause red**: tuned so one need at fill 0 leaves an otherwise 70+ facility amber at worst (checked in sim); two needs or a hard line can red it.
4. **No death spiral**: demand shrinks with tenants (negative feedback); the rent floor 0.85 and stress cap 25 are hard; EWMA forgets in about 2 days; shop footfall does not feed shop grade; a leave names its cause in the report; cascade root-cause suppression (section 4).
5. **Cumulative operating cost**: each doc claims "under 1 %" alone. Sum of line upkeep (about 5,400 plants), staff (about 6,000 to 12,000), services (about 5,650), security (about 3,000), conduits (about 5,000) is **not assessed**. Rule: total new opex <= `opex_share_cap` 12 % of trailing gross income at tier III and above (tier I and II bands are in 03 section 7), and 03 owns the check; bots place the full stack at tiers III and IV, 3 seeds, award quarters within +1 of run-013/014, Landmark margin (8 %) held.
6. **Content cushion**: tier gates need Content 70 to 80 % on about 730 to 1,000 people. Total non-tenant Content bonus (lobby polish 0.024, services +3) capped `content_bonus_cap` 0.04; a tower with supply >= 1.2 x demand must lose no Content to this doc.
7. **Small population**: weights and caps are per facility; verify no green/amber flapping (`min_samples` 2).

## 7. Conflicts between sibling docs, with resolutions

| # | Conflict | Recommended resolution |
|---|---|---|
| 1 | **Quarter length**: m6 divides by 4; 01 and 07 read `days_per_quarter` (2 now); 01's `loss_q_per_hour` assumes 4 | One data value read by all; express loss as a fraction of a game day of income; re-derive m6 guard days |
| 2 | **Hash slots**: m6 8-15 (07 says 11-15); 01 and 07 both claim 16-19; 06 uses named keys; `visits.hash_slots` count 8 | Allocate in one registry: 01 16-19, 07 20-23, 06 24-27, this doc 28-31. Confirm the visit-slot namespace is separate |
| 3 | **Cleaning crew scope**: 02 floor rounds; 06 laundry linen carry; 01 forbids utility jobs; `occupants` 2 vs 4 | Crew = hotel rooms, floor rounds, linen carry, pests; nothing else. `occupants` 4 (02 D7). Linen ranks below dirty rooms |
| 4 | **Unlock tiers**: Concierge II (06) vs III (07); Plant Room III vs Power Station II | Concierge III (needs visitors); Plant Room unchanged; document the table once in `prestige_tiers.json` |
| 5 | **Lobby items vs rooms**: slots of 2 m (07), "6 cells" and `lobby_item_slots` (06); concierge 8,000 / 900 (06) vs 12,000 (07) | One slot model, 2 m. Round items to even sizes: concierge 6, valet 6, bell 4, locker 4, desk 4. 06 owns cost 8,000. Staffed items ground lobby only in v1; items are not rooms |
| 6 | **Guard staff**: Post 2 guards (existing), Desk 1 guard, Night toggle, role `guard` skipped by `facility_sim.gd` | One staff table with `trade` (electric, plumbing, gas, network, clean, security, service); guards spawn per 07; one dispatch engine and priority: intruder inside, class 3 utility, booked-clean, errands |
| 7 | **Upkeep wages**: 600 per seat (02), wage_share 0.85 inside upkeep (06), desk 750, Post 1,500 for 2 | One rule: `upkeep_per_quarter` is the one charge; seat wage 600, guard 750; ledger **view** only: `staff` with sub-lines technical, cleaning, security, service. No double charge |
| 8 | **Staff routes**: Porter uses public lifts (06 D5); staff otherwise service lift (02 D5) | Escort exception only for the Porter; service lift capacity gets its own Report row |
| 9 | **Stress counting**: outages excluded (01, m6), service stress counts (06 D7), crime counts (07 D3) | Rule: counts in evaluation iff the player could have built it away; excluded only during a pinned event window |
| 10 | **Event grace**: m6 4 quarters vs 01 3 quarters per utility | One global `event_grace_quarters`; per-event override listed |
| 11 | **Stress units**: per hour (01), per day (06), once + per day (07) | Acute events keep their rates; chronic needs use 3.3; one tag `source` per row so the info panel can sum |
| 12 | **Net rent mult 0.85** (01) vs productivity | LINE needs stay out of U; no double count |
| 13 | **Data files and [D] numbers**: five JSON files, every doc has D1... | Room numbers stay in owners, shared curves here; prefix [D] by doc (`[02-D3]`) |
| 14 | **Power cut** hits cameras, lobby items (07, 06), Power Station (01) | One power-state flag per room read by all |
| 15 | **Info kiosk (07) vs Concierge (06)** both cut arrival stress | Take the max, never stack |

## 8. Open choices [D]

- **[D1] Productivity form**: (a) continuous rent_mult from U, cap 0.15 (recommended: Tsuda's "work worse" shows before a grade flips); (b) only the existing grade_mult style (green 1.0, amber 0.95, red 0.85), no effect until a grade flips; (c) stress only.
- **[D2] Retail set**: (a) Grocer now, Restaurant and Furniture Store at tier IV (recommended); (b) all three tier III; (c) Grocer only.
- **[D3] Shop demand**: (a) keep global pull, add Quiet label (recommended v1); (b) catchment pull by floors in reach (more logical, more tuning, re-run needed).
- **[D4] Report location**: (a) a Shortages tab in the tower report plus a feed pin for severity 3 (recommended, ux-designer confirms); (b) feed only.
- **[D5] Packed lunch**: (a) none, every worker eats out as today (recommended: matches the sim); (b) `packed_lunch_share` 0.25 to soften early game.
- **[D6] Supply ratio check**: (a) bots must hold fill >= 0.9 with 1.2 x supply (recommended); (b) leave to playtest.
- **[D7] Ageing lines** (01 D3): unchanged by this doc; recommend load stress only.
