# Regression suite plan (qa-lead, 2026-12-18)

Goal: protect everything fixed after playtest 1 and the M1-M7 features, in CI.
Sources: `production/qa/playtest2-results.md`, `tools/qa/` (`playtest2_drive.js`, `pace_probe.gd`, `cal.json`), `tests/`, `tests/smoke/critical-paths.md`, git log to #140.
Rule: tests pin behaviour (speeds, geometry, one-per-seat, gate boundaries), never balance outcomes (funds, ratings, run results); the balance thread is re-testing those.

## Execution tiers

- **H** headless gdUnit4, `tests/unit` or `tests/integration`, runs in the existing CI `test` job (blocking). Preferred.
- **W** browser driver on the exported web build served locally, Playwright from `tools/qa`. Separate job `web-regression`, `continue-on-error: true` (non-blocking) until it is green 10 runs in a row, then promote.
- Rule: if a real `Control` rect can be built headless (as `hud_real_layout_test.gd` does), the check is H, not W.

## Coverage matrix

| Area | Existing test | Gap | Proposed new test | Tier | Owner |
|---|---|---|---|---|---|
| Walk 75 cells/min, street legs | `sim/street_approach_test`, `sim/people_view_activity_test` | No end-to-end figure speed through the real clock at 1x | `pace_realtime_1x_test` (probe logic of `pace_probe.gd`: stepped clock, x delta per game minute = 75) | H | gameplay-programmer |
| Lift 2.5 s/floor, doors 4 s | `sim/lift_fixed_point_test`, `lift_car_test` | None for car; none for rider alight to desk timing | in `pace_realtime_1x_test` | H | gameplay-programmer |
| B1 no snap-back at minute rollover | `sim/pace_snapback_test` (4 tests) | Single rollover only; no walker over many minutes plus lift wait | `pace_continuity_test`: one person, 10 min trace, x never jumps more than 1 stride per frame | H | gameplay-programmer |
| B2 arrivals hidden until departure; enter from street | `pace_snapback_test` (hidden), `street_approach_test` | No full trip street -> lobby -> lift -> desk | `pace_street_trip_test` (states in order, never visible at x=128 before departure) | H | gameplay-programmer |
| Speeds 5x/20x/60x/240x same trip | `sim_clock_test`, `tick_slicing_test`, `sim_equivalence_test` | Same trip across speeds NOT VERIFIED (playtest 2); lift interpolation at speed | `pace_speed_equivalence_test`: same trip, final state equal at 1/5/20/60/240x | H | gameplay-programmer |
| Express lifts 0.8 s/floor | `express_lift_test`, `lift_fixed_point_test` | Rider trip over express with sky lobby; at 240x | `express_trip_test` (in speed file or own) | H | gameplay-programmer |
| Seating: office desk back view | `tower/room_variants_test` (anchors), `people_view_test` (deskback) | Not tied to sim: seated worker lands on anchor | `seat_assignment_test` | H | gameplay-programmer |
| Seating: snack bar, bistro, one per seat | `room_variants_test`, `lunch_seat_rebook_test` (wait only) | No assertion that two people never share a seat; bistro never seen seated (playtest 2) | `seat_assignment_test`: N diners, N distinct seats, facing from table; overflow waits | H | gameplay-programmer |
| Seating look (bistro diners, stools) | none | Visual only | screenshot in browser run, bistro scene | W | qa-tester |
| Continuous lobby | `tower/lobby_run_test`, `glow_structure_test` | None headless; seams are visual | W screenshot only | W | qa-tester |
| Folding attention log | `ui/attention_dock_test`, `touch_qa_fixes_test` (800x1280) | Dock opens with real items at 800x1280 NOT VERIFIED; playtest used count 0 | `attention_dock_items_test` (open with problems at 3 sizes) | H | ui-programmer |
| Sliding build bar | `ui/build_tray_test` | Slide only checked at 1280; touch sizes unrun | W `buildbar` step at touch sizes; tween maths already H | W | qa-tester |
| Top bar desktop and tablet | `top_bar_layout_test`, `touch_qa_fixes_test`, `hud_real_layout_test` | Centre cluster 3% limit at 1024x600, 1180x820, 800x1280 (playtest 2 estimates 3.6-4.6%) | `top_bar_tablet_sizes_test`: one row at 1024x600, 1180x820; centre within 3% of midline; menu/clock/pop/tier present | H | ui-programmer |
| Touch layout at first load (B-new-1) | `touch/input_mode_service_test` | Layout stays desktop until first tap; unconfirmed, may be driver artifact | `touch_first_load_test` (touch capability set, no event: touch metrics used); then W confirm | H + W | ui-programmer |
| 48 px targets | `layout_metrics_test`, `touch_qa_fixes_test` (tab height) | Measured only by eye; 1180x820 about 45 px | `touch_targets_48_test`: every Button/tab rect >= 48 px at 3 tablet sizes | H | ui-programmer |
| Save/load | `unit/save/*` (6 files), `save_load_menu_test` | Save mid-trip then load, figure continues at same x | `save_pace_roundtrip_test` | H | gameplay-programmer |
| Tutorial | `unit/tutorial/*` (13), `integration/tutorial` | Pace change not re-run through the playthrough | none new; keep, run in `web-regression` boot as smoke | H (exists) | qa-tester |
| Tier gates 60/250/800/1700, Landmark 1900 | `tier_check_test` (60 only with real data), `tier_iv_v_award_test`, `landmark_check_test` (1900/1899) | 250, 800, 1700 boundaries not pinned from shipped config | `tier_gates_table_test`: n-1 fails, n passes per gate, read from shipped config | H | gameplay-programmer |
| Boot and export | `boot/export_exclusion_test`, smoke list | Smoke list has no browser step | W `boot` step in smoke list | W | qa-tester |

