# ADR-0001: Utility line network and flow solver (Utilities Stage D)

**Status:** Proposed (2026-12-18). **Deciders:** technical-director; user accepts. **Engine:** Godot 4.8, GDScript, no post-cutoff API. `modes.rigor: minimal` makes ADRs optional; 09 Stage D requires this one.
**Sources:** design/utilities/01-systems.md s2-5, 8, 11, 12; 04-ux.md s2, 3.1; 09-build-plan.md Stage D.
**Open-card assumptions:** D1a basement plants; D2a Utility Shaft; D4a power/water hard, gas/net soft (Stage F, slow only); D6a UN1; D7a starter core on; grandfather 3 quarters = 6 days; ageing (D3) and faults off until Stage E.

## Engine Compatibility
Domain Core, layer Core; knowledge risk LOW (plain GDScript dictionaries and arrays); no post-cutoff API.

## ADR Dependencies
Depends on none. Enables Stage E (faults, plant trips) and F (gas, net channels). Blocks Stage D stories.

## Context
Stage D makes power and water hard needs from tier I. The code has a cell grid (`TowerModel._structures`, `_owner`), shaft placements that LiftSystem adopts by `kind == "shaft"`, a model `version` that triggers route replans, and save v3.

## GDD Requirements Addressed
01 s3 (network), s4 (states), UN1, s8 edges 1-6, 11-12, s11 tests, s12 starter core; 04 s2 drawing, s3.1 overlays; 09 Stage D evidence (same hash at 1x and 16x and across save/load).

## Decision

**1. Geometry lives in TowerModel** as `lines: LineNetwork` (new `src/tower/line_network.gd`), per utility two sparse sets keyed `Vector2i(x, floor)`: `branch` (any cell with a floor slab or footprint) and `riser` (only the channel column = left column of a Utility Shaft spanning that floor). Graph: node = (u, cell, layer); branch-branch edges join horizontal neighbours; riser-riser edges join vertical neighbours; a cell in both sets is a **tap** (zero-cost link). A plant is a source when a branch cell lies under its footprint. `cell_id = (floor + 1024) << 16 | (x + 32768)` gives every tie-break.
- **Utility Shaft**: new `kind: "utility_shaft"` (NOT `"shaft"`: `is_shaft()` feeds LiftSystem, routes and lift views). `place_shaft` and per-floor pricing accept both kinds through a new `FacilityDef.is_vertical_run()`.
- **Plants**: `power_station`, `water_pumphouse`, `floors: "below"`, sim block `{utility, plant_cap, upkeep}`. Plant Room unchanged.
- Line edits go on the TowerModel undo stack (entry gains `lines`), 100 % undo refund, 50 % bulldoze refund. They bump a new **`lines_version`**, not `version`, so routes and caches do not replan.

**2. Solver**: `src/sim/utility_solver.gd`, pure (geometry, placements, loads, live-plant set in; states out, no Simulation reference). Per utility: multi-source BFS from live plant cells (sources by plant uid, neighbours by `cell_id`) builds a shortest-path tree (ties: lower plant uid, then lower cell id). A room's entry is its footprint cell with the least distance (any occupied floor). UN1 canonical form: admit rooms in ascending (path length, uid); a room is admitted iff every tree edge on its path and its plant have spare capacity; otherwise SHED. Equals 01's "shed longest" on the worked example (330 sheds 8 offices to 298); systems-designer confirms. STRAINED = any path edge at util >= `strain_pct`. O(cells + rooms x depth).

**3. Sim state**: `Simulation.utilities: UtilityService` holds per-room `state[u]` (NONE, DEAD, FAULT reserved, SHED, STRAINED, OK) and edge utilisation for the overlay. A dirty flag set on `version`, `lines_version`, tier or live-plant change; the solve runs **at the start of the next whole minute**, never mid-minute or per frame, so 1x and 16x match. States are derived, not saved; recomputed on load before the first minute. `state_hash` mixes sorted SHED and NONE sets.

**4. Reading "connected"**: `utility_down(uid, u)` and `hard_ok(uid)`. A vacant room with power or water DOWN gets `Vacancy.NO_UTILITY`: no move-in, booking or sale (`_run_first_move_ins`, relet, booking roll, visit sales). Occupied DOWN: income paused, stress per hour per 01 s4 (no `event` flag in D). Grandfather: rooms present when a save gains `lines` get `grandfather_until_day = day + 6`; dead path while old saves are refused, kept for a future migration.

**5. Starter core** (new game, tutorial tower pre-wired): free plants on floor -1, a free Utility Shaft and power+water risers to `starter_riser_floors`, refund 0 (`config.starter`), plant upkeep waived while tier I. Tier I auto-branch within `auto_branch_reach`, paid, one undo step.

**6. m6 power cut**: the m6 event keeps sole ownership of its effects. Power Station states are not set DEAD by a city cut in D (no double penalty); Plant Room logic untouched. Plant trips arrive in Stage E.

