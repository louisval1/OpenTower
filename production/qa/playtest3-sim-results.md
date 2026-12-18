# Playtest 3 sim-level results (round 2)

Base: origin/main 7709060 (detached). Real config (`assets/data/simulation.json`, `facilities.json`, `room_variants.json`). No src/ edits.
Probes: `tools/qa/playtest3_sim_probe.gd` (3 game days at x1, 1/30 s frames, 30 offices + 12 apartments, 1 lift on floors 0-8, late build at day 1 10:00), `tools/qa/playtest3_pace_ladder.gd`.
Traces: `production/qa/evidence/playtest3/sim/movein_paths.json` (per tenant first view and path), `home_activity.txt` (per resident, sit samples and activity histogram).

## Verdicts
| # | Item | Verdict |
|---|------|---------|
| 1 | Move-in (PR 148) | PASS on street-edge entry and path; PARTIAL on delay (observed 15-35 game min vs stated 10-30) |
| 2 | Residents at home (145/150/151) | PASS for sitting anchors (data level); NOT VERIFIED for chair/sofa/bed kind and lying; NOT VERIFIED for office desk seats and for visual placement |
| 3 | Floor line (146) | PASS (max 13.65 px) |
| 4 | Pace (152) / PR 138 | PASS |
| 5 | Office staffing, lift queue | PASS (2 per office); queue data below |

## 1 Move-in
- 72 tenants (60 office, 12 apartment), 0 failures. Every first view is on floor 0 at x 127.5-128.0, i.e. past the lot edge (lot = 120 cells; street approach 8 cells), floor_pos 0.0, state WALKING. None spawned inside a room.
- Path (uid 7, office): x 127.5 -> 60.0 along floor 0 (lobby, 18.75 cells/real s), LIFT_WAIT at x 60 (lift cell), LIFT_RIDE, then WALKING on the home floor, USING at home x. All 72 reached their home floor/x (72/72 arrived).
- Delay from reachable to spawn: min 15, max 35 game min (n=72). Late-built rooms (day 1 10:00): spawns at +15, +25, +30, +35. Sim schedules move_in_minute at +10..+30 but only tests it every 5 min (`move_in_check_minutes` = 5), so the real spawn can be up to 4 min late. Flag: low severity; either widen the doc to 10-34 or check every minute.
- Gap spawn -> first view: apartments +1 to +2 min; office workers wait for their next "arrive" slot (up to 65 min when spawned before 08:00). By design, noted.

## 2 Residents at home
- 12 residents x 1440 game min (0.25 min steps) = 69,120 samples. Sitting (OLD_SHEET frame F_SIT) = 9,969 samples (14%). Sit not on a seat anchor of the unit's variant: 0. x outside the room: 0 px. Every variant of apartment/condo/hotel_*/penthouse_critic/office has at least one anchor.
- Activities seen over a day (counts of quarter-minute samples): REST_SIT 10167, TEA 3791, STRETCH 3729, COOK 3724, PHONE 3654, TV 3618, IDLE 3604, DISHES 3598, READ 3538, YOGA 3500, GUITAR 3392, WATER_PLANTS 3358, WINDOW_GAZE 3351, WANDER 3304, DUSTING 3296, LAPTOP 3246, LAUNDRY 3226, SWEEP 3024.
- Idle all day: 0 of 72 tenants stayed in one state during day 1.
- Sitting y: seated and home rows are lane 0, so offset from floor line is 0.0 px (see item 3).
- NOT VERIFIED: anchor "kind". room_variants.json stores only chair centre x (px) and facing; there is no chair/sofa/bed type and no lying pose in HomeAct. I cannot tell from data whether an anchor lines up with art; the web screenshots must confirm. Office seated rows (RoomVariants.seat_plan, overflow standers) were not probed.

## 3 Floor line
- Person foot offset above the floor line: lane 0 = 0.00 px, lane 1 = 6.83, lane 2 = 13.65 (WALKING, LIFT_WAIT, USING, all states, whole 3 days). Max 13.65 px <= 14. PASS.
- Lift car at stops (24,592 samples): cab floor sits exactly 6.0 px above the floor line (MARGIN = 6), constant. Riders' floor_pos equals car floor_pos (max mismatch 0.0).
- FYI, above 14 px: office workers at a desk (deskback sheet) are drawn 38 px higher (`DESKBACK_LIFT_PX`, deliberate for the chair art). Check by screenshot that they do not float.

