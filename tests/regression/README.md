# Regression suite index

Plan and rationale: `production/qa/regression-suite-plan.md`. Tests pin behaviour (speeds, geometry, one person per seat, gate boundaries), never balance outcomes (funds, ratings, run results).

Tiers: **H** = headless gdUnit4, blocking in the CI `test` job. **W** = browser driver on the exported web build, non-blocking (planned `web-regression` job, `continue-on-error: true` until green 10 runs in a row; the job and `tools/qa/web_regression.js` are batch R5 and do not exist yet).

## Area to test map

| Area | Tier H files (blocking) | Tier W / optional |
|---|---|---|
| Pace (walk 75 cells/min, lift 2.5 s/floor, no snap-back, street trip) | `tests/integration/pace/pace_realtime_1x_test.gd`, `pace_continuity_test.gd`, `pace_street_trip_test.gd` (helper `pace_world.gd`); `tests/unit/sim/pace_snapback_test.gd`, `street_approach_test.gd`, `people_view_activity_test.gd`, `lift_fixed_point_test.gd`, `lift_car_test.gd` | `tools/qa/pace_probe.gd` (manual probe) |
| Seating (desk back, snack bar, bistro, one per seat) | `tests/unit/sim/seat_assignment_test.gd`, `tests/integration/sim/lunch_seat_rebook_test.gd`, `tests/unit/tower/room_variants_test.gd`, `room_variants_m4_test.gd`, `room_variants_m5_test.gd`, `people_view_test.gd` | W screenshot of the bistro (look needs lead sign-off) |
| Continuous lobby | `tests/unit/tower/lobby_run_test.gd`, `glow_structure_test.gd` | W screenshot (seams are visual) |
| Attention fold (dock) | `tests/unit/ui/attention_dock_items_test.gd`, `attention_dock_test.gd`, `touch_qa_fixes_test.gd` | W `attention` step |
| Build bar | `tests/unit/ui/build_tray_test.gd`, `build_card_test.gd` | W `buildbar` step at touch sizes |
| Top bar | `tests/unit/ui/top_bar_tablet_sizes_test.gd`, `top_bar_layout_test.gd`, `hud_real_layout_test.gd`, `touch_qa_fixes_test.gd` | W `topbar` step |
| Touch | `tests/unit/ui/touch_first_load_test.gd`, `touch_targets_48_test.gd`, `touch_followups_test.gd`, `touch_inspector_test.gd`, `layout_metrics_test.gd`; `tests/unit/touch/*_test.gd` | W `first-load` step |
| Save/load | `tests/unit/save/save_pace_roundtrip_test.gd`, `save_system_test.gd`, `save_session_test.gd`, `incremental_save_test.gd`, `sim_core_state_test.gd`, `sim_entities_state_test.gd`; `tests/unit/ui/save_load_menu_test.gd` | W `save` step |
| Tutorial | `tests/unit/tutorial/` (all, including `ui/`), `tests/integration/tutorial/tutorial_playthrough_test.gd` | Browser boot as smoke |
| Tier gates (60/250/800/1700, Landmark 1900) | `tests/unit/sim/tier_gates_table_test.gd`, `tier_check_test.gd`, `tier_iv_v_award_test.gd`, `landmark_check_test.gd` | none |
| Express lifts (0.8 s/floor) | `tests/integration/pace/express_trip_test.gd`, `tests/unit/sim/express_lift_test.gd` | none |
| Speeds (1/5/20/60/240x) | `tests/integration/pace/pace_speed_equivalence_test.gd`, `tests/unit/sim/sim_clock_test.gd`, `tick_slicing_test.gd`, `sim_equivalence_test.gd` | none |
| Boot and export | `tests/unit/boot/export_exclusion_test.gd` | W `boot` step |

## How to run

All H tests (what CI runs):

```
godot --headless -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```

One area: replace `res://tests` with a folder or file, for example `res://tests/integration/pace` or `res://tests/unit/ui/top_bar_tablet_sizes_test.gd`.

W tier: not available until batch R5 lands; see `tools/qa/web_regression.md` then.

## Known-fail policy

- Never skip or disable a test to make CI green.
- If a new H test exposes an open playtest bug (top bar centre cluster, 48 px targets, touch layout on first load), file it with `/bug-report`. The test lands together with the fix, or the batch PR marks it expected-red for the named bug.
- W failures do not block merges until the job is promoted; log them as bugs all the same.
- Visual rows keep retained screenshots in `production/qa/evidence/`; they need lead sign-off, not an automated pass.
