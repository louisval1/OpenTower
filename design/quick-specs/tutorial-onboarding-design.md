# Quick Spec: Guided First Session (Tutorial Content and Pacing)

> Status: draft for director review. Owner: game-designer. Scope: WHAT is taught, in what order, with what
> triggers and numbers. The presentation (overlays, highlights, skip and replay UI) belongs to the
> ux-designer's separate spec; this file only states the rules the presentation must honour (section 7).
> GDD sections 3, 5, 6, 7, 8b and the M2-M5 quick-specs win on any conflict. Every number and every string
> below is a **key in data**, never a literal in code.

## 1. Goals and non-goals

**Goals (MDA target: Discovery and Challenge-as-mastery; SDT: Competence first, Autonomy second).**
1. A new player builds a working small tower, watches it fail in a readable way, fixes it, and sees a
   quarterly report, in about 15-20 real minutes. Pillar 3 (calm, readable, fair): no step punishes.
2. Teach **cause and effect**, not menus: each lesson is "I changed X, the tower answered Y".
3. Introduce one idea per step (scaffolded challenge). A step is only added to the live list if the build can
   do it today; everything else is `gated` with the milestone it needs and is skipped silently (section 3).
4. Hand over to sandbox with the tower the player built, funds intact, and a clear next goal (Tier II).

**Non-goals.** No new mechanics. No story or lore. No forced win/fail: the tutorial cannot be lost
(funds cannot reach zero because the seed is generous and refunds exist). No real-time waiting longer than 45 s
anywhere. No hand-holding that moves the camera without the player's consent. No tuning of sim numbers: the
tutorial reads the real sim; it never fakes stress or income (the only scripted thing is the clock and a
staged starting tower).

## 2. What exists today (checked in `src/` and `assets/data/`, 2026-12-17)

| System | State | Evidence | Tutorial consequence |
|---|---|---|---|
| Floors, lobby, office, apartment, snack bar, stairs | built (M1-M2) | `facilities.json`, `build_controller.gd` | Steps T01-T05 live |
| Clock, speeds 0/1/3/10, quarter settlement, ledger | built (M2) | `sim_clock.gd`, `Simulation.quarter_settled` | Fast-forward steps live |
| Stress per person, tint, facility cause counters, grades | built (M2) | `stress_model.gd`, `evaluation.gd`, `hud.gd` `cause_scores` | Reading stress live via facility panel and people tint |
| Lifts, lift editor, lift overlay, waits | built (M3) | `lift_system.gd`, `lift_editor.gd`, `lift_overlay_toggled` | Live |
| Tower report, Finance report, tier check, tier panel | built (M4) | `tier_state.gd`, `tower_report_toggled`, `tier_changed` | Live (tier II only) |
| Hotel, cleaning crew, security post, service lift | built (M4) | `facilities.json` tier 2 | Not taught (out of scope; unlocked after the tutorial) |
| Stress **overlay** (colour per floor) | NOT built (only the lift-wait overlay exists) | ux-spec 3.6 lists it | Step T08 uses people tint plus facility panel; overlay variant is `gated: stress_overlay` |
| **Problem feed** (left dock "Attention") | NOT built | ux-spec 3.3; no feed code in `src/ui` | T09, T10 `gated: problem_feed`; fallback toast is allowed (section 5) |
| Sky lobby, express lift, escalator, visitors | not built (M5) | not in `facilities.json` | Not taught |
| **Tenant Wishes** | NOT built | GDD 8b; no `wish` code in `src/` | T14 `gated: tenant_wishes` (needs the Wishes milestone, after M5; unlock tier II) |
| Events (fire, power cut) | not built | GDD 10 | Not taught |

Gate flags live in `tutorial.json` as `requires: ["problem_feed"]` etc. Each flag is set true by the system's
own bootstrap (`Capabilities.has("problem_feed")`), so shipping a system lights its step with no tutorial edit.

## 3. Step list overview

Sequence (live steps 12, gated 3, optional 1). `T` = tutorial step id. Chapter names are copy keys.

