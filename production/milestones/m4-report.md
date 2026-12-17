# Milestone 4 Report: Prestige and Tier II

> Playtest-gate report per `production/roadmap.md`. Status: **built, awaiting director playtest sign-off.**
> Spec: `design/quick-specs/m4-prestige-tier2.md` (GDD wins on conflict). Date: 2026-12-17.
> Branch: `claude/m4-prestige` (uncommitted at time of writing).
> Summary: full suite green (346 cases, 0 failures). Four evidence captures retained, each viewed. The session test reaches tier II and III in the sim, but on a staged prebuilt fixture, so it is not a human session. Open gaps: guests not drawn, Security Post has no effect until M6, performance unmeasured, real-minute pacing unmeasured with a human.
> Items marked **UNVERIFIED** were not checked by running or reading the result in this session.

## 1. What was built

Roadmap row 4: prestige tiers, the Tier II unlock set, hotel, service staff and reports. Code is in `src/sim/` (`simulation.gd`, `person.gd` and the tier and hotel models), UI in `src/ui/hud.gd` and `finance_graph.gd`, evidence flags in `src/main.gd`. Data in `assets/data/` (`prestige_tiers.json`, `facilities.json`, `simulation.json`).

- **Tiers.** Each tier has three gates: Size (population), Standing (Content) and Build (required facilities). A tier is awarded only after the gates hold for **2 consecutive quarters**. The Tower report shows "Holding N of 2 quarters". No demotion. Grants: $150,000 at tier II (seen in the banner capture). The tier III grant (spec: 400k) is **UNVERIFIED** in this session.
- **22:00 census.** Population is counted at 22:00, with hotel guests counted by tonight's bookings (spec decision 3).
- **Tier banner.** Award shows "Tier II reached, grant $150,000" and **auto-pauses** the game. The top-bar badge changes to Tier II. The banner stacks above the quarter toast.
- **Tower report (T).** Read-only window: population by role, hotel counts (guests, dirty rooms, unreachable), and the next-tier requirement rows with `[OK]`/`[NO]`, "Holding", and "Nearest".
- **Finance report (F).** Quarter income (Rent, Snack sales, Apartment sales, Hotel stays), costs (Upkeep, Construction spent, Construction refunded), Net, Grants, Closing funds, quarter navigation and a quarterly net graph.
- **Hotel.** Rooms: single, double, penthouse (prices 600/1000/3000 per spec). Stay cycle: booking roll, check-in, stay, checkout, dirty, cleaned, available. A dirty room does not take a new booking until cleaned.
- **Cleaning Crew.** A service facility. Cleaners walk to dirty rooms and clean them.
- **Staff-only service lift.** A service shaft that only staff use; public lifts are closed to cleaners (spec decision 4).
- **Security Post.** Placeable. Presence only: no simulated effect until M6 (see section 7).
- **Ledger lines.** Construction, refunds, grants and hotel stays are now ledger lines, which the Finance report reads.
- **Evidence flags in `src/main.gd`:** `--evidence-tower-report`, `--evidence-finance-report`, `--evidence-hotel`, `--evidence-tier-banner`.

## 2. How to launch

Engine: Godot 4.8 (pinned). From the repo root:

```bash
godot --headless --import     # once, or class_names fail to parse
godot --path . res://src/main.tscn
```

Cloud/headless capture: see `production/qa/README.md` (lavapipe under xvfb, with the `-- --evidence-...` flags above).

## 3. Controls

| Input | Action |
|---|---|
| T (or "Tower report" top-bar button) | Toggle the Tower report |
| F (or "Finance report" top-bar button) | Toggle the Finance report |
| Dismiss (toasts and banner) | Close the quarter toast or tier banner |
| Hotel tab, Services tab | Place hotel rooms, Cleaning Crew, service lift, Security Post |
| L | Lift overlay (M3) |
| Space / 1 / 2 / 3 | Pause / 1x / 3x / 10x |
| Other keys and mouse | As M1 to M3, not re-checked here |

Live key and button handling for T and F is **UNVERIFIED** here: the captures use the evidence flags, not key presses.

