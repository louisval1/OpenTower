# AR-023: Glossy 3D people sleeping in bed (lying pose)

- **Status**: delivered 2026-12-18
- **Batch 2 delivered 2026-12-18**: 12 variants and both luggage guests complete all 26 sheets. Verified 112 px length, bottom alignment and 2–3 px peak blanket rise. See `production/qa/evidence/sleep_batch2_check.png` at 1x and 3x. Var09 hair inferred from the visible fringe.
- **Pilot approved 2026-12-18**: `char_body1_cw1` unchanged. Both frames checked on the studio bed at 1x and 3x.
- **Batch 1 delivered 2026-12-18**: 11 new sheets complete bodies 1–4 in cw1–3. All 12 checked on grey at 1x and 3x in `production/qa/evidence/sleep_batch1_check.png`. Hair under hats inferred for bodies 2 and 4. Remaining cast pending.
- **Style**: Glossy 3D-Rendered, same characters, lighting and scale as the existing people sheets (64 px/m, a standing person is about 112 px tall).
- **Deliverable**: one sheet per character, `assets/sprites/glossy/people/<name>_sleep_sheet_160x64.png`, 2 cells of 160x64 px laid out left to right, transparent background, same cast as AR-021 (26 tenant and guest characters, naming as in the home sheets).
- **Cells**: 0 = lying on their side or back, eyes closed, body fully horizontal, head on the left, a plain pillow-sized head rest drawn under the head, a thin blanket drawn over the body from the chest down (blanket colour a soft neutral so it works on any bed colour). 1 = same pose, chest slightly risen (breathing), blanket lifted a few px. Feet at the right edge, bottom of the figure on the bottom row of the cell (it lies on the mattress top).
- **No Zzz or text** in the art (the game draws the Zzz bubble). No bag, hat or cane: hats come off, glasses stay.
- **Pilot first**: `char_body1_cw1` only, preview in `production/qa/evidence/sleep_pilot_body1_cw1.png` at 1x and 3x over a bed from `env_apartment_l1p1_896.png`. Wait for approval before the rest.
- Branch `codex/glossy-sleep`; no PR.