| Id | Chapter | Teaches | Status |
|---|---|---|---|
| T01 | A. Ground | Camera, selecting, the five top-bar numbers | live |
| T02 | A. Ground | Extend a floor (Floor tool, drag) | live |
| T03 | A. Ground | Place an Office Suite | live |
| T04 | A. Ground | Unreachable: why floor 5 stays empty; Stairs | live |
| T05 | A. Ground | First morning: people arrive, income idea, speed controls | live |
| T06 | B. Vertical | Build a Lift (segments, car) to reach floor 6 | live |
| T07 | B. Vertical | Watch a queue; Lift overlay | live |
| T08 | B. Vertical | Tune the lift in the editor (cars, stops, modes) | live |
| T09 | C. Reading | Reading stress: tint, facility panel, cause counters | live (overlay variant gated) |
| T10 | C. Reading | The problem feed: Attention rows, Jump | gated: `problem_feed` (M-UI feed) |
| T11 | D. Rating | Quarterly settlement: finance report, grades | live |
| T12 | D. Rating | Fix a red or amber facility, see it improve | live |
| T13 | E. Growth | Prestige tiers: Size, Standing, Build, hold of 2 quarters | live |
| T14 | E. Growth | Tenant Wishes: read a wish, meet it | gated: `tenant_wishes` (Wishes milestone, after M5) |
| T15 | F. Handoff | Sandbox hand-over, optional goals | live |
| T16 | Optional | Snack bar and lunch relief (Standing lever) | live, optional |

Order note: stress reading (T09) comes after the player has *felt* a lift queue (T07-T08), so the numbers
explain something already seen (Flow: challenge before explanation). Wishes sit last because they unlock at
tier II and are optional by rule (GDD 8b, P3).

## 4. Step definitions

Common fields per step (all in `assets/data/tutorial.json`, key path `steps.<id>.*`):
`goal_key` (copy), `action_key` (copy), `trigger` (event name, section 6), `pause` (policy, section 6.2),
`hint_keys` (3 escalating), `stuck_s` (seconds before hint 1), `seed` (staged-state id), `funds` (override).
Copy keys follow `tutorial.<id>.title|body|action|hint1|hint2|hint3|done`. Event names are in section 6.

**Staged states** (`tutorial.json` `seeds`): `s_start` = lot, lobby x 30 width 60 (existing
`rules.start_lobby_*`), `funds` = `tutorial_start_funds` (default 220000, range 120000-400000), clock = day 0
at `tutorial_start_minute` (default 1200 = 20:00, so the first 06:00 move-in is 10 game hours away, 5 real
seconds at 10x), `random seed` = `tutorial_seed` (fixed, so every player sees the same morning).
Later seeds are the *player's own tower* unless stated.

### T01 Look around
- Goal: orient; know where funds, time, speed, build bar are. Action: pan or zoom once, click the top-bar funds
  and clock (a hover is enough). Trigger: `camera_moved` AND `hud_numbers_inspected` (2 of 5 numbers hovered).
- Start: `s_start`, paused. Funds seed shown. Hints: `stuck_s` 20: "Drag with the middle mouse button";
  40: highlight the camera help; 70: offer "Skip this step" chip (any step may be skipped, section 8).
- Pause: sim paused (clock does not tick). Keys: `tutorial.t01.*`.

### T02 Raise a floor
- Goal: floors are the ground of everything; you pay per cell. Action: choose Floor, drag a run of at least
  `t02_min_cells` (default 30) cells on floor 1 above the lobby. Trigger: `placed` with
  `def_id == "floor"`, run length >= `t02_min_cells`, floor index 1.
- Funds: cost shows live in the cost tag (30 cells x 150 = 4,500 by default catalog).
- Hints: 20 s "Open the Structure tab"; 40 s ghost-arrow on floor 1; 70 s auto-place chip (places for player,
  logged as `assisted`). Failure reasons surfaced from `TowerModel.Result` (NO_FUNDS, NO_SUPPORT) with plain text.
- Pause: sim paused (building works while paused, M2 3.1).

### T03 Place an Office Suite
- Goal: an office is income (rent) and people (6 workers). Action: place one Office Suite on floor 1.
  Trigger: `placed` `def_id == "office"`, any floor >= 1 that is within stairs reach.
- Teach in `done` copy: tooltip fields Cost, Upkeep, Income, Likes/Dislikes (ux-spec 4.4); "an Office Suite
  makes about $5,000 a quarter before upkeep". Number comes from `facilities.json`, not copy.
- Hints: 25 s open Work tab; 50 s highlight the floor; 80 s assist. Pause: paused.

### T04 Stairs and the unreachable floor
- Goal: floors above the stairs limit cannot be reached; stairs are slow but cheap. Action: place a second
  floor row and an Office Suite on floor 2, then Stairs linking floor 1 to 2 so the floor-2 office is reachable.
  Trigger: `placed stairs` AND `facility_reachable` (route exists from the lobby) for the floor-2 office.
- Teach: the info panel line "No tenants: unreachable" (M2 5.2) is shown on the floor-2 office *before* stairs
  exist; it disappears after. Also mention the stairs limit `stairs_max_floors` (4) as copy variable
  `{stairs_max_floors}`.
