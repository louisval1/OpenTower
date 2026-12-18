# OpenTower: The Four Core Loops (mechanics, numbers, systems)

> Status: draft v0.2 for director review (prestige aligned to the revised GDD section 5). Expands [GDD.md](../GDD.md) section 3 using sections 4-9 as the numeric baseline.
>
> **Revision note v0.2 (prestige alignment).** Changed to match GDD section 5 (Size / Standing / Build, 2-quarter hold, new Landmark conditions):
> 0.2 data-file row; 0.3 C-2 dropped (settled by the GDD hold rule) and C-8 updated values and reason; C-1 pointer fixed (4.2 to 4.4);
> 2.3 06:00 row; 3.3 accumulators and step 8; all of 4.3 to 4.8 (requirements table, quarterly tier check, critic trigger, Landmark, pacing, feedback, knobs, failures, edges);
> 5.1 to 5.4 cycle tables; Milestone 2 rows M2-9, M2-12, M2-13, M2-18; OQ-1 rewritten, OQ-14 and OQ-15 added (nothing renumbered).
> Also edited `loop-feel-and-feedback.md` (crown note and Landmark trigger). Quarter targets in 4.4 are unchanged, growth rates are recomputed.
> Interpretations the GDD does not settle are tagged [NEW] and listed in OQ-14 and OQ-15.
> Companion (written in parallel by the creative director): `loop-feel-and-feedback.md` owns tone, juice, audio and animation.
> This file owns **mechanics, numbers and systems**. Where the two overlap (feedback), this file says *what signal exists, when, and where*; the companion says how it feels.
> The GDD stays the source of truth: nothing here is binding until the director approves it and the GDD is updated.

## 0. How to read this file

Tags used on every number:

- **[GDD]** value already in GDD sections 3-9 or in `assets/data/facilities.json`. Unchanged.
- **[NEW]** a value the GDD does not define yet. Proposal; tunable.
- **[CHANGE]** a proposal to alter an existing GDD value or rule. Collected in section 0.3 and needs a director decision.

Mapping to the pillars (game-brief): **P1 Movement is the game**, **P2 A tower with neighbours**, **P3 Calm, readable, fair** (pause any time, overlays for every problem, failure is a slow drift you can see coming). Every failure and warning rule below is written to serve P3.

### 0.1 Shared definitions (used by all four loops)

| Term | Definition |
|---|---|
| Game minute | The unit of all durations. Everything in the sim is in game minutes, never frames or real seconds. |
| Day | 24 game hours, 00:00 to 24:00. 1x speed = 120 real seconds per day, so 1 game hour = 5 real s and 1 game minute = 1/12 real s. [GDD: about 2 min] |
| Quarter | 4 days: weekday 1, weekday 2, weekday 3, weekend (the 4th day, called "Rest day" in UI). [GDD] |
| Year | 4 quarters = 16 days = 32 real minutes at 1x. [NEW; GDD names no year length] |
| Sim step | 30 game seconds (0.5 game minute). Lift timing, waiting and stress all resolve on this grid. [NEW] |
| Time block | Night 22:00-06:00, Morning 06:00-10:00, Midday 10:00-15:00, Evening 15:00-22:00; on the Rest day the whole 06:00-22:00 span is the Weekend block. These are the blocks the lift editor offers (GDD section 7). [NEW hours] |
| Stress | Per person, a float 0 to 100. Bands: **Calm** 0-29 (green), **Uneasy** 30-59 (amber), **Stressed** 60-79 (red), **Furious** 80-100 (red plus icon; never colour alone, per GDD 12). |
| Evaluation (E) | Per facility, 0 to 100, computed once per quarter: green E >= 60, amber 35-59, red < 35. |
| Population | Residents + workers (headcount of occupied units) + checked-in hotel guests + distinct visitors per day (rolling 4-day mean). [NEW definition; see open question OQ-1] |
| Fixed footprint | Each room type has ONE footprint (width in metres x height in floors, `width` and `floors_tall` in `facilities.json`). It is never stretched or resized; only Lobby, Sky Lobby and floor slabs are drag-sized runs. Capacity, density and every per-metre figure in this file assume the fixed data width. More capacity means a bigger or different room type (e.g. Hotel Single / Double / Penthouse, a Large variant), and visual variants share their room's footprint. [GDD section 4, Tsuda's rule] |
| Game start | Day 1 of quarter 1, 06:00, weekday 1. Start funds, start lobby per `facilities.json`. |

### 0.2 Data files (new files under `assets/data/`, `snake_case` keys, `[system]_[name].json`)

| File | Owns |
|---|---|
| `facilities.json` (exists, M1) | Per-facility cost, width, tier; **add** `capacity`, `rent_normal`, `upkeep`, `sale_price`, `visit_income`, `likes`, `dislikes`, `relief`. |
| `time_clock.json` | Day length, speeds, sim step, time blocks, quarter and year length, start time, autosave and pause-on-report flags. |
| `people_schedules.json` | Per role: arrival/departure means and spreads, lunch share, weekend share, visit frequency, stay durations. |
| `people_stress.json` | Stress rates, bands, relief amounts, give-up threshold, rent baselines, evaluation weights and thresholds. |
| `lifts_config.json` | Car capacity, speed, dwell, costs, mode defaults per time block, queue alert thresholds. |
| `economy_settlement.json` | Rent levels and demand multipliers, settlement order flags, overdraft, interest, emergency sale ratio, height cost slope, upkeep aging. |
| `prestige_tiers.json` | Per tier: Size (population), Standing (content, wait, mix), Build list, hold quarters, grant, unlock list; Landmark conditions. |
| `events_config.json` | Event rates, response windows, damage rules, global `event_rate_scale`. |

Rule: no value in this file lives in code. Each numeric table below names its file.

### 0.3 Proposed changes to GDD values or rules (director decision needed)

| ID | GDD ref | Current | Proposal | Reason |
|---|---|---|---|---|
| C-1 | 9 Economy | Start funds $2,000,000 | **$1,000,000** (sandbox stays unlimited) | At $18,000 per Office Suite, $2M buys 111 offices (about 880 workers) before the first rent: the first hour has no money tension, Tier II and III arrive almost for free, and the "build cost vs payback" meso-loop is skipped. $1M leaves about 45 offices of budget after lifts. Tables below assume $1M; with $2M, pull every pacing target in 4.4 forward by about 2 quarters. |
| C-2 | 5 Prestige | (withdrawn) | Dropped: GDD section 5 now settles the hold rule (Size and Standing for 2 consecutive quarters). Whether a tier can be lost is not stated in the GDD; it stays only as OQ-3. | n/a |
| C-3 | 6 People | "Red for two quarters in a row: tenants leave" | Keep, **add** a "Final warning" state after the first red quarter, and a one-quarter grace (amber or green clears the streak) | P3: failure must be visible one full quarter ahead. |
| C-4 | 9 Economy | Rent level low/normal/high, effect unspecified | Rent level changes are **scheduled** and take effect at the next quarter start (cannot be flipped on settlement day) | Closes the "set high rent only on settlement day" exploit. |
| C-5 | 9 Economy | "Apartment: sold once on move-in" | A re-let after tenants left pays **$0** sale (knob) | Closes the "force red twice, re-sell" loop. |
| C-6 | 8 Neighbours | "Recycling Plant lowers upkeep growth above tier III" | Define upkeep growth: from Tier IV all upkeep rises 2 % per quarter, capped at x2.0; Recycling Plant halves the rate | GDD names the effect but never the growth. Late-game negative feedback. |
| C-7 | 10 Events | Power cut "unless a Plant Room is built" | Plant Room is **missing from the section 4 facility table**; add it (Tier III, width and cost TBD) | Dangling reference. |
| C-8 | 5 Prestige | Size gates 250 / 1,200 / 4,000 / 8,500 and Landmark 9,500 (was 11,000, lowered 2026-12-17 with the Condo, see population-capacity-options option C); GDD does not define "population" | Keep the numbers; **define Population including daily visitors** | See OQ-1: a 120-cell lot has about 10,000 usable metres; the original 11,000 needed about 1.1 people per usable metre, above the 0.9 an office floor gives (9,500 needs about 0.95, reachable with Condos). |

---

## 1. Loop 1: Minute to minute (build, connect, watch, fix)

### 1.1 Purpose and player fantasy

Purpose: the moment-to-moment craft. The player acts on the tower and sees within seconds whether it helped.
Fantasy (Sensation, Challenge, Expression; SDT Competence): "I read the tower like a mechanic reads an engine. I see a queue, I know why, I fix it, and the queue shrinks." This is pillar P1. The loop must be satisfying with no money pressure at all (the 30-second micro-loop of the nested model).

### 1.2 Player decisions and verbs

| Verb | Tool / input | Notes |
|---|---|---|
| Place | Build bar item, click or drag horizontally | Snaps to the 1 m grid. Ghost shows validity (green/red outline plus a text reason). |
| Extend floor | Structure tab: Floor, drag | $150 per cell [GDD]. Facilities need a slab under them. |
| Connect | Stairs, escalators, lift shafts, sky lobbies | Reachability is checked live (see 1.3 step 5). |
| Tune lifts | Lift editor: cars (1-8), stops per car, dwell wait, mode per time block | GDD section 7. |
| Inspect | Inspect tool, click facility / person / lift | Right dock info panel: evaluation, rent, likes and dislikes, people inside. |
| Overlay | Overlay toggles: stress, lift wait, noise/neighbours, occupancy | One at a time or stacked (max 2 colour overlays). |
| Bulldoze | Bulldoze tool | Refunds 50 % [GDD]; evicts occupants. |
| Undo | Undo last placement | 100 % refund [GDD]; see 1.3 step 3 for validity. |
| Speed | Pause, 1x, 3x, 10x | Building and editing are allowed while paused. |
| Jump | Problem feed jump-to buttons | Camera centres on the source. |

