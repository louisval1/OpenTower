# Playtest 5 sim-level results (round 4)

Base: origin/main ae5df21 (worktree /tmp/wt-r4, imported). Real config (`simulation.json` incl. new `home_day`, `facilities.json`, `room_variants.json`, `glow_rules.json`, `day_night.json`). No src edits, no commits, no import/export.
Probe: `tools/qa/playtest5_sim_probe.gd` (new, adapted from playtest4: same tower, 3 game days at x1, day 0 warm-up, days 1-2 measured, about 14 s wall). Run `P5_LIFTS=4` for the 4-lift variant.
Traces: `production/qa/evidence/playtest5/sim/` (`report.txt` = main run, `run.log`, `resident_day_logs.txt` per resident-day label transitions, `report_lifts4.txt` + `resident_day_logs_lifts4.txt` secondary run).
Probe tower (as round 3): lobby x 30..89, 2 passenger lifts + 1 service lift, floors 1-15: bistro + snack bar (f1), 8 offices, 12 apartments, 12 condos, 16 hotel rooms (2 penthouse, 6 double, 8 single), security post, cleaning crew, 2 event halls, 2 clinics, 2 boutiques. 24 residents, 48 resident-days, 56 guest-days. Single seed. The 4-lift variant lost rooms to the extra shafts (6 apt, 6 condo, 11 hotel rooms, no bistro/snack/event/clinic) so it is only a cross-check (24 resident-days).
Method note: the view draws home poses from `PeopleView.home_life` (pure function of uid, minute, room). The probe calls the same function with the same args as `people_view.gd` `_draw` (zones, rhythm, `has_bath`, `has_home2`) at each game minute for each person USING its home room, so the labels are exactly what the pose code selects. Pixels (sprite alignment, Zzz bubble, bath sheet look) are NOT VERIFIED here.

## Verdicts
| # | Item | Verdict |
|---|------|---------|
| 1a | Morning chain (shower, towel, teeth, face, cook) completes before leaving (BUG-B fixed) | PASS: 48/48 resident-days, each step at >= 90% of nominal length |
| 1b | Evening chain after returning (cook, TV, dishes, teeth) | PARTIAL: 17/48 full, 17/48 three of four, 2 with two, 12/48 none; the 12 are residents still in lifts/queues until about 23:00 (tower congestion, not routine) |
| 1c | Shower, kitchen, couch/TV, teeth, bed each happen daily | PASS (kitchen, shower, teeth, bed 48/48; TV 34/48, evening only) |
| 2 | Lights vs sleepers at 23:30, apartments, condos, hotels | PASS apartments and condos (0 occupant-minutes asleep under main lights); hotels PARTIAL: 99 occupant-minutes, all in double rooms where the other guest is still awake (by design) |
| 3 | Hotel guests use bed/chair/shower in rooms (PR 193) | PASS for chair, bed, shower, no TV, laptop, cook, dishes; NOTE guests also do YOGA, STRETCH, TEA, READ, PHONE, WANDER, WINDOW_GAZE (see Observation O1) |
| 4a | Clerks present before opening (PR 184) | PASS: at the room 28-70 min before the first opening/arrival window |
| 4b | Stint end covers customers (PR 184) | PARTIAL: event hall fixed (on duty 272 min vs 7 in round 3) but customers still present 133-137 min after the clerk leaves (21:44) and bistro 47-50 min after 22:34 (customers arrive late in this congested tower) |
| 4c | Snack bar customers, seated lunch customers (PR 199) | FAIL in this tower: 0 lunch diners all day in 2 days (clerk only), NOT a regression of the unit test (passes, stairs tower). See BUG-2 |
| 5a | Walk speed 12.51 cells/s | PASS (modal 0.417 cells/frame x 30 = 12.51; max 12.50; 83,224 pairs) |
| 5b | Day length 300 s at x1 | PASS (day starts at real s 224.8, 524.8, 824.8, i.e. 300.0 s) |
| 5c | No per-minute snap-back | PASS (0 backwards steps or steps > 1 cell, 0 at rollover frames) |
| 5d | Move-in delay 10-30 (PR 196) | PASS with note: config 10-30; 33 rooms scheduled 371..391 (= 06:00 check + 11..31 min), first spawns 371..391. One minute above 30 at the top end (off by one in check tick, minor) |

## 1 Home routine (PR 202), numbers
Config `home_day`: wake 345 (05:45) +-20, bed 1365 (22:45) +-20, midday 12:00; morning chain shower 15, towel 10, teeth 10, face 10, cook 25 (70 min from wake); midday cook 30, tv 45; evening cook 30, tv 75, dishes 15, teeth 10 (130 min ending at bed); free random blocks 10 s screen = 48 game min between chains. The chains are clock based (minutes), no longer 14 s segments, which was the BUG-B cause.

