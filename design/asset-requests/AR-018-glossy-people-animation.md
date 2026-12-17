# AR-018: Glossy 3D people animation sheets (smooth walking, idle, working, eating, waiting)

- **Status:** delivered (approved pilot and batch 1 only, later batches pending)
- **Batch 1 2026-12-17:** 11 sheets and `production/qa/evidence/anim_batch1_check.png` delivered. All 176 cells passed offline geometry checks. Fuller typing arms on new sheets only. Generated limbs and torsos have some shading and silhouette differences from the originals. Rig and generation prompts in `tools/art/anim_rig/`.
- **Pilot revision 2026-12-17:** Shared idle and wait artwork, raised typing hands with 3 px alternating movement, and adjusted skin and clothing from the original palette. Walk silhouettes unchanged. Sheet and previews checked offline. Shading varies slightly from the source.
- **Pilot 2026-12-17:** char_body1_cw1 sheet, double walk strip and 3× GIF delivered. Geometry checks passed. Reference head and scarf paired with generated jointed parts. Clothing shading differs slightly from the source.
- **Why:** playtest feedback (Tsuda, 2026-12-17): people must be fully animated. Today a character sheet (AR-006) has 8 frames: stand, sit, walk 1-4, stand-slump, sit-slump. Walking is a 4-frame cycle, and standing, queuing, waiting for a lift, sitting at a desk and eating are all one static frame.
- **Deliverable per character:** one new sheet `assets/sprites/glossy/people/<character>_anim_sheet_96x128.png`, 16 cells of 96 x 128 (1536 x 128), same character, same scale, same 124 px baseline, same lighting and outline as its existing sheet, all facing right, fully transparent background, no cell clipped. The existing sheet stays (used for the slump poses).
- **Cells:**
  - 0-7: **walk cycle, 8 frames**, a smooth natural loop (contact, down, passing, up, contact other side, ...), arms swinging, loop point seamless (frame 7 flows into frame 0). Relaxed commuter pace, not a march. The figure's body drifts no more than a pixel or two from the baseline in x so it does not slide.
  - 8-9: **idle**, 2 frames (weight shift and a slow breath), standing, hands at sides or holding a bag; flows A-B-A-B.
  - 10-11: **wait**, 2 frames (glances at a wristwatch, then looks up), standing, for lift and stairs queues.
  - 12-13: **work**, 2 frames, SEATED at a desk viewed from the side, typing (hands move); a chair is NOT drawn (the room has desks and chairs), the figure sits at the same height as the existing sit frame (cell 1 of the old sheet), so it lines up with the room art.
  - 14-15: **eat**, 2 frames, seated, raising a fork or cup to the mouth and lowering it; same seat height.
- **Palette rule:** a character's colourway and clothes must match its existing sheet exactly. The 4 bodies x 3 colourways may be recoloured from the body's cw1 animation if that is faithful; the 12 `char_var01..12`, 2 cleaners, 2 guest sheets and 10 visitors are separate characters.
- **Pilot first:** do `char_body1_cw1` only (`char_body1_cw1_anim_sheet_96x128.png`), plus a looping GIF-style strip preview `production/qa/evidence/anim_pilot_body1_cw1.png` showing the 8 walk frames in a row twice. Report and wait for my go-ahead on the rest. Then deliver all other sheets in batches: bodies 2-4 (cw1, and cw2/3 recolours), char_var01..12, role sheets, visitors; push per batch.
- **Deliver to:** `assets/sprites/glossy/people/` on branch `codex/glossy-people-anim`.
