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

Native capture (xvfb-run, lavapipe, 1280x720, Day 1 12:00 paused, crops 1000x560, 150 KB and 86 KB) after wiring `--evidence-variant` into the two-garden build and giving the hub harness the daytime fast-forward (default 10:00, `--evidence-daynight=HH:MM` overrides; same `_fast_forward_to_rush` call as `--evidence-skygarden`).

- Sky garden, `--evidence-skygarden --evidence-variant=2`: **FAIL (nobody seated)**. Both gardens placed OK with variant 2 (benches visible, `evidence/playtest7/h8-sg.png`), but no person is drawn on any bench or anywhere in the frame at 12:00. Likely reason: weekday visit windows are 17:00-21:00 (`facilities.json`), so 12:00 is outside them; 10:00-12:00 only works on weekends, and the harness fast-forwards to a weekday. Re-shoot with `--evidence-daynight=17:30` before calling the seat poses broken. Not verified.
- Hub, `--evidence-critic-transit` (default now 10:00 fast-forward, shot at 12:00): **FAIL (nobody drawn)**. Hub, critic suites and plant rooms place OK (`evidence/playtest7/h8-hub.png`), no person visible. Population was 0 in the earlier capture and the hub is not a visit facility (no `v_day`/`dwell_min`/`windows`, see step 1), so the sim never sends anyone in. This is a gameplay-data gap; gameplay code was not changed. Population was not re-printed in this run.
- Earlier framing note (ruler about floors 10-25) not investigated; this capture frames the gardens at floors 50-57 as expected.

Re-shot sky garden variant 2 at 17:45 and 18:30 (day 2): both gardens placed, benches visible, nobody drawn in frame (camera also near floor 55 only). Still NOT VERIFIED.
