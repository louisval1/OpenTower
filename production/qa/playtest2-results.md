# Playtest 2 results (qa-tester, 2026-12-18)

Build under test: local web export of main 27664c0, served at http://127.0.0.1:8080/ (headless Chromium, SwiftShader). Not the live site. No native Godot fallback was run. Evidence: `production/qa/evidence/playtest2/` (every PNG cited below was opened with Read). Driver fixes made in `tools/qa/playtest2_drive.js` (per-tab x list, per-size pixel overrides, touch wake tap, close-test on Work, plain-2 key probe); calibration in `tools/qa/cal.json` (also /tmp/cal3.json). Nothing committed, no game code touched.

Method limits: new empty tower for the UI items; `?perf=bigtower&speed=3` (100 floors) for art items. Mid-slide frames (120 ms after tap) always showed the settled state, so slide motion is NOT VERIFIED everywhere. Touch layout only switches on after the first touch event, so all touch runs now send a wake tap first (the first touch batch was captured in desktop layout and is superseded). The 800x1280 and 1180x820 build-bar taps used tab positions measured with all tabs collapsed; once a tab opens it expands and shifts the rest, so later taps in those runs missed (driver limit, not a verdict on the game).

## Results

| Item | Size | Verdict | Evidence | Notes |
|---|---|---|---|---|
| 1a Characters visible | bigtower 1280x720 | PASS (lead sign-off pending) | bigtower/10-world-start-view-1280x720.png, bigtower/15-world-first-floors-1280x720.png | Painted character art, not placeholders, seated at desks and queueing at lifts. Far zoom 0.25x not captured. |
| 1b Animation set | native editor build 1280x720 (+ bigtower web) | PARTIAL PASS: walk, stair-climb, sit-and-type, seated eating seen; wait/queue and frame-to-frame cycling NOT VERIFIED | native/anim-a-1280x720-editor.png, native/people-a-1280x720-editor.png, native/poses-a-1280x720-editor.png, native/food-1280x720-editor.png, native/food-1305-1280x720-editor.png (editor build, lavapipe, not the web build) | Walkers in stride on floors, a crowd climbing stairs, office workers seated at desks, snack-bar customers seated on stools and a sofa holding cups. Poses frame shows crowded stairs with angry icons (log: 2-3 QUEUING per tint) but no figure clearly standing in a queue pose. Cycle frames not diffed, so animation advancing is not proven. Lead sign-off pending.
| 1c Seating (office) | bigtower | PASS (lead sign-off pending) | bigtower/10-world-start-view-1280x720.png | Office workers sit on chairs at desks, no stacking seen in this view. |
| 1c Seating (snack bar, bistro) | native editor build 1280x720 | snack bar and juice bar PASS (lead sign-off pending); bistro NOT VERIFIED | native/food-1280x720-editor.png (12:50), native/food-1305-1280x720-editor.png (13:05), native/food-1245-1280x720-editor.png, native/food-right-1280x720-editor.png | Customers sit on stools and a sofa, one per seat, none stacked, at the bakery and juice bar. Bistros had only walkers crossing and no seated diner at 12:45, 12:50 or 13:05, so bistro seating is not shown. `--evidence-food-right` frames empty sky (see bug 9), so it could not be used. Editor build, not web.
| 2 Pace / lifts | - | BLOCKED | - | Until claude/realtime-pace merges. Branch not touched. |
| 3 Lobby | 1280x720, touch sizes | PASS (lead sign-off pending) | 12-world-street-lobby-1280x720.png, 50-attention-default-folded-1280x720.png, 00-touchcal-1180x820-touch.png | Continuous lobby run with varied signs, art, desk, bench, revolving door; sky and skyline outside. Art panels differ per size. No seams seen. |
| 4 Offices | bigtower 1280x720 | PASS (lead sign-off pending) | bigtower/10-world-start-view-1280x720.png | Cubicles, screens, coffee machine, varied rooms, no overlap. "Not packed" is a density judgement; floor space is clear but rooms are decor-heavy. 8 variants not counted. |
| 5 Attention fold | 1280x720 | PASS | 50-attention-default-folded, 51-attention-unfolded, 52-attention-refolded-by-chevron (-1280x720.png) | Folded by default, dock opens with "<" chevron, chevron refolds. 53: Esc opens the Pause menu (no log was open), layout intact. |
| 5 | 1024x600 touch | PASS | 51-attention-unfolded-1024x600-touch.png, 52-...-1024x600-touch.png | Open and chevron refold both work by tap. |
| 5 | 1180x820 touch | PASS (unfold), refold PASS | 51/52-...-1180x820-touch.png | 52 shows folded again. |
| 5 | 800x1280 touch | FAIL (probable) | 51-attention-unfolded-800x1280-touch.png | Tapping the folded icon at (108,135) does not open the dock; 51 is identical to 50. This is the plan's forced-fold edge case. One run only. |
| 6 Build bar | 1280x720 | PASS (slide PASS, web build) | 60-tabs-closed, 62-tab-work-open, 62b-work-active-before-close, 63-tray-closing-midslide, 64-tray-closed-after-tap (-1280x720.png) | Eight tabs (Structure, Work, Living, Food and Shops, Transport, Hotel, Services, Visitors). Tap opens tray with cards, tapping active tab closes it. Strip about 56 px high. Tray plus strip well under 30%. | Slide motion (web, CDP screencast about 45 ms cadence, tap at 0 ms): open shows a small tray at +25 ms, nearly full at +91 ms, settled by about +139 ms; close mirrors it (full at -22 ms, partly sunk at +25 ms, gone by about +120 ms). Intermediate frames exist, so it animates (about 0.12 s) and is not an instant pop: slide/tray-open-frames-montage-1280x720-web.png, slide/tray-close-frames-montage-1280x720-web.png (Work tab, 1280x720 only; touch sizes not run).
| 6 Double tap | 1280x720 | PASS (assumed end state closed) | 65-doubletap-0/1/2-settled-1280x720.png | Three repeats all end with tray closed, no half-open tray. White focus outline stays on the Work tab (cosmetic, see bug 4). Expected behaviour still unconfirmed with Tsuda. |
| 6 Double tap | 1024x600 touch | PASS (assumed) | 65-doubletap-1-settled-1024x600-touch.png | Closed, focus outline on Work. |
| 6 Hotkey Shift+2 | 1280x720 | NOT VERIFIED | 66-hotkey-shift2-open-1280x720.png | Tray did not open. Plain "2" sets speed 3x (66b-plain-2). Could be Playwright key mapping; unconfirmed. |
| 6 Build bar | 800x1280 touch | PARTIAL | 62-tab-structure-open-800x1280-touch.png | Single tap on Structure opens the tray, tray inside the canvas. Other tabs NOT VERIFIED (driver taps missed). |
| 6 Build bar | 1180x820 touch | NOT VERIFIED | 62-tab-work-open-1180x820-touch.png | Driver taps missed, no tray opened. |
| 6 Build bar | 1024x600 touch | PASS | 62-tab-work-open-1024x600-touch.png (first batch, desktop-layout-then-touch) and 65-doubletap-1-settled-1024x600-touch.png | Tap opens Work tray, tray fused above strip. |
| 7 Top bar | 1280x720 | PASS | 70-topbar-full-1280x720.png, 71-topbar-crop-1280x720.png | Bar about 48 px. Left: menu, ?. Centre cluster (date, speed, Lift overlay) centred on 640. Right: funds, population, tier, T, F hugging the edge. No clipping. Gap between "?" and date is about 29% of width (over the 25% guide, borderline). |
| 7 | 1024x600 touch | FAIL (minor) | 70-topbar-full-1024x600-touch.png (touchcal frame 00-touchcal-1024x600-touch.png is the awake layout) | One row, nothing clipped, bar fits the canvas. Centre cluster centre is at x about 426 vs midline 512 (8% off, limit 3%). |
| 7 | 1180x820 touch | PASS (minor offset) | 00-touchcal-1180x820-touch.png | Centre cluster about 4.6% left of midline, slightly over 3%. |
| 7 | 800x1280 touch | FAIL | 00-touchcal-800x1280-touch.png | Two rows. Date/clock, population, tier plate and the menu button are gone; only speed keys, funds, ?, Lift overlay, T, F remain. Pause menu is reachable only by Esc. |
| 8 Touch sizes | 1024x600 | PASS (tab height about 48 by eye) | 00-touchcal-1024x600-touch.png | Top bar and strip inside canvas, no cut. Not pixel-measured. |
| 8 | 800x1280 | FAIL | 00-touchcal-800x1280-touch.png | Tab buttons about 40 px tall (under 48). Bugs 1 to 3. |
| 8 | 1180x820 | FAIL (probable) | 00-touchcal-1180x820-touch.png | Tab buttons about 45 px tall by eye; measure to confirm. |