- Stuck: player builds stairs on the wrong floor pair: hint 1 explains that stairs link `cell.y` and `cell.y+1`;
  hint 2 draws the footprint; hint 3 assist-places. Pause: paused.

### T05 First morning
- Goal: see the cause of income and learn speed controls. Action: select speed 10x, press it until the clock
  reads 09:00 on day 1 (auto-stop at `t05_stop_minute` = 540 of day 1; one auto-pause only). Trigger:
  `clock_reached` day 1 minute >= `t05_stop_minute` with `population >= 1` (tenants moved in at 06:00).
- Real time: 20:00 day 0 to 09:00 day 1 = 780 game minutes = 6.5 s at 10x, 21.7 s at 3x. Both are fine.
- Teach: workers walk to the office at 08:00-09:00 (jitter), population number appears in the top bar.
- Hints: `stuck_s` 15, "Press 10x"; 30, highlight 10x and pause buttons. Pause: the sim runs at the speed the
  player picked; step auto-pauses at the stop minute (policy `run_until`).

### T06 Build a lift
- Goal: lifts reach floor 5 and above; a lift is segments plus cars; cost scales with floors. Action: build a
  shaft from floor 0 to floor `t06_target_floor` (default 6), then an Office Suite on that floor (with the
  floor slab). Trigger: `shaft_usable` (>= 2 segments, >= 1 car) AND `placed office` on floor >= 5 AND
  `facility_reachable` for it.
- Seed funds check: lift 6 segments x 2,500 + 1 car 8,000 = 23,000. The tutorial funds cover T02-T08 with
  at least `tutorial_funds_floor` (default 40,000) left. Test AC-5 asserts this against the catalog.
- Teach: a lone segment is unusable (M3 3.1); the lift editor opens after placement (ux-spec 4.5).
- Hints: 30 s "Transport tab, Lift"; 60 s explain drag per floor; 90 s assist. Failure reasons: TOO_TALL,
  NO_SUPPORT with a plain sentence each. Pause: paused.

### T07 Feel the queue
- Goal: lifts have waits; waits make people unhappy. Action: turn on the Lift overlay (L) and run the
  `weekday_morning` peak at 10x to `t07_stop_minute` (day 1, 09:30 = 570). Because the staged tower should
  show a visible queue, T06 asks for **one extra office on the lift floor** and the staged seed raises
  workers via `tutorial_extra_floor_offices` (default 2 more offices placed by the script, funded by the
  tutorial, flagged `scripted`). Trigger: `lift_overlay_toggled(true)` AND `queue_seen` (>= `t07_min_queued`,
  default 4, people in one shaft queue at any minute, from the `lift_event` stream).
- Real time: at most 6 s at 10x. If no queue forms by the stop minute (player over-built cars), the script
  runs the afternoon `down_peak` window (16:00-19:00) once, else shows `t07.noqueue` and continues.
- Hints: 20 s "Overlay button, top bar"; 45 s highlight the busy floor. Pause: `run_until` stop minute.

### T08 Tune the lift
- Goal: cars, stops and modes change waits. Action: open the lift inspector (select a shaft), add one car,
  and set the morning block to `up_peak` (already default for the weekday morning in data, so the action is
  "confirm and add a car"). Trigger: `lift_config_changed` with `cars` increased AND `wait_improved`:
  `lift_avg_wait_s` over the next simulated peak (re-run T07 window at 10x, auto) is at least
  `t08_wait_gain_pct` (default 15 percent) lower than the T07 value, or `t08_retry_max` (2) tries reached.
- Teach the capacity aid (M3 FL3) and "stops: lowest and highest are always stops".
- Fail-soft: if the wait did not improve, copy `t08.nogain` suggests stops or a second car; the step still
  completes after `t08_retry_max` (cannot get stuck). Pause: paused while editing; `run_until` for the re-run.
- Note: the re-run replays the same morning from a **snapshot** taken at T07 start (section 8.2), so the
  comparison is fair and costs no real time beyond 6 s.

### T09 Reading stress
- Goal: an unhappy tenant has a *cause*. Action: click a person with the stress tint "uneasy" or "angry"
  (the staged morning guarantees one), then read the facility panel cause counters (`wait_minutes`,
  `long_stress`, `crowd_stress`, `failed_trips`). Trigger: `person_selected` with tint >= uneasy AND
  `facility_panel_opened` with cause rows visible for >= `t09_read_s` (default 3 s real, not game).
- Teach in copy: stress bands Calm 0-29, Uneasy 30-59, Stressed 60-79, Furious 80+ (values read from
  `simulation.json` `tint_uneasy`, `tint_angry`, not typed); the four sources; "shape, not colour alone".
