# Utilities and Maintenance: art needs (Glossy 3D cutaway)

Author: art-director. Input: `design/utilities/BRIEF.md`, `design/art-bible.md` (s2-s11, s13), `design/asset-requests/` (AR-005, 014, 018, 023), existing `assets/sprites/glossy/` (cleaning crew rooms and cleaner sheets already exist). Design only; nothing generated. Sizes follow the 64 px/m, 256 px floor, slot width = cells x 64 rule. All footprints below are **proposals for the game-designer**: if a width changes, only the sprite width changes.

## 1. Style rules for this feature
- Same bible: calm walls, rich props, one specular, no outlines, no text, no readable signs. Pictograms only (a drop, a bolt, a flame, a wifi-free "signal arcs" glyph). Originality rule applies.
- **Utility colours** (props and lines only, never walls). Colour is never the sole signal: each line also has a fixed silhouette.

| Line | Colour | Silhouette (so it works for colour-blind players and at 25% zoom) |
|---|---|---|
| Power | copper-orange #D2842B | thick braided cable in ribbed sleeve, clips every 64 px |
| Water | sky blue #3B9AD9 | smooth round pipe with a flange ring every 64 px |
| Data | violet #7B5CC4 | thin flat cable tray with a dotted lid |
| Gas | olive-lime #9BB83A | pipe with a diagonal stripe band and a small valve wheel |

- Signal amber (selection) and alert red #D9534F (problems) stay reserved. Copper-orange is deliberately darker and redder than amber; check it next to the selection ring in the first mock.
- Outage reads as **dim and quiet, not alarming** (design principle: real, not a sim). Red is used only on the small fault badge and emergency lamp.

## 2. Utility plant rooms (basement, fixed footprints)
Each is a normal room slot: layers `back_wall`, `props_back`, `props_front`, `floor`, `slab_cut`, plus `_glow` mask. Below-ground family "Services": concrete-painted wall #C9C5BD base / #A9A59D wainscot, plant-room floor tone from AR-014 (match, do not invent), one hue accent per line. 10-15 props, story prop each, walking band clear. Brass and steel, polished.

| id stem | Proposed cells | Size | Story prop | Core props |
|---|---|---|---|---|
| `env_pwr_plant` | 16 | 1024x256 | glass-fronted transformer with humming coils | switchgear cabinets, battery bank, cable drum, breaker wall, warm status lamps |
| `env_wtr_plant` | 14 | 896x256 | tall brass pressure vessel with a gauge | pump pair, storage tank, valve wheel wall, drain grate, copper manifold |
| `env_dat_plant` | 10 | 640x256 | server rack with a calm blinking light strip | 3 racks, patch panel, cooling unit, cable ladder |
| `env_gas_plant` | 10 | 640x256 | meter with a spinning dial | regulator, safety cage, vent stack, shutoff wheel, warning pictogram plate (no text) |

- Variants: **2 per plant** (l1p1, l1p2: different layout and tint, as the existing Plant Room and cleaning crew). A third layout later (AR-023 batch B logic).
- Glow masks: per variant; status lamps, gauge faces, rack strips. Peak 75%. A plant that is **off** (fault) uses the engine to drop its glow, no extra art.
- The existing tier III `plant_room` (boilers) stays as is. **[D] Plant Room link:** (a) keep it as heating and power-cut buffer, separate from `env_pwr_plant`; (b) retire it into the power plant. Recommend (a): no art loss, its two accepted variants stay.

## 3. Riser (service shaft)
- Proposed 2 cells wide (128 px) x 256 per floor, stacked like the lift shaft: brushed steel frame, a visible interior, one wall lamp per 4 floors. Lines show **only if built**: a bare shaft shows empty brackets, so the player sees what is missing.
- **Layered per floor** so the engine composes it: frame, then up to four line layers (power, water, data, gas), each a vertical run in a fixed lane (x offsets 20 / 46 / 72 / 98 px, 14 px wide).
- Pieces: `base` (basement, connects into plants with an elbow), `mid` (repeats), `top` (cap), plus `mid_alt` frame (2 looks so long stacks do not repeat; never same alt on adjacent floors).
- **[D] Riser vs lift shaft:** (a) separate 2-cell riser (cleaner art, own footprint), (b) lines run through the Service Lift shaft (4 cells, no extra footprint, busier art). Recommend (a): readable at 25% zoom, lines remain visible when the lift is absent.

