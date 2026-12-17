# Genre research: SimTower (1994) as the reference tower sim

Purpose: understand the loops, systems and interface of the classic tower sim the director grew up
with, so OpenTower can **play like it** while being **its own game**. Mechanics and genre
conventions are fair to reuse; the name, characters, art, music, exact UI layout and look are not.
Researched 2026-12-17.

## What the original does (summary)

**Core loop.** Start on an empty lot with a lobby. Build floors and facilities, connect them with
stairs, escalators and elevators, collect income each quarter, and grow population to climb a
star rating that unlocks new facility types. Elevator traffic is the heart of the game: it was
built around an elevator simulation.

**Facilities by tier** (star level that unlocks them):
- 1★: offices (steady income), condos (one-off sale), fast food, lobby, stairs, escalators, standard elevators.
- 2★: hotel rooms (single, twin, suite), housekeeping, security, service elevator.
- 3★: restaurants, retail shops, party hall, cinema, express elevators, medical centre, parking, recycling.
- 4★: metro station (underground).
- 5★: a landmark at the very top that triggers the final "Tower" status.

**Rating gates** combine population thresholds (roughly 300 → 1,000 → 5,000 → 10,000 → 15,000)
with required facilities (security, medical, recycling, a hotel suite, a good VIP visit, a metro).

**People and stress.** Tenants and visitors follow daily schedules (weekdays vs weekends, rush
hours, lunch). Waiting and long trips raise stress, shown by colour on each person; facilities get
an evaluation colour per quarter; badly rated tenants move out. Stairs only work for a few floors.

**Neighbour rules.** Offices dislike commerce nearby; homes and hotels dislike commerce and offices;
some facilities need a gap from others. Stack order and noise matter.

**Elevators.** Standard shafts span a limited number of floors (about 30); express shafts span the
whole tower and stop only at lobbies and sky lobbies every 15 floors. Players set the number of cars,
which floors each car serves, waiting time at a floor, and behaviour per time of day (weekday rush,
weekend).

**Money and time.** Time moves in days grouped into quarters and years; rent and sales come in
per quarter; construction and upkeep cost money. Building underground is possible (parking, metro).

**Events.** Fires (security or a costly fire brigade), bomb threats (pay a ransom or search),
pests in uncleaned hotel rooms, VIP visits that need a clean suite and a short trip, a cosmetic
end-of-year flyover.

**Interface.** A floating tool palette (inspect, bulldoze, each facility and transport), a status
bar with date, time, funds, population and stars, a mini-map / overview window, inspection windows
for facilities and elevators (car count, stops, schedules), finance and population reports, and
game speed controls. Little documentation; many rules were discovered by play.

## What OpenTower takes (mechanics)

Vertical build on a lot with underground floors; lobbies and sky lobbies; stairs, escalators,
standard, service and express lifts with per-floor stops and time-of-day schedules; offices,
homes, hotel rooms, food and retail, entertainment, services; tiered rating unlocks gated by
population plus required services; daily schedules with weekdays and weekends; stress per person
and evaluation per unit; neighbour likes and dislikes; quarterly finances; events (fire, pests,
security scare, VIP); a crowning landmark as the long-term goal.

## What OpenTower changes (identity)

- Own name, facility names, rating name, landmark and events (see GDD §4 and §8).
- Own art direction (GDD §10) and own UI layout: docked panels and a bottom build bar, not a
  floating palette clone; modern readability (overlays, problem feed, tooltips, pause any time).
- Own numbers (costs, sizes, thresholds) tuned for shorter sessions; the original was criticised
  for long waits to save money.
- Quality-of-life the original lacked: clear rules shown in-game, undo for placement, rate
  multipliers, overlays for stress, noise and lift queues.

## Sources

- [SimTower (Wikipedia)](https://en.wikipedia.org/wiki/SimTower)
- [SimTower reference tables (Scott Louvau)](https://scottlouvau-github-io.pages.dev/gaming/2021/03/13/simtower-reference)
- [Return to SimTower (Scott Louvau)](https://scottlouvau-github-io.pages.dev/gaming/2021/03/12/return-to-simtower)
- [The Tower (StrategyWiki)](https://strategywiki.org/wiki/The_Tower)