- Gated variant `requires: ["stress_overlay"]`: also toggle the Stress overlay (O). Without it the step is
  complete on the two triggers above.
- Stuck: no uneasy person (everything calm): the script nudges by pausing at the peak minute and highlighting
  the longest queue's tenant; hint 3 force-selects. Pause: paused (reading step; the sim is held at the peak).

### T10 The problem feed (gated: `problem_feed`)
- Needs the feed UI (ux-spec 3.3). Goal: you can always see trouble coming. Action: open "Attention", read a
  warning row (long queue or unhappy tenants), press **Jump**. Trigger: `feed_row_jumped`.
- Until the feed exists: replaced by a **toast stand-in** (`t10.fallback`) that names the worst facility using
  the same query as `main.gd` "lowest settled score" and focuses the camera on click; the trigger is
  `fallback_jump_used`. Pause: paused.

### T11 The quarterly rating
- Goal: every quarter ends with a settlement and a green/amber/red grade per facility. Action: fast-forward
  (10x) to the end of the quarter; open the Finance report from the settlement banner and the Tower report.
  Trigger: `quarter_settled(0)` AND `finance_report_toggled(true)` AND `tower_report_toggled(true)`
  (both opened once, any order).
- Real time: from 20:00 day 0 the quarter 0 end is at day 4 midnight = 4,560 game minutes: 38 s at 10x. The
  step offers the **Skip ahead** button after `t11_ff_wait_s` (default 10) which runs the remaining minutes
  *headless* in one frame budget (as `main.gd` "steps until N quarters settle" does), capped at
  `t11_ff_max_minutes` (6,000); the result is identical to real stepping (determinism, M2 5.10).
- Teach: net = rent + sales - upkeep; grade bands from `green_min` 65, `amber_min` 40 (read from data);
  "Grey = no data yet". Settlement auto-pauses (existing banner behaviour). Pause: `run_until` quarter end.

### T12 Fix what the rating says
- Goal: close the loop: rating, cause, fix, better rating. Action: pick the lowest-scoring facility (from the
  Tower report list), apply one fix (add a car, add a stop, add Stairs, or place a Snack Bar within reach),
  then run to the next quarter end. Trigger: `quarter_settled(1)` with that facility's `last_score` greater
  than its quarter-0 score by at least `t12_min_gain` (default 3 points) **or** grade improved; else
  after `t12_retry_max` (1) extra attempt, accept any quarter-1 settlement (never block).
- The script makes sure there is one fixable weakness: `s_t12_weak` stages the floor-6 office with a long
  wait (the player's own tower; the script only checks, it does not edit the player's tower).
- Real time: one quarter = 4 days = 5,760 minutes = 48 s at 10x, headless skip as in T11.
- Hints: 30 s point at the cause counters; 60 s name the likeliest fix from the largest counter via
  `HudFormat.cause_scores`; 90 s offer the assist (add one car, logged `assisted`). Pause: paused when the
  player edits, `run_until` for the quarter.

### T13 Prestige tiers
- Goal: tiers need Size, Standing and Build together, held for 2 quarters (GDD 5). Action: open the Tower
  report requirements tab; click the Size row and the Build row of tier II. Trigger: `tower_report_tab`
  ("requirements") AND two `requirement_row_inspected`.
- Teach with the player's real numbers: "Size 36 / 250", "Content x %", "Hold 0 / 2" (all read from
  `TierState` and `prestige_tiers.json` rows; copy variables, no literals). Tier II needs no Build item.
- Optional demo `t13_demo` (default on): load the staged seed `s_tier2_ready` (260 workers via 44 offices,
  already settled, `hold_count` 1), run 1 quarter silently, and show the unlock panel from `tier_changed`
  with the real grant (150,000 from data). A second ~40 s of real time at 10x or 0 s headless. The player's
  own tower is preserved separately and restored afterwards; the demo is clearly labelled "Preview".
- Pause: the unlock panel already auto-pauses (`tier_changed` contract, M4 3.2). Hints at 30/60/90 s.

### T14 Tenant Wishes (gated: `tenant_wishes`)
- Needs the Wishes milestone (after M5; GDD 8b "built after M2's stress model", core-loops section 6) and tier II.
  Goal: a tenant tells you a small concrete ask; meeting it is optional and relieves stress.
  Action: read the speech bubble on a staged facility, open its info panel, then meet the wish by one build or
  lift edit (the staged wish is `food_nearby`, "A Snack Bar within 5 floors"). Trigger: `wish_opened`
  seen (bubble hovered) AND `wish_granted` for that wish.