## Known-fail policy

If a new H test exposes an open playtest bug (centre cluster, 48 px, B-new-1), file it with `/bug-report`; the test lands with the fix, or is marked in the batch PR as expected-red for a named bug. Never skip or disable a test to get CI green.

## Batches (independent, 3-5 files each, 20-turn limit)

| Batch | Files | Owner |
|---|---|---|
| R1 Pace core | `tests/integration/pace/pace_realtime_1x_test.gd`, `pace_continuity_test.gd`, `pace_street_trip_test.gd` | gameplay-programmer |
| R2 Speeds, express, save | `tests/integration/pace/pace_speed_equivalence_test.gd`, `express_trip_test.gd`, `tests/unit/save/save_pace_roundtrip_test.gd` | gameplay-programmer |
| R3 Seating and tiers | `tests/unit/sim/seat_assignment_test.gd`, `tests/unit/sim/tier_gates_table_test.gd` | gameplay-programmer |
| R4 UI geometry | `tests/unit/ui/top_bar_tablet_sizes_test.gd`, `touch_targets_48_test.gd`, `touch_first_load_test.gd`, `attention_dock_items_test.gd` | ui-programmer |
| R5 Web job | `tools/qa/web_regression.js` (steps boot, topbar, buildbar, attention, seating, save, first-load), `tools/qa/web_regression.md`, new `web-regression` job in `ci.yml` (after R1-R4 exist; needs user approval to edit CI) | qa-tester |
| R6 Smoke and index | `tests/smoke/critical-paths.md` (add browser and regression steps), `tests/regression/README.md` (area -> test map from this doc) | qa-tester |

Order: R1-R4 parallel. R5 and R6 after, so they can reference real file names.

## Open points

- Expected centre-cluster tolerance (3%) comes from `design/ui/topbar-buildbar-redesign.md`; confirm with Tsuda if the test should use it or a looser value.
- Shift+2 hotkey and double-tap expected end state remain unconfirmed (playtest 2); not in this suite until decided.
- Visual rows (lobby, bistro, seating look) still need lead sign-off on retained screenshots; the W job only retains them.
