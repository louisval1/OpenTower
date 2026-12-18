# Playtest 2 verification plan (Tsuda playtest-1 fixes)

Author: qa-lead, 2026-12-18. Status: PREPARED, nothing executed. Executor: qa-tester.
Evidence folder: `production/qa/evidence/playtest2/` (created by the script; screenshots are named `<step>-<WxH>[-touch].png`).
Driver: `tools/qa/playtest2_drive.js` (Playwright, headless Chromium, no tracing).
Governing rules: `.claude/docs/coding-standards.md` (a retained screenshot is required for every Visual/Feel and UI item; a parse check is not a run), `.claude/docs/run-and-observe.md`.

## 0. Preconditions and known limits

1. **The live site is not reachable from the planning container.** `https://louisval1.github.io/OpenTower/` returned HTTP 403 from the agent proxy (host not allowed). The qa-tester needs that host allowed, or must serve the CI `build/web/` artifact locally (`python3 -m http.server -d build/web 8080`, pass `--url http://127.0.0.1:8080/`). Until one of those works, every item below is NOT VERIFIED.
2. **The web UI is a Godot canvas: there is no DOM to select.** Everything is keyboard or coordinate input. The only web-reachable state hooks are the page query (`?perf=bigtower&speed=N`, read by `Main._web_query`) and the menu hotkeys (N new tower, Enter Continue). The `--evidence-*` flags exist only for native Godot launches (section 7 fallback).
3. **Coordinates are defaults, not facts.** `DEFAULT_CAL` in the script is derived from `src/ui/layout_metrics.gd` and `src/ui/hud.gd`; tab pitch and the attention icon position were not measured. Run the `grid` step first and write a `cal.json` (keys as in `DEFAULT_CAL`, virtual px at 1280x720 base).
4. **Branch status differs from the brief.** `main` already contains R1 (tick engine, #129) and R2 (lift fixed-point motion, 2.5 s/floor, #133). `origin/claude/realtime-pace` and `claude/realtime-r3` are separate and carry the rest (R3 clock ladder, R4 walking and street approach, and later). Item 2 is therefore split in section 4. The branch was not touched.
5. WebGL in headless Chromium needs SwiftShader flags (set in the script). Expect 1 to 3 minutes to boot and low frame rates; waits in the script are generous. If frames are blank, raise `--boot-timeout` and the sleeps before judging.
6. Build identity: record the commit the site was built from (CI "CI and web playtest build" run on main, and the menu footer build label) in the results table. The site may lag main.

## 1. One-time setup

```bash
cd /home/user/OpenTower
U=https://louisval1.github.io/OpenTower/          # or http://127.0.0.1:8080/ for a local build/web
D="node tools/qa/playtest2_drive.js --url $U"
$D --step boot                                    # smoke: menu renders (retain 00-boot-menu)
$D --step grid --size 1280x720                    # read tab x positions and the attention icon off the grid
# write cal.json only for values that differ, e.g. {"tab_first_x":72,"tab_pitch":121}
```

Optional persistent tower (saves in the browser profile's IndexedDB, so later runs can use `--start continue`):
play once by hand or with `--start new --step start-save --profile /tmp/ot-profile`; a larger tower for items 1, 3, 4 needs to be built interactively (no scripted build macro exists; do not guess click coordinates for placement). Alternative with no manual build: `--query "?perf=bigtower&speed=3"` loads a 100-floor tower (many offices and occupants; useful for animation and seating, not for judging "not packed", which is a density question).

## 2. Items 1, 3, 4: art (Visual/Feel, BLOCKING screenshot plus lead sign-off)

Run: `$D --step world --size 1280x720 [--query "?perf=bigtower&speed=3"] [--start continue --profile /tmp/ot-profile]`
Produces `10`..`16-world-*`. Review each PNG with Read; a still cannot show timing, so animation is judged by comparing `16-world-anim-0/1/2` (same camera, 2 s apart) for different poses of the same figure.

| Item | Pass criteria (observable) | Fail examples |
|---|---|---|
| 1a Characters visible | Figures drawn with the new character art (not coloured blocks or capsules) at zoom 1 and 2, and at far zoom (0.25x) when the crowd is not large (`a5ca3c5`) | Missing sprites, placeholder rectangles |
| 1b Animation set | Across the frame series, observe walk, wait (idle), sit-and-type (office), eat (snack bar / bistro) poses; each of the four seen at least once; walkers show leg change between frames | A figure frozen in one pose while moving; wrong pose for the activity |
| 1c Seating | Office workers aligned to the chair anchor (feet/hips on the chair, not floating or overlapping the desk); snack bar and bistro diners on stools/chairs, facing the counter or table (`2886aad`, `4cbaa55`), no two on the same seat | Standing in the chair, two figures stacked on one seat, facing away |
| 3 Lobby | Ground floor reads as one continuous lobby run (no repeated tile seam or gaps), with signs, ads and varied art panels (AR-016, `512503b`); street/sky visible outside | Visible seams, the same sign tiled every cell, empty grey cells |
| 4 Offices | Corporate look: cubicles, screens, coffee machines present; rooms not packed (clear floor space, no overlapping furniture or figures standing in furniture) (AR-017, `2069dff`); 8 variants visible across neighbouring rooms | Identical rooms, furniture overlap, crowded walls |

Reference captures for comparison: `production/qa/evidence/glossy-lobby-run*.png`, `glossy-offices-day.png`, `glossy-poses-fixed.png`, `glossy-people-variety.png`. Sign-off line needed from the art director / creative director for items 1, 3, 4 (Visual/Feel is BLOCKING).

Seating specifically: capture the food floors. On web, build or load a tower with a snack bar and a bistro, run to lunch (about 12:30). Native fallback gives this deterministically: section 7 (`--evidence-food`, `--evidence-food-right`).

## 3. Items 5, 6, 7 and 8: UI (BLOCKING, retained screenshot of each screen touched)

Run each at the base size and then the touch sizes (item 8). Touch runs add `--touch` (sets `hasTouch`, so Godot's web touch detection, `navigator.maxTouchPoints`, switches to touch mode; taps use `page.touchscreen`).

```bash
for S in 1280x720; do
  $D --step attention --size $S; $D --step buildbar --size $S; $D --step topbar --size $S
done
for S in 1024x600 800x1280 1180x820; do
  $D --step attention --size $S --touch; $D --step buildbar --size $S --touch; $D --step topbar --size $S --touch
done
```
Note: re-running one step reboots the game each time (roughly 1 to 3 minutes each); that is by design so each capture starts from a known state.

### Item 5: Attention log folds away

Frames: `50` default, `51` unfolded, `52` after chevron, `53` after Esc.
- Pass: `50` shows only the small icon (with an unread badge "!N" if a problem arrived) at top-left under the top bar; `51` shows the dock with a header chevron "<" (tooltip "Fold Attention"); `52` shows the dock folded again by tapping the chevron; icon returns to the folded position; `53` Esc closes the Events log if open and does not break the layout.
- Pass also requires: folded by default on every platform (`5b654e9`), chevron hit box at least 48 px on touch, dock does not overlap the tool rail, floor ruler, minimap or top bar at any size.
- Edge: at widths where the layout forces fold (rect under 200 virtual px), the icon must still open the log. Watch 800x1280.

### Item 6: Bottom build bar

Frames `60` to `67`.
- Pass: strip shows category tabs only (Structure, Work, Living, Food and Shops, Transport, Hotel, Services); strip height about 56 virtual px (about 8% of height at 720); tab tap slides the tray up (`61` mid-slide shows partial height, `62` settled with cards and active tab fused to the tray); tapping the active tab again slides it down (`63` mid-slide, `64` closed); switching tabs while open crossfades without closing.
- Tray plus strip is at most 30% of viewport height (`LayoutMetrics.TRAY_CAP`) and the tray never hides the world input (world still pannable while closed).
- **Double tap (`65-doubletap-*`)**: two taps about 90 ms apart on one tab. Assumed expected end state: tray closed (opened by tap 1, closed by tap 2), no half-open tray, no stuck tab highlight, no duplicate or clipped cards; the same on three repetitions. This assumption comes from the tab rule in `src/ui/hud.gd` (`_on_tab_pressed`: the active tab again closes); if Tsuda meant a different behaviour, ask the game designer before failing. Open question, see section 8.
- `66` Shift+2 shows Work and never closes it; `67` Esc closes the tray.
- Mid-slide frames depend on timing (120 ms after the tap) and Reduce motion off; record the sleep used if a frame is missed. Slide smoothness itself is a Feel judgement for the human lead; stills only prove start, mid and end states.

### Item 7: Top bar

Frames `70-topbar-full`, `71-topbar-crop`.
- Pass: bar height about 48 virtual px desktop, 56 touch (spec `design/ui/topbar-buildbar-redesign.md` 2.1), one row at 1024 wide and up; three zones: LEFT (menu, OpenTower brand, help) hugging the left edge, CENTRE (date, speed group, lift overlay button) centred on the screen midline (centre within about 3% of the middle), RIGHT (funds, population, tier, Tower report, Finance report) hugging the right edge; no large empty run longer than about 25% of the width; nothing clipped or overlapping (the earlier Finance clipping at 1280 is the known regression to look for, see `evidence/ui-hud-help.png`).
- Narrow widths follow the collapse order in spec 2.4 (brand hides first, then date compresses, tier name drops). Brand hidden at 1024 is acceptable; clipping is not.
- Funds plate never hidden; speed group keeps four keys.

### Item 8: Touch and tablet sizes

Sizes 1024x600, 800x1280 (portrait, near `COMPACT_W` 600 logic: not compact, but tight), 1180x820. For each size and each of items 5, 6, 7:
- Touch targets measure at least 48 screen px (read from the PNG; at 1024x600 the stretch scale is 0.83, so 56 virtual px is still above 48).
- Taps work (no hover-dependent state), tabs open the tray with a single tap, chevron works.
- The UI stays inside the canvas (no top bar cut at the edge: the earlier `ui-facility-inspector-1024x600.png` note says the top bar was cut by the stretch; check it is fixed).
- Portrait 800x1280: virtual viewport expands vertically (aspect "expand"); strip stays at the bottom edge, top bar at the top.

## 4. Item 2: pace, walking, lifts (BLOCKED until merge)

Status: **BLOCKED-until-merge for walking and street approach (R4) and the clock ladder (R3).** What is already on main can be observed now and is listed separately.

Prepared procedure (run after the branch lands and the site redeploys):
1. Start a tower with lobby, stairs or escalator, two lifts, and offices on floors 2 to 10 (build by hand or `--start continue` from a saved profile).
2. `$D --step pace --size 1280x720 --query ""` takes 24 frames at 5 s intervals at 1x starting just before the morning arrival (set the clock to about 07:45 before running; there is no scripted time-set on web, so save a tower at that time with F5 and continue it).
3. Review the series with Read. Pass criteria: a figure appears off-screen at the street edge and walks in (no pop-in at the door); walks across the lobby at a stable pace (about 75 px per game second after R4, `walk_speed 75`); queues at the lift or stairs without teleporting; a stair or lift ride shows the figure moving continuously between floors; lift cars visibly travel the shaft (floor to floor about 2.5 s at 1x, 0.8 s express, doors 4 s) with riders drawn inside; at no frame does a figure jump more than about one body width between consecutive 1 s frames (take 1 s frames for a suspect trip).
4. 5x and 240x: confirm the same trip finishes in proportionally less real time and the lifts still show interpolated positions (R9 evidence list in `design/quick-specs/realtime-pace-architecture.md` section 3).
5. Determinism check is automated, not visual (`tick_slicing_test`).

Observable now on main (R1, R2): lift cars move at fixed speed and interpolate between floors. Quick check: run the `pace` step on a tower with a 10-floor lift and verify the car moves smoothly shaft-wise. This does not clear item 2; the walking-pace and street-approach criteria remain BLOCKED.

## 5. Automated gate (Logic stories in this batch)

Per the testing standard, Logic evidence is a passing gdUnit4 run, not screenshots:
```bash
godot --headless --import
godot --headless -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```
Relevant suites already present: `tests/unit/ui/` (`top_bar_layout_test`, `build_tray_test`, `hud_real_layout_test`, `hud_hooks_test`), `tests/unit/touch/`, `tests/unit/sim/`. Godot is not installed in the planning container, so this was not run.

## 6. Results table (qa-tester fills)

| Item | Size | Verdict (PASS / FAIL / BLOCKED / NOT VERIFIED) | Evidence file | Notes / bug id |
|---|---|---|---|---|
| 1 Characters, animation, seating | 1280x720 | | | |
| 2 Pace (R4/R3) | 1280x720 | BLOCKED until merge | | |
| 3 Lobby | 1280x720 | | | |
| 4 Offices | 1280x720 | | | |
| 5 Attention fold | 1280x720 / 1024x600 / 800x1280 / 1180x820 | | | |
| 6 Build bar and double tap | same four | | | |
| 7 Top bar | same four | | | |
| 8 Touch sizes | 3 touch sizes | | | |

Bugs: file with `/bug-report` (S1 crash or unplayable, S2 feature broken, S3 degraded with workaround, S4 cosmetic). Do not file against any upstream engine repository.

## 7. Native Godot fallback (deterministic art states, if the web build cannot be driven)

Needs a Godot 4.8 install with `godot --headless --import` done, and lavapipe plus xvfb as in `production/qa/README.md`:
```bash
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path . --windowed --resolution 1280x720 --rendering-driver vulkan \
  --write-movie /tmp/shots/NAME/f.png --quit-after 120 res://src/main.tscn -- <flags>
```
Flags by item: lobby `--evidence-lobby` (`-zoom1`, `-wide`, optional `--evidence-daynight=HH:MM`); offices `--evidence-offices`; people and animation `--evidence-anim`, `--evidence-anim-pilot`, `--evidence-people`, `--evidence-poses`; food seating `--evidence-food`, `--evidence-food-right`; attention `--evidence-attention-open` (unfolded; default is folded); build tray `--evidence-tab=<work|living|food|transport|hotel|services> --evidence-tray`; touch layout on desktop `--evidence-touch`. Copy the last frame PNG into `production/qa/evidence/playtest2/`. Other window sizes: the "True-size capture note" in `production/qa/README.md`. Native captures prove the art and layout in the editor build, not the deployed web build; label them that way.

## 8. Open questions (need an owner before the verdicts are final)

1. Double tap on a tab: what did Tsuda observe in playtest 1 (stuck open, flicker, wrong tab)? Section 3 assumes the end state is closed. Owner: producer to ask Tsuda; game-designer to confirm.
2. The brief says the pace work is not on main, but R1 and R2 are (`a65a423`, `27664c0`). Confirm that only R3 onward is the "pace fix" the playtest depends on.
3. Who signs off Visual/Feel for items 1, 3, 4 (art-director or creative-director)?
4. The live site host is blocked from the planning container; who can allow it or provide the `build/web` artifact?
5. The old 16:9 stretch cropped the top bar at 1024x600 (earlier evidence note). Treat any cut as a FAIL for item 8.
