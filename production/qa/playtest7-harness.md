# Playtest 7 evidence harness: shop placement

Worktree /tmp/wt-h7 on origin/main 1a2b25b plus the shopdetails changes in src/main.gd. Native run (xvfb-run, lavapipe), driver /tmp/p7/p7.gd. Evidence: production/qa/evidence/playtest7/.

| Flag | Status | Notes |
|------|--------|-------|
| `--evidence-shop-staff-close` | PASS | Log: bistro, boutique, snack bar all place OK (boutique at bistro width + 2, clear of the utility shaft x_lo+20..21). shop-staff-close-1300.png (crop): boutique clerk plus a visitor at 13:00, snack bar clerk behind the counter. No snack bar visitor in frame at 12:30 or 13:00. |
| `--evidence-visit-shops` | PASS (boutique); snack bar not in scope | Boutique places OK on floors 1 and 2 at x_lo+22 (log), clerk visible (visit-shops-1300.png, crop). This flag places bistro and boutique only, never a snack bar, by design; the snack bar is covered by shop-staff-close. Clerk and visitor both in the boutique crop at 13:00. |

BUG-H1 is no longer reproducible on this tree: the main-branch fixes already moved the placements off the shaft. The uncommitted diff in src/main.gd concerns `--evidence-shopdetails` (tall late-tier rooms: transit hub, sky garden), not these two flags.

## Hub and sky garden

### Step 1: why nobody is seated (code reading)
- Seating: `people_view.gd` `_seat_placement()` seats only rows in `Person.State.USING` whose room has `seat_anchors(def_id, variant)` (variant 2 of `transit_hub` / `sky_garden` has them in `room_variants.json`). So seats need USING people inside the room.
- Who enters public rooms: only visit facilities (`FacilitySim.is_visit_facility()` = `v_day > 0 and dwell_min > 0 and windows` non-empty); `Simulation._roll_visits` queues VISIT_ARRIVE events from those windows.
- `transit_hub` (facilities.json): sim has only `hub`, `spaces`, `fee_per_visit` -- no `v_day`, `dwell_min`, `windows`. It is NOT a visit facility, so the sim never sends anyone in. Population is not the cause; there is no visit demand at all for it. (Gameplay data/code, out of scope for a harness-only fix.)
- `sky_garden`: is a visit facility (v_day 24, dwell 90) but windows are weekday 17:00-21:00 / weekend 10:00-12:00, 15:00-17:00, 18:00-20:00. `--evidence-skygarden` fast-forwards to 10:00 default (before weekday windows), and also needs the garden reachable (lift/stairs) and census > 0 (offices exist).

## Hub and sky garden

- Native capture on origin/main merge (already up to date) with the uncommitted main.gd diff, 1280x720 lavapipe, 12:00 paused; PNGs 604 KB and 452 KB, over the 300 KB limit, so not kept.
- `--evidence-skygarden --evidence-variant=2`: both gardens placed OK (population 32), but no person is drawn seated on a garden bench, and none is visible in frame at all. Note: `--evidence-variant` is not wired into the two-garden build (only the single-garden seat harness passes `seat_variant`), so variant 2 was not applied; default variants shown.
- Framing: the view shows gardens but the ruler reads about floors 10-25 with a lift at the bottom, so the camera or slab may not sit on floors 50-57 as the code comment says; not investigated.
- `--evidence-critic-transit` (hub): hub, critic suites and plant rooms placed OK, but population is 0 and no person is drawn anywhere (Day 1 12:00, no fast-forward without `--evidence-daynight`), so the hub shows no people either.
- Conclusion: seated yes/no unproven for the garden (no one visible); hub has nobody because population is 0. Next: wire the variant arg and pass `--evidence-daynight=HH:MM` for the hub.
