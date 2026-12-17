# AR-016: Glossy 3D Lobby run (seamless ground lobby)

- **Status:** delivered
- **Glow masks delivered 2026-12-17.** All 10 opaque masks peak at 191/255. Verified identical 32 px strips at all 18 joining edges. See `production/qa/evidence/night_mock_lobby_run.png`.
- **Day artwork delivered 2026-12-17.** Added t5–t8 and both caps. See `production/qa/evidence/lobby_run_full.png`. All 64 tile pairs and 16 cap-to-tile joins match the base across 32 px on each side.
- **Why:** playtest feedback (Tsuda, 2026-12-17): the lobby reads as separate tiles and pieces. It must be ONE continuous, seamless, real lobby with signage, advertisements and varied art along its length, not a repeated pattern. It is the first thing the player sees: make it grand.
- **Intended use:** the ground-floor `lobby` structure, drawn as a run like the sky lobby: left endcap, a sequence of 512 x 256 tiles, mirrored right endcap. The game picks tiles per position (never the same tile twice in a row) so the run reads as a varied hall. Glossy 3D style (design/art-bible.md), same rules as AR-005: interior cutaway, straight-on orthographic, 64 px/m, key light upper left, fully opaque PNG, slab band at the bottom 32 px, 110 px walking band clear (nothing tall on the floor in front of the wall except low planters and benches), no people.
- **Seamless rule (most important):** every tile has the IDENTICAL left and right edge columns: same marble floor pattern phase, same skirting height, same wall panel colour and wainscot line, same ceiling cove and light strip height, same ceiling-to-wall transition. Draw a continuous architectural frame (cove, wainscot, floor) across the tile and put the content (art, signs, desks) inside the tile, never cut by an edge, so any tile can sit next to any other tile (including itself) with no visible seam. Check by pasting each tile next to every other tile and next to itself.
- **Signage and ads without readable text:** the art bible bans text, so signs use icons and abstract graphics: directional arrows, a lift pictogram, a stairs pictogram, a coffee cup, a shopping bag, a hotel bed icon, an info "i" disc, brushed brass plaques with blank engraved lines, lit wall-mounted light boxes with colourful abstract posters (travel skyline, a coffee photo, a gadget silhouette, a concert), a digital directory board with blank coloured rows, hanging ceiling signs with icons, a big abstract logo medallion in brass above the reception. No letters, numbers or words anywhere.
- **Tiles (8, `assets/sprites/glossy/rooms/env_lobby_run_t1..t8_512.png`):**
  1. Grand entrance: glass revolving door and two side doors with brass frames, daylight spilling, a welcome mat.
  2. Reception desk with a brass logo medallion above it and a pendant lamp row.
  3. Directory wall: a digital directory board with coloured rows and arrow signs.
  4. Advertisement wall: three lit poster light boxes with abstract art.
  5. Lounge: two armchairs, a low table, planters and framed art.
  6. Kiosk: a newsstand and coffee kiosk with a striped awning.
  7. Art gallery: a large abstract painting, a sculpture on a plinth, spot lights.
  8. Lift lobby: a brass lift-call panel wall, a lift pictogram sign, a wall clock, a bench.
- **Endcaps (2, `env_lobby_run_cap_l_128.png`, `env_lobby_run_cap_r_128.png`, 128 x 256):** the building's outer wall with its pilaster and a window; the right is NOT a mirror (a different pilaster and a hanging banner) so the lobby does not look stamped. The tile edges must continue seamlessly into the caps.
- **Glow masks (10):** same size as each sprite, `<name>_glow.png`, additive on opaque black, lit areas only (pendant lamps, light boxes, directory board, kiosk, spot lights, door daylight), peak ~75%, tuned to the night tint about 0.40/0.44/0.60.
- **Deliver to:** `assets/sprites/glossy/rooms/` on branch `codex/glossy-lobby-office`. Generate one tile first, look, check seams, then continue. Push in batches (tiles 1-4, tiles 5-8 and caps, glow masks) and report each.
