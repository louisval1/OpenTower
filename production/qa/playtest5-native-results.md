# Playtest 5, native (editor build) results

Build: origin/main ae5df21 (worktree /tmp/wt-r4), Godot 4.8 editor build, lavapipe, 1280x720. Driver: `/tmp/p7/p7.gd` (a variant of `/tmp/p4/p4.gd`) pauses the sim, steps `sim.step_minute()` to each wanted minute, lets 4 frames render, and saves the viewport. Evidence: `production/qa/evidence/playtest5/native/` (all crops under 300 KB, each opened with Read).

Method limit: the day sequences are **stepped** (10 game minutes, or 5 for the hotel guest, per capture, sim paused between), not real-time x1. They show the same sim states and people views as x1, but not motion between captures. Run flags: `--evidence-zones`, `--evidence-homedetails`, `--evidence-guests`, `--evidence-tv`, `--evidence-snack-lunch`, `--evidence-visit-shops --evidence-bistro-variant=2 --evidence-bistro-ease`, `--evidence-shopdetails --evidence-type=...`.

## Verdict table

| # | Item | Verdict |
|---|------|---------|
| 1 | Home daily routine visible (PR 202) | PARTIAL: shower (towel figure), kitchen (coffee mug), pouf and bed/sleep all appear over one day; couch never used; sleeper lies on bare floor (B6); shower fixture not visible in that variant (B7) |
| 2 | Loft sleepers, apartment 4 / apartment 5 / condo 3 (PRs 187, 202) | apartment 5 PASS; condo 3 PASS; apartment 4 FAIL (B1, still open) |
| 3 | Hotel lights follow guest sleep, TV standby (PR 195) | Lights PASS; TV standby PASS (see B5 for the open viewer question) |
| 4 | Suite/penthouse windows warm white, not pink-orange (PR 204) | PASS at 21:30 (lit, occupied penthouse); 23:30 and 02:00 PASS-by-absence (no pink-orange glow; rooms dark so no lit-window mask to see); NOT VERIFIED that a lit suite window at 02:00 is warm white |
| 5 | Hotel guest poses (PR 193) | PARTIAL PASS: chair and bed poses correct, nothing in furniture or mid-air; shower cabin pose itself NOT VERIFIED; standing stretch and towel figures on the floor seen (question for designer, B8) |
| 6a | Bistro arrivals ease in without a floater (PR 199) | NOT VERIFIED (captures were 1 game minute apart; the visitor is absent at 12:41 and already seated at 12:42, so the ease happens between the two captures) |
| 6b | Bistro variant 2 seated floater (known open) | STILL PRESENT (B4) |
| 7 | Snack bar lunch customers seated on stools (PR 199) | PASS at one moment (12:26, three diners seated on stools at tables); 12:00 to 13:30 not swept |
| 8 | Staff anchors for older variants 0-3 (PR 200) | snack bar PASS, bistro PASS, boutique FAIL on variants 0 and 1 (B9) |
| 9 | Room details wave 6 (PR 203) | PASS for homes (page 0) and penthouse variants 0-1; penthouse fixture variants 2-3 show purple placeholder boxes (fixture artifact, B10 S4) ; snack bars and bistros render with details in the staff images |

## 1. Home daily routine (follow one resident, `--evidence-zones`, resident uid 1, floor 3)
Images: `home-day-morning-0530-0720-editor.png` (05:30 to 07:20, every 10 min), `home-day-evening-2000-2350-editor.png` (20:00 to 23:40, every 20 min). Resident is away from 08:00 (walks to the stairs, leaves at about 08:30) and returns at about 19:50.
- 05:30 to 05:40: asleep, `Zzz` bubble. 05:50 to 06:30: in a bath sheet (shower), drying head at 06:10. 06:40 to 07:20: standing holding a steaming mug (kitchen), then briefcase. Evening: sits on an orange pouf with a book or phone (20:00, 20:20, 20:40, 21:20 to 22:20), stands with a mug at 21:00 and 22:40, TV on until 22:20, off at 23:00, lies down by 23:00, `Zzz` by 23:20.
- A full day of home actions is visible: sleep, shower, kitchen, pouf, TV. PASS for the routine being visible.
- The **couch was never used** by this resident in the whole day (green couch empty at every capture). Previous round saw sofa use in a different fixture; couch NOT VERIFIED here.
- **B6 (S3): sleeper on bare floor.** In this room (floor 3, x49, second apartment on the floor, variant not logged) there is no bed in the room at all; at 05:30 and 23:00 to 23:40 the resident lies flat on the floor in front of the wall, with a small `Zzz` bubble and no mattress under. See `/tmp/p7/s0530.png` crop (not retained) and the 23:00 to 23:40 tiles in `home-day-evening-2000-2350-editor.png`. The room has couch, TV, table, shelves, no bed or sleeping furniture. Either a bed-less variant gets a floor sleep anchor or the variant is missing its bed art.
- **B7 (S4): shower in a room with no shower fixture.** The bath-sheet figure at 05:50 to 06:30 stands at the right end of the room next to the dining table, with no shower cabin or tub anywhere in the room.