Key decisions: where to stack (neighbours), where to put the next shaft, how many cars, which stops each car serves, whether to spend on capacity or on income.

### 1.3 Step-by-step mechanics

1. **Observe.** The player watches people and reads overlays. Queues are visible as people standing at the shaft; the lift overlay colours each floor by average wait over the last 60 game minutes (green < 1 min, amber 1-3, red > 3).
2. **Plan a placement.** On hover the ghost evaluates: slab present, space free, tier unlocked, floor type allowed (`floors`: ground / above / any in `facilities.json`), funds sufficient. An invalid ghost shows one reason line ("Needs a floor slab", "Unlocks at Prestige II", "Need $18,000, have $4,200").
3. **Commit.** Funds are deducted at once. The placement joins an undo stack (depth 5 [NEW]). Undo is valid only while the facility has had no occupant and no money flow, which in practice means until the next 06:00 tenant check. After that only bulldoze (50 %) applies.
4. **Construction.** Facilities are usable instantly in M2-M3 (no construction time). [NEW decision: no build delay, to keep the loop calm; revisit if build spam is a problem.]
5. **Connectivity check (live).** On every placement or removal the sim recomputes, per facility, "path from lobby exists" (walk, stairs <= 4 floors, escalator <= 6 floors, lift stop on both ends). An unreachable facility shows a "Not connected" tag. Unreachable vacant units cannot attract tenants; unreachable occupied units fail all their trips (feeds the failed-trip counter, Loop 3).
6. **Tenant response.** A newly placed office or apartment is leased up by the Loop 2 process (section 2.3), not instantly. This is the delay between act and feedback, bridged by a "Looking for tenants" tag and a forecast tooltip.
7. **Problem feed.** Systems push entries to the left-dock problem feed (see 1.4).
8. **Fix.** The player acts, then confirms in the overlays. Lift changes take effect immediately; the queue overlay updates on the next sim step.

### 1.4 Feedback: what signals, in what order, where

Order of signal for a build action (all within 0.5 s of the click, micro-feedback):

1. Ghost validity colour and reason text at the cursor.
2. On commit: funds in the top bar tick down and flash for one frame-time of the cost delta; the facility appears.
3. Tooltip / info panel line: "Looking for tenants (about 1-3 days)".
4. Within 1-2 game hours: first people appear (Loop 2).

Problem feed rules (left dock):

| Entry type | Trigger (default) | Severity | Dedupe / rate |
|---|---|---|---|
| Long queue | >= 20 waiting at one shaft stop, or average wait > 2 min over 30 game min | Amber; red at wait > 4 min | One entry per shaft per 60 game min |
| Furious people | >= 3 people at stress >= 80 in one facility | Red | One per facility per day |
| Tenants leaving | Final warning issued, tenants vacate | Red | Once per event |
| Dirty rooms | A hotel room dirty for > 1 day | Amber | One per floor per day |
| Pests, fire, security, power | Event start | Red, pinned to top | Pinned until resolved |
| Overdraft / Final notice | Funds < 0 | Amber / red | At each settlement |
| Unconnected facility | Placed but no path | Amber | Once per placement |

Feed holds 50 entries, newest and highest severity first, each with a jump button and a snooze (24 game hours). Entries clear automatically when their cause clears (no manual dismiss tax). Alerts never steal control: no modal dialog interrupts the minute loop except tier-up and foreclosure (those two auto-pause).

Auto-slow: when speed is 10x and a pinned event (fire, security, power) starts, speed drops to 3x (knob `auto_slow_on_event`, default on). Stress and queue entries never change speed.

HUD locations: funds, date/time, speed, population, tier progress in the top bar; feed on the left dock; evaluation, rent, occupants in the right dock; overlays toggles in the tools row.

### 1.5 Numbers and tuning hooks

| Knob | Default | Range | Category | File |
|---|---|---|---|---|
| `undo_stack_depth` | 5 | 1-20 | feel | `economy_settlement.json` |
| `bulldoze_refund_ratio` | 0.5 [GDD] | 0.25-1.0 | curve | `facilities.json` rules |
| `lift_queue_alert_people` | 20 | 8-40 | feel | `lifts_config.json` |
| `lift_wait_alert_amber_min` / `_red_min` | 2 / 4 | 1-6 | feel | `lifts_config.json` |
| `feed_max_entries` | 50 | 20-100 | feel | `people_stress.json` |
| `feed_dedupe_game_minutes` | 60 | 15-240 | feel | `people_stress.json` |
| `auto_slow_on_event` | true | bool | feel | `time_clock.json` |
| `build_while_paused` | true | bool | feel | `time_clock.json` |
| `max_color_overlays` | 2 | 1-3 | feel | UI settings |

Lift costs and sizes (new; the GDD gives only widths and floor ranges). Defaults in `lifts_config.json`:

| Lift | Width [GDD] | Floors served [GDD] | Car capacity [NEW] | Speed floors/min [NEW] | Shaft cost per floor [NEW] | Car cost [NEW] | Upkeep per car per quarter [NEW] |
|---|---|---|---|---|---|---|---|
| Standard | 4 | up to 30 | 12 | 8 | $1,500 | $8,000 | $400 |
| Service | 4 | staff only | 8 | 8 | $1,500 | $6,000 | $300 |
| Express | 6 | full height, lobbies only | 20 | 16 | $4,000 | $20,000 | $900 |

Dwell wait per stop default 0.5 game min (editor range 0.25-2.0). Cars per shaft 1-8 [GDD]. Movement constants for people (`people_schedules.json`): walking 60 cells per game minute; stairs 1.0 game min per floor (max 4 floors); escalator 0.5 per floor (max 6 floors) [GDD limits]; stairs and escalators throughput 15 and 30 people per game minute per direction.

Dispatch (GDD 7, restated for implementers): a hall call is taken by the nearest car already moving the right way; otherwise the nearest idle car. Modes: **normal** (idle cars stay), **up-peak** (idle cars return to the lowest stop), **down-peak** (idle cars park at the highest stop). Default per block: Morning up-peak, Midday normal, Evening down-peak, Night normal, Weekend normal.

Sizing rule of thumb (for tutorials and AI-free hints): one car serving 15 floors with 6 stops has a round trip of about 2 x 15 / 8 + 6 x 0.5 = 6.75 min and moves about 12 x 60 / 6.75 = 106 people per hour. A shaft with 4 cars comfortably moves about 400 per hour at the morning peak.

### 1.6 Failure states, recovery and warning

| Failure | How it shows | Recovery |
|---|---|---|
| Lift jam (queues > 20, waits > 4 min) | Red lift overlay, feed entry, people turn amber then red | Add cars, split stops between two shafts, change mode, add stairs for short hops, add a sky lobby. All free to try while paused. |
| Dead-end build (unreachable facility) | "Not connected" tag, feed entry, no tenants | Connect it or bulldoze at 50 %; undo within the window is 100 %. |
| Cash lock (cannot afford next step) | Ghost shows "Need $X, have $Y" | Wait, bulldoze, lower rent, or sell: see Loop 3 failure ladder. |
| Misplaced neighbour (office over a hotel) | Neighbour overlay shows a dislike line; stress creeps | Move or bulldoze; info panel names the offender. |

There is no failure in Loop 1 that costs more than one quarter of income and nothing is irreversible except overpaying for a facility you then bulldoze at half price.

### 1.7 Edge cases

- Placing over occupied cells, under the 10th basement floor, above floor 100: ghost invalid with reason.
- Bulldozing a floor slab with facilities above: blocked ("Remove the facilities above first").
- Bulldozing a lift shaft with riders: riders are ejected at the nearest stop and re-route; the trip does not count as failed.
- Bulldozing an occupied unit: occupants are evicted at once; apartment sale is not refunded; population drops at next census.
- Lift editor edit while a car is mid-trip: current passengers finish; new stop list applies after the next idle moment.
- Zero cars on a shaft: shaft shown as "No cars" tag; not part of any path.
- Two stops equidistant for dispatch: lower floor number wins (deterministic).
- Undo after a save/load round trip: undo stack is not saved; undo is simply unavailable after load.
- 10x with heavy crowds: if the sim cannot keep up, the speed indicator shows "running slower than selected" and the step budget is clamped; the sim never skips steps (determinism).
- Degenerate: spamming cheap stairs between every floor to remove lift load. Mitigated by the 4-floor stairs limit and the "people do not climb" rule (section 2.3, route choice) and stairs throughput of 15 per minute.

---

## 2. Loop 2: The daily schedule (the day as rhythm)

### 2.1 Purpose and player fantasy

Purpose: turn the static tower into a living, predictable rhythm. The tower has a pulse: the morning gulp, the lunch wave, the evening exodus, the quiet night. Fantasy (Discovery, Challenge, Submission): "I know when my tower will be stressed, and I tune it for exactly that hour." Players learn to pause at 07:30 and watch.
Pillar P1 and P3: the day is deterministic enough to plan around and random enough to feel alive (schedule jitter).

### 2.2 Player decisions and verbs

- Set lift modes per time block (the main daily decision); add or remove cars for a specific peak.
- Choose what to build for each wave: snack bars for lunch (absorbs office traffic), apartments to balance directions, shops for evenings.
- Observe at a chosen hour: pause, step to the hour, inspect the queue.
- Speed choice: slow to 1x for rush hours, 10x for night and rest days.
- Stagger: set facilities with different opening hours is **not** in scope; the lever is shape (more food facilities flatten the lunch peak).

