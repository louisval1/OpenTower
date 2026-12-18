# Room Art Audit (2026-12-18)

Scope: `design/art-bible.md` (sections 2-8, 11), `assets/data/room_variants.json`, and the file listing of `assets/sprites/glossy/rooms`. Visual spot-checks: only `env_office_l1p1_576.png` and `env_stairs_main_384.png` were viewed. Every other finding comes from data and filenames, so a visual review pass is still owed. Pixel sizes were not measured (no tooling), so seam and scale checks are limited to what the filenames and the art bible state.

## 1. Variant count per room type (data)

| Variants | Room types |
|---|---|
| 8 | office |
| 6 | apartment |
| 4 | snack_bar, condo |
| 3 | hotel_single, hotel_double, bistro, boutique, penthouse_critic |
| 2 | hotel_penthouse, cleaning_crew, security_post, event_hall, cinema, clinic, car_park, recycling_plant, sky_garden, plant_room, transit_hub |
| 1 | stairs, escalator (4 tread frames, no variants), lobby main (but 8 run tiles), empty floor (1 in data) |

The distribution is skewed. Office has 8. The widest, most visible rooms (cinema 1920, transit hub 1920, sky garden 1792, event hall 1536, clinic 1536, recycling 1536) have only 2. A 1920 px room repeated across a tower reads as a stamp far sooner than a 576 px office does. The art bible's target is 3 layouts per type (section 7), so every 2-variant type is below target.

## 2. Findings by room

**Weakest / most repetitive**
1. **Stairs and escalator (1 variant each).** They appear on many floors in every tower, so repetition is guaranteed. The art bible only promised 1 at M1.
2. **Empty floor.** The art bible says 1 layout with 3 tints. `emptyfloor_t2_512` and `t3_512` exist on disk, but the JSON only wires `t1` (`tiles.floor`). T2 and t3 are orphaned assets, and every empty floor looks the same.
3. **Big 2-variant rooms** (cinema, transit hub, sky garden, event hall, clinic, recycling, car park, plant room). Adjacent-floor repeats are almost unavoidable because the "never the same variant on adjacent floors" rule has only 2 options.
4. **Office interior (viewed).** The room is well-lit and corporate, but it is five near-identical cubicle bays in a row, with a props shelf above. Within the room it is repetitive: same chair, same monitors, same desk. The art bible's silhouette-variation rule (section 7) suggests the layouts should differ more. Props are good in count and detail (clock, plant, trophy, model, cork board).
5. **Cleaning crew and security post (2 each).** They are small utility rooms and the most likely to read as recoloured copies of each other or of offices. Check visually.

**Differentiation (offices vs restaurants vs apartments).** The data separates them structurally: different widths (576 / 1280 / 896) and different palette families in the art bible (cool grey-blue / terracotta-cream / warm sand). Whether they look alike was not verified beyond the office. The bistro (1280) and apartment (896) need a side-by-side visual check.

**Night glow.** Every room variant in the JSON has a `_glow` file, and so do the dirty twins, lobby tiles and sky-lobby pieces. Gaps:
- `env_emptyfloor_t1/t2/t3_512` have no glow mask. This is minor, but empty floors are the one place with no night life at all.
- `env_escalator_step_01..04` have no glow, while `env_escalator_main` does. The treads are probably unlit at night. Check.
- `env_stairs_main_384_glow.png` exists, so stairs are covered.

**Icons.** No room icons live in this folder. Build-bar icons come from AR-004 and are outside this audit. Only the 3 M1 types plus a few others are named in `hud.gd`. Confirm that every newer type (clinic, cinema, transit hub, sky garden, plant room, condo, critic) has an icon and a story-prop miniature. This was not verified.

**Data gaps.**
- `seat_anchors` has no entries for boutique, event hall, cinema, clinic, car park, recycling plant, plant room, sky garden, transit hub, cleaning crew or security post. People in those rooms can only stand or walk. This is a possible "empty room" feel, and it is a data-and-sprite item together.
- `dirty_infix` covers only hotel rooms and the critic penthouse. Other residential rooms (apartment, condo) have no dirty or vacant twin, so the vacant state falls back to the engine-side desaturate and dust veil (art bible section 8). That is acceptable, but it is the flattest look for rooms players watch most.
- `room_variants.json` documents its own `_comment`, but there is no schema file, which the data-file rules ask for.

**Orphans and stale files.** `stairs_stack_check_384x512.png`, `escalator_stack_check_384x1024.png` and `emptyfloor_t2/t3` are not referenced by `room_variants.json` or src (only `emptyfloor_t1` is). The stack-check files look like QA leftovers.

**Seams and scale (unverified).** No problem found from the data, but these were not measured: the 6 px cut-wall edges on the 128 px endcaps, tint continuity across the 8 lobby run tiles, and the 1920x768 transit hub and 1792x1024 sky garden against the 256 px floor module (they are multi-floor rooms, so confirm they snap to 3 and 4 floors). The stairs image shows the slab edges at the lower corners but a very open dog-leg that may not align with the neighbouring slot walls. Check it in the engine.

**Floating props.** Not assessed beyond the two viewed rooms; in those, nothing floats (shelves are bracketed, desks sit on the floor).

## 3. Prioritised fix list (max 8)

| # | Fix | Size | Needs new Codex art? |
|---|---|---|---|
| 1 | Add stairs variants (2-3 tints and layouts) and 2 escalator variants, with glow masks | Medium | Yes: new AR request (stairs and escalator wave 2) |
| 2 | Add a third layout for each wide 2-variant room (cinema, transit hub, sky garden, event hall, clinic, recycling), then the smaller ones | Large | Yes: new AR per batch, with glow masks |
| 3 | Wire `emptyfloor_t2` and `t3` into the JSON and pick by placement seed; delete or move the stack-check test files | Small | No: data and code only |
| 4 | Visual review of office layouts and the cleaning/security/bistro/apartment rooms against the "must not look alike" rule, then request rework of the offenders (office bays should differ in desk, chair and layout, not just tint) | Medium | Probably yes: rework AR for the worst, otherwise none |
| 5 | Add `seat_anchors` and `seat_facing` for the rooms that have none | Medium | Mostly no: data from existing sprites (AR-019 style). New art only if a room has no seating props |
| 6 | Add vacant twins ("dirty" style) for apartment and condo, or confirm the engine-side vacant render is good enough | Medium | Yes if twins; otherwise a code-side tweak |
| 7 | Add glow masks for empty floors and escalator treads | Small | Yes: small AR (3 masks plus 4 frames) |
| 8 | Add a room-variant schema doc and a validation check (every variant has a base, a glow, and an import; no orphans) | Small | No: data and tooling (technical-artist) |

Recommended order: 3, 8 (cheap), then 1, 4, 2.