## Bug list (severities proposed; S1/S2 for qa-lead to rule)

1. **Attention icon does not open the dock at 800x1280 touch.** Proposed S2. Repro: serve web build, open at 800x1280 with touch, start new tower, tap the folded "0" icon at about (108,135). Dock stays folded (51 identical to 50). Compare 1024x600 and 1180x820 where it opens. Suspected: `src/ui/hud.gd` attention dock fold or forced-fold logic (rect under 200 virtual px), or icon hit rect when forced folded. Evidence 51-attention-unfolded-800x1280-touch.png.
2. **800x1280 touch top bar drops the menu button, date/clock, population and tier plate.** Proposed S2 (no on-screen path to the pause menu, no clock). Repro: open at 800x1280 touch, tap once, look at the bar. Suspected: `src/ui/top_bar.gd` or `src/ui/layout_metrics.gd` collapse order (spec design/ui/topbar-buildbar-redesign.md 2.4 says brand, date compress, tier name drops; menu and date should not vanish). Evidence 00-touchcal-800x1280-touch.png.
3. **Touch targets under 48 px on build-strip tabs at 800x1280 (about 40 px) and 1180x820 (about 45 px).** Proposed S3. Repro: open at those sizes with touch, measure tab buttons in the PNG (not pixel-measured, visual estimate). Suspected: `src/ui/layout_metrics.gd` STRIP_H and tab size scaling with the stretch factor.
4. **Stray "Nothing here." label in the build strip in touch mode.** Proposed S4. Repro: touch layout (any size), no tab active: grey text right of the tabs (00-touchcal-*-touch.png). Suspected: tray empty-state label in `src/ui/hud.gd` or build tray, shown while closed.
5. **Touch top-bar centre cluster not centred at 1024x600 (8% left of midline) and 1180x820 (about 4.6%).** Proposed S4. Spec limit 3%. Suspected: `src/ui/top_bar.gd` zone layout.
6. **Tab keeps a white focus outline after tap (desktop and touch), e.g. Work after double tap.** Proposed S4. Evidence 65-doubletap-0-settled-1280x720.png. Suspected: focus not released after the pressed handler in `src/ui/hud.gd` (`_on_tab_pressed`).
7. **Possible: Shift+2 does not open Work.** Unconfirmed, Playwright key mapping may be the cause; recheck on a real keyboard before filing. Plain "2" changes game speed to 3x.
9. **`--evidence-food-right` frames empty sky.** Proposed S4 (evidence flag, `src/main.gd` ~line 403: camera x offset 78 cells is past the right edge of the food tower, which is about 70 cells wide). Evidence native/food-right-1280x720-editor.png. Fix: smaller offset.
8. **Touch tab hit positions shift when a tab opens (active tab expands with a label).** Not a game bug, a driver limit: scripted tab taps in touch mode must be computed per open state.

