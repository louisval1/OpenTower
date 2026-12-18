# Utilities 02: Maintenance Rooms and Staff

Status: DRAFT for director review (game-designer, 2026-12-18). Design only, nothing is built. Open choices are **[D]** with a recommendation, collected in section 11.
Sources read: BRIEF, GDD s4/s8/s8b/s10, `m4-prestige-tier2.md` (3.4 Cleaning Crew), `m6-events.md`, `two-clock-pace.md`, `facilities.json`.
Fault generation (what breaks, how often, ageing lines) belongs to the utility-lines doc. This doc consumes a **fault record** `{trade, source floor, x, affected floors, severity class 1-3, report minute}` and decides who fixes it and how it ends.

## 1. Overview

The player never dispatches anyone. They place **maintenance rooms**; each houses paid staff who stand by, are sent automatically when a fault or a dirty job appears, walk and ride through the tower like any person, and repair at the spot. A room's staff are its upkeep. There are two room families that share one dispatch engine: the technical **Maintenance Room** (electric, water, gas, data trades) and the **Cleaning Crew** (the existing tier II room, widened). The pillars served: "feels real, not a simulation" (staff are seen walking, riding, kneeling at a panel), "no twitch pressure" (nothing needs a click; the lever is where and how many rooms you build), and the M6 rule that every fault ends in a recorded outcome.

## 2. Player fantasy

You are a building owner, not a dispatcher. A floor flickers dark, a feed line says "Power out, floors 12-14", and you watch a technician cross the lobby, wait at the service lift, ride up, kneel at a panel; the lights return. If it went badly you can see why: the room was too far, the service lift was missing. MDA aesthetic: Sensation and Challenge (via placement and coverage); SDT Competence (readable cause for each outcome) and Autonomy (build more, closer, or add night cover).

## 3. Room structure: generalist or per-trade? [D1]

| Option | For | Against |
|---|---|---|
| A. One generalist room, multi-skilled staff | Simplest; one button | Trades do not matter; gas/data unlocks feel like nothing |
| B. One room type per trade (electric, water, gas, data, cleaning = 5 rooms) | Strong identity | Five footprints and tab entries, coverage micromanagement, 5 x upkeep for a low-traffic job; fights the small-population balance |
| C. **One Maintenance Room with trade seats, plus the Cleaning Crew** | Trades are real (seat names, skills) but cost no extra rooms; new lines add a seat, not a building; matches the director's "cleaning variant of the maintenance room" | Slightly more rules than A |

**Recommend C.** The room has four **trade seats** (Electrician, Plumber, Gas Fitter, Network Technician). A seat is **active** (staffed and paid) only while the tower has that line type built; a tower with power and water pays two seats. A fault can only be taken by a staff member holding its trade. Cleaning is the same engine with a different job set, which is exactly the "variant" the director described.

## 4. Rooms, footprints, tiers (all data in `facilities.json`)

One fixed footprint each (GDD s4); service block family is 14 m wide.

| Id | Name | Tier | Footprint | Cost | Staff | Upkeep (per quarter) | Radius (floors) |
|---|---|---|---|---|---|---|---|
| `maintenance_room` | Maintenance Room | II (`unlock_tier`, confirmed 2026-12-18: lines start at tier I, faults at tier II, see below) | 14 x 1 | 25,000 | 4 trade seats, 1 each | 600 per active seat (max 2,400) | 20 |
| `maintenance_depot` | Maintenance Depot (optional, [D6]) | IV | 20 x 1 | 60,000 | 4 trades, 2 each (8 seats) | 600 per active seat (max 4,800) | 45 |
| `cleaning_crew` | Cleaning Crew (kept id, saves stay valid) | II | 14 x 1 | 20,000 | 4 Cleaners | 600 per Cleaner (2,400, unchanged) | 40 |
| `service_lift` | Service Lift (exists) | II | shaft | exists | staff only | exists | n/a |

