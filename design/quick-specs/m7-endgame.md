# Quick Spec: M7 Endgame (Tiers IV and V, Landmark, Underground, Transit Hub, Sky Garden, 100-floor scale)

> Status: draft for director review. Owner: systems-designer. Scope: roadmap row 7 ("underground floors, Transit Hub, Sky Garden, Landmark status, 100 floors performance"). Done when: a full run reaches Landmark.
> GDD sections 2, 4, 5 and `loops/core-loops.md` (4.3 Landmark check, 4.4 pacing, floor cost slope) win on any conflict; M2 to M6 specs and `tier-iv-v-rooms.md` are extended, not replaced. Every number is a
> **default in data**. Where a number below is marked *placeholder* it has no source yet and A-last calibrates it. Open decisions are marked **[D]** and listed in section 10.
> Test names follow `.claude/rules/test-standards.md`. Facts quoted from `production/milestones/m5-report.md` were "reported to me" there and not re-measured; treat them as targets to re-measure in A5.

## 1. Overview

M7 closes the game. Five things are new. (1) **Underground floors**: the `floors: "below"` placement rule, basement floors -1 to -10 (GDD 2), floor slabs, shafts and stairs that reach them, and the height cost slope. (2) The
**Transit Hub** (already in `facilities.json`, tier 4, 30 x 3, `floors: any`) becomes buildable underground and gives a real arrival point for commuters. (3) The **Sky Garden** (new facility, 28 x 4, floor 50+)
and its Express Lift stop. (4) The **Landmark check** and ceremony state, plus verification that tiers IV and V (already rows in `prestige_tiers.json`) award correctly. (5) **Scale**: a 100-floor tower with
10,000+ people inside a frame budget. No new per-frame simulation logic: everything advances on the minute step; hub arrivals and garden visits use existing hash slots style (`SimHash.hash_range`, new slots 16-18, never the engine RNG).

**Implementation split (20-turn limit each):**
- **A1** underground rule, basement model, planner and lift reach for negative floors, cost slope, M6 time-capsule hook.
- **A2** Transit Hub: placement, reachability, arrival share, throughput, Mix and census effects.
- **A3** Sky Garden: data, floor 50+ rule, express "extra stop", visit draw, reachability.
- **A4** tiers IV and V verification, Landmark check, counters, ceremony state, save fields.
- **A5** scale: 100-floor fixture, perf budgets, culling and hot-path work.
- **A6 (A-last)** integration test (full-run staged), calibration, `m7-report.md` inputs.
- **B1** build UI: basement view and ghosts, Transit Hub and Sky Garden cards, express stop toggle.
- **B2** Tower report Landmark checklist, ceremony and final stats screen, skyline backdrop hooks.
- **B3** 100-floor readability: floor ruler, minimap, zoom levels, LOD for people.

Dependencies: A1 first (A2 needs it; A3 and A4 do not). A3, A4, A5 are independent of each other after A1 is merged (A5 may start now on the people path). A6 needs A1-A5. B1 after A1 data keys exist (A2, A3 for the cards);
B2 after A4; B3 after A5 starts producing LOD flags. Note the director rule: UI parts show screenshots in `production/qa/evidence/`.

## 2. Data layout

- `facilities.json`: new key `min_floor` (int, optional, default none; Sky Garden 50) and new `floors` value `"below"` (see 3.1). New facility `sky_garden` (section 8). `transit_hub` changes `floors: "any"` to `"below"` and gains `sim.hub` keys.
  Conflicts with M6: if M6 let `floors: "any"` rooms be built underground, the A1 part reads that as already playable; check `tower_model.gd` placement results first.
- `prestige_tiers.json`: no row changes. New top-level `landmark` block: `{"size": 9500, "content": 0.80, "hold_quarters": 4, "sky_lobbies": 3, "garden_min_floor": 50, "ceremony_hour": 6}`; `landmark_population` (9,500, existing) moves into it and the old key stays as an alias for one release so existing tests pass.
- New `assets/data/endgame.json`: `underground` (cost slope, max basement floors, capsule hook), `transit` (arrival share, throughput), `garden`, `perf` (budgets used by the tests, so tests read them rather than inline constants).
- Runtime: `TowerModel` accepts floor indices -10..100 (ground = 0). `PrestigeState` gains `landmark_count`, `landmark_achieved` (bool), `landmark_quarter` (int), saved. `FacilityState` gains nothing new.
- Hash slots: 16 `hub_arrive`, 17 `garden_visit`, 18 spare (perf sampling). M5 used 8-10, M6 11-15.

