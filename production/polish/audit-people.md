# People Audit (static review)

Date: 2026-12-18. Scope: how people look and behave in the tower, against Tsuda's rules: it feels real, natural
walking pace from street to lobby to lift or stairs to destination, nobody floats or sits in mid-air, tenants at
home are never idle statues, and crowds have visual variety.

Method: read `src/tower/people_view.gd`, `src/tower/room_variants.gd`, `src/sim/person.gd`, `src/sim/simulation.gd`
(view rows, staff, visitor and guest paths), `assets/data/simulation.json`, `assets/data/room_variants.json`,
`design/quick-specs/m2-people-and-time.md` and `two-clock-pace.md`, the people sprite folder, and about a dozen
stills in `production/qa/evidence/`.

Not done: the game was not run, no frame sequences were captured, and no tests were run. Findings marked
**(verify)** come from code or config reasoning, or from one still, and need a capture to confirm. Confidence is
stated per finding.

## 1. Inventory: what exists

Character pool: 40 sheets.

| Group | Sheets | Poses available |
|---|---|---|
| Pool (workers, residents, diners, critic, anyone without a role sheet) | 24: 12 base (4 bodies x 3 colourways) and 12 "var" | All 24 have stand/sit/walk/slump, anim (walk8, idle, wait, work, eat), deskback (typing, thinking), home (tea, read, sweep, water, stretch) and home2 (cook, dishes, phone, TV, yoga, laundry, dusting, window gaze, guitar, laptop) |
| Cleaners (`staff`) | 2 | Base, anim, deskback. No home or home2 |
| Guards | 2 | Base sheet only. No anim, no deskback |
| Hotel guests (luggage) | 2 | Base, anim, deskback, home, home2 |
| Visitors | 10 | Base and anim. No deskback or home |
| Critic | none; draws a pool sheet | Indistinguishable from any worker |
| Stress overlays | 2 (uneasy, angry) | Calm has no cue |

Sheet choice is `(uid * 13) % 24`. Adjacent uids never match, but a sheet is a fixed identity: there is no per-person
tint, scale or accessory.

Seat anchors exist for office, snack_bar, bistro, apartment, condo, hotel_single/double/penthouse and
penthouse_critic. They do not exist for clinic, cinema, event_hall, boutique, car_park, security_post, plant_room,
recycling_plant, cleaning_crew, sky_garden or transit_hub.

Activity map (`simulation.json` `activity`): work = office, clinic, cleaning_crew, security_post, plant_room,
recycling_plant. Eat = snack_bar, bistro, event_hall. Rest = all residential rooms and cinema. Not listed (activity 0):
boutique, car_park, sky_garden, transit_hub, lobby, stairs, escalator.

## 2. Findings, ranked

Severity: **H** breaks Tsuda's rules visibly, **M** noticeable, **L** polish.

### H1. Position pops at the start and end of every stay (teleport) (verify)
- Trips end at the use slot (`trip.add(USING, ... slot_x ...)`, `simulation.gd:1364`). While USING, the view
  replaces x with the seat anchor (`_assign_seats`) or the home-life spot (`home_life`).
- Office anchors are 90 px apart and the rooms are several cells wide, so a worker arrives at slot_x and instantly
  appears on a chair up to hundreds of px away. At departure the reverse happens.
- Residents arrive at `home_x`, but `home_life` places them at whichever spot the uid-hash schedule says. That is a
  second snap, in both directions.
- Cleaners have `_staff_teleport_home` on failure or abort. The name admits it.
- Violates "nothing may teleport" (two-clock-pace, Tsuda). Queues already have the right pattern (`_q_off` eases at walk
  speed); seats and homes do not.
- Confidence: high from code; the exact pixel distance needs one frame-pair capture.

### H2. Animation cadence at the default pace is probably far too fast (verify)
- The `pace` block is active: `walk_cells_per_s` 18.75 (about 1200 px/s) and about 4.8 game min per real second at
  the default speed. The 2026 director decision was "on-screen pace of today's 15x".
- Walk frames are driven by distance (`ANIM_WALK_CYCLE_PX` 80), so legs run about 15 cycles per second. Redraw is
  capped at about 30 Hz (`MIN_REDRAW_MSEC` 33), so the 8-frame walk will alias or strobe.
- Idle, work, eat and home flips use `ANIM_FLIP_MINUTES` 0.4 game min, about 12 flips per second at default pace. Seated
  and working figures would shimmer instead of breathing.
