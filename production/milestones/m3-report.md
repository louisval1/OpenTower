# Milestone 3 Report: Lifts

> Playtest-gate report per `production/roadmap.md`. Status: **built, awaiting director playtest sign-off.**
> Spec: `design/quick-specs/m3-lifts.md` (GDD wins on conflict). Date: 2026-12-17.
> Branch: `claude/m3-lifts` (uncommitted at time of writing).
> Summary: full suite green (267 cases, 0 failures). All three evidence captures are retained and the editor capture shows the editor. Open gaps: the overlay shot shows only the lobby floor non-grey, no live click-test, performance unmeasured.
> Items marked **UNVERIFIED** were not checked by running or reading the result in this session.

## 1. What was built

Roadmap row 3: standard lifts, cars, stops, waiting, dispatch, lift editor, lift overlay. Sim code is in `src/sim/` (`lift_system.gd`, `lift_shaft.gd`, `lift_car.gd`, `lift_queue.gd`, `lift_config.gd`, `lift_event.gd`); view and UI in `src/tower/lift_view.gd`, `src/ui/lift_editor.gd`, `hud.gd`, `hud_format.gd`.

- **Lift segments per floor.** A lift is placed one 4-cell segment per floor, one click per floor. Vertically adjacent segments in the same column form one shaft. This follows the spec's fixed-footprint rule (section 3.1), not drag sizing (see section 6).
- **Shafts and cars.** Shafts are 2-30 floors tall. Each holds 1-8 cars (spec default: 1 car, 10 persons each). Costs and upkeep are data in `facilities.json` and `simulation.json`.
- **Stops.** Editable subset of the shaft's floors. The lowest and highest floors always stay stops. The default is every floor.
- **Depart wait.** Per-shaft, 0-60 s in steps of 5 (default 10 s).
- **Modes per time block.** Five blocks (weekday morning, midday, evening, night, weekend). Each block has `normal`, `up_peak` or `down_peak`. Defaults: morning up-peak, evening down-peak, the rest normal. In peak modes car 0 stays a normal sweeper.
- **Dispatch.** Cars tick in 5-second sub-steps. A hall call goes to the nearest car already moving the right way, else the nearest idle car, ties to the lowest index.
- **Routing.** Lift edges join the same cached floor graph as stairs. Stairs are chosen for up to 4 floors when cheaper. Lifts have no floor limit and allow at most 2 lift legs per trip. Move-in reachability uses the same planner.
- **Stress terms.** Lift wait (rate 2.0), ride, and car crowding extend the M2 stress model. A 30-minute give-up fails the trip.
- **Overlay.** Per-floor mean wait over the last hour, coloured by the 30/60/120 s thresholds, with a letter and hatching (the accessible variant).
- **Editor.** Right-dock window (`lift_editor.gd`) for cars, depart wait, stops and modes per block.
- **View.** Shaft art, cars with door and occupancy indicators, and queue counts at the stop.
- **Evidence flags in `src/main.gd`:** `--evidence-lifts`, `--evidence-lift-overlay`, `--evidence-lift-editor`.

## 2. How to launch

Engine: Godot 4.8 (pinned). From the repo root:

```bash
godot --headless --import     # once, or class_names fail to parse
godot --path . res://src/main.tscn
```

Cloud/headless capture: see `production/qa/README.md` (lavapipe under xvfb, `-- --evidence-lifts` and the other flags above). The README lists all three M3 captures, including the editor capture (`-- --evidence-lift-editor`).

## 3. Controls

| Input | Action |
|---|---|
| L (or the "Lift overlay" top-bar button) | Toggle the lift wait overlay. Handler in `hud.gd`. Ctrl, Alt or Meta held is ignored |
| Space | Pause; press again to resume at the last non-zero speed |
| 1 / 2 / 3 | Speed 1x / 3x / 10x |
| Transport tab, lift tool | Place one lift segment per click |
| Inspect tool, click a shaft | Open the lift editor. **UNVERIFIED live** (see section 8). A headless test for it exists |
| Other keys and mouse | As M1 and M2 (camera keys, Esc, Ctrl+Z, bulldoze), not re-checked here |

## 4. Tests (verified this session)

Godot 4.8.stable at `/tmp/godot48/Godot_v4.8-stable_linux.x86_64`, commands from `tests/README.md`.

- `godot --headless --import`: exit 0.
- gdUnit4 full suite (`-a res://tests --ignoreHeadlessMode`), final run after the other agent finished: **267 test cases, 0 errors, 0 failures, 0 flaky, 0 skipped, 0 orphans, exit code 0.** Run time about 7.4 s. M2 was 176, so M3 added 91 cases.
- An earlier run, taken while the editor-selection integration test was still being written, showed 1 error and 2 failures, all in `tests/integration/sim/lift_editor_selection_test.gd`. The second run was green. I did not investigate whether that test changed or the wiring it covers did; treat the test as new and worth a second look.
- M3 breakdown by test-function count (grep, not a runner count): 75 in 12 `tests/unit/sim/lift_*_test.gd` files (car, config, determinism, dispatch, edits, modes, overlay, planner, queue, ride flow, shaft rules, stress), 4 in `lift_view_test.gd`, 8 in `hud_format_lift_test.gd`, 3 in `lift_tuning_test.gd`, plus the editor-selection test. M0 to M2 suites remain green.
- Engine shutdown still prints "8 ObjectDB instances were leaked" and "2 resources still in use" (same as M2). Exit code is 0.
- The runner also prints "Unable to connect to host 127.0.0.1:0" because the documented command uses port 0. It did not affect results.
- Not covered by automation: visual fidelity, feel, and the performance criterion (see section 8).

### Tuning result (integration test, `lift_tuning_test.gd`)

