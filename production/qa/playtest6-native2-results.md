# Playtest 6 native QA, round 2

Worktree /tmp/wt-r6 (origin/main 9a23404). Driver /tmp/p7/p7.gd via /tmp/p7/run6.sh (run.sh pointed at wt-r6). Evidence: production/qa/evidence/playtest6/native/

| # | Item | Status | Notes |
|---|------|--------|-------|
| 1 | Couch poses (PR 230, AR-029) | PASS (apartment v9 and condos v0-v2 seen) | Residents sit on the couch with TV on, hips on cushion, feet to floor. Apartments of right-facing variants not re-shot here (see homes-couch-row3.png, earlier capture, right-facing TV watching). Condo v0 at 21:35: torso half hidden by couch back and planter, legs in front, unclear if seated or standing (minor, see couch-condo-zoom.png bottom). Not measured: the 21 of 24 resident-days / 77 min figure (one resident per room sampled; apartment v9 sat about 20:55-22:05, 70 min). |
| 2 | Shop clerks on staff anchors, serve animation with visitor (PR 209) | NOT VERIFIED on 9a23404 | Harness cannot place shops on main (BUG-H1). Probe with shops placed at x_lo+34 (shops-extra-probe.png) shows clerks standing behind counters in snack bar, boutique and a clinic-row room, all rooms hatched red, no visitor in frame. Serve strip bistro-clerk-serve-strip.png exists in the evidence folder (clerk carries tray, visitor seated); provenance and commit not established by this run. |
| 3 | Bistro v2 seated floater (PR 201), bistro v6 clerk/visitor | NOT VERIFIED on 9a23404 | bistro-v2-visitor.png (existing file): seated visitor, hips on chair seat, no floating visible. Not reproduced here. Bistro v6 placed (probe) but no visitor appeared in 12:00-14:00 frames; v6 clerk/visitor not assessed. |
| 4 | Left-facing couch sitters not off by a cell | PASS (apartment v9, only left-facing couch among apartment/condo) | couch-apt9-leftfacing-zoom.png: sitter centred on the couch, faces TV on the left, at 21:05, 21:35 and 22:05. Hotel penthouse and penthouse_critic left couch seats have no couch pose (couch_floor lists only apartment and condo), so not applicable. |

## Bugs

BUG-H1 (evidence tooling, S3): `--evidence-shopdetails` and `--evidence-visit-shops` cannot place any shop on main 9a23404. model.place returns OCCUPIED (8) for snack_bar and bistro at (x_lo+12, f); the lift shaft now sits in that footprint. Repro: run.sh with `--evidence-shopdetails --evidence-type=snack_bar`, log shows no placements. Suspected: `_build_evidence_shopdetails_tower` and the visit-shops branch in src/main.gd hard-code x_lo+12 and x_lo; fix by placing right of the shaft (x_lo+22 and up worked for condos, x_lo+34 for shops). Wide rooms (clinic, event_hall, 24 wide) cannot fit before the shaft at all.

Observation (not filed): rooms placed with the evidence harness show a red hatched overlay (probably the new utility or unserviced state, PR 228); not triaged.
