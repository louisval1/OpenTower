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
- Proposed GDD changes C-1 to C-8 in core-loops.md section 0 are NOT applied here until approved.

## 4. Facilities — draft (names and numbers are ours, tunable)

| Tier | Facility | Width (m) | Notes |
|---|---|---|---|
| I | Lobby | any | Ground floor; entry point. Free upkeep at low tiers |
| I | Stairs / Escalator | 6 | People climb at most 4 floors by stairs, 6 by escalator |
| I | Lift (standard) | 4 | Shaft up to 30 floors, 1–8 cars |
| I | Office Suite | 9 | Daily workers, rent per quarter; biggest early income |
| I | Apartment | 14 | Sold once on move-in; residents live there |
| I | Snack Bar | 12 | Lunch traffic from offices; small income |
| II | Hotel Room: Single, Double, Penthouse | 4 / 6 / 10 | Guests check in and out; need cleaning |
| II | Cleaning Crew | 14 | Cleans hotel rooms; needs a service lift for other floors |
| II | Service Lift | 4 | Staff only |
| II | Security Post | 14 | Required for tier III; handles fires and security scares |
| III | Bistro, Boutique | 20 / 12 | Visitors and residents; income per visit |
| III | Event Hall, Cinema (2 floors tall) | 24 / 30 | Evening and weekend crowds |
| III | Sky Lobby | any | Lobby on floors 15, 30, 45 … for lift transfers |
| III | Express Lift | 6 | Full height; stops only at lobbies and sky lobbies |
| III | Clinic, Recycling Plant, Car Park | 24 / 24 / 14 | Required services for tier IV |
| IV | Transit Hub (underground, 3 floors tall) | 30 | Required for tier V; brings commuters |
| V | **Landmark: Sky Garden** (floor 50 or higher, 4 floors tall) | 28 | Completing it with an Express Lift stop, under the §5 conditions, earns **Landmark** status |

## 5. Prestige tiers — draft

A tier is earned by meeting **Size** (population), **Standing** (quality) and **Build** (required
facilities) together, and the Size and Standing numbers must hold for **2 consecutive quarters**
(no one-quarter spikes). Terms: **Content** = share of facilities with a green evaluation (§3);
**Wait** = average lift wait in seconds over the peak hours; **Mix** = no single role (worker,
resident, guest, visitor) exceeds the stated share of population.

| Tier | Size (population) | Standing | Build |
|---|---|---|---|
| II | 250 | Content >= 50 % | — |
| III | 1,200 | Content >= 60 %, Wait <= 60 s | Security Post |
| IV | 4,000 | Content >= 70 %, Wait <= 50 s, Mix: no role above 60 % | Penthouse with a good Critic visit, Clinic, Recycling Plant |
| V | 8,500 | Content >= 75 %, Wait <= 45 s, Mix: no role above 50 % | Transit Hub, at least 1 Sky Lobby |

**Landmark (Sky Garden).** Requires tier V held, plus: population >= 11,000 and Content >= 80 %
for 4 consecutive quarters; at least 3 Sky Lobbies; and a Sky Garden built on **floor 50 or
higher** with an Express Lift stop on its floor. It need not be the top floor and the tower
need not be 100 floors tall (the lot still allows 100). All numbers are tunable in data, not code.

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
- **Tools:** inspect, bulldoze, move-camera, overlays toggle, undo last placement.
- **Right dock:** info panel for the selected facility, person or lift (evaluation, rent, likes and dislikes, people inside).
- **Left dock:** problem feed (tenants leaving, long queues, fires, dirty rooms) with jump-to buttons.
- **Overview map:** collapsible mini-map of the whole tower in the bottom-right.
- **Windows:** Lift editor, Finance report, Tower report (population and tier requirements), Events log.
- **Options:** sound and music volume, speed per step, autosave interval, edge scroll, UI scale, colour-blind palette for overlays.
- **Main menu:** New tower (normal or sandbox), Load, Options, Quit.
- HUD panels live in dock containers; layout tested at 1280x720 and 1024x600.

## 12. Art direction — draft (setting: modern city, to be confirmed)

- **Style:** clean flat 2D sprites with simple shading, strong silhouettes, readable at the smallest zoom. Side view, straight on.
- **Scale:** 1 m = 32 px at authoring size (shown 50 to 200 %). A floor is 128 px tall including a 16 px slab; a person is about 56 px tall.
- **Facilities:** an interior back wall plus furniture layer, day and night lighting variants.
- **Palette (draft):** slab grey `#3B4250`, wall cream `#E9E1D3`, sky blue `#9CC9E8`, night navy
  `#1E2A3F`, brick `#B5654A`, leaf green `#5FA36A`, signal amber `#F2B33D` (selection, interactive),
  alert red `#D9534F` (problems only).
- **Formats:** PNG, sRGB, transparent background; sprite sheets on a fixed grid; icons 64 px (SVG where possible).
- Problem states use icons and overlays, never colour alone. No art, characters or UI copied from other games.

## 13. Audio — later

City ambience by time of day, lift chimes, crowd murmur by density, calm music. Free or original sources only.

## 14. Save and settings — draft

Versioned JSON save of the tower, people, lifts, finances and time; autosave every in-game quarter.

## 15. Out of scope for now

Multiplayer, multiple towers per save, modding, scenario editor.