**Unlock tier with lines at tier I (recommendation: keep tier II).** Line faults need `min_tier` 2 and a grace of 3 quarters counted from the tier II award (01 section 6.1), so the first fault is at least 6 game days after the room is buildable and the player has a feed hint to build one. Tier I has no faults, so a room there would cost 25,000 plus wages in the cash-bound window for no job. The first outages are therefore always covered if the player builds one within about 3 quarters; if not, the contractor fallback (240 minutes, fee) still ends the fault. Tier I is the other option and is not recommended.

Wages are the one pay number: `wage_per_seat_per_quarter` 600 (2,400 / 4 cleaners). Upkeep is booked under a new ledger class `staff` so the Finance report shows "Maintenance and cleaning". Data mismatch to fix: `facilities.json` says `occupants: 2` for the Crew but M4 3.4 and the 2,400 upkeep imply 4 cleaners; this doc assumes **4** [D7].

## 5. Staff, shifts, night cover

Role names (display and `role: staff`, tag `trade`): **Electrician**, **Plumber** (water), **Gas Fitter**, **Network Technician**, **Cleaner**, **Night Duty Technician**. Staff are homed in their room, `offsite` outside shift (M4), never counted in Size, Mix or census.

- **Day shift** `tech_shift_from` 360 (06:00) to `tech_shift_to` 1080 (18:00). Cleaning keeps M4's 480 to 1020 (08:00-17:00).
- **Night cover** is a per-room toggle in the info panel ("Night duty"): one extra **Night Duty Technician** seat, shift 1080 to 360, holds **all** active trades but works `night_duty_slow` 1.25x slower, wage 900 (`night_wage_mult` 1.5). Default off. Without it a night fault waits for 06:00 (see handled timer, 8). **[D2]**
- A staff member at shift end finishes the job in hand, then walks home. A job open at shift end stays in the queue for the next shift or for the night seat.
- A new line type later adds its seat automatically; the player is told once by the feed ("Gas Fitter seat now staffed in 2 rooms").

## 6. Dispatch (fully automatic)

Runs on the minute step; integer and uid ties only, no engine RNG (deterministic, 1x = 16x).

1. **Queue.** Every fault and cleaning need creates a **job** `{kind, trade, floor, x, class, created_min, state}` in a shared queue per trade. Jobs are unique per cause (a fault makes one job even if three floors are dark; the repair restores all of them).
2. **Eligible staff**: on shift, idle (or walking home), holds the trade, the job's floor is within `radius` floors of the room, a **staff route** exists (staff planner: stairs up to 4 floors plus service shafts only, public lifts closed, M4 3.5), and the floor is not in `closed_floors`.
3. **Priority** of the job taken, first difference wins: class (3 outage over several floors or gas leak, 2 single-floor or single-line outage, 1 minor), then oldest `created_min`, then nearest by `(|floor delta|, |x delta|, uid)`.
4. **Pick.** Staff in uid order each take the best eligible job. One staff per job. No preemption of a repair in progress; an urgent class 3 job may redirect a class 1 walker who has not started repairing (`allow_redirect` true).
5. **Cleaning priority** (same engine, `kind` order): exterminate infested room (M6, 60 min), Rush clean Penthouse order (M6), dirty hotel room needed tonight (booked, M4), other dirty hotel room, floor round (section 9).
6. **No room or none in range.** The job stays open; feed line (Warning) "No maintenance cover, floor N". After `external_repair_min` 1,440 (one game day, 5 real minutes) an outside contractor repairs it and charges `external_fee` 800 to `event_costs`; the outcome is *lost*. There is no manual call-out button by design **[D3]**.
7. **No free staff.** The job waits; the feed merges ("Electrical jobs waiting x3"). Waiting never expires a job except by rule 6. The feed line tells the cause in a sentence ("Both Electricians busy" / "No service lift to floor 31") so the player knows the fix is build more rooms, extend the service lift, or add night duty.
8. **Unservable.** No staff route to the floor: job marked `unservable`, rechecked on every planner `version` change, falls to rule 6 after the same timer.

