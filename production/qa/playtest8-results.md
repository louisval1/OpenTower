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