### 2.3 Step-by-step mechanics

**Daily timeline (weekday).** All clock times in 24 h game time; person times are normal-distributed (`mean`, `sigma`), clamped to the range.

| Time | Block | What happens |
|---|---|---|
| 00:00 | Night | Day counter increments. If day 1 of a quarter, reset daily and quarterly counters (after settlement, Loop 3). |
| 05:00 | Night | Hotel cleaning shifts start staging (cleaners go to dirty rooms from 06:00). |
| 06:00 | Morning | **Daily tick**: tenant check (vacant units may lease, section below), pending tier-up or Landmark ceremony (Loop 4; the checks themselves run at settlement), event roll (section 2.5), problem feed cleanup. Lift mode switches to the Morning mode. |
| 07:00-09:30 | Morning | Office workers arrive (mean 08:15, sigma 35 min). Residents leaving to work depart (mean 07:45, sigma 45). Hotel guests checking out start from 08:00. |
| 10:00 | Midday | Lift mode switches to Midday. Shops and food open (10:00-22:00). |
| 11:30-13:30 | Midday | Lunch (mean 12:20, sigma 25): 60 % of workers go to lunch; of those, those with a reachable food facility walk to it, the rest go out through the lobby and come back after 45 min (a lift-load penalty with no revenue). 40 % eat at their desks. |
| 14:00 | Midday | Hotel check-ins begin (14:00-20:00). **Census** time (section 4). |
| 15:00 | Evening | Lift mode switches to Evening. |
| 16:30-18:30 | Evening | Office workers leave (mean 17:30, sigma 30); 10 % work late and leave 18:30-20:00. Residents return (mean 18:30, sigma 60). |
| 18:30-22:00 | Evening | Visitors and residents use food and shops; 22:00 shops close. |
| 22:00 | Night | Lift mode switches to Night. People remaining in shops leave. Residents asleep. |

**Weekend (4th day).** Offices are empty by default (weekend work share 0 %, knob). Residents: 70 % go out 10:00-16:00, 40 % visit shops or entertainment. Visitor arrivals rise to 130 % of a weekday for food, retail and entertainment; Event Hall and Cinema run their best slots. Lift mode: Weekend all day 06:00-22:00.

**Roles and their schedule parameters** (`people_schedules.json`):

| Role | Home | Daily pattern | Notes |
|---|---|---|---|
| Office worker | Outside the tower (spawns at lobby entrance) | Arrive, work, optional lunch, leave | 8 workers per Office Suite [NEW capacity] |
| Resident | Apartment | Sleep; 40 % commute out on weekdays (leave 07:45, return 18:30); shop in evening with p = 0.5 | 3 residents per Apartment [NEW] |
| Hotel guest | Hotel Room | Check-in 14:00-20:00, out 08:00-11:30 next day; spends 60 % of the day away | Single 1, Double 2, Penthouse 3 guests [NEW] |
| Visitor | Outside | Arrive in opening hours, 1-3 destinations, stay 20-90 min | Count raised by Car Park and Transit Hub (GDD 8) |
| Staff | Outside | Cleaning Crew shift 08:00-18:00; Security patrol 24 h | Use service lifts where they exist (GDD 4) |

**Trip rules (route choice).** A trip is a path over floors (GDD 6). Each person picks the path with the lowest estimated cost = travel time + 2 x expected wait. Stairs only for hops <= 4 floors, escalators <= 6 [GDD]. People avoid a path whose last-hour average wait exceeds 5 min if an alternative is within +3 min total. Transfers at sky lobbies add a fresh wait.

**Stress per person.** Stress s (0-100) changes each sim step (`people_stress.json`):

| Source | Rule | Default |
|---|---|---|
| Waiting | Free grace 1.0 min; then +2.0 per game min until 3 min; then +5.0 per game min | `wait_free_min`=1, `wait_rate_mid`=2, `wait_rate_high`=5, `wait_high_after_min`=3 |
| Long trip | Door to door over 6 min: +1.5 per game min beyond | `trip_long_min`=6, `trip_long_rate`=1.5 |
| Crowding | In a car over 80 % full: +1.0 per game min | `crowd_load`=0.8, `crowd_rate`=1.0 |
| Bad neighbour | At home or work, +0.05 per game min per disliked neighbouring facility (cap 3) | `nuisance_rate`=0.05, `nuisance_cap`=3 |
| Rent baseline | Start-of-day stress: low rent 5, normal 10, high 20 | `rent_baseline_low/normal/high` |
| Relief (service) | One-off per visit: Snack Bar -6, Bistro -10, Boutique -8, Cinema -15, Event Hall -15; clean room check-in -5 | `relief_*` in `facilities.json` |
| Rest | In own unit idle -0.1 per min; sleeping -0.5 per min | `rest_rate`, `sleep_rate` |
| Give-up | At 100: worker goes home for the day (that trip is "failed"), visitor leaves without buying | `giveup_threshold`=100 |

Worked example: a worker waits 4 min for a lift (1 min free, 2 min at +2, 1 min at +5 = +9), rides 3 min at 90 % load (+3): arrives at 10 + 12 = 22 (calm). A 6-min wait: 4 + 15 = +19, arrival about 35 (uneasy). Two such waits a day plus a disliked neighbour all day (+24) reaches about 80 (furious).

**Lease-up (daily tick, 06:00).** Each vacant, connected Office Suite or Apartment rolls once per day:

`p_move_in = base 0.35 x rent_demand(level) x route_factor x (1 - vacancy_share_of_type)`

- `rent_demand`: low 1.25, normal 1.0, high 0.7.
- `route_factor`: 1.0 if the average peak wait on the path <= 2 min, 0.5 if 2-4 min, 0 if > 4 min or no path.
- `vacancy_share_of_type`: share of vacant units of that type in the tower (market saturation, negative feedback).
- On success the unit is leased and its headcount ramps 25 %, 50 %, 100 % over 2 days (`move_in_ramp_days` = 2). Apartments pay their sale price on the first move-in.

Expected time to fill at normal conditions: about 3 days (0.35/day). A fully connected tower leases most new offices within one quarter.

### 2.4 Feedback: what signals, in what order, where

1. People appear at the lobby in the arrival window (the visual wave is the primary clock cue).
2. Stress colour on each person (band colour plus icon above 60).
3. Shaft queues grow; the lift overlay recolours at the next sim step.
4. If a queue passes the alert threshold: feed entry (1.4).
5. At the end of the day: nothing modal. A small "day summary" chip in the top bar (visitors served, failed trips, peak wait) can be opened; it never pauses.
6. At 06:00: tenant arrivals and leave notices appear in the feed.

The top bar shows date, time, weekday name and a block label ("Morning rush"). Speed buttons sit beside it. Tooltip on the clock shows next block change.

### 2.5 Events inside the day (rates in `events_config.json`; global scale `event_rate_scale`=1.0, 0 = off)

Rolled once per day at 06:00. Rates are per **quarter** for readability; the daily chance is rate / 4. All [NEW] defaults except the behaviours already in GDD 10.

| Event | Starts at | Rate per quarter | Mechanic | Response window |
|---|---|---|---|---|
| Fire | Tier II+ | 8 % | Starts in one facility, spreads to an adjacent facility every 30 game min; a Security Post tries every 10 game min with p = max(0.2, 1 - 0.04 x floor distance); a city brigade call ($20,000) always arrives after 30 game min and extinguishes. A facility burning more than 180 game min is destroyed (no refund). | At least 2 game hours before the first loss |
| Pests | Hotel exists | Spawn 15 % per day per room dirty over 1 day | Spread to adjacent rooms daily; cleaners remove; infected rooms unrentable | Visible days ahead |
| Security scare | Tier II+ | 6 % | Search by Security Post (finds it within 120 game min if a post is within 20 floors), else evacuate the floors and lose 25 % of the quarter's income from those facilities ("a day of income", GDD) | 120 game min |
| Power cut | Tier III+, no Plant Room | 3 % | All lifts stop for 60 game min | Not preventable except by Plant Room |
| Critic visit | Tier IV candidate (see section 4) | Scheduled | See section 4 | One day notice |
| Time capsule | Digging underground | 2 % per basement floor dug first time | One-off cash bonus $20,000 [NEW] | n/a |

No event can reduce funds below -$50,000 on its own; no event destroys more than one facility without a visible warning (P3: no twitch pressure, no disaster as main mechanic).

### 2.6 Numbers and tuning hooks

| Knob | Default | Range | Category | File |
|---|---|---|---|---|
| `day_length_real_seconds` | 120 [GDD] | 60-300 | feel | `time_clock.json` |
| `speeds` | [0, 1, 3, 10] [GDD] | fixed | feel | `time_clock.json` |
| `sim_step_game_seconds` | 30 | 15-60 | feel (performance) | `time_clock.json` |
| `time_blocks` | see 0.1 | hours | gate | `time_clock.json` |
| `office_arrival_mean/sigma` | 08:15 / 35 min | 07:30-09:00 / 15-60 | feel | `people_schedules.json` |
| `office_leave_mean/sigma` | 17:30 / 30 min | 16:30-18:30 / 15-60 | feel | `people_schedules.json` |
| `lunch_share` | 0.6 | 0.3-0.9 | curve | `people_schedules.json` |
| `lunch_mean/sigma` | 12:20 / 25 min | | feel | `people_schedules.json` |
| `weekend_office_share` | 0.0 | 0-0.3 | curve | `people_schedules.json` |
| `weekend_visitor_mult` | 1.3 | 1.0-2.0 | curve | `people_schedules.json` |
| `capacity_office` / `_apartment` | 8 / 3 | 4-16 / 2-6 | curve | `facilities.json` (per-type occupants at the fixed width; width is never a knob) |
| `move_in_base_p` | 0.35 | 0.1-0.8 | curve | `economy_settlement.json` |
| `move_in_ramp_days` | 2 | 1-4 | gate | `economy_settlement.json` |
| `rent_demand_low/normal/high` | 1.25 / 1.0 / 0.7 | | curve | `economy_settlement.json` |
| stress rates (table in 2.3) | as listed | | feel | `people_stress.json` |
| `event_rate_scale` | 1.0 | 0-2 | gate | `events_config.json` |

