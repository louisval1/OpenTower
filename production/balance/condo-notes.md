# Condo (option C) notes

Source: design/quick-specs/population-capacity-options.md, option C, approved by Tsuda.

## Data changes
- `assets/data/facilities.json`: new `condo` (tier 3, living, resident, width 8, 1 floor, 8 occupants, cost 32000,
  sale_price 45000, upkeep 450/quarter, floors "above", color #7A8F5C), placed after `apartment`.
- `assets/data/prestige_tiers.json`: new top-level `landmark_population: 9500` (was 11,000 in the GDD).

## For the sim owner (src not edited)
- `src/sim/prestige_config.gd` does not read `landmark_population`. The loader ignores unknown keys, so the key is
  safe but inert until a Landmark check reads it.
- `content_types` in prestige_tiers.json now lists `condo` (done), so condos count in the content rating
  (simulation.gd ~459, ~625). Covered by `test_condo_is_a_content_type_for_the_content_gate`.
- Open from the spec: does Landmark hold the tier V mix gate; re-run tests/perf/sim_bench.gd with condos and 12 shafts.

## Art requests
- AR-xxx (number to be assigned by art): condo room sprites (vacant/occupied layers, 8-cell width) for
  `FACILITY_SPRITES` in tower_view.gd, plus a glossy build icon `ui_btn_build_condo_*_64.png` and a `GLOSSY_NAMES`
  entry in hud.gd, and a room_variants.json entry.
- Fallback today: the tower view draws the flat `color` rectangle for ids without sprites, and the build bar's
  `_icon()` returns null when no icon file exists. No test or build failure depends on the art.
- room_variants.json was not edited: no test requires an entry.
