# AR-026: More office, apartment/condo and shop variants

- **Status:** requested (nothing delivered). Pilot `env_office_l4p1_576` was reviewed as too plain, with a pure black bottom strip, and is being redone to the l1p2/l3p2 richness (10-15 props, dark navy slab). The rest of Batch A waits for the redone pilot.
- **Priority:** takes priority over the batches of AR-023.
- **Why:** Tsuda's playtest (2026-12-18): offices, apartments (bedrooms) and shops "all look the same". `production/polish/audit-rooms.md` finding 4 (office bays repeat the same desk, chair and monitors). Current counts in `assets/data/room_variants.json`: office 8, apartment 6, condo 4, snack_bar 4, boutique 3, bistro 3. New layouts must differ in **silhouette and furniture placement**, not tint (art bible section 7). Same style as AR-005 and AR-013: glossy 3D, straight-on orthographic cutaway, black cut walls and slabs, 6 px cut-wall edges, palette family of the room type (art bible section 3), floor tone #B88A5A (snack bar tile #CBB9A4), no text or readable signs, one story prop per variant, 10-15 props, walking band rule (art bible section 2: bottom 110 px, at least 65% of width free of floor props taller than 40 px).
- **Wiring is not part of this request.** Data and code come after delivery, from the anchors reported below. Every sprite needs its glow mask or `tests/unit/tower/room_variants_schema_test.gd` fails. Deliver to `assets/sprites/glossy/rooms/` on branch `codex/glossy-rooms-wave3`.
- **Batches (report after each, wait for go-ahead):** A (offices), C (shops), E (clerk sheets, may run alongside C), then B (apartments and condos, gated, see below). A and C may run in parallel; B must not start before its gate.
- **Pilot rule:** generate one sprite per batch first, look, fix, then continue.

## Common rules

- **Sizes:** match existing siblings exactly: office 576 x 256, apartment 896 x 256, condo 512 x 256, snack bar 768 x 256, boutique 768 x 256, bistro 1280 x 256 (confirm each against its sibling file before generating). PNG, sRGB, full-bleed back wall, transparent only where sibling art is transparent.
- **Glow mask for every sprite:** `<same name>_glow.png`, same size, additive on black, lit areas only (windows, ceiling downlights, lamps, screens, signage-free shop lights), peak about 60%, tuned to night tint 0.40 / 0.44 / 0.60 like AR-015. Variants of the same room must not share an identical glow pattern.
- **Anchors reported per sprite** (in the delivery report, one line per file, px from the room left edge, sorted left to right, as the `seat_anchors` in the JSON):
  - `seat_anchors`: chair / stool / couch-seat centre x for every seat.
  - `seat_facing`: 1 faces right, -1 faces left, per seat, same order.
  - Offices additionally: `work_spots` (the 2 or more chair anchors a worker uses).
  - Shops additionally: `staff_anchors` (px from room left edge, behind the counter or till, same format as `seat_anchors`), optional `staff_facing` (1 right, -1 left), and `browse_spots` (x positions where a customer can stand to browse or queue). Stored in `assets/data/room_variants.json` per variant.
  - Apartments and condos additionally: `bed_x`, `shower_x`, `kitchen_x`, `couch_x` (centre of each required item).
  - Every anchor must sit on a visible prop (no seat spot without a chair or couch under it).
- **Naming:** `env_<type>_l<layout>p<propset>_<widthpx>.png`; new layouts continue the numbering, never overwrite an existing file.
- **References (original only):** real corporate offices, studio flats, small-city cafes and boutiques; no other games' assets.
- Each new layout shows a clearly different anchor furniture position and ceiling/wall treatment from every existing sibling and from the other new layouts in its batch.

## Batch A: offices (576 x 256), at least 6 new

All corporate, palette family cool grey-blue (accents teal, amber, navy). Each has **at least 2 visible worker seats** (chair at a desk or workstation), more where the layout allows. Existing offices use 1 to 6 seats (anchors in the JSON); a spread of 2 to 5 is wanted.

| File (+ `_glow`) | Layout | Silhouette / furniture | Min seats | Story prop |
|---|---|---|---|---|
| `env_office_l4p1_576.png` | Open-plan, low shared bench | One long shared bench desk with 2 facing rows, no cubicle dividers, pendant lights | 4 | Whiteboard of sticky notes (no text) |
| `env_office_l4p2_576.png` | Open-plan, hot desks | Two island pods set at different depths, lockers on back wall | 3 | Trophy cabinet |
| `env_office_l5p1_576.png` | Glass meeting room | Glass-walled meeting room on one side with a table and chairs, 2 desks on the other | 2 desks + table seats | Wall screen with a chart (no text) |
| `env_office_l5p2_576.png` | Executive suite | Large corner desk, tall bookcase, sofa nook, big window | 2 (desk + visitor) | Desk model sailing ship |
| `env_office_l6p1_576.png` | Call centre | Row of headset booths at one low height, tall acoustic panels | 4 | Bell on a pole |
| `env_office_l6p2_576.png` | Creative studio / server corner | Drawing table and pin-up wall on the left, a glass-front server rack and cable tray on the right, 2 workstations | 2 | Rack with blinking lights (glow) |