Sessions: at 3x average, a quarter takes 2 real min 40 s and a 30-min session spans about 11 quarters.

### 2.7 Failure states, recovery and warning

| Failure | Warning (in order) | Recovery |
|---|---|---|
| Peak overload (waits > 4 min) | Queue visible, people amber, feed entry, lift overlay red | Mode change, cars, stops, stairs, sky lobby; effect visible next day. |
| Furious people giving up | Red icons, "Furious people" feed entry, day chip shows failed trips | Same as above; given-up trips count toward the facility's failed-trip ratio (Loop 3), so the quarter's evaluation is the consequence, not today. |
| Lunch implosion (no food facility) | Workers leave through lobby at 12:00: lobby crowd, empty offices, failed trips zero but lift-load spike | Build Snack Bars on or near the offices; neighbour rule: offices dislike food on the same floor nearby, so place a food floor every 3-4 floors. |
| Event in progress | Pinned red entry, auto-slow | Respond; costs bounded (see 2.5). |

### 2.8 Edge cases

- **Rest day with no traffic:** lifts idle; the sim fast-forwards efficiently (event-driven; no per-person update for sleeping or off-site people).
- **A person mid-trip when a block changes:** trip continues; the new lift mode applies to the next hall call.
- **Day boundary (midnight):** nobody teleports. People still in the tower at 00:00 (late workers, late visitors) finish their trip; counters for the new day start at 00:00 but quarter settlement is at 24:00 of the Rest day (Loop 3).
- **Save/load mid-day:** the exact clock, per-person state and RNG state are saved; the day continues identically.
- **All offices vacant:** no arrival wave; the clock still runs. The lobby is quiet; this is a valid state.
- **Lift stopped (power cut) with people inside:** riders are released at the next floor after power returns; waiting people accrue wait stress at the normal rate; stress in this window is flagged "event" and is **excluded** from the evaluation accumulators (fairness, P3).
- **Daylight saving, leap days:** none.
- **Lunch with a food facility at capacity:** overflow queues; after 5 min the person gives up eating (failed trip, no stress spike).
- **No residents on weekends:** valid.

---

## 3. Loop 3: Quarterly settlement and evaluation (the report card)

### 3.1 Purpose and player fantasy

Purpose: the 5-15 minute meso-loop. Convert the last quarter's rhythm into money and a verdict. It is where the player decides what to build next. Fantasy (Achievement, Challenge; SDT Competence): "The report arrives and I know exactly why I got what I got." The verdict is never a surprise: every red is explained by a line.
One quarter = 8 real minutes at 1x, about 2 min 40 s at 3x, 48 s at 10x. [GDD 4 days]

### 3.2 Player decisions and verbs

- Read the report: finance and evaluation (Finance report window, Tower report).
- Set rent levels (low, normal, high) per facility, scheduled for next quarter.
- Decide the next investment based on income, evaluation colour and forecast.
- Respond to Final warnings: fix the cause before the next settlement.
- Use the Emergency sale in Final notice state.

### 3.3 Step-by-step mechanics

**Accumulators.** During the quarter each facility `f` collects:
- `peaks`: for each person homed at or visiting `f` each day, their **peak** stress while in or travelling to `f` (events-excluded).
- `intended` and `failed` trips: trips to or from `f` planned vs trips that failed (gave up, unreachable, closed, full).
- Money events: rent accrual, visit income, stays.
- Day-by-day: only days where the facility had at least one person count.
- Tower-wide (read by the Loop 4 Standing gates): every lift boarding wait in the peak windows (weekday 07:00-09:30 and 16:30-18:30 [NEW]; power-cut periods excluded), and the four daily census values with their role counts.

**Settlement ordering (deterministic; runs at 24:00 on the Rest day).**

1. Freeze the quarter counters.
2. **Evaluate** each facility (formula below).
3. **Collect income**: office rent (prorated by days occupied / 4), hotel bills accrued, shop and food sales accrued during the quarter (already banked per visit), apartment first-sale (banked at move-in).
4. **Pay costs**: upkeep per facility (vacant or occupied, tenants never pause upkeep), lift car upkeep, service fees, interest.
5. **Overdraft check** (3.6).
6. **Apply consequences**: red streak counters, Final warnings issued, tenants vacate at the next 06:00 tick if the streak hit 2.
7. Apply scheduled rent-level changes (take effect for the next quarter).
8. **Quarterly tier check** (Loop 4, section 4.3): Size, Standing and Landmark counters update from this quarter's census, evaluation (step 2) and wait samples; a tier or the Landmark is awarded here and its ceremony plays at the next 06:00.
9. Build the report, autosave, advance the quarter counter and clear accumulators.

**Evaluation formulas.**

- Per day: `D_f = 0.7 x mean(peaks) + 0.3 x p90(peaks)`
- Per quarter: `S_f = mean over days with people of D_f`
- Failed-trip ratio: `Q_f = failed / intended` (0 if intended = 0)
- `E_f = clamp(100 - S_f - 30 x Q_f, 0, 100)`
- Colour: green E >= 60; amber 35 <= E < 60; red E < 35.

Examples: healthy tower, `S` = 30, `Q` = 0.05: E = 100 - 30 - 1.5 = 68.5 green. Overloaded morning: `S` = 55, `Q` = 0.15: E = 100 - 55 - 4.5 = 40.5 amber. A jammed shaft: `S` = 70, `Q` = 0.3: E = 100 - 70 - 9 = 21 red.

**Red streak and tenants leaving [GDD with C-3].**

- First red quarter: `red_streak` = 1 and the facility enters **Final warning** (visible icon, feed entry, info panel countdown "tenants leave if still red next quarter").
- A quarter at amber or green resets `red_streak` to 0 (recovery path).
- Second consecutive red: all tenants of that facility vacate at the next 06:00. Office: workers disappear and the unit is vacant. Apartment: residents leave, no refund. Hotel room: bookings drop to 25 % for one quarter [NEW] and recover over two quarters. Shops and food: visitors still come but income per visit is x0.5 for a quarter [NEW].
- A vacated unit re-lets via 2.3 (route factor must be > 0). Re-let sale for apartments is $0 [C-5].

**Rent level.** Per facility, set any time; effective next quarter (C-4):

| Level | Rent multiplier | Rent baseline stress | Move-in demand |
|---|---|---|---|
| Low | x0.75 | 5 | x1.25 |
| Normal | x1.0 | 10 | x1.0 |
| High | x1.3 | 20 | x0.7 |

Note: income per office at high rent is 1.3 x 4,800 = 6,240, but demand falls to x0.7 and baseline stress adds 10, which raises red risk in a marginal tower. Low rent is a rescue lever (about -25 % income, -5 stress, +25 % demand).

**Report content (Finance report window, GDD 9).** Income by category (office rent, apartment sales, hotel, shops and food), costs by category (upkeep, lifts, services, interest, construction spend), net, trend graph for the last 8 quarters, evaluation distribution (counts of green/amber/red facilities), top 3 worst facilities with their dominant cause ("Wait: Shaft B, 4.1 min average"), and a one-line forecast ("At this rate you can afford a new floor in 2 quarters").

### 3.4 Feedback: what signals, in what order, where

1. As the final hours of the Rest day pass, the top bar shows "Settlement at 24:00" (countdown chip from 18:00).
2. At 24:00: sound and juice per the companion file; the sim **auto-pauses** if `pause_on_report` is true (default true; the player can turn it off in Options; OQ-6). A non-modal Quarter Report panel opens.
3. Order of reveal: net result headline (colour: black or white text with an up or down icon, not red/green alone), income breakdown, cost breakdown, then the evaluation summary (counts per colour), then "Needs attention" (red and Final warning facilities).
4. Facilities colour-code on the world view (a small coloured pennant or tag per facility; shape plus colour; amber and red also show an icon).
5. Right dock: for a selected facility the E score, the three biggest contributors ("Waiting 38 %, Crowding 22 %, Neighbours 14 %, Failed trips 26 %") and "likes and dislikes".
6. Feed: tenants leaving entries at the next 06:00.

### 3.5 Numbers and tuning hooks

**Tier I economy defaults** (`facilities.json` and `economy_settlement.json`). M1 placeholders from GDD 9 are kept; the rest are [NEW].

| Facility | Cost [GDD] | Capacity [NEW] | Income [NEW] | Upkeep per quarter [NEW] | Net per quarter | Payback |
|---|---|---|---|---|---|---|
| Office Suite (9 m) | $18,000 | 8 workers | Rent $4,800 at Normal | $300 | $4,500 | 4.0 quarters |
| Apartment (14 m) | $30,000 | 3 residents | Sale $45,000 once | $200 | Sale gives +$15,000 | immediate on move-in, upkeep after |
| Condo (8 m, Tier III unlock, living tab) | $32,000 | 8 residents | Sale $45,000 once | $450 | Sale gives +$13,000 | immediate on move-in, upkeep after; $4,000 per person, inside the $3,000-4,500 anchor of 4.4 (the Apartment is $10,000 per person at $30,000 for 3) |
| Critic Suite (`penthouse_critic`, 12 m, Tier III unlock, hotel tab) | $60,000 | 2 guests | $4,500 per night | $900 | n/a | Tier III so it exists before the tier IV critic gate; "Penthouse" in 4.3 means this room. Transit Hub (`transit_hub`, 30 m x 3, Tier IV): $250,000, 120 spaces, fee 8, upkeep $6,000 |
| Snack Bar (12 m) | $12,000 | 30 customers per game hour | $18 per visit, about 210 visits per quarter | $500 | about $3,300 | 3.7 quarters |
| Stairs (6 m, 2 floors tall) | $5,000 | n/a | none | $100 | -$100 | n/a |
| Lobby / Floor | $300 / $150 per cell [GDD] | n/a | none | $0 | $0 | n/a |