## 3. Detailed rules

### 3.1 Underground floors (A1)

- **Floor indices.** Ground floor is 0, basements -1 down to -10, upper floors 1 to 100. Placement outside -10..100 is invalid with a reason (core-loops 174).
- **`floors` values.** `ground` (floor 0 only), `above` (1 to 100), `below` (-1 to -10 only), `any` (all). `transit_hub` becomes `below`. Existing `any` rooms (snack bar, stairs, escalator, lifts) stay buildable underground.
  Whether to allow offices and apartments underground is **[D]**; default no (they stay `above`).
- **Multi-floor footprint.** A `below` facility of height h is anchored at its **top** floor `f` and occupies `f, f-1, ..., f-h+1`. All occupied floors must be >= -10. Facilities `above` anchor at their bottom floor as today.
- **Support.** A basement cell needs a floor slab on the same floor. The slab (structure `floor`) is allowed on basement floors, and a basement slab needs an existing slab or the ground-floor lobby/slab on the floor directly above (floor -1 needs the ground floor built at that column; ground floor needs nothing new).
  Building a basement floor first-time fires the M6 `basement_first_built` trigger (`time_capsule`). Bulldozing a slab that supports occupied cells below is refused with the existing NO_SUPPORT style reason.
- **Cost slope.** `cost_mult = 1 + 0.004 x |floor_index|` (core-loops 422), applied at placement, not retroactive; data key `underground.cost_slope`. Basement -10 costs x1.04.
- **Shafts.** Lift and service-lift shafts may extend below ground; the 30-floor cap (`floors_max`) counts basement floors served. Express lifts `floors_max` 100 stays; an express shaft may include basement floors only if the player extends it there; its stops are still only lobby and sky lobby floors **plus** the extra stops of 3.3 and a basement **transit stop** (3.2).
  Stairs (2 floors tall) and escalators work below ground unchanged.
- **Planner.** Floor indices are signed ints everywhere; no code may assume floor >= 0 (arrays indexed by floor are offset by 10, or dictionaries). People never start in basements except hub arrivals and Transit Hub visitors/staff.
- **Day-night and view.** Basement floors render dimmed, no windows; sky backdrop does not show below ground (B1).

### 3.2 Transit Hub (A2)

- **Placement.** `transit_hub` (30 x 3, tier 4, $250,000, upkeep $6,000 per quarter) is `below`, and its **top floor must be -1** (directly under the ground floor) **[D]**. Max 2 hubs per tower (`transit.max_hubs`) **[D]**.
- **Reached.** A hub is *reached* when its floor has a walkable or lift-served path to the lobby (floor 0) in at most `max_lift_legs` (3) legs, the M5 reach test. The tier V Build gate counts only reached hubs (the same rule as clinic and recycling in `_build_met_map`, lines about 677 and 681 per `tier-iv-v-rooms.md`).
  An unreached hub raises a problem-feed entry "Transit Hub cannot be reached" (severity 2, jump to hub).
- **What it does.** (a) keeps the existing visitor effect (`spaces` 120 and `fee_per_visit` 8 feed `_park_mult`; shares the Car Park curve `park_ref` until a separate multiplier exists). (b) **Arrival share**: a fraction of inbound trips of office workers and visitors (not residents or hotel guests)
  begins at the hub floor instead of the lobby, which is the "brings commuters" line of GDD 4 and loads the lifts differently (the basement-to-lobby leg and the hub-to-tower trip both appear in the planner as ordinary trips).

**FT1 Hub arrival share and throughput**

