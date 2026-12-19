# AR-030: Glossy 3D UI icon set (replaces code-drawn and legacy placeholder glyphs)

- **Status:** proposed (pilot of 6 first; nothing delivered). Next free number after AR-029.
- **Why:** Chrome icons are still placeholders. `GlyphIcon` (`src/ui/menu/glyph_icon.gd`) draws a dark disc, gold ring and a polygon glyph for the main menu. The HUD tool column, speed keys and overlays button use the old Codex PNGs in `assets/ui/icons/` (`_icon()` in `src/ui/hud.gd`), and `_add_tool` falls back to a text label when a PNG is missing. Facility cards already have glossy art (`ui_btn_build_<name>_<state>_64.png`) and are NOT part of this request.
- **Direction:** `design/ui/ui-glossy3d-alignment.md` section 5 (glossy filled icons, brass rims) and section 6 (every state carries colour AND a distinct shape); `design/art-bible.md` for lighting and materials. Neutral look: charcoal and brass, cream plates, small jewel accents.
- **Unverified in this brief:** the code uses only the ids below that I could read. The top-bar stat icons (funds, population, report) and the attention-log state icons are proposed from the plates in `hud.gd` (`_stat_plate`, `_report_button`); I did not find an attention-log source file that draws glyphs. Confirm with the UI programmer before the full batch.
- **Deliver to:** `assets/sprites/glossy/ui/` on branch `codex/glossy-ui-icons`. Wiring is a separate UI story (`_icon()` lookup, `GlyphIcon` replaced by a TextureRect, `PENDING_ART_IDS` untouched).

## Files and sizes

- `icon_<id>_64.png`: 64 x 64 master, shown at 32 px on 2x screens and downscaled to 24 px for tool buttons.
- `icon_<id>_32.png`: 32 x 32 hand-simplified variant (fewer details, thicker rim) for 16 px at 2x and any chip under 24 px. Not an automatic downscale.
- PNG, sRGB, straight alpha, **fully transparent background**, no baked drop shadow outside the 2 px safe margin. Lowercase ids, underscores only.
- One state per file. Hover and disabled are made in code (brightness and desaturation), so no `_hover` or `_disabled` variants.

## Icon list (33 ids)

| Group (source) | id | Meaning / metaphor |
|---|---|---|
| Menu (`menu_model.gd`) | `play` | Continue: right-pointing filled triangle |
| | `tower` | New tower: stepped tower silhouette with lit windows |
| | `folder` | Load tower: open folder |
| | `sliders` | Options: three sliders |
| | `book` | How to play: open book |
| | `exit` | Quit: door with arrow out |
| Tool column (`hud.gd` `_add_tool`) | `inspect` | Select and inspect: magnifier |
| | `bulldoze` | Demolish: dozer blade |
| | `move` | Move a placed room: four-way arrows |
| | `pan` | Pan camera: open hand |
| | `lines` | Utilities view: pipe and cable run |
| | `undo` | Undo: curved back arrow |
| Top bar | `pause` | Pause: two bars |
| | `fast` | Speed 2: double chevron |
| | `faster` | Speed 3: triple chevron |
| | `overlays` | Overlay menu: stacked layers |
| | `funds` | Funds: coin stack |
| | `population` | Population: two figures |
| | `report` | Tower report button: clipboard with chart |
| Report tabs | `overview` | Overview: bar chart on a plate |
| | `shortages` | Shortages: empty-slot box with a gap mark |
| Attention log | `info` | Info: "i" in a round teal jewel |
| | `success` | Success: check in a green jewel |
| | `warning` | Warning: triangle with "!" in an amber jewel |
| | `alert` | Alert: octagon with "!" in a red jewel |
| Build tabs (`facilities.json` tabs) | `tab_structure` | Structure: beam and slab |
| | `tab_work` | Work: desk and monitor |
| | `tab_living` | Living: bed and window |
| | `tab_food` | Food and Shops: cup and awning |
| | `tab_transport` | Transport: lift car in a shaft |
| | `tab_hotel` | Hotel: key and bell |
| | `tab_services` | Services: wrench and shield |
| | `tab_visitors` | Visitors: ticket and star |

