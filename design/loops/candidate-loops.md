# OpenTower candidate loops (5 additional)

**ADOPTED (2026-12-17, Tsuda): Loop 1, Tenant Wishes.** The adopted, detailed rules live in GDD section 8b
(`design/GDD.md`); the text of loop 1 below is the original proposal and is superseded where they differ (for
example dismissing now costs stress). Loops 2 to 5 remain undecided.

Status: proposal, draft for director decision. Nothing here is approved except loop 1 (above). Written 2026-12-17.

Existing loops in GDD v0.2 that these must NOT duplicate: lifts (section 7), stress (section 6),
quarterly evaluation (sections 3 and 6), prestige tiers (section 5), events (section 10), cleaning (section 8).

## Honesty note on sources

The WebSearch tool in this session returned result lists (titles and URLs) only. No page text was
fetched or read. Every URL below was seen in a search result list, but the mechanic descriptions come from
my background knowledge of the games, not from reading those pages. Each precedent carries a confidence
tag: **High** (core, widely documented mechanic), **Medium** (I am confident of the idea, less of the exact
detail), **Unverified** (say so, check before relying). Before any of these goes into a GDD, someone should
open the linked page and confirm the specific claim.

Milestone 2 ("people and time") is not defined in GDD v0.2. I assumed it covers people simulation
(schedules, stress, roles) and the day/quarter clock. Please correct this if M2 means something else.

## Summary table

| # | Name | Pitch | Size | M2 impact |
|---|---|---|---|---|
| 1 | Tenant Wishes | Tenants post small, concrete asks; granting them pays and calms | M | Yes, needs people data |
| 2 | Commissions | Dated contracts with a reward and a penalty | M | Light, needs the clock |
| 3 | Staff Academy | Staff have skill levels you train, with a wage trade-off | M | Yes, people model |
| 4 | Innovation Lab | Spend funds and time to unlock facility upgrades | L | No, after M2 |
| 5 | Marketing Drive | Pay to push demand toward a kind of tenant | S | Light, needs the clock |

---

## 1. Tenant Wishes

**Pitch.** Individual tenants occasionally ask for one specific thing, and a granted wish earns goodwill and cash.

**How it works in OpenTower**
- Each facility with residents or workers can post at most one open wish at a time. A wish is drawn from a
  short data table: "a Snack Bar within 5 floors", "lift wait under 30 s on my floor", "a quieter neighbour",
  "a cleaner corridor", "move me to a higher floor".
- The wish shows as a small speech-bubble icon on the facility (icon plus shape, never colour alone, per GDD
  section 12) and as a line in the left-dock problem feed (GDD section 11), with jump-to.
- Player decision: grant it (build, rearrange, retune a lift), ignore it, or dismiss it. Dismissing costs
  nothing but clears the bubble for a day.
- Numbers (starting values, all tunable in `assets/data/`): wish spawn chance 10 % per facility per day,
  wish lifetime 2 days; granted = +15 stress relief on that tenant and a one-off tip of 1 % of quarterly rent;
  expired wish = +5 stress. Hard cap: a tower never shows more than 5 open wishes, to protect readability.
- Failure state: soft only. Ignored wishes add small stress, which feeds the existing evaluation. No new
  game-over.
- Tier hook: wishes unlock at tier II so the first 300 people are not buried in asks.

**Connections to existing loops.** Stress: grants and expiries move stress. Evaluation: wishes are an early
warning for red facilities. Lifts: queue wishes point at lift problems. Prestige: none directly. Events and
cleaning: a "dirty room" wish can reuse the cleaning state.

**Cost and risk: M.** A data table, a bubble UI, and a wish-check against facility state. Main risk is
information overload and a "whack-a-mole" feel. Mitigation: the cap, expiry, and no hard penalty.

**Milestone 2.** Yes. It needs per-person or per-facility stress and a day clock to exist first. Build after
the stress model works.

**Precedent**
- **Project Highrise** (SomaSim, 2016): tenants make requests and have needs that the player meets by placing
  or moving nearby facilities; satisfaction affects retention and rent. Confidence: Medium (idea certain, exact
  request types not checked).
  https://EN.wikipedia.com/wiki/Project_Highrise (seen in search results, not fetched)
