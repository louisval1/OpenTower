# AR-023: Glossy room variants wave 2 (stairs/escalator, third layouts, vacant twins, glow masks)

- **Status:** in progress (Batch A)
- **Batch A delivery:** Two stair layouts and two escalator variants, each with additive masks. Both escalators include four tread frames with frame 01 matching the base. [Comparison sheet](previews/AR-023-batch-A-preview.png). Wiring and in-engine review pending.
- **Why:** `production/polish/audit-rooms.md` items 1, 2, 6 and 7. Stairs and escalators repeat on many floors with 1 variant; wide rooms have only 2 layouts, so the "never the same variant on adjacent floors" rule has no slack; apartment and condo have no vacant twin; empty floors and escalator treads have no night glow. Art bible section 7 targets 3 layouts per type. Same style rules as AR-005 and AR-013: glossy 3D, straight-on orthographic cutaway, black cut walls and slabs, palette family of the existing room, 6 px cut-wall edges. New layouts must differ in silhouette and furniture placement, not only tint.
- **Wiring is not part of this request.** Data (`assets/data/room_variants.json`: variants, `seat_anchors`, `seat_facing`, `dirty_infix`) and code come after delivery. Every new sprite needs its glow mask or the schema test `tests/unit/tower/room_variants_schema_test.gd` fails. Deliver to `assets/sprites/glossy/rooms/` on branch `codex/glossy-rooms-wave2`.
- **Batches (report after each, wait for go-ahead):** A (stairs and escalator), B (wide-room third layouts, pilot cinema first), C (vacant twins), D (glow masks).

## Batch A: item 1, stairs and escalator variants

| File | Size | Notes |
|---|---|---|
| `env_stairs_alt1_384.png` + `_glow.png` | 384 x 256 per floor, as `env_stairs_main_384.png` | Different layout (straight run or switchback mirrored with a different wall lamp and rail), wall #D9D6D0 (never red), brass rail |
| `env_stairs_alt2_384.png` + `_glow.png` | same | Second tint and layout; landings join exactly when stacked, as `main` |
| `env_escalator_alt1_384x512.png` + `_glow.png` | 384 x 512 | One variant of the main frame (different side panels and handrail colour) |
| `env_escalator_alt1_step_01..04_384x512.png` + `_glow.png` | 384 x 512 each | Same 4-frame tread loop as `main`; frame 04 must loop into 01 |
| `env_escalator_alt2_*` | as alt1 | Optional second variant if the first is quick |

Glow masks: additive on black, lit areas only (lamps, tread edge lights), peak about 75%.

## Batch B: item 2, third layout for wide 2-variant rooms

Priority order, one new file per room plus its glow mask:

| Room | New file (day) | Size |
|---|---|---|
| Cinema | `env_cinema_l3p3_1920x512.png` | 1920 x 512 |
| Transit hub | `env_transithub_l4p3_1920x768.png` | 1920 x 768 |
| Sky garden | `env_skygarden_l5p3_1792x1024.png` | 1792 x 1024 |
| Event hall | `env_eventhall_l?p3_1536x256.png` | check existing p1/p2 names and sizes |
| Clinic | `env_clinic_l?p3_1536x256.png` | same |
| Recycling plant | `env_recycling_l?p3_1536x256.png` | same |

Match the existing names (`l?` takes the layout tier of its siblings). Then, if the director approves, the smaller 2-variant rooms: car park, plant room, cleaning crew, security post, sky-lobby tiles. Each layout must also show real seating props where the room has any, so seat anchors can be added from the sprite (AR-019 style).

## Batch C: item 6, vacant twins

`<basename>_dirty_<widthpx>.png` for every apartment (6) and condo (4) variant, following the hotel convention (`env_hotel_single_l1p1_dirty_256.png`): same room, same camera, left empty: bed unmade or stripped, items out of place, dust sheets or boxes. No people. Glow masks `_dirty_<widthpx>_glow.png` with most lights off. This lets `dirty_infix` list apartment and condo. If the director judges the engine-side desaturate and dust veil good enough, drop this batch.

## Batch D: item 7, glow masks for existing art

- `env_emptyfloor_t1_512_glow.png`, `t2`, `t3`: faint, a few wall sconces or a floor strip light, peak about 40%, so empty floors are not completely dead at night.
- `env_escalator_step_01..04_384x512_glow.png`: tread edge lights and handrail glow matching `env_escalator_main_384x512_glow.png`.

## Common format

- PNG, sRGB, transparent where the existing room art is transparent; glow masks additive on black.
- Tuned to the night tint about 0.40 / 0.44 / 0.60 like AR-015.
- References (original only): hotel lobbies, municipal cinemas, rail concourses, clinic waiting rooms; no other games' assets.
- Generate one of each type first, look, fix, then continue.