- Home-life segments last 2-5 game min, about 0.4-1 real second. A resident would change activity every second.
- The constants were tuned for the old 1x (about 80 px/s) and not re-derived after the pace change.
- Tension to escalate: Tsuda's brief rule ("natural pace") against the 15x on-screen pace decision. A street-to-lobby
  walk of 8 cells takes about 0.4 s on screen. This is a director call.
- Confidence: medium. The pace trace in evidence shows an older ladder (1/5/20/60/240) and `walk 75.0`, so measure
  the live build.

### H3. Cleaners and exterminators never clean; they are drawn as relaxing residents
- Cleaning is a USING trip in a hotel room (`simulation.gd:2466`). Hotel rooms map to activity 3 (rest), and
  `_home_placement` does not check role. So a cleaner gets the home-life schedule: wanders, sits on the guest's
  chair, or does tea/stretch/read.
- The cleaner sheets have no home sheet, so those poses fall back to a generic idle. No mop, wipe or spray pose exists
  anywhere.
- This is the one role that exists to be watched working.
- Confidence: high from code.

### H4. Hotel guests do chores
- Wave-1 home activities SWEEP and WATER_PLANTS are not gated by `is_household_room`; only wave-2 chores are. Hotel
  guests (and critic suites) can sweep the floor.
- Guests also keep their luggage sprite while doing yoga or TV.
- Confidence: high from code (`home_effective_act`).

### H5. "Statue" rooms: occupants stand frozen for hours
- Clinic, security_post, plant_room, recycling_plant and cleaning_crew are activity "work" but have no seat anchors.
  The work cell is a seated pose, so these people get the 2-frame standing idle.
- Guards have no anim sheet at all. They draw as the static base stand frame and never move, the purest statues in the
  tower.
- Cinema is "rest" with no anchors and not residential, so the audience stands in the aisle. Event_hall, boutique,
  car_park, sky_garden and transit_hub visitors (activity 0 or no anchors) also stand at idle.
- Confidence: high from code and activity map.

### H6. Office overflow: 6 workers, 1 to 6 chairs
- `workers_per_office` is 6. Anchors per variant: 5, 5, 4, 5, **1**, **1**, 3, 6. Variants 5 and 6 (of 8) leave about
  5 workers standing in a fan around the room centre at idle for the whole workday. Variants with 3-4 chairs leave 2-3.
- It is correct by the no-mid-air rule, but it reads as a standing meeting that never ends.
- Confidence: high from code and data.

### M1. Possible seated-in-mid-air in the home-life evidence (verify)
- `people-home-life.png` (20:40 panel) shows a seated resident in the top-right room and a seated elder in the
  bottom-right room, each with no visible chair or bed under them.
- This may predate the `people-home-seats` fix. Re-capture before acting. If it reproduces, the anchors in
  `room_variants.json` for those apartment variants do not match the art.
- Also check `DESKBACK_LIFT_PX` 38: one constant for all 8 office variants with different chair heights can float or
  sink a worker.

### M2. Walkers are in lockstep
- The walk frame is a pure function of x (`travel_px`), so two people at the same x show the same frame, and
  groups moving together march in sync. There is no per-uid phase offset (idle flips have one; walking does not).
- Stairs show 5-8 figures stacked in a clump (`glossy-people-variety.png`). `band_height_frac` is 0.08, not the
  spec's 0.30, so the three lanes are about 7 px apart and give almost no depth separation in crowds.

### M3. Crowds repeat once a tower grows
- With 24 pool sheets, a 450-person tower has about 19 clones of each look, plus no height, tint or prop variation.
- Roles are thin: 2 look-alike cleaners, 2 guards, 2 guest sheets, 1 critic that looks like a worker.
- Diners, residents and workers share one pool, so a snack bar looks like an office.
- Crowd dots (perf fallback) are stress-coloured bars with no role or variety. They only appear with more than 300
  visible people at under 0.29 zoom, so this is low risk.

### M4. Missing activities per room type

| Room | Has | Missing |
|---|---|---|
| Office | typing, thinking, queue wait | stand-up meeting, phone, printer, coffee, standing-desk; arrival at the desk (see H1) |
| Snack bar / bistro | seated eat (2 frames) | ordering at the counter, serving staff, drinking, chat. No staff role in food rooms |
| Apartment / condo | 18 home activities | fine; the best-covered room |
| Hotel | home-life, luggage guest | check-in at a desk (the guest walks straight to the room), bed/sleep, bag handling, bellhop |
| Lobby / street | walk, queue | greeting, waiting on a bench, checking a phone, doorman/reception |
| Cleaning / security / plant / recycling | none (H3, H5) | the work itself |
| Cinema / event hall / boutique | stand | seated audience, browsing |
| Lift | riders hidden (count and silhouettes) | visible riders (see M5) |

