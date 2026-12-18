# Utilities 09: Build Plan (stages, owners, gates)

Status: DRAFT for director review (producer, 2026-12-18). Planning only, nothing is built. Reads: BRIEF, 00 (whole), 01 to 08 (headings and open choices), `production/roadmap.md`, `assets/data/simulation.json`, `events.json`, `endgame.json`, and the slot and quarter code paths in `src/sim/`. Sizes are rough: **S** about 2 to 4 working days, **M** 1 to 2 weeks, **L** 2 to 3 weeks of agent pipeline time. There is no sprint history, so these sizes are **not calibrated to velocity** (confidence: low to medium).

## 1. Where this sits on the roadmap

This plan replaces roadmap row 8 ("Content: new rooms, events, size L"). It is much bigger than one L: about 35 new ids (4 plants, a shaft, the Maintenance Room, 13 shops, 5 services, 6 lobby items, 5 add-ons) plus 4 new event types. Stage A can run now, beside roadmap row 6 (polish batch). **Stages B onward wait for roadmap rows 1 and 2**: the regression suite and the R7 balance re-run at real-time pace. Every balance gate below compares against the **R7 baseline**, not run-013/014. 03 used run-014 award quarters (II q1, III q4, IV q14, V q18, Landmark q19), but run-014 uses a Landmark gate of 930 and the roadmap now says 1,900, so those quarters cannot be the reference.

Ordering rule: the supply-and-demand backbone and the cheap visible wins come first. Every stage must ship and be playable alone, and any later stage can be cut without breaking an earlier one.

## 2. Reconciliation done before any stage (part of Stage A)

### 2.1 Hash slots
The slots in use today come from the data and the code:

| Slot | Owner | Source |
|---|---|---|
| 7 | hotel booking | `simulation.json` `booking_slot` |
| 8, 9 | visit count, visit jitter | `simulation.json` `visits.hash_slots` |
| 10 | M5 (8 to 10 range) | m5 spec |
| 11 to 15 | M6 events: roll, target, response, schedule, capsule | `events.json` |
| **16** | **Transit Hub** | `endgame.json` |
| **17** | **Sky Garden** | `endgame.json` |
| 7101 | first move-in jitter | `simulation.gd` `SLOT_MOVE_IN` |
| 7919 | departure jitter | `sim_config.gd` |

**Conflict:** 01 and 07 both claim 16 to 19, and 00's proposed fix also gives 16 to 19 to 01. **Slots 16 and 17 already belong to the endgame.** The adopted allocation is:

| Slots | Owner | Use |
|---|---|---|
| 18, 19 | reserved | endgame growth, do not use |
| 20 to 23 | 01 lines | fault roll, fault target, duration and outcome, strain (only if ageing is ever adopted) |
| 24 to 27 | 07 security | burglary roll, target, detection and desk, loot and vacate |
| 28 to 32 | 06 services | demand for concierge, laundry, valet, parcel, bell (replaces the named `svc_demand_<id>` keys) |
| 33, 34 | 08 shops | 33 `shop_need` (uid = person, day x 64 + type index), 34 `shop_lease` |
| 35 to 39 | reserved | 00 shared trips if ever needed; 00's `grocery_trip_p` and `shop_trip_p` are replaced by 08's `p[type][pool]` on slot 33 |

Each slot stays in its owner's data file. One new unit test, `hash_slot_registry_test.gd`, reads every `assets/data/*.json` slot key plus the two code constants and fails on a duplicate. The table also goes into `design/registry/entities.yaml`. 02 needs no slot because dispatch has no randomness.

### 2.2 Days per quarter
The rule is that `simulation.json` `time.days_per_quarter` (now **2**) is the only quarter length. A game day is about 5 real minutes at default speed, so a quarter is about 10 real minutes.

- **Bug found:** `src/sim/event_director.gd` line 109 divides `rate_q` by a literal `4.0`. At 2 days a quarter, every M6 event fires at **half** its designed per-quarter rate. The fix is to divide by `days_per_quarter`. This doubles today's event frequency, so it needs the balance gate (event_rate_scale 0 and 1). The fallback defaults of 4 in `event_director.gd` (the `days_per_quarter` field) and `power_cut_event.gd` (`outage_loss`) should read the config value; the call sites already pass the right number.
- Durations are written in game minutes or days, never in quarters. Graces stay in quarters and are read as `quarters x days_per_quarter` days. There is one global `event_grace_quarters` (now 4, which is 8 days) with per-event overrides listed (00 conflict 10).
- 01's `loss_q_per_hour` is re-expressed as a fraction of one day's income, the same as M6's FD1.
- 00's `need_grace_days` 3 (1.5 quarters) and 01's `grandfather_quarters` 3 (6 days) stay as written.

