# OpenTower — Game Brief (draft v0.1, for director review)

> **Source of truth is [GDD.md](GDD.md).** This brief is the one-page summary; when they disagree, the GDD wins.

## One line

Build a skyscraper floor by floor, keep thousands of people moving through it, and raise it from an empty lot to a city Landmark.

Inspired by the classic tower sims the director grew up with: it plays like them (lobbies, offices,
hotels, lifts, stress, tiered unlocks, a crowning landmark), with its own name, facilities, art and UI.
Research notes: [reference/genre-research-simtower.md](reference/genre-research-simtower.md).

## Genre and platform

- Tower-building management sim, single player, real-time with pause.
- Godot 4.8, GDScript. Web based (Godot Web export); no Windows or other desktop client for now.
- Perspective: 2D side-view cross-section (director, 2026-12-17).

## The fantasy

You are the tower's builder and manager. You start with an empty lot and a lobby. Every floor you
add is a promise: homes for residents, shops and offices that pay rent, and services that keep it
all running. The real puzzle is vertical: everyone has to get where they are going, and lifts,
stairs and floor layout decide whether the tower hums or jams.

## Core loop (one minute to one hour)

1. **Plan**: add a floor, divide it into units (homes, shops, offices, services).
2. **Connect**: place stairs and lift shafts; set lift zones and stops.
3. **Watch**: residents and visitors arrive, commute, shop, complain.
4. **Earn**: rent and sales pay for the next floor.
5. **Fix**: read the problems (queues, noise, dirt, empty units) and rearrange.

## What makes it ours (pillars, proposed)

1. **Movement is the game.** Every person is simulated with a schedule and a destination;
   lift and stair logistics are the main skill, readable at a glance.
2. **A tower with neighbours.** Units affect the ones next to, above and below them
   (noise, smell, footfall, view), so the stack order matters.
3. **Calm, readable, fair.** Pause any time, clear overlays for every problem, no
   twitch pressure; failure is a slow drift you can always see coming.

## Not this game (scope fences)

- No combat, no disasters as a main mechanic (maybe later as optional events).
- No multiplayer.
- Not a copy: own names, art, music and UI layout; mechanics follow genre conventions.

## Audience

Players who enjoy cozy-to-mid-depth management sims and logistics puzzles, in sessions of 20 to 60 minutes.

## Open questions for the director

- Setting: modern city (current draft), or something else?
- Win state: Landmark status at 15,000 people (draft), plus a sandbox mode with unlimited funds.
