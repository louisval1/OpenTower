# Utilities: network rules (systems design)

> Status: draft for game-designer and director review. Owner: systems-designer. Design only, nothing built. Extends `design/quick-specs/m6-events.md` (events, hash slots, guards, Plant Room); does not replace it. Every number is a **default in data** (new `assets/data/utilities.json`, event blocks added to `events.json`). Open choices are **[D]** (section 9). The maintenance rooms, staff and dispatch live in the sibling doc; section 7 lists the interface this doc needs from it.

## 1. Overview

Four utilities: **power, water** (tier I, decided by Tsuda 2026-12-18), **gas** (tier IV, restaurants), **internet** (tier IV, offices). Each has a **plant** in the basement (the supply) and a **riser** the player draws up a **Utility Shaft**. The player draws **branches** along each floor under the rooms. A room is connected when a branch cell lies under its footprint. Power and water are **hard** (an unconnected room cannot open or be leased). Gas and internet are **soft** (the room works at a penalty). Faults are rare, always have a warning, and are fixed automatically by matching maintenance staff, or by a paid contractor. Heating and cooling are **not** included: no room in the data has a need that differs by season, and a fifth line would add drawing work with no new decision. Revisit only if the weather or day-night work adds one.

## 2. Tiers, rooms and loads

| Utility | Unlocks | Plant (basement, fixed footprint) | Plant capacity | Cost / upkeep per quarter |
|---|---|---|---|---|
| Power | tier I (first one free, see 12) | Power Station, 20 wide | 400 | 45,000 / 1,800 |
| Water | tier I (first one free, see 12) | Water Pumphouse, 16 wide | 300 | 40,000 / 1,500 |
| Gas | tier IV | Gas Meter Room, 10 wide | 100 | 25,000 / 900 |
| Internet | tier IV | Data Hub, 12 wide | 200 | 30,000 / 1,200 |

Plants sit on basement floors (below 0). They need the underground build rule (also wanted by time capsule and Transit Hub); if basements are not buildable yet, plants may sit on floor 1 as a fallback **[D1 in section 9]**. A second plant of the same utility adds capacity and redundancy. Unit: **load points** (`load[u]` per room, data).

| Room | Power | Water | Gas | Net | Class |
|---|---|---|---|---|---|
| Office | 4 | 1 | | 2 | power, water hard; net soft |
| Apartment / Condo | 3 / 2 | 2 / 1 | | | hard |
| Snack Bar | 5 | 3 | | | hard |
| Hotel Single / Double / Penthouse / Critic Suite | 2/3/4/4 | 1/2/3/3 | | | hard |
| Cleaning Crew, other maintenance rooms, Security Post | 3 | 1 to 2 | | | hard |
| Bistro | 8 | 5 | 4 | | gas soft |
| Boutique / Clinic | 4 / 8 | 1 / 4 | | 1 / 2 | net soft |
| Event Hall / Cinema | 8 / 10 | 3 / 3 | | | hard |
| Recycling Plant / Transit Hub / Sky Garden | 10/15/10 | 6/4/8 | | | hard |
| Car Park | 3 | | | | power hard |
| Plant Room (backup) | 0 | 0 | | | none; it is a generator, not a consumer |
| Lifts, stairs, shafts, structures | none | | | | exempt, see 6.3 |

Tier I rooms need lines from the first room, so new games are not grandfathered; the starter core (section 12) eases players in instead. `grandfather_quarters` 3 now applies only to rooms in a save made before lines existed (no penalty, a feed line "Connect power" per floor, then the normal rules). 09 says old saves are refused today, so this is a safety net.

## 3. Data model: the line network

- **Utility Shaft** (new `kind: shaft`, staff-only, width 2, built per floor served like a lift, 900 per floor, upkeep 8 per floor per quarter, floors_max 60) **[D2]**. It carries one **channel** per unlocked utility. Riser cost per floor per channel: power 200, water 160, gas 120, net 100.
- **Conduit cell**: one floor cell holding a line of one utility. Branches run in the slab, so they never block rooms, stairs or lifts. Build 30 per cell, upkeep 1 per cell per quarter; bulldoze refunds 50 % (GDD s9).
- **Riser edge**: a vertical link between the same shaft channel on floors f and f+1. **Branch edge**: a link between two adjacent conduit cells on one floor. A **tap** is a branch cell on the shaft's own cell: it joins branch to riser. A **junction** is any conduit cell with three or more links (a tap with a branch each side, or a branch crossing a second shaft). Two shafts bridged by one branch form a **loop**: that is how redundancy is built.
- **Network** = connected component of conduit cells (per utility). **Live** = contains a cell under a plant that is not tripped.
- **Capacity per edge**: `cap_riser` power 300, water 200, gas 80, net 120; `cap_branch` power 60, water 40, gas 24, net 30. Flow is assigned by UN1. Colour in the Lines overlay: grey 0, green < 75 %, amber 75 to 100 %, red over.
- **Draw tool**: pick a utility (or a bundle of several, costed separately), drag up a shaft channel for riser, drag along a floor for branch. Preview shows cost and the load that would be reachable. A tap on a room offers "Connect here", an auto-route to the nearest tap that the player confirms. Works with one finger and with mouse. Erase mode removes cells and warns which rooms would go dark.