## 4. Line visuals
**Cutaway (the world):** the player-drawn horizontal branch on each floor runs in the **ceiling zone**, the top 40 px of the interior, above the 130 px wall-art line and far from the walking band. Four fixed lanes (power y 4-12, water y 14-22, data y 24-30, gas y 32-40) so any combination stacks without overlap. Drawn over `back_wall`, under people, over `props_back` only where they do not touch lamps. **Risk:** room sprites carry pendants and ceiling downlights in this strip; either room art keeps the top 40 px bare (new rooms) or lines sit in front (accept overlap on old rooms). **[D] Ceiling strip:** (a) lines in front of existing art (no regen), (b) regenerate rooms with a bare strip. Recommend (a) now, (b) only for new rooms.

Modular pieces per line, tile 64 px wide x lane height: `straight`, `end_cap`, `tee_down` (tap to the junction box), `elbow_to_riser`, `bracket`. 5 pieces x 4 lines = 20 sprites. Slab pass-through collar: 1 per line (4).

**Overlay (utility view toggle):** the tower dims (35% desaturate, 40% darker, cutaway still readable). Lines redraw as clean, flat-glossy 10 px strokes in the line colour (engine-drawn from the same lane data, with a 6 px white-ish edge highlight sprite for the stroke cap). Each demand point (room, floor tap) gets a 32 px node badge: **filled disc = served**, **ring = unserved**, **triangle with bar = fault**; plus a tiny line glyph. Filter chips for the four lines. Lane shape differences stay as dash patterns (solid power, dashed water, dotted data, dash-dot gas). No new tower art needed beyond the badges.

## 5. Junction boxes
One box per line per floor, at the riser side, 48x64 px, mounted at 100-164 px height on the wall, above the walking band's props. Brushed grey housing in the line colour band, hinged lid, pictogram on the lid, two small lamps. States (3): `ok` (steady lamp), `fault` (lid ajar, dark lamp, tiny red badge), `off` (no lamp). 4 lines x 3 states = 12. A combined panel (all four, 96x64) when 2 or more lines share a floor: 1 shell with 4 lamp slots (engine lights them), 1 sprite plus 4 lamp overlays.

## 6. Outage visuals (calm, with warning)
- **Warning (before):** flicker only. Engine alpha-flickers the floor's `_glow` masks and ceiling light pools, 2 to 3 irregular dips per game minute. Needs no art.
- **Dark floors:** engine multiply on the affected floors using the night keyframe style (about 55% darker, not black, the cutaway must stay readable) plus a **small emergency lamp** sprite (24x24, red-tinted lens, soft red pool 128x64, additive, peak 45%) near each floor's riser. Windows keep their normal day or night state.
- **Sparks:** `vfx_spark_burst` 6 frames, 64x64, warm white and copper, at the junction box on onset and again during repair. Soft, brief, no explosion.
- **Water leak:** drip pipe segment (cracked pipe variant of the water `straight` piece), `vfx_drip` 4-frame loop 16x48, puddle `env_puddle_s/m/l` (64x16 / 128x20 / 192x24, flat, in the floor strip; stays under the 40 px prop rule), wall stain 96x96 (2 variants). Wet puddles pause nothing visually; people step around them (engine).
- **Gas leak:** faint haze: `vfx_gas_haze` 6-frame loop 128x96, olive-lime at 25% opacity, soft; **no fire or explosion art** in v1 (pillar: calm). A pictogram badge conveys urgency.
- **Data outage:** screens in rooms go dark through glow-mask removal (engine), a 24 px "no signal" pictogram badge above monitors in offices (1 sprite).
- **Restored:** `vfx_restore_pulse` 8 frames, 128x128 soft ring from the junction box, glow masks fade back over 2 s.
- **Fault badges** (world, 32 px): no power, no water, no data, no gas (pictogram plus shape), 4 sprites; shown over the floor's riser tap and tenant windows.

## 7. Maintenance rooms
Family "Services": warm grey #C5C0B9 wall for technical, pale teal #BCD6D8 for cleaning (cleaning crew colour #7FB7BE stays its icon hue). Add a **Services** row to art bible s3 when approved.

**Technical Maintenance Office** (proposed id stem `env_maint_tech`, 14 cells = 896x256, same footprint as Cleaning Crew and Security Post). It covers all trades; the interior shows each trade's gear so a single room reads as the home of electricians, plumbers, data and gas techs.
- 3 layouts x 2 prop sets = **6 variants**, the bible target. Story props: coiled cable spools (electric), pipe wrench rack (water), patch cable cabinet (data), valve test bench (gas), dispatch map board with blank pins, radio charging dock.
- Common props: workbench, tool wall with silhouettes (no text), locker row, stepladder, parts shelves, kettle and mugs, 4 uniform hooks, a visible dispatch board lamp that lights when a crew is out (glow mask).