Build tabs currently reuse the first facility icon of each tab (`hud.gd` line ~898), so these 8 are new art at 24 px display.

## Look rules

- **Form:** a chunky glossy 3D object, three-quarter-front view, centred, filling about 80% of the canvas. No text, no letters except the "i" and "!" glyphs inside jewels. Original design only; no other games' icons.
- **Rim:** every icon sits on or carries a brass rim (`#E3C56F` hi, `#C9A24A` mid, `#7A5F22` lo), 3 px at 64 and 2 px at 32.
- **Body material:** charcoal (`#4A5262` / `#3B4250` / `#2B303B`) for plates and discs, cream (`#F4EFE6` / `#DDD2BC`) for the main symbol so it reads against dark chrome. Ink `#2E2A24`, never pure black.
- **Jewel accents:** at most one small accent per icon, under 15% of the area. Teal `#2FA7A0` info, green `#3F9E6B` success, amber for warning, alert red only on `alert`, burgundy `#7A2E3A` and navy `#2F4A7A` for category marks. Shape carries meaning too, per section 6: jewels are round (info), square-ish check (success), triangle (warning), octagon (alert).
- **Lighting:** one soft key light from the upper left, a small specular strip on the upper left of the rim, a darker lower-right edge, a soft ambient-occlusion contact line. Identical angle across the whole set. Plain rendering, no glow outside the silhouette.
- **Consistency:** equal visual weight and the same rim and bevel radius on all icons; the six menu icons share a round disc plate; tool, top bar and tab icons may be free silhouettes inside the same rim style.

## Readability and acceptance checks

1. Each icon reads at **24 px** against both charcoal `#3B4250` and cream `#F4EFE6` backgrounds. Preview: all 33 in a grid at 64, 32 and 24 px (nearest and bilinear) on both backgrounds.
2. Silhouette test: fill the alpha as solid black at 24 px; neighbours in the same group (for example `fast` vs `faster`, `info` vs `warning` vs `alert`, `move` vs `pan`) stay distinguishable by shape alone.
3. Greyscale and colour-blind (protan/deutan) preview: the four attention icons still differ by shape.
4. Files: exact sizes, RGBA, alpha is 0 in the corners and no semi-opaque fringe halo (check at 2 px border), no content within 2 px of the edge.
5. Colours eyedropped against the tokens above; no pure black, no neon.
6. Naming matches `icon_<id>_64.png` and `icon_<id>_32.png`; 66 files for the full set.
7. Existing `ui_btn_build_*` art and the `tests/unit/tower/hud_glossy_icons_test.gd` expectations stay untouched.

## Pilot first (6 icons, both sizes)

`play` (menu disc, simple filled shape), `bulldoze` (complex tool silhouette), `funds` (top bar metaphor and gold-vs-brass check), `overview` (report tab, chart detail at 24 px), `alert` (jewel shape and the only red), `tab_living` (build-tab scene object).

1. Codex generates the 6 only, then a preview `production/qa/evidence/ui_icons_pilot.png`: 64, 32 and 24 px on charcoal and cream, plus placed in a mock tool button, top-bar chip and tab.
2. Codex reports and **waits for go-ahead** (art-director review: set consistency, rim weight, 24 px read, jewel use; Tsuda signs off).
3. Then the remaining 27 ids in two batches: A = menu, tools, top bar; B = report tabs, attention, build tabs. Report after each.

## Open points for Tsuda

- Are the proposed top-bar and attention icons wanted, or keep text there?
- `play` is shared by Continue and the speed key; one icon or a separate speed variant?
- Facility ids still pending art (`power_station`, `water_pumphouse`, `utility_shaft`) belong to a separate `ui_btn_build_*` request.