Optional if quick: `env_office_l7p1_576.png` (reception and waiting nook with a desk for each of 2 staff), `l7p2` (library / archive room). Every glow mask lights screens, task lamps and ceiling downlights differently.

## Batch B: apartments (896 x 256) and condos (512 x 256), at least 6 + 4 new

**Gate: do not start until the other thread's rework of the existing apartment and condo layouts has landed.** Then read the reworked sprites and match their prop vocabulary (bed, shower/bathroom unit, kitchen run, couch and so on), prop scale and the item sizes, so new rooms read as the same family. If the rework changes any size above, the reworked size wins.

**Required in EVERY apartment and condo sprite:** a bed, a shower/bathroom (screened or walled corner, no door that hides the interior), a kitchen (counter, hob or sink, fridge) and a living area with a couch. A variant missing any of the four is rejected. All four must be readable at game scale and sit outside the 65% free walking band. Palette: warm cream-sand, accents sage, coral, mustard.

Apartments (6 new, three layouts x two prop sets):

| File (+ `_glow`) | Layout idea (order of items left to right) |
|---|---|
| `env_apartment_l4p1_896.png`, `l4p2` | bed alcove, living room with couch and TV wall, open kitchen, shower at the right end |
| `env_apartment_l5p1_896.png`, `l5p2` | shower and kitchen on the left, couch and low table centre, bed on a raised platform right |
| `env_apartment_l6p1_896.png`, `l6p2` | kitchen island centre, bed and shower cluster on one side, couch under the window on the other |

Condos (4 new, differing in silhouette in 512 px):

| File (+ `_glow`) | Layout idea |
|---|---|
| `env_condo_l3p5_512.png` | bed and shower left, couch and kitchenette right |
| `env_condo_l3p6_512.png` | loft bed above, kitchen under it, shower corner, couch right |
| `env_condo_l3p7_512.png` | couch centre with room divider, bed behind it, kitchen and shower on the ends |
| `env_condo_l3p8_512.png` | corner kitchen, couch facing the window, bed and shower stacked on the right wall |

Condos read a little more upscale than apartments (feature wall, better lamps, statement chair), but still keep the four required items. Report anchors (`bed_x`, `shower_x`, `kitchen_x`, `couch_x`) for every sprite so seating can be wired.

## Batch C: shops, at least 4 new each

Every shop variant has (1) a **clear counter or till with free floor behind it** for staff, and (2) **customer seating or browsing spots** (stools, tables, display tables, mirrored try-on area). Report per sprite: `staff_anchors` (px from room left edge, behind the counter, same format as `seat_anchors`), optional `staff_facing` (1 right, -1 left), `browse_spots` and `seat_anchors`/`seat_facing`. These are stored in `assets/data/room_variants.json` per variant. Customers use `seat_anchors` or browse spots; staff use `staff_anchors`.

| Type | Files (+ `_glow`) | Size | Layout ideas, one per file |
|---|---|---|---|
| Boutique | `env_boutique_l3p4_768.png` to `l3p7` | 768 x 256 | Till desk by the door with rail racks; centre display table with shoe wall; fitting-room curtain and mirror with side till; accessories jewellery cabinet counter with a sofa |
| Snack bar | `env_snackbar_l3p1_768.png` to `l3p4` | 768 x 256 | Long counter with stools; pass-through kiosk hatch with high tables; corner counter with a booth; counter in the centre with stools on both sides |
| Bistro | `env_bistro_l3p4_1280.png` to `l3p7` | 1280 x 256 | Bar at the left with tables; central open kitchen pass with banquette; bar in the middle with two table groups; window counter, a wine rack and an upright piano nook |

Palette: boutique per `env_boutique_*` siblings, snack bar terracotta and cream with tile floor #CBB9A4, bistro per `env_bistro_*` siblings. Each shop shows different counter shape, shelving, lighting fixture and story prop. Glow masks light shop lamps, pendants and display cases (no signage letters).

## Batch E: shop clerk character sheets

Replaces reuse of the cleaner sprites for shop staff. Two or three distinct clerk characters (apron or uniform, different body, hair and colourway; no text or logos). Same sheet convention as the existing people sheets (AR-018): `assets/sprites/glossy/people/<character>_anim_sheet_96x128.png`, cells of 96 x 128, same scale, 124 px baseline, lighting and outline as the existing people, facing right, transparent background, no cell clipped. Required poses per character: **idle behind the counter** (2 frames, standing, slow breath, hands resting or tidying) and **serve** (2 to 4 frames, handing over goods or ringing up the till). The sheet may also include a short walk cycle (AR-018 frames 0-7 layout) so clerks can enter and leave. The figure stands at counter height, with no counter drawn. Report the cell index of each pose in the delivery note. Pilot one character first, then wait for go-ahead.

## Acceptance (art direction)

- Side-by-side contact sheet per type (existing + new): each pair must be distinguishable by silhouette alone at 25% scale.
- No new variant reuses another's counter / bed / desk position.
- Anchors listed and consistent with visible props; required-item rule met for every Batch B sprite.
