# AR-028: Hotel suite / penthouse window glow reads as sunset

Source: production/qa/playtest4-hotel-guests.md row 5. Crops: production/qa/evidence/playtest4/native/hotel-guest-2130.png, -2330.png, -0200.png.

## Problem
At night a suite window (floor-4 penthouse, and a double suite at 23:30) shows a saturated pink-orange wash over the whole pane. It reads as sunset in deep night. Window glow must read as interior lamp light spilling out.

## Cause (art director findings)
- The h2 tint pick in src/tower/glow_model.gd gives 20% of rooms TINT_DEEP #FFB066 x 0.9, a multiply on the baked mask. Mitigated in data: hotel_double and hotel_penthouse now use a fixed tint #FFE6B8 in assets/data/glow_rules.json.
- A multiply tint cannot remove orange baked into the mask. The hotel_double masks (env_hotel_double_l2p1..3_384_glow.png and _glow_night.png) are baked saturated orange (about #FF9A00) lamp cones plus a floor strip. They contain no window pane fill, so the pane wash comes from the penthouse masks (not found under assets/sprites/glossy/rooms by name; Codex to locate).

## Requested changes (Codex)
1. Penthouse and any suite `_glow.png` / `_glow_night.png` that fills the window pane: remove the orange pane fill. Pane glow should be a low-alpha neutral warm white / pale yellow (about #FFF1D0 at 25-35% alpha), with a soft vertical falloff, not a flat wash.
2. env_hotel_double_l2p1/l2p2/l2p3_384_glow.png and _glow_night.png (and _dirty variants): shift lamp-cone colour from saturated orange to warm lamp white-yellow (core #FFF4D6, halo about #FFD27A). Keep shapes and alpha.
3. Keep file names and sizes. Do not paint any pink or red hue anywhere in the masks.

## Acceptance
In-game at 21:30, 23:30 and 02:00 the pane looks like a lit room seen from outside, never a sunset gradient.
