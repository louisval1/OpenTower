# Utilities 12: Routing look and the room connection rule

Author: ux-designer. Status: proposal, nothing built. Trigger: Tsuda, on shipped Stage D: "I don't like the actual pathing... very, very bizarre. And we need to define how the lines connect to the rooms." Later direction (voice): look at Cities: Skylines, where an underground window is toggled and the utility network is drawn there, apart from the plant rooms; floor-to-floor cabling must be hidden in the background, "a utility view where that's where we run the cabling". Plant art is not judged here.

## 0. Assumptions (plain)
- Read from `lines_overlay.gd`, `lines-tool-cloud-capture.png`, `lines-room-tags-cloud-capture.png`, 01 s3-4, ADR-0001. Not run in the editor. `LineNetwork`, the solver and the save are taken from those docs, not re-read for this edit.
- Today: branches are 3 px strokes at 35% (power) / 65% (water) of floor height, cutting through room art. A room is connected if any branch cell lies under its footprint (01 s4), so a line can stop mid-room and count. Nothing shows the join. Risers are a tan stripe in the shaft column.
- "Bizarre" = lines wander at eye level through rooms, end at arbitrary points, join invisibly. If Tsuda means the shaft/stair layout, say so.
- Power and water only. Art style stays with art-director (11); this doc fixes geometry, rules and interaction.
- Shared by A-C: lines run in the ceiling lane (05 s4: power y 4-12, water y 14-22); plug on a connected edge, empty socket where unconnected.

## 1. Option D: Utility view (recommended, uses A's port rule)
**Idea.** Two views of one tower. Normal view is for building and watching; Utility view is the "underground window" where lines are drawn.
- **Toggle:** key `U`, a HUD button (bottom bar, 48 px), gamepad Y. Same control exits. `Esc` also exits. Toggle is instant with a 150 ms dim fade (none under reduce-motion).
- **Normal view.** No cables or pipes between floors and none along floors. Drawn: plant rooms, shaft machinery (risers' pumps, transformers, valves as sprites), and one small **state badge** per room that needs a utility: served (check shape, steady), no power (bolt with slash), overloaded (bolt with `!`). Shape plus color, never color alone. The tower reads as a building, not a wiring diagram.
- **Utility view.** Rooms, stairs and art dim to ~25% as a flat X-ray backdrop (outline only, room names kept). On top, at full brightness: trunks, risers, branches in the ceiling lane, plant rooms, and each room's **ports as sockets** (A's rule: edge cell plus the cell just outside; sockets are per utility, lit when served, hollow when not, slashed when down). A power/water filter chip row (both, power, water) fades the other utility to 30%.
- **What the player does in Utility view:** pick the Lines tool (default on entering), drag to lay trunk/riser/branch cells as now; a line must reach a socket to connect; end caps show open ends with the hint "Line stops inside Office 4; extend to the wall". Bulldoze, upgrade tier and read flow numbers also live here. Placing or moving rooms is disabled (tap a room to see its needs only), so a stray drag cannot move a room.
- **What the player does in Normal view:** build rooms, watch badges, tap a badge for a one-line cause ("No power: no line reaches the Office 4 socket") with a "Show in utility view" button.
- **Connection rule in the view:** port-and-stub exactly as A (section 2). Nothing about ports is drawn in normal view.
- **Model reuse: overlay only, no model change.** `LineNetwork`, the cell layout, the BFS solver, shedding and the trunk rule are untouched; the view is a second renderer of the same cells plus an input mode. Only the room-entry set changes (footprint becomes the two ports), which is A's small solver change. Save: none; the one-time load pass auto-extends stubs for rooms that were connected by a mid-room dead end. Ephemeral UI state (which view, filter) is not saved.
- **Lines tool today becomes:** the default tool of Utility view, no longer a tool in the normal build bar (a "Lines" button there just enters the view with the tool selected, so muscle memory still works).
- **Room tags today become:** the normal-view badge (11 s2.3 shrunk) plus the socket state in Utility view. Big text tags are removed from normal view.
- **Shortage Report link:** each report row gets "Show" (reuses the existing row action): it enters Utility view, pans to the room (or to the first unserved port), pulses its socket and the nearest open end or the overloaded segment. Closing the view returns camera and normal-view selection. The badge popover offers the same jump.
- **Touch:** U button is 48 px, thumb zone, bottom right. Drag draws as now with 48 px end handles; "Connect here" routes to the nearest port. Pinch-zoom works in both views. Sockets have 48 px hit targets in Utility view (the dim backdrop is not tappable, so no accidental taps). Two-finger tap exits. Hold-to-confirm on bulldoze.
- **Cost of D over A:** two render paths, an input-mode switch, badge set, camera-jump from the report. No new simulation.
- **Risk:** players may forget lines exist if they never open the view; the badges and Shortage Report are the answer, and the first no-power room auto-prompts "Open utility view" once (onboarding, dismissible).
- **Build size (rough, agent tasks):** about 7: (1) game-designer: 01 s4 edit for ports and view rules; (2) gameplay-programmer: port entry set and load pass; (3) ui-programmer: view toggle, input modes, touch; (4) ui-programmer: normal-view hide plus badges; (5) ui-programmer: ceiling lane, stubs, sockets, end caps in `lines_overlay.gd`; (6) ui-programmer: Shortage Report jump; (7) QA: tests plus screenshots in `production/qa/evidence/`; art-director task for badge, socket and X-ray look runs alongside. A alone is about 3 (tasks 1, 2, 5).