Other observations: bigtower runs at about 130 ms per frame in SwiftShader with a "681+" crowd at one lift (frame 15), expected for the perf scenario. Console shows `set_input_as_handled` "!is_inside_tree()" engine error once at start of each run (nonfatal, possible minor bug in `src/` input handler; not triaged). Item 2 not looked at.

## Not done / follow-ups

- Done 2026-12-18 (native editor build and web screencast, see rows 1b, 1c, 6). Still open: bistro seated diners, queue/wait pose, animation cycle diff, slide motion at touch sizes.
- Re-run 800x1180 build bar after making the driver recompute tab x after each open.
- Open questions in plan section 8 (double tap expected state, sign-off owner) remain open.

## After fix (2026-12-18, fresh web export of PR 135 branch, served on 127.0.0.1:8081)

Sizes 1024x600, 800x1280, 1180x820, `--touch`, steps attention, buildbar, topbar. Evidence: `production/qa/evidence/playtest2/after-fix/` (subset kept: 50, 51, 60, 62-tab-work-open, 65-doubletap-0, 70, 71 per size). All judgements are visual, read from the PNGs; no pixel measurement.

Note: in every size, shots taken before the first tap (50, 60, 70) show the desktop layout (1x/3x/10x, FUNDS plate, "Nothing here."); the touch layout (two-row top bar, tall tabs) only appears after the first tap (51, 62, 65). Judged on the touch-layout shots unless stated.