- Staged state `s_wish`: scripted spawn of exactly one wish (not rolled), using the real rule and relief
  (`wish_grant_relief` -15, `wish_lifetime_days` 2). The lifetime clock is frozen for the tutorial
  (`t14_lifetime_frozen` true) so it cannot expire during teaching. A second teaching beat dismisses a
  second staged wish to show the +2.5 cost (`wish_dismiss_stress`), then ends: `wish_dismissed` seen once.
- Never block: if the player ignores both for `t14_give_up_s` (60) the step completes with copy
  `t14.optional`; wishes never gate progress (GDD 8b). Pause: paused for reading; `run_until` next
  `hour_changed` for the grant check (grants check at each hour tick).

### T15 Hand-over to sandbox
- Goal: freedom. Action: read the closing card: current funds, tier goal progress, "what to try next"
  (two optional goals: reach 250 people; build a Snack Bar on the office floor). Press Continue.
  Trigger: `continue_pressed`. Funds are kept as is; **if funds < `handover_min_funds`** (default 60,000) the
  tutorial grants the difference as a ledger line `tutorial_grant` so a first mistake never traps the player.
- Sets `tutorial_state = completed`, unlocks the Skip/Replay entry in the pause menu. Pause: paused.

### T16 Lunch relief (optional, live)
- Offered between T09 and T11 as a side card, never forced. Goal: services reduce stress (Snack Bar relief
  `lunch_relief` 12). Action: place a Snack Bar, run lunch (12:00 jitter 60) once. Trigger: `lunch_served`
  count >= 1 for that bar. Real time: lunch hour 12:00-13:30 = 90 game minutes, 0.75 s at 10x. Pause: as T05.

## 5. Failure and stuck handling (all steps)

- **Hint ladder** per step: hint1 at `stuck_s`, hint2 at `2 x stuck_s`, hint3 (assist offer) at `3 x stuck_s`.
  `stuck_s` default 20-30 by step (data). Hints are text plus a highlight request to the ux layer; the assist
  only places what the step needs and is logged `assisted:<step>`. Idle means no accepted input and no change
  in `TowerModel.version`; a hover or pan resets nothing.
- **Wrong action is not a failure.** Anything the player does that is legal stays; the step watches its trigger
  continuously, so a different valid route to the goal still counts (for example an Office on floor 3 instead
  of 2). Illegal placements show the reason line (ux-spec 3.8) and a step-specific hint when the reason is the
  common one (`t04.nosupport`).
- **Funds floor.** After any step the script checks `funds >= tutorial_funds_floor`; if the player overspent
  the script grants `t_regrant` (ledger line `tutorial_grant`, max `tutorial_regrant_max` = 2 times).
- **Undo is encouraged.** Ctrl+Z is mentioned at T02 and Undo refunds 100 percent (GDD 9), so experimentation
  costs nothing.
- **State drift.** If the player bulldozes the facility the step relies on, the step reverts to its start
  (`step_regress`), never to a prior step, and the copy says "No problem, try again".

## 6. Triggers, pause rules and real-time budget

### 6.1 Event names (a thin `TutorialProbe` maps these to existing signals; programmers hook here)

| Event | Source today | Payload |
|---|---|---|
| `placed`, `bulldozed`, `undone` | `TowerModel.changed`, `place*`/`bulldoze` results | def_id, cell, width, floor |
| `funds_changed` | `TowerModel.funds_changed` | funds |
| `facility_reachable` | `FacilityState` reachable flag after `sync_with_model` | placement uid |
| `shaft_usable` | `LiftSystem` shaft with >= 2 segments and >= 1 car | shaft uid |
| `lift_config_changed` | lift editor save, `shaft_selected` context | shaft uid, cars, stops, modes |
| `lift_overlay_toggled` | `Hud.lift_overlay_toggled` | on |
| `queue_seen` | `Simulation.lift_event` stream, queue length | shaft, floor, length |
| `clock_reached` | `Simulation.minute_ticked` | day, minute |
| `person_selected`, `facility_panel_opened` | `BuildController.selection_changed` | uid, tint |
| `quarter_settled` | `Simulation.quarter_settled` | quarter, ledger |
| `tower_report_toggled`, `finance_report_toggled` | `Hud` signals | on |
| `tower_report_tab`, `requirement_row_inspected` | NEW (Tower report window) | tab, row id |
| `tier_changed` | `Simulation.tier_changed` | tier, grant |
| `feed_row_jumped` | NEW (problem feed) | row id |
| `wish_opened`, `wish_granted`, `wish_dismissed`, `wish_expired` | NEW (Wishes) | wish id, facility |
| `lunch_served` | M2 snack bar state | placement uid |
| `camera_moved`, `hud_numbers_inspected`, `continue_pressed` | NEW (UI) | none |