25 floors, 144 workers, one 4-wide shaft. Mean lift wait, measured on this session's run:

| Run | Setup | Mean wait | Boardings | Gave up |
|---|---|---|---|---|
| Baseline | 2 cars, all stops, `normal` always | 140.9 s | 576 | 0 |
| Tuned | 4 cars, even-floor stops, peak modes | 59.5 s | 552 | 0 |

**Ratio 0.42** (spec target: at most 0.6). Same-inputs runs gave identical hashes, and a control run without the shaft leaves floors 5+ unreachable. The test passes. Tuning visibly fixes waits in simulation. Whether it looks that way to a player is the playtest question.

## 5. Evidence (retained in `production/qa/evidence/`)

| File | Shows |
|---|---|
| `m3-lifts-cloud-capture.png` | Day 2 08:30 rush, 25-floor evidence tower with a multi-car shaft, population 900, cars with door and occupancy indicators, queue counts at the lobby stop (8 at the lobby, 7 on another stop), overlay off. |
| `m3-lift-overlay-cloud-capture.png` | Same state with the overlay on: the lobby floor is red with an "R" and hatching. |
| `m3-lift-editor-cloud-capture.png` | The lift editor, re-taken and viewed this session: right-docked panel "Lift, floors 0-25" with Cars (5), Departure wait (0 s) and Stops (checkbox list, scrolls), paused at Day 2 08:30 beside the 25-floor tower, below the top bar and above the build bar. |

**Editor capture:** the earlier file was a stale duplicate of `m3-lifts-cloud-capture.png` and did not show the editor. It was re-taken and now shows the editor, so it counts as retained evidence for the editor UI screen (BLOCKING gate). Limits: the per-block modes section is below the fold of the frame and is not visible in it, and this is a still, not a live click-test (section 8). `production/qa/README.md` now lists this capture.

Missing against the spec's playtest-gate list: overlay baseline vs tuned side by side, an up-peak lobby shot, and cars at a stop with open doors (the existing shot may show this, not confirmed at zoom).

## 6. Open director decisions (spec section 9)

We used the recommended option for all eight. One deviation from spec text is noted.

1. **Shaft height.** The spec recommended drag-sizing with a per-floor price. We built the shaft **per floor under Tsuda's fixed-footprint rule** (one segment per click), which spec section 3.1 itself describes. Spec section 9 item 1 still reads "dragging" and should be reconciled.
2. **Sub-steps.** 5-second sub-steps, as recommended.
3. **Car removal.** The car retires after delivering its riders, as recommended.
4. **Peak modes.** Car 0 stays a normal sweeper, as recommended.
5. **Defaults.** Morning up-peak, evening down-peak, lift wait stress 2.0 against 1.5 for stairs, 30-minute give-up.
6. **Transfers.** Shaft-to-shaft transfers allowed (`max_lift_legs` 2).
7. **No resize.** Bulldoze and rebuild. Costs are placeholders (2500 per floor, 8000 per car).
8. **Slow walking.** Accepted, so shaft position matters.

Still pending: the four registry candidates (`step_seconds`, `car_capacity`, `lift_giveup_minutes`, `max_lift_legs`) need a director yes (spec section 7).

## 7. Known issues

No bug files are filed in `production/qa/bugs/`. Severities are proposals.

| # | Issue | Proposed | Notes |
|---|---|---|---|
| 1 | Lift editor screenshot did not show the editor | Resolved | Re-taken and confirmed to show the editor (section 5). Modes section not visible in the frame. |
| 2 | Overlay screenshot shows only the lobby floor non-grey | Gap | Other floors are grey, so the overlay's value cannot be judged from the shot. Likely few boardings per floor in the capture window, **cause not confirmed**. |
| 3 | Known spec gap: a one-car shaft split gives the upper part a free car | S3 | Documented in spec 3.1. |
| 4 | Top bar still flush with the right window edge | S4 | "Prestige tier 1" touches the edge in the captures (carried over from M2). |
| 5 | Placeholder pacing numbers | Risk | Rent, lift and car costs are unconfirmed. |

## 8. Gaps (not verified or not written)

- **No live click-test of placing a lift.** Placement is covered by `lift_shaft_rules_test.gd` through the model, not through the build controller with a real mouse.
- **No live click-test of opening the editor** other than the headless selection test. The editor screenshot shows the panel but was produced by the `--evidence-lift-editor` path, not by a click.
- **Performance unmeasured.** The spec criterion (about 150 people, 4 cars, 60 fps at 10x) was not measured. The container has no GPU. The evidence tower has 900 people, which makes this the bigger unknown.
- **Spec asserts not written:** overlay colour of the worst floor (orange or red in baseline, not red in tuned), and 1x vs 10x step-slicing equality in the integration test. The spec's `test_lift_*` file names differ from the files built (`*_test.gd`); coverage of those names was judged by test-function names only, not mapped case by case.
- Mutation and negative paths such as TOO_TALL in the UI were not exercised live.

## 9. Playtest gate

Roadmap question: **"Is lift planning the fun puzzle? (kill check)"**

This is the milestone's kill check. If planning stops, cars and modes feels like fiddling rather than a puzzle, the lift model needs rethinking before M4 builds on it. Prompts (suggested; edit freely):

1. Build a 25-floor tower with one 2-car shaft. Can you see, without the overlay, why the lobby queue is long?
2. Turn on the overlay (L). Does it tell you which floor to fix first?
3. Change cars, stops and modes in the editor. Can you predict the effect before you run a day? Is the improvement visible and satisfying?
4. Is shaft position a real choice or a chore?
5. Does 1x / 3x / 10x on Space/1/2/3 feel right with lifts running?

Sign-off needed: **[ ] playtest passed  [ ] passed with changes  [ ] not passed**, plus the registry items in section 6.