Payback target by tier (`payback_target_quarters`): Tier I 4, Tier II-III 5, Tier IV-V 6. Higher tiers carry longer payback because the player's quarterly income is much larger. All later facility prices should derive from this rule (economy-designer to confirm).

**Height cost slope [NEW]:** `cost_mult = 1 + 0.004 x |floor_index|` applied at placement (floor 100 costs x1.4; basement 10 costs x1.04). Not retroactive.

**Economy knobs:**

| Knob | Default | Range | Category | File |
|---|---|---|---|---|
| `start_funds` | 1,000,000 [CHANGE C-1; GDD 2,000,000] | 500k-5M | curve | `facilities.json` rules |
| `rent_multiplier_low/normal/high` | 0.75 / 1.0 / 1.3 | | curve | `economy_settlement.json` |
| `eval_peak_weights` (mean / p90) | 0.7 / 0.3 | | curve | `people_stress.json` |
| `eval_failed_trip_weight` | 30 | 0-60 | curve | `people_stress.json` |
| `eval_green_min` / `eval_amber_min` | 60 / 35 | | gate | `people_stress.json` |
| `red_quarters_to_leave` | 2 [GDD] | 1-4 | gate | `people_stress.json` |
| `hotel_vacate_booking_factor` | 0.25 | 0-1 | curve | `economy_settlement.json` |
| `apartment_relet_sale_ratio` | 0.0 | 0-1 | curve | `economy_settlement.json` |
| `overdraft_limit` | 100,000 | 0-500k | gate | `economy_settlement.json` |
| `overdraft_interest_per_quarter` | 0.04 | 0-0.1 | curve | `economy_settlement.json` |
| `final_notice_quarters` | 2 | 1-4 | gate | `economy_settlement.json` |
| `emergency_sale_ratio` | 0.75 | 0.5-1.0 | curve | `economy_settlement.json` |
| `height_cost_slope` | 0.004 | 0-0.01 | curve | `economy_settlement.json` |
| `upkeep_aging_rate_per_quarter` | 0.02 (from Tier IV) | 0-0.05 | curve | `economy_settlement.json` |
| `upkeep_aging_cap` | 2.0 | 1-3 | curve | `economy_settlement.json` |
| `recycling_aging_factor` | 0.5 | 0-1 | curve | `economy_settlement.json` |
| `pause_on_report` | true | bool | feel | `time_clock.json` |
| `autosave_each_quarter` | true [GDD] | bool | feel | `time_clock.json` |

### 3.6 Failure states, recovery and warning

**Facility ladder (evaluation):**

| State | Warning | Recovery |
|---|---|---|
| Amber | Amber tag, cause breakdown in info panel | Fix the biggest contributor; amber never penalises by itself. |
| Red (first) | Final warning icon, feed entry, report "Needs attention", countdown "1 quarter left" | Reduce stress: lifts, stops, neighbours, lower rent. One amber quarter clears the streak. |
| Red (second) | Tenants leave at next 06:00 | Re-let process; fix cause first or the new tenants go red again. |

**Money ladder (overdraft):**

| Step | Trigger | Effect | Warning |
|---|---|---|---|
| 1 Low funds | Forecast shows next settlement leaves funds under $50,000 | None | Amber chip on funds in the top bar (shows the forecast delta) |
| 2 Overdraft | Funds < 0 | Cannot place facilities (bulldoze, undo, lift edits, rent changes allowed); 4 % interest per quarter on the negative balance | Funds in red text plus icon; feed entry |
| 3 Final notice | Funds < -overdraft_limit at a settlement | Two quarters to recover; **Emergency sale** unlocked (sell any facility at 75 % instead of 50 %) | Pinned red entry; auto-pause on first occurrence |
| 4 Foreclosure | Still below the limit after 2 settlements | Soft game over: offer Load last autosave, Continue in sandbox (no score), or Quit to menu [OQ-4] | Two quarters of warnings above |

Recovery path always exists: the player can bulldoze cash-eating facilities, lower rent to attract tenants, stop building, and sell. Income is positive for any connected facility at normal stress, so a well-connected tower recovers by itself.

### 3.7 Edge cases

- **Facility with no people all quarter:** `intended` = 0, `S_f` undefined: evaluation is "Not rated" (grey), does not count toward the streak and does not count for tenants leaving. Upkeep still applies.
- **Newly built facility mid-quarter:** rated only if present for at least 2 days; otherwise "Not rated this quarter".
- **Rent level change right before settlement:** takes effect next quarter (C-4); the pending level shows as a ghost marker.
- **Quarter with zero income:** valid; report shows "no income"; no division by zero in trend graphs (empty bar).
- **Funds exactly 0:** not an overdraft; can still build facilities costing 0 (none exist).
- **Overflow:** funds clamp at $999,999,999 and display "999M+".
- **Lift outage or power cut:** stress during the outage is excluded from `peaks` (event flag), so one bad hour does not turn a quarter red.
- **Bulldozed facility before settlement:** no evaluation; its accrued income for the quarter is banked (each visit already banked); unbanked rent is lost (rent is prorated, bulldoze day counts).
- **Apartment evicted, re-let:** $0 sale [C-5]; population counts normally.
- **Degenerate: tank stress deliberately to churn tenants.** Costs two red quarters of lost income; no sale reward; the lease-up needs a route factor above 0. Net negative.
- **Degenerate: rent high on cheap facilities only on the last day.** Blocked by C-4.
- **Degenerate: build everything on low rent to farm demand.** Low rent loses 25 % income; at the margin it only helps weak towers.
- **Quarter boundary vs save:** autosave is written **after** step 9; a load always resumes with counters cleared and the report available again from the Finance window.

---

## 4. Loop 4: Long-term prestige (Tiers I-V and the Landmark)

### 4.1 Purpose and player fantasy

Purpose: the macro-loop. Gives the whole campaign a shape: chapters, goals, unlocks, a finale. Fantasy (Achievement, Fantasy, Discovery; SDT Competence and Autonomy): "My tower becomes a city landmark." Each tier opens a new class of problem (the sawtooth difficulty curve): tension builds as population grows, releases at the tier-up, and re-engages at a slightly higher baseline.
Session shape: natural stopping point at each tier-up or quarter report; reason to return: the next requirement checklist.

### 4.2 Player decisions and verbs

- Choose which requirement to chase first (Size, Standing or Build).
- Choose a tower profile: office-heavy (steady rent), residential (sale cash), hotel and leisure (visitors, stress relief). All three viable, none dominant (asymmetric balance).
- Decide when to commit to sky lobbies and express lifts (Tier III unlocks; one Sky Lobby is needed for Tier V, three for the Landmark), to digging (Tier IV and V), and to the Landmark.
- Read the Tower report: requirement checklist and progress bars.

### 4.3 Step-by-step mechanics

**Requirements table** (`prestige_tiers.json`; Size, Standing and Build values are [GDD 5]; grants [NEW]). A tier needs Size, Standing and Build together; Size and Standing must hold for 2 consecutive quarters.

| Tier | Size (population) | Standing | Build | Grant [NEW] | Unlocks (GDD 4) |
|---|---|---|---|---|---|
| I | start | none | none | none | Lobby, stairs, lifts, Office Suite, Apartment, Snack Bar |
| II | 60 | Content >= 50 % | none | $150,000 | Hotel rooms, Cleaning Crew, Service Lift, Security Post |
| III | 250 | Content >= 60 %, Wait <= 60 s | Security Post | $400,000 | Bistro, Boutique, Event Hall, Cinema, Sky Lobby, Express Lift, Clinic, Recycling Plant, Car Park (and Plant Room per C-7) |
| IV | 800 | Content >= 70 %, Wait <= 100 s, Mix: no role above 60 % | Penthouse with a good Critic visit, Clinic, Recycling Plant | $1,200,000 | Transit Hub (underground) |
| V | 1,700 | Content >= 75 %, Wait <= 90 s, Mix: no role above 50 % | Transit Hub, at least 1 Sky Lobby | $2,500,000 | Sky Garden |

*Gate update, DECIDED 2026-12-18 (Tsuda; p-003, real-time pace): Wait IV 50 s to 100 s, V 45 s to 90 s (the gate measures whole-trip time on a tall tower, not queueing); Landmark 1,900 to 1,800. Size gates are the real-time density set (60 / 250 / 800 / 1,700 / 1,800) already in `prestige_tiers.json`; the earlier 250 / 1,200 / 4,000 / 8,500 / 9,500 set belonged to the pre-realism density (see C-8, OQ-14).*

**Landmark** [GDD 5] (no grant): tier V held, **and** population >= 1,800 **and** Content >= 80 % for 4 consecutive quarters, **and** at least 3 Sky Lobbies (more than that minimum may be needed for Wait <= 90 s on a tall tower), **and** a Sky Garden (4 floors tall, 28 m) on **floor 50 or higher** with an Express Lift stop on its floor. It need not be the top floor and the tower need not be 100 floors.

