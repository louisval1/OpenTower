# Milestone 6 Report: Events and the Problem Feed

> Playtest-gate report per `production/roadmap.md`. Status: **built, awaiting director playtest sign-off.**
> Spec: `design/quick-specs/m6-events.md` (GDD wins on conflict). Date: 2026-12-17.
> Branch: `claude/m6-events` (uncommitted at time of writing).
> Summary: full suite green (1,155 cases in 130 suites, 0 failures, 21 orphans). Both events integration tests pass. Four evidence captures retained, each viewed; the power-cut capture shows the warning phase, not the outage. Nothing was clicked live, performance is unmeasured, and several UI and art items are not built (section 8).
> Items marked **UNVERIFIED** were not checked by running or reading the result in this session. Build facts come from the orchestrating session's brief unless a section says otherwise.

## 1. What was built

**Sim.**
- **EventDirector:** daily roll at 06:00, deterministic. Fairness guards: 4-quarter grace, one major at a time, cooldowns.
- **Major events:** fire, security scare, power cut.
- **Minor events:** pests, critic visit, time capsule.
- **ProblemFeed and EventLog** models.
- **Plant Room:** new Tier III facility, 90,000 (prevents outages).
- **Critic visit feeds the Tier IV `penthouse_critic` requirement:** Critic Suite placed, reachable, and a good review on record.
- **`transit_hub` joined the reachability check.** This was requested by the balance thread; PR 81 added the rooms.

**UI and view.**
- Problem feed dock.
- Order buttons: call brigade, call police, evacuate, hire generator, rush-clean, exterminator.
- Events log (key E).
- Auto-slow banner.
- Overlay drawing: flames, closed-floor hatching, power dimming, markers.

Tests for the new code include `tests/unit/sim/` (`event_roll`, `event_guard`, `event_ledger`, `event_log`, `event_save`, `fire_event`, `scare_event`, `power_event`, `pests_event`, `critic_event`, `capsule_event`, `problem_feed`), `tests/unit/tower/hud_format_events_test.gd` and `tests/integration/sim/events_session_test.gd`. The assertions inside each were not re-read line by line.

## 2. How to launch

Engine: Godot 4.8 (pinned). From the repo root:

```bash
godot --headless --import     # once, or class_names fail to parse
godot --path . res://src/main.tscn
```

Cloud/headless capture: see `production/qa/README.md`. The M6 captures use the `--evidence-fire`, `--evidence-power-cut`, `--evidence-events-log` and `--evidence-pests` flags (`src/main.gd`), which force an event on the hotel tower with the sim paused.

## 3. Controls

| Input | Action |
|---|---|
| E | Open or close the Events log |
| Problem feed dock, Jump | Frame the event location |
| Problem feed dock, order buttons | Call brigade, call police, evacuate, hire generator, rush-clean, exterminator |
| Banner, Dismiss | Close the auto-slow banner |
| T, F, L, Space, 1 / 2 / 3 | As M5, not re-checked here |

Live click handling of the order buttons is **UNVERIFIED**: the captures use evidence flags, not clicks.

## 4. Tests (verified this session)

Godot 4.8.stable at `/tmp/godot48/Godot_v4.8-stable_linux.x86_64`, commands from `tests/README.md`.