## 3. Stages

Every stage closes with: unit tests green in CI, a run-and-observe screenshot set in `production/qa/evidence/`, a stage report, a devlog post, and Tsuda's sign-off. The **balance gate** (BG) means the bot runs office, residential, hotel and mixed, with 3 seeds, at event_rate_scale 0 and 1. It passes when award quarters are within +1 of the R7 baseline, there are no negative funds, q8 funds are at least 70 % of baseline, the Landmark population margin is at least 8 %, and `util_share_pct` sits inside 03's band.

### Stage A: Foundations and cheap fixes (S)
- **Scope:** guards spawn (07 s6: `facility_sim.gd` stops skipping role `guard`; one per shift, staff, not in the census); the days-per-quarter fix (2.2); the hash-slot test (2.1); Cleaning Crew `occupants` 4 (02 D7); a `staff` ledger view with sub-lines technical, cleaning, security and service (view only, no new charge); balance bot ledger columns (03 s8).
- **Depends on:** nothing. Runs beside roadmap row 6.
- **Owners:** gameplay-programmer (guards, quarter fix), tools-programmer (slot test, bot columns), economy-designer (sign-off on crew 4 and the ledger view), qa-tester (evidence).
- **Evidence:** a guard visibly walking the Post at day and night; M6 fire and scare tests unchanged; `event_roll_test` updated to the new divisor.
- **BG:** yes, because the quarter fix changes event frequency.
- **Devlog:** "Guards report for duty". **Art:** none (guard sheets exist from M4).
- **Risk:** doubling the event rate may push stress over the gates. Mitigation: re-tune `rate_q`, not the divisor.

### Stage B: Supply-and-demand backbone and the Shortage Report (M)
- **Scope:** 00 section 3 (fill, a moving average of fill, U, the three effects) and section 4 (the Shortage Report), running only on needs that already exist: meals, lift capacity and hotel cleaning. Add a Shortages tab in the tower report and a pin in the feed for severity 3 (00 D4a). Reuse the wishes (8b) and add complaint key aliases. The productivity effect follows Tsuda's call on key decision 4 in the README.
- **Depends on:** A, roadmap rows 1 and 2.
- **Owners:** systems-designer (final spec of `supply_demand.json`), gameplay-programmer (sim), ui-programmer (tab), ux-designer (row layout), writer (row strings), qa-lead (test plan).
- **Evidence:** a unit test for 00's worked example (11 offices, one Snack Bar: fill 0.68, U 0.19, rent x0.971); grace and ramp timing tests; a report screenshot on PC and tablet.
- **BG:** yes. Also check that no single need at fill 0 turns a 70+ facility red (00 s6.3).
- **Devlog:** "Why are my workers hungry?". **Art:** none (UI icons from the existing set).

### Stage C: Early retail variety (M)
- **Scope:** the 08 tier I and II shops (Coffee Stand, Convenience Store, Cafe, Florist, Salon and Barber, Pharmacy); the Food and Shops tab split (08 D1a); per-person footfall on slot 33; the resident pantry with the Convenience Store refill; the `lunch_cover` hungry-floor overlay; new rows in `neighbours.json` (`daily` group, 08 D2). **Shop tenancy stays behind its flag, off** (08 D6a).
- **Depends on:** B, because unmet meals and groceries show up as report rows.
- **Owners:** game-designer (catalogue sign-off), economy-designer (prices, `be` values), gameplay-programmer, ui-programmer (tabs, ghost forecast), art-director plus technical-artist (variants and seat anchors).
- **Evidence:** 08 acceptance items 1, 5, 6 and 7 as unit tests; a playtest check that a new player sees 3 or more food choices in 5 minutes; noon queue screenshots before and after a Cafe.
- **BG:** two runs. Without new shops, awards are unchanged. With a new "high-street" bot, awards are no later than +2 quarters.
- **Devlog:** "Lunch is served (and coffee, and groceries)". **Art:** AR-024 retail wave 1 (15 images).