## 4. Connection and service states

A room is **connected** to utility u iff at least one conduit cell of u lies under its footprint on any floor it occupies. Its **service state** per utility:

| State | Cause | Counts as DOWN |
|---|---|---|
| NONE | no conduit under the room | yes, permanent, player's choice |
| DEAD | conduit exists, network not live (no plant, plant tripped) | yes |
| FAULT | breakers tripped on that floor (event) | yes |
| SHED | UN1 cut it for over-capacity | yes |
| STRAINED | an edge on its path is at 90 % or more | no, a warning only |
| OK | otherwise | no |

**Effects of DOWN** (data per utility; unconnected and outage use the same table):

| Utility | Vacant room | Occupied room |
|---|---|---|
| Power | cannot be leased, booked or sold; "No power" tag; no rent | income paused, lights off, stress +3 per hour (cap 40), people stay |
| Water | same as power | income paused, stress +2 per hour (cap 40) |
| Gas | Bistro opens, `gas_missing_visit_mult` 0.5 on price per visit | stress +1.5 per hour to diners (cap 20) |
| Net | Office leases, `net_missing_rent_mult` 0.85 on rent | stress +1 per hour to workers (cap 15) |

Stress from outages (FAULT, DEAD by trip, SHED by event) is flagged `event` and excluded from evaluation peaks for `stress_excluded_min` 120 (m6 fairness). NONE and persistent SHED are **not** excluded: they are the player's wiring, so they grade the room red and the normal two-red-quarters rule applies (GDD s6). No new "tenant leaves" rule.

## 5. Formulas

### UN1 Flow, path and shedding
Each room's demand for u is routed along the **shortest path** (fewest edges, ties by lower cell id) from the nearest live plant in its network. `flow(e) = sum of load[u] of rooms whose path uses edge e`. While any edge has `flow(e) > cap(e)`, shed the room routed through it with the **longest path** (ties: higher uid) and recompute. Plant supply: the plant is an edge of capacity `plant_cap`, same rule. Shed rooms are SHED until a recompute finds room.

| Symbol | Type | Range | Description |
|---|---|---|---|
| load[u] | int | 0-20 | Room demand, section 2 |
| cap(e) | int | cap_branch, cap_riser or plant_cap | Edge limit, section 3 |
| flow(e) | int | 0 to total demand | Load through edge e |
| util(e) | float | 0 to flow/cap | `flow / cap`; STRAINED at 0.9 (`strain_pct`) |

Output: flow is never negative; shed set is a pure function of the geometry and the live-plant set (deterministic, no RNG). Recompute runs on build, bulldoze, event start and end, never per frame; cost O(cells) per utility.
Worked: Power Station 400, two risers; riser A feeds floors 2 to 12 with demand 230 (under 300): OK. Add 25 offices (100) to riser A floors: flow 330 > 300, so the topmost-path rooms are shed first, 8 offices (32) until flow 298. A second plant adds nothing here: the riser is the limit, so the fix is a second riser or a loop.

### UT1 Outage duration and outcome (line fault, burst pipe, plant trip)
`t_fault = t0 + W`; `t_arrive = t0 + T_travel` (the matching staff member is dispatched at warning start t0, sibling doc supplies `T_travel`); `t_rest = max(t_fault, t_arrive) + R`; `O = t_rest - t_fault = max(0, T_travel - W) + R`. Handled iff `O <= H`. With no matching staff on the tower, `O = unattended_min`.

| Symbol | Type | Range | Description |
|---|---|---|---|
| W | int min | line fault 20, burst pipe 15, plant trip 30 | Warning |
| R | int min | 20, 25, 40 | Repair work |
| H | int min | 30, 30, 60 | `handled_max_min` |
| T_travel | int min | 0-240 | Walk, lift wait, ride (shared with staff doc) |
| O | int min | 0 to `unattended_min` 480 (plant trip 360) | Outage length |

