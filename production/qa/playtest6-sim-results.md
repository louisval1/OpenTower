# Playtest 6: sim-level results (round 6, origin/main 9a23404)

Probe: `tools/qa/playtest6_sim_probe.gd` (adapted from playtest5). Godot 4.8 headless, worktree /tmp/wt-r6, no src edits.
Evidence: `production/qa/evidence/playtest6/sim/` (report.txt, resident_day_logs.txt, run_main.log, run_hublift.log, run_sky.log, plus _hublift/_sky variants).
3 game days at x1 (default_speed 4 = x1 cadence, dt 1/30 s), day 0 warm-up, days 1-2 measured, then 6 h of day 3.

## Probe tower (what was actually built)
18 floors, 60-cell lot. Starter core (free power station f-1, utility shaft x50-51 raised to f18, water pumphouse) then: f1 bistro + 2 snack bars, f2-3 offices (8), f4-9 apartments (6) + condos (6), f10-11 hotel (15 rooms), f12 security + cleaning, f13 event hall, f14-15 clinic x2/boutique, f16-17 cinema, 2 lifts + service lift. Hand-drawn power and water branch rows on every floor (1080 cells each). Population 43. NOTE: fewer apartments than round 5 (12 -> 6) because the utility shaft (x50-51) cuts the floor run; so per-type counts are smaller than round 5 (24 resident-days, not 36).

Water plant detour: the starter water plant sits on f-1 x52-67, which overlaps the only place a Transit Hub (30 wide, top floor -1) fits. For the hub run I bulldozed it and rebuilt it on f-2 (x34), extended the shaft and riser to f-2 and drew a branch cell under the plant. The main numbers below are from that tower (hub built, unreached).

## Verdicts

