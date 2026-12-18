# Playtest 4, web results (qa-tester, 2026-12-18) -- PARTIAL, in progress

Build: web export of origin/main 4e5e94c at http://127.0.0.1:8084/ (headless Chromium, SwiftShader). Driver: persistent Playwright session (`/tmp/qa4/srv.js`, not committed). Touch drags use CDP Input.dispatchTouchEvent. Evidence: `production/qa/evidence/playtest4/web/`.

## Item 1 Move tool (PR 164): PASS at 1280x720 mouse, 1024x600 touch, 1180x820 touch
Hand-built tower (floor 1 + one Apartment). Move tool rail button (4-arrow), tap/click room = pick up, status line "Moving Apartment. Tap a spot, then Confirm." (touch) / ghost follows cursor (mouse).
- Invalid spot: red ghost, "Apartment - Needs floor under the whole footprint.", Confirm greyed (touch).
- Valid spot: green ghost, "Cost $0", then Confirm / click: "Moved Apartment.", funds unchanged, room redrawn at new spot.
- Cancel: Esc (mouse) and Cancel button (touch) restores room in place, status "Cancelled."
Not tried: Sky Garden slide, lift fixed, Undo of a move.

## Item 2 Inspect pop-up (PR 171) and Tower report complaint links
Tested on `?perf=bigtower` (9650 people), because a hand-built tower has no rated rooms and so no complaints.
- Inspect pop-up, tap/click a room: opens at the top right under the top bar (1280x720: x 890-1205; 1024x600 touch: x 650-950; 1180x820 touch: x 790-1105), titled with the room ("Office Suite", "Floor N | 9 m x 1 floor"), cards for Business/employees, Happiness (bar + label), Complaints (when rated), Occupancy/stress/upkeep/rent, Problems and advice, Details button, X close. Readable at all three sizes, no clipping of text. PASS 1280x720, PASS 1024x600, PASS 1180x820. Evidence: `d1280-inspect.jpg`, `base-9106.jpg`, `t1180-complaint-click3.jpg`.
- Cosmetic: for an unrated room the Happiness card is followed by an empty slim rounded strip (blank card, probably the Complaints card with no content) and at 1280x720 the pop-up is tall with a large empty gap above Details. S4.
- Tower report "Why tenants are unhappy": at 1180x820 (Day 5, rated) it lists "!! Long waits 346 rooms (floors 2-87)", "!!! Tenants cannot reach where they are going 334 rooms", "!! Crowded corridors and stairs 12 rooms (floors 5-29)", each with a "Wants:" line; headlines underlined as links. CLICK: mouse click on "Long waits" jumped the view to floor 2 and opened that room's pop-up (Office Suite, Floor 2, Complaints card lists the same two complaints) - PASS (`t1180-complaint-click3.jpg`). Touch tap on "Crowded corridors and stairs" jumped to floor 5 and opened that Office Suite's pop-up listing "Long waits" and "Crowded corridors and stairs" - PASS (`t1180-complaint-touch2.jpg`). 1180x820 verdict: PASS with the issues below.
- Issues: (a) the first touch tap and the first mouse click on a link after switching input mode did nothing (tap at 520,347; click 520,347; third attempt worked). May be the first event after an input-mode switch being eaten rather than a link problem; NOT root-caused. (b) The report stays open after the jump and covers the middle of the screen, so on a tablet the destination room is hidden behind the report and the pop-up (jump target not visible until Close). S3 design/UX. Suspected `src/ui/hud.gd` `_on_report_meta` -> `focus_facility` (should probably close the report or offset the view). (c) The "Tower report" title is hidden by the perf overlay only in the `?perf=` build (not a player bug).
- 1280x720 and 1024x600: report opens, shows "Why tenants are unhappy: No rooms rated yet." at Day 2 (before the first rating); click on a complaint link not tried there yet (see below if updated).

## Item 2 addendum
Complaint-link click at 1280x720 and 1024x600: NOT VERIFIED (those sessions stayed at "No rooms rated yet" through Day 2; only the 1180x820 session reached Day 5 with ratings). Pop-up only (not complaint click) PASS at those sizes.

