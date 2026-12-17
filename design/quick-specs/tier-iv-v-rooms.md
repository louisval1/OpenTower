# Quick Spec: Tier IV and V build-gate rooms (2026-12-17, Tsuda decision)

Sources: GDD 4 (Transit Hub 30 m x 3, tier IV), GDD 5 and core-loops 4.3 (gates), `Simulation._build_met_map`
(a gate is met by any placed facility whose `def_id` equals the gate id).

## Decision: distinct room ids (data-only)

`penthouse_critic` is a **distinct room**, not a flag on `hotel_penthouse`. The gate map matches on id, so a
flag would need a src change; a new id needs none. It plays like `hotel_penthouse` (role guest, same
clean/vacant rules) at higher price and upkeep. `transit_hub` reuses the Car Park visitor keys.

**Unlock tier.** `penthouse_critic` is tier 3, NOT 4: a tier-4 room cannot be built before tier IV is awarded,
which deadlocks the gate (same reasoning as the Condo). `transit_hub` is tier 4: it gates V, so IV comes first.
Underground: `floors` supports only ground/above/any, so `transit_hub` uses `any` for now.

## JSON (append to `facilities.json`)

```json
{"id": "penthouse_critic", "name": "Critic Suite", "kind": "facility", "tab": "hotel", "tier": 3, "width": 12, "floors_tall": 1, "cost": 60000, "floors": "above", "color": "#D4AF37", "sim": {"role": "guest", "occupants": 2, "price_per_night": 4500, "clean_minutes": 60, "upkeep_per_quarter": 900}},
{"id": "transit_hub", "name": "Transit Hub", "kind": "facility", "tab": "visitors", "tier": 4, "width": 30, "floors_tall": 3, "cost": 250000, "floors": "any", "color": "#3E8E9B", "sim": {"group": "transit_hub", "spaces": 120, "fee_per_visit": 8, "upkeep_per_quarter": 6000}}
```

Rationale: Critic Suite costs about 2.1x the Penthouse (28,000) for 1.5x the nightly price. Transit Hub has 2x the
Car Park's spaces (60) at 6x its cost (40,000); fee 8 undercuts the 12 car fee (commuters, not drivers).
Colors checked unused. Both are tuning placeholders.

## Sim behaviour: exists today vs needs src

| Behaviour | Today | Needs src |
|---|---|---|
| Build gate met by id (`penthouse_critic`, `transit_hub`) | Yes (`_build_met_map`; row.build lists the ids) | No. `prestige_tiers.json` build lists must name the new ids (data) |
| Guest role, occupancy, cleaning, price, upkeep | Yes, generic from `sim` keys | No |
| `transit_hub` raises visitors | Yes if it acts like a Car Park: `spaces`/`fee_per_visit` feed `_park_mult` (reachable from street) | No, but it shares the Car Park bonus curve (`park_ref`); a separate transit multiplier is a later src item |
| Reachability check for the hub | Not in `_build_met_map` (only clinic, recycling) | Small: add `transit_hub` to the reachable list (lines 677 and 681) |
| `critic_ready(uid)` hook (clean and vacant) | Yes | No |
| Critic visit event: schedule, travel and stress score R, review card, "good review on record" | **No** (only the hook exists) | Yes, core-loops 4.3 / M6. Until it exists, the gate is met by placement alone |
| Tier-IV gate needs a *good* review | No | Yes, same item: gate must read the review record |
| Underground placement (`floors: "below"`) | No (ground/above/any) | Yes, tower_model and build_card |
| Icon and audio mapping for new ids | No (`hud.gd:63` map, `main.gd:513`) | Small, UI |

## Also update
GDD 4 row stays correct; add `penthouse_critic` to the tier III unlock list in core-loops 4.3 and GDD 5 text
("Penthouse" means Critic Suite).
