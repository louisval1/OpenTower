# Utilities 07: Security, Lobby Items, Crime, Cameras

Status: DRAFT for director review (systems-designer, 2026-12-18). Design only. Open choices are **[D]** (section 11). Sources: BRIEF, 02-maintenance, GDD s4/s8b/s10, m4 3.6, m6-events, roadmap ("guards never spawn": `facility_sim.gd` skips role `guard`).

## 1. Overview and fantasy

(1) **Lobby items**: fixed-footprint fixtures in lobby slots. (2) **Burglary**: a rare, tiered, hash-rolled minor event, a visible intruder entering via the lobby. (3) **Add-ons**: cameras, locks, alarms, patrol routes, trading *deterrence* (fewer attempts) against *detection* (warning, response). (4) **Guards** finally spawn, dispatched automatically on the maintenance engine (no manual dispatch). Fantasy: a building people trust; a guard turns a stranger away or jogs to a stair; if a flat is robbed you see why (no camera, guard too far) and the tenant says so. Pillars: "feels real", no twitch pressure (M6: warning, lever, outcome).

## 2. Placeable lobby items

**Slots.** Lobby runs and sky lobby runs are divided into **2 m slots**. An item has one fixed footprint of 1 or 2 slots, sits on the wall band behind the walking lane (never blocks lift, stair or door cells, never changes the planner), and is allowed only on lobby floors. Shrinking a run below an item bulldozes it (normal refund). Items are not rooms: no Size, Mix, census or Content rating.

**Touch placement.** Build bar, Services tab, **Lobby** sub-group. Tap an item card, free slots glow, tap a slot, confirm check. Tap a placed item for its panel (move, remove, night toggle). Click works identically; no hover-only cues.

| Id | Item | Tier | Slots | Cost | Upkeep/qtr | Effect |
|---|---|---|---|---|---|---|
| `security_desk` | Security Desk | II | 2 | 8,000 | 750 | Section 6; 1 per run |
| `concierge_desk` | Concierge Desk (**hook**) | III | 2 | 12,000 | services doc | Slot and `lobby_item` data shape only; effect in the services doc |
| `info_kiosk` | Info Kiosk | II | 1 | 3,000 | 0 | New arrivals take 1 less stress (one counts) |
| `plant_pot` | Plant | I | 1 | 500 | 20 | 1 polish point |
| `bench` | Bench | I | 1 | 400 | 0 | Seating, 0 points |
| `sculpture` | Sculpture/fountain | III | 2 | 6,000 | 120 | 3 polish points |

**Prestige effect.** `lobby_polish = min(6, sum of points)`; each point adds `polish_content_bonus` 0.004 to the Content ratio (max +0.024). A tie-breaker, never a tier gate **[D4]**.

## 3. Burglary

Event `burglary`: **minor**, `min_tier` 2, M6 grace (4 quarters) applies, `cooldown_days` 4, one active at a time. Rolled at the 06:00 tick by M6's `EventDirector`; new hash slots **16 roll, 17 target, 18 detection/desk, 19 loot/vacate** (M6 uses 11-15; check the lines doc has not taken 16+). **Rare and tiered**: `rate_q` II 0.04, III 0.06, IV 0.08, V/Landmark 0.10 (richer tower, more attempts).

### CR1 Daily attempt chance
`p_day = clamp((rate_q / qd) * crime_rate_scale * size_mult * ramp, 0, p_day_max)`

| Symbol | Type | Range | Description |
|---|---|---|---|
| rate_q | float | 0.04-0.10 | Per quarter, by tier |
| qd | int | from data | Days per quarter. **Conflict**: M6 assumes 4, the brief says 2. Read `days_per_quarter`, never hardcode |
| crime_rate_scale | float | 0-3 (1) | 0 = off |
| size_mult, ramp | float | 1-1.5, 0.5-1 | As M6 EV1 |
| p_day | float | 0 to 0.04 | Threshold `round(10000*p_day)` vs slot 16 |

