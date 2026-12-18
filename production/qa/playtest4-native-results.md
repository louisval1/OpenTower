# Playtest 4, native captures (round 3)

All evidence is the **editor build** (Godot 4.8 native at origin/main 4e5e94c, lavapipe, `--write-movie` 1280x720), NOT the deployed web build. Driver scripts live outside the repo in `/tmp/p4/` (`p4.gd`: loads `main.tscn` with a stock `--evidence-*` flag, sets speed, zoom and camera, optional sim jump and follow-a-person; `/tmp/qadrv/drv6.gd` for the follow-a-resident runs). No `src/` edit, no commit, no import/export. Speed note: `sim.set_speed(n)` takes the clock's speed values (1 = x0.25, 4 = x1, 16 = x4); n = 2 is silently rejected and leaves the sim paused. Images: `production/qa/evidence/playtest4/native/` (all under 300 KB, each opened and viewed). Fixtures hold few people (home tower 16 residents, hotel tower about 12 guests), so every verdict is a small sample, one run per scene.

## Verdict table

| # | Item | Verdict |
|---|------|---------|
| 1a | Residents in bed with Zzz at night (PRs 165, 173, 175, 176) | PASS for bed use, with FAIL on one loft-bed variant (B1) |
| 1b | Home routine uses bed, shower, kitchen, couch across a day | PARTIAL: bed, kitchen (counter, dishes), bath-sheet drying, pouf and standing-reading seen; shower cabin and couch NOT VERIFIED |
| 2 | Hotel guests using the redrawn rooms (PR 179) | NOT VERIFIED (B2): redrawn art visible, guests never drawn using bed, shower or seat |
| 3a | Home lights on at night, off by day and dawn | PASS (occupancy-gated, see notes) |
| 3b | Office lights the reverse | PASS (subtle by day, dark and monitors off at night when empty) |
| 3c | Windows track the clock | PARTIAL: sky and tint track day, dusk, night; window glow at night in some rooms looks warm, see note |
| 3d | Lights vs sleepers at 23:30 | PARTIAL: rooms go dark once Zzz starts; lights stay on up to about 16 min while the resident is already lying down (B3, S4) |
| 4 | Shop and restaurant clerks and visible customers (PRs 161, 177) | Clerks PASS; customer seat FAIL (B4) |
| 5 | Apartment TVs lit when someone watches; new office/shop variants (PRs 166, 177) | PARTIAL: TV lit with a resident in front PASS; one lit TV with nobody visible (B5, unconfirmed); variants seen but not exhaustively |

## 1. Night sleep and home routine
Images: `sleep-0200-editor.png` (02:00), `sleep-2330-editor.png` (23:30), `sleep-lights-timeline-2302-0019-editor.png` (6 tiles 23:02 to 00:19, floors 4, 3, 2 of the condo column), `sleep-loft-midair-0648-editor.png`, `home-morning-sheet-editor.png` (06:30 to 07:50, zoom 2x follow), `home-evening-sheet-editor.png` (20:00 to 21:55). Flags: `--evidence-sleep` (23:00, 23:30, 02:00), `--evidence-zones --evidence-daynight=06:30`, `--evidence-home --evidence-daynight=20:00`.
- 02:00: all 4 residents of the sleep fixture lie in bed with `zzZ` bubbles, rooms dark (only bunk lamp or bedside lamp where a night-lamp subset applies). PASS. Hotel rooms in the same fixture are empty at that hour (no guests booked in this fixture).
- 23:00 to 00:19 timeline: residents shower (bath-sheet figure at 23:02 to 23:16 on the top floor), walk to bed, lie down with a blank "..." bubble, then the bubble turns to `Zzz` and the room lights go off. By 23:48 all four are asleep. Sleep pose lies flat on the bed or on the bunk's lower deck on 3 of 4 room types. PASS.
- Morning (zones 06:30 to 07:50): resident wakes, stands up from bed, stands at the kitchen counter (drying hair in a bath sheet), cleans bed (make-bed pose), sits cross-legged on a pouf with a laptop (feet on floor, hips on the pouf), walks out with a briefcase. Kitchen and bed: PASS. Pose errors: standing-in-furniture not seen.
- Evening: pouf with phone (PASS), standing and reading near the bench (not on it), two residents walking together, washing dishes at the kitchen counter (plate with bubbles), sitting on pouf with laptop. Couch/sofa and shower cabin were not reached in these runs (the followed residents did not use them); NOT VERIFIED. The earlier round (playtest3) already covered the sofa.
- **B1 (FAIL, loft-bed sleeper in mid-air)**: `sleep-loft-midair-0648-editor.png`, 06:48, floor 2 condo with the green loft bed on the right and a green bench in front. The resident lies flat about 90 screen px (45 world px) above the floor, beside the loft ladder, with nothing under her; the mattress is a full deck higher (at the head of the ladder). The pose is neither on the loft mattress nor on the floor. Other loft/bunk variants (easel loft, desk-under-bunk) place the sleeper on the lower deck correctly, so this is one variant's bed anchor.

