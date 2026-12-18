# AR-023: Glossy 3D people sleeping in bed (lying pose)

- **Status**: in progress 2026-12-18 (playtest: residents must sleep at night, not do chores)
- **Pilot delivered 2026-12-18**: `char_body1_cw1` only. Both frames checked on the studio bed at 1x and 3x. Remaining cast awaits director approval.
- **Style**: Glossy 3D-Rendered, same characters, lighting and scale as the existing people sheets (64 px/m, a standing person is about 112 px tall).
- **Deliverable**: one sheet per character, `assets/sprites/glossy/people/<name>_sleep_sheet_160x64.png`, 2 cells of 160x64 px laid out left to right, transparent background, same cast as AR-021 (26 tenant and guest characters, naming as in the home sheets).
- **Cells**: 0 = lying on their side or back, eyes closed, body fully horizontal, head on the left, a plain pillow-sized head rest drawn under the head, a thin blanket drawn over the body from the chest down (blanket colour a soft neutral so it works on any bed colour). 1 = same pose, chest slightly risen (breathing), blanket lifted a few px. Feet at the right edge, bottom of the figure on the bottom row of the cell (it lies on the mattress top).
- **No Zzz or text** in the art (the game draws the Zzz bubble). No bag, hat or cane: hats come off, glasses stay.
- **Pilot first**: `char_body1_cw1` only, preview in `production/qa/evidence/sleep_pilot_body1_cw1.png` at 1x and 3x over a bed from `env_apartment_l1p1_896.png`. Wait for approval before the rest.
- Branch `codex/glossy-sleep`; no PR.
