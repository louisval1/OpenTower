# Playtest 4: hotel guests in rooms (PR 188, AR-027)

Build: origin/main c94d748, worktree /tmp/wt-main4, Godot 4.8, lavapipe, `--evidence-guests` driver (paused, zoom index 1 crop, floors 2-5 left rooms/suites). Day-1 21:30 is the evidence default; other times were reached by stepping the sim forward (those frames are Day 5, 26 or 7 people). Crops: `production/qa/evidence/playtest4/native/hotel-guest-{1900,2130,2330,0200,0730,1200,overview-2330}.png`.

| # | Check | Result | Notes |
|---|-------|--------|-------|
| 1a | Guests visible in rooms ~19:00 | PASS (weak) | Day 5 19:00: only 3 figures, arrivals standing with luggage in a room and a suite. Rooms are mostly empty at that moment, so this is thin evidence. |
| 1b | 21:30 | PASS | Guests sit on the poufs/seats and read, two stand by a bed. Visible in rooms on floors 2-5. |
| 1c | 02:00 asleep with Zzz in bed | PASS | About 11 sleepers lying on beds, each with a Zzz bubble. |
| 1d | 07:30 | PASS | Guests in robes and clothes are standing and stretching in rooms and suites (checkout/morning routine). |
| 2 | 12:00 rooms empty, no stuck figures | PASS with note | No guests. Two white-coat figures (cleaners) are standing in a suite and a room, plus one on the stairs. Dirty beds are shown on floor 2. Role of the standing figures was inferred from the sprite and not confirmed in the people log. |
| 3a | Bed contact | PASS | Sleepers lie on the mattress at every observed bed, including suites. |
| 3b | Seat contact | PASS | Guests sit on the poufs and on a suitcase, feet on the floor. No mid-air. |
| 3c | Shower contact | NOT VERIFIED | No guest was caught inside a shower in any frame. At 07:30 robed guests stand beside shower doors, but that is not proof of the shower spot. |
| 3d | Standing in furniture | PASS (minor) | At 21:30 two figures overlap each other at a bed foot (floor 2). Nobody stands inside a bed or sofa. |
| 4 | Lights vs sleepers, 23:30 (sleepers' rooms dark) | FAIL | At 23:30 five of the nine sleeper rooms were lit: lamps and warm glow, with a sleeper in bed (floors 2-4). Only some rooms are dark. At 02:00 all rooms are dark, which matches the intent. Lights seem to go out later than sleep starts, or are not tied to the sleeper. |
| 5 | Suite windows not sunset-orange at 21:30 | FAIL (partial) | Most windows are night purple/blue. The floor-4 suite window is pink-orange at 21:30, 23:30 and 02:00. The floor-3 suite window turns warm orange at 23:30. It looks like a lit-room glow behind the window and reads as sunset. At 02:00 only the floor-4 suite is still orange. |

Open points: confirm that the light-off rule and the suite window glow are intended (design owner). Running to 19:00, 02:00 and so on advances several days, so the numbers may differ from a normal run.
