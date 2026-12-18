# OpenTower — Game Design Document (draft v0.2)

> **Source of truth.** Edit this file first whenever a decision changes, then the code.
> Section status: `approved` (director signed off) or `draft` (Claude proposal).
> Genre reference: [reference/genre-research-simtower.md](reference/genre-research-simtower.md).
> OpenTower plays like the classic tower sims the director grew up with, with its own name,
> facilities, art, UI layout and numbers.

## 1. Overview — approved direction, details draft

Tower-building management sim in a 2D side view. Start with an empty lot and a ground-floor lobby;
build up (and later down), fill floors with offices, homes, hotels, shops and services, connect
them with stairs and lifts, and keep thousands of simulated people moving. Population, service quality and a balanced mix of tenants
raise the tower's **Prestige** tier, which unlocks new facilities, up to the crowning **Landmark**.

## 2. Perspective and camera — approved (2D, 2026-12-17)

2D side-view cross-section. Camera pans (drag, WASD, edge scroll) and zooms (4 pixel-snapped
steps). Grid: 1 cell = 1 m wide, 1 floor = 4 m tall. Lot: 120 cells wide; up to 100 floors above
ground and 10 below. Godot 2D nodes, Compatibility renderer.

## 3. Core loop and time — draft

- **Minute to minute:** place facilities, tune lifts, read problems, fix them.
- **Day:** people follow schedules (morning rush, lunch, evening rush, night). Weekdays and weekends differ.
- **Quarter (4 days: 3 weekdays + 1 weekend day):** rent, sales and upkeep are settled; each
  facility gets an **evaluation** (green good, amber warning, red failing).
- **Long term:** climb Prestige tiers I to V, then build the Landmark.
- Speed: pause, 1×, 3×, 10×. One in-game day at 1× ≈ 2 real minutes (tunable).

**Detailed loop design (draft, proposals awaiting director decisions):**
- Mechanics, numbers, failure states, how the loops feed each other and Milestone 2 impact:
  [loops/core-loops.md](loops/core-loops.md).
- Feel, feedback, pacing, rituals and failure tone: [loops/loop-feel-and-feedback.md](loops/loop-feel-and-feedback.md).
- Candidate extra loops, not adopted until chosen: [loops/candidate-loops.md](loops/candidate-loops.md).
- **Adopted extra loop:** Tenant Wishes (section 8b, adopted 2026-12-17, draft); built after M2's stress model.
- Proposed GDD changes C-1 to C-8 in core-loops.md section 0 are NOT applied here until approved.

## 4. Facilities — draft (names and numbers are ours, tunable)

