# OpenTower — Game Design Document (draft v0.1)

> **Source of truth.** Edit this file first whenever a decision changes, then the code.
> Status of each section: `draft` (Claude proposal), `approved` (director signed off).

## 1. Overview — draft

Tower-building management sim. See [game-brief.md](game-brief.md) for the one-page pitch and pillars.

## 2. Perspective and camera — pending

**[Pending director choice: 2D side view or 2.5D.]** Either way the tower is shown as a
cross-section: floors stack vertically, units sit side by side on a floor, and the player can
see people moving inside. Grid: 1 cell = 1 m wide, 1 floor = 4 m tall (logic is 2D either way).

## 3. Core loop — draft

Plan floors and units → connect with stairs and lifts → simulate people → earn rent and sales →
fix problems → grow. Real time with pause and 3 speeds.

## 4. Building — draft

- The lot is a fixed width (first map: 40 cells). Floors are built bottom-up; the lobby is floor 0.
- A floor is built as an empty slab, then filled with **units** of fixed widths.
- **Units (first set):** Flat (home, 1 household), Office, Shop, Café, Cleaning room, Plant room.
- **Connectors:** Stairs (cheap, slow, short trips) and Lift shafts (expensive, fast, capacity-limited).
- Removal refunds part of the cost. Invalid placement shows the reason.

## 5. People — draft

- Each person has a home or workplace in the tower (or is a visitor), a daily schedule and needs.
- Trips are planned as path segments over floors: walk, stairs, wait for lift, ride.
- Stress rises with long waits and long trips; high stress lowers satisfaction and rent paid,
  and eventually makes tenants leave.

## 6. Lifts — draft

- A shaft spans a range of floors; cars have capacity and speed.
- The player sets which floors a shaft stops at (zoning) and the number of cars.
- Simple, transparent dispatch rules (nearest car moving the right way); the player
  solves congestion through layout and zoning, not by tuning an algorithm.

## 7. Neighbour effects — draft

Each unit type emits and is sensitive to: noise, smell, footfall and dirt, in its cell
neighbourhood and the floors directly above and below. Overlays show each one.

## 8. Economy — draft

- Money from rent (daily, homes and offices) and sales (shops, cafés, per visit).
- Costs: construction, upkeep per unit, lift running costs.
- Tower **rating** grows with population and average satisfaction and unlocks new unit types.

## 9. UI — draft

Build toolbar, time controls, money and date, problem feed, overlays (stress, noise, footfall,
lift queues), and an info panel for the selected unit or person. HUD panels live in dock
containers; layout tested at 1280x720 and 1024x600.

## 10. Art direction — pending

Waits on the perspective choice and the setting. Will hold: palette with hex values, scale,
polygon or sprite budget, and the readability rules Codex follows (see AGENTS.md).

## 11. Audio — later

## 12. Save and settings — draft

Versioned JSON save of the tower, people and time; settings for audio, video and keys.

## 13. Out of scope for now

Disasters, multiplayer, multiple towers, modding.