**Cleaning variant** (Cleaning Crew widened): keep `env_cleaning_l1p1/l1p2_896` (delivered), add **l2p1, l2p2, l3p1, l3p2 = 4 new, 6 total**. Story props: cart bay, linen shelves, mop bucket sink, washing machine and dryer, supply cage, bubble-filled tub. Existing icons `ui_btn_build_cleaning_*` stay.

- **[D] One technical room or one per trade:** (a) single technical room (recommended; fewer slots, one icon, one staff pool visual), (b) four trade rooms with their own interiors (4x art, clearer for upkeep planning, 24 more variants), (c) one technical room now, trade-specific interior variants (sets by trade) later. Recommend (a), pushing (c) as a wave 3 choice.
- **Night:** glow masks per variant (window, task lamps, dispatch lamp), as AR-011.
- **Vacant:** engine desaturate and dust veil (art bible s8); no twins.

## 8. Staff characters
Bodies from the four AR-006/008 bodies, original uniforms, readable at 25% zoom by cap and vest colour.

| Trade | Uniform | Cap or helmet | Tool in hand |
|---|---|---|---|
| Electrician | graphite coverall, copper-orange hi-vis band | white hard hat | tester and small toolbox |
| Plumber | blue-grey coverall, sky-blue band | blue cap | pipe wrench, bucket |
| Data tech | violet vest over grey shirt | headset | tablet-like blank panel, cable roll |
| Gas fitter | olive coverall, lime band | white hard hat | valve key, small gauge |
| Cleaner (exists) | teal tabard (match `char_staff_cleaner1/2`) | none | mop, spray |

- Sheets: **2 characters per trade** (different body, skin, hair) so a crew does not look cloned: 8 new sheets plus existing 2 cleaners. A third cleaner sheet later.
- Format as AR-018: 16 cells of 96x128, right-facing, baseline 124. File `char_staff_<trade>N_anim_sheet_96x128.png`. Cells 0-7 walk (baked tool carry), 8-9 idle, 10-11 wait. Cells 12-15 are replaced by a **second sheet** `char_staff_<trade>N_work_sheet_96x128.png` (below).
- **Work sheet (16 cells):**
  - Technical: `repair_wall` 4 (standing, panel open, tester), `repair_ceiling` 4 (on a stepladder, arms up), `repair_floor` 4 (crouching at a pipe), `report` 2 (radio at ear), `done` 2 (packs the toolbox). 
  - Cleaner: `mop` 4, `wipe` 4 (surface), `sweep` 4, `bag` 2, `rest` 2.
- **Props (separate sprites):** stepladder 96x128 (open, 2 variants; closed 32x128 carried), toolbox 48x32, bucket and mop 64x64, **cleaning cart** 128x112 (pushed in the walk, 3 variants: sheets, supplies, bin), wet-floor pictogram sign 48x64 (no text; yellow with icon; amber check vs selection), cable drum 64x64, trash bag 32x32.
- **Cart push walk:** `char_staff_cleanerN_cart_walk_8_160x128` (the cart is part of the frame, so people do not drift off it).
- **Service lift and stairs:** staff use the existing lift and stairs art; the cart occupies the lift cab as a 128x112 overlay sprite (stand-still frame 1). No teleporting, per the brief.

## 9. Icons
64 px tiles, glossy miniature of the story prop on a rounded tile, family hue S 40%, states `normal`, `hover`, `disabled` (the selected ring is engine-drawn), per AR-004. Naming `ui_btn_build_<id>_<state>_64.png`.

| Group | Icons (each 3 states) | Count |
|---|---|---|
| Plants | pwr_plant (transformer), wtr_plant (pressure vessel), dat_plant (rack), gas_plant (meter) | 12 |
| Shaft and tools | riser (cable bundle in a steel frame), line_draw tools 4 (power, water, data, gas), line_erase | 18 |
| Maintenance | maint_tech (wrench and cable), cleaning (exists, keep) | 3 |

Overlay and HUD icons (single state, 48 px, white glyph on tile, with a lit variant): utility view toggle, 4 line filters (on/off = 8), fault list, crew status (idle, travelling, working), cleaner status (3), "restored" check. About 22 sprites. Badges (32 px) as section 6: fault x4; extras: wrench (repairing), mop (cleaning), dirty-room mark.

## 10. Effects list (summary)
`vfx_spark_burst` 6f; `vfx_drip` 4f loop; `vfx_gas_haze` 6f loop; `vfx_steam_leak` 6f loop 64x96; `vfx_restore_pulse` 8f; `vfx_repair_glow` 6f (soft, warm, welder-free); `vfx_dust_puff` 5f (cleaning); `vfx_bubbles` 4f; `env_floor_wet_sheen` 256x24 (cleaned floor, 2 s fade); 3 puddle sizes; 2 stains. Flicker, dim, glow fades and overlay dimming are engine or shader work (technical-artist), not sprites. Frame rates 8 to 12 fps, in line with the "10x look" pace.