### Stage D: Power and water lines (L)
- **Scope:** Power Station and Water Pumphouse in the basement; the Utility Shaft (01 D2a); drawing risers and branches (04 D1 A, axis-locked drag, one Confirm per stroke on touch); one overlay per utility; connection states; capacity and shedding (01 UN1); grandfathering for 6 days. **Faults stay off** until Stage E. Unlocks at **tier I** (Tsuda, decided); gas and internet stay tier IV (Stage F). Because every tier I room is now a hard consumer, this stage also ships the **starter core** (01 section 12: free plants and an 8-floor riser, plant upkeep waived in tier I), the tier I auto-branch, and the core tutorial steps (04 section 8: T17 and T19 are no longer optional). The staged tutorial tower is pre-wired.
- **Ordering with Stage C (open, README decision 11):** recommended order stays B, C, D, because C is a cheap visible win and its shops only need a `load` value in data. C ships with no line rule, so its tier I shops are not wired until D lands; the C balance gate is therefore re-run once at the end of D with lines on. If Tsuda prefers D before C, nothing else in the plan changes except that D then waits only for B.
- **Depends on:** B. An ADR from technical-director on the line-network data model and the flow solver is needed before code starts.
- **Owners:** technical-director (ADR), systems-designer, gameplay-programmer (network and flow), ui-programmer (drawing tool, overlay), ux-designer, accessibility-specialist (overlay colours and patterns), performance-analyst (flow cost at 240x on a throttled tablet), art-director.
- **Evidence:** 01 section 11 tests; the same `state_hash` at 1x and 16x and across save and load; a drawing flow screenshot set for mouse and touch; a perf trace.
- **BG:** yes, with `util_share_pct` in band (tier I up to 5 %, tier II 3 to 6 %, 03 section 7) and a bot that wires every floor, run at both `start_funds` 1,000,000 and 2,000,000, starter core on and off (03 section 8, item 0). Stage D does not close until the tier II award at q1 holds within +1 quarter at the final start funds.
- **Devlog:** "Drawing the building's veins". **Art:** AR-025 plants and riser, AR-026 lines and junctions (05 wave 1, pilot first).
- **Risk:** save format change. Bump the save version; old saves are refused, which is the current policy.

### Stage E: Maintenance rooms, automatic dispatch, the cleaning variant (M)
- **Scope:** Maintenance Room with trade seats (02 D1 C), unlocked at tier II so it is buildable at least 3 quarters before the first line fault (01 section 6.1 counts the grace from the tier II award); one dispatch engine for all staff, with priority order intruder, class-3 utility, booked clean, errands (00 conflict 6); visible travel by service lift and stairs; line fault events (01 6.1) on slots 20 to 22; the contractor fallback; the Night duty toggle (02 D2a); the Cleaning Crew widened to floor rounds and the scruffy flag (02 s9); the maintenance dashboard (hotkey M, 04 D7A).
- **Depends on:** D for faults. Floor rounds only need A.
- **Owners:** game-designer, ai-programmer (dispatch and job pick), gameplay-programmer, ui-programmer (dashboard, panel), writer (feed lines), sound-designer (calm repair cues, 05 s11).
- **Evidence:** 02 section 14 tests (no teleport, contractor timing, two electricians never sharing a job); screenshots of a repair in progress and of a scruffy floor.
- **BG:** yes, with the bot placing 1 room per 20 floors.
- **Devlog:** "Who fixes the lights?". **Art:** AR-027 maintenance and cleaning rooms, AR-028 staff sheets.

### Stage F: Gas and internet (M)
- **Scope:** Gas Meter Room, Data Hub, two more line channels, soft penalties (01 D4a), and Gas Fitter and Network Technician seats added automatically.
- **Depends on:** D, E.
- **Owners:** systems-designer, gameplay-programmer, ui-programmer, art-director.
- **Evidence:** soft penalty tests (Bistro visit price x0.5 without gas); overlay screenshots.
- **BG:** yes, at tiers IV and V.
- **Devlog:** short post. **Art:** 05 wave 2 (the rest of the plants, data and gas pieces).

### Stage G: Later retail and shop tenancy (M)
- **Scope:** the 08 tier III and IV shops (Bookshop, Grocery Market, Bank Branch, Gym, Fine Dining, Furniture Showroom, Electronics Store, extra Boutique and Bistro skins); tenancy turned **on** once the high-street bot passes (08 D6a); the existing visit shops stay exempt (08 D3a).
- **Depends on:** C. Gas and internet soft needs need F, but G can ship before F if those needs are hidden.
- **Owners:** game-designer, economy-designer, gameplay-programmer, art-director.
- **Evidence:** 08 acceptance items 2 to 4 (arrears, leave and re-let, `closed_utility`).
- **BG:** high-street bot plus the standard set.
- **Devlog:** "The high street". **Art:** AR-024 waves 2 and 3 (20 images).