## 4. Tests (verified this session)

Godot 4.8.stable at `/tmp/godot48/Godot_v4.8-stable_linux.x86_64`, commands from `tests/README.md`.

- `godot --headless --import`: exit 0.
- gdUnit4 full suite (`-a res://tests --ignoreHeadlessMode`): **346 test cases in 47 suites, 0 errors, 0 failures, 0 flaky, 0 skipped, 0 orphans, exit code 0.** Executed 346/346. M3 ended at 267 and the M2/M3 gap fixes brought it to 276, so M4 adds 70 net.
- Run time: not timed. The session test alone took about 40 s (`test_tier2_and_tier3_are_awarded_in_band_with_hold`) plus about 14 s for the determinism rerun (`test_same_recipe_twice_gives_identical_trace`). The suite as a whole took a few minutes.
- Engine shutdown still prints "8 ObjectDB instances were leaked" and "2 resources still in use" (same as M2 and M3). Exit code is 0.
- Not covered by automation: visual fidelity, feel, real-minute pacing, performance.

### Session test result (`tests/integration/sim/tier3_session_test.gd`)

Figures below are as reported to me by the orchestrating session; the run I did confirms the test passes but I did not independently re-derive these numbers.

| Item | Result | Gate or band |
|---|---|---|
| Tier II award | quarter 4 | band [3, 6] |
| Tier III award | quarter 9 | band [9, 13] |
| Content at the award | 0.620 | 0.60 |
| Wait | 48.6 s | 60 s gate |
| Population | 1,332 | size gate 1,200 |

**Caveat, stated in the test header:** this is a **staged prebuilt-tower fixture** (29 floors, 4 shafts, placed in two stages with funds preset and the model tier forced to 3 only while placing). It replaces the spec's greedy builder. It proves the tier gates are **reachable in the simulation**. It is not a human session and says nothing about whether a player can reach them in 30 minutes. Content has only 0.02 of margin over its gate; treat it as fragile.

## 5. Evidence (retained in `production/qa/evidence/`, each viewed this session)

| File | Shows |
|---|---|
| `m4-hotel-cloud-capture.png` | Tier II tower, 6 floors, at Day 2 09:48 (paused), Funds $1,000,000, Population 24. Hotel floors with Single, Double and Penthouse rooms, a Cleaning Crew room with cleaners, the service shaft and stairs. |
| `m4-tier-banner-cloud-capture.png` | Day 5 00:00, "Tier II reached, grant $150,000" banner above the "Quarter 1 settled" toast, badge Tier II, Funds $1,035,520. Forced award (`--evidence-tier-banner`). |
| `m4-tower-report-cloud-capture.png` | Tower report: population by role, hotel line, "Tier I -> Tier II", Population 72/250 `[NO]`, Content 100%/50% `[OK]`, "Holding 0 of 2 quarters", "Nearest: Population". |
| `m4-finance-report-cloud-capture.png` | Finance report at Day 13: Q3 net +$52,680 "Flat (vs Q2)", income and cost rows, Closing funds $1,140,880, graph Q1 to now. |

**Observed limits:**
- **Hotel capture is at Day 2 09:48.** Guests are inside rooms and **not drawn**, so the capture cannot show a booked or occupied room. It does not show a dirty room clearly (UNVERIFIED at this zoom).
- **Room labels truncate** ("Hotel Si" for Single). S4.
- **Tier progress bar is faint** in the top bar (all captures). S4.
- The tier banner capture uses a **forced award**, so it shows the UI, not a naturally reached tier.
- The tower and finance captures are of the 72-worker office-and-snack tower, with Hotel stays $0 and no hotel guests. The finance graph shows a Q1 construction bar of about -$700k against small positive quarters.
- Top bar is still flush with the right window edge (carried over from M2/M3).

Missing against the spec's section 11 list: build bar with tier II items locked versus unlocked, a booked-occupied-dirty hotel trio, a cleaner using a service-lift queue, the Security Post info panel, and the tier III award frame of the integration run. Not captured.

## 6. Bugs fixed in the sim and data changes

