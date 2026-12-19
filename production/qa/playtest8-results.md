# Playtest 8 results: PR 250 (transit hub and sky garden visitors)

Build: origin/main 3b1ecd8 (PR 250). Native capture (lavapipe, 1280x720, zoom 1.0x), day 2 (weekday), driver /tmp/p7/p7v.gd.
Evidence: `production/qa/evidence/playtest8/` (cropped, under 300 KB).
Scenes: `--evidence-skygarden --evidence-variant=2` (gardens on floors 50-53 and 54-57, pop ~36-41),
`--evidence-critic-transit` (hub floors -3..-1, pop 1). Windows per facilities.json: garden weekday 17:00-21:00, hub 06:30-09:30 and 16:30-19:30.

| Room | Verdict | Reason |
|---|---|---|
| Sky garden, visitors arrive | PASS | Visitors 2 at 17:45 rising to 7-9 by 19:30; they reach floor 50 and sit (state 3). |
| Sky garden, seated on bench, hips on seat, no float | PASS (one case) | `garden_seated_left_bench_2000.png`: visitor on the left teal bench, hips on cushion, feet on floor. |
| Sky garden, left- and right-facing | NOT VERIFIED | Only one seated person captured (left bench, facing right). The right (pink) bench was never occupied in the census (~7 visitors, 40 seats). |
| Sky garden, standing overflow | NOT VERIFIED | Visitors never exceeded seats at this population; the upper garden (floor 54+) stayed empty. |
| Transit hub, visitors arrive | PASS | Visitor spawns at 07:45 and 17:00-19:00 (1-9 visitors), walks the hub top floor (-1) and the street. |
| Transit hub, seated on benches | NOT VERIFIED | Pop 1 scene; a visitor reached state 3 at 17:30 on fl-1 but was off-frame/unseen at the fixed camera, and I did not capture it seated. |
| Transit hub, no one floating | FAIL (see D1) | Walking visitor drawn ~40 px above the deck. |

## Defects
- D1 (S3, unconfirmed cause): the explorer visitor sprite hovers ~40 px (0.15 floor) above the walking surface on hub floor -1
  (`hub_visitor_floating_0745.png`) and above street level (`hub_visitor_street_floating_0800.png`, ground line at y 486, feet at 440).
  It occurs at street level too, so it may predate PR 250 and be the visitor sprite's foot offset. Hint: person drawing in `src/` (people view / person sprite offset), not `simulation.gd`.
- D2 (coverage): the evidence scenes are too small to exercise overflow or both bench sides. Hint: `_build_evidence_skygarden_tower` in `src/main.gd` (add more offices) and a census for `_build_evidence_critic_transit_tower`.
- Note: floor ruler framing: `--fl=N.5` centres floor N; `--cx` is required, else the camera stays on the lobby.

## Seating follow-up

Build: branch claude/evidence-bigger-towers (523730a, bigger census). Native capture (lavapipe, 1280x720, zoom 2), driver /tmp/p7/p7v.gd.
Sky garden: `--evidence-skygarden --evidence-variant=2 --evidence-daynight=17:30 -- --caps=19:30,20:30 --cx=14 --fl=50.5 --zoom=2` (pop 101 at 19:30, 111 at 20:30).
Evidence: `production/qa/evidence/playtest8/garden_f50_benches_overflow_2030.png`, `garden_f50_middle_group_zoom_2030.png`, `garden_f54_empty_2030.png`.

| Item | Verdict | Reason |
|---|---|---|
| Right (pink) bench occupied | PASS | At 20:30 two visitors sit on the pink bench (old man with cane, woman at the far edge); hips on cushion, feet on floor. |
| Left- and right-facing seated | PASS | Left teal bench: seated visitor faces right. Right pink bench: both seated visitors face left. No floating seen. |
| Standing overflow | FAIL (new finding S1) | 8 visitors sit in a row mid-floor between the tables with NO furniture under them: seated pose, hips at seat height, feet on floor, i.e. sitting on air. They are not standing, so overflow neither stands nor is bounded to seats. See `garden_f50_middle_group_zoom_2030.png`. |
| Upper garden floor 54+ | NOT VERIFIED | Camera at fl=54.5 at 20:30 shows the floor-54 benches empty; all visitors stayed on floor 50. |
| Hub benches, hips on seat | NOT VERIFIED | Hub runs (07:45-08:45, 17:30-18:30; pop 5-9) showed no visitor seated on a hub bench. Only walkers on street and stairs; fixed camera at `--fl=-1.5 --cx=14` framed the wrong room, no bench in frame. |
| Hub, nothing floating | FAIL (D1 still reproduces) | 07:45 and 08:45 street walkers are drawn about 40 px above the ground line. Stair users at 18:00 look fine. |

S1: overflow visitors in the sky garden take a seated pose with no seat; needs a decision (stand, or hide the pose when no seat is assigned).