## 2. Hotel guests
Images: `hotel-evening-rooms-editor.png` (19:06 to 21:30, zoom 1.0x), `hotel-guest-checkin-editor.png`. Flag `--evidence-hotel` plus x4 run, and a sim jump to 20:30 followed by a guest-follow camera.
- The redrawn rooms (bed, shower cabin, armchair/sofa, big window with city view) render correctly and light up in the evening (suite window glows). Art PASS.
- Guests are drawn only while checking in, with luggage, walking along the corridor and entering the room (`USING` for a few seconds, figure standing in front of the bed). Across about 2,400 frames from 10:00 to 22:50 and a second 900-frame run from 20:30, no guest was drawn lying, showering or sitting in a room. Rooms look empty (and unlit) while the guest is checked in. This is the same behaviour the 2026-12-17 README note records ("guests are inside rooms and not drawn"), but the code carries guest home activities (`home_effective_act`, tea/read/stretch), so it is unclear if drawing guests in rooms is intended; qa-lead/designer ruling needed.
- **B2 (NOT VERIFIED / possible gap)**: PR 179 "unverified on screen" stays unverified: no guest-in-room pose to check against the new bed, shower and seat.

## 3. Lights and windows
Images: `home-lights-by-clock-editor.png` (home tower at 05:30, 07:30, 12:00, 17:30, 18:45, 19:30, 21:00), `office-lights-day-vs-night-editor.png` (06:30, 10:00, 21:30, same office floors), `tower-by-clock-editor.png` (whole tower at 06:30, 10:00, 17:50, 19:30, 21:30, 23:30).
- Home: lights off at 05:30 (sleepers), 07:30, 12:00 and 17:30. At 18:45 and 19:30 rooms are empty (residents out) and dark; at 21:00 the rooms with a resident home are lit (ceiling lamp, sconces, window glow), with residents reading and tidying. Lights follow presence plus darkness as the spec says (`design/quick-specs/day-night-lighting.md` section 2), so "off at dusk" cannot be told from "off because empty" with this fixture. PASS for night-on, day/dawn-off; dusk onset NOT VERIFIED.
- Office: at 10:00 two workers sit at desks, monitors lit, ceiling strips slightly brighter than 06:30 (subtle day lamp, mean RGB 128,118,100 vs 127,110,89 in the compared box). At 21:30 and 23:30 monitors are dark, rooms dim with the night tint. PASS (the reverse of homes). No late-working office was in the fixture, so "lit at night while worked" is NOT VERIFIED.
- Windows and sky: 06:30 low orange sun, 10:00 blue sky, 17:50 sun low and warm, 19:30 purple dusk, 21:30 and 23:30 dark with stars; room tint follows. PASS. Notes: at 19:45 a bright white disc stands high in the dusk sky (`--evidence-details`, 19:45); `day_night.json` has the sun up until 18.5, so it is probably the moon, not determined. Hotel suite windows still glow warm sunset-orange at 21:30 (`hotel-evening-rooms-editor.png`, bottom right) well after dark; may be the lit-window mask (`_glow`) over sunset-coloured art, S4 art question.
- Lights vs sleepers at 23:30: see timeline image. Rooms with a sleeping resident (Zzz) are dark. **B3 (S4)**: a resident lying in bed with a `Zzz` bubble at 23:16 still has the ceiling lamp and window glow on (top floor tile, second column); lights go off by 23:32 (a different room: sconces lit at 23:32 while the resident lies with a blank bubble, dark by 23:48). Lights lag sleep by up to about 16 game minutes because the light bedtime hash and the resident's bedtime are not the same moment; cosmetic.

