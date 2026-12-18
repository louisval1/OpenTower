# Playtest 5, web results (qa-tester, 2026-12-18) -- PARTIAL

Build: web export of origin/main ae5df21 at http://127.0.0.1:8085/ (headless Chromium, SwiftShader, ~130 ms/frame). Driver: persistent Playwright session `/tmp/qa5/srv.js` (a copy of the round-4 driver, not committed). Sessions: 1280x720 mouse (`?perf=bigtower&speed=4`), 1024x600 touch, 1180x820 touch (both idle on bigtower, only used for item 5). Evidence: `production/qa/evidence/playtest5/web/` (JPEG, all < 200 KB, all opened with Read).

Constraint that shaped everything: the web build only accepts `?perf=bigtower` (offices + apartments, no Hotel/Penthouse/Bistro). Hotel, Services, Visitors tabs are tier-locked ("Tier II/III") even at 9,650 population and $1.99 bn, and the Living tab offers only Apartment (Condo = Tier III). Food and Shops offers only Snack Bar. So bistro, penthouse and hotel suite cannot be reached on web within this budget.

## Item 1 Room details wave 5/6: PARTIAL
- Apartments (wave 6 "homes"): visible at 1280x720 (`n1.jpg`, `p1.jpg`): wall clock, loft bed with easel, shelves, window, kitchen/fridge, sofa, desk lamp. Nothing visibly overlapping furniture; seated waiting people sit in front of the furniture as before. PASS 1280x720 (eyeball, one room type only).
- Snack bar (built by me on the lobby floor, see item 4): counter with till, jar shelf, round window, wall sconces, table with two green chairs (`i.jpg`, `l3.jpg`). Visible, readable, does not collide with the counter staff. PASS 1280x720.
- Bistro, penthouse, fish tanks, neon signs: NOT VERIFIED (locked or not present in bigtower; I did not see tanks or signs).
- Options > Display "Room details" Off: NOT VERIFIED this round (budget). Tablet sizes: NOT VERIFIED.

## Item 2 Suite / penthouse windows at night (PR 204): NOT VERIFIED
Hotel suite and penthouse not reachable (Hotel is Tier II locked). What I did see at night (02:04, `p1.jpg`): the apartment arched window and the office skyline windows read pale blue/white, no pink-orange glow on any window. This says nothing about suites/penthouse.

## Item 3 Home lights / TV standby at night (PR 195): PARTIAL, 1280x720 only
Bigtower apartments at 00:05 and 02:04 (`o1.jpg`, `p1.jpg`): the sofa/kitchen apartments are dark with no lit TV, no bright standby light (PASS for those). BUT the loft apartment has a very bright yellow-white glowing blob at its easel/lamp (x~250,y~435 in `p1.jpg`) while its people are waiting in the room (all with the red lightning bubble), so I cannot tell whether that room has "sleepers". Needs a native look to decide if this glare is the intended lamp or leftover standby light (S4 suspicion, suspected `src/tower/detail_layer.gd`). Bigtower residents do not sleep in beds (they are employees/visitors with wait bubbles), so "homes with sleepers" was not actually observable: NOT VERIFIED for the sleeper condition.

## Item 4 Bistro arrivals / snack bar lunch seating: PARTIAL
- Bistro: NOT VERIFIED (locked).
- Snack bar: placed from Food and Shops (ghost green over the lobby floor, `$12,000`, built OK, funds -$12k, quarter report later shows "Snack sales +$2,160"). I caught only 12:59 -> 15:22 on Day 5 because the sim clock advances in bursts at this frame rate and my pan overshot. At 15:22 (`l3.jpg`) there are 2-3 customers around the snack bar; two stand by the table/right chair, one is at the counter. Lunch window (12:00-13:00) itself NOT captured, so "drawn seated on stools around lunch" is NOT VERIFIED. No floater seen at 15:22.
- Note (possible bug, S3): placing the Snack Bar at the lobby centre replaced the revolving-door entrance art of the lobby (the entrance is gone in `i.jpg`). Either the room is allowed to overwrite the lobby cells (design question for the snack bar footprint on the lobby floor) or only the art was replaced. Repro: bigtower 1280x720, Shift/tab 4, pick Snack Bar, move to the ground floor at x~700, click. Suspect `src/tower/` placement validity for lobby cells.