| Item | Result | Notes |
|---|---|---|
| Attention icon opens at 800x1280 | NOT VERIFIED | 51 vs 50 shows no visible expansion at any of the three sizes; icon is a bare "0" (count 0), so there may be nothing to show. Needs a state with attention items or a pixel diff of the dock rect. Previous "opens at 1024x600/1180x820" claim is not reproduced either. |
| Menu button and clock visible at 800x1280 | PASS | Touch layout (51, 62, 65): menu button top-left, "Day 1 08:40", speed buttons, funds, tier plate all present. Pre-touch desktop layout (50, 70) also shows them. Population/tier name not separately checked. |
| Tab height >= 48 screen px | NOT VERIFIED (borderline) | Touch layout: about 48 px at 800x1280 and about 47-48 px at 1180x820 and 1024x600, by eye from the PNG. Needs a pixel measurement; pre-touch desktop layout at 800x1280 is about 40 px. |
| No stray "Nothing here." | FAIL | Still shown right of the tabs: after tapping an empty tab/closing the tray at 800x1280 and 1180x820 (65), and in the pre-touch layout at all sizes (50, 70). Not shown with Work open (62). |
| Centre cluster centred | FAIL | Speed-button cluster centre is right of the midline: about 4.6% at 800x1280, 4.2% at 1024x600, 3.6% at 1180x820 (spec limit 3%). Estimated from the PNGs. |
| No focus outline after tap | NOT VERIFIED | 65 (1180x820) tab 3 is drawn lighter with a thin light border after the tap and tray close; could be a focus outline or a hover/pressed style. Not distinguishable without a close crop. |

New findings:
- B-new-1 (proposed S3): touch layout is not applied until the first tap; the first frame at 800x1280/1024x600 shows desktop layout (40 px tabs, "Nothing here."). Suspect touch detection in `src/ui/layout_metrics.gd` / `hud.gd` keyed to the first InputEventScreenTouch rather than the emulated touch capability. May be a driver artifact (Playwright touch emulation). Unconfirmed.
- Build tree note: `tests/unit/ui/touch_qa_fixes_test.gd.uid` is untracked after the import (not touched by me).

## Pace and lifts (main fd37bb4)

Item 2 (plan section 4). Web export of fd37bb4 on port 8082, `?perf=bigtower&speed=1` (Day 1 08:30 start, 9650 people, SwiftShader about 80 ms/frame; sim is delta-driven so pace is unaffected). Native headless sim probe `tools/qa/pace_probe.gd` (real config, 10-floor office tower, one 11-stop lift, clock stepped with `advance(1/60)` at speed 1; run `godot --headless --path . -s tools/qa/pace_probe.gd`). Trace: `production/qa/evidence/playtest2/pace/pace-probe-sim-trace.txt`. Screenshots: same folder (`pace-lift-shaft-1x-sheet1/2-web.png`, 8 web frames each about 1.45 s apart, shaft crop; `pace-bigtower-1x-offices-web.png`). The rt-lift-travel-1..3 images of the implementer are over 500 KB and were not re-used. Full-size per-person web frames were not taken: the 9650-person crowd cannot be followed by eye, and a small built tower cannot be built from the web driver, so (a) is judged from sim numbers, not frames.