Terms [GDD 5]: **Content** = share of facilities with a green evaluation (3.3). **Wait** = average lift wait in seconds over the peak hours. **Mix** = no single role (worker, resident, guest, visitor) above the stated share of population. Measurement details are in "Quarterly tier check" below.

Tier grants are a **[NEW]** one-off payment by the city, a catch-up lever so a struggling tower keeps its footing and a rich one is not rewarded twice. Knob per tier.

**Population census (daily at 14:00).**
`Population = residents_in_occupied_apartments + workers_in_occupied_offices + checked_in_hotel_guests + mean(distinct_visitors over the last 4 completed days)`.
The visitor part uses a 4-day mean so that a single festive weekend cannot buy a tier. Displayed in the top bar; a tooltip shows the four components. The census also stores the role counts (worker, resident, guest, visitor) that the Mix gate reads.

**Quarterly tier check** (settlement step 8; ordering in 3.3). Each quarter is measured as follows [NEW unless stated]:

- **Size value** = mean of the quarter's four daily census values.
- **Content** = green facilities / rated facilities, from the quarter's evaluation (facilities "Not rated" are excluded from both counts).
- **Wait** = mean lift wait in seconds over all boardings in the peak windows (weekday 07:00-09:30 and 16:30-18:30), event-flagged periods excluded.
- **Mix** = the largest role share of the quarter's mean census; a share equal to the cap passes.

A quarter **qualifies** for the next tier if its Size value and all its Standing numbers meet that tier's row. `hold_count` goes up by 1 for a qualifying quarter and resets to 0 for any other (`tier_hold_quarters` = 2 [GDD]). The tier is awarded at the settlement where `hold_count` >= 2 **and** the Build list is met; the ceremony plays at the next 06:00 tick. Build is checked only at that settlement (the GDD holds Size and Standing, not Build). `hold_count` clears on award and the next tier starts counting from the next quarter. One tier per check, in order. Whether a tier can ever be lost is not in the GDD: working assumption is no (OQ-3). A fluke population spike or one lucky quarter cannot promote the tower.

**Landmark check** (same step; the counter runs every quarter from tier IV on, the Landmark itself needs tier V held). `landmark_count` goes up by 1 for a quarter with Size value >= 1,800 and Content >= 80 %, else resets to 0. When `landmark_count` >= 4, tier V is held **and** the build conditions hold (3 Sky Lobbies; Sky Garden on floor 50+ with an Express Lift stop on its floor), the Landmark ceremony triggers at the next 06:00. The 4-quarter hold covering Size as well as Content is an interpretation (OQ-14).

**Critic visit (part of the Tier IV Build list).** Once the Clinic, the Recycling Plant and a clean, vacant Penthouse exist and the latest quarter's Size value met the Tier IV gate [NEW trigger; Standing need not hold yet], a critic is scheduled 1-3 days later with a one-day feed notice ("A critic arrives tomorrow morning. Clean the Penthouse and keep the lift trip short.").
Outcome score `R` from 0 to 100: start 100; minus 6 per min of total travel time over 4 min (lobby to Penthouse); minus the critic's arrival stress (0-100, same stress model, event-flagged to count fully); minus 25 if the Penthouse was not cleaned that day; minus 15 if a disliked neighbour is within 2 floors. Good review if `R >= 60`; a good review stays on record for the Build list [NEW]. Retry every 2 quarters if poor (`critic_retry_quarters` = 2). The result is shown as a review card (companion file: tone).

**Landmark completion.** The Landmark ceremony triggers at the 06:00 tick after the Landmark check passes (above). After the Landmark the game continues (sandbox-like free play); no further tiers.

### 4.4 Pacing targets (per tier; quarters counted from game start; $1M start per C-1)

**DECIDED 2026-12-18 (Tsuda; p-003, run-011):** the pace is real time. A quarter is **2 sim days** (48 min at 60x, 12 min at 240x), and the arc is played at 60x to 240x. **The old quarter bands (Q3-Q5, Q9-Q13, Q20-Q28, Q34-Q46, Q48-Q64) were written for a 4-day quarter at 3x and are replaced by the bands below.** The old table's 3x times and Size gates (250 / 1,200 / 4,000 / 8,500 / 9,500) are history, kept only in this note.

"Target quarter" is the quarter whose settlement **awards** the tier (0-indexed, as the bots count; elapsed quarters at an award in quarter q = q+1). Because Size and Standing must hold for 2 consecutive quarters, the Size gate must first be met about 2 quarters earlier (4 for the Landmark, per OQ-14). Times assume 240x; the first number is the earliest award in the bot run, the second is the end of the band (a player is assumed about 1.4x slower than a bot). At 60x multiply by 4.

| Tier | Size | Target quarter (award) | Size first met (about) | Real time at 240x (cumulative) | New problem the tier introduces |
|---|---|---|---|---|---|
| II | 60 | Q2-Q4 | Q0-Q2 | about 36 min to 1 h | First lifts; office rush; lunch; Content 50 % |
| III | 250 | Q6-Q10 | Q4-Q8 | about 1.6 to 2.2 h | Hotel logistics, cleaning, service lift, security; Content 60 %, Wait 60 s |
| IV | 800 | Q13-Q20 | Q11-Q18 | about 3.0 to 4.2 h | Sky lobbies and express lifts to reach Wait 100 s (whole-trip time on a tall tower), Penthouse and Critic, Clinic and recycling, role Mix 60 % |
| V | 1,700 | Q18-Q28 | Q16-Q26 | about 4.0 to 5.8 h | Underground Transit Hub, Sky Lobby, Wait 90 s, Mix 50 % |
| Landmark | 1,800 | Q23-Q34 | Q19-Q30 | about 4.8 to 7 h | Finale; Content 80 % for 4 quarters, 3 Sky Lobbies, Sky Garden on floor 50+; near the population cap of a 99-floor tower (about 2,080-2,200, so 1,800 is 82-86 % of it) |

Approximate required quarterly growth, from the gap in Size between the midpoints of the "Size first met" windows (II Q1, III Q6, IV Q15, V Q21, Landmark Q25): start to II about +60 per quarter over the first quarter, II to III +38 per quarter (190 over 5 quarters), III to IV +61 (550 over 9), IV to V +150 (900 over 6), V to Landmark +25 (100 over 4).

Reading the curve: the Size climb peaks at IV to V (the widest gap per quarter) and nearly flattens for the last stretch, so the end game is gated by Standing (Content 80 % for 4 quarters, Wait, 3 Sky Lobbies) and by the height cap more than by raw growth. Tier II at Q2 is the tight edge: lease-up (about 3 days, 1.5 quarters) plus a 2-day ramp leave little room for a census of 60, so Q3-Q4 is the realistic award for a first run.

Stability anchor: at normal, well-connected conditions income per person is about $400-560 per quarter; build cost per person (facility plus lifts and floors) about $3,000-4,500, so payback inclusive of infrastructure is 6-8 quarters. Doubling time at the start is about 4-5 quarters and slows as height cost, lift cost and saturation bite. The Standing gates tighten as the tower grows (Content 50 % to 75 % and 80 % at the Landmark, Wait 60 s to 100 s and 90 s; the Wait gate measures whole-trip time on a tall tower and was loosened from 50 s and 45 s on 2026-12-18, so it no longer tightens with tier), so growth in Size alone does not buy a tier: lift capacity and tenant mix have to keep up. [History, pre-real-time density: with the Condo at about 80 people per residential floor a 9,500-person Landmark tower needed about 12 standard shafts. The 1,800-person Landmark needs far fewer; re-derive the shaft count in the next lift review.]

### 4.5 Feedback: what signals, in what order, where

1. Top bar: tier badge (numeral and name) and a progress bar toward the next tier's Size gate; tooltip: unmet requirements, and "Holding 1 of 2 quarters" while a qualifying quarter is on record.
2. Tower report window: a checklist with each requirement in three groups, Size (population bar), Standing (Content %, Wait in seconds, Mix share, each with the current value against the gate) and Build (facility yes/no, critic status). The nearest unmet requirement is highlighted. For the Landmark it also shows "Sky Lobbies 2 / 3", "Content 80 % streak 2 / 4 quarters" and "Sky Garden floor 50+ with Express stop". Locked build-bar items show the tier needed (GDD 11).
3. When Size and Standing qualify for a quarter: "Candidate, holding 1 of 2"; when the second qualifying quarter closes with Build met, the next 06:00 confirms.
4. Tier-up: auto-pause, unlock panel with the new items, grant payment, a summary of the previous tier (time taken, peak population). A natural save point (autosave).
5. Landmark: ceremony per companion file; final statistics.

### 4.6 Numbers and tuning hooks

