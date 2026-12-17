# Tier IV/V rooms: what the simulation thread still needs (2026-12-17)

Data done: `penthouse_critic` (tier 3) and `transit_hub` (tier 4) are in facilities.json; prestige_tiers.json already named them.
Tests: tests/unit/tower/tier45_rooms_test.gd. The office bot builds both through the generic next-tier build list; no bot change was needed.

src work outstanding:
1. Critic visit event: schedule, travel/stress score, review card, "good review on record". Only `critic_ready(uid)` exists; until then the tier IV gate is met by placing `penthouse_critic`. The gate must read the review record.
2. Reachability: add `transit_hub` to the reachable list in `Simulation._build_met_map` (~lines 677 and 681), as for clinic and recycling.
3. Underground rule: `floors` has only ground/above/any. GDD says Transit Hub is underground; needs `below` in tower_model and build_card. `any` for now.
4. UI mappings: `Hud.GLOSSY_NAMES` (hud.gd ~63) and glossy icon PNGs (`ui_btn_build_<id>_normal_64.png` etc.) for both ids; audio map at main.gd ~513. tests/unit/tower/hud_glossy_icons_test.gd currently FAILS (4 assertions) until these exist. Needs art assets too.
5. Transit multiplier: `transit_hub` shares the Car Park `park_ref` curve; a separate multiplier is later.
6. Landmark check: confirm the Landmark conditions and Sky Garden gating do not assume the old room set; the content_types list in prestige_tiers.json omits `penthouse_critic` (decide whether it counts toward Content).