- **Tiny Tower** (NimbleBit, 2011): residents ("Bitizens") have a "dream job"; placing them there makes them
  happier and more productive, and VIP visitors bring requests for items. Confidence: Medium.
  https://en.wikipedia.org/wiki/Tiny_Tower (seen in search results, not fetched)
- **Yoot Tower** (1998): tenants and visitors with moods and wants; I could not verify specifics. Confidence:
  Unverified. https://en.wikipedia.org/wiki/Yoot_Tower (seen, not fetched)

---

## 2. Commissions

**Pitch.** Outside parties offer dated contracts ("house 40 workers by day 12") with a reward and a penalty.

**How it works in OpenTower**
- A board in the right dock or a Tower report tab shows 1 to 3 offered commissions. The player may accept at
  most 2 at once. Offers refresh each quarter (GDD section 3: 4 days).
- Each commission is a goal from a small set: reach population X, fill N office suites, host a
  hotel-booking count, keep average lift wait under T for a quarter, build a named facility.
- Numbers: deadline 1 to 3 quarters; reward 5 to 15 % of current quarterly income (scales so it never becomes
  trivial or huge); failure penalty half the reward, as a fee, never a loss of tenants or buildings.
- Player decision: accept or decline, and which to chase. Because goals pull in different directions
  (more offices raises lift load), choosing is a real trade-off.
- Feedback: a progress bar on the commission card, a notice 1 day before the deadline, and a result entry in
  the Events log (GDD section 11).
- Failure state: money penalty and a lost opportunity only. Declining is always free.
- Tier hook: commissions scale with Prestige tier; tier V offers a "Landmark patron" commission that
  funds part of the Sky Garden.

**Connections.** Prestige: commissions give a guided path between tier thresholds (GDD section 5), reducing
the original game's "long waits to save money" criticism noted in the genre research. Evaluation: lift-wait
and stress commissions read the evaluation numbers. Events: commissions can reuse the Events log. Lifts and
stress: measured by commission goals.

**Cost and risk: M.** Goal definitions, progress tracking, save data. Risk: a rewarded-goals list can feel
like a checklist and push players away from their own tower plans. Mitigation: optional, few at a time,
rewards modest.

**Milestone 2.** Light. It needs only the date clock and population count, so it can be scheduled alongside
M2 or just after.

**Precedent**
- **RollerCoaster Tycoon** (Chris Sawyer, 1999): each scenario is a goal with a deadline (guests, park rating,
  park value by a date), with failure if missed. Confidence: High.
  https://rct.fandom.com/wiki/General_Scenario_Guide (seen, not fetched)
- **Project Highrise**: contract-style offers with rewards, as I recall. Confidence: Medium.
  https://EN.wikipedia.com/wiki/Project_Highrise (seen, not fetched)
- **Two Point Hospital** (2018): stars per hospital come from goals (cure counts, reputation, cash).
  Confidence: Medium.
  https://www.gamepressure.com/two-point-hospital/reputation/zbb40e (seen, not fetched)

---

## 3. Staff Academy

**Pitch.** Staff have skill levels you train over time, trading wages against how well they do their jobs.

**How it works in OpenTower**
- Staff are the GDD's cleaners, security and service-lift operators. Each staff member has a skill level 1 to 3
  and a wage that rises with skill.
- A new facility, the **Academy Room** (tier II or III, 14 m wide), trains staff. While a person trains, they
  are off their post for a set time, so the player must plan coverage.
- Effects (tunable): Cleaning Crew level 2 cleans a room 30 % faster; Security Post level 2 raises fire
  response chance (GDD section 10) by 20 points; level 3 adds a small calm effect on stress in the same
  floor range.
- Numbers: training takes 1 day per level; wage rises 25 % per level; the Academy has 2 seats. Wages are part
  of quarterly upkeep (GDD section 9).
- Decision: how many to train, when (during the night block is safest), and whether a higher wage bill pays
  for itself by reducing fires, pests, and queues.
- Failure state: understaffed floors during training; a wage bill the income cannot cover leads to the existing
  cash squeeze, not a new game over.