## Item 5 Top bar, build bar, report on tablets: PARTIAL PASS
- 1024x600 (`t9202.jpg`) and 1180x820 (`t9203.jpg`): one slim top row with menu, ?, clock, pause, single speed button (x1), Lift overlay, funds, population (1180 only; at 1024 the population plate is dropped, rating plate and T/F stay), nothing clipped. Build bar: icon-only row with tier-locked icons labelled Tier II/II/III. Inspect pop-up readable ("Office Suite" at 1024, "Apartment" at 1180), no text clipped. PASS both.
- Cosmetic (S4): at both tablet sizes the pop-up covers the "Zoom +" / "Zoom -" buttons (partly hidden under the card). Not reported before; low priority.
- Tower report at the tablet sizes: NOT VERIFIED this round (T not opened). 1280x720: top bar full row with Pause, x0.25, x1, x2, x4: PASS.
- The two tablet sessions stayed at Day 2 15:xx, so they did not advance (idle, probably background throttling of the headless pages), no bug claimed.

## Item 6 Day length at x1: about 5.8 minutes wall (target ~5)
Measured at 1280x720 bigtower, speed x1: clock 07:55 -> 12:04 in 60.8 s wall (screenshot overhead included) = 249 game min / 60.8 s = 4.1 game min per s, so a 24 h day is about 350 s = 5.8 min. A second span of 07:28 -> 00:05 (16.6 h) took about 215 s plus command overhead: about 4.6 game min/s, i.e. about 5.2 min per day. Together about 5.2-5.8 min per day at x1 in this slow (130 ms/frame) environment: consistent with ~5 min within the noise. Not a clean 60 s tower view with sequential frames (the sim advances in bursts here) so the estimate is rough. At x4 the sim does not run 4x: it ran about 4-10 game min/s, so the heavy tower is performance limited in this environment.
Odd clock label: Day went "Day 5 17:50" -> "Day 4 07:28" (next morning) -> "Day 5 00:05" in one session, and "Day 2 17:54" -> "Day 5 06:24" across two days. Likely a quarter / day-of-quarter label cycle, but a day number that goes down is worth a native check (S4, suspect clock text in `src/ui/hud.gd` or `src/sim/sim_clock.gd`).
Also bigtower population fell 9650 -> 1550 at a quarter settle (same as round 4 observation 4).

## Bugs / observations
1. S3 (design to confirm) Snack Bar on the ground lobby overwrites the revolving-door entrance. See item 4.
2. S4 Bright glare blob at a loft apartment lamp at 02:04. See item 3.
3. S4 Inspect pop-up covers the Zoom +/- buttons on both tablet sizes.
4. S4 Day counter decreases between days (Day 5 -> Day 4). Verify natively.

## Verdict table (PASS / FAIL / NOT VERIFIED)
| Item | 1280x720 | 1024x600 touch | 1180x820 touch |
|---|---|---|---|
| 1 Room details | PARTIAL PASS (apartments, snack bar); bistro/penthouse/tanks/signs/Off switch NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| 2 Suite/penthouse night windows | NOT VERIFIED (locked) | NOT VERIFIED | NOT VERIFIED |
| 3 Homes dark with sleepers | PARTIAL (dark apartments PASS, glare doubtful, sleepers NOT VERIFIED) | NOT VERIFIED | NOT VERIFIED |
| 4 Bistro / snack bar lunch | NOT VERIFIED | NOT VERIFIED | NOT VERIFIED |
| 5 Top/build bar, report | PASS (report NOT VERIFIED) | PASS (report NOT VERIFIED) | PASS (report NOT VERIFIED) |
| 6 Day length | about 5.2-5.8 min wall at x1 | NOT VERIFIED | NOT VERIFIED |

Recommendation: items 1 (bistro/penthouse), 2, 4 need a native run or a web debug query (`?evidence-...`) that builds the Living/Hotel evidence towers; the web build only exposes `?perf=bigtower`.