| Knob | Default | Range | Category | File |
|---|---|---|---|---|
| `tier_population` (II to V) | 60 / 250 / 800 / 1700 [GDD; was 250 / 1200 / 4000 / 8500 before the real-time density set] | | gate | `prestige_tiers.json` |
| `tier_content_min` (II to V) | 0.50 / 0.60 / 0.70 / 0.75 [GDD] | 0.3-0.9 | gate | `prestige_tiers.json` |
| `tier_wait_max_seconds` (III to V) | 60 / 100 / 90 [GDD; IV and V were 50 / 45 until 2026-12-18, Tsuda, p-003] | 30-120 | gate | `prestige_tiers.json` |
| `tier_mix_max_share` (IV, V) | 0.60 / 0.50 [GDD] | 0.4-0.8 | gate | `prestige_tiers.json` |
| `tier_hold_quarters` | 2 [GDD] | 1-4 | gate | `prestige_tiers.json` |
| `peak_wait_windows` | 07:00-09:30, 16:30-18:30 weekdays [NEW] | hours | gate | `prestige_tiers.json` |
| `landmark_population` | 1800 [GDD; was 1900, and 9500 before the real-time density set; DECIDED 2026-12-18 Tsuda] | 8500-15000 | gate | `prestige_tiers.json` |
| `landmark_content_min` | 0.80 [GDD] | 0.6-0.95 | gate | `prestige_tiers.json` |
| `landmark_hold_quarters` | 4 [GDD] | 1-8 | gate | `prestige_tiers.json` |
| `landmark_sky_lobbies` | 3 [GDD] | 1-5 | gate | `prestige_tiers.json` |
| `landmark_garden_min_floor` | 50 [GDD] | 20-100 | gate | `prestige_tiers.json` |
| `tier_grant` | 150k / 400k / 1.2M / 2.5M | 0-5M | curve | `prestige_tiers.json` |
| `population_visitor_window_days` | 4 | 1-8 | gate | `prestige_tiers.json` |
| `census_hour` | 14 | 0-23 | gate | `prestige_tiers.json` |
| `critic_pass_score` | 60 | 40-80 | gate | `events_config.json` |
| `critic_retry_quarters` | 2 | 1-4 | gate | `events_config.json` |
| `critic_max_trip_min` | 4 | 2-8 | gate | `events_config.json` |

### 4.7 Failure states, recovery and warning

| Failure | Warning | Recovery |
|---|---|---|
| Stall (a Size or Standing requirement unmet for 6+ quarters) | The checklist shows the blocking item with value against gate; a hint line ("Size 3,460 / 4,000; Content 64 % / 70 %; Wait 52 s / 50 s") | Add capacity, fix stress, rent low, add lift cars or a sky lobby for Wait; grants help. No time limit: P3. |
| Hold broken (a qualifying quarter followed by a miss) | Checklist shows "Holding 0 of 2" and names the metric that missed | Fix that metric; the count restarts next quarter. |
| Critic poor | Review card lists the score components | Fix cause; retry in 2 quarters. |
| Tower shrinks after a tier | Tier stays and unlocks stay (working assumption, OQ-3) | Rebuild. |
| Cannot afford the required facility | Checklist shows the cost | Save, grant, emergency options from Loop 3. |
| Landmark blocked (Sky Lobbies, Sky Garden floor or Content streak) | Checklist: "Sky Lobbies 2 / 3", "Sky Garden: floor 50+ with Express stop: no", "Content 80 % streak: 0 / 4 after a miss" | Build the missing piece; a missed quarter resets the 4-quarter streak. |

### 4.8 Edge cases

- **Size met in one quarter, Standing in another:** the quarter qualifies only if both are met in it; a split pair does not count and the hold resets.
- **Build met late:** if `hold_count` is already 2 and the last Build item arrives mid-quarter, the award waits for the next settlement and that quarter must also qualify.
- **Required facility destroyed after tier-up:** no effect on tier; the facility returns as an amber suggestion for future tier requirements only. A Sky Lobby or Sky Garden lost before the Landmark ceremony blocks the Landmark again.
- **Value exactly on a gate:** Size, Content and Landmark values count at the gate (>=); Wait counts at the gate (<=); Mix counts at the cap (not above).
- **Facilities "Not rated":** excluded from the Content ratio; a tower with no rated facilities has Content "n/a", which does not qualify.
- **Tier skip:** not possible; one tier per check, in order. The quarter that awards a tier does not count toward the next tier's hold.
- **Penthouse never built:** Tier IV blocked; checklist says why.
- **Sandbox mode:** unlimited funds; tiers still apply; grants are ignored; no Foreclosure.
- **Shrinking visitors by closing the Car Park:** the 4-day mean gradually falls; the tier is not lost (OQ-3), but a Landmark streak in progress can break.
- **Degenerate: stacking visitors for a day.** The 4-day mean, the quarterly mean Size value and the 2-quarter hold block it; the Mix cap (60 % at IV, 50 % at V) also blocks a visitor-only tower.
- **Degenerate: lowering the Content denominator by bulldozing red facilities.** Allowed but costs population and income; Size still has to hold.
- **Degenerate: all one facility type.** Offices alone saturate (vacancy share reduces move-in), neighbour rules, and lift peaks make single-type towers impossible to push past about Tier III.

---

## 5. How the loops feed each other

### 5.1 Inputs and outputs between loops

| From | To | What flows | Notes |
|---|---|---|---|
| Loop 1 (build) | Loop 2 | New facilities, lifts, stops, modes | Changes the shape of the next day's traffic. |
| Loop 1 | Loop 3 | Construction spend; upkeep obligations; rent level (scheduled) | Spend is immediate, upkeep arrives at settlement. |
| Loop 2 (day) | Loop 1 | Queues, stress, failed trips, events | Problem feed and overlays. |
| Loop 2 | Loop 3 | Stress peaks, failed trips, visits, rent accrual | Evaluation accumulators. |
| Loop 2 | Loop 4 | Population (census) with role counts, visitor counts, peak-window lift waits, critic outcome | Census at 14:00; waits sampled in the peak windows. |
| Loop 3 (quarter) | Loop 1 | Funds, forecast, red list, report advice | Decides what the next build can be. |
| Loop 3 | Loop 2 | Tenants vacating and re-letting; rent-level baseline stress | Changes next quarter's headcount and stress baseline. |
| Loop 3 | Loop 4 | Content share (green facilities from the quarterly evaluation); money for Build facilities | Direct: Standing is computed at settlement step 8. |
| Loop 4 (prestige) | Loop 1 | Unlocks, tier grant | New verbs and new problem classes. |
| Loop 4 | Loop 2 | New roles (guests, visitors, staff), new events | Tier II adds hotel guests; III adds crowds. |
| Loop 4 | Loop 3 | Upkeep aging from Tier IV; grant payments | Late-game cost pressure. |

### 5.2 Positive (reinforcing) cycles

1. **Growth engine:** build (L1) -> tenants (L2) -> rent (L3) -> more build. Payback 4 quarters at Tier I.
2. **Prestige unlock:** Size, Standing and Build held for 2 quarters -> tier (L4) -> new facility types with higher yields and visitors -> population. Plus the tier grant.
3. **Service relief:** good service (snack bars, Bistro) relieves stress -> green evaluations -> tenants stay and re-let faster -> more income -> more services.
4. **Footfall:** Car Park and Transit Hub -> visitors -> shop income and population -> afford the next layer.

### 5.3 Negative (balancing) cycles

1. **Lift saturation:** more people -> longer queues -> stress -> failed trips -> red -> tenants leave -> fewer people. Self-limiting, forces lift investment (P1).
2. **Height cost:** construction cost x(1 + 0.004 x floor): growth costs more per floor.
3. **Market saturation:** vacancy share lowers move-in probability: oversupplying one type slows lease-up.
4. **Upkeep aging** (Tier IV on): +2 % per quarter, cap x2, halved by Recycling Plant.
5. **Neighbour friction:** densification forces mixed uses with dislikes (P2).
6. **Payback lengthening** with tier (4 -> 6 quarters): later spending is slower.
7. **Overdraft interest** and no building while in overdraft.
8. **Standing gates** (Content 50 % to 80 %, Wait 60 s to 45 s, role Mix caps): each tier asks for more quality per person, so growth in Size alone stalls until lifts and tenant mix catch up.

### 5.4 Anti-snowball and anti-death-spiral

| Risk | Guard |
|---|---|
| Snowball (rich player trivialises) | Height cost, saturation, upkeep aging, lift bottleneck (spending money does not remove travel time unless used well), grants only on tier-up, not repeated. |
| Death spiral (stress -> tenants leave -> money loss -> no money for lifts) | Final warning and one amber quarter clears the streak; fewer tenants lower queue stress; low rent lever; tier not lost (working assumption, OQ-3); Emergency sale at 75 %; bulldoze 50 %; no hard game over before 2 quarters of notice; event stress excluded from evaluation; re-let requires only connectivity, not green status. |
| Hidden failure | Every red has a named cause line; warnings arrive at least one full quarter ahead. |
| Exploits | C-4 (rent timing), C-5 (apartment re-let), 2-quarter hold and Mix cap (visitor spike), undo window (no free revert after income). |

Balance technique used: transitive balance (cost vs capacity in lifts, express > standard > stairs per capacity and cost), asymmetric balance (office vs residential vs hotel profiles: different income timing and stress sensitivity), and visible costs (no frustra balance: nothing is hidden).

---

## 6. Impact on Milestone 2 (people and time)

M2 is built in parallel. Rows tagged **must know** change people, clock, stress or evaluation code now or change data structures that code will otherwise need rewriting for; **later** can wait for M3+.

