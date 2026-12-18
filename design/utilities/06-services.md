# Utilities 06: Building Services (Concierge, Laundry, Valet, Parcels, Bell Desk)

Status: DRAFT for director review (game-designer, 2026-12-18). Design only, nothing built. Open choices are **[D]** (section 9).
Director Tsuda (voice): "concierge services, laundry services, valet parking, I want you to conceptualize the game loops."
Read: BRIEF, 02-maintenance, 03-economy, GDD s8b, `facilities.json` (`security_post`, `car_park`, `transit_hub`). Not read: m4 hotel spec, M6 text; complaint-list schema is another thread (keys here are proposals). Security, cameras and theft are a separate doc; this one only shares the lobby (s7).

## 1. Overview and fantasy

A **service** is something the tower does for people, not a room they rent. Five: **Concierge** (lobby desk), **Laundry** (back-of-house room), **Valet** (Car Park attendant), **Parcel Room** (mail), **Bell Desk** (porter, hotel). They follow the maintenance pattern (02): the player places and pays, staff work automatically, walk and ride at real pace, nothing needs a click, every failure ends in a recorded outcome. Pillars: "feels real, not a simulation" (you see the bag carried, the car parked), "no twitch pressure", and the Wishes rule that a complaint points at a fixable thing. Fantasy: you run a building with a reputation; guests step out of a lift and their bags are already moving. MDA: Fantasy, Expression; SDT Competence (clear cause per complaint), Autonomy (optional, any mix viable).

## 2. Shared rules

1. **Optional.** No service blocks tier awards or rent. Absence adds mild stress and caps bonuses, never removes people (protects the 8 % Landmark margin, 03 s1).
2. **Placement kinds** (fixed footprints, GDD s4): **room** (floor slot), **lobby item** (placed in the lobby or sky lobby, width in cells, `lobby_item_slots` 6 per lobby plus 1 per 10 cells over 20), **hire** (staff attached, no footprint).
3. **Staff**: role `staff`, tag `service`, offsite outside shift, not in census. Wages sit inside `upkeep_per_quarter` (03 D2), shown as ledger `staff_service` with `wage_share` 0.85. They use the staff planner (02): stairs up to 4 floors plus service lift; lobby-floor work is walking.
4. **Errands** are visible trips, queued per service, picked oldest first, then nearest, then uid. Class-M pace (02 s7), no teleporting.
5. **Service Score** `S_svc` 0..100 per service = on-time errands over errands in the last `score_window_days` 2. Good >= 70, Strained 40-69, Failing < 40. With 0 errands it keeps the last value.
6. Demand rolls use SimHash slots `svc_demand_<id>`, no engine RNG.
7. **Complaints**: each service yields `svc.missing.<id>` (demand exists, no service) and `svc.poor.<id>` (built but Failing). Section 7.

## 3. The five services (all tunables in `assets/data/services.json`; ids go in `facilities.json`)

| Id | Placement | Tier | Footprint | Cost | Staff | Upkeep per quarter |
|---|---|---|---|---|---|---|
| `concierge_desk` | lobby item | II | 6 cells | 8,000 | 1 Concierge | 900 |
| `laundry` | room | III | 14 x 1 | 22,000 | 3 Launderers | 1,800 |
| `valet_stand` | lobby item, street lobby, needs Car Park | III | 5 cells | 6,000 | 2 Valets | 1,200 |
| `parcel_room` | room, or locker bank item | III | 14 x 1 / 4 cells | 15,000 / 5,000 | 1 Clerk / none | 700 / 150 |
| `bell_desk` | lobby item, needs Hotel | III | 5 cells | 7,000 | 2 Porters | 1,100 |

### 3.1 Concierge Desk
- **Demand**: `concierge_ask_chance` 0.35 per visitor, 0.50 per new hotel guest, residents 0.05 a day.
- **Visible**: person queues (max `desk_queue_max` 4), talks `ask_min` 3 game min, then is routed to the nearest shop or food venue with free capacity instead of wandering. Shift 08:00-20:00, closed sign otherwise.
- **Payoff**: visitor spend x`concierge_spend_mult` 1.10 on routed visitors; Hotel rating +`concierge_rating_bonus` 4 at checkout; lobby wait stress -1 per hour.
- **Failure**: queue over max, person gives up (stress +3, no bonus).
- **Ladder**: L2 Concierge Lounge (tier IV, 18,000, upkeep +600, second Concierge, queue 8, rating +7). L3 Private Suite (tier V, 40,000, +1,500, spend x1.20) **[D2]**.