- `godot --headless --import`: exit 0.
- gdUnit4 full suite (`-a res://tests --ignoreHeadlessMode`): **1,155 test cases in 130 suites, 0 errors, 0 failures, 0 flaky, 0 skipped, 21 orphans.** Executed 130/130 suites, 1,155/1,155 cases. M5 ended at 867.
- Run time: 9 min 43 s (gdUnit4's own figure).
- **Exit code: not captured.** The run was started in the background and I read the log, not the code. 0 failures with 21 orphans is the documented exit 101 case, but the code itself is **UNVERIFIED**.
- Engine shutdown prints "50 ObjectDB instances were leaked" and "2 resources still in use". The orphan count (21) is the same as M5; cause still not traced.
- Not covered by automation: visual fidelity, feel, real-minute pacing, GPU performance.

### Events session test (`tests/integration/sim/events_session_test.gd`)

Both cases passed in my run.

| Case | Result | Time |
|---|---|---|
| `test_six_events_handled_versus_lost_in_two_worlds` | PASSED | 28.6 s |
| `test_natural_rolls_for_ten_quarters_give_identical_event_logs` | PASSED | 36.0 s |

- The first case runs the six kinds (fire, scare, power cut, pests, critic, capsule) in a handled world and a lost world from one fixture, per spec section 7. I confirmed the pass; I did not re-derive the per-event figures.
- The second runs natural rolls for 10 quarters twice and compares the event logs.
- The spec also asks for same `state_hash` across 1x versus 10x slicing. That check is **not included** (section 8).

### Frozen values unchanged

`tier3_session_test.gd` (2 cases: 66.4 s, 18.0 s) and `sky_tower_session_test.gd` (4 cases: 60.5 s, 0.9 s, 28.2 s, 73.7 s) all passed. Neither file has changed since its merge commit (`git log` last touches: f875b2b for M5, 253dada for M4) and `git diff HEAD` on both is empty, so the frozen assertions are the M5 ones. Passing the same assertions means the M6 wiring did not move the tier 3 or sky tower numbers.

**Caveat:** the session fixtures are staged and events are forced through the director's `force()` hook. They prove the mechanics and determinism, not whether a player would meet or enjoy these events.

## 5. Evidence (retained in `production/qa/evidence/`, each viewed this session)

| File | Shows |
|---|---|
| `m6-fire-cloud-capture.png` | Day 2 10:28, Population 19, Tier II. Attention dock: "1 urgent", "[!] URGENT Fire in 2h 30m", Jump and "Call brigade ($20,000)". A hatched closed-floor band with orange-tinted cells and six flame icons near the bottom of the tower; the lift shaft is hatched through it. Banner "Fire! Game slowed to ||." with Dismiss. |
| `m6-power-cut-cloud-capture.png` | Day 2 10:18, Population 21. Dock: "[!] URGENT Power cut in 1h 00m", Jump and "Hire generator ($8,000)". Banner "Power cut! Game slowed to ||." **This is the 1 h warning phase, not the outage.** I looked: the tower is at full brightness, people are moving and there is no dimming. The outage drawing is **not captured**. |
| `m6-pests-cloud-capture.png` | Day 2 09:53, Population 24. Dock: "1", "[~] WARNING Pests", Jump, Snooze and "Call exterminator ($4,000)". |
| `m6-events-log-cloud-capture.png` | Day 2 17:58, Funds $975,100. Events log open: "Q0 Security scare Floor 1 [X] Lost cost $0", "Q0 Pests Floor 3 [OK] Handled cost $4,000", "Q0 Fire Floor 1 [OK] Handled cost $20,900", each with Jump, an "All" filter drop-down and Close. The funds figure matches $1,000,000 less $4,000 and $20,900. |

**Observed limits:**
- **Flames and hatching** are visible and readable. The hatched band spans two floor labels, so which floor it covers is clearer from the log (floor 1) than from the picture.
- **The banners read "slowed to ||"** because the evidence scene is paused. `events.json` sets `auto_slow_to` to 3, and `event_director.gd` only lowers a speed above 3. So the real banner at 10x, and the slowdown itself, are **UNVERIFIED** (only code read, not run).
- **Pests marker:** I could not pick out a distinct pest marker on floor 3 in the capture. Whether markers draw is **UNVERIFIED** by sight.
- **Dock covers the left of the tower** (translucent panel over floors 3 to 6) and the Events log covers the middle of the building. Both are readable; layout is S3/S4 at most.
- All captures are at Tier II with Population under 30, forced scenes, not natural play.
- Not captured: power outage (dimming), a critic visit, time capsule, a scare evacuation, any evidence of the Plant Room, or the dock with several events at once.

## 6. Performance

**Unmeasured.** No benchmark was run for the event overlay, the feed or the director, and the container has no GPU, so no frame-rate claim. The only timing is the integration test wall clock (section 4).

## 7. Open director decisions

1. **Spec section 11 decisions:** the recommended option was taken for each. None has been confirmed by the director. These include the Plant Room as a new facility, the auto-slow speed per `events.json`, the time capsule fallback trigger if basements are not buildable, and the 4-quarter grace. Decision 10 notes that loops and loop-feel disagree on auto-slow; the build follows `events.json`.
2. **Registry candidates** (`grace_quarters`, `funds_floor`, `brigade_cost`, `critic_pass_score`, `critic_good`, `plant_room`, `event_daily_chance`, `fire_response_p`, `critic_score`) need a director yes.
3. **Carried from M5:** the rent baseline and the C-6 upkeep growth conflicts with `design/loops/core-loops.md` are still unresolved.

## 8. Known issues and gaps

No bug files are filed in `production/qa/bugs/`. Severities are proposals. Items below come from agent reports unless marked.

| # | Issue | Proposed | Notes |
|---|---|---|---|
| 1 | Landmark tier check not built | Gap | Deferred to M7; the Sky Garden room is missing. **UNVERIFIED** by me. |
| 2 | Transit "below" floors rule not built | Gap | Pending art. **UNVERIFIED.** |
| 3 | Glossy icons for `plant_room`, `penthouse_critic`, `transit_hub` | Gap | Listed in `PENDING_ART_IDS` (`tests/unit/tower/hud_glossy_icons_test.gd`), which I confirmed. The list also holds `condo`. |
| 4 | L-variant Critic Suite never got the neighbour penalty in the test | Test gap | **UNVERIFIED.** |
| 5 | `state_hash` 1x versus 10x equality check not included | Test gap | Spec section 7(g) asks for it. The determinism checked is rerun-versus-rerun only. |
| 6 | Events log Jump goes to x=0 | S3 | Not tested by me. |
| 7 | Feed filter chips, strike-through animation and slide-in not built | Gap | The log has a drop-down "All" filter (seen in capture). |
| 8 | Feed text has no param substitution | S4 | **UNVERIFIED.** |
| 9 | No live click-through of the order buttons | Gap | Captures use flags. |
| 10 | Power-cut outage drawing not captured | Evidence gap | Section 5. |
| 11 | 21 orphan nodes in the suite | Risk | Exit 101 expected; not traced. |

Other gaps:
- **Performance unmeasured** (section 6).
- **Pacing with a human unmeasured:** the integration tests use staged fixtures and forced events.

## 9. Playtest gate

Roadmap question: **"Are events tense but fair?"** Do events create pressure the player can answer with orders and good building, without a loss that feels random or unavoidable?

Prompts (suggested; edit freely):
1. Did a warning give you enough time to act, and did you know what to do?
2. Did you ever lose something you could not have prevented?
3. Did the game slowing on a major event help or irritate you?
4. Did you find the Events log (E), and did it tell you what happened?
5. Did the critic visit make you rebuild or clean anything?

Sign-off needed: **[ ] playtest passed  [ ] passed with changes  [ ] not passed**, plus the section 7 items.