### Stage H: Services, phase 1 (M)
- **Scope:** the lobby item slot model (2 m slots, 00 conflict 5), decor items (Plant, Bench, Sculpture, Info Kiosk), Concierge Desk (tier III), Laundry (linen carry by the Cleaning Crew), Valet Stand (needs a Car Park), `S_svc`, and the complaint keys.
- **Depends on:** E (staff engine), B (report).
- **Owners:** game-designer, gameplay-programmer, ui-programmer (Lobby sub-group), art-director, writer.
- **Evidence:** 06 section 12 tests; lobby placement screenshots on touch and click.
- **BG:** yes. The total non-tenant Content bonus must stay at or under 0.04 (00 s6.6).
- **Devlog:** "At your service". **Art:** AR-029 services (desks, laundry room, valet stand, staff).

### Stage I: Security, crime and cameras (M to L)
- **Scope:** Security Desk (prevention) next to the Post (response) (07 D1a); the burglary event on slots 24 to 27; the intruder enters only via the lobby; cameras, locks, alarms and patrol routes; crime stress counts toward happiness (07 D3a, subject to Tsuda's call); optional insurance; cameras go off during a power cut.
- **Depends on:** A (guards), E (dispatch), H (lobby slots). Cameras also read D's power state.
- **Owners:** systems-designer, gameplay-programmer, ai-programmer (intruder route, guard response), ui-programmer (camera rings, toggles), writer (victim complaints), qa-tester.
- **Evidence:** 07 section 12 tests; a screenshot set of an intruder being turned away and of a robbery that went through.
- **BG:** yes. Expected owner loss is under 100 per quarter, and the stress effect is checked against the tier gates.
- **Devlog:** "Someone tried the door on 23". **Art:** AR-030 security (desk, cameras, intruder, alarm).

### Stage J: Services, phase 2 (S to M, optional)
- **Scope:** Parcel Room and Locker Bank, Bell Desk with the Porter's public lift escort (06 D5a).
- **Deferred past v1:** Maintenance Depot (02 D6), Concierge L3 (06 D2), dry cleaning, daycare, arcade, water mop-up (02 D8), ageing lines.

## 4. Data files and registry entries

**New data files:** `supply_demand.json` (00), `utilities.json` (01), `maintenance.json` (02), `services.json` (06), `security.json` (07), `shops.json` (08). For UX numbers, 04 names `ui.json`, which does not exist. Add it, or put the numbers in `touch_input.json` and settings: ux-designer decides in Stage D.
**Extended:** `facilities.json` (all new ids, crew occupants 4), `events.json` (line fault and burglary blocks), `prestige_tiers.json` (one unlock table), `neighbours.json`, `room_variants.json`, `tutorial.json` (04 s8), `audio_events.json`. 06 cites `tenant_wishes.json`, which is not in `assets/data/`. systems-designer must find where wishes live before Stage B.
**Registry (`design/registry/entities.yaml`, empty today):** ids for the plants (01 names: `power_station`, `water_pumphouse`, `gas_meter_room`, `data_hub`), `utility_shaft`, `maintenance_room`, `cleaning_crew` (widened), the 13 shops, the 5 services, `security_desk`, the add-ons, `burglary` and the line fault events. Formulas: UN1, UT1 to UT4, UC1, OR1, CR1 to CR4, U and fill, shop H, `lunch_cover`, pantry, `S_svc`. Constants: `days_per_quarter`, the hash slot table, `wage_per_seat_per_quarter` 600, guard wage 750, `external_fee`, `theft_stress`, `lobby_polish`, `content_bonus_cap`, `opex_share_cap`, `shortage_stress_cap`.

## 5. Risks

| Risk | P | I | Mitigation |
|---|---|---|---|
| Combined running costs break tier pacing (each doc says "under 1 %" alone) | M | H | 00 `opex_share_cap` 12 %; a BG at every stage; economy-designer owns the sum |
| The R7 baseline is late, so gates have no reference | H | H | Only Stage A starts before it |
| Line flow plus extra staff agents cost too much on tablet at 240x | M | H | Perf trace in D and E; flow recomputed only on edits and faults |
| Save format churn across 9 stages | H | M | One version bump per stage, migration test from the previous stage |
| Too much to learn (lines, needs, staff, crime) | M | H | 00 s6.2: a need counts only after its unlock and a tooltip; tutorial steps in D |
| Lines at tier I add a new first-hour task and early cash pressure at the 1,000,000 start | M | H | Starter core, tier I auto-branch, core tutorial steps, balance gate at both start funds (03 s8 item 0) |
| Art volume, about 300 files | H | M | Pilot-first waves; retail and lines first |
| The quarter fix raises event stress | M | M | Re-tune `rate_q` in Stage A |
| Decisions still open block specs | H | M | README key decisions; nothing past A starts without its decisions |