Per resident per day (n = 48 resident-days, averages of all 48), minutes:
| Label | Round 4 minutes per day | Resident-days with it |
|---|---|---|
| Asleep in bed | 408.6 | 48/48 |
| SHOWER | 15.0 | 48/48 |
| TOWEL | 10.0 | 48/48 |
| TEETH | 17.5 (10 morning + about 7.5 evening) | 48/48 |
| FACE | 10.0 | 48/48 |
| COOK | 38.4 | 48/48 |
| TV | 44.3 | 34/48 |
| DISHES | 13.4 | 36/48 |
| free blocks (REST_SIT 14.0, WATER_PLANTS 7.1, LAUNDRY 8.1, WINDOW_GAZE 8.0, others each 2-7) | about 90 total | 4-20/48 each |
| away | 575.7 | 48/48 |
| in transit (walking, lift waits) | 224.6 | 48/48 |

Morning (05:00-12:00, residents at home): wake 05:26-06:04 (median 05:45). Steps seen (3 min or more): 5 of 5 in 48/48; all 5 at least 90% of nominal in 48/48. Leaving (first drawn away) 08:18 to 12:07, median 09:38. So the chain ends by about 07:15 and the resident leaves 1 to 5 h later: chain completes before leaving every day. Round 3 (playtest4-sim-results.md): SHOWER then TOWEL only after one random activity, TEETH, FACE, COOK "almost never reached" (BUG-B). Now PASS.
Note: leave median 09:38 is later than round 3 (07:31-08:59). The probe's "leave" is the first minute drawn away; I did not investigate the cause (commute/leave event changed, or lift queue). Not asserted as a bug; flagging only.

Evening (17:00 to bed): residents return (first non-away after 15:00) 18:07-20:53 median 19:33. Bed 22:26-23:59, median 22:54 (late sleeps are residents who arrive after their bed time and lie down at once). Chain steps seen (COOK, TV or seat, DISHES, TEETH): 4 of 4 in 17/48, 3 in 17/48, 2 in 2/48, 0 in 12/48. The 12 zero cases (`EVE-LOW` lines in run.log) are residents drawn in transit (queue/lift) from about 20:00-20:50 until 22:54-23:48 and then straight into bed, so no home time before bed. This is the tower congestion seen in round 3 (2 passenger lifts, 15 floors, about 100 people). With PR 202's chain design a late arrival keeps the nominal chain window (`home_life` is called without `arrive_min`, the view never passes it; `_evening_remain` is therefore unused by the view, the late-arrival shrink in the spec is not live; arrivals after the chain start see only the remainder). Observation O2.
Time per step in the evening (resident-days with the step): TV 34, DISHES 36, TEETH 37, COOK 17 (cook is the first evening step so late arrivals miss it).
Sprite kinds from the pure function: SHOWER/TOWEL/TEETH/FACE use the bath sheet (kind 4) in 2,335 of 2,522 resident minutes (the rest idle: variants without the zone fall back); COOK/DISHES/TV use the home2 sheet (kind 3); REST_SIT uses the old sheet (kind 0, the chair/couch).

## 2 Lights vs sleepers (PRs 183, 195)
Method: `glow_level`/`night_lamp_active` with `residents_asleep` computed exactly like `glow_layer._residents_asleep` (all residents or guests in the room asleep per `PeopleView.all_asleep_time`, hotel uses `sim.guests_of`). Sleeper = person drawn USING in its home room and `is_asleep_time` true. Main-lit = level above 0.3 and no night lamp.
Occupant-minutes asleep (days 1-2):
| Type | Asleep total | In main-lit room | Night lamp / dim only | Dark | Awake in dark room, no lamp |
|---|---|---|---|---|---|
| Apartment | 9,916 | **0** | 3,137 | 6,779 | 101 |
| Condo | 9,697 | **0** | 3,981 | 5,716 | 90 |
| Hotel (all 3 types) | 12,671 | **99** (hours 05: 90, 22: 7, 23: 2) | 3,346 | 9,226 | 48 |
Round 3 for comparison: 1,661 occupant-minutes asleep under main lights (condo 19/19 and apartment 5/17 at 23:30). Now:
- 23:30 snapshots, both days: apartments asleep 12 and 11, 0 in main-lit rooms; condos asleep 12 and 9, 0 lit; hotels asleep 7 and 5, 0 lit. 03:00: 0 in main-lit rooms everywhere (apartments 4 lamp, 8 dark of 12; condos 5 lamp, 7 dark; hotels 4-5 lamp of 16-18).
- Hotel 99 minutes: all in rooms where at least one other guest is awake (probe split: all-occupants-asleep 0 minutes, mixed 99). Double rooms follow "all guests asleep", so the light is on while one guest is already asleep (mostly at 05:xx, the first guest has woken). Consistent with the rule; note for the designer only.
- Awake in a dark room with no lamp: 101 + 90 + 48 occupant-minutes over two days (about 0.5% of sleeper minutes; round 3 had 52). Minor, at wake and bed transitions.
Verdict: BUG-A from round 3 is FIXED for apartments and condos. Hotels PARTIAL only through the mixed-occupancy rule.

