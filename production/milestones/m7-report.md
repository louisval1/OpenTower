# Milestone 7 Report: Endgame (Underground, Transit Hub, Sky Garden, Landmark, 100 floors)

> Playtest-gate report per `production/roadmap.md`. Status: **built (A1 to A5, B1 to B3), Landmark proof (A6) NOT done; needs a director design decision before M7 can close.**
> Spec: `design/quick-specs/m7-endgame.md` (GDD wins on conflict). Date: 2026-12-17.
> Branch: `claude/m7-report` (report only). Code is on `main` at `8b49a49` through PRs 96, 98, 101 and 107.
> Summary: the spec's "done when" is **"a full run reaches Landmark"**, and that is not met. The staged A6 probe found that no tested layout keeps its tenants: about 80 to 160 residents per lift core are sustainable in the 120-cell lot, so a 9,500-person Landmark cannot be reached as the rules stand (section 7). A5 met every step budget on a 10,376-person fixture, with a midnight spike of about 160 ms once per game day; draw cost is unmeasured. Seven UI captures are retained.
> Items marked **UNVERIFIED** were not checked by running or reading the result in this session. Build facts come from the PR descriptions (`gh api repos/louisval1/OpenTower/pulls/N`), `production/qa/evidence/m7-notes.md` and the A6 working notes on `claude/m7-a6` (`production/milestones/wip/`), unless a section says otherwise. `/tmp/m7_a6_final_copy.txt` was empty when read; the same findings were read from `wip/m7_a6_final.txt` on that branch.

## 1. What was built

**Sim.**
- **A1 Underground floors (PR 96, merged 2026-12-17 16:57 UTC):** the `below` placement rule, basement model, data in `assets/data/endgame.json`. The Transit Hub placement rule moved to `below`. Unit tests included.
- **A2 Transit Hub (PR 98, 17:12 UTC):** top floor must be -1, max 2 hubs, reach test, 35 percent arrival share with a throughput cap, "cannot be reached" feed entry.
- **A3 Sky Garden (PR 98):** tier 5 room from floor 50, an express stop that follows the garden in either build order, reached-garden test. **Garden cost and upkeep are placeholders** (flagged in `facilities.json`).
- **A4 Landmark check (PR 101, 17:29 UTC):** Landmark counter and latched `landmark_achieved` at the quarterly tier check. The ceremony waits for 06:00 and for any running major event; no grant. The tier V Transit Hub gate uses the hub top-floor reach test. Old saves load with defaults.
- **A5 Scale (PR 101):** deterministic 100-floor, 10,376-person fixture and `tests/integration/sim/scale_perf_test.gd` (section 6).

**UI and view (PR 107, 18:13 UTC; additive hooks only).**
- **B1 Build UI:** floors to -10, basement shading, `below` items, ghost with reason text, Transit Hub and Sky Garden cards, lift editor extra stops.
- **B2 Tower report and ceremony:** Landmark checklist in the Tower report; ceremony card that pauses and autosaves, shown once. **Skyline backdrop hook not built.**
- **B3 100-floor readability:** ruler in tens, minimap with problem dots and load tint, people LOD.

**Not built:** A6, the staged full-run integration test (`tests/integration/sim/endgame_session_test.gd` does not exist on `main`), and its calibration pass.

## 2. How to launch

Engine: Godot 4.8 (pinned). From the repo root:

```bash
godot --headless --import     # once, or class_names fail to parse
godot --path . res://src/main.tscn
```

Cloud/headless capture: see `production/qa/README.md`. M7 evidence flags (`src/main.gd`), per `m7-notes.md`:

| Flag | Scene |
|---|---|
| `--evidence-m7-basement` (+ `--evidence-tab=visitors --evidence-card-state=300000,4 --evidence-card-popup=transit_hub`, 200 frames) | Basement with a built hub; hub card and pinned popup |
| `--evidence-m7-garden-ok` | Sky Garden ghost at floor 50 (valid) |
| `--evidence-m7-garden-bad` | Sky Garden ghost at floor 49 (invalid) |
| `--evidence-m7-report` | Tower report with the Landmark checklist |
| `--evidence-m7-ceremony` | Ceremony card |
| `--evidence-m7-100floors [--evidence-minutes=1590]` | 100-floor fixture with the minimap expanded |

All are forced scenes with the sim paused or staged, not natural play.

## 3. Controls

New M7 inputs were not listed in the sources and are **UNVERIFIED**. Basement floors are reached by scrolling the camera below G; `below` items show in the build bar when a basement floor is selected or hovered (spec section 11). Earlier controls (E, T, F, L, Space, 1 / 2 / 3) as M6, not re-checked.

## 4. Tests

**Not run in this session.** No full-suite figure is claimed for M7; the last measured suite is M6's (1,155 cases, 0 failures, 21 orphans). Each PR states it added unit tests; the CI result on each merge was not checked here (**UNVERIFIED**).