### 3.2 Laundry
Two loops in one room: hotel linen and resident wash.
- **Demand**: each checkout makes 1 linen bag; each Apartment or Condo files a wash request at `wash_chance` 0.20 a day (bag icon at the door, picked up by 12:00, returned by 18:00 next day).
- **Visible**: a Cleaner carries the linen bag to the laundry by service lift (a sub-job of the Cleaning Crew, 02 s9); a Launderer collects resident bags in rounds (`round_min` 20, `bag_batch` 6), machines run `wash_min` 120 with a progress ring, then a return round.
- **Payoff**: with a Good Laundry `clean_minutes` falls 30 to 20 (more rooms ready at check-in); `wash_fee` 6 per bag; residents with wash -2 stress a day.
- **Failure**: backlog over `linen_backlog_max` 2 bags per room-day: cleans revert to 30 min, feed line "Hotel linen short"; resident bag unreturned 36 game hours is a complaint.
- **Ladder**: L2 Industrial Laundry (tier IV, 30,000, +1,200, `bag_batch` 12, `wash_min` 90). L3 Dry Cleaning Counter (tier V lobby item, 4 cells, 9,000, +500, `drycl_fee` 14) **[D6]**.

### 3.3 Valet Parking
- **Demand**: car arrivals at the Car Park (12 spaces, fee 24). `valet_take_rate` 0.60 of drivers use valet when a stand exists and spaces are free.
- **Visible**: car stops at the lobby drop-off, Valet takes the key, walks to the Car Park and back (`park_min` 6), ticket handed over; on leaving the visitor asks at the stand and the Valet fetches (`fetch_min` 8). No valet: driver parks and walks as today.
- **Payoff**: `valet_fee` 14 on top of the Car Park fee (ledger `service_fees`); Car Park effective capacity x`car_park_capacity_mult` 1.25 (12 to 15); drivers -2 arrival stress, hotel guests by car rate +2.
- **Failure**: drop-off queue over `valet_queue_max` 4: stress +2 per 10 min, driver leaves after 20 min (visit and fee lost).
- **Ladder**: L2 Garage Lift (tier IV, 35,000, +800, `park_min` 3, `fetch_min` 4). L3 Transit Hub link (tier V, 12,000): Valet shuttles Hub arrivals (`shuttle_fee` 8), easing lobby and lift crush.
- Valets use ground and Car Park floors only, so they never load the service lift.

### 3.4 Parcel Room
- **Demand**: daily `parcel_chance` Apartment 0.15, Condo 0.20, Office 0.40, hotel guest 0.05; couriers arrive 10:00 and 15:00.
- **Visible**: without service the courier walks parcels door to door (long lift trips, busy lifts). With lockers (`locker_slots` 40, no staff) or a clerked room (`sort_min` 30) the courier drops once and residents collect on their way home.
- **Payoff**: about -`courier_lift_trips` 6 lift trips per courier visit, -1 stress per resident a day when Good.
- **Failure**: parcel waits over `parcel_wait_days` 2, or lockers full (courier reverts to doors, feed "Deliveries in the lifts").
- **Ladder**: L1 lockers, L2 room with Clerk, L3 Cold Store (tier IV, +4,000, +300): grocery parcels for residential.

### 3.5 Bell Desk
- **Demand**: every hotel check-in and check-out, `bag_count` 2 per guest (Penthouse 4).
- **Visible**: Porter takes bags from the street lobby or valet drop-off, rides with the guest (public lift allowed as an escort, **[D5]**), `carry_min` 6.
- **Payoff**: `porter_tip` 3 per bag trip to hotel income; Hotel rating +`bell_rating_bonus` 5 (with Concierge max +9); arrival stress -3.
- **Failure**: porters busy over 10 min, guest carries own bags, bonus lost.
- **Ladder**: L2 Luggage Room (tier IV, +3,000, day-visitor storage, fee 8). L3 Forwarding (tier V, +2,000, `forward_fee` 12 at checkout).