## 2. Loft sleepers at night (`--evidence-homedetails --evidence-page=1` and `--page=0`, 02:00)
Images: `loft-sleepers-variants4-5-0200-editor.png`, `loft-variant4-zoom2-0200-editor.png`, `condo3-sleeper-0200-editor.png`.
- Apartment variant 5 (desk-under-loft with shelves, sleeper at the right): lies on the loft deck, head on the pillow. PASS.
- Condo variant 3 (loft above a ladder, telescope room): lies on the loft mattress, head on pillow. PASS.
- **B1 (S3, still open): apartment variant 4 (green and grey loft with an easel and stool under it).** The sleeper lies about one deck below the mattress: body is under the deck plank and in front of the easel, in mid-air above the floor. The loft mattress above is empty. Zoom 2 shows it clearly. Data: `bed_lift` for apartment variant 4 is 120, variant 5 is 131 (assets/data/room_variants.json, `bed_lift.apartment[4]`), and variant 5 sits right at 131 with a similar deck height, so 4 most likely needs about 131 too. Repro: `godot --path . -- --evidence-homedetails --evidence-page=1 --evidence-daynight=02:00` (floor 1, left apartment).

## 3. Hotel lights, sleep and TV standby
Images: `hotel-left-block-2330-editor.png` (zoom 0 crop at 2x), `hotel-guest-follow-2030-2325-editor.png` (follow one guest pair, 5 min per tile to 23:25), `tv-standby-2100-2330-0200-1200-editor.png`.
- `--evidence-guests` now draws guests lying in bed with `Zzz` at 23:30 (a change from round 4, where guests were never drawn). At 23:30 the rooms with a sleeping guest are dark; at 20:30 to 22:30 the occupied rooms are lit with warm lamps. In the followed room: lit to 23:00 (one guest still up in a bath sheet), dark by 23:10 with one guest asleep on the bed. PASS. Small lag: at 23:00 the room is still lit while the other guest is in bed; same minor lag as B3 of round 4.
- TV (`--evidence-tv`, floors 2 and 3, right room): 21:00 TV on with a bright screen; 23:30 and 02:00 black screen with a cyan glow halo; 12:00 black with no halo. Standby (dark screen plus small cyan glow) PASS. The halo is large and soft (several screen-heights wide), a taste question for art.
- **B5 (S4, unconfirmed, still open):** at 21:00 the TV is on in both rooms with nobody on the couch (resident stands in the kitchen area). The `--evidence-tv` mode forces `present` to 99 (src/main.gd line 1136), so this may be an evidence artifact; not confirmed in a real tower.

## 4. Suite/penthouse windows
Images: `penthouse-window-2130-2330-0200-editor.png` (empty penthouse rooms at 21:30, 23:30, 02:00), `penthouse-lit-window-2130-editor.png` (occupied penthouse at 21:30).
- 21:30 occupied penthouse: window glow is pale blue-white with a city skyline, no pink or orange. PASS.
- 23:30 and 02:00: windows show dark-blue city view, no orange or pink in any of the three frames. Rooms were dark at these hours, so the lit-window mask was not active; I could not see a lit warm-white window at 23:30 or 02:00 (no guest awake in a penthouse then). PASS for not pink-orange, NOT VERIFIED for warm-white at 23:30 and 02:00.

