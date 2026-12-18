# AR-029: Glossy 3D people, seated-on-couch poses (4 activities)

- **Status:** proposed (pilot first; nothing delivered). AR-028 was taken (`AR-028-hotel-suite-window-glow.md`), so this is the next free number.
- **Why:** Residents in apartments and condos sit on a round pouf in front of the couch instead of on it. The pouf is drawn into the sprite in the TV pose (AR-022 cells 18-19) and the REST_SIT pose (old sheet `F_SIT`), so the figure ends up on the floor side of the couch. Tsuda wants tenants to use every zone, the couch included. Code hooks: `HomeAct` and `home_life` in `src/tower/people_view.gd`; `seat_kind` and `seat_lift_px` in `assets/data/room_variants.json`.
- **Related:** AR-019 (seat positions), AR-021 (`_home_sheet`, 12 cells), AR-022 (`_home2_sheet`, 20 cells), AR-024 (zones).
- **Deliverable per character:** `assets/sprites/glossy/people/<name>_couch_sheet_96x128.png`, **12 cells** of 96 x 128 (1152 x 128), same character as its `<name>_sheet_96x128.png` (hair, clothes, colours, proportions, scale, lighting), fully transparent background.
- **Cast:** the 26 tenant + guest characters (the AR-022 pool of 24 plus the 2 guests), in batches after the pilot.
- **Deliver to:** `assets/sprites/glossy/people/` on branch `codex/glossy-couch`.

## Art rules (all cells)

- **Draw NO pouf, cushion, couch, TV, table or other furniture.** The couch comes from the room art. The figure sits on empty space: this is the whole point of the request. Small hand props only (drink, book, phone), under 30 x 30 px.
- **Seat height is baked into the sprite.** Hips rest where the couch cushion is: about **40 px above the floor**. Feet are on the floor, so **feet bottom on y = 124** (the same ground line as every other sheet) and hip/seat base at about **y = 84**. Knees bent about 90 degrees, shins roughly vertical. Because the pose already carries the 40 px, the code lift for a couch is **0** (see code list). This differs from the stool, whose figure is drawn then lifted by 40 px.
- **Back and arms:** the figure may lean into an invisible backrest (the room's couch back sits behind), but must not need an armrest: the upper arm hangs free or the hand rests on the figure's own thigh.
- **Facing:** every frame faces **right**; code mirrors for left (`couch_facing` -1).
- **Depth:** the room art draws the couch seat and front edge over or under the figure's thighs per the home zone rules. Keep the thigh and hip silhouette clean (no baked shadow below the seat) so the cushion composites without a seam. A soft contact shadow under the feet on the floor is fine.
- **Loop:** 2 to 4 frames per activity, ping-pong or cycle as stated. Frame-to-frame motion is small (breath, head, hand). Keep hips and feet pixel-locked between frames so the figure does not slide on the cushion.

## Cell index table

| Cells | Activity | Pose | Frames | Playback |
|---|---|---|---|---|
| 0-2 | COUCH_TV | Sitting upright, back straight, hands on knees or one on the thigh, head turned slightly up toward the screen; cool light flicker on face and front | 0 rest, 1 head tilt, 2 light shift brighter | A-B-A-C, 1 frame per 0.5 game-hour-scaled step, same cadence as `anim_flip_minutes` |
| 3-5 | COUCH_LEAN_DRINK | Leaning back relaxed into the backrest, one leg crossed over the other, a glass or mug in the near hand, other arm along the back | 3 a sip held low, 4 mug lifted, 5 mug at lips | 3-4-5-4 ping-pong |
| 6-8 | COUCH_READ | Sitting slightly forward, book held open in both hands at chest height, head bowed; one page-turn hand move | 6 hands steady, 7 page lifted, 8 page flipped, head tilts | 6-7-8-6 cycle, slower than TV |
| 9-11 | COUCH_PHONE | Sitting hunched, phone held in both hands below the chin, thumb scrolling; head down, shoulders in | 9 thumb low, 10 thumb mid, 11 thumb high with slight head nod | 9-10-11-10 ping-pong |

Hotel guests may use COUCH_TV and COUCH_READ and COUCH_PHONE too, wherever a room has a couch anchor; the same sheet serves them.

## Pilot first

1. Pilot character: `char_body1_cw1` only, giving `char_body1_cw1_couch_sheet_96x128.png`.
2. Preview `production/qa/evidence/couch_pilot_body1_cw1.png`: all four activities in a row at 1x and 3x, placed on the apartment and the condo room art over the real couch, both facings (right as drawn, left mirrored). It must show feet on the floor, hips on the cushion, and no visible pouf or seam.
3. Codex reports and **waits for go-ahead** (Tsuda and art-director check: silhouette read at about 40% screen scale, hip height of 40 px on both couch variants, no sliding between frames). Only then the other 25 characters, in batches.

## Code changes (for the gameplay programmer; a separate story, not part of this art request)

1. **New activities** in `HomeAct` (`src/tower/people_view.gd`): `COUCH_TV`, `COUCH_LEAN_DRINK`, `COUCH_READ`, `COUCH_PHONE`, appended after the existing entries so saved or tabled indices do not shift.
2. **New sheet kind**: `COUCH_SUFFIX := "_couch_sheet_96x128.png"`, a `HomeKind.COUCH_SHEET`, a `_couch_sheets` cache and `_couch_sheet(index)` loader (mirroring `_home2_sheet`), and the cell constants from the table above (`COUCH_CELL_STEP`-style, 3 frames each).
3. **`home_life` mapping**: the new activities output `HomeKind.COUCH_SHEET`, the frame from the playback column, and a seat anchor index (`out[4]`) taken with `home_seat_index`, with flip from `couch_facing` exactly as REST_SIT does today.
4. **`seat_kind` meaning**: add `"couch"` as a seat kind for couch anchors in apartment and condo rows (and hotel rows where a couch anchor exists). `"couch"` means the anchor is a couch slot and its figure is drawn from the couch sheet, not a pouf or chair pose. The existing `couch` x list and `couch_facing` list keep their meaning: x of each slot, facing per slot.
5. **Lift table**: add `"couch": 0` to `seat_lift_px` next to `"chair": 0, "stool": 40, "bench": 25`. Zero, because the 40 px seat height is drawn into the couch sheet; a lift of 40 on top would float the figure 40 px above the cushion. (If art is later delivered standing-floor-based instead, set the value to 40 and redraw the pilot.)
6. **Route home sitting to the couch**: when a room has a couch anchor, REST_SIT, TV, READ and PHONE segments choose among the COUCH_* activities, not the pouf pose. Keep the pouf pose only as the fallback for rooms with no couch anchor, or when the character has no couch sheet yet (graceful per-character fallback, as `has_home_sheet` does now). Multi-seat condos (several `couch` x values) should spread residents across slots.
7. **Tests and evidence**: unit test the activity-to-cell mapping and fallback, and a retained run screenshot per `production/qa/evidence/` once the pilot sheet is wired.

## Open points for Tsuda

- Is the 4-activity set right (TV, drink, read, phone), or swap one (for example laptop-on-lap on the couch)?
- Should hotel suites with couches use the same sheet? Assumed yes.
- Pilot character `char_body1_cw1` assumed, matching AR-022.