**Sim bugs found by the session run and fixed (`simulation.gd`, `person.gd`):**
1. **Lunch seat rebooking.** A diner who already had a lunch seat could rebook one. Fixed.
2. **Crowd bucket leak.** Crowd buckets were not decremented on some paths, so counts only rose and depressed Content over time. Fixed. Regression test: `tests/integration/sim/crowd_bucket_leak_test.gd`. I did **not** re-run that test against the unfixed code in this session, so whether it fails without the fix is **UNVERIFIED**.

**Data changes (gates untouched):**

| Key | Old | New |
|---|---|---|
| `start_funds` (`facilities.json`) | 2,000,000 | 1,000,000 |
| Snack bar `seats` | 12 | 24 |
| `crowd_comfort` (`simulation.json`) | 6 | 12 |

The tier gate values in `prestige_tiers.json` were not changed. `start_funds` is spec decision 1. The seat and comfort changes are retunes to reach the gates in the sim; they are placeholders until a human session.

## 7. Open director decisions (spec section 11)

We used the recommended option for all eleven. None has been confirmed by the director.

1. `start_funds` to 1,000,000 (done).
2. M2 occupancy kept, Size 1,200.
3. Census at 22:00, guests by tonight's bookings.
4. Staff use stairs and service shafts only.
5. Hotel numbers (60 percent base occupancy, 600/1000/3000, booking at 16:00).
6. No demotion, grants 150k and 400k.
7. Wait measured in fixed peak windows on public shafts.
8. Security Post not simulated.
9. Construction and refunds as ledger lines.
10. Lift capacity: the staged fixture's zoned stop lists and cars are frozen in the test; the Wait gate was not used as a lever (gates untouched).
11. Registry candidates `tier_hold_quarters`, `census_minute`, `peak_windows`, `booking_minute`, formula `tier_qualifies`: **registry entries need a director yes.** Still pending.

## 8. Known issues and gaps

No bug files are filed in `production/qa/bugs/`. Severities are proposals.

| # | Issue | Proposed | Notes |
|---|---|---|---|
| 1 | Hotel guests are not drawn while inside rooms | Gap | Occupancy is only visible in the Tower report. |
| 2 | Security Post has no effect until M6 | By design | Presence only. |
| 3 | Tiers IV and V requirements unmet by design | By design | No later tier is reachable. |
| 4 | Room labels truncate ("Hotel Si") | S4 | Visible in the hotel capture. |
| 5 | Tier progress bar faint | S4 | Visible in all captures. |
| 6 | Content margin is thin in the session test (0.620 vs 0.60) | Risk | A tuning change can silently break the tier III gate in the sim. |
| 7 | Long-trip stress is the largest remaining cause of stress | Risk | Likely the lever for the next pacing pass. |

Gaps, not verified or not written:
- **Performance unmeasured.** The container has no GPU. The session tower has about 1,300 people.
- **Pacing in real minutes unmeasured with a human.** The sim reaches tier III at quarter 9, but a player's build speed is unknown.
- **No live click-test** of T, F, the Hotel tab or the banner Dismiss.
- **Staged fixture** stands in for the spec's greedy builder (section 4).
- **Hotel stays income** is $0 in the captured finance report; hotel income in the Finance report is covered only by unit tests (UNVERIFIED in a live view).

## 9. Playtest gate

Roadmap question: **"30-minute session pacing."** Can a player reach tier III in about 30 minutes, with the tier gates, the 2-quarter hold and the hotel feeling like a goal rather than a wait?

Prompts (suggested; edit freely):
1. Starting at $1,000,000, do you know what to build first, and does the Tower report tell you what is missing for Tier II?
2. Does the tier banner (with auto-pause) land as a reward, and is the pause welcome?
3. Is the 2-quarter hold readable, or does it feel like the game is ignoring you?
4. Does the Finance report explain where the money went?
5. Is the hotel and Cleaning Crew loop understandable without guests drawn?
6. How long did tier II and tier III take you in real minutes?

Sign-off needed: **[ ] playtest passed  [ ] passed with changes  [ ] not passed**, plus the registry items in section 7.