`share = hub_share_max x min(1, reached_hubs / hubs_for_full)` ; per trip, arrival at the hub floor if `hash_range(seed, person_uid, day, 16, 1000) < share x 1000`, and if the hub's arrivals this minute `< throughput`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| hub_share_max | float | 0.0-1.0, default 0.35 | share of eligible inbound trips using a hub when fully served *(placeholder)* |
| reached_hubs | int | 0 to max_hubs | count of reached hubs |
| hubs_for_full | int | 1-2, default 1 | hubs for full share |
| share | float | 0 to hub_share_max | per-trip chance |
| throughput | int | default 20 per hub per minute | hub arrivals cap per minute; extra arrivals use the lobby *(placeholder)* |

Output range: 0 to 0.35, no negatives; zero reached hubs gives 0 (nothing changes, the tower behaves as before M7). Worked example: 1 reached hub, hash 212 of 1000 against threshold 350 gives hub arrival; hash 590 gives lobby arrival.
Hub arrivals count in the census as before (role unchanged); they do not change Mix. **Transit visitors** (the Car Park-style visitors) keep role `visitor`.

### 3.3 Sky Garden (A3)

- New facility `sky_garden`: tab `visitors`, tier 5, width 28, 4 floors tall, anchored at its bottom floor `f` with `f >= 50` (new `min_floor`), `floors: "above"`. Defaults in section 8 (cost and upkeep *placeholder*). Max 1 per tower counted for the Landmark, more allowed **[D]**.
- **Express stop.** The Landmark needs "an Express Lift stop on its floor". Express stops are normally only lobby and sky lobby floors, and floor 50 is not a multiple of 15, so a stop would be unavailable. Rule: an express shaft passing a floor where a sky garden's **base floor** `f` is placed gets an extra optional stop
  (`stop_floor_kind` gains `sky_garden`); the player switches it on in the lift editor (default on, cost nothing). The garden floors `f+1..f+3` are reached by stairs inside the garden (free, part of the room) so visitors treat it as one 4-floor room.
- **Reached.** Same reach rule as 3.2: base floor within 3 lift legs of the lobby with an express stop. The control without an express stop must fail the Landmark check.
- **Visits.** A visitor facility with `spaces`, `fee_per_visit` and an attraction weight; visits draw from the same visitor pool as the cinema (M5 3.5), evening and weekend windows, hash slot 17. It is a prestige sink and a visitor magnet, not a profit centre; role `visitor` (mind the Mix 50 % cap, A-last checks it).
- **Neighbours.** The garden has a neighbour row in the M5 matrix: likes Bistro, Boutique, Cinema; dislikes Recycling Plant, Car Park, Clinic *(placeholder; art direction and game-designer confirm)*.

### 3.4 Tiers IV and V (A4)

The rows already exist in `prestige_tiers.json` (IV: size 4,000, content 0.70, wait 50, mix 0.60, build `penthouse_critic`, `clinic`, `recycling_plant`, grant 1,200,000; V: size 8,500, content 0.75, wait 45, mix 0.50, build `transit_hub`, `sky_lobby`, grant 2,500,000).
A4 does **not** change them; it verifies the award path end to end and fixes what a test shows. Known gaps from `tier-iv-v-rooms.md`: the IV gate needs the **good critic review** record (`critic_good`, M6 A4) and the hub needs the reachability check. The grant is paid once at award; ceremony plays at the next 06:00; `hold_count` clears on award.
Tests exercise Mix (the largest role share, equal to cap passes), Wait, Content and the 2-quarter hold with fixtures built from dictionaries, not full towers.

### 3.5 Landmark check (A4)

Counter runs every quarter from tier IV on (core-loops 531): `landmark_count` increments when the quarter's Size value >= `landmark.size` and Content >= `landmark.content`, else resets to 0. At settlement step 8 (after the tier check) the Landmark is **achieved** when all hold:
tier V held; `landmark_count >= 4`; Sky Lobby count >= 3; a reached Sky Garden with base floor >= 50 and an express stop on that floor. The ceremony fires at the next 06:00 tick; `landmark_achieved` is set once and never cleared (the game continues as free play, no further tiers).
The Landmark pays no grant (GDD 5 and core-loops 512).

**FL1 Landmark check**

`qualify_q = (size_q >= 9500) AND (content_q >= 0.80)` ; `landmark_count' = qualify_q ? landmark_count + 1 : 0` ; `achieved = tier == 5 AND landmark_count' >= 4 AND lobbies >= 3 AND garden_ok`