**Set sizes (Tsuda's rule, 2026-12-17).** Every room type has exactly ONE fixed footprint: a width in
metres and a height in floors. It is placed with a single click, snaps to the grid, and can never be
stretched, shrunk or resized. Only the **Lobby, Sky Lobby and floor slabs** are drag-sized runs.
A room that needs more capacity is a **bigger or different room type** (Hotel Single / Double /
Penthouse, or a Large variant of a shop), never a stretched one. Visual variants (skins) of a room
share that room's footprint. Widths and heights below come from `assets/data/facilities.json`
(`width`, `floors_tall`); rows for tiers not yet in the file use the heights already stated here
(Cinema 2, Transit Hub 3, Sky Garden 4, otherwise 1).

| Tier | Facility | Width (m) | Height (floors) | Notes |
|---|---|---|---|---|
| I | Lobby | any (drag-sized run) | 1 | Ground floor; entry point. Free upkeep at low tiers |
| I | Stairs / Escalator | 6 | 2 | People climb at most 4 floors by stairs, 6 by escalator |
| I | Lift (standard) | 4 | 1 per floor served (shaft) | Shaft up to 30 floors, 1–8 cars |
| I | Office Suite | 9 | 1 | Daily workers, rent per quarter; biggest early income |
| I | Apartment | 14 | 1 | Sold once on move-in; residents live there |
| I | Snack Bar | 12 | 1 | Lunch traffic from offices; small income |
| II | Hotel Room: Single, Double, Penthouse | 4 / 6 / 10 | 1 | Guests check in and out; need cleaning |
| II | Cleaning Crew | 14 | 1 | Cleans hotel rooms; needs a service lift for other floors |
| II | Service Lift | 4 | 1 per floor served (shaft) | Staff only |
| II | Security Post | 14 | 1 | Required for tier III; handles fires and security scares |
| III | Bistro, Boutique | 20 / 12 | 1 | Visitors and residents; income per visit |
| III | Condo (living tab) | 8 | 1 | Dense residence, role resident, 8 occupants (1.0 per cell vs the Apartment's 0.14). Build $32,000, sold once on move-in for $45,000, upkeep $450 per quarter. Added 2026-12-17 (Tsuda, option C of [population-capacity-options](quick-specs/population-capacity-options.md)) so tiers IV, V and the Landmark are reachable under the Mix gate |
| III | Critic Suite (`penthouse_critic`, hotel tab) | 12 | 1 | Distinct room, plays like the Hotel Penthouse (guest, 2 occupants) at $60,000, $4,500 per night, upkeep $900. Tier III so it can be built before tier IV is awarded; this is the "Penthouse" of the tier IV gate ([tier-iv-v-rooms](quick-specs/tier-iv-v-rooms.md)) |
| III | Event Hall, Cinema | 24 / 30 | 1 / 2 | Evening and weekend crowds |
| III | Sky Lobby | any (drag-sized run) | 1 | Lobby on floors 15, 30, 45 … for lift transfers |
| III | Express Lift | 6 | full height (shaft) | Full height; stops only at lobbies and sky lobbies |
| III | Clinic, Recycling Plant, Car Park | 24 / 24 / 14 | 1 | Required services for tier IV |
| IV | Transit Hub (underground) | 30 | 3 | Required for tier V; brings commuters | Data: id `transit_hub`, visitors tab, $250,000, 120 spaces, fee 8, upkeep $6,000; floors `any` until an underground rule exists
| V | **Landmark: Sky Garden** (floor 50 or higher) | 28 | 4 | Completing it with an Express Lift stop, under the §5 conditions, earns **Landmark** status |

Lift and service-lift shafts are built per floor served (a run of 4 m cells), not resized rooms.
Current code already follows this: the build controller places facilities with one click at the
data width, and only structures (Lobby, floor slab) drag.

## 5. Prestige tiers — draft

A tier is earned by meeting **Size** (population), **Standing** (quality) and **Build** (required
facilities) together, and the Size and Standing numbers must hold for **2 consecutive quarters**
(no one-quarter spikes). Terms: **Content** = share of facilities with a green evaluation (§3);
**Wait** = average lift wait in seconds over the peak hours; **Mix** = no single role (worker,
resident, guest, visitor) exceeds the stated share of population.

| Tier | Size (population) | Standing | Build |
|---|---|---|---|
| II | 60 | Content >= 50 % | — |
| III | 250 | Content >= 60 %, Wait <= 60 s | Security Post |
| IV | 800 | Content >= 70 %, Wait <= 100 s, Mix: no role above 60 % | Penthouse with a good Critic visit, Clinic, Recycling Plant |
| V | 1,700 | Content >= 75 %, Wait <= 90 s, Mix: no role above 50 % | Transit Hub, at least 1 Sky Lobby |

*Decided 2026-12-18 (Tsuda, real-time pace; p-003): Wait gates IV 50 s to 100 s and V 45 s to 90 s (the gate measures whole-trip time on a tall tower); Landmark 1,900 to 1,800. Sizes are the real-time density set (earlier 250 / 1,200 / 4,000 / 8,500 / 9,500, which had been lowered from 11,000 on 2026-12-17 with the Condo). Pacing bands in quarters (a quarter is 2 sim days): II Q2-4, III Q6-10, IV Q13-20, V Q18-28, Landmark Q23-34; see core-loops 4.4.*

**Landmark (Sky Garden).** Requires tier V held, plus: population >= 1,800 and Content >= 80 %
for 4 consecutive quarters; at least 3 Sky Lobbies; and a Sky Garden built on **floor 50 or
higher** with an Express Lift stop on its floor. It need not be the top floor and the tower
need not be 100 floors tall (the lot still allows 100). All numbers are tunable in data, not code.

**Lifts at Landmark size.** *History (pre-real-time density):* with Condos a residential floor held about 80 people, so a 9,500-person tower needed about 12 standard shafts and more Sky Lobbies than the minimum of 3 to hold Wait <= 45 s. At the real-time density (Landmark 1,800, Wait <= 90 s) the shaft count is to be re-derived; lift capacity still has to keep up with density (core-loops 4.4).

## 6. People, schedules and stress — draft

- Each person has a role (office worker, resident, hotel guest, visitor, staff), a home or
  destination, and a daily schedule with some randomness.
- A trip is a path over floors: walk, stairs or escalator, wait for a lift, ride, transfer at a sky lobby.
- **Stress** rises with waiting, long trips, crowding and bad neighbours; it falls at home and with
  good service. Shown as a colour on each person and in the stress overlay.
- Facility evaluation each quarter averages its people's stress and service. Red for two
  quarters in a row: tenants leave (offices and apartments empty, hotel bookings drop).

## 7. Lifts — draft

- Shaft ranges: standard up to 30 floors, express full height (lobbies only), service (staff only).
- **Lift editor:** number of cars, which floors each shaft stops at, departure wait time, and a
  mode per time block (weekday morning, midday, evening, night, weekend): normal, up-peak, down-peak.
- Dispatch is simple and visible: nearest car already moving the right way, else the nearest idle car.
- Queues show as people waiting at the shaft; the lift overlay colours floors by wait time.

## 8. Neighbours and services — draft

- Offices dislike food and retail on the same floor nearby; homes and hotel rooms dislike
  commerce and offices nearby. Each facility shows what it likes and dislikes in its info panel.
- Hotel rooms get dirty after each stay; uncleaned rooms attract pests.
- Car Park and Transit Hub raise visitor numbers; Recycling Plant lowers upkeep growth above tier III.

## 8b. Tenant Wishes — adopted 2026-12-17, draft

Unnumbered so sections 9 to 15 keep their numbers. Adopted from candidate loop 1
([loops/candidate-loops.md](loops/candidate-loops.md)). Every number is a tunable placeholder in
`assets/data/tenant_wishes.json` (snake_case keys), not a tuned value. Built after M2's stress model; see
[loops/core-loops.md](loops/core-loops.md) section 6.

**Purpose.** Gives the problem feed a human voice: the unhappiest tenant of a facility says what would help, in
a small concrete ask the player can grant, ignore or dismiss. Wishes are an early warning for amber and red
facilities and a reason to look at one floor between settlements. They are optional (sandbox rule, P3): no
wish ever blocks progress.

**Detailed rules**
- **Unlock.** Wishes start when Prestige tier II is awarded (`unlock_tier` = 2), so the first 250 people are not
  buried in asks.
- **Spawn roll.** At the 06:00 `day_started` tick, each occupied, rated facility (Office Suite, Apartment, Hotel
  Room; shops and food later) with at least one person homed there rolls once: `wish_spawn_chance` = 10 %.
  A facility with no people, a vacant unit, or one that already has an open wish does not roll. No rolls while a
  pinned event (fire, security, power cut) is active.
- **Daily cap.** Of the successful rolls, keep at most `wish_new_per_day_max` = 2, chosen by highest current
  facility stress first, ties by the wish RNG. Never more than `wish_open_cap` = 5 open wishes in the whole
  tower; at the cap, new rolls are dropped, not queued. This keeps the bubbles readable.
- **Who asks.** The occupant with the highest current stress in that facility (ties: wish RNG). The wish is
  attached to that person; the stress effects below apply to that person only.
- **What is asked.** A type is drawn only from the table below and only if it is currently unmet (a "Snack Bar
  within 5 floors" wish never spawns next to a Snack Bar). So every wish points at a real, fixable problem.

| Wish id | Text | Met when | Eligible facilities | Wave |
|---|---|---|---|---|
| `food_nearby` | "A Snack Bar within 5 floors" | A Snack Bar (or better food facility) stands within `food_nearby_floors` = 5 | Office, Apartment | v1 |
| `short_wait` | "Lift wait under 30 s on my floor" | Rolling average wait on my floor's route stays under `short_wait_s` = 30 for `wish_check_hours` = 3 game hours | Office, Apartment, Hotel | v1 |
| `quiet_neighbour` | "A quieter neighbour" | The person's disliked-neighbour count (section 8, nuisance cap 3) falls to 0 | Apartment, Hotel, Office | v1 |
| `clean_corridor` | "A cleaner corridor" | No dirty room or pest flag within `clean_floors` = 2 floors | Apartment, Hotel | later (needs Tier II cleaning) |
| `lower_rent` | "Lower my rent" | Facility rent level set to low | Office, Apartment | later (needs rent UI) |

Moving a tenant to a higher floor was in the candidate list and is deferred: it needs a re-homing rule that
touches the lease system.

- **Granting.** The player never presses "grant". The game checks each open wish's condition at every
  `hour_changed` tick and when a facility is built, bulldozed or a lift is edited. When the condition holds,
  the wish is **granted** automatically. The player's decision is how to meet the condition (build, move, retune
  a lift, change rent), or whether to.
- **Ignoring.** A wish lives `wish_lifetime_days` = 2 days (expires at the second 06:00 tick after it spawned).
  The lifetime clock pauses during a pinned event. On expiry the wish is **expired**.
- **Dismissing.** The player may dismiss a wish from its bubble or feed line. It is removed at once (freeing a
  cap slot), the facility cannot roll again for `wish_dismiss_cooldown_days` = 1 day, and the person takes
  `wish_dismiss_stress` = +2.5 (half of expiry; the tenant is told no). Note: this refines the candidate text,
  which said dismissing costs nothing; a free dismiss would make the +5 expiry penalty toothless.

**Numbers (placeholders, all `tunable`)**

| Key | Value | Range | Category |
|---|---|---|---|
| `wish_spawn_chance` | 0.10 per facility per day | 0.02-0.25 | curve |
| `wish_lifetime_days` | 2 | 1-4 | gate |
| `wish_open_cap` | 5 | 3-8 | feel |
| `wish_new_per_day_max` | 2 | 1-4 | feel |
| `wish_grant_relief` | -15 stress (that person) | -5 to -25 | curve |
| `wish_expire_stress` | +5 | 0-10 | curve |
| `wish_dismiss_stress` | +2.5 | 0-5 | curve |
| `wish_tip_pct_quarterly_rent` | 1 % (about $48 on an office, base rent $4,800) | 0-5 % | curve |
| `wish_dismiss_cooldown_days` | 1 | 0-3 | gate |
| `unlock_tier` | 2 | 2-3 | gate |

Relief sits at the top of the existing relief table in core-loops 2.3 (Snack Bar -6 up to Cinema -15), so a
granted wish is worth about a Cinema visit, never more. Stress is clamped to 0-100. The tip is cash flavour:
the real reward is the permanent fix behind the wish.

**Feedback**
- A **speech-bubble icon** on the facility, with a shape per wish type (never colour alone, section 12), and a
  line in the left-dock problem feed with jump-to: "Office 12F: wants a Snack Bar within 5 floors (1 d 18 h
  left)". Feed dedupe and 50-entry cap follow section 11. Oldest wish is first in the jump-to order.
- The right-dock info panel for the facility lists its open wish and which tenant asked.
- **Granted:** bubble turns to a tick, the person's stress number drops, "+$48" floats up, and a feed line
  "Wish granted". **Expired:** bubble greys, +5 shows on the person, feed line "Wish expired". **Dismissed:**
  bubble pops, no tip.
- No toast pauses the game and no wish ever changes the game speed.

**Failure state.** Soft only. An expired or dismissed wish adds a few stress points to one person. No game over,
no tenant leaves because of a wish, no tier effect. The only cost of ignoring is that the underlying problem
(a missing Snack Bar, a long wait, a bad neighbour) stays, and that problem is what the evaluation measures.

**Links to stress and evaluation (sections 3 and 6; core-loops 2.3 and 3.3)**
- Wish stress changes use the same per-person stress as everything else, so they enter the facility's daily
  `peaks` and therefore `D_f = 0.7 x mean(peaks) + 0.3 x p90(peaks)`, `S_f`, and
  `E_f = clamp(100 - S_f - 30 x Q_f, 0, 100)`. No new evaluation term, no new band, thresholds unchanged
  (green >= 60, amber 35-59, red < 35; stress bands Calm 0-29, Uneasy 30-59, Stressed 60-79, Furious 80+).
- Sizing, so no one worries about whack-a-mole: one +5 on one of 8 office workers moves `mean(peaks)` by about
  0.6, so E changes by about 0.5. Wishes alone cannot turn a facility red. A -15 grant mostly helps the rest of
  that day (peaks already recorded stay), so its direct evaluation effect is small too. The lasting benefit
  is the fix behind the wish, which lowers the stress source for every tenant.
- Wishes read from the stress model (highest stressed occupant, wait average, neighbour count) and from facility
  state. They write only person stress deltas, tagged by source. A wish stress delta is not "event" flagged, so
  it counts in `peaks`, except that nothing spawns or expires during a pinned event.
- Prestige Standing (Content) is untouched except through those small evaluation moves.

**Edge cases**
- Condition already met at spawn: reroll another type; if none is unmet, no wish spawns.
- Facility bulldozed, vacated or its asking person leaves: the wish is cancelled with no stress and no tip.
- The asking person gives up (stress 100) or goes home: the wish stays; the relief still applies on grant.
- Two wishes on one facility: not allowed (one open at a time).
- Granting by accident (a build for another reason satisfies it): still a full grant. That is a pleasant surprise.
- Paused game: UI edits can satisfy a wish; the check runs at the next `hour_changed` after unpausing.
- Degenerate: building a Snack Bar next to every office to farm tips. Costs far more than the tip; harmless.
- Degenerate: dismiss everything. Costs +2.5 per dismissal and a lost chance; nothing breaks.
- Save: open wishes (id, facility, person, days left) and the wish RNG state are saved and versioned.

**Precedent.** Tiny Tower (NimbleBit, 2011): residents have a dream job that pays when met, and VIP visitors
arrive with special requests. Confirmed in the 2026-12-17 verification pass in
[loops/candidate-loops.md](loops/candidate-loops.md).

**Open for the director.** Is the tip worth keeping at about $48, or should wishes be goodwill only? Should the
asking person ever be the calmest rather than the unhappiest tenant, for variety?

## 9. Economy — draft

- Funds start at a fixed amount (sandbox option: unlimited). M1 placeholder numbers (tunable, in `assets/data/facilities.json`): start $2,000,000; lobby $300 and floor $150 per cell; Office Suite $18,000; Apartment $30,000; Snack Bar $12,000; Stairs $5,000; bulldoze refunds 50 %, undo refunds 100 %.
- Income: office rent and hotel bills per quarter, apartment sales once, shop and food sales per visit.
- Costs: construction, upkeep per quarter, lift cars.
- Players can set rent level (low, normal, high) per facility: higher rent, more stress.
- Finance report per quarter: income and costs by category, trend graph.

## 10. Events — draft

- **Fire:** Security Posts put it out (chance by distance), or pay for the city fire brigade.
- **Pests:** spread from uncleaned hotel rooms; fixed by Cleaning Crew.
- **Security scare:** a suspicious package is reported; search with Security in time, or evacuate
  floors and lose a day of income. (No ransom mechanic.)
- **Critic visit:** a critic stays in a Penthouse; a short, calm trip and a clean room give a good review (needed for tier IV).
- **Power cut:** lifts stop for an hour unless a Plant Room is built (tier III).
- Seasonal cosmetic: city lights and fireworks over the skyline at year end.
- Underground digging can uncover a buried time capsule (one-off cash bonus).

## 11. Interface — draft (our own layout)

- **Top bar:** date and time, speed buttons, funds, population, Prestige tier with progress to the next.
- **Bottom build bar:** tabs (Structure, Transport, Work, Living, Hotel, Food and Shops, Services,
  Landmark), each a row of icon buttons with cost and size tooltips; locked items show the tier needed.
  Rooms place with one click at their fixed footprint (§4: width and height are never player-adjustable);
  only Structure items (Lobby, Sky Lobby, floor slabs) are drag-placed. The ghost preview shows the
  full footprint and turns red if it does not fit.
- **Tools:** inspect, bulldoze, move-camera, overlays toggle, undo last placement.
- **Right dock:** info panel for the selected facility, person or lift (evaluation, rent, likes and dislikes, people inside).
- **Left dock:** problem feed (tenants leaving, long queues, fires, dirty rooms) with jump-to buttons.
- **Overview map:** collapsible mini-map of the whole tower in the bottom-right.
- **Windows:** Lift editor, Finance report, Tower report (population and tier requirements), Events log.
- **Options:** sound and music volume, speed per step, autosave interval, edge scroll, UI scale, colour-blind palette for overlays.
- **Main menu:** New tower (normal or sandbox), Load, Options, Quit.
- HUD panels live in dock containers; layout tested at 1280x720 and 1024x600.

## 12. Art direction — Glossy 3D-Rendered Cutaway (chosen 2026-12-17)

> Full spec: [art-bible.md](art-bible.md). It wins over this summary.

- **Style:** glossy 3D-rendered look flattened to 2D sprites: soft bevels, one specular per glossy object, ambient occlusion, key light from the upper left, no outlines. Side view, straight on, interior only (we look into rooms, never at facades).
- **Scale:** 1 m = 64 px. A floor is 256 px tall including a 32 px slab; a person is about 112 px tall. Shown at 4 zoom steps.
- **Facilities:** layered sprites (back wall, back props, front props, floor, slab cut) at exact slot width, with variants per room type (M1: office 6, apartment 6, snack bar 4; one variant picked at placement and saved). Baked day lighting; night is an engine tint plus window glow layers.
- **Palette:** calm low-saturation wall ramps per room family (office cool grey-blue, apartment warm cream, snack bar soft terracotta, lobby stone and brass), rich accents on props, one shared wood floor tone; slab grey `#3B4250`, signal amber `#F2B33D` (selection, interactive only), alert red `#D9534F` (problems only).
- **Formats:** PNG, sRGB; icons 64 px glossy renders; no transparent margins on room sprites.
- Walking band stays clear (bottom 110 px). Problem states use icons and overlays, never colour alone. All art is original; nothing copied from other games.

## 13. Audio — later

City ambience by time of day, lift chimes, crowd murmur by density, calm music. Free or original sources only.

## 14. Save and settings — draft

Versioned JSON save of the tower, people, lifts, finances and time; autosave every in-game quarter.

## 15. Out of scope for now

Multiplayer, multiple towers per save, modding, scenario editor.