**7. Save**: TowerModel `to_dict` gains `lines` (per utility sorted `[x, y]` arrays); sim gains `grandfather_until_day`. `current_version` and `min_version` 3 to 4: v3 saves refused (current policy).

**8. Perf budget** (100 floors, about 6,000 cells per utility, 2,000 rooms): full solve of both utilities <= 4 ms desktop, <= 12 ms throttled tablet, only on dirty minutes; zero per-minute cost otherwise. Bulldoze-stroke preview uses connectivity BFS only, at stroke end. Overlay redraws on solve, not per frame. If 12 ms fails: incremental per-component solve (components untouched by the edit keep results).

## Alternatives rejected
Lines as placements (pollutes `_owner`, routes and undo by cell); Utility Shaft as kind `shaft` (lift code adopts it); per-frame or per-minute solve (cost, speed-dependent); room-count per riser (D6b).

## Consequences
+ Pure solver, tests without a scene; lift and route code untouched. - New placement kind touches build UI and catalogue; save break; tier I now has a hard wiring step.

## Part split (dependency order; each one specialist session)
| # | Part | Owner | Files | Tests |
|---|---|---|---|---|
| P1 | Geometry, defs, save v4 | gameplay-programmer | `src/tower/line_network.gd`, `tower_model.gd`, `facility_def.gd`, `assets/data/facilities.json`, new `utilities.json`, `src/save/save_system.gd` | `tests/unit/sim/line_network_model_test.gd` (validity, cost, undo, refund, round trip, v3 refused) |
| P2 | UN1 solver | gameplay-programmer | `src/sim/utility_solver.gd` | `utility_network_test.gd` (01 s11 list, 100 shuffles, 5,000-cell timing) |
| P3 | Sim integration | gameplay-programmer | `src/sim/utility_service.gd`, `simulation.gd`, `facility_state.gd`, settlement upkeep | `utility_state_test.gd`, `utility_save_test.gd` (1x vs 16x, save/load hash) |
| P4 | Starter core, auto-branch | gameplay-programmer | new-game setup, `tutorial.json` tower, `utility_service.gd` | `starter_core_test.gd`; then balance gate (BG) |
| P5 | Lines drawing tool | ui-programmer | `src/tower/build_controller.gd`, new `src/ui/lines_tool.gd` | screenshots mouse and touch in `production/qa/evidence/` |
| P6 | Overlays, tags, perf | ui-programmer, performance-analyst | new `src/tower/utility_overlay.gd`, room tags | overlay screenshots, perf trace |

P5 needs P1 and P2; P6 needs P3. P5 and P6 may run in parallel.

## Addendum (2026-12-18): trunk rule and sizing
**Trunk rule.** In the UN1 solver (`src/sim/utility_solver.gd`) the purely horizontal run of branch cells from a live plant to the farthest riser cell on each side, is the plant's trunk. Each trunk edge is capped at that plant's capacity (`plant_cap`), not `cap_branch`; the plant cap still bounds the total, so a trunk can never carry more than its plant can supply. Overlapping trunks keep the larger capacity. Every other branch edge (the per-floor branches that leave a riser) keeps `cap_branch` and still sheds when exceeded. A branch with no riser is not a trunk. Without this rule the 60-per-edge default of `cap_branch` capped a whole tower at one branch's throughput, whatever its plant could supply.

**Sizing rationale** (`assets/data/utilities.json`): plant_cap 800 power / 500 water, cap_riser 1600 / 1100, cap_branch 400 / 300. One starter plant plus one shaft serves a tier II tower. Larger towers expand: a second power station or water pumphouse on the same row adds plant capacity (each room draws from its nearest plant, so load shares by location), and a second utility shaft with its own risers adds riser capacity. The shed tag and inspector row tell the player this ("Overloaded: add a power station or another shaft" / "add a water pumphouse or another shaft"). **Riser sizing:** `cap_riser` is 1600 power / 1100 water so that one riser carries a whole tier IV tower and a built tower never needs a second shaft column it cannot provide; this diverges from `design/utilities/01-systems.md` section 3, which documents 300 / 200 (and the 600 / 400 first used here), so the design doc needs a matching update. Tests: `tests/unit/sim/utility_expansion_test.gd`, `tests/unit/ui/utility_tags_test.gd`.

**Overflow rule (2026-12-18).** A room is admitted via its nearest plant first (multi-source BFS, ties by plant uid and cell id), in the existing order (path length, uid). If that plant or any edge on its path lacks capacity, the room tries every other live plant in ascending path length, then plant uid, each along its own single-source BFS path (trunk edges carry that plant's capacity). The first plant with spare capacity on the plant and every edge serves it; if none does the room is SHED, and UNCONNECTED only when no live plant reaches it. The per-plant BFS is lazy (built only when a room fails at its nearest plant), so unshed worlds cost what they did before. `plant` and `path_len` in the output describe the serving plant for served rooms and the nearest plant for shed rooms. A one-plant world is unchanged.
