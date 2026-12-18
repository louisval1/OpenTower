# Utility visuals: redraw proposal

Author: art-director. Status: proposal only, nothing edited. Inputs: evidence `lines-tool-cloud-capture.png`, `lines-room-tags-cloud-capture.png`, `design/utilities/05-art.md`, `assets/data/facilities.json`, `src/ui/lines_overlay.gd`.

## 0. Assumptions (plain)
- Tsuda has **not said what bothers them**. The coordinator is asking. Everything below is my reading of the screenshots; if the answer is narrower (say, only the plant rooms), cut the rest.
- The approved Glossy 3D look and `05-art.md` still stand (utility colours: power copper #D2842B, water sky #3B9AD9; amber = selection, red #D9534F = problems). The current build ignores most of that file.
- Scope is power and water only (data and gas are later waves).

## 1. What likely reads poorly now
1. **Plants are flat colour slabs.** Power Station is a mustard rectangle, Pumphouse a flat blue one, with tiny 8 px grey caption text. Next to the glossy rooms above they look like unfinished debug boxes. Likely the biggest offender.
2. **Power colour collides with the selection language.** Branches, the shaft, the plant and the Power tool button are all amber/yellow-orange (`#E0A526`), the same hue as selection and the toolbar highlight. Nothing says "wiring", it says "selected".
3. **Lines are flat bars.** The 7 floor branches are uniform 3 px orange strokes with no sleeve, clips or highlight. They cut through room art and the dark outline makes them look ruled-on, not mounted in the ceiling.
4. **The shaft is a tan stripe** with a clipped label ("ty 5"), unreadable as a service riser; it merges with the amber lines.
5. **Tags are noisy.** Every unserved room gets a red hatch fill, a black-pill text label ("No power") and a white cross badge, repeated on ~12 rooms. It shouts, against the calm, not-an-alarm principle in 05-art.md. The same screen also has green ticks and a yellow "Overloaded" label that crowds the room's own art.
6. **Overload and no-power are only distinguishable by hue** (yellow vs red), and "Overloaded" is the same colour as selection.
7. **Drawing mode:** the green placement ghost and tooltip are unrelated to the line colours, and the existing lines look identical in and out of the mode.

## 2. Proposed look

### 2.1 Line cells and risers
- **Normal view (ceiling zone, top 40 px, per 05-art s4):** power = braided copper cable in a ribbed dark sleeve, small clip every 64 px, 8 px tall, 1 px specular on top edge, soft drop shadow. Water = smooth sky-blue pipe, 8 px, flange ring every 64 px, specular stripe. Lanes fixed (power y 4-12, water y 14-22). No dark outline.
- **Drawing mode:** tower dims (about 35% desaturate, 40% darker). Lines redraw as clean 10 px glossy strokes with white edge highlight; dash patterns separate power (solid) from water (dashed). Placement ghost takes the active line colour at 50% with a copper or blue ring, not green. Valid = coloured, invalid = red #D9534F with a small X.
- **Riser/shaft:** 2 cells, brushed steel frame with visible interior, per-floor brackets. Built lines show as vertical runs in lanes (copper left, blue right); unbuilt lanes show empty brackets. No floor label inside the art; floor numbers live in the engine UI.

### 2.2 Plants and shaft rooms (basement)
- **Power Station** (20 cells, 1280x256 at 64 px/m): glass-fronted transformer with humming coils as story prop, switchgear cabinets, battery bank, cable drum, warm status lamps. Concrete wall #C9C5BD, copper accent, polished brass. 2 variants + glow mask.
- **Water Pumphouse** (16 cells, 1024x256): tall brass pressure vessel with gauge, pump pair, storage tank, valve wheel wall, copper manifold; sky-blue accent. 2 variants + glow mask.
- **Utility Shaft:** as 2.1 riser. Pictogram only (bolt, drop), no readable text. Stop using flat `color` fills in `facilities.json` as the room look; keep them as minimap and build-menu tints only.
- Build-menu icons: 64 px rounded tiles (transformer, pressure vessel, shaft bundle), 3 states.

### 2.3 Room tags and overload
Principle: **show state with shape and a calm dim, not red hatching and text.**
| State | Room treatment | Badge (32 px, top-right of room, pictogram, no text) |
|---|---|---|
| Served | none in normal view; faint copper/blue tap lamp on junction | small filled disc with bolt/drop, only in line view |
| No power | room dims about 35% (night-style multiply), no hatch | dark disc, bolt with slash, small red #D9534F rim |
| No water | same dim, bluish desaturation | dark disc, drop with slash, red rim |
| Overloaded | no dim; slow 2 s pulse of the junction lamp | **triangle with bar** (fault shape), warm white fill, copper edge (never amber) |
Text ("No power", "Overloaded") moves to hover tooltip and the Shortages report. Badges are shown in line view always, in normal view only for problems, and cap at one per room.

## 3. Codex art job list
Follow AGENTS.md: requests as files in `design/asset-requests/` (`Status: requested`), delivered on branch `codex/<topic>`, PNG sRGB, transparent, no text, original work. **Note:** AGENTS.md art rules still describe the older flat 128 px floor; 05-art.md and the art bible (64 px/m, 256 px floor, Glossy) win here, and AGENTS.md should be corrected or the request must say so explicitly. Proposed requests **AR-030, AR-031, AR-032** (AR-024 to AR-029 are taken; producer to confirm numbers). Pilot first: deliver one of each type, review, then continue.

| Req | Asset ids | Size | Count |
|---|---|---|---|
| AR-030 rooms (pilot: power) | `env_pwr_plant_l1p1/l1p2_1280`, `env_wtr_plant_l1p1/l1p2_1024`, each plus `_glow` | 1280x256 / 1024x256 | 8 |
| AR-030 | `env_riser_base/mid/mid_alt/top_128x256` | 128x256 | 4 |
| AR-031 lines | `env_line_{power,water}_{straight,end_cap,tee_down,elbow_to_riser,bracket}_64`, plus slab collar x2 | 64 x lane height | 12 |
| AR-031 | riser lane layers `env_riser_{power,water}_{base,mid,top}` | 128x256 | 6 |
| AR-032 UI | `ui_btn_build_{pwr_plant,wtr_plant,riser}_{normal,hover,disabled}_64`, `ui_btn_line_{power,water}_{normal,hover,disabled}_64` | 64x64 | 15 |
| AR-032 | `ui_badge_{no_power,no_water,overload,served}_32`, 2 states (world, lit) | 32x32 | 8 |
| AR-032 | `vfx_spark_burst_01..06_64` (optional, wave 2) | 64x64 | 6 |
Totals: 47 files core, 53 with sparks. Mechanical repeats (line pieces, icon states, badge states) can go to the batch rig; rooms stay single-prompt.
Engine side (technical-artist, not art): line stroke shader or sprite tiling, dim multiply, badge placement, removal of hatch and pill labels.

## 4. Questions for Tsuda
1. Which part bothers you most: the plant/shaft rooms, the lines themselves, or the red-hatch and label tags?
2. Do you want lines to look like real cables and pipes mounted in the ceiling (my proposal), or a clean schematic overlay like a transit map?
3. How loud should problems be: calm dimming with small badges (my proposal), or the current bold red warnings with text?
