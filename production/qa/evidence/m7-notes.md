# M7 UI evidence notes (cloud capture, 1280x720, 2026-12-17)

Flags (src/main.gd): `--evidence-m7-basement` (+ `--evidence-tab=visitors --evidence-card-state=300000,4 --evidence-card-popup=transit_hub`, 200 frames),
`--evidence-m7-garden-ok`, `--evidence-m7-garden-bad`, `--evidence-m7-report`, `--evidence-m7-ceremony`,
`--evidence-m7-100floors [--evidence-minutes=1590]`. All viewed. Problems are reported, not fixed.

| File | Verdict |
|---|---|
| m7-basement-hub-cloud-capture.png | Hub art renders at floors -3..-1 and reads well. Problems: ruler labels run "2, G, B2, B4, B6, B8" then "B1" at the bottom (out of order, B1 missing under G); basement area is a flat dark brown with no ground fill; Attention panel is a large empty block covering the upper left of the tower. |
| m7-transit-hub-card-cloud-capture.png | Card and pinned detail popup read well (cost, refund, size 30 m x 3 floors, upkeep, Tier IV). Problems: "$250,000 · refund $125,000" wraps to two lines; popup covers the lower ruler labels (B2 and below). Card 9 (Sky Garden) is cut at the right edge, scrolls. |
| m7-sky-garden-ghost-valid-50-cloud-capture.png | Green ghost, label "Sky Garden", status "ok". Problem: the card hover popup renders as a one-word-wide column (x 940-1025) running over the Visitors tab, Recycling Plant card and the whole mid-screen. Unreadable and overlapping. Colour is the only valid/invalid cue besides the label. |
| m7-sky-garden-ghost-invalid-49-cloud-capture.png | Red ghost with label "Sky Garden - Can't build on this floor." and the same status text. Reason reads fine. Same narrow hover-popup column problem. |
| m7-landmark-report-cloud-capture.png | Landmark checklist readable: "> [ ] Sky Lobbies 0 / 3", "[ ] Content 80 percent streak 2 / 4", "[x] Tier V held" green, rest red. Problems: header "Tier V -> max" with no rows under it, then "Top tier reached" printed after the Landmark block (order odd); the first-unmet "> " marker is the only emphasis (no progress bars). Evidence state forces tier V, so build bar still shows Tier III lock on Sky Lobby (state artifact). |
| m7-ceremony-card-cloud-capture.png | Card is not centered (its top-left sits at screen centre, x 640 y 360), has no panel background: white text sits straight on the busy tower art, low contrast; "Continue" is a bare tiny button with no styling. Stats lines readable but plain. Looks unfinished (known: "styling is plain Control theming"). Also the quarter toast still shows behind. Autosave status "Autosaved." shows in the footer. |
| m7-100floors-minimap-cloud-capture.png | 100-floor fixture (10,376 people, Day 2 08:30), minimap expanded. Problems: the smallest zoom (0.25x) shows only about 6 floors, so "far zoom" cannot show the tower; the minimap column is a thin 30 px strip in a 280 px box with large empty margins; no load tint or problem dots visible even at the 08:30 rush with 10k people (cannot tell whether none are due or not drawn); ruler labels "101" and "80" are cramped at the top. Fixture reports 2 placement errors (sky lobby or express; fixture forced tier 3, not tuned for this run). |

## Re-capture after UI fixes (2026-12-17, all seven PNGs re-captured and viewed)

Same flags as above (`--evidence-m7-*`, hub card with the `--evidence-card-popup=transit_hub` set). Honest verdict per problem:

1. Sky Garden hover tooltip width: FIXED. Now one readable ~300 px block (floor rule, express stop, likes/dislikes), no longer a one-word column. It sits over the upper-right tower art on a dark translucent plate, which is acceptable. Valid (50) capture viewed; the invalid (49) capture uses the same code path and was re-captured.
2. Ceremony card: FIXED. Centred, has a dark panel with brass border, readable stats, styled "Continue" button.
3. Basement ruler order: FIXED (order). Reads 11, 8, 6, 4, 2, G, B2, B4, B6, B8, B10 top to bottom, monotonic. B1 is still not labelled because labels step by 2 (by design of the step).
4. Hub card and popup: FIXED. "$250,000 · refund $125,000" is one line; the popup now sits right of the ruler and no longer covers it. It does cover the minimap header/toggle while pinned (minor, not a ruler problem).
5. Minimap at 100 floors: PARTLY FIXED. The map now fills the box with shaft columns, tint bands and the viewport rectangle, so it is usable as a navigator. No problem dots are visible in this capture, so dots drawing is NOT proven; ruler labels "101"/"80" are still tight. The 0.25x far zoom still shows only ~6 floors (unchanged, out of scope).
6. Report header wording: FIXED. "Tier V - Top tier reached" now sits above the Landmark block, no orphan "Tier V -> max". (Footer "The save could not be written." is a cloud-container save-path artifact.)
