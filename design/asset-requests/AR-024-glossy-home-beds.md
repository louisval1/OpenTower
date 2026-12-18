# AR-024: Beds for apartment and condo variants that have none

- **Status**: requested 2026-12-18 (residents sleep at night; these variants have nothing to lie on)
- **Style**: Glossy 3D-Rendered, same as the existing room art. Edit the existing images; keep everything else (walls, window, props, palette, lighting, size) as it is. Only add a floor-standing bed (not a loft or bunk): mattress top about 56 px above the floor line, headboard against the back wall, a 128-160 px wide bed, a pillow and a duvet in a colour that fits the room. Remove or shift a prop only if the bed would cover it. A bedside lamp or table is welcome.
- **Rooms** (files in `assets/sprites/glossy/rooms/`, same names and sizes, overwrite in place):
  - `env_apartment_l2p1_896.png`, `env_apartment_l2p2_896.png`, `env_apartment_l3p1_896.png`, `env_apartment_l3p2_896.png` (the l3 pair currently have loft beds high on the wall: replace those with a floor bed)
  - `env_condo_l3p1_512.png`, `env_condo_l3p2_512.png`, `env_condo_l3p3_512.png`, `env_condo_l3p4_512.png`
- **Night masks**: update the matching `_glow.png` beside each (lamps and any new light source).
- **Report** for each room the bed's centre x (px from the left edge of the image) and which way the head points (1 = head on the right, -1 = left) in the commit message or a note, so the game can place sleepers.
- Branch `codex/glossy-beds`; no PR. Pilot with `env_apartment_l2p1_896.png` first, preview at 1x, then the rest after approval.