## 2. Option A: Ports and tap stubs (keep the grid)
- **Rule:** every room has two **ports** per utility: its edge cell and the cell just outside it. Connected iff a branch or tap cell of that utility sits on a port. A branch passing through crosses both ports. A branch ending mid-room does not connect (open end cap, hint above). No branch on the floor: NONE, empty socket, "Draw a line here". A riser on a floor without a tap does nothing.
- **Multi-width:** only the ends count; plug at the end the solver path arrives at (lower cell id on ties). **Multi-floor:** ports on any occupied floor. **Next to a shaft:** the outside port is the tap cell, zero-length stub.
- **Reads (standalone A, no utility view):** ceiling cable, 12 px stub to a plug on the wall edge, lit plug = served, socket = unserved, slashed = down.
- **Solver:** small (entry cells become the port set). **Save:** none. **Touch:** as now; 48 px handles; "Connect here" helper.

## 3. Option B: Auto-tap within reach
A room connects iff a branch or riser cell is within `tap_reach` N = 2 cells of a port on its floor; derived stubs of varying length. Less drawing, best touch of the grid options, but "who is connected" depends on a number the player must learn, moving a room can silently connect or disconnect it, and free reach weakens the 03 branch-cell economy. Solver medium (virtual tap edges). Save none.

## 4. Option C: Service corridor per floor
Only risers; a floor with a riser cell is fully served, drawn as one lane with a stub per room. Cleanest picture, least player decision. Solver large (branch layer, `cap_branch`, auto-branch 01 s12, mesh play go; ADR-0001 superseded); save v5 with migration. Removes the drawing game Tsuda asked for in 01.

## 5. Comparison
| | Draw effort | Rule clarity | Hidden cabling | Solver | Save | Touch | Build |
|---|---|---|---|---|---|---|---|
| D (+A rule) | as now, in own view | exact | yes | small | none | good | ~7 tasks |
| A | as now | exact | no (ceiling lane) | small | none | good | ~3 |
| B | less | depends on N | no | medium | none | very good | ~5 |
| C | least | trivial | no | large | large | best | ~10+ |

## 6. Recommendation: D, with A's port rule inside it
D answers Tsuda's direction directly (cabling hidden in the background, drawn in its own view, machinery stays visible) and A's rule fixes the connection complaint. It needs no model or save change. Ship `tap_reach` = 0 as a data knob in `utilities.json` so B can be tried later without redesign. C stays rejected: it deletes the drawing game and breaks saves.

**Decisions for Tsuda**
1. **Utility view (D) vs A only.** D (recommended): hidden cabling plus a toggled view, about 7 tasks. A only: lines stay visible in the ceiling lane, about 3 tasks.
2. **Dead end mid-room.** Not connected, shown with an open end cap and hint (recommended), or stays connected as today (no load-pass change, but the join stays ambiguous).
3. **Tier I auto-branch.** Routes to the nearest port in the ceiling lane (recommended), or stops at the room footprint as today.

Hand-offs: game-designer (01 s4 ports, view rules); art-director (badge, socket, plug, X-ray look); ui-programmer (`lines_overlay.gd`, toggle, badges, report jump); gameplay-programmer (port entry set, load pass); accessibility-specialist (badge shapes, reduce-motion, gamepad Y).

## 7. Summary
1. New top option D: a Utility view (`U` / button / touch) dims the tower; lines, risers and room sockets live there; normal view shows only plants, shaft machinery and state badges.
2. A's port-and-stub rule is the connection rule inside the view; recommendation is D with A's rule.
3. Overlay only: `LineNetwork`, solver and save unchanged apart from A's small port-set change and a one-time load pass.
4. Lines tool becomes the view's default tool, tags become badges, Shortage Report rows jump into the view; touch has 48 px toggle and sockets.
5. Build about 7 agent tasks (A alone about 3); file: /home/user/OpenTower/design/utilities/12-routing-and-connections.md
