# Playtest 3, web results (qa-tester, 2026-12-18)

Build: web export of origin/main 7709060 served at http://127.0.0.1:8083/ (headless Chromium, SwiftShader, Playwright). Driver: ad-hoc `/tmp/qa3/drive.js` (not committed; same boot sequence as `tools/qa/playtest2_drive.js`, plus tap/drag/hold actions). Evidence: `production/qa/evidence/playtest3/web/` (all PNGs < 500 KB; the ones cited as seen were opened with Read, the rest were opened as part of montages).

Method limits: SwiftShader runs the 9650-person bigtower at about 130 ms/frame, so the sim is throttled and screenshots are sampled coarsely (about 0.25 to 0.6 s real per frame). The "speed" query value is the ladder value (4 = x1, 16 = x4; `assets/data/simulation.json` speeds [0,1,4,8,16]). Move-in was tested on a hand-built tower (floor, stairs, one Office Suite) at 1280x720 desktop only. Touch viewports were only run on bigtower, one frame series each, no building. 800x1280 portrait was covered at screenshot level only.

## Verdicts

| # | Item | 1280x720 | 1024x600 touch | 1180x820 touch | 800x1280 touch |
|---|---|---|---|---|---|
| 1 | Tenants walk in from the street (PR 148) | PASS (see note) | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| 2 | Residents sit only on real furniture, do at-home activities | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| 3 | People on the floor line, lifts max 14 px off floor | PARTIAL: walkers/seated PASS, lift rider FAIL (probable) | PASS (still frame, no riders in view) | PASS (stills) | PASS (stills) |
| 4a | Two-clock pace, ~5 real-minute day at x1 | PASS (estimate) | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| 4b | Speed buttons Pause / x0.25 / x1 / x2 / x4 and labels | PASS | PASS (collapsed control, see note) | PASS (collapsed control) | FAIL (two-row bar, still) |
| 4c | Top bar one slim row on landscape tablets | n/a (one row, ~48 px) | PASS | PASS | FAIL (two rows, plate clipped) |
| 5a | Two workers per office | PASS | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| 5b | Visible lift queues | PASS | PASS | PASS | PASS |
| 5c | Express lift boarding | NOT VERIFIED (Tier III, locked) | - | - | - |
| 5d | Diner overflow standing (PR 144) | NOT VERIFIED | - | - | - |

## Detail and evidence

**1 Move-in walk (desktop PASS).** New tower, floor on level 1, stairs, one Office Suite built at about 07:45 game time. Office stayed empty (population 0). At about 08:10 to 08:16 (25 to 30 game minutes after building, inside the 10 to 30 minute spec) a worker first appears in the ground-floor lobby at the right edge of the screen, walks left along the lobby floor line, climbs the stairs, and by 08:20 sits at the desk chair. The worker never appeared inside the room; no frame shows a pop-in. Caveat: the street end (door or off-screen lobby edge) was outside the framed area, so I saw the walk along the lobby, not the first step on the pavement. Frames: `desktop-movein-walk-lobby-band.png` (walker at right of stairs, then on stairs), `desktop-movein-stairs-seat-zoom.png` (on stairs, then seated), `desktop-two-workers-office.png`.

**2 At-home sitting.** NOT VERIFIED. Bigtower at x4 evening (19:00 to 21:00, `desktop-evening-x4-apartments.png`) shows apartment rooms mostly empty of residents (a few lit rooms); with 9650 people and lift queues overloaded I cannot tell whether residents are away or the at-home activity is missing. No hand-built apartment test was done. Needs a small tower with Living rooms observed in the evening; a native probe would do it better.

