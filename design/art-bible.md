# OpenTower Art Bible (v1, Glossy 3D-Rendered Cutaway)

Status: chosen by the director (2026-12-17) from five sampled directions; written by the art director agent. Supersedes the style, scale, facility and palette lines of GDD section 12. Samples: branch `codex/art-styletest`, folder `assets/art_styletest/glossy3d/`.

## 1. Pillars
1. **Polished and crisp.** Every sprite looks like a clean 3D render: soft bevels, one specular, no outlines, no blur.
2. **Life in the details.** Each room carries 10-15 props, one of them a story prop.
3. **Never the same twice.** Every room type has variants, so repeats read as different tenants.
4. **Calm walls, rich furniture.** Walls recede. Props and people carry the saturation.
5. **Readable at 25% zoom.** Room family is identified by wall hue plus silhouette, not by detail.

## 2. Scale and geometry
- 64 px/m. Floor module = 4 m = 256 px, made of a 32 px slab at the bottom and a 224 px interior.
- Person about 112 px (1.75 m). Door 140 px high. Window sill at 72 px.
- Width = cells x 64 px (office 576, apartment 896, snack bar 768, lobby 768, empty floor 512, stairs 384).
- Straight-on orthographic, interior only (no facade, awning or outside signs). Windows show a small simple view.
- **Walking band:** the bottom 110 px of the interior above the slab. At least 65% of the room width stays free of floor-standing props taller than 40 px, so people are never hidden. Tall furniture sits against the side walls or in the upper-back area. Wall art, shelves and lamps go above 130 px.

## 3. Palette ramps
Walls are low-saturation (S 18-32%, L 62-74%) with one darker wainscot and a lighter skirting. Saturation lives in props and accents.

| Family | Wall (light / base / wainscot) | Accent range |
|---|---|---|
| Office | #CFD8E0 / #B7C3CE / #8E9DAC (cool grey-blue) | teal #2FA7A0, amber #F2B33D, navy chairs #2F4A7A |
| Apartment | #EBDDC8 / #DCC8AC / #B89B7A (warm cream-sand) | sage #7FA382, coral #E0705C, mustard #E1B04A |
| Snack bar | #E8CDB8 / #D8B39A / #A9745C (soft terracotta) | cream, mint #8FD1B5, red #D9534F |
| Lobby | #EDE6D6 / #DDD2BC / #B8A682 (stone and brass) | brass #C9A24A, burgundy #7A2E3A |
| Stairs, empty floor | #D9D6D0 / #C9C5BD (quiet neutral) | none |