## 7. Visible travel and the repair

Staff are people, using the two-clock pace (class M): walk 3.906 cells per game minute (18.75 cells/s on screen), stairs 4.8 game min per floor (max 4 floors), service lift 48 game s per floor, doors 76.8 s, boarding 19.2 s per person, waits in the staff queue like anyone. No teleporting, no off-screen travel; the walk is the visible response time. Giving up after `queue_giveup_minutes` (576, class T) sends the job back to the pool and the staff home.

At the fault the staff member plays a **repair** pose with a toolbox at the panel or line connection on the source floor (art decision; the fault visuals such as sparks or a leak are drawn by the lines doc). A progress ring shows over the worker while repairing. On completion lights return or water runs, the worker picks up the toolbox and goes home or takes the next job.

| Tunable (`assets/data/maintenance.json`) | Default | Range | Category |
|---|---|---|---|
| `repair_min` class 1 / 2 / 3 | 30 / 60 / 120 game min (6 / 12 / 25 real s) | 15-240 | Feel |
| `skill_levels` and speed mult | 0..3 = 1.00, 0.90, 0.80, 0.70 | | Curve |
| `jobs_per_skill_level` | 12 | 6-30 | Curve |
| `night_duty_slow` | 1.25 | 1.0-1.5 | Feel |
| `radius_floors` room / depot / cleaning | 20 / 45 / 40 | 10-60 | Gate |
| `external_repair_min`, `external_fee` | 1,440, 800 | 720-2,880 | Gate |

Worked example (tower at default pace): fault at floor 14, class 2, Electrician in a room on floor 6. Walk 20 cells to the service lift (5 game min), wait + doors 5, ride 8 floors 6.4 + doors 2.6, walk to the panel 3, repair 60 at skill 0. Total about 82 game min = 17 real seconds. Handled target 240, so handled with margin.

## 8. Outcomes, stress, skill

**Outcomes** go in the M6 Events log: *handled* (repair completed within `handled_by_min` of the report) or *lost* (later, or external repair). `handled_by_min` class 1 / 2 / 3 = 360 / 240 / 180 game min. The timer pauses between 00:00 and 06:00 unless the fault touches a floor with booked hotel guests (`quiet_hours_pause` true), so unstaffed nights do not auto-lose. Log fields add `responder` (staff uid), `response_min` (report to arrival), `repair_min`. A lost fault costs `lost_rebate_frac` 0.10 of one day of income of the affected facilities (ledger `event_losses`, text "Service rebates") plus the stress below; a handled fault costs nothing beyond the wage already paid.

**Tenant stress** while a fault is open: facilities on affected floors take `fault_stress_per_hour` 6 (class 3: 10) per game hour, tag `event`, excluded from evaluation peaks like power-cut stress (M6 D11). This is the "tenants unhappy" signal.

**Staff stress** uses the same model as everyone (F2, trip comfort, waits, crowding), tinted on the sprite. A staff member at stress >= `staff_slow_stress` 70 repairs `staff_slow_mult` 1.25x slower until they rest at home. Nobody quits and no one is fired; "not a simulation". The room's content grade counts staff stress and `S_svc` (M4 crew evaluation); red two quarters shows the tenant-style warning only (no mechanical loss).

**Skill**: each staff earns a level (0-3) per `jobs_per_skill_level` completed jobs; it shows as a pip on the sprite and info panel and speeds repairs, so a kept crew gets quietly better. Skill is stored per staff uid, saved, and does not transfer if a room is bulldozed.

## 9. The cleaning variant and what it covers