**3 Floor line.** Walkers in lobby, office floors and stairs: feet land on the floor line in every frame I cropped (`desktop-lobby-lift-frame-series.png`, `desktop-movein-stairs-seat-zoom.png`); seated workers sit on chairs at desks, no mid-air seats seen. Lift rider: in `desktop-lift-car-zoom.png` (4x crop) a person in a car is drawn well above the car floor (feet about 30 px real above the cabin floor, overlapping the cabin's right edge), which looks like standing on air, beyond the 14 px lift allowance. The car may be mid-travel and the rider drawn at the target floor line, so this is a single-frame finding; needs a native check (see bug 1). Tablet viewports: stills show no off-floor people but no lift riders were in view, so only partial.

**4a Pace.** At x1 on a fresh tower the clock went 07:50 to 08:39 (49 game minutes) over 16 frames spanning roughly 10 s real, about 4.9 min/s, which matches 1440 min / 300 s = 4.8. Estimate from screenshot timing, not a stopwatch day. At x4 (speed=16) the clock ran about four times faster by eye. Movement: walkers cross a lobby cell range in a handful of frames, no sign of the old crawl, but a side-by-side with the old 15x was not done.

**4b Speed buttons.** Desktop 1280x720: `||`, `x0.25`, `x1`, `x2`, `x4` all visible, x1 highlighted by default (`desktop-1280x720-bigtower-x1.png`). 1024x600 and 1180x820 touch: only `||` and one speed button showing the current speed are shown; tapping the speed button cycles x1, x2, x4 (`tablet-1024x600-speed-cycle.png`). Wrap back to x0.25 and Pause toggle were not tapped. Design question for Tsuda: on tablets x0.25 is only reachable by cycling past x4. 800x1280: `||` and `x1` shown, bar is two rows and the right-hand plate (tier or population) is cut off at the canvas edge (`tablet-800x1280-touch-bigtower-x1.png`).

**4c Top bar.** 1024x600 and 1180x820: single row, nothing clipped, about 56 px; date/clock, funds, population (1180x820), T, F visible. 800x1280 is a two-row bar: menu button and `?` on row 2, clock on row 1; same layout issue as playtest 2 bug 2, partly improved (clock and menu button are back) but the plate at the right is clipped.

**5 Others.** Two workers per office: seen on a built Office Suite (two seated, population 2). Lift queues: queue counters ("345+", "8075+"), silhouettes in the shaft and crowds at the ground-floor door are visible at all four sizes. Express lift is Tier III locked in a new tower and the bigtower has none visible, so boarding is NOT VERIFIED. Diner overflow standing: NOT VERIFIED, no restaurant overflow scene framed.

## Bug list

1. **Lift rider drawn above car floor (probable).** Proposed S3 (qa-lead to rule). Repro: `http://127.0.0.1:8083/?perf=bigtower&speed=4`, new tower, wait for lift activity at the ground floor lobby shafts, zoom a car that carries a passenger (frame 05 of the series). Rider's feet sit about 30 px above the cabin floor. Suspected: lift lane lift offset in the lift view/people drawing code (PR 146, "lanes lift at most 14 px"); likely `src/ui/lift_view.gd` or the person draw offset. Evidence `desktop-lift-car-zoom.png`. May be mid-travel; confirm with a native frame dump of a stopped car.
2. **800x1280 touch top bar still two rows and clipped on the right.** Proposed S3. Repro: 800x1280 with touch, start, tap once. Suspected `src/ui/layout_metrics.gd` / top bar collapse order.
3. **Tablet speed control exposes only the current speed.** Proposed S4 or design call: x0.25 and direct speed pick are not available on 1024x600 and 1180x820. Suspected top bar compact mode in `src/ui/hud.gd`.
4. **Evidence coverage gaps** (not bugs): at-home sitting, express lift, diner overflow, tablet move-in, portrait pace.

## Not done / follow-ups

- Move-in walk on the street itself (frame the pavement and the door) and at tablet sizes.
- Hand-built apartment tower, evening observation for item 2 (native probe is more reliable).
- Stopwatch timing of a whole day at x1 once the headless frame rate is not throttled.
- Restaurant at lunch for diner overflow; Tier III unlock for express lift.
- Console shows the known `set_input_as_handled` engine error once per boot (unchanged).
