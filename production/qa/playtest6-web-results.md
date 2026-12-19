# Playtest 6, web results (qa-tester, 2026-12-19)

Build: web export served at http://127.0.0.1:8086/ (origin/main 9a23404 per brief; this checkout's src/ is older and has no utility view, so everything below is black-box). Headless Chromium, SwiftShader, 80-150 ms/frame. Driver: `/tmp/qa6/srv.js` (copy of the round-5 driver). Sessions: 1280x720 mouse, 1024x600 touch, 1180x820 touch, all `?perf=bigtower&speed=4`. Evidence: `production/qa/evidence/playtest6/web/` (JPEG, all < 200 KB, all opened with Read; `c_*.jpg` are 4x nearest-neighbour crops of a 1:1 PNG).

Budget note: about 50 tool calls. Power Station / Water Pumphouse could not be built by my driver (see Item 1), so plant and port-connection views are NOT VERIFIED.

## Item 1 Utility view (PR 228)
- Open/close: PASS 1280x720 (key U toggles; Esc leaves it; a second Esc opens the pause menu, normal), PASS 1024x600 and 1180x820 (tap the rail button).
- The control is the 5th rail button (L-shaped pipe with lightning bolt, no text "Lines" label) under the magnifier/bulldozer/move/hand. Tooltip-less icon only; it is recognisable once known, but there is no word. S4 discoverability note.
- Shows: Power / Water toggle panel (bottom left of the rail, clear of the build bar and minimap), red-hatched rooms with "No power" tags, a per-room X/ring marker, "Power branch, N cells, $X" tooltip while hovering, cost badge "Cost $300 (10)" with Cancel / Undo / Confirm on touch (`t1180_s.jpg`). A confirmed branch draws an orange conduit with a junction dot and "Line cut" tags with a cut button (`t1180_c.jpg`). Legible at all three sizes. 1280x720 PASS, 1180x820 PASS, 1024x600 PASS (`u1.jpg`, `t1024_u.jpg`, `t1180_u.jpg`).
- Touch: tap works, drag-stroke via CDP works, Confirm built a 10-cell branch for $300 (funds 1,989,794,000 -> 1,989,793,700). Rail button size looks about 46 px in the screenshots (button 22-70 / 74-120 at 1024x600): I could not measure it in code, so ">= 48 px" is NOT VERIFIED (it may be 46-48; the brief threshold is borderline).
- Overlap: Power/Water panel does not overlap the top bar, build bar or minimap at any size. The "!0" attention button and the `?perf` overlay text overlap each other (perf build only, not a player bug).
- BUG A (S3, suspect utility stroke snapping, file unknown, probably the utility draw tool under `src/tower/` or `src/ui/`): on 1180x820 touch I stroked horizontally on the ground-floor lobby row (y=600); the confirmed branch appeared on the floor ABOVE (the first office floor row, y~428), spanning two rooms. Repro: bigtower, 1180x820 touch, U button, Power, drag x 500->800 at y 600, Confirm. Either the lobby floor is not a valid utility floor and the tool silently snapped, or the stroke is offset by one floor; the status line said only "Power branch, 10 cells, $300". Needs a native check.
- BUG B (S4, `src/ui/hud.gd`/build tray): after selecting the Power Station card (5) in the Services tray, the Power Station and Water Pumphouse cards disappeared from the tray (5 cards left, `u5.jpg`) until I scrolled to the basement (`u9.jpg` shows all 7). Possibly intentional (hidden when the viewed floor is not B-level) but it looked like a vanishing card. Repro: 1280x720, Services tab, tap Power Station on floor G, move mouse over the tower.
- Power Station / Pumphouse placement: I built a floor on B1 (OK, $2,567) but could not place the Power Station: the ghost said "Needs floor above" even under the lobby, and my click while Utility view was on built a power branch instead (funds -$30). Plant selection info, port connections and the hidden-cabling toggle: NOT VERIFIED. What I did see: the Apartment/Office inspect pop-up has "Power: Not connected: draw a line here" and "Water: ..." rows, sensible (`t1024_a.jpg`, `t1180_a.jpg`).
- Services build cards: Power Station, Water Pumphouse and Utility Shaft cards have a flat brown/blue/tan swatch with no icon at all (`u4.jpg`, `u9.jpg`), unlike every other card. See Item 2.