**Connections.** Cleaning: this makes the cleaning loop deeper without replacing it. Events: skill changes
fire and pest outcomes. Stress: level 3 effect. Economy: wages as a sink. Prestige: Security Post is already a
tier III requirement; the Academy gives it a use beyond a checkbox.

**Cost and risk: M.** Per-staff data, a training state, wage accounting, an assignment UI. Risk: micromanagement
at 100 floors. Mitigation: train by role ("train all cleaners") rather than per person.

**Milestone 2.** Yes. It is a people system and needs the schedule and day/night blocks from M2.

**Precedent**
- **Theme Hospital** (Bullfrog, 1997): doctors and other staff have skill levels, and a training room raises
  them for better results and a higher wage. Confidence: High for the skill levels and training room;
  Medium for exact numbers.
  https://www.uhs-hints.com/uhsweb/hints/hospital/863 (seen, not fetched)
- **Two Point Hospital**: staff have skill levels and traits, can be trained for skills via a training room,
  and ask for pay rises. Confidence: High.
  https://segmentnext.com/2018/09/04/two-point-hospital-staff-guide (seen, not fetched)

---

## 4. Innovation Lab

**Pitch.** Spend funds and time in a lab to unlock facility upgrades, side-by-side with tier unlocks.

**How it works in OpenTower**
- A **Lab** facility (tier III) runs one project at a time. Projects unlock upgraded variants and options that
  are NOT tier-locked: for example a faster lift motor (shorter travel time), a soundproofed apartment (cuts
  neighbour-noise stress), a recycling upgrade (slower upkeep growth).
- Numbers (placeholder): 6 to 12 projects; each costs $50,000 to $400,000 and 1 to 4 quarters; the lab has a
  research-rate setting (low, normal, fast) that trades funding for speed.
- Decision: which project next; fund it fast or slow. This gives a second progression axis next to Prestige,
  so a player stuck below a population threshold can still grow stronger.
- Feedback: a progress bar in the Tower report, a pop-up when finished, and the new option appears in the
  build bar with a "researched" badge.
- Failure state: money spent with no fallback; no research is ever lost, but the lab needs upkeep.

**Connections.** Prestige: runs in parallel, and a late project can be a tier IV or V requirement if desired.
Lifts and stress: research can improve lift and noise numbers, giving a second way to fix problems.
Economy: a large, optional money sink.

**Cost and risk: L.** It touches many systems (each researched upgrade needs its own effect, data and art),
and it risks undermining the clarity of the Prestige unlocks. Mitigation: start with 4 projects and make
each change exactly one number.

**Milestone 2.** No. It should wait until the base facilities and Prestige tiers are stable.

**Precedent**
- **Theme Park** (Bullfrog, 1994): a research department funds development of new rides and shop items, and
  you decide how much to pour into it. Confidence: High.
  https://en.wikipedia.org/wiki/Theme_Park_(video_game) (seen, not fetched)
- **Theme Hospital**: a research department develops new machines and treatments. Confidence: High.
  https://wikipedia.com/wiki/CorsixTH (seen, not fetched; it is the CorsixTH page, a Theme Hospital reimplementation)
- **Prison Architect** (Introversion, 2015): programs and a bureaucracy tree unlock options over time.
  Confidence: Medium. https://en.wikipedia.com/wiki/Prison_Architect (seen, not fetched)

---

## 5. Marketing Drive

**Pitch.** Pay for a campaign that steers who wants to come to the tower, then live with the traffic it brings.

**How it works in OpenTower**
- A Marketing window offers campaigns: **Office Hunt** (more office-tenant enquiries), **Weekend Crowd**
  (more shop and cinema visitors), **Hotel Promo** (more hotel bookings), **Residents' Fair** (more apartment buyers).
- Numbers: each campaign costs about 2 % of current funds (floor $10,000) and lasts 1 quarter; demand for the
  chosen group rises by 25 %; only 1 campaign runs at a time; there is a 1-quarter cooldown.
- Decision and tension: more people only pays off if the lifts can carry them. A campaign launched into a
  lift-starved tower raises stress and can push facilities toward red.
- Feedback: a demand meter per tenant type in the Tower report, plus a visible rise in visitors at the lobby.
- Failure state: money spent on demand the tower cannot absorb. There is no hard failure.