## 4. Shops and restaurants
Images: `shop-snackbar-clerk-editor.png`, `shop-bistro-boutique-clerks-editor.png` (`--evidence-shop-staff`, 12:10), `bistro-customer-midair-editor.png` (`--evidence-visit-shops`, 22:12, 2x).
- Snack bar: clerk stands at the right end of the green counter, in front of it, feet on the floor, cash register beside her. PASS. Bistro: two staff at tables (waiter and cook/greeter, one chair each side), feet on the floor. PASS. Boutique: clerk behind the shop counter at the till. PASS. All four clerks have `USING` state at 12:42 and stay put.
- **B4 (FAIL, customer sits in mid-air)**: bistro with the dark-blue velvet chairs, 22:12, a seated elder customer holding a cup sits at an x between two tables, hips level with the chair seats, with no chair under him (neighbouring chairs are about 90 px left and 170 px right). The visitor seat anchor is not on any chair. Visitors were seen (2 in the fixture) but only this one was framed; the boutique customer was not framed.

## 5. TVs and new variants
Image: `tv-2100-editor.png` (`--evidence-tv`, 21:00, zoom 1.0x; floors 1 to 3).
- Floor 1: TV on (white screen with blue and red blocks), a resident beside the couch holding a plate; sconces and ceiling lamps lit. PASS. Floors 2 and 3 TVs were on with a coloured test-card style screen and lit ceiling lamps, but no resident visible in those rooms. **B5 (unconfirmed, S4)**: either the resident is in a room spot not drawn (asleep/away) while `present` is 1, or the TV turns on without a viewer. Needs a follow of the resident uid to settle; not done.
- The two new TV variants (2 and 3) render differently in the three rooms; no overlap with furniture or floating screen. New office variants (office-lights images) and shop variants (clerk images) all render without gaps. Not every PR 166/177 variant was inspected: NOT VERIFIED for the rest.

## Bug list
| ID | Severity (proposed, qa-lead to rule) | Repro | Suspected files |
|----|----|----|----|
| B1 | S3 loft sleeper floats | `godot --path . -- --evidence-zones --evidence-daynight=06:30`, speed x1, zoom 2x, follow the resident asleep in the floor 2 condo with the green loft bed and bench (about 06:48) | `assets/data/room_variants.json` (`sleep`, `bed_anchors` for that loft variant), `src/tower/people_view.gd` (sleep lift) |
| B2 | question / S3 | `--evidence-hotel`, x4 to 20:00 to 22:00, follow a guest; guests are never drawn in rooms | `src/tower/people_view.gd` (hotel guest visibility, `home_effective_act`), `src/sim/simulation.gd` (`guest_phase` 2 visibility) |
| B3 | S4 lights lag sleep | `--evidence-sleep --evidence-daynight=23:00`, x1, watch the top-floor condo 23:02 to 23:48 | `src/tower/glow_model.gd` / glow layer bedtime hash vs resident bedtime (`assets/data/glow_rules.json` `sleep`) |
| B4 | S3 bistro customer in mid-air | `--evidence-visit-shops` (22:12), camera on the bistro with the blue chairs, 2x | `assets/data/room_variants.json` (`seat_anchors` and `seat_kind` for the blue-chair bistro variant), visitor seat pass in `src/tower/people_view.gd` |
| B5 | S4 unconfirmed TV on, no viewer | `--evidence-tv --evidence-daynight=21:00`, floors 2 and 3 | `src/tower/room_details.gd` (`tv_state`), caller passing `present` |

## Not verified
Shower cabin and couch use in the home routine; guests in hotel rooms; home-light dusk onset; office lit at night with workers; the remaining PR 166/177 shop and office variants; boutique customers; any run longer than about 90 game minutes per scene.

## Memory candidates for the main session
Clock speed values for the evidence driver (4 = x1, 16 = x4; 2 is rejected). Learned from `src/sim/sim_config.gd` behaviour in this run.
