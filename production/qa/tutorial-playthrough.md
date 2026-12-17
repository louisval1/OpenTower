# Tutorial playthrough check (2026-12-17)

Branch `claude/tutorial-playthrough`. Suite: `tests/integration/tutorial/tutorial_playthrough_test.gd`
(Integration, BLOCKING). Real `TutorialHost`, `TutorialController`, `TutorialProbe`, `TutorialStager`, real
`Simulation` and `TowerModel` on the shipping `facilities.json`, `simulation.json`, `tutorial.json`. The Hud and
BuildController are fakes carrying the same signal names (a test checks the names exist on the real scripts).
No `src/` or data file was changed.

Run (headless, only this suite; `-c` is needed or gdUnit stops after the first failure):

```
godot --headless -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -c \
  -a res://tests/integration/tutorial --ignoreHeadlessMode
```

Result: 26 tests, 17 pass, 9 fail. Every failure is a real defect (or spec gap) reproduced by the test; no
assertion was weakened. Tests named `test_bug_*` assert the intended behaviour and are red until fixed.
Runtime about 20 s.

## Per step: pass / not provable / bug

Order in `tutorial.json` is t01..t09, t16, t10, t11..t15 (T16 sits between T09 and T11, as the spec says).
"Real" means the trigger was satisfied by a genuine model, sim or HUD signal. "Synthetic" means
`probe.emit_event` stood in for a signal that does not exist yet.

| Step | Result | Notes |
|---|---|---|
| T01 Look around | pass (camera) / not provable (numbers) | `camera_moved` is real (Hud signal). `hud_numbers_inspected` has no emitter; synthetic. 1 of 2 numbers does not complete. |
| T02 Raise a floor | pass | 29 cells rejected, a further 31 cells (one drag) completes (min 30). |
| T03 Office | pass | |
| T04 Stairs | pass, with a content bug (TP-5) | Completes only after stairs lobby-to-1 AND 1-to-2. Floor-1 office and floor-2 office both unreachable until then, both verified. Spec 10 "lift before stairs" route does not complete (TP-6). |
| T05 First morning | pass | Pauses at day 1 09:00 (minute 1980), population 12 at that moment, 780 game minutes from the 20:00 seed. The stager's `auto_paused` never fires for T05 (the probe completes the step first and clears the stop), harmless because T06 pauses on entry. |
| T06 Lift | pass | Lone segment does not fire `shaft_usable`; 7-segment shaft plus an office on floor 6 completes. |
| T07 Queue | bug (TP-2) | See below. Passes only with a 15-office tower after about 7 simulated days. |
| T08 Tune lift | pass | Extra car alone does not complete; completes on the re-run verdict, at most `retry_max` (2) re-runs. Fewer cars does not count. Re-run is the next calendar morning, not the spec's snapshot replay (not implemented). |
| T09 Reading stress | not provable (+ contract gap, TP-8) | `person_selected` has no emitter. The host's real `facility_panel_opened` carries `{uid, def_id}` without `visible_s`, which the trigger needs, so wiring only `person_selected` will not finish it. Extra `stress_overlay_toggled` branch verified with the capability forced on. |
| T16 Lunch (optional) | not provable | `lunch_served` has no sim signal. Snack Bar placement is real. Skippable after 10 s like any step. |
| T10 Problem feed | pass (gated) | Skipped with reason `gated` while `problem_feed` is absent; with the capability forced on it runs and completes on `feed_row_jumped` (synthetic, feed UI absent). |
| T11 Quarter rating | pass, with a hazard (TP-3, TP-4) | `fast_forward()` stops at the quarter 0 settlement (day 4 midnight, within `ff_max_minutes`), step completes after Finance and Tower report HUD signals. |
| T12 Fix rating | bug (TP-1 blocker) | Real quarter 1 settlement never completes it. |
| T13 Tiers | not provable | `tower_report_tab`, `requirement_row_inspected` have no emitter. Needs 2 rows, 1 does not complete. The `t13_demo` preview seed is not implemented. |
| T14 Wishes | pass (gated) | Skipped `gated` by default; completes with the capability forced on (synthetic wish events). |
| T15 Hand-over | not provable + bug (TP-7) | `continue_pressed` has no emitter. Status becomes COMPLETED and `finished` fires once. The `handover_min_funds` top-up is not implemented. |

