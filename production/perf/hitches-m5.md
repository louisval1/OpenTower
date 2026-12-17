# Hitch work, M5 (branch claude/web-perf-10)

Status: partially measured. The before/after spike tables were NOT produced: `tests/perf/hitch_bench.gd`
at --target=9650 exceeded the 280 s limit in this session. Re-run:
`godot --headless --path . -s res://tests/perf/hitch_bench.gd -- --target=9650` on main vs this branch.

Changes:
- Quarter autosave is captured in `SaveSession.pump()` and encoded/written in 3 ms slices (IncrementalJson).
  The state capture (`to_dict`) is still synchronous. File text is asserted equal to the synchronous autosave.
- `Simulation.frame_budget_ms` (9 ms, from simulation.json) stops stepping early in a frame and defers the
  remaining minute steps. Step results are unchanged (test compares full state minus the clock accumulator).
  One step per frame always runs, so a single 150 ms `_run_tenancy` step is NOT split by this; it still
  needs its own fix (not done).
- Bug found and fixed: the deferred backlog made `SimClock.to_dict().acc >= 1`, which `load_dict` rejects.
  Saves now store only the fractional part.
- `SaveSession.flush()` runs on quit-to-menu and `_exit_tree` so a pending autosave is not lost.
  A hard browser tab close cannot flush.