### M5. Lift riders vanish
- Riders are not part of the people rows. They are a count in the car art. People walk to the door and disappear, then
  reappear on exit.
- The grey silhouettes in the car art help, but at a crowded lobby it still reads as a fade-out.

### M6. Tablet visibility
- There is no people evidence on tablets. All 20 `touch-web/*` and `touch/*` shots are day-1 empty towers (the iPad
  portrait idle shot shows a lobby with nobody in it). People are only evidenced at 1280x720.
- The build tray (about 35% of a 720 px screen when open), the floor ruler on the right edge, and the minimap and
  attention panels cover lobby and ground-floor people. The camera does not pad for them. Walkers vanish under the tray
  at the exact place the street-to-lobby arrival happens.
- Stress overlays are 64x48 world px. At the 0.5 zoom a tablet uses to fit a tower, that is 32x24 screen px, small as
  the only stress cue. Calm has no cue.
- There is no tap-a-person inspection in the code reviewed. Not assessed.

### L1. Other
- The lobby bench figure in `rt-lobby-people-1x-a.png` (right side) stands above the bench seat. Check lane offset and
  the walking path against the bench.
- Staff walking home use the same walk cycle with no carry prop (no mop bucket, no cart).
- The critic has no distinguishing sprite, though the event is meant to be a moment.

## 3. What is already good (keep)
- No-mid-air rule is enforced for sitting: seated poses draw only on an anchor, otherwise standing idle.
- No-statue rule at home is well done for apartments: 18 activities with deterministic schedules and walking between spots.
- Queues at lifts ease into slots at walk speed and face the door once settled.
- 40 sheets are a real pool; stride 13 prevents neighbours matching.

## 4. Prioritized fixes (max 8)

| # | Fix | Size | Type | Addresses |
|---|---|---|---|---|
| 1 | Ease the drawn x between the arrival or departure x and the seat or home-life spot, at walk speed, like `_q_off`; make cleaner abort walk instead of teleporting | Medium | Code only | H1 |
| 2 | Re-derive animation cadence at the default pace: flips and home segments in real time or capped at about 2 Hz, and a walk-cycle cadence cap. Get Tsuda's call on natural pace against the 15x decision first | Small-Medium | Code and data (needs director decision) | H2 |
| 3 | Gate home-life by role and room: no staff, guard or critic in `_home_placement`; cleaners get a "working" cell; hotel rooms exclude SWEEP and WATER_PLANTS | Small | Code only | H3, H4 |
| 4 | Fill the statue rooms: add `activity` entries for boutique, car_park and the like; browse/loiter wander for visitors; cinema and event_hall anchors from the existing art; standing-work (idle-with-flip plus wander) for clinic, plant and recycling | Medium | Data and code, no new art | H5 |
| 5 | Office seating: add anchors to variants 5 and 6 where the art has a spare desk, or cap visible workers to chairs and send the rest on a "meeting/break" wander | Small-Medium | Data only (code if wander) | H6 |
| 6 | Crowd variety quick wins: per-uid walk-phase offset, +-4% height jitter, a faint per-uid tint, wider lane spacing (raise `band_height_frac` toward 0.15) | Small | Code and data | M2, M3 |
| 7 | Tablet pass: pad the camera for tray, ruler and minimap; capture people on 1024x600 and 800x1280 with a populated tower; enlarge the stress overlay on small screens | Small-Medium | Code, plus capture evidence | M6 |
| 8 | New art pack: cleaner mop/wipe/spray and cart carry, guard anim sheet (patrol/stand), critic sheet, 6-8 more pool bodies, props (coffee, phone, bag), waiter, bellhop, seated-audience cells | Large | **Needs new art** | H3, H5, M3, M4 |

Suggested order: 3, 1, 2 (with director call), 6, 5, 4, 7, then 8 once the code-only passes show what is left.

## 5. Open questions for the director
1. Natural pace versus 15x on-screen pace (H2). The people art was timed for natural pace; the pace decision moved the
   motion to 15x. Which wins at the default speed, and is a slower "watch" speed wanted?
2. Should hotel guests keep the luggage sprite inside their room?
3. Does the critic get a unique sprite as a recognisable event moment?
