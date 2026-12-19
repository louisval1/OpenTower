# Playtest 7 native QA (round 7)

Worktree /tmp/wt-r7 (origin/main 2813b03, Godot 4.8, lavapipe 1280x720, xvfb). Driver /tmp/p7/p7.gd (outside the repo: pauses, steps minutes, saves viewport frames) with the repo flags, e.g. `--evidence-shopdetails --evidence-type=cinema --evidence-variant=N`. No gameplay code changed. Evidence: production/qa/evidence/playtest7/.

| # | Item | Status | Notes |
|---|------|--------|-------|
| 1 | Cinema audience on new upstairs anchors (PR 240) | PARTIAL: v0 PASS, v1 PASS (both facings), v2 upstairs NOT VERIFIED | See below. |
| 2 | Shop details: boutique, bistro v2 and v6, clerks with a visitor | PARTIAL: bistro v2 PASS, bistro v6 PASS, boutique NOT VERIFIED | See below. |
| 3 | Transit hub and sky garden with people seated | NOT VERIFIED | No visitor is ever drawn in either room in the evidence harnesses. |
| 4 | Wide-room night glow | PASS (event hall 24 wide occupied; clinic idle) | See below. |
| 5 | Cinema in the evidence camera (PR 241) | PASS | `--evidence-shopdetails --evidence-type=cinema --evidence-variant=N` frames the whole 30x2 room with no flags: cinema-v1-evidence-camera-wide.png (zoom 0.5x, full auditorium, balcony and foyer, HUD clear of it). |

## 1. Cinema seating detail

- v0 (deck, facing -1): cinema-v0-left-facing-deck.png. Four visitors on the upstairs deck, hips at the cushion height of the front row, feet over the slab edge, facing left (toward the screen). PASS.
- v1 right-facing group (balcony, left end): cinema-v1-right-facing-balcony.png. Seated on the cushion, facing right. PASS.
- v1 left-facing group (balcony, right end): cinema-v1-left-facing-balcony.png. Three visitors, hips on the cushions, facing left. PASS.
- v2 (tiers, facing right): cinema-v2-right-facing-lobby-chairs.png shows four visitors seated on the lobby chairs (cinema_lobby), hips on the seats. The upstairs tier1/tier2/tier3 anchors were never used: cinema-v2-upstairs-empty-11-samples.png (11 captures over 8 simulated days, 20:50-22:00 and 12:40-20:55, population 4 in the harness tower). NOT VERIFIED for tier seats; only 4 visitors exist, so whether tier seats are ever chosen is unknown. Hint: seat choice in src/people (seat assignment) and `seat_anchors`/`seat_kind` in assets/data/room_variants.json (cinema v2); needs a probe with more visitors or a forced seat.
- Minor, all variants: seated figures are drawn in front of the balcony railing (rail passes behind torso). Reads fine, not filed.

## 2. Shop details and clerks with a visitor

- Bistro v2 (`--evidence-visit-shops --evidence-bistro-variant=2 --evidence-bistro-ease --evidence-bistro-extra=6`, 12:56): bistro-v2-clerks-visitor.png. Two clerks in teal aprons standing on the floor, one visitor seated on a chair at the right table, hips on the seat, nothing floating. PASS.
- Bistro v6 (same flags, variant 6, 15:02): bistro-v6-clerks-visitor.png. Two clerks standing in front of the window counter, one visitor seated at the right-hand table, hips on a chair seat, feet on the floor. PASS.
- Boutique: NOT VERIFIED. The harnesses do not place a boutique (see BUG-H2), so no boutique clerk or boutique visitor could be framed. `--evidence-shopdetails --evidence-type=boutique` (pages 0 and 1) does place them, but with population 0 at 21:00-21:30 there is no clerk or visitor, only the empty rooms. Evidence: boutique-not-placed-shop-staff-close.png (06:00 to 19:00 sweep frame, floor 1 holds only the bistro).

## Defects

BUG-H2 (evidence tooling, S3): `--evidence-visit-shops` and `--evidence-shop-staff-close` still silently drop the boutique and snack bar on main 2813b03 (PR 239 fixed only the shopdetails builder). Log of `--evidence-visit-shops` shows only the bistro placed; the `--evidence-shop-staff-close` run ends at Day 6 06:00 without ever meeting its stop condition (3 clerks, a visitor in bistro and boutique). Cause (inferred from the code, not confirmed by a placement result): boutique at x_lo+22 / x_lo+10, and bistro width 20 plus boutique at x_lo+20 (50..61), collide with the utility shaft at x_lo+20..21 or the stairs at x_lo+26 and x_lo+46. Hints: src/main.gd `--evidence-visit-shops` (about line 510-525) and `--evidence-shop-staff-close` (about line 651-670); place right of the shaft as `_evidence_shopdetails_x` does.

## 3. Transit hub and sky garden seating

NOT VERIFIED. `--evidence-critic-transit` (hub, population 0 at 08:30, 09:00, 12:30, 17:30, 18:00: transit-hub-no-people.png) and `--evidence-skygarden` (population 32, driver forced variant 2 on both gardens, 15 captures 10:00-19:30 and 12:00-15:50: sky-garden-v2-no-people.png) never show a person in either room, so seat anchors (variant 2: hub 6 benches, garden 5 benches) were not exercised. Note the harness driver set `variant = 2` itself (outside the repo); the stock builders do not choose a seat-bearing variant. `--evidence-shopdetails --evidence-type=transit_hub|sky_garden --evidence-variant=2` cannot place either room: log "did not place at floor 1: Not unlocked yet" (the builder fixes tier 3).

BUG-H3 (evidence tooling, S3): `_build_evidence_shopdetails_tower` (src/main.gd about line 1818) sets tier 3 only, so transit_hub and sky_garden (tier 4-5) never place, though the flag comment advertises tall rooms "cinema, sky garden, transit hub". Also the critic-transit and skygarden harnesses spawn no hub passengers or garden visitors. Fix: raise tier for those ids and place offices or residents so the census is non-zero.

## 4. Wide-room night glow

- Event hall (24 wide, 5 people, 21:00): wide-room-night-event-hall-occupied.png. The whole room is lit evenly end to end, warm stage spotlights, neighbouring empty rooms stay dark. PASS.
- Clinic (24 wide, empty, 21:00): wide-room-night-clinic-idle.png. Dim cool idle glow (idle level 0.2, tint #E6F0FF) across the full width, no hard cut mid-room. PASS.
- Cinema (30 wide) at 21:05 is also evenly lit (see item 1 captures).

## Summary

1 PARTIAL (v0 and v1 PASS, v2 upstairs tiers NOT VERIFIED), 2 PARTIAL (bistro v2 and v6 PASS, boutique NOT VERIFIED), 3 NOT VERIFIED, 4 PASS, 5 PASS. Defects: BUG-H2, BUG-H3 (both tooling, not filed under production/qa/bugs).