- Present on `main`: `tests/integration/sim/scale_perf_test.gd`.
- Missing: `tests/integration/sim/endgame_session_test.gd` (spec section 7 cases (a) to (g)). Spec section 9's acceptance line "a full scripted run reaches Landmark" is therefore not met.
- Not re-checked: whether M2 to M6 baselines are unchanged with no basement, hub or garden (spec section 9 acceptance).

## 5. Evidence (retained in `production/qa/evidence/`)

Verdicts below are from `m7-notes.md` (re-capture after UI fixes, 2026-12-17). I confirmed the files exist; I did not view them myself.

| File | Shows (latest verdict) |
|---|---|
| `m7-basement-hub-cloud-capture.png` | Hub art at floors -3 to -1. Ruler now monotonic (11 ... G, B2 ... B10); B1 unlabelled by design (labels step by 2). Basement fill is flat dark brown. |
| `m7-transit-hub-card-cloud-capture.png` | Card and pinned popup readable, cost line on one line. Popup covers the minimap header while pinned (minor). |
| `m7-sky-garden-ghost-valid-50-cloud-capture.png` | Green ghost, "ok". Hover tooltip fixed to a readable ~300 px block. |
| `m7-sky-garden-ghost-invalid-49-cloud-capture.png` | Red ghost, "Can't build on this floor." Same tooltip code path. |
| `m7-landmark-report-cloud-capture.png` | Checklist partial: "Sky Lobbies 0 / 3", "Content 80 percent streak 2 / 4", "Tier V held" ticked. Header now "Tier V - Top tier reached" above the block. Footer "The save could not be written." is a cloud save-path artifact. |
| `m7-ceremony-card-cloud-capture.png` | Centred, dark panel with brass border, styled Continue. **Wording is placeholder.** |
| `m7-100floors-minimap-cloud-capture.png` | 10,376 people, Day 2 08:30. Minimap fills the box with shafts, tint bands and viewport rectangle. **No problem dots visible**, so dot drawing is not proven. The 0.25x zoom shows only about 6 floors. The fixture reports 2 placement errors. |

**Not captured** (spec section 11 asks for them): lift editor extra stop; Tower report with the checklist complete; a 100-floor tower at far zoom (the zoom cannot show it); a perf overlay.

## 6. Performance

From PR 101 (A5, 100-floor fixture, **10,376 people**), steady state, headless:

| Measure | Result | Budget |
|---|---|---|
| Sim step mean | **1.5 ms** | 7 ms |
| Sim step p99 | **5.7 ms** | 12 ms |
| Culled people rows | **3.0 ms** | 8 ms |
| Midnight scheduling spike | **about 160 ms, once per game day** | none set |
| Draw cost | **unmeasured** (no GPU in the container) | 60 fps claim, spec OQ-10 |

- The step budgets are met with margin. The midnight spike is a visible hitch at once per game day; whether a player notices it at 10x is **UNVERIFIED**.
- These numbers are from the agent's run as stated in the PR; I did not re-run `scale_perf_test.gd`.
- Caveat: the fixture's residents do not survive (section 7), so this measures a staged 10k crowd, not a stable 10k tower.
- No real-hardware fps is recorded (spec OQ-10 still open).

## 7. Landmark: staged proof NOT done (director decision needed)

A6 was to stage a full run to Landmark (Size 9,500 plus Content 80 percent for 4 quarters, tier V, 3 Sky Lobbies, Sky Garden with Express stop). **It stopped after three layout families; in every one, tenants leave.** Source: `production/milestones/wip/m7_a6_final.txt` and its step logs on `claude/m7-a6` (probe: failed trips per day and average stress after day 0).

| Layout | Population | Failed trips / day | Avg stress | Outcome |
|---|---|---|---|---|
| L1: centred cores x48/x58, 12 condos/floor, 100 floors | 2,784 (not 9,600) | ~2,500 | ~99 | all leave day 7 |
| L2: 4 condos/floor, 100 floors | 928 | ~730 to 960 | 94 to 99 | leave day 7 |
| L3: 4 condos x 15 floors | 480 | ~260 | 63 to 68 | not sustainable |
| L3: 2 condos x 15 floors | 240 | ~94 | ~47 | borderline |
| L3: 2 condos x 10 floors | 160 | ~25 | ~23 | sustainable |
| L3: 1 condo x 15 floors | 120 | ~20 | 21 to 28 | sustainable |
| L3: 2 condos x 5 floors | 80 | 0 | ~1.5 | sustainable |

