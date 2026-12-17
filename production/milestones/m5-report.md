# Milestone 5 Report: Tier III Facilities, Sky Lobbies and Neighbours

> Playtest-gate report per `production/roadmap.md`. Status: **built, awaiting director playtest sign-off.**
> Spec: `design/quick-specs/m5-tier3-facilities.md` (GDD wins on conflict). Date: 2026-12-17.
> Branch: `claude/m5-ui` (uncommitted at time of writing). The M5 sim merged earlier as PR 62; this branch adds the UI, drawing and evidence.
> Summary: full suite green (867 cases, 0 failures, exit 101 = pass with 21 orphans). Three evidence captures retained, each viewed. The new facilities are drawn as flat placeholders. The session test is a staged fixture, not a human session. Open gaps: art pending, rent demand does not touch office/apartment move-in, no GPU performance figure, Tenant Wishes not built.
> Items marked **UNVERIFIED** were not checked by running or reading the result in this session.

## 1. What was built

**Sim (PR 62, merged earlier; not re-reviewed line by line here).**
- **Sky lobbies** every 15 floors, drag-sized runs (Tier III).
- **Lift planner** transfers up to 3 lift legs.
- **Express lifts:** 6 wide, 3x speed, capacity 16, stops on lobby and sky lobby floors only.
- **Escalators:** 6 floors.
- **Visitors** (census weight 0.25) and facilities: bistro, boutique, event hall, cinema, clinic, car park, recycling plant.
- **Neighbours:** likes and dislikes active from tier III.
- **Rent levels:** low, normal, high. `room_dirty_changed` signal.

**This branch (UI and view).**
- **Rent panel and neighbour hint:** `src/ui/rent_panel.gd`, attached by `hud.attach_rent_panel()` (called from `src/main.gd`). Low / Normal / High buttons, an effect line, a fail message and the neighbour list. Shown when a facility is selected.
- **Drawing** of express lifts, escalators, sky lobbies and the new facilities. Where no art exists the facility is a flat colour with a label (section 5).
- **`people_view_rows` bucketed by floor**, so the culled query no longer scans every person. Tests: `tests/integration/sim/people_view_bench_test.gd`, `tests/unit/sim/people_view_rows_test.gd`, `tests/unit/tower/hud_format_m5_test.gd`.
- **Evidence captures** `production/qa/evidence/m5-*.png`.

**Recycling Plant upkeep growth (FU1): implemented.** `simulation.gd` multiplies upkeep by `VisitModel.upkeep_mult(size, plants, config)` (`1 + growth_rate * max(0, Size - 1200) / 1000 * (1 - recycling_cut)`), with the plant's own upkeep added unscaled. Values are in `assets/data/simulation.json` (`upkeep_growth`). Coverage is in `tests/unit/sim/visits_facility_test.gd`; the spec names a separate `upkeep_growth_test.gd`, which does **not** exist. Whether the 1.19 and 1.114 worked examples are asserted there is **UNVERIFIED**.

## 2. How to launch

Engine: Godot 4.8 (pinned). From the repo root:

```bash
godot --headless --import     # once, or class_names fail to parse
godot --path . res://src/main.tscn
```

Cloud/headless capture: see `production/qa/README.md`.

## 3. Controls

| Input | Action |
|---|---|
| Select a facility (inspect tool) | Opens the rent panel (Low / Normal / High) and neighbour hint |
| Structure tab, Sky Lobby card (3) | Drag a sky lobby run (locked until Tier III) |
| Transport, Visitors tabs | Express lift, escalator, visitor facilities |
| T, F, L, Space, 1 / 2 / 3 | As M4, not re-checked here |

Live click handling of the rent buttons is **UNVERIFIED**: the captures use evidence flags, not clicks.

## 4. Tests (verified this session)

Godot 4.8.stable at `/tmp/godot48/Godot_v4.8-stable_linux.x86_64`, commands from `tests/README.md`.

- `godot --headless --import`: exit 0.
- gdUnit4 full suite (`-a res://tests --ignoreHeadlessMode`): **867 test cases in 103 suites, 0 errors, 0 failures, 0 flaky, 0 skipped, 21 orphans, exit code 101** (the documented "pass with leaked nodes" code). Executed 867/867. M4 ended at 346.
- Run time: about 9 minutes wall clock (started and checked by hand, not timed to the second).
- Engine shutdown prints "50 ObjectDB instances were leaked" and "2 resources still in use". The 21 orphan nodes are a known issue (section 8); I did not trace them.
- Not covered by automation: visual fidelity, feel, real-minute pacing, GPU performance.

### Session test (`tests/integration/sim/sky_tower_session_test.gd`)

All four cases passed in my run: five-quarter session (47.9 s), no-express control (0.6 s), determinism rerun (22.1 s), high-rent stress (57.1 s). The figures below are **as reported to me by the orchestrating session**; I confirmed the cases pass but did not re-derive the numbers.

| Item | Result | Gate |
|---|---|---|
| Fixture | 61-floor prebuilt tower, about 1,680 people | staged, not built by a player |
| Reachability | every floor reachable within 3 lift legs | at most 3 legs |
| Control without express shafts | floor 50 stranded (needs a 4th leg) | must strand |
| Worst-shaft wait | 45 s | 60 s |
| Runtime | about 50 s | guard in test |
| Determinism | identical trace and lift state hash on rerun | identical |

