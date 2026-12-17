# AR-006: Glossy 3D people sprite sheets (milestone 2)

- **Status:** delivered
- **Delivery note:** 20 sRGB PNGs in `assets/sprites/glossy/people/`. Checked dimensions, 112 px standing height, y=124 baseline, clothing masks, 24 px silhouettes and 32 px marks. Eye sizes vary slightly with angle. Walk timing and overlay placement still need an engine check.
- **Intended use:** Tenants, workers and visitors walking, standing and sitting in rooms. They must read in the walking band at 25% zoom. Stress must be readable without colour (never colour alone).
- **Dimensions:** person 112 px tall (1.75 m). Cell 96x128. Sheet 768x128 (8 cells in a row).
- **Perspective:** straight-on orthographic, all frames face right (engine flips); slight three-quarter turn so both eye dots show.
- **Color palette:** skin per template: #F1C9A5, #D9A06F, #A9714B, #6E4630. Colourways (clothes only): cw1 navy #2F4A7A with teal #2FA7A0, cw2 sage #7FA382 with mustard #E1B04A, cw3 plum #6E4A78 with mint #8FD1B5. No red or amber clothing. Alert red #D9534F only in the stress overlays.
- **Transparency:** alpha cutout, transparent background. PNG sRGB.
- **Deliver to:** `assets/sprites/glossy/people/`
- **Naming:** sheets `char_body<1-4>_cw<1-3>_sheet_96x128.png` (12). Overlays `char_overlay_stress3_64x48.png` and `char_overlay_stress4_64x48.png`. Crowd `char_crowd_body<1-4>_80x96.png` (4) and `char_crowd_cluster<1-2>_192x96.png` (2). Total 20 files.
- **Cells, left to right:** stand, sit, walk_1, walk_2, walk_3, walk_4, stand_slump, sit_slump. Feet baseline y 124, centred x 48; head top y 12 standing. Sit pose has no chair (torso and head, legs bent). Walk cycle 4 frames (contact, down, passing, up), loops seamlessly at 8 fps. Slump: torso tilt 8 degrees, head 6 px lower (stress 3 and 4).
- **Templates (distinct silhouettes, head = 1/4 of body height):** body1 slim, short hair; body2 stocky, cap; body3 pear-shaped, hair bun; body4 tall, wide-brim hat.
- **Look:** toy-like glossy 3D: soft bevels, one specular on hair and shoes, matte fabric, no outlines, soft AO. Face is two 4 px dots only. No baked contact shadow.
- **Stress overlays (separate sprites, 8 px above the head, centred):** stress3 zigzag mark in #D9534F on a #F4EFE6 backing disc; stress4 the same mark plus a double ring. Shapes differ by silhouette so they work without colour.
- **Crowd LOD:** four flat silhouettes (one per template) at 0.8 scale (90 px tall), fill #4A5163 with a soft top highlight, no dots; two clusters of 5 overlapping figures.
- **References (original only):** wooden toy figures, vinyl collectibles. No other game's characters.
- **Notes:** Acceptance: sizes exact; standing height 112 +-2 px; the four silhouettes tell apart as black fills at 24 px; overlay marks read at 32 px; walk frames keep the foot baseline within 2 px; colourways change clothes only. Keep a light rim so figures read against dark walls. No text.
