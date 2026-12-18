# AR-022: Glossy 3D people, home activities wave 2 (10 more chores and pastimes)

- **Status:** delivered
- **Batch 3:** char_guest_luggage1 and char_guest_luggage2 without luggage. See `production/qa/evidence/home2_batch3_check.png`. Verified all 40 cells for margins, height and baseline. TV light is faint and guest 1 has small remote marks in cell 19. AR-021 still absent, earlier order confirmed in people_view.gd.
- **Batch 2:** char_var01 through char_var12. See `production/qa/evidence/home2_batch2_check.png`. All 240 cells checked for margins, height and baseline. Minor pose and shading differences, especially the separately generated TV pair for char_var01. AR-021 absent, earlier cell order confirmed in people_view.gd.
- **Batch 1:** Bodies 1-4, cw1-3. Approved pilot unchanged. See `production/qa/evidence/home2_batch1_check.png`. Generated colour variants have minor shading and pose differences. All 240 cells verified for margins, height and baseline.
- **Why:** AR-021 gave residents five activities (tea, reading, sweeping, watering plants, stretching) plus rest-sit, idle and wander. Tsuda: those were examples, so add more variety, so neighbours at home look busy in different ways. Code hook is `home_life` in `src/tower/people_view.gd` (not touched by this request; wiring comes after the art lands, as AR-021 did).
- **Note on AR-021:** `design/asset-requests/AR-021-glossy-people-home-activities.md` was not on disk when this was written. The AR-021 cell layout below is taken from the constants in `people_view.gd` and the devlog post `2026-12-18-home-life.md`: cells 0-1 tea, 2-3 read, 4-7 sweep, 8-9 water plants, 10-11 stretch. Re-check against the real AR-021 file before delivery.
- **Deliverable per character:** `assets/sprites/glossy/people/<name>_home2_sheet_96x128.png`, **20 cells** of 96 x 128 (1920 x 128), same character as its `<name>_sheet_96x128.png` (hair, clothes, colours, proportions, scale, lighting), fully transparent background, feet or seat base on y = 124 like every other sheet.
  - Cell numbers continue after AR-021's cell 11, so this sheet holds cells **12-31**. The file column is `cell - 12` (cell 12 is the first column, cell 31 the last).
  - 2 cells per activity, flows A-B-A-B. Every frame is self-contained: figure plus any small prop in or near the hands, or its own seat. **No counter, sink, sofa, TV, window or desk is drawn.** The room art supplies the setting; the figure mimes against empty space, so nothing must align with room props.
  - All figures face right in the file (the game flips for left), as in AR-021.
- **Pilot first:** `char_body1_cw1` only (`char_body1_cw1_home2_sheet_96x128.png`) plus a preview `production/qa/evidence/home2_pilot_body1_cw1.png` showing all 10 activities in a row at 1x and 3x on the apartment room art. Report and wait for go-ahead before the rest.
- **Then** the same 24-character pool as AR-021, in batches. Visitors may be skipped.
- **Deliver to:** `assets/sprites/glossy/people/` on branch `codex/glossy-home2`.

## Cell list

| Cells | Activity | Reads from the side because | Frames (A / B) | Rooms | Prop drawn in frame |
|---|---|---|---|---|---|
| 12-13 | Cooking | Arm stirring at waist height, steam wisp above a held pot | A: ladle arm back; B: ladle arm forward, steam puff shifts | apartment, condo | Yes: small pot or pan held at waist level in one hand, ladle in the other; steam is part of the sprite |
| 14-15 | Washing dishes | Two hands together at waist, head bowed, soap bubbles | A: hands low, bubble cluster; B: hands up, plate lifted, bubbles shifted | apartment, condo | Yes: a plate and a few bubbles at the hands; no sink |
| 16-17 | Phone call | Silhouette with elbow bent and hand at the ear is a strong, universal shape | A: free hand gestures out, head tilted; B: free hand drops to hip, weight shifts | apartment, condo, hotel | Yes: smartphone at the ear |
| 18-19 | Watching TV | Seated, leaning back, head turned toward the screen; blue light flicker on the face and front | A: remote hand resting; B: head tilts slightly, cool light shifts brighter | apartment, condo, hotel | Yes: a low floor cushion or pouf drawn under the figure (own seat, base at y = 124) and a small remote; screen not drawn |
| 20-21 | Yoga | Tall, wide balanced pose: arms overhead, one leg bent (tree pose) then a wide lunge. Distinct from the AR-021 stretch | A: tree pose, palms together overhead; B: warrior pose, arms out | apartment, condo, hotel | Optional: thin yoga mat strip under the feet (drawn in the frame, flat, 1-2 px thick) |
| 22-23 | Folding laundry | Arms held out in front, a cloth rectangle opens and closes: a strong two-state shape | A: towel held open at chest height; B: towel folded in half against the chest | apartment, condo | Yes: towel or shirt in the hands |
| 24-25 | Dusting | Long diagonal arm sweep with a feather duster tip, clearly different from the broom (AR-021 sweep) | A: arm up and back, duster high; B: arm forward, duster tip level with the head | apartment, condo | Yes: feather duster in the raised hand |
| 26-27 | Looking out the window | Standing still in profile, one forearm raised to rest on an invisible sill, head turned and slightly up | A: chin on hand, gaze out; B: weight shift, a small breath rise, head tilts | apartment, condo, hotel | No prop; the window comes from the room art |
| 28-29 | Playing guitar | Instrument gives an unmistakable diagonal across the torso; strumming arm moves | A: strumming hand up; B: strumming hand down, head nods | apartment, condo | Yes: acoustic guitar on a strap while standing (no stool, no chair) |
| 30-31 | Laptop on lap | Seated cross-legged on the floor with a small hinged shape on the knees; hunched posture with head dipped | A: hands on keys, head down; B: one hand to chin, head tilted | apartment, condo, hotel | Yes: laptop (small open wedge, screen toward the figure) and a floor cushion under the seat (own seat, base at y = 124); no desk |

## Design notes for the director

- **Variety across room types:** hotel rooms get phone, TV, yoga, window and laptop (5 of 10), the activities a guest plausibly does. Household work (cooking, dishes, laundry, dusting) and guitar are limited to apartment and condo; the code can read a per-activity room mask when it is wired, as it does for AR-021.
- **Silhouette check at 96 x 128 (about 40% scale on screen):** every pair is distinguishable by overall shape alone, with no reliance on face detail. Closest pairs to compare in the pilot preview: cooking vs dishes (pot and ladle vs plate and bubbles) and yoga vs AR-021 stretch.
- **Held-prop scale:** props stay below 30 x 30 px, except the guitar (about 50 px long), so they do not clip a neighbour at the room's edge margin (the code keeps spots at least 40 px inside the room).
- **Not chosen (kept as candidates for wave 3):** making the bed (needs a drawn bed to read, which breaks the self-contained rule), sofa TV (replaced by the cushion version), desk laptop (needs a desk; replaced by the lap version).
- **Wiring is out of scope.** The existing code uses a 12-cell AR-021 sheet and a `HomeAct` enum of 8. Adding 10 activities would need a second sheet kind and a new activity table. That is a separate story for the gameplay programmer.
