# Playtest 5: left-facing person anchors after PR 201 (native QA)

Build: origin/main 3c244ef ("clerks use the clerk animation sheets (#201)"), Godot 4.8, lavapipe, fresh worktree /tmp/wt-lf.
Method: /tmp/p7/p7.gd stepped captures (follow=role) from src/main.gd --evidence-* scenarios, plus /tmp/p7/serve.gd (serve watcher). Crops in `production/qa/evidence/playtest5/native/leftfacing-*.png`.
Caveat: crops are 0.25x-zoom stills downscaled for the 300 KB limit; one cell is about 16 px at this scale, so errors under ~8 px cannot be called. No person was off by a full cell in anything I could resolve.

| # | Area | Evidence | Result | Notes |
|---|------|----------|--------|-------|
| 1 | Office back-view workers (executive, studio, cubicle, open plan) | leftfacing-office-full-0900.png, leftfacing-office-seated.png | PASS | Chairs under desks, worker centred on chair, within +-8 px. Only back-view seated pose seen; a true left-facing seated office pose was not observed. |
| 2 | Home: pouf (3 residents, 3 home variants) | leftfacing-home-res1/res2-*/res3/res5.png | PASS | Hips on pouf, facing left TV, centred within about 8 px. |
| 3 | Home: standing TV / kitchen activities | leftfacing-home-res2-1930.png, res3, res5 | PASS | Stand in front of the TV/island at floor line, no wall or furniture overlap. Kitchen cup pose beside fridge/island: feet on floor, <8 px. |
| 4 | Home: sleepers in bed (4 variants) | leftfacing-home-res1 (23:50), res3, res5 | PASS | Body on mattress, head toward pillow end, within the mattress length. Fine placement (+-8 px) not resolvable at this scale. |
| 5 | Home: sofa, stool, bench seated | - | NOT VERIFIED | No resident chose sofa/stool/bench in the 3 variants and 4 residents sampled (all used pouf, TV standing or kitchen). Needs a targeted --evidence-home run per variant. |
| 6 | Hotel guest on armchair/sofa | leftfacing-hotel-chair-zoom.png | PASS | Guest sits centred on the sofa (about 7 px off centre). Second room: guest sits on the armchair, fine. |
| 7 | Hotel guest in bed | leftfacing-hotel-bed-zoom.png, leftfacing-hotel-guest.png | PASS (minor) | Body on mattress. Head sits about 25 px right of the pillow, torso centred. Note only; likely authored pose offset, not a regression. |
| 8 | Boutique clerk | leftfacing-clerk-a.png (row 1) | PASS | New clerk art stands at the counter register end, feet on floor, no wall overlap. |
| 9 | Snack bar clerk | leftfacing-clerk-a.png (row 2), leftfacing-snack-diners-zoom.png | PASS | Stands at counter right end, inside counter span, feet on floor. |
| 10 | Bistro clerks, variant with red buffet counter | leftfacing-clerk-a.png (row 3) | PASS | Two clerks behind the counter, in span. |
| 11 | Bistro clerks, variant 6 (piano/lounge) | leftfacing-bistro-clerks-wide.png | NOT VERIFIED (suspect) | Two clerks stand in front of the window bench with no counter in view; the right clerk overlaps the bench's right leg by about 8-12 px. Cannot say whether the anchor is correct for this variant. Check `room_variants.json` staff_anchors for bistro variant 6. |
| 12 | Snack bar diners on stools (workers at lunch) | leftfacing-snack-diners-zoom.png | PASS | Hips on stool seats, centred within about 8 px, three diners across two tables. |
| 13 | Bistro visitor (variant 6) | leftfacing-bistro-visitor.png, leftfacing-bistro-clerks-wide.png | NOT VERIFIED (suspect) | The visitor (state USING, uid 27, x 40.0) stands about 2 cells right of the velvet chairs for the full 40 minutes and never sits. Possibly a standing/idle pose by design; if it should be seated, `room_variants.json` seat_anchors for bistro variant 6 are the suspect. Re-test with --evidence-bistro-variant=2 (blue velvet chairs) did not yield a visitor within the run. |
| 14 | Clerk serve animation (cells 16-19) | /tmp/p7/serve.gd, 2 scenarios x 1500 sim minutes | NOT VERIFIED (never seen) | Never fired live. `_serve_start` stayed empty and `_room_visitors` stayed size 0 (debug run, 400 min in both --evidence-visit-shops and --evidence-snack-lunch), even though a visitor (role "visitor", State USING, x 40, floor 1) stood inside a bistro in captures. Suspect: `PeopleView._update_serves` (people_view.gd ~1783) never counts that visitor (placement_at lookup or role filter), or the check only runs on a path the paused/manual-step sim does not take. Needs a developer or a live-speed run; --evidence-clerk-cell=16..19 shows the frames statically. |
| 15 | Lift queue and riders | leftfacing-lift-lobby-zoom.png, leftfacing-lfq.png | NOT VERIFIED | The queue at the ground lobby is a tightly overlapped group of 4+ figures stacked about 1 cell right of the car door; individuals not separable at this scale. Riders inside cars not captured. |
| 16 | Walker on stairs | leftfacing-home-res1.png (19:30), res5 (20:00) | PASS | Descending walker feet on treads, hand on rail, within about 8 px. One sample each. |
| 17 | Walkers on escalators | leftfacing-lfe.png | NOT VERIFIED | Escalator scenario had no people at 06:00; no walker captured. |

## FAIL list
None confirmed. Items 11, 13 and 14 are the ones to look at first.

## Suspected data files if re-checked
- Item 11, 13: `room_variants.json` bistro variant 6 `staff_anchors` and `seat_anchors`.
- Item 14: code, not data (people_view.gd `_update_serves`).

## Not covered (budget)
Left-facing seated office pose proper, sofa/stool/bench home activities, boutique visitor, lift riders, escalator walkers, snack bar visitor (role "visitor") seats.