Worked (tier III, Size 1,800, qd 4): `size_mult = 1 + 0.18*0.6 = 1.108`; `p_day = 0.015*1.108 = 0.0166`, threshold 166. Range: 0 (scale 0) to 0.04 (clamp).

**Target (slot 17).** Eligible: occupied or booked rooms placed at least 2 days, not lifts, structures, Post, plant, items. Kind by weight apartment 3, condo 3, office 2, shop 2, hotel 1 (absent kinds dropped), then unit by uid-sorted hash. Residential kinds are hit **by day** (attempt minute in 540-1020, residents at work), offices and shops **after hours** (1260-1740). If anyone is inside on arrival the attempt aborts: *thwarted*, no loss.

**Phases (all visible, no teleport).**
1. **Deterrence (06:00)**: CR2; a deterred attempt shows Info "Break-in deterred, floor N" (log `deterred`) so spend is felt.
2. **Entry**: an **intruder** (role `intruder`; not in census, Size, Mix; art: plain figure with cap, no weapons) appears at the lobby edge, the only entrance. A staffed desk turns him away with `desk_stop_p` 0.5 (outcome *handled*, Info).
3. **Transit**: normal visitor routing and queues. Each minute in camera or patrol cover, detection rolls (CR3); detection raises Warning "Intruder spotted, floor N" and a security job.
4. **Break-in**: `break_in_min` 30 at the door (progress ring); a **door alarm** detects him at the start for certain. Undetected to the end: loot taken.
5. **Exit**: he passes the desk again, `exit_stop_p` 0.4 recovers the loot (*handled*); else he leaves, *lost*. Undetected thefts are discovered when the host is next occupied (offices and shops: at opening): Warning "Burglary, floor N".

### CR2 Deterrence
`D = min(deter_max, 1 - product(1 - d_i))`; deterred iff `hash_range(seed, uid, day, 18, 10000) < round(10000*D)` (own sub-key).

| Symbol | Type | Range | Description |
|---|---|---|---|
| d_i | float | 0-0.2 | Sources at the target: staffed desk 0.20 (guard on shift at the roll), each covering camera 0.12, Post within 30 floors 0.10, reinforced lock 0.10 |
| deter_max | float | 0.55 | Cap |
| D | float | 0-0.55 | Chance the attempt is abandoned |

Worked: desk + camera `1 - 0.8*0.88 = 0.296`; plus Post and lock `0.430`. Range 0 (nothing) to 0.55.

### CR3 Detection (per game minute in cover)
`P_det = 1 - product(1 - p_j)`: `p_corridor` 0.30 (same floor within 20 m), `p_stair` 0.20 (shaft stops within 3 floors), `p_patrol` 0.50 (patrolling guard on his floor within 20 m); alarm 1.0 at break-in start. Worked: camera + patrol `1 - 0.7*0.5 = 0.65`, caught within about 2 min. Range 0-1.
**Deterrence versus detection**: deterrence trims the *rate*; detection is the only source of a *response chance* and needs a guard in reach. Cameras without a Post only warn; a Post without cameras reacts after an alarm. All effects are capped, rolls rare: no runaway loop.

## 4. Response and outcomes

Guards use the maintenance dispatch engine (02 section 6): job `{kind: security, floor, x, class}`; eligible = on shift, idle or patrolling, within `post_radius` 30 floors (desk guard stays in lobby), staff route exists (stairs up to 4, service lift); priority class 3 (intruder inside, loot not taken), 2 (loot taken), then oldest, nearest `(|floor|, |x|, uid)`. A guard at the spot "catches" him; he is walked out (no violence shown).

**Handled** = desk turn-away, desk exit recovery, a guard on the target floor **before break-in end**, or thwarted. **Lost** = theft completed and he leaves. Log adds `responder`, `detect_min`, `arrive_min`, `loot_kind`. No external contractor for crime (deliberate **[D6]**).
Worked: apartment floor 12, Post floor 6, camera detects 1 min after arrival, guard travel about 22 min (staff pace, 02 example), break-in ends at 30: arrival 23 < 30 *handled*. No camera but a door alarm: detect at 0, arrival 22 *handled*. A lock (60 min) widens margin to 38. No Post in reach: *lost*.

