# Critic visit investigation (run-008 / S4)

Read-only investigation, 2026-12-17. No probe was run; findings come from code and quarters.csv.

## Conditions (src/sim/critic_event.gd `daily_schedule`, `candidate`; simulation.gd `critic_ready`)
Checked once per quarter, at 06:00 of a quarter-aligned day (`day % days_per_quarter == 0`):
1. Not `critic_good`, no active critic event, `day/dpq >= critic_retry_quarter`.
2. Guard: past grace quarters and tier >= events.json `critic.min_tier` (3). Tier 3 is enough.
3. A clinic AND a recycling_plant, each reachable from the street (`required_ids`).
4. The LAST HISTORY row's `size` >= Tier IV size (4000). History is appended at quarter settlement, so the visit
   can only be scheduled on the first day of the quarter AFTER a quarter whose Size was >= 4000. There is no
   retry within the quarter: one chance per quarter.
5. `candidate()`: a penthouse_critic that is reachable from the street and `critic_ready` = room state CLEAN
   and `tenants.is_empty()` (vacant) at that 06:00.
Then the visit comes 1-3 days later at 10:00. Score FC1 = 100 - 6*max(0, trip-4) - stress - 25*[dirty] -
15*[disliked neighbour within 2 floors]; pass >= 60. A dirty suite alone (75) still passes; trip of about 7.5 min fails.
A failed or unreachable visit sets retry 2 quarters out. `build:penthouse_critic` = suite reachable AND `critic_good`.

## Evidence from S4 quarters.csv
- The file has 19 rows (q0-q18). There is no q19 or q20, so "unmet to q20" is not in this data (run-008.md says q20; the CSV stops at q18).
- Suite (n_penthouse_critic) first appears at the q16 snapshot; clinic and recycling plant are present from q16.
- `n_cleaning_crew` is -1 (absent) in EVERY row. The run-008.md claim "crew appears at q16" is not borne out by this CSV.
  strategy_mixed.gd has no `_crew_step` call either (only strategy_office/hotel reference crews); check which strategy S4 really ran.
- Size gate (size_gate column): q16 3080, q17 3125, q18 4370. First quarter-aligned day that passes the Size
  condition is the start of q19 (last history = q18 = 4370). Before that the Size gate fails by design (q17 start sees 3080, q18 start sees 3125).
  So q16-q18 being "unmet" is expected, not a bug. Size at 4370 is only 9% over the gate: a dip in q19 does not matter (gate reads q18's value) but the q19 day-0 check is the only shot, then q20, q21.
- Suite was rented: pop_guest = 2 at q16 (2 occupants = the suite's guests) and `hotel` income = 4500 in q17 (= price_per_night
  of penthouse_critic). A completed stay sets the room DIRTY (`_guest_done`); with no crew nothing ever restores it, so
  `critic_ready` is false forever. This is the documented behaviour in tests/integration/sim/critic_schedule_test.gd
  ("guests dirty it and only a cleaning crew restores it").
- Even with a crew: hotel bookings roll at 16:00 for any CLEAN reachable suite (check-in 17:00-22:00, check-out 09:00-11:00 next
  day), so at the scheduling 06:00 the suite is occupied whenever it was booked the evening before. Nothing keeps it unbooked.

## Most likely cause
In order of confidence:
1. (Certain, data) The Size condition is not met at any quarter start while the suite exists (q17, q18 starts); the first eligible start is q19, beyond the CSV.
2. (High) The suite was booked once (q16-q17) and, with n_cleaning_crew = -1 all run, stayed DIRTY, so q19+ would still not schedule.
3. (Medium) Even with a crew, the 06:00 vacancy requirement collides with nightly bookings; only one check per quarter.
Not evidenced: reachability/trip time (lift wait max 160-360 s is a wait metric, not trip time; the suite floor is not in the CSV; add it), Size flapping (only 3 quarters, monotonic rising).

## What the bot should do
- Build a cleaning crew BEFORE or with the suite (crew rule keyed to `count(penthouse_critic)`), place it on a floor with a service route; verify `n_cleaning_crew` > 0 in CSV.
- Place the Suite low (few floors above the lobby, near the lift core) so trip <= 4 min and the crew reach is short; avoid floor 90+.
- Build the suite only when Size is within one quarter of 4000 (or accept waiting), and ensure clinic/recycling plant are reachable.
- Keep it unbooked around quarter starts: cheapest options are (a) build it the quarter Size first passes 4000 so the next quarter start sees a clean untenanted fresh room, or (b) a sim change (src, not mine): exclude the suite from bookings while a visit is eligible, or retry scheduling daily instead of once per quarter. Recommend filing (b) to the simulation owner; this is a design question for game-designer.
- Log per quarter: suite floor, room state (`room_state`), dirty_count, `critic_good`, `critic_retry_quarter`, and extend the run to q22.

## Open items
- Confirm which strategy S4 ran and why no crew exists in the CSV.
- A headless probe was not written (turn budget); critic_schedule_test.gd already stages the green path.
