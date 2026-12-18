# QA evidence and cloud screenshots

Real rendered screenshots work in the cloud container with no GPU (lavapipe software Vulkan
under xvfb, a few seconds to about 2 minutes per still). After `godot --headless --import`:

```bash
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path . --windowed --resolution 1280x720 --rendering-driver vulkan \
  --write-movie /tmp/shots/x/f.png --quit-after 120 res://src/main.tscn -- --evidence-title
```

Then read the last frame PNG. `--evidence-*` user args (after `--`) are handled in `src/main.gd` and put
the game into a known state deterministically; add one per state a capture needs. Keep the retained
screenshot here in `production/qa/evidence/`.

The cloud browser has no WebGL, so the Web build cannot be screenshotted there.

- `evidence/boot-title-cloud-capture.png`: first cloud capture of the boot scene (2026-12-17).
- `evidence/m1-tower-view-cloud-capture.png`: milestone 1 tower view, HUD and floor ghost (`-- --evidence-tower`, 2026-12-17).
- `evidence/m2-people-cloud-capture.png`: milestone 2 people in the 08:30 rush with clock/speed/population top bar (`-- --evidence-people`, 2026-12-17).
- `evidence/m2-quarter-toast-cloud-capture.png`: quarter settlement toast (`-- --evidence-quarter`, 2026-12-17).
- `evidence/m2-stairs-queue-cloud-capture.png`: 4-floor all-office tower, 8 people queuing at the single ground-floor stairs at Day 2 08:59 (`-- --evidence-queue`, 2026-12-17).
- `evidence/m2-red-facility-cloud-capture.png`: Office Suite red after the ground-floor stairs are bulldozed, inspector line shows "top cause: failed trips" (`-- --evidence-red`, 2026-12-17).
- `evidence/perf-bigtower-overlay-cloud-capture.png`: 100-floor tower (348 offices, 68 apartments, 8 shafts, occupants scaled toward ~11,000) at the 08:30 rush at 3x with the perf overlay (frame ms mean/p95/max over 2 s, people, draw calls); software-rendered, so the ms are not representative (`-- --evidence-bigtower --evidence-speed=3`; web: `?perf=bigtower&speed=3`, 2026-12-17).
- `evidence/m3-lifts-cloud-capture.png`: 25-floor tower with a 5-car shaft at the 08:30 rush, cars with door and occupancy indicators, queue counts at the lobby stop, overlay off (`-- --evidence-lifts`, 2026-12-17).
- `evidence/m3-lift-overlay-cloud-capture.png`: same state with the lift wait overlay on, lobby floor red with letter and hatching (`-- --evidence-lift-overlay`, 2026-12-17).
- `evidence/m3-lift-editor-cloud-capture.png`: lift editor docked right for the 5-car shaft in the 25-floor tower, paused at 08:30, panel below the top bar and above the build bar, stop list scrolls (`-- --evidence-lift-editor`, 2026-12-17).
- `evidence/m4-tower-report-cloud-capture.png`: Tower report window open after quarter 1 (Day 5), population by role, Tier I -> Tier II requirement rows, quarter toast stacked right (`-- --evidence-tower-report`, 2026-12-17).
- `evidence/m4-finance-report-cloud-capture.png`: Finance report after 3 quarters (Day 13), income/cost table and quarterly net graph (`-- --evidence-finance-report`, 2026-12-17).
- `evidence/m4-hotel-cloud-capture.png`: Tier II hotel tower (6 floors, cleaning crew, service lift, stairs) at Day 2 09:48, first dirty room, cleaners active (`-- --evidence-hotel`, 2026-12-17). Guests are inside rooms and not drawn; checkout leaves no dirty rooms by 19:00.
- `evidence/m4-tier-banner-cloud-capture.png`: "Tier II reached, grant $150,000" banner stacked above the quarter toast, badge Tier II (`-- --evidence-tier-banner`, forced award, 2026-12-17).
- `evidence/glossy-m4-rooms.png`: Tier II rooms tower at 0.5x (zoom index 1), floors 1-4: cleaning crew, security post, singles, doubles, penthouses, service lift (`-- --evidence-m4-rooms`, 2026-12-17). `glossy-m4-rooms-wide.png` is the same tower at 0.25x (`-- --evidence-m4-rooms-wide`).
- `evidence/ui-buildbar-closed.png`: slim build strip closed at a true 1280x720 window (`-- --evidence-tower`, 2026-12-17). Strip is 64 px (9% of height), tabs only, the world is not resized.
- `evidence/ui-buildbar-open.png`: tray open on Food and Shops at a true 1280x720, tray plus strip a compact shelf sized to its cards (<= 30%), active tab fused with brass underline, tray overlays the world, minimap and ruler tail (`-- --evidence-tab=food --evidence-tray`, 2026-12-17). `--evidence-tray` (new, with `--evidence-tab=`) opens the tray at start and forces Reduce motion so the capture shows the settled state.
- `evidence/ui-buildbar-open-1024.png`: tray open on Work at a true 1024x768 (`-- --evidence-tab=work --evidence-tray`, 2026-12-17).
- True-size capture note: `--write-movie` always records 1280x720. For another size run Godot windowed under `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 WxHx24" godot --path . --windowed --resolution WxH --position 0,0 --rendering-driver vulkan res://src/main.tscn -- <args>`, wait about 40 s, then `import -window root out.png`.
- `evidence/glossy-tab-hotel.png`, `evidence/glossy-tab-services.png`: Hotel and Services build-bar tabs with glossy icons, greyed because the tower is still Tier I (`-- --evidence-tab=hotel`, `-- --evidence-tab=services`, 2026-12-17).
- `evidence/ui-main-menu.png`: Godot main menu in the neutral charcoal and brass look (Fraunces and Inter, real room art), launched from `res://src/ui/menu/main_menu.tscn` (2026-12-17).
- `evidence/ui-hud-neutral-tower.png`: themed HUD (top bar, funds/population plates, brass-rimmed tabs and cards), `-- --evidence-tower`, 2026-12-17.
- `evidence/ui-hud-neutral-tower-report.png`: themed Tower report popup and quarter toast, `-- --evidence-tower-report`, 2026-12-17.
- `evidence/ui-hud-neutral-finance-report.png`: themed Finance report popup with bar chart, `-- --evidence-finance-report`, 2026-12-17.
- `evidence/ui-hud-help.png`: Help button beside the OpenTower title (id `hud.top.help`, F1), 1280x720, `-- --evidence-tower`, 2026-12-17. The top bar now overflows slightly: the Finance report button is clipped at 1280 wide.
- `evidence/ui-build-menu.png`, `evidence/ui-build-menu-services-locked.png`: rebuilt build bar per mockup v8 (brass-rimmed tabs with icons and hotkey badges, locked tabs with padlock and tier, art cards with number badge and price chip, tools moved to a left rail), `-- --evidence-tower` and `-- --evidence-tab=services` (locked cards hatched with Tier II chip), 2026-12-17.
- `evidence/ui-options-audio-tab.png`: Options menu, Audio tab, 1280x720, Music and Ambience changed (dots), first row focused with its description (`res://tools/ui_evidence/ui_evidence.tscn -- --options-audio`, 2026-12-17).
- `evidence/room-details-option.png`: Options > Display tab with the new "Room details" toggle (default on) (`res://tools/ui_evidence/ui_evidence.tscn -- --options-display`, 2026-12-18).
- `evidence/ui-load-list.png`: Load tower list: three readable saves with thumbnails (one autosave badge), a "newer version" row and a "Cannot be read" row (`res://tools/ui_evidence/ui_evidence.tscn -- --load-list`, 2026-12-17). Both use the standalone scene, not `src/main.gd`.
- `evidence/ui-pause-menu.png`: Pause menu over the paused tower game (Resume focused, HUD pause button lit), `src/main.tscn -- --evidence-pause`, 2026-12-17. Re-captured options audio tab and load list the same day; both viewed, no clipping, focus ring and contrast fine.
- `evidence/ui-card-popup.png`: build bar Hotel tab with NEW tags, "SHORT $3K"/"$21K" red striped chips with struck prices, (i) buttons, and the pinned Hotel Double detail popup above the tab row (`-- --evidence-tab=hotel --evidence-card-state=7000,2 --evidence-card-popup=hotel_double`; the last two flags are handled in `src/ui/hud.gd`, 2026-12-17).
- `evidence/perf-people-batched-cloud-capture.png`, `evidence/perf-lifts-batched-cloud-capture.png`: people drawn grouped by sheet with negative-width flip rects (`-- --evidence-people`, `-- --evidence-lifts`, 2026-12-17). Pixel diff vs the unbatched capture: under 900 px, only where two same-lane figures overlap (sheet order replaces sim order).
- `evidence/ui-options-controls-tab.png`: Options > Controls rebind table (action, primary, secondary, per-row Reset, Reset Controls to defaults), two rows changed (dots, Reset enabled), 1280x720 (`res://tools/ui_evidence/ui_evidence.tscn -- --options-controls`, 2026-12-17).
- `evidence/ui-options-controls-conflict.png`: capture of W for "Pan down" clashes with "Pan up": inline "Already used by Pan up. Swap or Cancel" with Swap focused (`-- --options-conflict`, 2026-12-17).
- `evidence/web-load-list-after-reload.png`: web export in headless Chromium: F5 quick save, page reload, Load list still shows the save from IndexedDB (shows the old date wording fixed in the same PR; 2026-12-17).
- `evidence/ui-floor-ruler-minimap.png`: floor ruler (right edge, ink-on-gold current-view band, 15 px floor labels, shape-coded problem pips) and collapsible minimap (bottom right) on the 25-floor lifts tower, 1280x720 (`-- --evidence-lifts`, 2026-12-17). Minimap now defaults collapsed (48 px "MINIMAP" bar) docked above the build bar; ruler band is translucent brass with a 2 px cream edge (2026-12-17).
- `evidence/ui-facility-inspector.png`: themed facility inspector (header, grade badge, embedded Rent level control, upkeep/income paper card) docked right above the minimap bar, Office Suite selected, 1280x720 (`-- --evidence-rent-panel`, 2026-12-17). Known gap: the rent effect label keeps a blank line, so the Upkeep/Income card scrolls slightly at 720 px high; stats bars and neighbours rows are not shown for an unevaluated facility.
- `evidence/ui-facility-inspector-1024x600.png`: same state at a 1024x600 window (project stretch scales to 1280x720; the top bar is cut at the top edge by the stretch, not by the inspector), inspector fits without scrolling (2026-12-17).
- `evidence/glossy-express-lift.png`: Tier III sky tower, express shaft (lobby and floor 30 sky lobby stops) with a waiting-crowd silhouette at the stop (`-- --evidence-express`, optional `--evidence-minute=N --evidence-zoom=N --evidence-floor=N`, 2026-12-17).
- `evidence/glossy-visitors.png`: visitor figure walking in the sky-lobby bistro at 13:23 (`-- --evidence-visitors`, same optional args, 2026-12-17).
- `evidence/glossy-escalator-anim.png`: escalator at 1.0x, frames 57 and 59 side by side, treads differ (`--fixed-fps 6 ... -- --evidence-escalator`; the tread clock follows the movie frame counter, 2026-12-17).
- `evidence/visit-shops-dwelling-cloud-capture.png`: visitors drawn inside the bistro and boutiques during their dwell (`-- --evidence-visit-shops`, 2026-12-18).
- `evidence/shop-staff-cloud-capture.png`: snack bar, bistro and boutique on floor 1 at Day 0 12:10 with a clerk inside each (`-- --evidence-shop-staff`, 2026-12-18).
- `evidence/shop-staff-anchors-cloud-capture.png`: close-up (0.5x) of a bistro and a boutique side by side on floor 1 at Day 5 12:49 with clerks and visitors inside (`-- --evidence-shop-staff-close`, 2026-12-18). Boutique variant 4 clerk and browser sit on JSON anchors; the bistro variant 2 has no staff anchors in the JSON, so its two clerks use the left-edge fallback; one visitor figure is not clearly placed.
- `evidence/guards-cloud-capture.png`: Security Post on floor 1 at Day 1 12:05 with the day guard on shift inside (the night guard is offsite, population stays 0) (`-- --evidence-guards`, 2026-12-18).
- `evidence/staff-ledger-cloud-capture.png`: Finance report with the staff ledger view (Staff -$3,900: Technical $0, Cleaning -$2,400, Security -$1,500, Service $0) after two closed quarters on a hotel tower (`-- --evidence-staff-ledger`, 2026-12-18).
- `evidence/room-details-tank-office-{day,night}.png`, `room-details-tank-apartment-{day,night}.png`, `room-details-neon-bistro-{day,night}.png`, `room-details-neon-snack-bar-{day,night}.png`: wave 5 aquarium tanks (bubbles, fish) and baked-tube neon at 12:00 and 22:00, 1.0x (`-- --evidence-tank --evidence-zoom=3 --evidence-fl=N --evidence-cx=N --evidence-daynight=HH:MM`, add `--evidence-details-debug` for anchor boxes; floor/cx pairs 1/15 office, 4/13 apartment, 2/28 bistro, 3/19 snack bar, 2026-12-18). Tank rects were nudged 1-2 px to sit on the water.
- `evidence/snack-lunch-diners-seated.png`: snack bar at Day 1 12:26 (`-- --evidence-snack-lunch`, 2026-12-18). Honest read: two of four stools are occupied by seated diners (hips on the stool seat, feet near the floor, plausible); one customer stands at the counter with a briefcase and a clerk stands by a table, as expected.
- `evidence/bistro-visitor-ease-v2.png`: bistro forced to variant 2 (blue velvet chairs), paused at Day 1 12:41 the minute the first visitor arrives, 2x zoom (`-- --evidence-visit-shops --evidence-bistro-variant=2 --evidence-bistro-ease`, 2026-12-18). The visitor walks on the floor, no lift. `--evidence-bistro-variant=N` (evidence-only) overwrites the bistro's variant after placement; `--evidence-bistro-ease` stops at the first visitor using the bistro and frames it at 2x; `--evidence-bistro-extra=N` runs N more minutes first.
- `evidence/bistro-visitor-seated-v2.png`: same run with `--evidence-bistro-extra=3` (12:44): the visitor is seated but NOT on a chair (open bug, see report).

- `evidence/clerk-sheets-{snack,bistro,boutique}-close.png`: shop clerks on the per-shop-type clerk sheets (`-- --evidence-shop-staff-close --evidence-clerk-focus=snack|bistro|boutique`, optional `--evidence-clerk-cell=N` forces a standing clerk's cell, e.g. 17 for a serve frame; 2026-12-18).
- `evidence/clerk-serve-snack.png`, `clerk-serve-bistro.png`, `clerk-serve-boutique.png`: shop clerks in the serve pose (cell 17, offering) at 2x zoom, Day 6 12:49 paused (`-- --evidence-shop-staff-close --evidence-clerk-focus=snack|bistro|boutique --evidence-clerk-cell=17`, 2026-12-18). Boutique and snack clerks read well; the bistro clerk overlaps a visitor at the window table (variant placement, polish thread).