## 4 Pace
- Ladder (speeds 0, 1, 4, 8, 16 = Pause, x0.25, x1, x2, x4): configured 1200, 300, 150, 75 s/day. Measured over 60 real s: x0.25 1183 s/day, x1 298.9, x2 149.7, x4 74.9; Pause 0 min. Clock days in the 3-day run: day 1 to 2 and 2 to 3 each exactly 300.0 real s. PASS (about 0.4% low from tick rounding).
- Walk: 18.75 cells per real s at x1 (max per-frame step 0.625 cells at 30 fps = 18.75/30).
- Lift: peak 5.99 floors/real s = 0.167 s per floor (config 0.1667), mean while moving 5.92.
- PR 138 snap-back: 3 game days at x1, about 4,300 minute rollovers, every walking person tracked frame to frame: 0 backwards steps, 0 steps > 1 cell, max step = expected 0.625. PASS.

## 5 Staffing and lift queue
- 30 offices: 30 with exactly 2 tenants, catalog occupants = 2. PASS.
- Lift queue: peak 46 people in LIFT_WAIT at the single shaft (rush, 30 offices on one lift). People view draws 24 slots (QUEUE_MAX_PER_ROW 12 x 2 rows) and `lifts.queue_draw_max` = 12; the rest rely on the "N+" badge. Data only; whether the badge reads correctly needs a screenshot.