The probe is read-only: it never changes sim state except through the scripted staging in section 8.

### 6.2 Pause policy (field `pause`)
- `paused`: sim speed 0 for the whole step; building, editing and reading all work (M2 3.1). Used for every
  build and reading step, so the player can never be punished while learning.
- `run_until`: sim runs at the player's chosen speed (default 10x) until a stop minute or event, then
  auto-pauses once. Used by T05, T07, T11, T12, T14 grant check.
- `free`: no tutorial control (sandbox after T15).
- The tutorial pauses the sim on entering any `paused` step and restores the player's previous speed on exit;
  the player may unpause in a `paused` step, in which case the tutorial does not fight it (a pause is a
  default, not a lock) but shows nothing new until the trigger is met.

### 6.3 Real-time budget (defaults; keys in `tutorial.json` `budget`)

| Step | Game time | Real time at 10x | Cap |
|---|---|---|---|
| T05 first morning | 780 min | 6.5 s | 25 s at 3x |
| T07 queue | 30-180 min | 1.5-9 s | 12 s |
| T08 re-run | same window | 1.5-9 s | 12 s |
| T11 quarter 0 | 4,560 min | 38 s | skip after 10 s |
| T12 quarter 1 | 5,760 min | 48 s | skip after 10 s |
| T13 demo | 5,760 min | 48 s or 0 (headless) | skip after 10 s |
| Total waiting | | about 2.5 min | `budget.max_total_wait_s` 240 |

Target total session: 15-20 real minutes of which waiting is under 4 minutes; the rest is player decisions.

## 7. Contract with the ux-designer (what they own vs what this spec supplies)

This spec supplies, per step: title, body, action line, three hints, done line (copy keys), the highlight
**targets by UI name** (`top_bar.funds`, `top_bar.speed`, `build_bar.tab.structure`, `tool_strip.overlays`,
`lift_inspector`, `right_dock.facility_panel`, `left_dock.feed`, `tower_report.requirements`), the trigger,
and the pause policy. The ux-designer owns how highlights look, how Skip/Replay chips appear, and whether a
step card is a dock, a banner, or a ghost arrow. Open item for both: the **step card must never cover** the
build bar or the item the step names (ux-spec 3.1).

## 8. Scripted versus sandbox, snapshots, skip and replay

### 8.1 Split
- **Scripted (the tutorial controls it):** the starting funds and clock (T01-T02), the staged morning
  (fixed seed, same crowd every run), the stop minutes (T05, T07, T11), the one-time offices in T07, the
  `s_t12_weak` check, the demo tower (T13) and the staged wishes (T14). Everything scripted is flagged
  `scripted` in the ledger and logs so analytics never confuses it with player play.
- **Sandbox (player decides):** where and what to build, which fix to apply, how many cars, when to unpause,
  camera. The step list only observes. No scripted state ever edits the player's tower silently; it either
  asks first ("Add two offices to see a queue?") or uses a separate preview tower (T13, T14).

### 8.2 Skipping real-time waits
1. Speed **10x** is the default for `run_until` steps (120 game min per real second).
2. **Headless fast-forward** for quarter steps: step the sim without rendering up to `t11_ff_max_minutes`
   per press; deterministic and identical to real stepping (M2 5.10, M4 7e).
3. **Snapshot and replay**: a `TowerSnapshot` (placements, funds, clock, RNG state) is taken at T07 start,
   T11 start and T12 start so T08 and T12 comparisons replay the same crowd. A snapshot is dropped at step
   exit; it is never offered as a save.
4. Start clock at 20:00 (`tutorial_start_minute` 1200) so the first morning arrives in seconds. Quarter 0 is
   shorter than a normal quarter (as in M2 3.1); copy says "your first quarter is short".

### 8.3 Skip and replay rules (rules only; widgets are the ux-designer's)
- First launch (`tutorial_state == unseen`): offer "Guided first session" or "Straight to sandbox"; neither
  is default-forced. Declining sets `tutorial_state = skipped`, starts `s_sandbox` (start funds from
  `facilities.json` `rules.start_funds`, 1,000,000), and never asks again automatically.
- Per-step skip: always available after `skip_after_s` (default 10 s) on the step; a skipped step is applied
  by its **auto-complete**: if the step's required end state does not exist, the script builds it only after
  confirmation, else the following step's precondition fails and it is skipped too (rule `skip_cascade`).