| Symbol | Type | Range | Description |
|---|---|---|---|
| size_q | float | 0 to unbounded | mean of the quarter's four daily census values |
| content_q | float | 0.0-1.0 | green facilities / rated facilities for the quarter (not-rated excluded) |
| landmark_count | int | 0 to unbounded (cap 99 for display) | consecutive qualifying quarters |
| lobbies | int | 0 to unbounded | Sky Lobby count (definition **[D]**, see 10) |
| garden_ok | bool | true/false | reached garden, base floor >= 50, express stop on that floor |
| achieved | bool | false/true | latches true once |

Worked example: quarters 40-43 give Size 9,620 / 9,710 / 9,640 / 9,700 and Content 0.82 / 0.81 / 0.84 / 0.80; the counter reaches 4 at quarter 43 (0.80 passes on equality), lobbies 4, garden reached: ceremony at the next 06:00. If quarter 42 had Content 0.79, the counter would reset and the earliest Landmark moves to quarter 46.

### 3.6 Scale: 100 floors, 10,000+ people (A5)

**Facts from the M5 report (reported, not re-measured):** the 61-floor, about 1,680-person fixture runs a 5-quarter (20-day, 28,800 minute-step) session in about 48 to 50 s, which is about 1.7 ms per minute step; culled `people_view_rows` at 10,000 people takes 6.8 ms (16 ms before the floor-bucket change);
full rows take 39 ms. There is **no frame-rate measurement**: the container has no GPU, so draw cost is unmeasured.

**FB1 Step budget (headless, derived)**

`step_ms_10k_target = step_ms_m5 x (people_target / people_m5) x scale_eff` with `scale_eff <= 0.7` required (sub-linear). With 1.7 ms, 1,680 and 10,000 people, linear scaling gives about 10.1 ms per step; the target with `scale_eff` 0.7 is **at most 7 ms**, and the stretch target is 4 ms.
These are **placeholders**: A5 first re-measures the 1,680 baseline in its own environment and the targets move with it. Budgets (all read from `endgame.json perf`):

| Metric | Target | Source |
|---|---|---|
| Minute step at 10,000 people, 100 floors, 1x | at most 7 ms mean, 12 ms p99 (stretch 4 ms mean) | FB1, placeholder |
| Culled `people_view_rows` at 10,000 people | at most 8 ms (M5 measured 6.8 ms) | M5 report |
| Full `people_view_rows` | not called per frame (guard test fails if the view calls it) | M5 report 39 ms |
| Planner cache | no per-person path search per frame; transfers cached by (from, to) floor pair | roadmap risk "no per-frame pathfinding" |
| Session test (staged, 10k people, 5 quarters) | at most 150 s headless | 28,800 steps x about 5 ms |
| Memory | no unbounded per-person history: logs capped, `people` arrays sized once | placeholder |

The 60 fps claim (16.7 ms frame) cannot be proven headless: it needs the director's machine or a GPU runner **[D]**. A5 defines the proxies: sim step plus culled rows plus a draw-call count at the 100-floor fixture at zoom 0.25 (the DOT_MAX_PX regime) and records them; A6 and the playtest read real fps.
Hot-path work, in order of expected value: bucket per-floor queries (done for rows), avoid per-person allocation in the minute step, cap `view` rows to the camera floor range, cache lift stop sets per version, bucketing of schedules by minute. A5 picks only what a profile shows (no speculative rewrites).

### 3.7 Pacing (A6)

Targets from core-loops 4.4 stand: tier IV award Q20-28, V Q34-46, Landmark Q48-64 (about 128-171 min at 3x). Not retuned in M7; A6 checks that a staged run can *reach* each gate and reports the quarter the scripted player hits it. Whether the real pacing is acceptable is the playtest gate, not a test.

## 4. Formulas (summary)

FT1 (hub share), FL1 (Landmark check), FB1 (step budget) are defined above with tables. Reused unchanged: `cost_mult = 1 + 0.004 x |floor_index|` (core-loops 422; range 1.0 to 1.4; floor 100 costs x1.4, floor -10 x1.04),
M5 FV1 visit demand and income (garden), M5 FP1 planner transfers (hub and garden reach), M4 census and Mix.