## 3 Hotel guests (PRs 188, 193)
Guests are now drawn in their rooms (round 3 BUG-E: 0 minutes). Room hours (`guest_room_hours` 18:00 to 08:30): guests in rooms at once by hour 00-23: 18, 18, 18, 18, 18, 18, 18, 18, 18 (08:xx), then 0 from 09:00 to 17:59, then 1, 2, 5, 5, 7, 17 at hours 18-23. In-room minutes: 19,565 over 56 guest-days (mean 5.8 h per guest-calendar-day, which splits each night in two); guests are in the room only in the evening window (18:00-08:30), checkout empties at 09:00.
Poses used by guests (minutes over the two days, sprite kind): SLEEP in bed (all 56 guest-days, mean 226 min per calendar day), REST_SIT in the chair (2,063 min, old sheet, 32/56 guest-days), shower chain with the bath sheet (SHOWER 402, TOWEL 158, TEETH 222, FACE 160 min; shower in 28/56, towel 16/56, teeth 23/56), TEA 997, READ 759, STRETCH 701, PHONE 432, YOGA 321, WANDER 303, WINDOW_GAZE 179, IDLE 107. Never: TV, LAPTOP, COOK, DISHES, LAUNDRY, DUSTING, GUITAR, SWEEP, WATER_PLANTS (0 minutes). So the PR 193 rule (chair instead of floor cushion, no household chores) holds.
Why shower only in half of guest-days: the guest evening chain ends at bed time and a guest arriving after the chain start sees only the remainder (see O2).
Observation O1: besides chair, bed and shower, guests do free-block activities TEA, READ, STRETCH, YOGA, PHONE, WANDER, WINDOW_GAZE (YOGA uses the home2 sheet, the floor cushion pose). Whether YOGA belongs in a hotel room is a design question, not a defect against PR 193's text ("no floor-cushion TV or laptop").

## 4 Staff and snack bar (PRs 184, 199)
Stints now (`clerk_lead_min` 120, tail 15, dwell added to arrival-window facilities): bistro (09:30-15:05) and (15:30-22:35), snack bar 08:30-15:15, boutique 08:00-19:40, clinic 06:00-17:45, event hall 16:00-21:45.
| Room | Opening / first customers | Clerk leaves street | Clerk in the room (days 1 and 2 identical) | Clerk last | First customer drawn | Last customer drawn | Unstaffed customer minutes |
|---|---|---|---|---|---|---|---|
| Snack bar f1 | opens 10:30 | 08:30 | 10:00 (90 min walk) | 15:14 | none | none | 0 |
| Bistro f1 | windows 11:30, 17:30 | 09:30 and 16:05 | 10:20 and 16:49 | 22:34 | 13:47 (d1), 12:26 (d2) | 23:27, 23:59 | 50, 47 |
| Boutique f14, f15 | 10:00 | 08:00 | 09:17, 09:32 | 19:39 | 11:03, 14:12 | 19:13, 16:53 | 0 (day 1) |
| Clinic f14, f15 | 08:00 | 06:00 | 07:01, 07:11 | 17:44 | 12:53, 13:31 | 17:40 | 0 |
| Event hall f13 (2 halls, 4 clerks) | arrivals 18:00-19:30, dwell 120 | 16:00 | 17:12-17:14 | 21:44 | 20:12-20:30 | 23:59 | 133-137 each |
Result: clerks are in the room 28-70 min before opening in every case: PASS for "arrive vs opening" (round 3: 50-113 min late and the event hall clerk on duty 7 min; now 272 min). Event hall clerk stint no longer cut off at 19:44. Remaining gap: customers arrive 2 to 4 h after their window (stress tower with 2 lifts; hall customers present until 23:59) while the stint end is derived from window + dwell + 15 = 21:45. Bistro the same (clerk until 22:34, customers until 23:27/23:59). Whether this is a real defect or tower congestion is not decided: with a fast tower the stint should cover; the stint formula does not account for travel delay. See BUG-3 (S4).
Snack bar customers (BUG-F and PR 199): `SNACKROWS` counted every USING row in the bar footprint via `people_view_rows`: only the clerk (315 person-min per day). `lunch_served` signal never fired in 2 days, bar `turned_away` 0, `completed` 2. Cause measured: `planner.plan` route minutes from floor 2 (x40) to the bar on floor 1 = 165.7 min and from floor 3 = 171.2 min, while `lunch_trip_max_minutes` is 40, so `_lunch` takes the desk lunch (no-reach path, no diner). The unit test `tests/unit/sim/snack_lunch_drawn_test.gd` passes (stairs tower, 2 cases, 0 failures) so the drawing is correct when a diner exists; what fails is the reach in a lift-only tower. I did not isolate why the 1-floor route is 165 min (probable lift wait estimate in the planner with a cold or 2-lift setup, not checked). So "seated lunch customers count": 0 here; NOT VERIFIED beyond the unit test in a lift-only tower. BUG-2.

