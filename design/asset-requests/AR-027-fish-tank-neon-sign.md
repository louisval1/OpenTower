# AR-027: Fish tank and neon sign room variants (batch of 4)

- **Status:** in progress (office pilot delivered for review, other three variants pending).
- `env_office_l7p1_576.png` + `_glow.png` — water (99, 29, 160, 70) in #08546A, no baked fish. seat_anchors [80, 278, 397, 452], seat_facing [-1, 1, -1, -1], work_spots [80, 278]. Peak glow 153/255.
- **Priority:** after AR-026 batches; independent of AR-023 Batch B.
- **Why:** the details thread built fish tank and neon sign flicker animations (`design/quick-specs/room-detail-animation.md` section 2, rows 6 and 7; kind `neon` in `assets/data/room_details.json`, `"kinds"`), but no room art carries a tank or a sign, so nothing can hook up. This batch adds four new variants, each with one baked, clearly bounded tank or sign.
- **Style and conventions:** identical to AR-026 "Common rules" (glossy 3D, straight-on orthographic cutaway, 6 px cut-wall edges, navy slab, palette family of the room type, floor tone #B88A5A or #CBB9A4 for snack bar tile, 10-15 props, walking band rule, one story prop, no readable text). Every sprite has `<same name>_glow.png` (same size, additive on black, peak about 60%, tuned like AR-015; apartments also `_glow_night.png` like the AR-026 homes). Deliver to `assets/sprites/glossy/rooms/` on branch `codex/glossy-rooms-wave3`; new layouts differ in silhouette and furniture placement from every sibling (art bible section 7). Append-at-end in `room_variants.json` is done at wiring time, not by Codex. Wiring is not part of this request.
- **Pilot rule:** deliver the bistro sprite first (largest, most complex), wait for review, then the other three.

## What the animations need (from the room-detail spec and `kinds`)

- **Neon sign:** a flat, clearly bounded sign rectangle on the wall. The details layer patches the rectangle and redraws the tube glow in `#ff4f8b` (pink) at night only (`on_darkness` 0.35, irregular 1-3 s flicker). So the baked sign must be an UNLIT, dark-tube version in day art (tubes visible as a dim muted rose, dark backing board), shaped as a symbol or abstract motif (cup, fish, wine glass, arrow, swirl), never letters, so the animation has no text to conflict with. The sign sits on an opaque dark backing panel so the overlay can cover it. Glow mask: a soft pink-tinted halo only around the sign rectangle, kept separate from lamp glow.
- **Fish tank:** a rectangular glass tank with a visible water volume, dark interior, a plain gravel strip, and 1 to 3 simple baked fish silhouettes or none (animation draws fish drift and bubbles over 3 frames, 2/s). Keep the water interior a flat deep teal-blue so an opaque patch can cover it without seams; the frame, stand and lid stay baked. Tank must sit outside the bottom walking band rule items (tank may stand on a cabinet; stand lower than 40 px of floor obstruction or be wall-mounted). Glow mask: soft aqua light inside the tank rectangle plus faint spill on the surrounding wall.
- Details are drawn at 256 px room height in px from the room top-left, so the reported rectangle must be exact in the final delivered PNG.

## Per-sprite reporting (mandatory)

For each sprite Codex reports, in the delivery note, one line per file:

1. **Exact pixel rectangle** of the tank water interior, or of the neon sign backing panel, as `x, y, w, h` (px from the room top-left, integers, measured on the delivered PNG; the rectangle must lie fully inside the sprite and contain only the patchable interior).
2. The usual AR-026 anchors for the room type: `seat_anchors`, `seat_facing` (1 right, -1 left); offices `work_spots`; shops `staff_anchors`, `staff_facing`, `browse_spots`; apartments and condos `bed_x`, `shower_x`, `kitchen_x`, `couch_x`.
3. Day palette of the tank water or sign tubes (hex), so the details thread can match the overlay colour.

## Batch

| File (+ `_glow`) | Type, size | Layout | Detail | Story prop |
|---|---|---|---|---|
| `env_bistro_l3p8_1280.png` | Bistro, 1280 x 256 | Seafood-themed bistro: bar at the right end, two table groups left, one tall banquette | Neon sign above the bar on a dark backing panel, motif a wine glass or fish, tubes dark by day, about 120 x 56 px | A ship in a bottle on a shelf |
| `env_snackbar_l3p5_768.png` | Snack bar, 768 x 256 | Counter set against the back wall with a hatch, stools in front, a small side table | Neon sign on the wall beside the hatch, motif a cup or arrow, about 80 x 44 px; terracotta and cream, tile floor #CBB9A4 | A jar of sweets |
| `env_office_l7p1_576.png` | Office, 576 x 256 | Reception and waiting nook: reception desk for 2 staff, 2-seat waiting sofa, planter | Fish tank built into the back wall behind the desk (aquarium wall), about 160 x 70 px water interior; at least 2 worker seats | Brass desk bell |
| `env_apartment_l7p1_896.png` | Apartment, 896 x 256 | Four-zone rule, order differing from every sibling (kitchen, couch, bed, shower recommended; check the zone orders of the six AR-026 apartments and pick a unique one) | Fish tank on a low cabinet beside the couch, about 110 x 60 px water interior, wall-mounted or stand lower than 40 px | A small shell collection |

Naming note: `env_office_l7p1_576` was listed as optional in AR-026; if it was already delivered, use the next free `l7p2`. Confirm all four names against `assets/sprites/glossy/rooms/` before generating; never overwrite an existing file. If the apartment must be a condo instead (512 x 256), keep every rule above and name it `env_condo_l3p9_512`.

## Four-zone rule (apartment)

A bed, a shower (screened or walled corner, no door hiding the interior), a kitchen (counter, hob or sink, fridge) and a living area with a couch, all readable at game scale and outside the 65% free walking band. A missing zone means rejection. The tank must not replace or crowd any of the four zones.

## Acceptance (art direction)

- Rectangles reported for all 4 sprites, verified by overlaying the box on the PNG (the details thread's `--evidence-details-debug` flag draws anchor boxes).
- Day art reads as a real tank or a real unlit neon sign; night glow reads as lit, distinct from lamp glow.
- Each sprite distinguishable from its siblings by silhouette alone at 25% scale; no reused furniture positions.
- Anchors consistent with visible props; navy slab present; glow masks pass `tests/unit/tower/room_variants_schema_test.gd`.
