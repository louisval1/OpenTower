# Milestone 2 Report: People and Time

> Playtest-gate report per `production/roadmap.md`. Status: **built, awaiting director playtest sign-off.**
> Spec: `design/quick-specs/m2-people-and-time.md` (GDD wins on conflict). Date: 2026-12-17.
> Branch: `claude/project-thread-lp3qs5` (uncommitted at time of writing).

## 1. What was built

Roadmap row 2: clock, days and quarters, schedules, walking and stairs, stress, evaluations, quarterly income.

- **Clock and time** (`src/sim/sim_clock.gd`, `simulation.gd`): whole-minute stepping, 1 day = 1440 min, 4-day quarters (day 3 is the weekend), start 06:00, speeds pause/1x/3x/10x, per-frame step cap.
- **People** (`person.gd`, `person_view.gd`, `src/tower/people_view.gd`): schedule-driven records (office workers, residents), jittered by an integer hash (no engine RNG), drawn by interpolating position from the clock.
- **Movement** (`route_planner.gd`, `server_pool.gd`, `crowd_map.gd`): cached floor-graph planner, stairs as a capacity-limited server with queueing and give-up, 4-floor stairs limit per trip, crowd buckets.
- **Stress** (`stress_model.gd`): wait, long-trip, crowding and unreachable terms; lazy recovery.
- **Evaluation and settlement** (`evaluation.gd`, `settlement.gd`, `ledger.gd`, `facility_sim.gd`, `facility_state.gd`): quarterly green/amber/red/grey grade, two reds vacate, rent/sales/upkeep ledger.
- **Data** (`sim_config.gd`, `assets/data/simulation.json`, per-facility `sim` objects): every number lives in data.
- **HUD** (`src/ui/hud.gd`, `hud_format.gd`): clock, weekday/weekend, quarter, speed buttons, population, quarter settlement toast.
- Deterministic evidence flags in `src/main.gd`: `--evidence-people`, `--evidence-quarter`.

## 2. How to launch

Engine: Godot 4.8 (pinned). From the repo root, after a fresh checkout or branch reset:

```bash
godot --headless --import     # once, or class_names fail to parse
godot --path . res://src/main.tscn
```

Cloud/headless screenshot capture: see `production/qa/README.md` (lavapipe under xvfb, `-- --evidence-people`).
The project's main scene is `res://src/main.tscn`, so opening the project and pressing Play also works.

## 3. Controls

| Input | Action |
|---|---|
| Space | Pause; press again to resume at the last non-zero speed |
| 1 / 2 / 3 | Speed 1x / 3x / 10x (the three non-zero speeds in `simulation.json`) |
| Top-bar buttons | `||`, 1x, 3x, 10x (same as above) |
| W A S D / arrow keys (plus edge scroll, drag, 4 zoom steps per the GDD) | Pan camera (unchanged from M1; keys verified in `camera_rig.gd`) |
| Left click / right click / Esc / Ctrl+Z | Build-controller inputs (unchanged from M1; exact right-click behaviour not re-checked for this report) |
| Inspect tool | Facility inspector (grade and cause counters per the spec; not re-verified here) |

Building, bulldozing and undo work while paused; edits are picked up at the next minute step. Keys with Ctrl, Alt or Meta held are ignored by the speed handler.

## 4. Tests (verified this session)

Commands from `tests/README.md`, Godot 4.8.stable at `/tmp/godot48/Godot_v4.8-stable_linux.x86_64`:

- `godot --headless --import`: completed, exit 0.
- gdUnit4 full suite (`-a res://tests --ignoreHeadlessMode`): **176 test cases, 16 suites, 0 errors, 0 failures, 0 flaky, 0 skipped, 0 orphans. Exit code 0.** Run time about 2.4 s.
- M2 breakdown by test-function count: 77 in `tests/unit/sim/` (clock, config, schedule, route planner, stress, tenancy, evaluation, settlement), 5 in `tests/integration/sim/tower_run_test.gd` (scripted tower, determinism, step-slicing invariance), plus view and HUD tests in `tests/unit/tower/` (`people_view_test.gd`, `hud_format_sim_test.gd`) and `tests/unit/boot/`. The remainder are the M0/M1 suites, all still green (no regression).
- Engine shutdown prints "8 ObjectDB instances were leaked at exit" and "2 resources still in use at exit". Exit code is 0 and gdUnit4 reports 0 orphans, so this is not a test failure; it is noted for a later cleanup look.
- Not covered by automation (by design): visual fidelity, the "feel" of speeds, and the spec's performance criterion (about 80 people, 10x, 60 fps). **The 60 fps claim is unmeasured** (cloud container has no GPU).