Mid-run behaviour (all pass): skip is locked until `skip_after_s` (10 s) then works on every step, and skipping all
16 steps ends COMPLETED with `t10`/`t14` `gated`, `t07`/`t08` `needs:lift_shaft` and `t12`
`needs:rated_facility` cascading; with consent the stager builds the missing lift for T07 (logged `scripted`);
`end_guide` keeps tower, funds and the player's speed and ignores later events; Help after End guide or after
COMPLETED replays from t01 (on the same tower: seed is refused on a built tower, so no new tower is created,
spec 8.3 says replay starts a new one, left to `main.gd`); a second Help while running does nothing.

## Bugs found (repro = the named test)

| ID | Sev (proposed, qa-lead to confirm) | Step | Observed vs expected | Repro test |
|---|---|---|---|---|
| TP-1 | S2 | T12 | Expected: completes on `quarter_settled(1)` with a score gain, better grade, or after `retry_max` attempts. Observed: the probe's `quarter_settled` payload is `{quarter, ledger}`; `score_gain`, `grade_improved`, `attempts` are emitted nowhere in `src/`, so no branch can be satisfied. Only Skip ends T12. | `test_bug_t12_completes_on_the_real_quarter_1_settlement` |
| TP-2 | S2 | T07 | Expected: a queue of 4 forms (spec: scripted extra offices), or the step ends at the stop minute with `t07.noqueue`. Observed: `tutorial_extra_floor_offices` is never applied. With the tutorial budget (about 76k left at T06, offices 18k) the tower has 3 offices on floor 6 and max queue 1-2; 4 needs about 15 offices (measured max queue 5 at 15 offices, 1 at 10). In a funded 15-office run the queue appeared about 7 days after the stop minute (about 12 s per day at 10x, over the 12 s cap). At the day 1 09:30 stop the sim pauses and the step just sits there; no completion, no `noqueue` text, no afternoon fallback. Only Skip exits. | `test_bug_t07_completes_at_its_stop_minute_when_no_queue_formed` |
| TP-3 | S2 | T11 | Expected: the step cannot be missed. Observed: if quarter 0 settles before T11 starts (T07 takes several days, or the player unpauses through T09/T16) the trigger `quarter_settled` quarter 0 can never fire; fast-forward then runs to quarter 1 and the step stays. Only Skip. Realistic: the funded T07 run above reached T11 on day 9. | `test_bug_t11_completes_when_quarter_0_settled_before_the_step_began` |
| TP-4 | S3 | T11 | Spec 10: reports opened before T11 count. Observed: the controller builds the trigger on step entry; earlier `finance_report_toggled`/`tower_report_toggled` are dropped. | `test_bug_reports_opened_before_t11_count_when_it_starts` |
| TP-5 | S3 | T04 | Hint 1 and action text say to link floors 1 and 2. Observed: a floor-1 office is unreachable from the lobby until stairs lobby-to-1 exist, so stairs between 1 and 2 only leave both offices unreachable (verified in a scratch run: `o1=false o2=false`). Player following the text literally is stuck; copy needs "also lobby to floor 1". Not covered by a red test (copy issue). | scratch repro in this report |
| TP-6 | S4 | T04 | Spec 10: floor-2 office reachable "by any route" completes T04 (lift before stairs). Observed: data also requires a `placed stairs` leaf, so a lift-only route never completes. Spec 4 vs spec 10 vs data disagree. | `test_bug_t04_completes_when_floor_2_office_is_reachable_by_any_route` |
| TP-7 | S3 | T15 | Spec: below `handover_min_funds` (60,000) the difference is granted as `tutorial_grant`. Observed: nothing implemented; funds 30,000 stay 30,000. | `test_bug_t15_tops_funds_up_to_handover_min_funds` |
| TP-8 | S3 | all `paused` steps | Hint ladder never climbs on a paused step: `TutorialHost._process` only feeds idle time while `sim.speed() > 0`, and the stager holds the sim at 0 on 11 of 16 steps (t01-t04, t06, t09, t10, t12-t15). Spec 5 expects hint 1 at 20 s on T02. Observed: hint level stays 0 after 3x `stuck_s`. The ladder works on running steps (test passes). Skip still works, so nothing is stuck for good, but the player gets no hints exactly where they build. | `test_bug_hint_ladder_climbs_on_a_paused_build_step` |
| TP-9 | S3 | any step completing below the funds floor | Re-entrancy: `check_funds_floor` credits the model inside the `step_completed` handler, `funds_changed` becomes a probe event, and the controller (still on the finished step with a satisfied trigger) completes it again. Observed: `step_completed` twice for that step, `step_started` twice for the next, duplicate ids in `state.completed` (saved). Hit naturally in the default playthrough at T08 (regrant fires after the player's offices). | `test_bug_step_completes_once_when_a_funds_regrant_fires_inside_the_completion`, `test_full_playthrough_default_capabilities_skips_gated_steps` |

The default-capability playthrough test fails only on TP-9 (duplicate `t09` start, duplicate `t08` complete); every
other assertion in it holds, including T07 skipped by the player, `t10`/`t14` `gated`, and `COMPLETED` at the end.

## Signals missing for "not provable" steps

Fed with `probe.emit_event`: `hud_numbers_inspected` (T01), `person_selected` and `visible_s` on
`facility_panel_opened` (T09), `lunch_served` (T16), `tower_report_tab`, `requirement_row_inspected` (T13),
`continue_pressed` (T15), `feed_row_jumped` (T10 gated), `wish_opened`/`wish_granted` (T14 gated),
`stress_overlay_toggled` (T09 extra branch), and the derived T12 fields (TP-1). `camera_moved`, overlay, report
toggles, `placed`, `facility_reachable`, `shaft_usable`, `lift_config_changed`, `queue_seen`, `clock_reached`,
`quarter_settled`, `wait_improved` all fired from real signals in the run.

## Not implemented (spec vs `src/`, not asserted)

Assist chip and `assisted:<step>` log, `step_regress`, snapshot replay for T08/T12, T13 demo seed, scripted extra
offices, `t07.noqueue`/`t10.fallback` flows, T12 `s_t12_weak` check. Resume-from-save was not exercised.

## Verdict for Tsuda's playtest

A player can reach every step, and Skip (10 s) always works, so nothing hard-locks. Expect T07 and T12 to need
Skip, T11 to need Skip if the clock ran on, no hints during build steps, a possible double step flash when money
dips below 40,000, and T04 copy that misleads. T01, T09, T13, T15, T16 will only complete via Skip until their UI
signals are wired.

## Status after fixes (same day)

TP-1 to TP-9 are fixed in this branch; the integration suite is 26 of 26 green. Still not provable in-game (no UI/sim
emitter yet, fed synthetically): `hud_numbers_inspected`, `person_selected` (and `facility_panel_opened` lacks
`visible_s`), `tower_report_tab`, `requirement_row_inspected`, `continue_pressed`, `lunch_served`. Those steps (T01, T09,
T13, T15, T16) complete only via Skip until the interface thread emits the signals. Not implemented: assist chip,
`step_regress`, snapshot replay, T13 demo seed, `t10.fallback` flow. The `t07.noqueue` copy exists but the coach UI does
not show it yet. Replay runs on the same tower (spec 8.3 says new tower; left to main.gd).