Worked: line fault, `T_travel` 12: `O = 0 + 20 = 20`, handled. `T_travel` 40: `O = 20 + 20 = 40`, lost. Handled needs `T_travel <= W + (H - R)`: fault 30, burst 20, plant trip 50.
**Contractor order** (`contractor_cost` 5,000): restores at `t_order + contractor_total_min` 35 (floored at `t_fault`). Order during warning (t0): `t_rest = t0 + 35`, O = 15 for a fault, handled. Latest handled order: `t_fault + H - 35` = t0 + 15 for a line fault. Funds floor guard as m6 guard 6.

### UT2 Daily event chance
`p_day = clamp(rate_q * event_rate_scale * haz / days_per_quarter, 0, p_day_max)`; fires iff `hash_range(seed, type_index, day, 16, 10000) < round(10000 * p_day)`. `days_per_quarter` is read from time data (2 now); **m6 EV1 divides by a fixed 4 and its day-based guards assume a longer quarter: the implementer reads one value for both and the director confirms the m6 guard days** (note for producer).

| Symbol | Type | Range | Description |
|---|---|---|---|
| rate_q | float | line_fault 0.10, burst_pipe 0.05, plant_trip 0.03 | Chance per quarter |
| haz | float | 1 to `haz_max` 3 | 1 unless option 3 of [D3] is on, then UT4 |
| p_day_max | float | 0.10 | Clamp |

Worked: line fault, haz 1: `0.10 / 2 = 0.05`, threshold 500. About 0.18 utility events per quarter in total, one per roughly 5 to 6 quarters (about one per hour of real time at default speed), plus the m6 majors at about 0.2: "not often". Range: min 0 (scale 0 or no eligible target), max 0.10.

### UT3 Rebate loss (only when lost)
`L = min(loss_cap, loss_q_per_hour * sum(income_last_q of DOWN rooms) * O / 60)`, `loss_q_per_hour` 0.0625 (= m6 FD1 power cut: 0.25 of a day at four days per quarter), `loss_cap` 40,000, charged to `event_losses` ("Outage rebates"), clamped by the funds floor. Worked: 3 floors, 12 rooms earning 60,000 last quarter in total, O = 90: `0.0625 * 60,000 * 1.5 = 5,625`. Handled outages cost no rebate. Range 0 to 40,000.

### UT4 Strain hazard (only if [D3] option 3)
`haz = 1 + strain_slope * max(0, u_max - u0) / (1 - u0)`, `u_max` = highest `util(e)` of that utility, `u0` 0.8, `strain_slope` 2, clamped to `haz_max` 3. Worked: `u_max` 0.95: `1 + 2 * 0.15 / 0.2 = 2.5`. Range 1 to 3.

### UC1 Line cost
`cost = shaft_floors * 900 + sum over channels(riser_floors * riser_cost) + cells * 30`. Worked: a 40-floor shaft with power and water risers, 150 rooms times 12 cells: `36,000 + 40 * 360 + 1,800 * 30 = 104,400`, plus plants 85,000. Upkeep about 5,000 per quarter all-in; to be checked in `production/balance/` so tier V and Landmark stay reachable (needs a balance re-run before any build).

## 6. Rules

### 6.1 Events (new, same guard list and log as m6)
All use `hash_range` slots 16 roll, 17 target, 18 span, 19 start offset (m6 uses 8 to 15). Events have `min_tier` 2 and a per-utility `grace_quarters` 3 counted from the **tier II award** (not from the free starter plant, which exists from minute one), so the first fault is at least 3 quarters (6 game days) after the maintenance room becomes buildable. Gas and internet count from their first player-built plant. A roll that fails a guard is skipped, not deferred (m6 3.1).
| Event | Class | What happens | Levers |
|---|---|---|---|
| Line fault | minor | Breakers trip on `span = 2 + hash(18, 3)` consecutive connected floors (2 to 4, mean 3) of one utility, riser stays live. Start offset hashed in 360-1260. The 20-minute warning is "Lights flickering, floors 12 to 14" (water: "Pressure dropping") | Matching staff (auto), contractor 5,000, a loop (2nd riser) does not help a branch fault, it helps plant trips |
| Burst pipe | minor | Water only, one floor. Floor FAULT; after `leak_spread_min` 60 unfixed, the floor below is wet: closed `dry_min` 120, repair `wet_repair_pct` 3 % of build cost per room (like scorched) | same, plumbing trade |
| Plant trip | major | One plant (hash over plants of that utility) loses its capacity. If remaining live capacity covers demand: "Backup holds", handled, no effect (a second plant is the build-ahead lever). Otherwise UN1 sheds. All power plants lost: lifts stop like m6 power cut | Matching staff at the plant, contractor, power: Plant Room |