## 5. Add-ons (attachments, no footprint; one per kind per host; cap 60; `security.json`)

| Id | Host | Tier | Cost | Upkeep/qtr | Effect |
|---|---|---|---|---|---|
| `corridor_camera` | floor, at x | II | 1,200 | 40 | 20 m each side; d 0.12, p 0.30 |
| `stair_camera` | stairs, escalator, lift shaft | II | 1,800 | 60 | stops within 3 floors; d 0.12, p 0.20 |
| `door_lock` | room | II | 400 | 0 | `break_in_min` x2; d 0.10 |
| `door_alarm` | room | III | 600 | 15 | certain detection at start |
| `patrol_route` | up to 3 floors | III | 1,500 | 0 | idle Post guards cycle them, p 0.50 |

Cost check: a camera per 2 floors on 30 floors = 15 cameras, 18,000 plus 600 per quarter. Tap a camera for its coverage ring. Cameras and alarms are electrical: **off during a power cut** (a lines-doc dependency).

## 6. Desk versus Security Post (recommended split)

| | Security Desk | Security Post |
|---|---|---|
| Role | **Prevention at the door** | **Response** by roaming guards |
| Guards | 1 seated, stays in lobby | 2 seats: day 06:00-18:00, night 18:00-06:00 |
| Effect | d 0.20, entry stop 0.5, exit stop 0.4 | radius 30, d 0.10, patrol, M6 fire/scare unchanged |
| Hours | 06:00-22:00, **Night desk** toggle (+900/qtr seat) | 24h |
| Cost | 8,000, 750 | exists: 25,000, 1,500 |

Independent: a desk alone cannot chase, a Post alone never filters. The Post stays the only tier III requirement; the desk is optional so progress is not delayed.
**Guards spawn (roadmap fix).** `facility_sim.gd` stops skipping role `guard`: each Post spawns one guard per shift as `staff` (trade `security`), homed at the Post, `offsite` off shift, not in Size, Mix or census (M4 3.6 holds). M6 fire/scare keep the presence-based posts; guards serve crime and visuals. Stress and skill follow 02 section 8.

## 7. Economy (`security.json`; all tunable)

| Tunable | Default | Range |
|---|---|---|
| `rate_q` II/III/IV/V | 0.04/0.06/0.08/0.10 | 0-0.2 |
| `p_day_max`, `deter_max` | 0.04, 0.55 | |
| `break_in_min`, `lock_mult` | 30, 2.0 | 15-60, 1.5-3 |
| `desk_stop_p`, `exit_stop_p` | 0.5, 0.4 | 0-0.8 |
| `loot` apt/condo/hotel/office/shop, `owner_liability` | 2,000/2,500/800/3,000/1,500, 0.5 | 0-10,000, 0-1 |
| `insurance_premium_q`, `deductible`, `insured_stress_mult` | 800, 250, 0.6 | |

**Loss (CR4)**: owner pays `owner_liability * loot` to `event_losses` ("Theft claims"); tenant bears the rest. Optional **insurance** (Finance toggle **[D5]**): owner pays only the deductible and victim stress is x0.6. Worked: apartment robbed, uninsured 1,000, insured 250 plus 800 premium per quarter. Expected owner cost is under 100 per quarter: **the real price of crime is tenant happiness**, tier V budget untouched. Balance: **NOT ASSESSED**, no bot data; re-run run-011 with desks and cameras.

## 8. Tenant effects