## 5. Edge cases

1. Basement slab bulldozed while the hub above or below still stands: refused (NO_SUPPORT); hub bulldoze refunds per the normal rule.
2. A hub whose reaching stairs are bulldozed becomes unreached next tick: arrival share drops to 0 for it, the feed entry appears, tier V is not revoked (OQ-3 working assumption: tiers are never lost; the Landmark latches).
3. Hub built before tier V Build gate checked: gate is checked only at settlement (core-loops 529); a hub built the day before settlement counts.
4. Tier V awarded then the hub bulldozed: no effect on the tier; Landmark check needs tier V held only.
5. Sky Garden bulldozed after the Landmark: no effect (latched). Before: `landmark_count` keeps counting, `garden_ok` false, no award.
6. Sky Garden `f+3 > 100` (floors 98 and up): invalid with reason "needs 4 floors below the roof".
7. Express shaft with no cars or version change: stop sets are cached per `version`; the garden stop toggle bumps `version` once.
8. All 10 basement floors built while M6 `time_capsule` max 3 reached: capsule rules are M6's, no change.
9. Landmark and a power cut or fire on the same 06:00: the ceremony waits for an active major event to end (one hour cap) **[D]**.
10. Two quarters qualify then one dips: `landmark_count` resets (documented; core-loops OQ-14 interpretation of the 4-quarter Size plus Content hold).
11. Tower of 9,500 people but Mix over 0.50 at tier V Wait fail: tier V is not awarded, hence no Landmark; the report shows which gate fails.
12. Load of a save without `landmark_count`: defaults 0 (save migration is M8; A4 only adds fields with defaults).

## 6. Tuning knobs (data)

| Knob | File | Default | Safe range | Impact |
|---|---|---|---|---|
| `landmark.size` | prestige_tiers | 9,500 | 8,500-12,000 | endgame length (was 11,000) |
| `landmark.content`, `hold_quarters` | prestige_tiers | 0.80, 4 | 0.75-0.85, 2-6 | Standing difficulty |
| `landmark.sky_lobbies` | prestige_tiers | 3 | 3-6 | lift planning depth |
| `underground.cost_slope` | endgame | 0.004 | 0-0.01 | height/depth cost |
| `transit.hub_share_max` | endgame | 0.35 | 0.1-0.6 | how much the hub offloads the lobby |
| `transit.throughput` | endgame | 20 per min | 10-40 | hub crowding |
| `transit.max_hubs` | endgame | 2 | 1-3 | |
| sky_garden cost, upkeep, spaces, fee | facilities | 600,000 / 15,000 / 200 / 15 | placeholder | endgame money sink |
| `perf.*` budgets | endgame | section 3.6 | tests read them | A5 and A6 gates |

## 7. Pacing and the integration test (A6)

`tests/integration/sim/endgame_session_test.gd` (deterministic, staged fixture, funds ample): a **100-floor** tower with basement floors -1 to -4, one reached Transit Hub at -1, 4 Sky Lobbies, an express shaft with the garden stop, a Sky Garden at floor 52, about 9,700 people built by a fixture loader in one stage (like M5, "staged, not built by a player").
Cases (each its own test): (a) **Landmark path**: tiers IV then V awarded at expected settlements, Landmark at quarter 4 of qualifying quarters, ceremony at 06:00, latched; (b) **control without hub** (tier V not awarded, no Landmark); (c) **control without garden express stop** (no Landmark);
(d) **high-rent or low-content control** (counter resets); (e) **perf case**: minute step mean and p99 and culled rows against section 3.6, recorded with `Time.get_ticks_msec()`; (f) **determinism**: two runs identical `state_hash`, 1x vs 10x slicing identical; (g) reachability: every floor from -4 to 100 within 3 lift legs and Wait at peaks at most 45 s on the staged fixture.
A5 provides the fixture loader; A6 owns the assertions. Runtime guard from section 3.6. A6 also records a 10k-person staged run under the culling regime for the director's playtest and drafts the inputs of `production/milestones/m7-report.md` (what built, how to launch, controls, tests, known issues). It does not claim fps.

## 8. Data schema (defaults)