Line fault and burst pipe may overlap a major except a power outage active (skip: power faults are skipped while an m6 outage runs). One active line event per utility. Eligible target: at least `min_rooms_hit` 2 connected rooms on the span; none eligible: skip. Outcome handled or lost by UT1, logged with `cost_full`, `cost_charged`, `loss`. Feed severity: fault 2, burst 2, plant trip 3 (pinned). Save: active events resume from `to_dict`.

### 6.2 Plant Room and the m6 power cut
- The **Power Station** is the tower's substation: it draws on the city grid, so an m6 **power cut** kills it (all power DEAD) and the m6 rules run unchanged (lifts freeze, 30 min brownout, 60 min outage, generator order).
- The **Plant Room** stays as written in m6 (tier III, above ground, unconnected, backup power): it still turns the city power cut into "Backup power holds" and now also makes a **power plant trip** handled with cost `plant_fuel_cost` 1,500. It does **not** protect against a line fault (wiring) or a water, gas, internet event. No change to its data. Plant Room is not drawn on a network.
- Plant trip of power with Plant Room: handled outright. Without it, the partial-capacity rule applies first.

### 6.3 Lifts and exemptions
Lifts, stairs, shafts, structures, the Utility Shaft and the Plant Room have no connection state. Lift cars stop only through the m6 outage rule (city cut, or a power plant trip that leaves zero live power capacity and no Plant Room). They are not shed by UN1.

### 6.4 Ageing and wear **[D3]**
1. **None** (rates fixed). Simple, no treadmill.
2. **Age**: `haz = 1 + age_slope * quarters_since_built`, reset by a maintenance "renew" job. Adds a chore the player cannot skill around.
3. **Load stress** (UT4): lines near capacity fail more often. Uses state that already exists, reads on the overlay (amber and red lines), and rewards second risers.
**Recommend 3.** It makes capacity matter beyond the shed rule and needs no new state. Option 2 can be added later behind the same `haz` hook. Default shipped with 3 on but `haz_max` 3 tunable; set to 1 for option 1.

## 7. Dependencies and interface needed from the maintenance doc
- Job record `utility_repair {utility, trade, floors, node, t0, R, H}` with trades electric (power, plant trip power), plumbing (water, burst), gas, network. Staff of the matching trade, dispatched at **warning start**, report `T_travel` and `R` (UT1 reads them). Cleaning staff never take utility jobs (the Cleaning Crew stays the cleaning variant; m6 pests unchanged). Utility jobs rank above cleaning jobs. Maintenance rooms have loads (section 2) and upkeep owned by that doc.
- m6: reuse guards, funds floor, feed, log, `closed_floors` for wet floors, `income_last_q`. Time data for `days_per_quarter`. Registry candidates (need a yes): `utility_cap_*`, `loss_q_per_hour`, `handled_max_min`, formulas UN1, UT1.
- Evaluation: `event` flag excludes outage stress (section 4).

## 8. Edge cases
1. Room bulldozed or moved: its load leaves the flow at once; a conduit cell can be bulldozed under a room, which turns it NONE (confirm dialog names affected rooms).
2. Plant bulldozed mid-event: network becomes DEAD; event outcome recomputed next minute (m6 edge 5).
3. Cut line mid-network: downstream becomes a separate component; if it holds a live plant it stays live, else DEAD. Loops survive one cut.
4. A room spanning two floors (Cinema, Sky Garden): connected if any occupied floor has conduit under it.
5. No plant of that utility ever built: all rooms NONE or DEAD; events never roll (no plant, no target).
6. Two plants tie for nearest: lower plant uid. Equal paths: lower cell id (deterministic).
7. Fault on a floor whose rooms are all vacant: skipped by `min_rooms_hit`.
8. Event during pause or at 1x versus 10x: whole-minute timers, same as m6 edges 1 and 2.
9. Contractor refused by funds: button disabled with reason (m6 edge 9). Without any staff or funds the outage ends at `unattended_min`, so every event can end.
10. Grandfathered rooms after the grace: evaluation turns red; the player sees the feed lines from tier II.
11. Existing saves: no utilities state; migration places nothing, grandfather timer starts at the first load after the update (no tier gate any more).
12. Performance: BFS per utility only on edit and event, O(cells); 5,000 cells at 60 fps required.