**Merge.** `cleaning_crew` stays (id, cost, upkeep, tier, M4 rules, M6 pests, `rush_clean`) and becomes the Maintenance family's cleaning variant: same dispatch engine, same shift model, same staff stress and skill (cleaning speed mult on `clean_minutes`), Cleaner role. UI: it sits next to the Maintenance Room in the Services tab with a shared "Staff rooms" info panel (job list, staff, coverage ring). Nothing existing changes in hotel behaviour.

**Widening, capped to one new job type.** Beyond hotel rooms the crew performs **floor rounds** and nothing else:
- A floor is **served** if it holds at least one occupied hotel room, apartment, condo or office, or is the lobby floor. Each served floor has `last_round_day`.
- The crew takes a round job on any served floor within radius when it has no higher cleaning job. A round is `round_min` 10 game min and visibly sweeps the corridor; it sets `last_round_day`. Target `round_interval_days` 1.
- A floor not rounded for `scruffy_after_days` 2 is **scruffy**: litter props (art), residents and hotel guests on it take `scruffy_stress_per_day` 2, lobby scruffiness adds `lobby_scruffy_stress` 2 to visitors that day. Rounds never touch rent, pests or room state.
- **`clean_corridor` wish** (GDD 8b) becomes: met when no dirty room, pest flag **or scruffy floor** lies within `clean_floors` 2. This unlocks the wish ("later, needs Tier II cleaning") without a new state beyond one int per served floor.
- **Out of scope** (explicitly): per-apartment cleaning, per-office cleaning, window washing, litter sprites that fill over time, any cleaning meter beyond `last_round_day`, cleaners on rented offices' schedules. Offices and apartments get upkeep only through the floor round. **[D4]**

Capacity check (30 floors, 4 Cleaners, 2,160 cleaner-min per shift): rounds on 25 served floors cost about 25 x 18 = 450; they fit when hotel work stays under about 1,200 cleaner-min, else floors turn scruffy (mild pressure to add a crew).

## 10. Edge cases

1. Room bulldozed mid-job: staff goes home (no teleport), job returns to the pool; the shaft or stop it needs is removed: M4 edge 8 (abort, goes home).
2. Service lift unpowered (an electrical fault or power cut freezes it): electrician can only reach floors within 4 by stairs; otherwise `unservable` and the external timer runs (a deliberate dependency: build the room low, near the shaft, or keep stair reach). Staff inside a frozen car are released at the next stop when power returns (M6 3.4).
3. Fault on a closed floor (fire or scare): job paused, resumes at reopen; the handled timer pauses too.
4. Line removed or bulldozed while a job is open: job cancelled, no outcome (log note `line_removed`).
5. Two rooms same trade: shared pool by the dispatch rule; ties by room uid.
6. No active seat (no lines yet): room shows "No lines to maintain", no wage; warned on placement.
7. Staff stuck past `queue_giveup_minutes`: job returns, stress spike as any trip.
8. Degenerate play: stacking rooms near every line is the only way to add same-trade capacity; each active seat costs wage, so coverage is spend vs insurance, not an exploit.
9. Pests, `rush_clean` and rounds share the crew: pests and rush outrank rounds; an overloaded crew lets floors go scruffy, never loses hotel income.
10. Save/load: queue, `last_round_day`, skill, stress, night flag saved; no RNG state.

## 11. Open choices