```json
// assets/data/facilities.json : new and changed entries
{"id": "sky_garden", "name": "Sky Garden", "kind": "facility", "tab": "visitors", "tier": 5, "width": 28, "floors_tall": 4, "cost": 600000, "floors": "above", "min_floor": 50, "color": "#5FAE7A",
 "sim": {"group": "sky_garden", "spaces": 200, "fee_per_visit": 15, "upkeep_per_quarter": 15000, "landmark": true}}
// transit_hub: "floors": "above" -> "below"; sim gains {"hub": true, "top_floor": -1}
```
```json
// assets/data/prestige_tiers.json : new block (existing keys unchanged)
"landmark": {"size": 9500, "content": 0.80, "hold_quarters": 4, "sky_lobbies": 3, "garden_min_floor": 50, "ceremony_hour": 6}
```
```json
// assets/data/endgame.json (new)
{"version": 1,
 "underground": {"min_floor": -10, "cost_slope": 0.004, "allow_residential": false},
 "transit": {"max_hubs": 2, "hub_share_max": 0.35, "hubs_for_full": 1, "throughput": 20, "hash_slot": 16, "top_floor": -1},
 "garden": {"hash_slot": 17, "max_counted": 1},
 "perf": {"people_target": 10000, "floors": 100, "step_ms_mean": 7.0, "step_ms_p99": 12.0, "rows_ms": 8.0, "session_s": 150, "baseline_people": 1680, "baseline_step_ms": 1.7}}
```
Cost, upkeep, spaces, fee, colour (check unused) for the garden are placeholders. Comments are for this spec only; the implementer reads every value from data.

## 9. Acceptance criteria and unit tests

Location `tests/unit/sim/` (gdUnit4, deterministic, dictionary fixtures) unless noted.

| Test file | Cases |
|---|---|
| `underground_place_test.gd` | `below` allowed only -1..-10; `above` rejected below 0; footprint anchored at top and needs floor >= -10; support rule; cost mult 1.004 at floor 1, 1.04 at -10, 1.4 at 100; capsule hook fires once on first basement build |
| `underground_lift_test.gd` | shaft through basement; 30-floor cap counts basement; planner path from -1 to 50 in at most 3 legs; no negative-index crash; stairs and escalators underground |
| `transit_hub_test.gd` | requires reached; top floor -1; max hubs; FT1 threshold example 350 vs 212 and 590; throughput cap sends the overflow through the lobby; zero hubs equals M6 baseline hash; Mix unchanged; unreached feed entry |
| `sky_garden_test.gd` | `min_floor` 50 (49 rejected); 4 floors tall and top at most 100; express extra stop on and off, `version` bump; visits hash slot 17; neighbour row; reach rule |
| `landmark_check_test.gd` | FL1 example; equality passes; reset on one miss; needs tier V; needs 3 lobbies, garden, stop; latched; no grant; counter runs from tier IV; ceremony at the next 06:00; save round trip with defaults for old saves |
| `tier_iv_v_award_test.gd` | gates IV and V from dictionary fixtures: hold 2, Mix cap equality, critic_good required, hub reached, grants 1,200,000 and 2,500,000 once, one tier per check |
| `scale_perf_test.gd` (`tests/integration/sim/`) | section 3.6 budgets from `endgame.json`; rows not called per frame; step p99 |
| `endgame_session_test.gd` (`tests/integration/sim/`) | section 7 cases (a) to (g) |

Acceptance: all pass in CI; M2-M6 baselines unchanged when no basement, hub or garden exists (no new state in the hash then); no number outside data; a staged 100-floor tower with 10k+ people runs within the budgets; a full scripted run reaches Landmark; the director's real-hardware fps is recorded (not asserted by CI).

## 10. Open questions for the director [D] (recommended option first)