- **Variant wall tints:** each family has 6 wall tints within +-12 degrees of hue and +-6% of S and L, so the family stays recognisable. Office tints: cool grey-blue, sage, mist lilac, warm grey, pale teal, stone.
- **Neutrals:** slab #3B4250, slab cut face #2B303B, floor wood #B88A5A (one shared tone for every room), lobby floor #E6DCC8, skirting #F4EFE6.
- **Floor rule:** one floor-tone family (warm wood #B88A5A, +-5% L). Only the lobby (stone) and the snack bar (tile #CBB9A4) differ, both lower in saturation.
- Reserved: signal amber is for selection only, alert red #D9534F is for problems only. No wall may be crimson or royal blue.

## 4. Lighting and materials
- Key light from the upper left. Soft shadows fall to the lower right and are short.
- Ambient occlusion in corners, under shelves and where furniture meets the floor (about 20% multiply).
- One specular highlight per glossy object (wood, brass, glass, chrome). Matte surfaces (fabric, plaster) get none.
- Ceiling downlights give a soft warm pool on the floor, not a hard cone.
- Materials: polished wood, brushed brass, painted plaster, fabric, glass, ceramic, leaf, stone. No metal-flake or noise textures.
- Floor reflection: 8% maximum, faded within 30 px.

## 5. Detail budget
- 10-15 props per room: 4-5 large, 5-7 medium, 3-4 small.
- One **story prop** per variant that reveals the tenant (an architect's model, a toy rocket, a bread basket).
- Empty floor, stairs and vacant rooms stay at 3-5 props.
- Planters, rugs and pendants add life. No text, letters or readable signs.

## 6. Layers and slot
Each room is exported as separate layers at its full slot width:
1. `back_wall`: opaque full-bleed wall with window and wainscot, no transparency inside the slot.
2. `props_back`: shelves, art, window sill.
3. `props_front`: furniture, a separate sprite so people can be sorted between layers.
4. `floor`: the floor strip, always full width.
5. `slab_cut`: the 32 px slab with a visible cut face at the bottom edge.

- Side edges: left and right edges are cut walls (6 px cut face in slab colour) and align exactly with the neighbouring slot. No transparent side margins and no coloured edge strips.
- Sprites are exactly slot width x 256 px. Transparent pixels exist only above the ceiling slab of a room that is not full height.
- A baked day image is the default. Window glow is a separate layer.

## 7. Variant system
Variant = wall tint x layout x prop set. Every layout changes the silhouette; recolouring alone is not a variant.
- Wall tints: 6 per family. Layouts: 3 per room type with different anchor furniture positions. Prop sets: 2 per layout, with a different story prop.
- **M1 counts:** office 6, apartment 6, snack bar 4. Lobby 1, empty floor 1 (3 floor tints), stairs 1.
- The game picks a variant once at placement (seeded from the placement and cell), never the same variant on adjacent floors, and stores it in the save.
- Codex ships batches per layout (3 layouts x 2 prop sets = 6 for office and apartment).

## 8. Day, night, occupancy
- **Day** is baked. **Night** is done by the engine: one ambient multiply on structure (night #5B6A9A at 55%; eight keyframes from pre-dawn to dusk), a sky backdrop with parallax skyline, stars, sun and moon, and one additive per-variant `_glow` mask per room (windows, downlight pools, lamps, screens; peak 60% opacity). No Light2D. Glow is occupancy-driven with per-placement deterministic switch-on and bedtime, so windows never all match. Full spec: design/quick-specs/day-night-lighting.md. Assets: design/asset-requests/AR-011-day-night-glow.md.
- **Occupied** is the normal render. **Vacant** is the same room with a 35% desaturate, a dust veil, no `props_front` items except one boxed prop, and window glow off. Under construction is the vacant render plus a hazard-striped overlay.
- Status uses icons and overlays, never colour alone.

## 9. Stairs and lift
- **Stairs:** quiet neutral wall (never red), brass handrail, light-wood treads, dog-leg shape, open sides, one wall lamp. Same slab and floor tone as the rooms.
- **Lift shaft:** brushed steel frame, brass door, a dots-only indicator lamp and a visible shaft interior with a cable. Cab is cream and brass. Doors open on a 4-frame cycle.

## 10. Build bar icons
- 64 px square. A glossy 3D-rendered miniature of the room's story prop on a rounded tile in the family hue (S 40%).
- One specular, soft drop shadow to the lower right, 4 px safe margin, clear silhouette at 32 px.
- States: normal, hover (+8% L), selected (signal amber ring), disabled (desaturated).

## 11. Do and don't
| Do | Don't |
|---|---|
| Calm walls and rich props | Saturated crimson or cobalt walls |
| Full-bleed slot widths | Transparent or coloured margins |
| Keep the walking band clear | Stack furniture across the whole room |
| Use one floor-tone family | Mix orange and pale floors |
| Vary layout, not just colour | Recolour one layout as a variant |
| Use blank frames and abstract marks | Include text, brands or people |

## 12. Originality
All art is original. Never name, copy or imitate another game, franchise, tower sim or brand, and keep prompts free of those names. Each batch is reviewed against this rule before it is accepted.

## 13. Codex prompt template
```
Original glossy 3D-rendered 2D game asset for a tower-sim cutaway. Soft bevels, one specular per glossy object, no outlines, key light from upper left, ambient occlusion in corners.
Room: {room}, variant {layout}/{propset}. Output exactly {w}x256 px PNG, straight-on orthographic interior view, 64 px per metre, floor 256 px (32 px slab at bottom).
Wall: {wall_hex} with wainscot {wainscot_hex}, low saturation. Floor: {floor_hex}. Accents: {accents}.
Props: 10-15 including the story prop: {story_prop}. Walking band: bottom 110 px stays mostly clear (65% of width free of props over 40 px).
Layers/edges: opaque full-bleed back wall, floor strip and slab cut, left and right edges are 6 px cut walls, no transparent margins.
HARD RULES: interior view only, no facade, no text or readable signage, no people, no perspective, original design, copy no existing game or franchise.
```

## 14. Open points
1. Baked day plus engine night: night windows are the weakest part; spec'd in design/quick-specs/day-night-lighting.md, still to be validated with the AR-011 office mask mock before the rest is generated.
2. The walking band pushes furniture back, which may feel flatter than the samples.
3. Zoom 2 and 3 upsample 64 px/m art; decide between accepting softness or authoring 128 px/m sources (technical artist's note).