## 5. Evidence (retained in `production/qa/evidence/`)

| File | Shows |
|---|---|
| `m2-people-cloud-capture.png` | Day 2 08:30 rush, population 72, people on floors and stairs, top bar with clock, speed buttons, funds, population (`--evidence-people`). Captured with the clock paused (the `||` button is highlighted). |
| `m2-quarter-toast-cloud-capture.png` | Quarter settlement toast (`--evidence-quarter`). |

Spec's playtest-gate evidence list vs. what exists: people walking in the band: **present**. Settlement ledger: **present (toast)**. **Missing:** a stairs queue shot and an amber/red facility with its cause counters. These are the two shots that answer "why are they unhappy", so they should be captured before or during the playtest.

## 6. Open items for director sign-off (spec section 9)

1. **Tenants move in only if reachable** (implemented as recommended). Unreachable offices and apartments stay vacant, show "No tenants: unreachable", and give no rent or sale. Alternative was "always move in and fail".
2. **Funds may go negative at settlement; no game over in M2** (implemented as recommended). Building stays blocked by the existing NO_FUNDS check.
3. **A trip aborted by an edit vanishes offsite** (implemented as recommended, cheapest). Alternative: the person walks to the nearest exit. Players may notice people disappearing mid-floor after a bulldoze.
4. **Pacing numbers are guesses.** Rent 5000 and apartment sale 42000 were estimated at about 20 real minutes to a 10-floor tower; they are unconfirmed and are exactly the roadmap's "long waits to save money" risk. Tune walk speed and trip comfort first, then money via rent and upkeep, not stress (spec section 6).
5. Not in the spec's list but pending: the registry entries (`stairs_max_floors`, `ticks_per_day`, `days_per_quarter`, `red_quarters_to_leave`, formulas `trip_stress`, `facility_score`, `quarter_net`) still need the director's yes (spec section 11).

## 7. Known issues

No bug files are filed yet in `production/qa/bugs/`; these are listed here for triage. Severities are proposals.

| # | Issue | Proposed | Notes |
|---|---|---|---|
| 1 | Snack bar inspector shows a misleading "No tenants yet" | S4 | Snack bars have no tenants. Likely the `NOT_CHECKED` vacancy text in `src/sim/facility_state.gd` ("No tenants yet: arrive at the next 06:00") being applied to a facility type with no tenancy. Wording or type-specific text needed. Hurts the "why" question for the playtest. |
| 2 | `people_views` allocates every frame | S3 for M7, none now | Fine at about 80 people. Needs a cheaper path (pooling or reuse) before the 10k-person scale test in M7; roadmap names this as the top risk. Reported by the implementer; not profiled in this session. |
| 3 | Placeholder people art | S4 | Simple placeholder figures (stress tint per spec). Final sheet comes from Codex (roadmap art forecast). |
| 4 | Top bar flush against the right window edge | S4 | "Prestige tier 1" sits against the right edge (visible in the screenshot). Needs a margin; M1 gotcha: use dock containers, not hand offsets, and check 1280x720 and 1024x600. |
| 5 | Unmeasured performance | Risk | See section 4. |

## 8. Playtest gate

Roadmap question: **"Can you read where people go and why they are unhappy?"**

Prompts for the director's session (suggested; edit freely):

1. Watch 1x for one full day. Can you tell where workers are going (arrive, lunch, leave) without inspecting anything?
2. Build offices on floor 4 and floor 5 with stairs to 4 only. Do you understand, from the game alone, why floor 5 stays empty?
3. Put one snack bar beside many offices. Can you see the queue and the turned-away lunches? Does the inspector tell you why the grade is amber or red?
4. Let a quarter pass at 10x. Is the settlement toast readable? Do the numbers feel fair against the open pacing item above?
5. Remove the stairs under an occupied floor. Do you understand what happened to the people (open item 3)?
6. Does 1x / 3x / 10x with Space/1/2/3 feel right? Is anything too slow or too fast?

Sign-off needed from the director before M3 starts: **[ ] playtest passed  [ ] passed with changes  [ ] not passed**, plus the four decisions in section 6.
