# Playtest4 bistro / snack_bar seat-anchor audit

Date: 2026-12-18. Investigation only (no tracked files edited). Data: `/tmp/wt-bistro/assets/data/room_variants.json` `seat_anchors`.
Convention confirmed: `RoomVariants.seat_anchors` = "chair centre x offsets (px from the room's left edge)"; people_view uses `origin + anchors[i]`. Sprites are 1280x256 (bistro) / 768x256 (snack_bar), 1 sprite px = 1 world px.

Method: each sprite was overlaid with its anchors as red vertical lines (montages in /tmp/qa_audit, not retained) and chair/stool centres were read by eye (estimated +-8 px; no pixel-exact detector was run).

## Result: no variant is flagged (> 12 px)

### Bistro (sprite env_bistro_l3p{N}_1280.png, variant index = N-1)

| Var | Sprite | Furniture | Anchors | Est. chair centres | Max err |
|---|---|---|---|---|---|
| 0 | l3p1 | red, green booth, pink, white stools | 96,175,417,509,764,849,1061,1178 | 90,181,410,507,758,855,1060,1172 | ~7 |
| 1 | l3p2 | teal stools, orange, maroon, teal booth | 92,215,408,483,732,808,1055,1137 | 90,213,400,490,725,815,1048,1143 | ~8 |
| 2 | l3p3 | BLUE (x2), pink, maroon, blue stools | 125,211,445,524,766,848,1104,1207 | 120,217,438,527,765,852,1105,1208 | ~7 |
| 3 | l3p4 | red, green booth, pink | 462,551,766,865,1091,1184 | 462,551,765,865,1090,1185 | ~1 |
| 4 | l3p5 | teal stools, teal booth, red | 68,191,274,373,1110,1192 | 68,190,280,365,1105,1195 | ~8 |
| 5 | l3p6 | BLUE (x2), pink | 200,286,929,1013 | 195,290,928,1020 | ~7 |
| 6 | l3p7 | green booth, white stools | 386,484,1079,1197 | 385,482,1078,1198 | ~2 |
| 7 | l3p8 | teal banquette, red | 88,230,542,660 | 90,230,540,660 | ~2 |

Blue-chair variants are v2 (l3p3) and v5 (l3p6); both blue pairs sit within ~7 px of their anchors.

### Snack bar (env_snackbar_*_768.png, order l1p1,l1p2,l2p1,l2p2,l3p1..l3p5)

| Var | Anchors | Est. seat centres | Max err |
|---|---|---|---|
| 0 | 61,191,278,410,524 | 60,190,278,410,524 | ~2 |
| 1 | 72,179,286,397 | 72,180,285,398 | ~2 |
| 2 | 69,185,294,420 | 70,185 (sofa), 293, 418 | ~2 |
| 3 | 56,176,256,377,477 | 55,175,256,376,476 | ~2 |
| 4 | 362,456,592,688 | 361,456,592,688 | ~2 |
| 5 | (none) | no chairs (stand-up tables) | n/a |
| 6 | 658,729 | 655,730 (booth) | ~3 |
| 7 | 129,186,580,638 | 129,186,580,638 | ~1 |
| 8 | 157,223 | 157,223 | ~1 |

## Proposed corrected arrays

None: no variant exceeds 12 px, so no change is proposed.

## What the screenshot actually shows

`bistro-customer-midair-editor.png` is bistro variant 2 (l3p3): blue pair at ~120/217, then the pink pair whose left chair (~438) is the one cut off on the right edge (scale about 2x, 215 sprite px between blue-right and pink-left matches). The visitor stands at about x=305, in the gap between anchors 211 and 445, i.e. not on any anchor. So the data is not misaligned; the visitor is off-anchor (filename says "midair": mid-walk/transition, a standing overflow person, or seat_plan placing him by cell x rather than a chair). Suggested next step: reproduce with a debug print of `RoomVariants.seat_plan(...)` result (`x`, `standing`, `index`) for that visitor, and check whether he is a `standing` overflow person (`_stand`) or in a walk frame; also check seat_lift for variant 2 (seat_kind "chair" => lift 0).