## 9. Open decisions [D] (recommended first)
- **[D1] Basement plants**: (a) plants need the basement build rule (recommended; matches "basement plant"); (b) allow floor 1 until basements exist.
- **[D2] Shaft**: (a) new Utility Shaft, width 2, all channels (recommended: lift code stays untouched, floors_max 60); (b) channels share the Service Lift shaft (literal "service shaft", fewer shafts, but ties cap 30 floors to lifts).
- **[D3] Ageing**: options in 6.4; recommend 3 (load stress).
- **[D4] Soft versus hard**: (a) power and water hard, gas and internet soft (recommended: later tiers must not remove income); (b) all hard; (c) all soft (weakest drawing pressure).
- **[D5] Grandfathering**: settled by the tier I decision for new games: none (the starter core replaces it). Remaining choice for migrated saves only: (a) 3 quarters (recommended); (b) none.
- **[D7] Starter core** (shared with 03 D8): (a) free plants plus free riser to floor 8, branches paid (recommended); (b) free plants only; (c) nothing free.
- **[D6] Flow model**: (a) shortest-path shedding, UN1 (recommended); (b) simple room count per riser (easier, less mesh play).

## 12. Easing in at tier I (new, 2026-12-18)

Every tier I room (Office Suite, Apartment, Snack Bar, Coffee Stand, Convenience Store) is a hard consumer, so a first-time player must be able to open a room within minutes without a plant or riser decision.
- **Starter core** (`starter_core: true`, new game and tutorial tower): a free Power Station and Water Pumphouse in the basement, a free Utility Shaft with power and water risers floors 1 to `starter_riser_floors` 8, plants refund 0, upkeep waived while the tower is tier I (charged from the tier II award), full normal capacity (400 and 300 load; a tier II tower of about 110 rooms needs a second power plant at full price). The player draws only branches, so the first purchase is a drag, not a plant.
- **Tier I auto-branch**: while the tower is tier I, a placed room with a tap within `auto_branch_reach` 12 cells draws its own branch (paid at normal cell price, shown as one undoable "Auto-connected" feed line). From tier II the player draws, with the existing "Connect here" auto-route offered as before. Placing a room above floor 8 shows "Extend the shaft" with the cost.
- **Unconnected rooms**: a vacant room without lines shows the "No power" tag and cannot be leased (section 4), with the single hint "Draw a line here", never a stress penalty (it has no tenants).
- Costs and balance: see 03 sections 1, 7 and 9 (D8). The rooms keep the rent-free "cannot open" rule, so population is lost only if the player leaves rooms unwired.

## 10. Tuning knobs (all in data)
`plant_cap`, `cap_riser`, `cap_branch`, `load[u]` per room, `strain_pct` 0.9, `grandfather_quarters` 3 (migrated saves only), `starter_core`, `starter_riser_floors` 8, `auto_branch_reach` 12, costs in section 3, down-stress rates and caps (section 4), `gas_missing_visit_mult` 0.5, `net_missing_rent_mult` 0.85, per event: `rate_q`, `W`, `R`, `H`, `unattended_min`, `contractor_cost` 5,000, `contractor_total_min` 35, `span` range, `leak_spread_min` 60, `dry_min` 120, `wet_repair_pct` 0.03, `loss_q_per_hour`, `loss_cap`, `min_rooms_hit` 2, `grace_quarters` 3, `haz_max`, `u0`, `strain_slope`. Tune order: warnings, rates, costs, losses; never weaken stress rules (m6).

## 11. Acceptance criteria and tests (gdUnit4, `tests/unit/sim/`)
| File | Cases |
|---|---|
| `utility_network_test.gd` | Connected iff a cell under the footprint; gap disconnects; loop survives one cut; two-floor room; erase turns room NONE; UN1 worked example (flow 330 sheds 8 offices to 298); tie by uid; deterministic across 100 shuffles of placement order |
| `utility_state_test.gd` | NONE blocks lease for power and water, not gas and net; gas 0.5 and net 0.85 multipliers; STRAINED at 0.9 gives no effect; outage stress flagged `event`, NONE not flagged; grandfather timer |
| `utility_event_test.gd` | UT2 threshold 500 at haz 1 and 1250 clamp; slots 16 to 19 only, no engine RNG; guards skip not defer; span 2 to 4; UT1 examples (O 20 handled, 40 lost); contractor window t0+15 handled, +16 lost; plant trip with spare capacity is no-op; Plant Room handles power trip, not a line fault; power cut still follows m6 numbers; unattended end at 480 |
| `utility_loss_test.gd` | UT3 example 5,625; handled costs 0; cap 40,000; funds floor |
| `utility_save_test.gd` | Network and active events round trip; 1x versus 10x same `state_hash`; scale 0 leaves baselines unchanged |
Acceptance: all pass; `event_rate_scale` 0 leaves M2 to M6 baselines identical; no utility number outside data; a balance re-run shows tier V and Landmark still reached.
