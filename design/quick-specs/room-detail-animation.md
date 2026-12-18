# Room detail animation (quick spec, draft for Tsuda)

Status: proposal. Owner: technical-artist. Look decisions (palettes, screen content art): art-director.

## 1. Findings
- Rooms are baked PNGs, 256 px tall, 64 px per cell (TowerGrid.CELL_W/FLOOR_H), drawn by `TowerView` one texture per placement.
  Per-variant data lives in `assets/data/room_variants.json` (`seat_anchors`: chair centre x in px from room left; `animation`: only the escalator).
- `GlowLayer` (`src/tower/glow_layer.gd`) is the model to copy: a Node2D sibling after TowerView, additive `<name>_glow.png` masks,
  camera-culled, passes at most once per game minute, redraws only when a quantised step changes.
- People: `PeopleView` draws seated workers from `*_deskback_sheet_96x128.png` (cells 0-1 typing, 2-3 thinking), chosen by `deskback_cell(uid, game_minutes)`.
- Clock: `sim.clock.time_minutes()` (float, continuous), `minute_of_day()`, `sim.minute_ticked` signal. GlowLayer already takes a `time_source` Callable.
- main.gd builds layers in `_setup_day_night()` (~line 719); evidence flags are `--evidence-*` (see production/qa/README.md).
- Perf notes (production/perf/audit.md, tablet-m5.md): tablet is GDScript-bound; TowerView/PeopleView already over-redraw. Do not add per-frame work.
- BAKED ART: yes. glossy-offices-day.png shows a static wall clock in most office variants (fixed hands) and 3-6 blue monitors per desk row.
  So the overlay must COVER them (opaque patch), not just add. Other rooms (apartment, bistro, snack_bar, cinema) not yet audited; part 1 audits them.

## 2. Proposed details (8)
| # | Detail | Rooms | Redraw trigger |
|---|---|---|---|
| 1 | Wall clock hands = in-game time (patch face, draw hour/minute hands) | office, snack_bar, bistro, clinic, security | each game minute |
| 2 | Monitor content cycle: spreadsheet / browser / chat / idle screensaver (small pre-made 16-24 px tiles, 4 frames) | office, security, cleaning (staff desk) | every 4-6 real s, staggered per monitor; idle when nobody at the seat or at night |
| 3 | Wall TV (news / sports, 2-3 frame loop) | snack_bar, bistro, apartment, condo, hotel_* | 2-3 real s step |
| 4 | Steam wisps over coffee machine | snack_bar, bistro, office (pantry variants) | 4 frames, 1/s |
| 5 | Blinking router / printer LEDs | office, security | 1-2 per s, 2-frame |
| 6 | Neon sign flicker ("OPEN") | bistro, boutique, cinema marquee | irregular 1-3 s, night only |
| 7 | Fish tank bubbles / fish drift | lobby-adjacent offices, penthouse, hotel_penthouse | 3 frames, 2/s |
| 8 | Plant sway (leaf sprite, 2 frames) | any room with a baked plant marked in data | 3-5 s, staggered |
Dropped: ceiling fan and blinking desk lamp (need baked-art removal; revisit once clean plates exist).
Monitors follow the occupant: seat occupied -> content cycles; empty -> screensaver/dim. Seats tie to `seat_anchors` index.

## 3. Anchor data
New file `assets/data/room_details.json` beside room_variants.json. Keyed by facility id then variant index (same order as `variants`),
coordinates in px from room top-left (room 256 px tall), so they scale like seat_anchors:
```
{ "office": [ { "clock":[{"x":300,"y":40,"r":14}],
                "monitor":[{"x":120,"y":150,"w":22,"h":14,"seat":0}],
                "led":[{"x":410,"y":175}] },  ...next variant ],
  "snack_bar": [ ... ],
  "kinds": { "clock":{"face":"clock_face_a"}, "monitor":{"tiles":"mon_tiles_a","fps":0.2} } }
```
Missing id/variant = no details (safe default). Tiles live in `assets/sprites/glossy/details/` (one small atlas, no per-detail files).
A static loader `RoomDetails.load()` + unit test validates ranges (inside room width, ids exist in room_variants).

## 4. Draw approach and perf budget
- New `src/tower/detail_layer.gd` (Node2D, sibling after TowerView, before GlowLayer so glow still lights it). One `_draw`, `draw_texture_rect_region` from a single atlas
  (one texture, batches to few GL draws), clock hands via `draw_line` (2 per clock).
- Redraw only when something changed: keep a `_next_due` game/real time per detail kind; `queue_redraw()` when the earliest is due, on camera move, or `model.changed`.
  Cull by `camera.get_visible_world_rect()` and a per-pass visible-placement list (only placements in view get evaluated).
- Budget (tablet): <= 400 detail budget units per redraw (cap, nearest to camera centre win; was 150, which left 10-seat rooms unpatched with 9 rooms in view); <= 0.3 ms native per redraw; <= 1 redraw/s typical,
  clock redraw per game minute (at 10x that is 2/s of real time; coalesce to max 4/s); no per-frame `_process` work beyond one time compare.
  Zoomed out (people under ~3 px per perf audit): draw nothing but clocks off; below a zoom threshold skip layer entirely (`visible=false`).
- Quality toggle in settings ("Room details": on/off) so tablet users can disable it; default off if a tablet profile is detected (decide with performance-analyst).
- Evidence flag `--evidence-details` (fixed time 10:10/13:45) + screenshots in production/qa/evidence/; a `--evidence-details-debug` flag draws anchor boxes.

## 5. Staged plan (one agent session each)
1. Audit and anchors: list clocks/monitors/TVs per room PNG (visual pass on 8 office variants first), write `room_details.json` for office only (clock + monitor).
   Deliver anchor-debug overlay. (art pipeline; no gameplay code)
2. `RoomDetails` loader + test + `DetailLayer` skeleton wired in main.gd, with clock hands only (patch face + hands), redraw per game minute, culling. Screenshot at 2 times.
3. Monitor tiles: art request (AR-0xx) for the 4-tile atlas via art-director; then monitor cycling, seat-occupied gating, stagger. Perf measurement vs tablet-m5.md method.
4. Snack_bar, bistro, apartment, condo, hotel anchors + wall TV and steam.
5. LEDs, neon flicker (night via DayNight darkness), fish tank, plant sway.
6. Settings toggle, zoom-out cutoff, perf report in production/perf/, devlog post.
Parts 1-2 are independent of new art; part 3+ need art-director sign-off on the screen content look.