## 5. Hotel guest poses
Image: `hotel-guest-follow-2030-2325-editor.png`, `hotel-guest-poses-2030-2220-editor.png` (overview, hotel rooms 3 floors, 20:30 to 22:20).
- Chair: a guest sits in the dark-green armchair with a suitcase at her feet from 20:30 to 22:40, hips on the seat, feet on the floor. PASS.
- Bed: lies flat on the mattress with head on the pillow at 23:00 to 23:20; also across the whole hotel at 23:30. PASS.
- Shower: at 22:50 and 23:00 a guest in a bath sheet stands in the middle of the room near the chair, not in the shower cabin (cabin at the left edge). Shower pose inside the cabin NOT VERIFIED.
- **B8 (S4, design question):** floor-standing guests that are neither chair, bed nor shower pose: a guest with both arms up (stretch) at the left edge at 21:30, guests walking around inside rooms at 20:30 to 22:20 in the overview. None in furniture or mid-air. If the rule is "chair, bed, shower only", these standing figures violate it; if standing on the floor is allowed, PASS.

## 6. Bistro
Image: `bistro-ease-variant2-1241-1249-editor.png` (`--evidence-visit-shops --evidence-bistro-variant=2 --evidence-bistro-ease`, 12:41 to 12:49).
- **B4 (known open, shops thread):** the visitor appears at 12:42 already in a seated crouch with no chair under it, between the blue velvet chair (occupied by a standing waiter-sized figure to its left) and the pink chairs at the right table. It stays in that pose to 12:49. Same floater as round 4.
- Arrival ease (6a): not verified, see table.

## 7. Snack bar lunch
Image: `snack-lunch-1226-editor.png` (`--evidence-snack-lunch`, stops at 12:26 with 3 diners). Two diners sit on green stools at round tables with plates, one stands at the counter. PASS at this moment.