| # | Item | Verdict |
|---|------|---------|
| 1 | Day length 300 s at x1 | PASS: day 1 starts 224.8 s, day 2 524.8 s, day 3 824.8 s (exactly 300.0 s per day) |
| 1 | Walk speed ~12.5 cells/s, no snap-back | PASS: modal step 0.417 cells/frame = 12.51 cells/s, max 12.50; 66,603 walking frame pairs, snap_bad 0 (0 at minute rollover) |
| 2 | Morning chain (shower, towel, teeth, face, cook) | PASS: 24/24 resident-days all 5 steps, all 5 at >=90% of nominal length (15/10/10/10/25 min nominal; averages 15.0/10.0/18.3/10.0/37.0 incl. later reuse) |
| 2 | Evening chain (cook, TV/seat, dishes, teeth) | PARTIAL: 9/24 resident-days all 4 steps, 15/24 at least 3, 4/24 with 0 steps (see BUG-6.2, they get home at 20:50-23:00). Probe's own counter reports 1/24 because it does not count COUCH_TV as a TV step; the 9/24 figure is recomputed from resident_day_logs.txt with COUCH_* counted. Round 5 was 14/36 (39%); now 9/24 (38%), unchanged |
| 2 | Couch use (PR 230) | PASS: 21 of 24 resident-days (88%) use the couch; 1,623 couch minutes total; mean 77 min per using day, median 74, min 16, max 157. Activities (minutes): COUCH_TV 1100, COUCH_LEAN_DRINK 369, COUCH_READ 97, COUCH_PHONE 57. Guests never use the couch (hotel rooms have none; they use REST_SIT kind0, 3625 min). The report.txt line "COUCH ... 0" is a probe bug (my per-minute counter was not hooked in); numbers here come from the day logs. |
| 2 | Sleep times | PASS: wake median 05:50 (05:35-06:04), bed median 22:43 (22:26-23:04), 24/24 resident-days sleep in bed. Sleep avg 421 min. Leave median 09:07, return median 19:45 |
| 2 | Lights vs sleepers | PASS for apartments and condos: 0 asleep-minutes in a main-lit room (5168 and 4934 asleep minutes; 1606/1640 under night lamp, rest dark). FAIL (minor) for hotels: 238 of 9164 asleep minutes (2.6%) in a main-lit room, all while another occupant of the room was awake (mixed), 0 when all occupants asleep. Awake-in-dark-no-lamp: apartment 52 min, condo 44, hotel 58 (of order 12 residents, 2 days: ~1 min per resident-day). Round 5 hotel main-lit was 125 min, so hotel mixed-room lighting is the same behaviour, more minutes only because of the other tower |
| 3 | Shop clerks | PASS: arrival and stint end consistent with stints: clinic 06:57, boutique 09:13, snack bars 09:47 (spawn 08:30, 77 min walk-in), bistro 10:17 and 16:50, cinema 11:32, event hall 17:09. Stint ends: snack bar 15:14, clinic 17:44, boutique 19:39, bistro 22:34, cinema 22:34, event hall 21:44. Clerks spend 45-80 min between spawn and first at the room (round 5: same, 60-80 min). See BUG-6.3 |
| 3 | Snack bar lunch diners (lunch_served) | FAIL: `lunch_served` fired 0 times in days 1-2, SNACKROWS only the clerk (328 person-min per bar per day), `turned_away` 0, `completed` 2. Planner estimate to the bar (x40, one floor away) improved from round 5 (165.7 / 171.2 min) to 76.8 (f2) and 82.3 (f3) for bar 1, and 69.9 / 75.4 for bar 2 (PR 211 helped about 2x) but is still about 2x `lunch_trip_max_minutes` 40, so lunch stays a desk lunch. BUG-6.1 |
| 3 | Serve events | NOT VERIFIED beyond clerks present: customers at bistro (200 person-min/day), clinic 60, boutique 50, cinema 549, event hall 123 (max 7 at once, 106 unstaffed min because customers 21:28 trail clerk leave). Serve-animation events are not observable headless |
| 4 | Cinema | PASS (builds, reachable, works): placed f16 (2 floors tall) once moved off the utility shaft column; 45 visits completed per run, 1325 person-min/day, peak 4 in room (rows) / 2 present by present_count, hourly present mean 2.0 from 12:00 to 21:00 (11:00 0.92, 22:00 1.17), seats 25, so seat use is about 8% at this population |
| 4 | Transit hub | NOT VERIFIED: builds only after removing the starter water plant (BUG-6.4); once built and wired, utilities OK but `reached_hubs` 0 and 0 arrivals (hub needs a public route to its top floor f-1; no lift/stairs could be placed there in the probe because the f-1 cells are the starter power plant (x30-49) and the hub footprint itself) |
| 4 | Sky garden | NOT VERIFIED: needs floor >= 50; in a separate 56-floor tower with an express lift (default stops cover f50, `garden_has_express_stop` true) it places but `fs.reachable` false and 0 visitors, even with utilities.enforce off. Cause not isolated (probably a street route to f50 not planned by the probe, not confirmed). Occupants 0, seats 40 |
| 5 | Utility solve | PASS: 1 full solve in 3.25 days (dirty-only), 21.2 ms worst frame (day 0 first minute); all 30 room-types x 2 utilities OK (state 5) at every hourly sample on days 1-2; SHORTAGE report 0 rows; 0 rooms with down-minutes; no hidden cabling issues seen (probe has no view API) |
| 5 | Capacity | power 178/400 (44%), water 82/300 (27%) at 43 people, 46 rooms; first draft (water plant at f-1, hub unwired) had power 163/400 and 1 room short (hub unwired = state 0 NONE, shortage row "demand 46 capacity 45 unmet 1" floor -3) |
| 5 | Errors in log | PASS: 0 ERROR / SCRIPT ERROR / WARNING lines in run_main.log, run_hublift.log, run_sky.log |
| 6 | ms per sim tick | PASS: mean 62 us (day 0), 83 us (day 1), 78 us (day 2), 49 us (day 3 partial) per 1/30 s frame incl. people_views; worst frame 21.2 ms (the single utility solve), 6.5 ms day 1 (non-solve), 3.3 ms day 2. Round 5 comparison not retained in the repo; no slow-down visible from utilities (solve is one-off per edit, not per minute) |