**Connections.** Lifts and stress: the campaign is a deliberate stress test the player schedules. Prestige:
an easy way to push population over a tier threshold when the tower is ready. Economy: a controlled sink with
return. Events: none required.

**Cost and risk: S.** One window, a demand multiplier, a timer. Risk: players may always run Office Hunt.
Mitigation: demand multipliers decay, so the same campaign twice in a row pays less (diminishing returns).

**Milestone 2.** Light; it needs the quarter clock and a demand parameter on the spawner.

**Precedent**
- **RollerCoaster Tycoon**: marketing campaigns (free entry vouchers, ride and park advertising, food
  promotion) for a fixed time at a cost, to raise guest numbers. Confidence: High.
  https://rct.fandom.com/wiki/General_Scenario_Guide (seen, not fetched; the guide is about scenarios, so the
  marketing detail itself is from my knowledge, not from that page)
- **Two Point Hospital**: hospital reputation drives patient inflow. Confidence: Medium.
  https://www.gamepressure.com/two-point-hospital/reputation/zbb40e (seen, not fetched)

---

## Considered, not chosen

- **Tower policies per district** (Cities: Skylines). Precedent seen at
  https://forum.paradoxplaza.com/forum/developer-diary/cities-skylines-dev-diary-8-districts-and-policies.831059/
  (not fetched). Too close to the rent-level setting already in GDD section 9, and a tower has no districts.
  Could return as "per-floor-block policies" later.
- **Building upgrades and renovation** (Kairosoft; see https://kairosoft.wiki.gg/wiki/Hot_Springs_Story, seen,
  not fetched). Overlaps with Innovation Lab upgrades; could instead become a simple "refit" tool.
- **Time-limited seasons.** Mostly cosmetic in the GDD already (year-end fireworks).

## Suggested order and open questions for the director

1. Recommended build order: Marketing Drive (S), Commissions, Tenant Wishes and Staff Academy (both after the
   M2 people model), Innovation Lab last.
2. Do you want a second progression axis (Innovation Lab) at all, or should Prestige stay the single ladder?
3. Is M2 as I assumed it (people and time)?
4. Are optional goals (Commissions) welcome, or does the sandbox philosophy prefer none?
5. Which precedents should be verified by opening the pages before we commit numbers?

All numbers above are starting placeholders for `assets/data/`, not tuned values.

---

## Verification pass (2026-12-17)

The pages above were fetched afterwards and checked against the claims. Results:

- **Tiny Tower** (Wikipedia): confirmed. Residents have a dream job (placing them in it pays a reward), VIP
  visitors arrive by lift with special abilities, and the game issues find-this-person requests for rewards.
- **Theme Park** (Wikipedia): confirmed for research (player funds topics that unlock items and improve staff
  and rides) and for staff roles and wage negotiation. Marketing and staff training are NOT on that page.
- **Two Point Hospital** (SegmentNext staff guide): confirmed for the Training Room (trainees leave their post
  while on a course, desk count limits parallel training, skills have up to five levels). Wages not covered.
- **RollerCoaster Tycoon** (fandom scenario guide): confirmed that scenarios carry objectives with dated
  deadlines and that advertising campaigns bring guests but take time to show. Campaign numbers not checked.
- **Project Highrise** (Wikipedia): only confirms tenants must be kept satisfied with services and utilities.
  Specific tenant requests and contracts are NOT confirmed there; treat as Medium until a better source is read.
- **Yoot Tower** (Wikipedia): confirms the tower-building premise and billboard ad income only. No mood or
  request mechanic found. Treat any Yoot Tower claim above as unsupported.

Net: loops 3 (Staff Academy), 4 (Innovation Lab) and the dated-objective half of 2 (Commissions) have solid
precedent; 1 (Tenant Wishes) rests on Tiny Tower; 5 (Marketing Drive) rests on RollerCoaster Tycoon.

---

## Decisions (2026-12-17)

- Loop 1 Tenant Wishes: ADOPTED (GDD section 8b).
- Loops 2 Commissions, 3 Staff Academy, 4 Innovation Lab, 5 Marketing Drive: SKIPPED (reported by the project coordinator as the director's card answer). Kept here for reference only; not part of the design.