Full stack: capital about 58,000 and about 5,650 a quarter.

## 4. Formulas

- `S_svc = round(100 * on_time / max(1, errands))`; an errand is late after `late_after_min` (Concierge 10, Valet 12, Porter 10, Parcel 360, Laundry 1,440).
- Visitor spend multiplier `1 + (concierge_spend_mult - 1) * routed_fraction`; 60 % routed gives 1.06.
- Valet cash per quarter `visits * valet_take_rate * valet_fee * days`; 25 visits a day, 2 days: 25 * 0.6 * 14 * 2 = 420. Wash cash: 60 apartments at 0.2 a day, 2 days, 6 each = 144. Tiny on purpose: the pay is hotel turnover (+1.3 rooms a day in a 30-room hotel, estimate), rating and relief **[D3]**.
- Service stress per game day: `svc_stress_missing` 2, `svc_stress_poor` 3, tag `service` (counted in evaluation peaks, **[D7]**), capped `svc_stress_cap` 6 per person per day.

## 5. Loops

- **Micro (30 s)**: watch an errand, a guest steps off a lift and a porter takes the bags.
- **Meso (1 to 3 game days)**: a complaint appears, the player reads the service row, places or upgrades one thing, next day's score changes and the complaint clears ("Parcels cleared").
- **Macro (quarter)**: services lift hotel rating and visitor spend, feeding the report's Services row and Content.
- **Reinforcing**: service up -> rating and happiness up -> more stays and demand -> money for the next service. **Balancing**: wages scale with level, queues cap capacity, complaints expose overload.

## 6. Interactions

- **Wishes (s8b)**: new rows in `tenant_wishes.json`, wave "later" like `clean_corridor`, unspawned until the service is unlocked, only when unmet: `know_where` (Office, Hotel; Concierge Good on lobby floor), `fresh_linen` (Hotel; Laundry Good), `laundry_pickup` (Apartment, Condo), `parcel_shelf` (residential, Office), `car_help` (Hotel, Office; Car Park present, no Valet).
- **Hotel cleaning (02 s9)**: Cleaning Crew stays the cleaning variant. Laundry adds only linen carry and `clean_minutes` 30 to 20; dirty hotel rooms still rank first; a Failing Laundry reverts to 30.
- **Car Park**: Valet needs one, raises capacity, adds the drop-off. **Transit Hub**: Concierge routes Hub arrivals to venues; Valet L3 shuttle; Bell Desk L3 forwarding.
- **Maintenance (02)**: Laundry and repairs share the service lift, so heavy linen lengthens `response_min` (a visible trade-off). Power cut: lobby items freeze and raise no `svc.poor` while an event is pinned.
- **Evaluations**: tower report row "Services" = share of services with demand that are Good. `services_eval_bonus` +3 Content at tier V and Landmark when 3 or more are Good. No gate.
- **Security**: Concierge does not replace a guard. Theft and cameras belong to the security doc; this doc reserves lobby slots.

## 7. Complaint sources (proposed keys; stress per day, weight 1-3)

| Key | Trigger | Who | Stress | W |
|---|---|---|---|---|
| `svc.missing.concierge` | >= 10 visitors a day, no desk | Visitors, guests | 2 | 1 |
| `svc.poor.concierge` | Failing or >= 3 giveups a day | Visitors | 3 | 2 |
| `svc.missing.laundry` | Hotel, >= 6 bags a day, no Laundry | Hotel | 2 | 1 |
| `svc.poor.laundry` | backlog over max or bag late 36 h | Hotel, Apartments | 3 | 2 |
| `svc.missing.valet` | Car Park, >= 8 car visits a day, no stand | Drivers, guests | 2 | 1 |
| `svc.poor.valet` | queue over max or >= 2 giveups | Drivers | 3 | 2 |
| `svc.missing.parcel` | >= 20 occupied residential or offices, no parcel service | Residents | 2 | 1 |
| `svc.poor.parcel` | parcel waits 2 days or lockers full | Residents | 3 | 2 |
| `svc.missing.bell` | Hotel >= 10 rooms, no Bell Desk | Guests | 1 | 1 |
| `svc.poor.bell` | porter wait over 10 min | Guests | 3 | 2 |