| Check | Result | Evidence |
|---|---|---|
| Clock ladder 1x/5x/20x/60x/240x | PASS (config) | probe prints speeds [0, 1, 5, 20, 60, 240]; web top bar shows 1x 5x 20x 60x 240x. Not timed at 5x+ on screen. |
| Walk pace 75 cells per game minute | PASS | person 23 street leg: x 128.0 -> 115.5 -> 103.0 in 10 s steps = 1.25 cells/s = 75/min. 1 s step 1.25 cells (about one third of a body width). No jump in normal walking. |
| a) street -> lobby -> lift -> destination | PARTIAL | Followed in sim: appears at x=128 (8 cells off lot, spec), walks in, LIFT_WAIT at lift x=60 for 40 s, boards, car carries them 2 floors in 5 s, alights, walks 58.7 -> 43.5 on floor 2 at 1.25 cells/s, reaches desk (USING) ~t=841. Continuous except bugs B1 and B2. Not verified by consecutive screenshots of one figure. Stairs path not followed. |
| b) lift travels shaft, no teleport | PASS | Web sheets: cab at a different height every frame, continuous. Sim: floor_pos 0.0, 0.4, 0.8, 1.2, 1.6, 2.0 at 1 s samples; `LiftView` interpolates with `sub_fraction()`. |
| b) time per floor about 2.5 s | PASS | car log: 0->2 in 5 s (765-770), 2->3 in 3 s (tick-rounded, 2.5), 0->5 in 13 s, 3->10 in 18 s (7 x 2.5 = 17.5). Express 0.8 s/floor not tested. |
| b) doors about 4 s | PASS | door opening 4 s (689->693, 721->725), closing 4 s (704->708, 761->765); loading between is variable (1-11 s). |
| c) sit status and desk counts | NOT VERIFIED (observed) | `PersonView` has no seated flag, only state USING. In `pace-bigtower-1x-offices-web.png` office workers read as seated in chairs at desks (the implementer's "workers stand" note not reproduced in that frame); per-room desks are visibly 4-6 against fewer occupants. Counts not measured; known gap stays open. |
| 5x / 240x same trip, interpolated lifts | NOT VERIFIED | not run. |

### Bugs (proposed, severity for qa-lead to confirm)

- **B1 (proposed S2, all moving figures): once per game minute every figure snaps back one minute for about one tick.** `SimClock.time_minutes()` (`src/sim/sim_clock.gd` line 83-84) treats `ticks_done == ticks_per_minute` as `td = 0` with the same `minute`, so on the last tick of each minute the render time falls a whole minute behind. Probe, person 23, lift wait: frames 719 s LIFT_WAIT x=60, 720.0 s WALKING x=120.5 (street edge, drifting left 1.25 cells/s), 721 s LIFT_WAIT x=60 again; again at 780 s (walker on floor 2 x 53.7 -> LIFT_WAIT x=60 floor 0 -> x 51.2). At 1x it lasts about 1 s (60 frames), once a minute, for everyone in transit; at faster speeds it is shorter but the same size jump. Likely the cause of "jumps" the playtest will notice. Not captured as a screenshot (visible only as a one second blink); trace has per-frame rows (`F` lines when re-run with the probe).
- **B2 (proposed S3): arrivals stand at the street edge up to a minute before walking.** Same person: visible at x=128 from 601 s to ~654 s (53 s) before moving, then walks. Departure offset (sub-minute jitter) is applied to the walk but the figure is already in `people_views()` from the start of the minute. Should be hidden (or OFFSITE) until its offset elapses.
- **B3 (observation, S4): the probe's follow of one person took 4+ minutes of game time at the lift** (40 s queue plus 11 s of loading) with only 1 car for 10 floors; expected for the test tower, not a defect.
- Known gaps unchanged: office art draws 4-6 desks for 3 workers (not measured here); web run shows the `set_input_as_handled` "!is_inside_tree()" error once at start.

Verdict item 2: **PARTIAL.** Lift timing and walking speed PASS in numbers; lift motion PASS visually; per-figure continuity FAIL because of B1; street approach pop-in/standing B2 FAIL; stairs, 5x/240x and express NOT VERIFIED.