## 11. Audio cues for the audio director (visual mood: calm, lived-in, no alarms)
Idle loops: transformer hum, water pump thrum, server fan, gas regulator tick, shaft air. Events: lights flicker buzz (soft), breaker thunk and power-down, spark crackle, pipe burst hiss then drip loop, faint gas hiss, screens power-off click. Staff: footsteps on service lift, wrench clank, ratchet, panel lid, radio chirp on dispatch, ladder creak, cleaning (mop slosh, bucket, cart wheel squeak, spray, vacuum). Resolution: relay clack and lights ticking on, pump spin-up, restore chime. UI: line draw tick per cell, connect snap, invalid thud, overlay toggle whoosh, new-fault soft notification. Cues only; layers, ducking and triggers are the audio director's call.

## 12. Asset list, counts and waves
Counts are files (glow masks counted where shown; day file plus glow = 2).

| Wave | Content | Ids and sizes | Files |
|---|---|---|---|
| **W1** (prove the look) | Riser frame (base, mid, mid_alt, top) 128x256; 4 line layers x 3 pieces; ceiling pieces for power and water only (10 + 2 collars); junction boxes 12; fault badges 4; spark, drip, puddle; **one plant (power) 2 variants + glow**; **icons for power plant, riser, power and water line tools** | as above | about 70 |
| **W2** | Remaining plants (water, data, gas: 2 variants + glow each = 12), data and gas ceiling pieces (10), technical maintenance 6 variants + glow (12), cleaning l2 and l3 (4 + glow = 8), staff: 8 sheets walk + work (16), props (12), remaining icons (about 40) | | about 120 |
| **W3** | Gas haze, steam, restore pulse, repair glow, wet sheen, combined panel, cart push sheets (3), third cleaner, third plant layouts, stains, overlay icons, optional trade-specific maintenance sets | | about 40 |

Overall about 230 files. Pilot rule: after W1 deliver one of each type, review, then continue (as AR-018).

**Codex / Bigrig approach:** Codex ("Jarvis") works from the template in art bible s13 with these additions: line colour hex, lane y values and the "no text, pictogram only" rule. "Bigrig" is not defined anywhere in the repo, so I assume it is the batch or automation rig; if it is, use it for **mechanical repeats only** (line tile pieces, junction states, icon states, recolours of walk cycles), and keep rooms, riser pieces and character sheets as single-prompt Codex jobs with a pilot first. Order: icons first (cheap, fast review), then riser and line tiles (they set colour and lane contract), then the power plant as pilot room, then staff pilot (`electrician1` only), then the rest. File requests: AR-024 (plants and riser), AR-025 (lines, junctions, effects), AR-026 (maintenance and cleaning rooms), AR-027 (staff) to be raised by the producer when the GDD is approved. Use `assets/sprites/glossy/` subfolders: `rooms/`, `ui/`, `people/`, `fx/` (new), `utilities/` (new, for riser and line tiles). Naming per art director convention, e.g. `env_riser_mid_128x256.png`, `env_line_power_straight_64.png`, `ui_btn_build_pwr_plant_normal_64.png`, `vfx_spark_burst_01..06_64.png`.

## 13. Open choices (summary)
- **[D1] Plant Room link:** (a) keep and separate, (b) merge. Recommend (a).
- **[D2] Riser:** (a) separate 2-cell, (b) through the service lift shaft. Recommend (a).
- **[D3] Ceiling strip:** (a) lines in front of existing rooms, (b) regenerate with a bare strip. Recommend (a).
- **[D4] Maintenance rooms:** (a) one technical room, (b) four trade rooms, (c) one now plus trade sets later. Recommend (a) then (c).
- **[D5] Cleaning:** (a) Cleaning Crew becomes the cleaning variant (existing 2 variants kept, 4 added), (b) a new separate cleaning room. Recommend (a).
- **[D6] Ageing lines:** show visual wear (patina tint, 2 stages, engine modulate only, no new art) or no visible ageing. Art cost is near zero, so it follows the designer's call on the mechanic; recommend the 2-stage tint only if ageing is adopted, as a readable hint before a failure.
- **[D7] Gas leak severity:** (a) haze and pictogram only, no fire, (b) later fire event art. Recommend (a).
- **[D8] Footprints:** widths in section 2, 3 and 7 are proposals; final widths are the game-designer's.
- **Art bible follow-up:** add the Services family row and the utility colour table to s3 and s6 once approved.