**Findings.**
- Every condo is reachable by the planner; the problem is throughput, not routing. Failures scale with floor height and residents per shaft, not only walking distance (a 14-cell walk still fails on floors 6 to 15). Suspected limit: per-shaft boarding (2 per 5 s, car capacity 10) against the 30-minute give-up.
- **Sustainable today: roughly 80 to 160 residents per lift core within about 5 to 10 floors**, in a lot fixed at 120 cells (`TowerGrid.LOT_CELLS`). That is effectively 1 to 2 condos per floor tower-wide, nowhere near the ~95 people per floor that 9,500 implies.
- Fixture constraints met on the way: sky floors must be multiples of 15; adjacent same-x shafts merge (30-floor cap); side cores plus 13 condos per floor do not fit the lot.

**Consequence.** M7's "done when" (a full run reaches Landmark) cannot be met by tuning a fixture. This needs a design call. Options (not ranked; owners in brackets):

1. **Wider lot**: raise the 120-cell lot so more lift cores fit beside housing. [game-designer, technical-director]
2. **More or bigger lift capacity per core**: faster boarding, larger cars, or more cars per shaft. [systems-designer]
3. **Lower the Landmark size threshold** below 9,500 to what the tower can hold. [game-designer, creative-director; GDD change]
4. **More floors served per core**: change how far one core can usefully serve (zone and express rules, give-up time). [systems-designer]

Options can combine. Whichever is chosen, A6 resumes: re-run the probe, then write `endgame_session_test.gd`.

## 8. Open director decisions

1. **Landmark reachability** (section 7): pick an option or a mix. Blocks M7 close.
2. **Spec section 10 decisions (OQ-1 to OQ-15):** the builds follow the recommended options (e.g. hub top floor -1, max 2 hubs, 35 percent arrival share, latched Landmark, ceremony waits for major events). None confirmed by the director. OQ-1 (keep Size 9,500) now interacts with section 7.
3. **DOT_MAX_PX:** `src/tower/people_view.gd` sets 6.0 px, never reached at the 0.25x minimum zoom (28 px), so the people LOD never applies. Being retuned; needs a director call per PR 107.
4. **Performance proof (OQ-10):** who measures fps, on what hardware.
5. **Placeholder Sky Garden cost and upkeep** need values.
6. **Carried from M5 and M6:** rent baseline and C-6 upkeep growth conflicts; M6 section 11 decisions and registry candidates.

## 9. Known issues and gaps

No bug files are filed in `production/qa/bugs/`. Severities are proposals.

| # | Issue | Proposed | Notes |
|---|---|---|---|
| 1 | Landmark not reachable in any staged layout | Blocker | Section 7. |
| 2 | A6 integration test and calibration not built | Gap | `endgame_session_test.gd` absent. |
| 3 | Minimap problem dots unproven in a capture | Evidence gap | None visible at the 08:30 rush; cannot tell "none due" from "not drawn". |
| 4 | Ceremony wording is placeholder | Gap | Needs narrative-director tone. |
| 5 | Skyline backdrop hook not built | Gap | Spec B2. |
| 6 | `DOT_MAX_PX` never applies at far zoom; being retuned | S3 | Section 8 item 3. |
| 7 | Far zoom shows about 6 floors at 100 floors | S2 | 0.25x is the minimum; the tower cannot be seen whole. |
| 8 | Midnight scheduling spike ~160 ms once per day | S3 | Section 6. |
| 9 | Draw cost unmeasured | Risk | No GPU. |
| 10 | Pending glossy icons | Gap | `PENDING_ART_IDS` in `tests/unit/tower/hud_glossy_icons_test.gd` lists `condo`, `penthouse_critic`, `transit_hub`, `plant_room`, `sky_garden` (confirmed). PR 104 added Sky Garden art but the id is still listed. |
| 11 | Power-cut outage capture unresolved from M6 | Evidence gap | Carried. |
| 12 | 100-floor fixture reports 2 placement errors | S4 | Fixture forced tier 3. |
| 13 | Basement fill flat dark brown; B1 unlabelled | S4 | Ruler steps by 2. |
| 14 | Hub popup covers minimap header when pinned | S4 | Minor. |
| 15 | Missing captures: lift editor extra stop, complete checklist | Evidence gap | Section 5. |
| 16 | Suite not run for M7; 21 orphans carried from M6 | Risk | Section 4. |

## 10. Playtest gate

Roadmap question: **"Does the endgame feel like a climb to a real finish?"** (suggested wording; the roadmap row is "underground floors, Transit Hub, Sky Garden, Landmark status, 100 floors performance"). A full playtest to Landmark is not possible until section 7 is decided; the director can still play the new rooms and the tall tower.

Prompts (suggested; edit freely):
1. Did building underground and placing a Transit Hub make sense without help?
2. Did the Sky Garden's floor 50 rule and express stop read clearly?
3. Did the Landmark checklist tell you what to do next?
4. At 100 floors, could you find problems (minimap, ruler, zoom)?
5. Did you notice a hitch at midnight?

Sign-off needed: **[ ] playtest passed  [ ] passed with changes  [ ] not passed**, plus the section 7 Landmark decision and the section 8 items.