## Item 3 Room details (PRs 163/168/172/178), Options switch, apartment TVs
- Options > Display > "Room details" row (On/Off, help text "Animated wall clocks, changing screens, steam, status lights and neon signs inside rooms. Turn off to save battery on tablets."), changed-dot shown when off. Toggle on screen: PASS 1280x720 (`d1280-options-display.jpg`, `d1280-details-off-opt.jpg`). Switching Off live changes the rooms: the dark animated screens become static bright-blue monitors with a plain clock (`d1280-details-off.jpg` vs `d1280-inspect.jpg`) - PASS at 1280x720 (judged by eye, no pixel diff). 1024x600 and 1180x820: NOT VERIFIED (Options not opened on touch).
- PERSISTENCE AFTER RELOAD: FAIL/INCONCLUSIVE at 1280x720. After toggling Off (and Show FPS On, with 4 s wait), `page.reload`, main menu > Options > Display showed Room details On and Show FPS Off (`d1280-reload-options.jpg`, `d1280-reload-options2.jpg`). Because Show FPS also did not persist, this is most likely a harness limit (headless Chromium / IndexedDB user:// not flushed or not shared) rather than a Room-details bug; the second attempt's taps were blind. NOT VERIFIED that it persists. Needs a check in a real browser or a native run reading the settings file.
- Room details visible: wall clocks with hands at several rooms, monitors, status lights on bigtower at 1280/1024/1180 (`t1180-top.jpg` shows a zoomed office with clock and dark monitors; `t1024-apts2.jpg`). Apartment TVs: wall TV visible in the top apartment row at 1280x720 (`base-9105.jpg`, two flat dark screens on the living-room walls). Not seen switched on, and not seen at tablet sizes (the apartment rows in view at 1024 had bunk/guitar studios without a TV). Verdict: PASS (clocks/monitors) 1280, 1024, 1180; apartment TVs PASS 1280 (dark only), NOT VERIFIED on tablets and not seen lit in the evening.

## Item 4 Finance report staff block and guards (PR 174)
"Staff cost now, per quarter $0" with Technical (no office yet) / Cleaning / Security / Service (no desks yet) rows, all readable, nothing clipped. PASS 1024x600 (`t1024-finance.jpg`; Close button just fits above the build bar), PASS 1180x820 (`t1180-finance.jpg`; also shows the full Income/Costs/Net block and chart). 1280x720: NOT VERIFIED. Guards with real staff cost (non-zero security/cleaning) NOT VERIFIED: bigtower has none.

## Item 5 Top bar / build bar at tablet sizes
1024x600 and 1180x820: single slim row (~56 px): menu, ?, date/clock, pause, one speed button (x4/x1 cycling), Lift overlay, funds, population, rating plate, T, F. Nothing clipped. Build bar one row, category icons only (tier-locked icons labelled "Tier II/III"), status text. PASS both. 1280x720: PASS (full row, Pause, x0.25, x1, x2, x4; category names shown). Speed control: tablets show only the current speed (known from playtest 3, bug 3). Note: after a real mouse event on a touch session the bar switched to the desktop layout (full speed row) and back on touch (input-mode switch) - works.

## Item 6 New office and shop variants (PRs 166, 177)
Offices: at least six clearly different office room layouts in view at once (rocket/startup, analytics with wall screen, drafting-table, corner library office, skyline-window, conference/classroom rows, locker rooms): PASS, distinct, 1280x720 / 1024x600 (`base-9105.jpg`, `t1024-apts2.jpg`). Shops: only the lobby coffee/pastry shop front and a bakery corner were seen; Food and Shops variants were not built or browsed: NOT VERIFIED at all sizes. 1180x820 office variants PASS (`t1180-ruler70.jpg` at low zoom, varied rooms).

## Bug list (round 3 web)
1. S3 Tower report complaint jump leaves the report open, covering the jumped-to room (tablet). Repro: bigtower, 1180x820 touch, Day 5, T, tap "Long waits" -> view jumps and pop-up opens, report still over centre of screen. Suspected `src/ui/hud.gd` `_on_report_meta` -> `focus_facility`.
2. S4 First tap/click on a complaint link after an input-mode switch did nothing (twice); third attempt worked. Possibly first event swallowed by mode switch. `src/ui/hud.gd` / input mode handling. Not root-caused.
3. S4 Pop-up for unrated room shows an empty slim card below Happiness; at 1280x720 big gap above Details. `src/ui/inspect_card.gd`.
4. Observation (qa-lead to rule): bigtower population fell 9650 -> 1530 between Day 4 and Day 5 at x4 in the 1180 session (quarters settled), many upper floors show empty rooms. Possibly intended move-outs from unhappiness; not investigated.
5. Settings persistence after reload NOT VERIFIED (see item 3), likely harness.

Evidence: all in `production/qa/evidence/playtest4/web/` (jpg, < 500 KB, all opened with Read). Server drivers for 9105/9106 are left running (my processes).