1. **Landmark hold and size**: keep Size 9,500 plus Content 80 percent for 4 quarters (GDD) **recommended**; alternative Content only for 4 quarters (easier, core-loops OQ-14 reading).
2. **Basement use**: only transport, Transit Hub, services and visitor rooms underground (`allow_residential` false) **recommended**; alternative offices and apartments below ground (cheap density, trivialises height cost and the 12-shaft planning).
3. **Hub position**: top floor must be -1 **recommended** (simple reach test, clear picture); alternative any basement floor.
4. **Hub count**: max 2 **recommended**; alternative 1 (cleaner) or unlimited.
5. **Hub arrival share 35 percent** of worker and visitor inbound trips **recommended** as the placeholder; alternative a smaller effect (hub as pure Mix/visitor booster) or a decisive one (hub required to pass Wait 45 s).
6. **Sky Lobby count for the Landmark**: count distinct sky lobby runs (placements) **recommended**; alternative count floors; alternative require lobbies on floors 15/30/45 only. M5 sky lobbies are drag-sized runs, so GDD "at least 3 Sky Lobbies" is ambiguous.
7. **Sky Garden express stop**: add an optional `sky_garden` stop kind **recommended**; alternative require the garden on a sky lobby floor (then floor 50 is not a free choice and 60 or 75 is the first fit).
8. **Garden count**: 1 counted, more allowed **recommended**; alternative exactly one per tower.
9. **Garden economics**: money sink with small fee (600,000, upkeep 15,000, fee 15) **recommended**; alternative a profit centre (tiny cost, high fee) which makes the final stretch income-led.
10. **Performance proof**: who measures the 60 fps claim, on which hardware? A GPU runner is **recommended** if one exists; otherwise the director's playtest machine. Until then M7 reports proxies only (the M5 report's own caveat).
11. **Performance targets**: 7 ms mean step at 10k people is derived and unverified; accept after A5 re-measures **recommended**, or fix a fixed number now.
12. **Ceremony and major events**: delay the Landmark ceremony while a fire, scare or power cut runs (cap 1 hour) **recommended**; alternative ceremony pre-empts events.
13. **Landmark reversibility**: latched, never lost **recommended**; alternative lose it if Content drops (needs OQ-3 answer, risks a sad ending).
14. **Visuals**: Sky Garden and Transit Hub art, skyline backdrop and ceremony tone belong to art-director, narrative-director and Codex requests; out of this spec (placeholder flat blocks until then).
15. **Basement and M6**: confirm whether M6 made basement building playable; if not, the capsule's `basement_first_built` trigger and A1 land together.

## 11. UI list (Part B; mockups from ux-designer if missing)

- **B1 Build UI**: camera and floor ruler extend to -10; basement drawn dimmed with no sky; build bar shows `below` items only when a basement floor is selected or hovered; ghost shows the anchor at the top floor and "needs floor above"; Transit Hub card (reach state, arrival share, throughput) and Sky Garden card (floor 50 rule, stop toggle, neighbour hints);
  lift editor shows extra stops and the basement extent; locked items show "Tier IV/V".
- **B2 Tower report and ceremony**: Landmark checklist ("Sky Lobbies 2 / 3", "Content 80 percent streak 2 / 4", "Sky Garden floor 50+ with Express stop", tier V held, Size 9,500); unmet row highlighted; ceremony card and final statistics (time taken, peak population, quarters) per tone from narrative-director; skyline backdrop hook at tower height; ceremony auto-pauses and autosaves (natural save point).
- **B3 100-floor readability**: floor ruler in tens, minimap with problem dots, zoom steps unchanged (4 pixel-snapped), people LOD (dot below `DOT_MAX_PX` = **32 px** on-screen person height, was 6 px; person is 112 px tall, so dots at zoom 0.25 (28 px) only, full figures at 0.5 and up (56 px+). Rationale: 6 px never triggered at any zoom step, and 32 px sits between the 28 px and 56 px steps while the art direction asks for a silhouette that reads at 24 px or more. Tsuda's playtest may retune it: change the `DOT_MAX_PX` constant in `src/tower/people_view.gd`; the zoom 0.25 assertion in `tests/unit/ui/overview_readability_test.gd` must then flip to `is_true()`), culling flag from A5, overview tint of load.
- Evidence screenshots (`production/qa/evidence/`): basement view with a built hub; hub card; sky garden ghost at floor 50 and invalid at 49; lift editor extra stop; Tower report with Landmark checklist partial and complete; ceremony card; a 100-floor tower at far zoom with 10k+ people; perf overlay if available.
