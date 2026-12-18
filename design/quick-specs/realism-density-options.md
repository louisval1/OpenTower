# Quick Spec: Realism and Density Options (pace, walking, lifts, room occupancy, tier gates)

Status: OPTIONS for the director. Nothing here is applied. Author: game-designer, 2026-12-17.

Direction (Tsuda): the game must feel real, not like a simulation. Measured walking, a believable lift wait and ride at 1x, people never jump, one person can be followed from lobby to destination. Offices packed "like sardines" are wrong, so density drops in EVERY room type, and tier and Landmark gates scale with it.

## 0. Shared model

- `k` = game seconds per real second at 1x. Clock `c` = real seconds per game minute = 60 / k. Current: c = 1/12 s (k = 720), day = 120 s.
- Walk on screen: `px/s = w * 64 / c` (w = cells per game minute; cell 64 px, ~1 m, person ~112 px).
- Lift on screen: `floors/s = k / g` (g = game seconds per floor). Today g = 5, so ~144 floors/s at 1x (derived, effectively instant). Real walking 1.3 m/s is ~80 px/s.
- Followable limit: a person is easy to follow up to ~400 px/s. Above the matching speed rung, show flow (trails, fading crowds), not individuals.
- **Brief inconsistency:** "1 game min = 60 real s" gives a 24 REAL-HOUR day. A 24-minute day is 60x that. Option A is 1x = real time; its 60x rung is the 24-minute day.
- Lift ceiling anchor: run-007 gave ~280 people per shaft at waits 110-160 s (g = 5, cap 10, 8 cars). Sustainable (wait <= 50 s) per shaft: `S = 135 * (car_cap / 10) * (450 / RT)`, RT = `2*30*g + 135` (30 floors, ~15 stops). Tower ceiling = S * ~18 shafts.
- Geometric ceiling (99 floors, ~84 populated, ~70-80 m floor, 8 offices or 10 condos a floor): current ~50 people per floor = ~4,200. The current Landmark 9,500 needs ~115 floors, so it cannot be reached even with perfect lifts. Density cuts therefore need gate cuts of the same size.
- Gates below sit at the same fraction of the tower ceiling as today (tier V = 0.89 of Landmark, IV = 0.42, III = 0.13).
- Content, Wait (s), Mix and hold values in `prestige_tiers.json` stay. Wait is in game seconds; at k > 1 show it in real seconds too.

## 1. Occupancy table (all rooms in `facilities.json`; current / A / B / C)

| Room (width) | Now | A | B | C | On-screen reason |
|---|---|---|---|---|---|
| office (9 m) | 6 | 3 | 4 | 5 | 3 = 1 desk per 3 m of frontage; 5 = tight but legible |
| apartment (14 m) | 2 | 2 | 2 | 3 | already sparse; C adds a child |
| condo (8 m) | 8 | 3 | 4 | 5 | an 8 m flat is a studio, not a dorm |
| snack_bar seats (12 m) | 24 | 10 | 14 | 18 | A = 1.2 m per stool |
| hotel_single / double / penthouse | 1/2/2 | 1/2/2 | 1/2/2 | 1/2/2 | already believable; keep |
| penthouse_critic | 2 | 2 | 2 | 2 | keep |
| cleaning_crew (14 m) | 4 | 3 | 3 | 4 | a trolley crew, not a queue |
| security_post (14 m) | 2 | 2 | 2 | 2 | keep |
| bistro seats (20 m) | 40 | 18 | 24 | 30 | tables with aisles |
| boutique (12 m) | 10 | 5 | 6 | 8 | browsing room, no crush |
| event_hall (24 m) | 150 | 50 | 75 | 100 | 1.7 m^2 each in A (150 was 0.55 m^2) |
| cinema (30 m x 2) | 120 | 50 | 70 | 90 | rows with legroom |
| clinic (24 m) | 12 | 6 | 8 | 10 | waiting room, not a corridor |
| car_park spaces (14 m) | 60 | 24 | 36 | 45 | abstract counter; change only if cars are drawn |
| transit_hub spaces (30 m x 3) | 120 | 50 | 70 | 90 | platform crowd stays legible |
| sky_garden (28 m x 4) | 200 | 80 | 120 | 150 | park with paths |
| plant_room, recycling_plant | none | none | none | none | no occupants |
| lift car capacity / express | 10 / 16 | 13 / 20 | 12 / 18 | 12 / 18 | lever to hold the lift ceiling |

Scale each visiting room's `v_day` by the same ratio as its seats; keep `dwell_min`. Scale `visits.pop_ref` (1,200), `visitors_max_concurrent` (400) and `upkeep_growth.growth_free_pop` / `plant_pop` by the option's gate ratio.

## 2. Option A: Real Time (1x is real time)