## 5 Movement and clock
- Walk: modal 0.417 cells/frame at 30 fps = 12.51 cells per real second, max 12.50 (config 12.5, as round 3: PASS, unchanged since PR 159). 83,224 walking pairs.
- Day length: first frame of day 1, 2, 3 at real s 224.8, 524.8, 824.8: exactly 300.0 s per game day at x1 (default speed 4, `real_seconds_per_day` 1200). PASS, unchanged.
- Snap-back: 0 backward steps, 0 steps over 1 cell, 0 at minute rollover frames. PASS.
- Move-in: config `move_in_min_minutes` 10, `move_in_max_minutes` 30. 33 tenant rooms: scheduled move_in_minute 371..391 absolute (tenant check 06:00 = 360, so +11..+31), residents spawned at the same minutes. PASS with a minor +1 (top end 31).

## Bugs
- **BUG-1 (S4-Low, evening chain not shrunk for late arrivals; spec not live)**: `PeopleView.home_life` has an `arrive_min` parameter for the late-arrival evening shrink (`_evening_remain`, dishes dropped under 85 min, TV floor 30), but `people_view.gd` `_draw` (call near line 1327) never passes it, and the sim cannot give it from `people_view_rows`. A resident who arrives after the chain start is drawn mid-chain at the step the clock says (cook skipped, 17/48 only), and a late arrival close to bed time may get 0 steps. Repro: `HOME[resident] EVENING` and `EVE-LOW` lines in `report.txt`. Suspect `src/tower/people_view.gd` (call site of `home_life`), `src/sim/simulation.gd` (no arrival minute in view rows). qa-lead to confirm whether the shrink is meant to be live.
- **BUG-2 (S3-Medium, snack bar lunch diners absent in a lift-only tower)**: 0 diners at the snack bar in 2 days; planner route f2 to f1 estimates 165.7 min vs `lunch_trip_max_minutes` 40 (all lunches become desk lunches). Repro: `SNACKDBG` lines in `report.txt`, tower of 15 floors with 2 passenger lifts and 1 service lift. Suspect `assets/data/simulation.json` `lunch_trip_max_minutes` 40 (was tuned before PR 159 slowed lifts to 1.5x) and `src/sim/route_planner.gd` route minutes for lift legs (wait estimate). Unit test with stairs passes. The same pattern as round 3's late clerks (PR 159 did not rescale a limit): likely `lunch_trip_max_minutes` needs the same 1.5x scale, but 165 min is far beyond 60, so the planner estimate also needs a look.
- **BUG-3 (S4-Low, clerk stint end ignores travel delay)**: event hall and bistro customers still in the room 47-137 min after the clerk leaves. Repro: `ROOMDAY` lines in `report.txt`. Suspect `assets/data/simulation.json` `staff.clerk_tail_min` 15 and `src/sim/facility_sim.gd` `clerk_stints` (window + dwell + tail only). Could be considered tower congestion.
- Observation O1 (design question): hotel guests do YOGA, STRETCH, TEA, PHONE, WANDER in rooms besides chair, bed, shower.
- Observation O2: late-arrival shrink not wired, see BUG-1; also leave median 09:38 vs 07:31-08:59 in round 3 not investigated.
- Fixed since round 3 (verified): BUG-A lights vs sleepers (apartments, condos), BUG-B morning chain, BUG-C clerk lateness and event hall stint (stint end gap remains as BUG-3), BUG-E hotel guests drawn in rooms.

## Not verified
Pixel items: Zzz and lying sprites, bath sheet look, kitchen/couch/shower alignment with variants, hotel room light masks (PR 204), clerk positions on `staff_anchors` (round 3 BUG-D, code level not rechecked), cinema (no fit beside shafts), HUD finance render, stairs/escalator speed. Probe caveats: single seed, own tower layout, congested with 2 passenger lifts; the 4-lift variant (24 resident-days, return median 20:10, morning 24/24 complete, 23:30 asleep 0 in main-lit) agrees on morning chain and lights.