A `missing` key fires only after its demand threshold (never nag an unbuilt hotel), one open complaint per key, clears the day the service is placed; a `poor` key clears after `complaint_clear_days` 1 of Good. The inspector sees the same keys as a checklist ("Concierge: present, Good"). Text strings are placeholders for the writer.

## 8. Edge cases

1. Desk off shift: closed sign, no stress, queued people served first.
2. Car Park bulldozed: stand shows "No parking", Valets idle, upkeep still charged (03 s3). New stand refuses placement without a Car Park.
3. Service lift unreachable or Laundry bulldozed: Cleaners cannot carry linen, cleans revert to 30, bags return next day, no money lost.
4. Locker overflow: door delivery, lift stress is real.
5. Two desks share a queue; the spend bonus and rating bonus do not stack (desks beyond two per lobby inert).
6. Skipping every service is viable; cost is capped stress, not lost population.
7. Night: services off shift raise no `poor` complaints; guests carry their own bags without stress.
8. Save/load: queues, scores, bags, tickets saved, no RNG state. Same `state_hash` at 1x and 16x.

## 9. Open choices [D]

- **D1 Count**: (a) five, phased: Concierge, Laundry, Valet first, Parcel and Bell later (**recommended**); (b) the director's three only; (c) add Doorman.
- **D2 Concierge L3**: skip for v1 (**recommended**) or ship.
- **D3 Valet payoff**: (a) small cash, throughput and stress (**recommended**); (b) fee 28 as a profit line.
- **D4 Hotel rating without Bell Desk**: (a) bonus only, no cap (**recommended**); (b) 4-star cap making Bell Desk mandatory.
- **D5 Porter lifts**: (a) public lifts as escort (**recommended**); (b) service lift only.
- **D6 Dry Cleaning**: (a) L3 counter in Laundry (**recommended**); (b) separate tier V room.
- **D7 Complaint stress**: (a) counts in evaluation peaks (**recommended**); (b) event-flagged, excluded.
- **D8 Linen lift contention**: (a) shared service lift (**recommended**); (b) dedicated linen shaft.

## 10. Economy guardrails

Services cost under 1 % of 03's tier V recurring income (estimate, 03 s7 assumptions), so the 6 to 10 % share band holds. Direct income is small by design. Not measured: balance-check **NOT ASSESSED, no data** (`services.json`, bot runs absent). Before locking: bots place services at tier III and IV, 3 seeds, award quarters within +1 of run-013/014, Landmark margin checked; new columns `staff_service`, `service_fees`, `svc_complaints`.

## 11. Dependencies

Provides: `staff_service`, `service_fees` ledger lines, `S_svc`, `svc.*` keys, wish conditions, report row. Requires: staff planner and service lift (02), Car Park, Transit Hub, Hotel and Cleaning Crew (M4), complaint-list schema, `tenant_wishes.json`, `pace` block. All tunables in `services.json` and `facilities.json`.

## 12. Acceptance criteria

Functional (unit tests, deterministic):
1. Good Concierge routes visitors; spend = `1 + 0.10 * routed_fraction`; no desk gives 1.0.
2. Valet: 60 % take rate, fee 14 booked, capacity x1.25, no Car Park refuses placement.
3. Good Laundry gives `clean_minutes` 20, Failing 30; linen carry is a visible trip.
4. Lockers overflow past 40 force door delivery.
5. Bell Desk adds tip 3 per bag, rating +5, cap +9 with Concierge.
6. Each `svc.missing.*` fires only past its threshold and clears on placement; each `svc.poor.*` clears after one Good day; stress cap 6.
7. New wishes spawn only when unmet and the service is unlocked.
8. Same `state_hash` at speed 1 and 16 and across save/load; no tunable outside `services.json`, `facilities.json`.

Experiential: a player reads one complaint and knows what to build within 20 seconds; no bag, car or parcel moves without a person; skipping services is a playable choice; a full stack makes the lobby busy, not cluttered; no service is called "a tax".