| # | Change | Affects | Priority |
|---|---|---|---|
| M2-1 | Time unit = game minute; sim step = 30 game seconds; one day = 120 real s at 1x; speeds 0/1/3/10; all durations in game time, never frame time. Sim must be deterministic given a seed. | clock | **must know** |
| M2-2 | Calendar: day of quarter 0-2 weekday, 3 rest day; quarter = 4 days; year = 4 quarters; game starts quarter 1 day 1 06:00. Emit signals: `step`, `hour_changed`, `block_changed`, `day_started` (06:00 daily tick), `day_ended` (00:00), `quarter_ended` (24:00 on day 4). Not all ordering is required by M2, but the 06:00 daily tick and the 24:00 quarter edge must exist. | clock | **must know** |
| M2-3 | Time blocks (night, morning, midday, evening, weekend) as data in `time_clock.json`. | clock | **must know** |
| M2-4 | Pausing: UI edits allowed while paused; sim step never skipped at 10x (clamp and show "running slower"). | clock | **must know** |
| M2-5 | People roles: office worker, resident, hotel guest, visitor, staff (M2 needs at least office worker, resident, visitor). Per-person fields: role, home unit id, destination unit id, stress float 0-100, schedule values, state, per-person RNG stream. | people | **must know** |
| M2-6 | Schedule data from `people_schedules.json` (normal distribution with clamp; weekday vs rest-day tables; lunch share; late share; give-up). Capacities: Office Suite 8 workers, Apartment 3 residents. | people, schedule | **must know** |
| M2-7 | Movement constants: walk 60 cells per game min; stairs 1.0 min per floor, max 4; escalator 0.5, max 6; throughput limits; route cost = travel time + 2 x expected wait; stairs max respected. | people | **must know** |
| M2-8 | Stress model: waiting (free 1 min, then +2/min, +5/min after 3), long trip, crowding, nuisance, rent baseline, relief, rest, sleep, give-up at 100; bands 0-29/30-59/60-79/80+. Stress is per person; stress shown by colour plus icon. | stress | **must know** |
| M2-9 | Evaluation accumulators per facility: per-person daily peak stress, `intended` and `failed` trip counters, event-flagged exclusion; formulas `D`, `S`, `Q`, `E`; thresholds 60 / 35; `red_streak` and `final_warning` fields. Compute at 24:00 on the rest day (the order in 3.3). Also keep tower-wide peak-window wait samples (event-excluded) and the green and rated facility counts, which the Loop 4 Standing gates (Content, Wait) read. | evaluation | **must know** |
| M2-10 | Lease-up and move-out: daily 06:00 check, `p_move_in`, ramp days, vacating at second red. Needs unit occupancy state (vacant, leasing, occupied, vacated). | people, evaluation | **must know** |
| M2-11 | Connectivity test (path from lobby) at placement; "Not connected" tag; unreachable facility fails trips. | people | **must know** |
| M2-12 | Population definition and census (14:00 daily): residents + workers + guests + 4-day visitor mean. Distinct visitor counter per day. Store the four role counts per census (the Mix gate needs the largest role share). | people, evaluation | **must know** |
| M2-13 | Save fields: clock (day, quarter, year, minute), per-person state and RNG, accumulators (including the daily census values and wait samples of the current quarter), red_streak, pending rent level, tier `hold_count`, `landmark_count`, good-critic flag, undo stack not saved. Versioned. | save | **must know** |
| M2-14 | Rent level (low/normal/high) as a per-facility field with a pending value; baseline stress per level; demand multiplier. Effect delayed to next quarter. | stress, economy | **must know** (field only; UI later) |
| M2-15 | Settlement ordering (3.3): income, costs, overdraft, consequences, rent apply, autosave. Money model beyond rent, upkeep and visit income. | economy | later (M3 economy) |
| M2-16 | Lift costs, car capacity, dispatch modes per time block, lift editor, queue overlay. | lifts | later (M3), but wait-time hooks for stress are **must know** (M2-8 uses them) |
| M2-17 | Event rolls at 06:00 daily tick, response windows, power-cut stress exclusion flag. | clock, events | later (flag **must know**) |
| M2-18 | Quarterly tier check at settlement (Size, Standing, Build; 2-quarter hold), Landmark check (4-quarter streak), ceremony at the next 06:00, grants, critic scoring. | prestige | later (M3+) |
| M2-19 | Overdraft, final notice, emergency sale, foreclosure. | economy | later |
| M2-20 | Height cost slope and upkeep aging. | economy | later |
| M2-21 | Hotel guests, cleaning, pests, staff shifts, service lifts. | people | later (Tier II) |
| M2-22 | Auto-pause on report, auto-slow on events, day summary chip. | clock, UI | later |
| M2-23 | C-1 start funds change ($1M) and C-8 population definition: touch only data and the census, not M2 logic. | data | later (decision pending) |

**Tenant Wishes (adopted 2026-12-17, GDD 8b).** Wishes build **after** M2's stress model works; nothing here
blocks M2. These rows only name what M2 must expose so wishes do not force a rewrite.

| # | Change | Affects | Priority |
|---|---|---|---|
| M2-24 | Single entry point for stress changes by other systems: `apply_stress_delta(person, amount, source_tag)`, clamped 0-100, counted in the person's daily `peak` (M2-9) unless the event flag is set. Source tag lets the report attribute stress. | stress, evaluation | **must know** |
| M2-25 | Facility to occupants index (who is homed in facility `f`, with current stress), so "highest-stressed occupant" is a cheap query. | people | **must know** |
| M2-26 | Expose rolling average lift wait per floor route (the stress model already measures waits, M2-8/M2-16), and the per-person disliked-neighbour count, and a "facility of type X within N floors" query. | people, stress | **must know** (read-only accessors) |
| M2-27 | A separate wish RNG stream derived from the main seed, so adding wishes never changes M2 simulation results. | clock, determinism | **must know** (cheap; avoids reseeding replays) |
| M2-28 | Save: reserve a versioned `wishes` array (id, facility, person, days left) and wish RNG state. | save | later (save is versioned, can be added) |
| M2-29 | Wish roll on the existing 06:00 `day_started` signal and condition checks on `hour_changed`; pause wish lifetimes while the event flag (M2-17) is set. No new clock signal. | clock | later |
| M2-30 | `assets/data/tenant_wishes.json`; unlock at tier II award (M2-18); bubble icon, feed line, info-panel entry, jump-to. | data, tier, UI | later |
| M2-31 | Wish stress changes are not event-flagged and use the existing evaluation formulas unchanged (`D`, `S`, `Q`, `E`, thresholds 60 / 35). | evaluation | later (confirm only; no code change) |

---

## 7. Open design questions (for the director)

| ID | Question | Recommendation |
|---|---|---|
| OQ-1 | Population definition and density: should visitors count toward Population? The lot is 120 x 100 cells, about 10,000 usable metres after shafts, lobbies and services (derived from the old 15,000 target at 1.5 per metre). [DECIDED 2026-12-17 by Tsuda: add the Condo (8 occupants, tier 3) and lower the Landmark to 9,500, see quick-specs/population-capacity-options.md option C; the analysis below is the original 11,000 reasoning, kept as history.] The Landmark needed 11,000 people, about 1.1 per usable metre; an office floor gives about 0.9 (8 workers per 9 m), an apartment about 0.2 (3 per 14 m). The Mix gate makes it tighter: at 11,000 people no role may exceed 50 % (tier V cap), so at most 5,500 workers, which already take about 6,200 m of offices, leaving about 3,800 m that houses only about 800 residents. Most of the other half must be visitors and guests. | Count daily visitors (4-day mean) as proposed; raising Office capacity to 12 and Apartment to 4 helps but does not remove the need for visitors under the Mix cap. Needs a systems-designer density pass (Size 8,500 at tier V and 4,000 at IV need the same check). **Constraint (Tsuda's rule):** room widths are fixed per type and cannot be stretched, so capacity comes from per-type occupants (and from bigger or different room types, such as a Large office or Hotel Penthouse), never from width; density tuning moves `occupants` and the type mix, not footprints. |
| OQ-2 | Start funds $1M (C-1) or keep $2M? | $1M for early tension. |
| OQ-3 | The GDD does not say whether a tier can be lost (C-2 withdrawn). Ratchet (never lost) or allow demotion? | Ratchet (P3); working assumption in 4.3 and 4.8. |
| OQ-4 | Foreclosure as soft game over, or never a game over (only overdraft penalties)? | Soft game over with sandbox continuation, after 2 quarters of notice. |
| OQ-5 | Add Plant Room to the section 4 facility table (C-7)? | Yes, Tier III. |
| OQ-6 | Should the quarter report auto-pause by default? | Yes, option to turn off. |
| OQ-7 | Apartment re-let sale $0 (C-5) or reduced (for example 25 %)? | $0. |
| OQ-8 | Upkeep aging from Tier IV (C-6): confirm shape and numbers. | Keep, economy-designer to calibrate. |
| OQ-9 | Lift costs and car capacities (1.5): confirm with lead-programmer and economy-designer. | Accept as defaults. |
| OQ-10 | Sim step 30 game seconds at 10x (240 steps per real second): feasible for thousands of people in GDScript? | lead-programmer to profile in M2. If not, cap 10x or coarsen step to 60 game seconds. |
| OQ-11 | Weekend work share 0 %: is a completely empty office on the rest day desired, or 10 % weekend workers for variety? | 0 %; the empty rest day lets lifts serve shops. |
| OQ-12 | Year length and UI naming (4 quarters = 16 days): confirm. | Accept. |
| OQ-13 | Tier grants (one-off city payments) as a new mechanic: accept? | Accept; they act as the catch-up lever. |
| OQ-14 | GDD 5 Landmark wording gaps. (a) Does the 4-quarter hold cover population as well as Content, and can the streak start before tier V is earned? (b) Are Wait and Mix still checked for the Landmark? (c) Express lifts stop only at lobbies and sky lobbies (GDD 4), and sky lobbies sit on floors 15, 30, 45 and so on, so "Express Lift stop on the Sky Garden's floor" means the garden sits on a sky-lobby floor (60, 75, 90) or counts as an express stop. | (a) Both, streak may start earlier (assumed in 4.3 and 4.4). (b) No. (c) The Sky Garden counts as an express stop; confirm with the director. |
| OQ-15 | Measurement of the quarterly gates (4.3): Size as the mean of the quarter's four censuses, Content over rated facilities only, Wait over peak windows 07:00-09:30 and 16:30-18:30, Build checked at the award settlement only. | Accept as defaults; all are data knobs. |