## Bugs
- BUG-A (S4-Low, spec mismatch): first move-in lands 10-34 game min after the room becomes reachable, not 10-30. Repro: run `playtest3_sim_probe.gd`, compare `avail_min` and `spawn_min` in movein_paths.json (max 35 with the probe's own 1-min availability sampling). Suspect `src/sim/simulation.gd` `_run_first_move_ins`, called every `move_in_check_minutes` (5) in `_run_minute_work`; `assets/data/simulation.json` schedules.move_in_check_minutes.
- No other defects found at sim level.

## Native captures (round 2)
Editor build (Godot 4.8 native, lavapipe, `--write-movie` 1280x720, zoom index 3 = 2.0x, the maximum zoom step), NOT the deployed web build. Driver: `/tmp/qadrv/drv.gd` (outside the repo, run with `-s`; it loads `main.tscn` with the stock `--evidence-*` flag, then sets speed x1 and follows a lift car or a seated person; no `src/` edit). Flags: `--evidence-lifts` (25-floor tower, 5-car shaft, 08:30), `--evidence-home` with `--evidence-daynight=20:00` / `23:30`, `--evidence-lifts` workers after 08:50. Images in `production/qa/evidence/playtest3/native/`, all 100 KB or less, 2x crops of the 1280x720 frames. The apartment tower has only 16 residents (the home fixture), the lift tower 300 people.

### A. Lift rider feet vs cab floor
Images: `lift-stopped-zoom2x-editor.png` (car stopped at floor 11, doors open, 12 riders), `lift-moving-zoom2x-editor.png` (car mid-travel between floors 8 and 9, 13 riders), `lift-alighting-zoom2x-editor.png` (floor 12, three people stepping out onto the landing).
- Riders are not person sprites. They are baked silhouettes inside the cab textures (`assets/sprites/glossy/lift/env_lift_cab_pax{2,4,6}_224x160.png`, picked by `LiftView.cab_variant`). Texture measurement: silhouette opaque rows 30-145, cab floor trim starts at row 146, so feet-to-cab-floor gap = 0 px in the art. Cab bottom = slab top (floor line - 32 px, `LiftView.cab_origin` + 160), so the cab floor surface is 14 px above the landing's slab top. Same in motion (one texture, nothing offset).
- On screen, stopped car at 2x: silhouette feet end at y 523, the dark door-opening bottom/landing sill is at y 550: 27 screen px = 13.5 world px. The open-door overlay hides the cab floor strip (rows 146-160), so the riders look about 14 px above the landing, on a floor that is not drawn. The walkers stepping out (alighting image) have feet at the sill (y 550), so a person leaving the car drops 14 px.
- Web finding (rider sprite about 30 px above cab floor, with hat and legs, in an empty-cab texture): NOT reproduced in about 400 native frames (stopped, moving, boarding, alighting); no person sprite is ever drawn inside a cab natively. Possible cause on web: a walker or queue person at an upper floor in the same column drawn over a car at a stop (their feet are on that floor's slab top), not a rider.
- Verdicts: feet on cab floor, silhouettes in cab art: PASS (0 px). Rider vs landing sill: PARTIAL, 13.5 px step (matches the 14 px allowance, cosmetic S4). Web 30 px rider: NOT VERIFIED natively (not reproduced; web evidence remains the only sighting).
- Suspected files if the 14 px step is to be fixed: `src/tower/lift_view.gd` (`CAB_OFFSET`, door-open overlay drawn over the cab floor) and the cab textures above.

### B. Residents at home and seated workers
Images: `home-evening-pouf-2x-editor.png` (20:05), `home-evening-island-stool-2x-editor.png` (20:18), `home-evening-bench-2x-editor.png` (20:51), `home-evening-sofa-2x-editor.png` (20:40), `home-night-reading-2x-editor.png` (23:42), `office-desk-workers-2x-editor.png` (08:57), `office-desk-worker-wood-desk-2x-editor.png` (09:04).
- Pouf, 20:05: PASS. Resident sits on the pouf, feet on the floor, seat and hips touch the pouf.
- Sofa, 20:40: PASS (minor). Hips on the sofa front edge, feet on the floor; the figure overlaps the sofa slightly in front of the seat cushion, reads as sitting on it.
- Kitchen island stool, 20:18: FAIL (sit in mid-air). The resident is seated in front of the left stool: her hips are about 80 screen px (about 40 world px) below that stool's seat, her legs are bent forward with the feet on the floor and nothing is under her. The stool sits behind her and is empty-looking.
- Bench, 20:51: FAIL (sit in mid-air). An elder sits with hips at about y 485 and feet on the floor, in front of a green bench whose top is at y 435 and whose face ends at y 465; the bench is behind and about 25 world px higher than the hips, nothing is under the figure (the rug is). Reads as a squat on air.
- Standing in furniture: not seen in the captures reviewed.
- Night, 23:30-00:10: residents are mostly absent from the visible rooms (16 residents, camera followed one resident at a time). One resident stands reading at 23:42 with feet on the floor (PASS). No resident is shown lying in bed or sleeping (no lying pose exists), NOT VERIFIED beyond that; sample is small.
- Offices (30 offices tower, 08:50-09:20): PASS. Back-view workers sit on the desk chairs, chair wheels on the floor art, no floating, 6 rows checked including two at a corner desk with the wood table. `DESKBACK_LIFT_PX` 38 matches the chair art.
- Suspected files for the two FAILs: `src/tower/people_view.gd` (seat pass: `_seat_x`, `HOME_SEAT_CLEAR_PX`, self-seated activities) and `assets/data/room_variants.json` (seat anchor centre x for the island-stool and bench variants; the anchor x is not where the furniture art is, and the seated sprite is drawn at floor depth, not at seat height). Which variant ids the two rooms use was not extracted (both are condo-type living rooms at floors 1-3); needs `RoomVariants.seat_anchors` dump for the placement.
- Proposed bug (qa-lead to rule severity, S4 cosmetic): "Seated resident drawn on empty floor beside or in front of stool and bench at home".

## After seat fix (worktree /tmp/wt-seat, branch claude/fix-seat-anchors, uncommitted)
Same native setup as round 2 (Godot 4.8, lavapipe, 1280x720 movie, zoom 2.0x, `--evidence-home --evidence-daynight=20:00`, speed x1), run with `--path /tmp/wt-seat`. The camera follows a resident picked by uid (driver copies in `/tmp/qadrv/`, not in the repo), so the frames are at the same sim minutes as before to within a few minutes. Crops are in `evidence/playtest3/native/`.
- Island stool, `fix-stool-after.png` (20:17): PASS. The resident sits ON the left stool, hips at seat height, thighs over the seat, feet on the stool footrest. Nothing is sitting in front of the stool in mid-air any more.
- Bench, `fix-bench-after.png` (20:15): PASS. The elder sits on the bench seat, hips at cushion height, feet on the rug. A second sample at 20:36 looked the same.
- Pouf, `fix-pouf-after.png` (20:22): no regression. Cross-legged on the pouf with a laptop.
- Sofa, `fix-sofa-after.png` (20:44): no regression. Hips on the front of the sofa seat, feet on the floor, same as the round 2 PASS (minor).
- Caveat: one run per scene, residents sit only part of the time, so the sample is small. Standing, walking and other activities were not re-checked beyond what shows in the contact sheets.