## Item 2 Glossy UI icon set (PR 235), crops at 4x
- Build bar tabs (Structure, Work, Living; also Food and Shops, Transport, Hotel, Services, Visitors in full screenshots): recognisable, crisp, not clipped, gold-on-dark glossy; hover/active state clear (Work active: gold outline, underline, brighter text; `c_build.jpg`). PASS 1280x720. On touch the icon-only tabs are readable at 1024x600 and 1180x820 (`t1024_u.jpg`).
- Top bar: "Tower" report button with clipboard icon crisp, hover state (lighter fill + gold border + tooltip "Population and tier progress (T)") works (`c_top_r.jpg`). Finance has no icon (text only). Speed buttons, Lift overlay are text only (no icons to judge). Menu and "?" are the glyph icons (building, ?). PASS at 1280x720; touch crops not zoomed (NOT VERIFIED at 4x), but the 1:1 shots look equally crisp.
- Rail icons (magnifier, bulldozer, move arrows, hand, pipe+bolt, undo): crisp, recognisable (`c_rail.jpg`). PASS.
- Build card: Office Suite card icon (glossy skyscraper) crisp and centred (`c_cards.jpg`). PASS.
- FAIL (S3 art): Power Station, Water Pumphouse, Utility Shaft cards have no icon (flat colour). Possibly the icons are missing from the export. Suspect the facility icon mapping (`assets/ui/`, build card icon loader `src/ui/build_card.gd`).
- Lift overlay / Finance report icons: lift buttons not opened, Finance dialog NOT VERIFIED.

## Item 3 Menu backdrop (neutral)
Renders at 1280x720 and 1024x600 (`m1280.jpg`, `m1024.jpg`): grey dusk sky, clouds, city skyline with lit windows, road, cutaway tower with floors 1-3, menu buttons with glossy icons, "No saved tower yet" card, credits and build text. No clipping, title block not overlapped. PASS 1280x720, PASS 1024x600. 1180x820 captured (`m1180.jpg`) but NOT opened for judgement (budget): NOT VERIFIED.

## Item 4 Attention log (PR 232) and touch targets (PR 231)
- 1024x600 touch: tapping the "!0" button opens the "Attention" panel (`t1024_att.jpg`), body "All quiet" with a bullet, a "Log (F)" button and a collapse chevron at the panel's top, which sit under the perf overlay text so I cannot read them. Panel is large with empty space but sane. Not tested with events present (empty on bigtower). PARTIAL PASS 1024x600; 1280x720 and 1180x820 not opened: NOT VERIFIED.
- Touch targets: rail buttons about 46 px, top bar buttons about 46 px tall, "!0" about 44x46, Cancel/Undo/Confirm about 66x52, Zoom/Hand/Quick build about 46 px, build tabs about 46 px. These are estimates from 1:1 screenshots, so "all >= 48 px" is NOT VERIFIED and may be slightly under (S4, `src/ui/layout_metrics.gd`).
- Inspect pop-up at 1024x600 sits directly against the Zoom/Hand/Quick build buttons (the right-most button touches the pop-up edge, `t1024_a.jpg`), at 1180x820 the pop-up covers nothing. Fine.

## Item 5 60 s observation at x1
1280x720 bigtower (x1 selected, `o0.jpg` -> `o60.jpg`): clock 16:15 -> 20:26 (251 game min) over about 65 s wall including screenshot overhead = about 3.9 game min/s, so a 24 h day is about 6.1 min wall in this slow (90-140 ms/frame) environment (target ~5; consistent with rounds 4/5 noise). Dusk at 20:26: lobby sconces, shop lights and lift lights turn on, sky darkens, rooms darker: renders well. The view (basement build area, no people: bigtower is people 0 in this web build) shows no residents; I did not see anything animate besides the clock and lights. Native timing is the authority. Result: day length ROUGHLY PASS (about 6 min, wall-clock noisy), NOT VERIFIED on the touch viewports.

## Bugs summary
1. S3 Utility stroke on the ground-floor lobby builds the branch on the floor above (Item 1 BUG A). Native check needed.
2. S3 Power Station / Water Pumphouse / Utility Shaft build cards have no icon (Item 2).
3. S4 Power Station and Water Pumphouse cards vanish from the Services tray after selecting one (Item 1 BUG B), reappear when the view is at a basement floor.
4. S4 Utility view rail button has no text label; no "Lines" word anywhere (discoverability).
5. S4 Power Station placement on a B1 floor showed "Needs floor above" under the lobby; I could not build a plant on web (may be correct rules, unverified).

## Verdict table
| Item | 1280x720 | 1024x600 touch | 1180x820 touch |
|---|---|---|---|
| 1 Utility view | PASS (open/close/legible; plant, ports, hidden-cabling NOT VERIFIED; bug A/B) | PASS (open, legible, no overlap; tap works); size >= 48 px NOT VERIFIED | PASS (open, draw, confirm works; bug A) |
| 2 Glossy icons | PASS tabs/rail/report/card; FAIL utility cards (no icon) | NOT VERIFIED at 4x (1:1 looks fine) | NOT VERIFIED at 4x |
| 3 Menu backdrop | PASS | PASS | NOT VERIFIED (not judged) |
| 4 Attention log / touch targets | NOT VERIFIED | PARTIAL PASS; targets ~46 px unverified | NOT VERIFIED |
| 5 60 s x1 | about 6 min/day (3.9 game min/s), dusk lighting fine | NOT VERIFIED | NOT VERIFIED |