- **D1 Room structure**: A generalist, B per trade, **C trade seats in one room (recommended)**.
- **D2 Night cover**: (a) per-room toggle with a slower Night Duty Technician, **recommended**; (b) a second full night shift (doubles wages, too costly); (c) no night cover (night faults always wait to 06:00).
- **D3 No cover**: (a) outside contractor after one day for 800, outcome lost, **recommended**; (b) fault stays open until a room exists (harsh, can strand tenants); (c) an optional "Call contractor" button (breaks "no manual dispatch").
- **D4 Cleaning scope**: (a) hotel rooms + floor rounds only, **recommended**; (b) hotel rooms only (no corridor job, wish stays dormant); (c) also per-apartment and per-office jobs (large content and balance risk).
- **D5 Staff access**: keep M4 (service lift and stairs <= 4 only), **recommended**; or let staff use public lifts when the lift is empty at night (cheaper to play, weakens the Service Lift).
- **D6 Depot**: ship a tier IV Maintenance Depot (20 x 1), or **skip it for v1 and add a second room instead (recommended, less content)**; revisit if Landmark towers need long reach.
- **D7 Crew size**: set Cleaning Crew `occupants` to 4 in `facilities.json` (**recommended**, matches M4 and 2,400 upkeep) or lower the wage and keep 2.
- **D8 Water mop-up**: a burst pipe leaves a small cleaning job (20 min) after the plumber; thematic link between trades. **Recommend later (v2)**, not v1.
- **D9 Ageing lines** (floated, undecided by Tsuda): handled in the lines doc; this doc only needs one hook, a per-line `age` that the fault roll reads. Not designed here.

## 12. Economy and balance guardrails

Typical cost: Maintenance Room 25,000 plus 1,200-2,400 per quarter (two to four active seats); a 100-floor tower needs 3 rooms by radius (75,000; 3,600-7,200 per quarter). That is a few percent of mid-game quarterly income (one Office Suite pays 5,000 per quarter). These are estimates, not measured: balance-check is **NOT ASSESSED, no data** (`maintenance.json` and bot runs do not exist). Re-run run-011 after the pace repin with bots placing these rooms before trusting tier V and Landmark reach. New sinks: wages, external fees, small capped rebates.

## 13. Dependencies

Provides to others: fault outcomes and `response_min` to the Events log; `staff` ledger class; floor `scruffy` flag and `clean_corridor` meet-test to Wishes; Cleaner and Technician roles to the staff planner. Requires: fault records and line types from the lines doc; staff planner and Service Lift (M4); M6 `EventLog`, `ProblemFeed`, `closed_floors`; two-clock `pace` block; Cleaning Crew and pests (M4, M6). Hash slots: none needed (dispatch has no randomness); fault rolls use the lines doc's slot.

## 14. Acceptance criteria

Functional (unit tests in `tests/unit/sim/`, deterministic):
1. A class 2 fault with a staffed trade in radius and a service route is repaired; outcome *handled*, `response_min` equals the travel time derived from `pace`, never less (no teleport).
2. A fault in an uncovered floor stays open, the feed shows "No maintenance cover", the contractor fires at exactly 1,440 min with fee 800 and outcome *lost*.
3. Job pick is by class, then oldest, then `(|floor|, |x|, uid)`; two electricians never take the same job; one fault on 3 floors makes one job.
4. Only active trade seats are paid: a power-and-water tower pays 2 seats (1,200 per quarter), adding gas pays 3.
5. Night: a 02:00 fault with night duty is taken by the Night Duty Technician (1.25x repair); without it the fault waits to 06:00 and is not auto-lost unless hotel guests are booked.
6. Cleaning: M4 tests unchanged (order, 20/30/45, shift, unservable); rounds only run with no higher cleaning job; `last_round_day` and `scruffy` thresholds; `clean_corridor` met only when no dirty room, pest or scruffy floor within 2 floors.
7. Skill level steps at 12 jobs; staff over stress 70 repair 1.25x slower; both saved and reloaded identically.
8. Bulldozing a room, a service-lift stop or a line mid-job aborts without teleport and without a double charge.
9. Same `state_hash` at speed 1 and 16 and across save/load mid-repair.
10. No tunable number lives outside `facilities.json` and `maintenance.json`.

Experiential (playtest): a new player who has never read a tooltip understands why a floor stayed dark within 20 seconds of looking at the feed line; a fault never needs more than one build decision to fix; no playtester reports staff "appearing" at a fault; cleaning rounds make corridors look tended without adding a task to the player's list; at tier III a player reports the maintenance upkeep as "worth it", not as a tax.