## 8. Staff anchors, variants 0 to 3 at 12:30 (`--evidence-shopdetails`)
Images: `staff-anchors-sn-variants0-3-1230-editor.png`, `staff-anchors-bi-variants0-3-1230-editor.png`, `staff-anchors-bo-variants0-3-1230-editor.png`, `boutique-clerk-outside-wall-1230-editor.png`.
- Snack bar: all four clerks stand at the right end of the counter, feet on the floor. PASS. (The fifth row at the top of the crop is partly cut.)
- Bistro: all four staff stand on the floor between tables, none in a chair or a table. PASS.
- **B9 (S3): boutique variants 0 (dress shop) and 1 (jewellery) put the clerk on the right wall.** Both clerks stand straddling the room's right edge, half outside the room, against the next cell's wall (the zoomed crop shows the jeweller's body over the wall line). Variants 2 and 3 are inside the room. Data: `staff_anchors.boutique` = [705, 670, 600, 140, 620, 99, 306] px with a 768 px (12 cell) room (assets/data/room_variants.json); 705 and 670 are too far right for the sprite's body width; try about 640 or 600.

## 9. Room details wave 6
Images: `room-details-homes-page0-2100-editor.png`, `room-details-penthouse-2100-editor.png`.
- Homes page 0 (apartments 0-3, condos 0-3) at 21:00: wall clocks, TVs with test screens, shelves, plants, instruments, a stuffed bear shelf; residents drawn standing, no overlaps. PASS.
- Penthouse variants 0 and 1: telescope, clock, shelves, sofas, rumpled bed, floor plants; no overlap. PASS.
- **B10 (S4, fixture):** `--evidence-shopdetails --evidence-type=hotel_penthouse --evidence-page=0` shows floors 3 and 4 as purple placeholder boxes labelled "Hotel Penthouse"; only two penthouse variants exist and the flag asks for variants 2 and 3. Fixture issue, not a player-facing bug.
- Snack bar and bistro details are visible in the staff images (shelves, clocks, chandeliers, produce, lamps) with no obvious overlaps.

## Bug list

| ID | Severity (proposed) | Repro | Suspected file |
|----|----|----|----|
| B1 | S3 apartment variant 4 sleeper under the loft, not on it (open since round 4) | `-- --evidence-homedetails --evidence-page=1 --evidence-daynight=02:00`, floor 1 left | `assets/data/room_variants.json` `bed_lift.apartment[4]` (120 vs 131) |
| B4 | S3 bistro variant 2 seated visitor floats with no chair (known, shops thread) | `-- --evidence-visit-shops --evidence-bistro-variant=2 --evidence-bistro-ease`, 12:42 | `assets/data/room_variants.json` `seat_anchors.bistro[2]`, visitor seat pass in `src/tower/people_view.gd` |
| B5 | S4 TV on with nobody watching (unconfirmed, evidence flag forces presence) | `-- --evidence-tv`, 21:00 | `src/main.gd` line 1136, `src/tower/room_details.gd` `tv_state` |
| B6 | S3 resident sleeps on the bare floor in a bed-less apartment variant | `-- --evidence-zones --evidence-daynight=05:30`, floor 3 second apartment, 05:30 and 23:00 | `assets/data/room_variants.json` `bed_anchors`/`home_zones` for that apartment variant (variant not logged: re-run with the PL log in `/tmp/p7/p7.gd`) |
| B7 | S4 bath-sheet figure at a spot with no shower fixture | same run, 05:50 to 06:30 | `assets/data/room_variants.json` `home_zones` (shower zone for that variant) |
| B8 | S4 question: standing stretch and towel poses on the hotel floor | `-- --evidence-guests --evidence-daynight=20:30`, follow a hotel_double guest, 21:30 and 22:50 | `src/tower/people_view.gd` hotel guest activity table, `home_effective_act` |
| B9 | S3 boutique variants 0 and 1: clerk straddles the right wall | `-- --evidence-shopdetails --evidence-type=boutique --evidence-page=0 --evidence-daynight=12:30`, floors 1 and 2 | `assets/data/room_variants.json` `staff_anchors.boutique[0..1]` (705, 670) |
| B10 | S4 fixture: purple placeholder penthouse variants 2 and 3 | `-- --evidence-shopdetails --evidence-type=hotel_penthouse --evidence-page=0` | `_build_evidence_shopdetails_tower` in `src/main.gd` |

## Not verified
Real-time x1 motion (captures are stepped); couch use; shower cabin pose (home and hotel); bistro arrival ease sub-minute; snack lunch across 12:00 to 13:30; lit warm-white suite window at 23:30 and 02:00; condo variants other than 3 and apartments other than 4, 5 for sleep; staff anchors for variants 4 and up.

## Note for the main session (memory candidates)
The driver `/tmp/p7/p7.gd` (args `--caps=HH:MM,..`, `--from --to --step`, `--rel=N`, `--follow=role --pick=N --minfl=N`, `--zoom=-1` keeps the evidence camera) and `/tmp/p7/run.sh tag evidenceflags -- driverargs` gives stepped captures without `--write-movie`; it also logs the placement variants (`PL` lines). Learned this run.

## After fix (PR 206, branch claude/fix-round4-data, worktree /tmp/wt-data5)
Same driver (`/tmp/p7/p7.gd`, stepped, sim paused), pointed at `/tmp/wt-data5`. Crops in `production/qa/evidence/playtest5/native/fix206-*.png`.
- **B1 apartment variant 4 (lift 150): PASS.** `fix206-loft-variant4-0200.png` (`--evidence-homedetails --evidence-page=1 --evidence-daynight=02:00`, floor 1 left). The sleeper now lies on the loft deck, head on the pillow end, Zzz bubble above, no longer in mid-air under the plank. Residual: the body sits on the front edge of the deck, slightly in front of the (green) mattress rail; about 3 to 5 screen px low at zoom 2, within art tolerance, not a bug.
- **B9 boutique variants 0 and 1: PASS.** `fix206-boutique-v0-v1-1230.png` (`--evidence-shopdetails --evidence-type=boutique --evidence-page=0 --evidence-daynight=12:30`). Dress shop clerk stands beside the counter and the jeweller stands at the display case, both fully inside the room, clear of the right wall (about 60 px inside at zoom 1). The other two floors were not touched.
- **B6 apartment variants 2 and 3, night and morning: PARTIAL.** Images `fix206-apt-v2-v4-0530.png`, `fix206-apt-v2-v4-2330.png` (`--evidence-zones --evidence-daynight=05:30`, 05:30 and 23:30). In this tower, "floor 3 second apartment" is variant 4 (loft), not a bed-less one; the placement log shows only one variant 2 apartment (cell 42,3, row 2 of the crop) and **no variant 3 apartment** (a variant 3 condo exists at floor 1, not checked).
  - Variant 2 (no bed in the art): at 05:30 and 23:30 the resident is standing upright on the floor; nobody lies on the bare floor and there is no bath-sheet figure at the table. PASS for variant 2.
  - Loft variant 4 on floor 2 left: a resident in white stands at 05:30; at 23:30 they sleep on the loft deck. Plausible, though the white outfit could be a towel; not zoomed, so I did not rule on it.
  - Apartment variant 3: **NOT VERIFIED** (not in this fixture's tower).
- Not verified: sleeping poses of the remaining variants, real-time x1 motion.
