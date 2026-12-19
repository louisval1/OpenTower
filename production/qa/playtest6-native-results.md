# Playtest 6 native QA results

Worktree /tmp/wt-r6 (origin/main 9a23404), Godot 4.8, lavapipe 1280x720. Driver: copy of /tmp/p7/p7.gd at /tmp/p7r6.gd (runner /tmp/run6.sh); it pauses, steps minutes and captures. The driver (not source) forces `lines.config.enforce = false`, bulldozes and places rooms through `model.place*`, and sets `variant = 2` (seat_anchors in assets/data/room_variants.json exist only for variant index 2 of cinema, transit_hub, sky_garden). Evidence: production/qa/evidence/playtest6/native/.

| # | Item | Status | Notes |
|---|------|--------|-------|
| 1 | Cinema seats | PARTIAL / see notes | variant 2 only. Audience sits on the 8 lobby chairs (anchors 986..1606 px line up with the lobby chairs). Seated figures are in x-line with chairs, facing right, feet on floor. The 12 auditorium chairs (3 rows upstairs) have NO anchors: nobody ever sits there. Hips look below the seat cushion (see cinema-v2-seat-zoom.png, from the earlier run). Not mid-air, not in walls. In my own sweep (19:40-20:20 and 22:30) arrivals were still at the lift lobby; the seated frame is the earlier capture. |
| 2 | Transit hub waiting benches | NOT VERIFIED | The hub could not be placed in any evidence tower: `--evidence-m7-basement` now fails with "Something is already here" (starter utilities on floor -1; the evidence builder is stale); my driver got "Needs floor under the whole footprint" after bulldozing. No hub people, no hub captures. |
| 3 | Sky garden benches | STATIC PASS, people NOT VERIFIED | skygarden-v2-static.png: variant 2 anchors 204,316 (teal bench, 2 seats) and 1338,1450,1562 (pink bench, 3 seats) map onto the benches at 0.497 scale. Facings data [1,1,-1,-1,-1] is plausible. A 26-floor lift was placed (x84) but no visitor reached floor 50 in a day, so seated figures NOT VERIFIED. |
| 4 | Wide-room third layouts and night glow vs people at 23:30 (PR 220) | NOT VERIFIED | Not reached: no evidence flag places a populated wide room with visitors; ran out of calls. Only cinema (above) was inspected at 23:30 (1 person on floor 20, 2 on 21). |

## Bugs and tooling findings
- T1 (S4, tooling): `--evidence-m7-basement` cannot place the Transit Hub on current main ("Something is already here."); `_build_evidence_m7_hub` in src/main.gd needs to bulldoze or avoid the starter utilities at floor -1. `--evidence-skygarden` has no lifts, so no people can reach the garden; `--evidence-visitors` and `--evidence-sky` show 0 people unless `model.lines.config.enforce = false` is set (the sky tower builder does not do it).
- Q1 (S3, design/data question, cinema): `room_variants.json` seat_anchors.cinema[2] lists only the 8 lobby chairs; the 12 auditorium chairs upstairs are never used. Confirm intended.