**Rent check:** compares mean office tenant stress on floors 1 to 10 at **17:00 on a weekday**, a defined stress sample (the start-of-day rent stress mostly recovers overnight, so a 23:59 or weekend sample would hide it). High rent raises both rent income and stress.

**Caveat:** a staged fixture proves the M5 mechanics work in the simulation. It says nothing about whether a player can build a tower like it or would choose to.

## 5. Evidence (retained in `production/qa/evidence/`, each viewed this session)

| File | Shows |
|---|---|
| `m5-sky-lobby-cloud-capture.png` | Day 2 08:30, Population 600, Funds $1,000,000, badge Tier I. A tall tower with an express shaft with cars, escalators on the left, and Car Park (grey), Event Hall (orange), two Bistros (salmon) and Recycling Plant (green) as **flat coloured blocks with small labels**. Visitors tab and Sky Lobby card unlocked. |
| `m5-rent-panel-cloud-capture.png` | Day 1 06:00, Population 0. "Rent level" panel with Low / Normal (selected) / High and "Rent x1.00, start stress +0, demand x1.00". Sky Lobby card shows "Tier III" locked; Hotel, Services and Visitors tabs locked. |
| `m5-facilities-cloud-capture.png` | Day 1 06:00, Population 0. Event Hall and Bistro as flat placeholders beside a lift shaft. |

**Observed limits:**
- **Rent panel overlaps the building view** with a translucent background, over the tower on the right. The text stays readable but the building shows through. The "High +" button touches the right window edge. S3/S4 layout issue.
- **Placeholders are flat colour, not art** (section 8).
- **No sky lobby floor strip** was identified in the sky-lobby capture as distinct from the Lobby; whether the sky lobby cells are visible is **UNVERIFIED**.
- The sky-lobby capture shows Tier I with Tier III content, so it is a forced or staged scene, not a natural tier III tower.
- The facilities and rent captures are at Population 0, so they show no neighbour hint text, no visitors and no like or dislike lines. The neighbour hint display is **not captured**.
- Not captured: a Cinema, Clinic or Boutique, a car park with visitors, a 3-leg transfer in progress, High rent on a low-satisfaction tenant.

## 6. Performance

Bench (`people_view_bench_test.gd`, headless, no GPU):

| Query | Before | After |
|---|---|---|
| Culled `people_view_rows` at 10,000 people | 16 ms | 6.8 ms |
| Full rows | | 39 ms |

The before and after figures and the 39 ms are as reported to me; I saw the bench test pass (553 ms) but did not re-measure. **No frame-rate claim:** the container has no GPU, so draw cost is unmeasured.

## 7. Open director decisions

1. **Spec section 11 decisions:** we took the recommended option for each. None has been confirmed by the director.
2. **Registry candidates** need a director yes (still pending).
3. **Rent baseline change versus `design/loops/core-loops.md`.** Rent levels change the rent baseline in that file. Flagged, not resolved. A second conflict: core-loops C-6 defines upkeep growth as 2 % per quarter from Tier IV capped at x2.0, while the spec and code use the Size-based FU1 formula. Which wins is a director call.

## 8. Known issues and gaps

No bug files are filed in `production/qa/bugs/`. Severities are proposals.

| # | Issue | Proposed | Notes |
|---|---|---|---|
| 1 | Lease-up probability from rent demand applies only to hotel booking and visits, **not office or apartment move-in** | Gap | The spec is unclear; needs a designer ruling. |
| 2 | `transfer_minutes_p90` stat not implemented | Gap | Not asserted in any test. |
| 3 | Failed-trip percent not asserted | Gap | `failed_trips` counter exists; no test gates it. |
| 4 | Art for new facilities pending | Gap | Flat coloured placeholders with labels. |
| 5 | Rent panel position is a guess (top right, 120 px down) | S3/S4 | It does overlap the building view. It **is** in pointer blocking: `mouse_filter` is STOP, it is a direct child of the HUD so `blocks_point` finds it, and it reports `mouse_entered` and `mouse_exited`. Verified by reading the code, not by a click test. |
| 6 | 21 orphan nodes in the suite | Risk | Exit 101. Cause not traced. |
| 7 | Tenant Wishes not built | Gap | Out of M5 scope per the brief. |
| 8 | Spec's `upkeep_growth_test.gd` not present | Gap | See section 1. |

Other gaps:
- **No GPU:** no fps claim (section 6).
- **Pacing with a human unmeasured:** the session fixture is prebuilt.
- **No live click-test** of the rent panel, sky lobby drag or express placement.

## 9. Playtest gate

Roadmap question: **"Do players rearrange for neighbours and transfers?"** Do players move facilities because of likes and dislikes, and build sky lobbies and express lifts to fix transfers, rather than ignoring both?

Prompts (suggested; edit freely):
1. Did you notice the neighbour hint, and did you move anything because of it?
2. Did you change a rent level, and what did you expect to happen?
3. Did you build a sky lobby or express lift unprompted, and why?
4. Did a transfer ever strand a tenant or visitor, and did you understand why?
5. Did the placeholder facilities make it hard to tell what you had built?

Sign-off needed: **[ ] playtest passed  [ ] passed with changes  [ ] not passed**, plus the section 7 items.