## Bug list

### BUG-6.1 Snack bar lunch still never served (carry-over of round 5 BUG-2, partly improved)
Repro: run probe, `sim.planner.plan(2, 40.0, 1, RoutePlanner.anchor_x(bar))` -> 69.9-82.3 min vs `lunch_trip_max_minutes` 40, lunch_served 0 over 2 days. One-floor trip taking 70+ min in a 2-lift 19-floor tower means the planner counts lift wait/ride at about 1 min per floor of shaft or a cold-lift estimate. Suspect: `src/sim/route_planner.gd` lift wait estimate; `src/sim/simulation.gd` `_lunch` (about line 1700-1750) uses it for the reach rule. Not fixed by PR 211 in this tower.

### BUG-6.2 Residents spend ~3 h per day in "transit", 4/24 miss the whole evening chain
Repro: report.txt `HOME` avg transit 180 min per resident-day; evening examples in resident_day_logs.txt: `resident|10|1: 20:50 transit | 23:03 SLEEP_BED` (133 min between leaving work and bed, no home step). Round 5 average 200 min. Suspect: lift capacity or queueing for 12 residents + 43 people on 2 lifts (`src/sim/lift_*`), or return wave 18:00-21:00; low priority for the chain (arrival at 22:40 leaves no time) but costs evening chain completion.

### BUG-6.3 Clerks take 45-80 min from spawn to reaching their room
Repro: report.txt CLERKTIME: snack_bar spawn 08:30 first at room 09:47 (77 min), cinema 10:30 -> 11:32, clinic 06:00 -> 06:57. Clerk lead is 120 min so it does not leave rooms unstaffed at opening (clerk at snack bar 09:47 vs 10:30 open), but the walk looks very long for a floor-1 shop (spawn at street). Suspect `src/sim/simulation.gd` clerk spawn/route (same cause as BUG-6.2).

### BUG-6.4 Transit Hub cannot be built on the default lot while the starter core stands
Repro: new tower with `StarterCore.apply` (power f-1 x30-49, shaft x50-51, water f-1 x52-67), then `model.place("transit_hub", Vector2i(60,-1))` -> `OCCUPIED` (also x68 would be OUT_OF_LOT: 68+30 > 90). The hub is 30 wide, must have its top at f-1 (`endgame.hub_top_floor`), only 22 free cells remain at f-1. The player has to bulldoze the starter water plant, rebuild it on f-2 and hand-extend the shaft and riser to f-2, and the plant needs a branch cell under its footprint (`UtilityService._plant_cell`) which is not signposted. Hub is then also unreachable (no route to f-1). Files: `src/tower/starter_core.gd` (layout), `src/tower/tower_model.gd` (place rule line ~168), `assets/data/endgame.json`. Severity suggestion S3.

### BUG-6.5 Hub tower: unwired hub is NONE and counts as a one-room shortage
Not a bug per se; note: before I drew hub branches the shortage row said power demand 46 capacity 45. Fine behaviour; documented so QA does not mistake it for a plant limit.

### Minor
- Utility shaft column (x50-51, f1..f18, 2 wide) splits floors and takes space from room runs (apartments 12 -> 6 in this layout) and placing a 30-wide cinema needs the column avoided. Design point, not a bug.
- Hotel rooms: main light stays on while one occupant sleeps and another is awake (238 asleep minutes lit, 2.6% of hotel sleep minutes); probably intended.

## Not run
Round 5's lifts4 variant, weekend, or save/load. Graphics (people view rendering) are not exercised headless, so seat/serve animations and the cabling view are NOT VERIFIED.