- Quit mid-tutorial: state `(step id, snapshot id, assisted flags)` is saved on exit and resumed at the same
  step start (not mid-step). Resume dialog: "Continue" or "Leave tutorial and keep this tower".
- Replay (pause menu, any time after the first launch): starts a **new** tutorial tower (never overwrites the
  player's sandbox). Completed steps may be marked as known and fast-pathed if `replay_fast` is on.
- Tutorial-awarded money (`tutorial_grant`) is not carried into new sandbox saves; leaving the tutorial keeps
  the tower and its funds as is.
- A save made during the tutorial carries `tutorial_state` and the data version. If `tutorial.json` changes
  its step ids, old saves jump to the nearest step start.

## 9. Data keys

`assets/data/tutorial.json` (snake_case; owner game-designer; loaded by a new `TutorialConfig`, like `SimConfig`):
- Global: `enabled`, `tutorial_seed`, `tutorial_start_funds` (220000; 120000-400000, curve), `tutorial_start_minute`
  (1200; 0-1439, gate), `tutorial_funds_floor` (40000), `tutorial_regrant_max` (2), `handover_min_funds` (60000),
  `skip_after_s` (10), `replay_fast` (false), `budget.max_total_wait_s` (240).
- Per step: `steps.<id>.{requires[], pause, trigger, stuck_s, seed, funds, stop_minute, gain_pct, retry_max,
  min_cells, min_queued, read_s, ff_wait_s, ff_max_minutes, lifetime_frozen, give_up_s}` as named above.
- Gates: `capabilities` map (`problem_feed`, `stress_overlay`, `tenant_wishes`) each with `needs_milestone`.
- Copy: `assets/data/text/tutorial_strings.csv` (or the project's localisation table), keys
  `tutorial.<id>.title|body|action|hint1|hint2|hint3|done|fallback|nogain|noqueue|optional`. Copy may use
  placeholders `{stairs_max_floors}`, `{funds}`, `{size}`, `{size_gate}`, `{hold}`, `{hold_gate}`, `{grant}` filled
  from live data; no figure is typed into copy.
- Rule: the tutorial never overrides a sim or catalog number. It only chooses *when* to look at them.

## 10. Edge cases and degenerate play

| Case | Handling |
|---|---|
| Player spends all funds in T02-T04 | Funds floor re-grant (section 5), max twice, then hint only |
| Player builds the lift before stairs | Allowed; T04 trigger is "floor-2 office reachable by any route" |
| Player never makes a queue (one huge lift) | T07 `noqueue` copy; step completes at the stop minute; T08 uses afternoon peak |
| All tenants calm in T09 | Script picks the tenant with highest daily peak, selects it for the player |
| Player opens Tower report before it is taught | Neutral: counts toward the trigger when T11 starts |
| Player bulldozes the lift mid-T08 | `step_regress` to T08 start; funds refunded 50 percent as normal |
| Grade is GREY at quarter end (too few samples) | T11 copy `t11.grey` explains "no data yet"; T12 chooses the next weakest rated facility |
| No facility is amber or red at T12 | The script's `s_t12_weak` check stages one (by asking to add one more office floor first) |
| Skipping T13 and T14 | Allowed; tier info stays discoverable in the top bar and Tower report |
| Speed 10x causes a frame budget miss | Existing `max_steps_per_frame` discards surplus; clock slows, never freezes |
| Tutorial funds leak into sandbox economy | Only `tutorial_grant` lines; flagged; excluded from analytics balance runs |
| Wishes released while tutorial is old | `requires` flag lights T14 on its own; old saves resume at nearest step |

## 11. Acceptance criteria

**Functional (automatable, `tests/unit/tutorial/` and `tests/integration/tutorial/`)**
1. AC-1 Step table: every step with `requires` of an unavailable capability is skipped with no error; a
   missing capability never reaches the UI (`test_tutorial_gates`).
2. AC-2 Trigger mapping: each live step's trigger fires exactly once from a scripted action list on the real
   `TowerModel` and `Simulation` (`test_tutorial_triggers`); event names match section 6.1.
3. AC-3 Determinism: the staged morning (seed `tutorial_seed`) produces the same population, queue peak and
   quarter-0 ledger across two runs and across step slicing (`test_tutorial_determinism`).
4. AC-4 Real time: the scripted run T01-T15 on the greedy script uses at most `budget.max_total_wait_s` of
   simulated real time at 10x (`game_minutes / (120 * 60)` per wait step, sum <= 240 s).
5. AC-5 Money: with the default catalog the seed funds afford T02-T08 with at least `tutorial_funds_floor`
   left, so no regrant occurs on the golden path (`test_tutorial_budget`).
6. AC-6 No dead end: for every step and every legal state tested by a random-action fuzz of 200 actions, the
   step can still be completed or skipped (no stuck state).
7. AC-7 Skip and resume: quitting at any step start and reloading resumes at that step; skipping a step
   never leaves a later step with an unmet precondition (`skip_cascade`).
8. AC-8 Data-driven: a grep of `src/` finds no literal copy or numeric tutorial constants; changing
   `tutorial_start_funds` in the data changes the opening funds.
9. AC-9 Isolation: after T15, the player's tower and funds are byte-identical to the tower at the end of
   T12 plus the T13/T14 side effects declared in the log; the preview tower is discarded.

**Experiential (playtest; evidence retained in `production/qa/evidence/`, UI and visual stories need
screenshots per coding standards)**
- E1 A first-time player completes the tutorial unaided in 15-20 minutes (median), 90 percent in under 30.
- E2 At T09 at least 4 of 5 testers can answer "why is this tenant unhappy?" from the panel without help.
- E3 At T12 at least 3 of 5 testers say the fix helped *because* of the cause they read, not by accident.
- E4 No tester reports a wait that felt like nothing was happening (the longest idle gap < 15 s).
- E5 No tester feels the tutorial blocked their own idea (Autonomy check); "Skip" was findable.

## 12. Playtest checklist (5 players: 2 new to the genre, 3 with sim experience)

1. Record: time per step, hint level reached (0-3), assists, undos, skips, funds at each step end.
2. T01-T03: can the player name the five top-bar numbers afterward? Did they find the Floor tool alone?
3. T04: did "unreachable" read as a state or as a bug? Did anyone place stairs on the wrong pair?
4. T05: did 10x feel safe? Did anyone miss the auto-stop?
5. T06-T08: did the player understand segments and cars? Did adding a car change the felt wait?
6. T09: could they point to the cause counter that explains a tenant's stress? Colour-blind check (shape cue).
7. T11: did the grey/green/amber/red legend land? Could they say what "net" means?
8. T12: did they choose the fix from the cause, or at random? Did the grade improve?
9. T13: could they state the three things a tier needs and the hold of two quarters?
10. T14 (when built): did the wish feel like a request, not a chore? Any guilt on dismiss?
11. T15: did they know what to do next? Did they feel they had been "told" or "shown"?
12. Skip and replay: start, quit at T07, resume, replay later. Any lost state?
13. Pillar 3 check (calm, readable, fair): did any step produce panic or confusion we should soften?
14. Log failures into the sprint backlog tagged `tutorial`; re-run after each content tuning pass.

## 13. Open questions for the director

1. **Start funds.** Tutorial seed 220,000 versus the sandbox 1,000,000: acceptable that the handover tower is
   funded by a smaller sum, or should T15 top up to the sandbox start? (Recommended: no top-up; keep the
   challenge; `handover_min_funds` is the safety net.)
2. **Clock start 20:00 day 0** shortens the first quarter. OK to accept a short quarter 0 in the tutorial only?
3. **T13 demo**: is a staged "preview" tower (tier II awarded in about 40 s) acceptable, or should T13 be
   read-only until the player earns tier II in sandbox? (Recommended: preview, labelled.)
4. **Assist placement** (the game builds for the player after 3x `stuck_s`): keep, or hint-only?
5. **Wishes order.** Taught last because they unlock at tier II; if the Wishes milestone lands early, do we
   move T14 before T13 to teach "wishes explain amber facilities" first?
6. **Replay cost.** Replay uses a fresh tower; should it grant tutorial funds again or the sandbox start?
7. **Problem feed fallback** (T10): is a toast stand-in good enough to ship before the feed UI exists, or
   should T10 simply be absent until then? (Recommended: absent; the feed gate handles it.)
8. **Naming.** "Standing", "Content", "Wait", "Mix" are used as in GDD 5; confirm the copy uses the same four
   words so the tutorial matches the Tower report headers.

## 14. Dependencies

- Reads: `TowerModel`, `Simulation` signals, `Hud` signals, `BuildController` selection, `LiftSystem` queue
  events, `TierState`, `prestige_tiers.json`, `facilities.json`, `simulation.json`.
- Provides to ux-designer: step table, copy keys, highlight target names, trigger events, pause policies.
- Needs from programmers: a `TutorialProbe` (read-only signal bridge), a `Capabilities` registry, a
  `TowerSnapshot` helper, a headless `fast_forward(minutes)` entry on `Simulation`, a `tutorial_grant` ledger
  line, and the three NEW events (`tower_report_tab`/`requirement_row_inspected`, `feed_row_jumped`, the wish
  events). None of them alters sim behaviour.