- **Victim**: `theft_stress` 30 once (tag `crime`, **counts in evaluation**, **[D3]**), then 4 per day for 5 days. **Neighbours** floors f-1..f+1: 6 once (2 if handled).
- **Move-out**: first theft: `victim_vacate_p` 0.2 (slot 19) to give notice via the M2 vacate path; a **second theft in one facility within 12 days vacates it deterministically**.
- **Complaint keys** (params `floor`, `kind`): `complaint.burglary_victim` "Someone broke into my home", `complaint.burglary_witness` "There was a break-in on my floor", `complaint.no_response` "Nobody came when it happened", `complaint.unsafe_floor` "I do not feel safe here".
- **Wishes** (8b shape; Apartment, Hotel, Office, Shop; only when unmet): `secure_floor` "A camera on my floor" (a camera covers it), `desk_in_lobby` "A guard at the lobby desk" (staffed desk exists), `lock_door` "A stronger lock on my door" (lock on the facility).
- **Feed keys**: `feed.crime.prowler`, `.deterred`, `.desk_turned_away`, `.burglary`, `.thwarted`.

## 9. Edge cases

1. Desk off shift: no desk effect. No free lobby slot: desk disabled, "No free lobby slot". Desk is ground lobby only in v1.
2. Host bulldozed mid-event: intruder leaves, `found`; Post bulldozed: guard goes home, job returns (02 edge 1).
3. Fire or scare active: burglary may start; intruder avoids `closed_floors` (*thwarted*). No route for the intruder: gives up, *thwarted*. No route for guards: *lost* at break-in end.
4. Two Posts share the pool, ties by room uid. Save/load keeps intruder phase, queue, add-ons, insurance, victim counters; no RNG state; scale 0 adds no hash state.

## 10. Dependencies

Needs: M6 director, log, feed, funds floor; 02 dispatch and staff planner; M2 vacate and stress; 8b wishes; lobby runs; M4 Post. Provides: `lobby_item` shape to the services doc, `staff` ledger lines and a "Security" sub-line, `crime` stress tag. Hand-offs: art-director (camera, desk, cap figure, plants), ux-designer (Lobby sub-group, overlay, toggles). Registry candidates (need a yes): `security_desk`, `corridor_camera`, `stair_camera`, `burglary`, `theft_stress`, `lobby_polish`.

## 11. Open choices

- **D1 Split**: (a) desk = prevention, Post = response, independent (**recommended**); (b) desk requires a Post; (c) desk replaces the Post.
- **D2 Night cover**: (a) night desk toggle 900/qtr, default off (**recommended**); (b) desk 24h; (c) day only.
- **D3 Crime stress**: (a) counts in evaluation (**recommended**, the happiness loop asked for; rare); (b) event-excluded as M6.
- **D4 Decor**: (a) small capped Content bonus (**recommended**); (b) cosmetic only.
- **D5 Insurance**: (a) optional Finance toggle (**recommended**); (b) none in v1.
- **D6 Entrances/fallback**: (a) lobby only, no police fallback (**recommended**); (b) Car Park entrance at tier III; (c) auto police after 120 min, *lost*, fee 500.

## 12. Acceptance criteria

Unit tests in `tests/unit/sim/`, deterministic:
1. CR1 threshold 166 at the example; scale 0 none; clamp 0.04. CR2 gives 0.296 and 0.430, clamp 0.55; deterred attempts spawn no intruder.
2. Items: no overlap, never on lift or stair cells, shrink removes, one desk per run; touch flow equals click flow.
3. Intruder enters only via the lobby and never teleports; desk stops 0.5 entry and 0.4 exit only on shift.
4. CR3 ranges; alarm gives certain detection; power cut disables cameras and alarms.
5. Handled iff guard arrives before break-in end (30, or 60 with lock); loss 1,000 uninsured, 250 insured.
6. Guards spawn per shift, not in census or Size; M6 fire and scare tests unchanged.
7. Stress 30 once, 4 per day for 5, neighbours 6; second theft within 12 days vacates; keys once per cause.
8. Same `state_hash` at 1x, 16x and across save/load; no number outside `security.json` and `facilities.json`.

Playtest: a new player understands within 20 seconds why a flat was robbed; guards never look missing or teleport.
