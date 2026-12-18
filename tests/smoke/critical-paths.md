# Smoke: critical paths

1. The project imports and the main scene boots without SCRIPT ERROR (`godot --headless --quit-after 5`).
2. The gdUnit4 suite passes.
3. The Web export produces `build/web/index.html`.
4. Browser boot (tier W, non-blocking): the exported web build served locally reaches the main menu with no console errors (`tools/qa/web_regression.js` step `boot`, planned in batch R5).
5. Regression areas (tier H, run by item 2): pace, seating, lobby, attention dock, build bar, top bar, touch, save/load, tutorial, tier gates, express lifts, speeds. The map from area to test file is `tests/regression/README.md`.
6. Pace spot check: `tests/integration/pace/pace_realtime_1x_test.gd` passes (walk 75 cells/min, lift 2.5 s/floor).
7. Seating spot check: `tests/unit/sim/seat_assignment_test.gd` passes (one person per seat).
8. UI geometry spot check: `top_bar_tablet_sizes_test.gd` and `touch_targets_48_test.gd` under `tests/unit/ui/` pass.
9. Browser steps (tier W, non-blocking, planned in R5): top bar, build bar, attention dock, seating screenshot, save then load, first load on a touch size. Screenshots are retained in `production/qa/evidence/`.