- Clock: c = 60 s per game minute (k = 1); day = 24 real hours at 1x. Ladder: 1x, 5x, 20x, 60x, 240x (day = 24 h, 4.8 h, 1.2 h, 24 min, 6 min). The director's 24-minute day is the 60x rung. Individuals are followable up to 5x.
- Walk: w = 75 cells/min (1.25 m/s) = 80 px/s. The sim needs second-level steps; a whole-minute step would move a person 75 cells at once.
- Lift: g = 2.5 s per floor = 0.4 floors/s (30 floors in 75 s); express g = 0.8 (1.25 floors/s). Doors 4 s, boarding 1 s each. Waits of 45 s are real 45 s.
- Density: office 3, condo 3, bistro 18 (table above). Floor holds ~24 (office) to ~30 (condo) people.
- Lift S = 135 * 1.3 * (450/285) = ~277 per shaft, a ceiling of ~5,000. Rooms limit it (geometric ~2,100), so lifts are not the constraint.
- Gates (II / III / IV / V / Landmark): **60 / 250 / 800 / 1,700 / 1,900** (0.24 / 0.21 / 0.20 / 0.20 / 0.20 of today). *Update 2026-12-18 (Tsuda, p-003): Landmark is now 1,800; Wait gates IV / V are 100 s / 90 s (were 50 s / 45 s). The 1,900 above is the option as written.*
- Tower built (floors, rooms): II 3 fl, ~20 rooms; III 11 fl, ~85; IV 34 fl, ~270; V 70 fl, ~570; Landmark 80 fl, ~630.
- Supports at 1x pace: ~280 people per 8-car 30-floor shaft; tower ~1,900 comfortably.
- Time at top rung (240x) to tier IV (~quarter 20 = 80 days): ~8 h, to Landmark far longer.
- Risks: (1) Balance: full rework of lifts, schedules (lunch 30 min, trip comfort 25 min) and every stress rate. (2) Tests: pinned values (speeds [0,1,3,10], 120 s day, walk 1.0, occupants, gates) all change; run-005..009 invalid. (3) Engine: sub-minute stepping; frame budget at 240x (max_steps_per_frame 240) breaks. (4) Pacing: ~8 h to tier IV unless `days_per_quarter` drops 4 to 2 (then ~4 h). (5) Art: walk and lift animations at 80 px/s and 0.4 floors/s need real cycles (idle, sit, doors).

## 3. Option B: Measured Pace (1x is 6x compressed)

- Clock: c = 10 s per game minute (k = 6); day = 4 h at 1x. Ladder: 1x, 6x, 24x, 120x (day = 4 h, 40 min, 10 min, 2 min). Followable up to ~3x.
- Walk: w = 20 cells/min = 130 px/s (a 60-cell lobby crossing is 3 game min, ~30 real s).
- Lift: g = 3 s per floor = 2 floors/s (30 floors in 15 real s); express g = 1 (6 floors/s). Doors 4 game s. A 45 s game wait is 7.5 real s at 1x (short; show real and game seconds).
- Density: office 4, condo 4, bistro 24. Floor ~32-40 people.
- Lift S = 135 * 1.2 * (450/315) = ~231 per shaft, ceiling ~4,100; geometric ceiling ~2,800.
- Gates: **80 / 320 / 1,050 / 2,200 / 2,500** (0.32 / 0.27 / 0.26 / 0.26 / 0.26 of today).
- Tower built: II 3 fl, ~20 rooms; III 10 fl, ~80; IV 32 fl, ~260; V 67 fl, ~550; Landmark 76 fl, ~625.
- Supports: ~230 per shaft, ~2,500 tower. Tier IV at 120x: ~2.7 h (80 days x 2 min).
- Risks: (1) Balance: lifts and walking rebalanced, schedules kept. (2) Tests: same pinned-value list as A, fewer sim-step changes. (3) Feel: waits and rides are 6x shorter than real; the director's "normal real-life time" is not met at 1x. (4) Art: ~2 floors/s lift motion needs a blur or door-skip treatment.

## 4. Option C: Brisk Cutaway (1x is 12x compressed)

- Clock: c = 5 s per game minute (k = 12); day = 2 h at 1x. Ladder: 1x, 4x, 12x, 48x, 120x (day = 2 h, 30 min, 10 min, 2.5 min, 1 min). Followable up to ~3x.
- Walk: w = 10 cells/min = 128 px/s.
- Lift: g = 4 s per floor = 3 floors/s (session's "3 floors per second"); express g = 1.3 (9 floors/s). Doors 4 game s.
- Density: office 5, condo 5, bistro 30. Floor ~40-50 people.
- Lift S = 135 * 1.2 * (450/375) = ~194 per shaft, ceiling ~3,500; geometric ~3,500.
- Gates: **100 / 420 / 1,350 / 2,800 / 3,200** (0.40 / 0.35 / 0.34 / 0.33 / 0.34 of today).
- Tower built: II 3 fl, ~20 rooms; III 10 fl, ~85; IV 33 fl, ~270; V 67 fl, ~560; Landmark 77 fl, ~640.
- Supports: ~190 per shaft, ~3,200 tower. Tier IV at 120x: ~1.3 h.
- Risks: (1) Closest to today's engine, least rework. (2) Feel: still reads as a sim; 12x waits; walkers look hurried (game trips 2x longer than real life, so stress F1 needs retuning). (3) Fewest test changes. (4) Art: least new animation, but the sardine fix is only partial (5 per office).

## 5. Recommendation

**Option A**, because it is the only one that meets "a normal real-life amount of time at 1x". Two conditions: (1) `days_per_quarter` 4 to 2 (or add a "skip to next peak" control) so tier IV is ~4 h, not ~8 h; (2) engine moves to second-level steps first (the lead-programmer must confirm feasibility). If (2) fails, fall back to **B**. C only if schedule pressure outweighs the realism goal.

## 6. Questions only the director can answer

1. Is "1x = true real time (day = 24 h)" what you want, with 60x as the usual play speed? Or did you mean a 24-minute day at 1x?
2. Above the followable rung (5x in A), are flow visuals (trails, no individuals) acceptable?
3. How long should tier IV take a player, in real hours? That sets quarter length and top speed.
4. Are smaller towers (about 1,900 people at Landmark in A) acceptable, or should the lot get wider to keep bigger gates?
5. Do cars and platform crowds have to be drawn (car_park and transit_hub counts)?
6. Do the Wait gates (45-60 s) stay in game seconds, or do you want real seconds at 1x?
