# UI Alignment to "Glossy 3D-Rendered" v0.1

Status: proposal for Tsuda. Reviewed: `/mnt/project-files/art/glossy3d-sheet.png`, `design/ui/premium-look-brief.md`, `/mnt/project-files/ui-mockups/v3/hud-chrome-glass.png`. The art bible (other thread) wins on world rules; this doc covers chrome only. Hexes are eyeballed from the sheet at 50% size; re-sample with an eyedropper on the full-res plates before tokens freeze.

## 1. Verdict on current chrome
Dusk-violet frosted glass was built for a violet golden-hour world. The sheet is the opposite: saturated jewel walls, gold trim, warm polished wood, cream plaster. Violet glass would read as a foreign material and look washed-out and grey next to it. Keep what works (layout, hierarchy, minimal default HUD, tabular numerals, 1px discipline, elevation stacks). Replace the material: **frosted glass becomes deep lacquer with gold trim.** Retire `backdrop-filter` for panels (also cheaper). Superseded from the premium brief: 4.7 glass panel, 1.75px line icons, single sun-gold-only accent.

## 2. Palette (sampled from sheet)
| Token | Hex | Sheet source |
|---|---|---|
| lacquer-red / deep | `#A3202B` / `#6E1119` | office_openplan, snackbar_coffee walls |
| lacquer-blue / deep | `#2D3F9E` / `#18215F` | executive, lobby, noodle walls |
| lacquer-green / deep | `#1E7A4B` / `#0F4A2D` | studio, bakery, loft walls |
| gold-hi / gold / gold-lo | `#FFE08A` / `#E4AE45` / `#8F5F1C` | lamps, trim, rails |
| wood-hi / wood-lo | `#E8A55E` / `#8A4B22` | floors, bar counters |
| cream / cream-shade | `#F6ECDA` / `#CDBBA0` | floor_empty, lobby marble, fridges |
| ink (text on cream) | `#3A2418` | warm dark brown, never black |
| stage (screen bg behind panels) | `#343A47` | sheet backdrop, use for neutral menus |
| alert | `#FF4A2E`; success `#3FBF7F`; warning `#FFC93C` | state only, never decoration |

Default chrome base is **lacquer-blue** (calm, makes gold and the red/green rooms pop, and the lobby is already blue). Red = destructive/alert panels, green = confirm/income panels, applied as a panel "tint class", not mixed within one panel. One panel, one jewel.

## 3. Panel material: "lacquered jewel"
Recipe (blue example; swap the three vars per tint):
```
background:
  linear-gradient(180deg, rgba(255,255,255,.28) 0, rgba(255,255,255,0) 38%) top/100% 100% no-repeat, /* gloss sheen */
  linear-gradient(180deg, var(--jewel) 0%, var(--jewel-deep) 100%);
border: 2px solid transparent;
border-image: linear-gradient(180deg,#FFE08A,#E4AE45 45%,#8F5F1C) 1; /* or use border-radius via 2 stacked backgrounds, padding-box/border-box */
box-shadow:
  inset 0 1px 0 #FFF0B8,               /* gold lip highlight */
  inset 0 0 0 1px rgba(60,30,0,.55),   /* inner dark keyline under gold */
  inset 0 -14px 22px -10px rgba(0,0,20,.55), /* lacquer depth */
  0 2px 0 #5A3A0F, 0 8px 14px rgba(20,8,0,.45), 0 18px 32px rgba(20,8,0,.30);
```
- Rounded corners 10-14px (the rooms are softly modelled; no hard rectangles). Use two stacked backgrounds (`padding-box` jewel, `border-box` gold gradient) so the gold bevel keeps its radius.
- **Specular strip:** a `::before` 2-3px tall, 80% width, inset 4px from top, `linear-gradient(90deg,transparent,rgba(255,255,255,.7),transparent)`, radius 2px. One per panel, top only.
- Large panels: add an optional **brass corner cap** (SVG 14px quarter-curve) at top-left and bottom-right only. Skip if scope-tight.
- Content wells (lists, stat blocks) sit on **cream** inset cards (`#F6ECDA` to `#E9DAC0`, inner shadow `inset 0 2px 4px rgba(90,50,10,.25)`, ink text). This borrows the sheet's cream plaster and keeps dense text at max legibility; light-on-lacquer is for headers, numbers, buttons.
- Max one soft "light-pool" per panel (`radial-gradient` warm at top, 12% alpha). No grain/noise needed.
- Top bar: wide lacquer-blue bar with a continuous gold rail along its bottom edge, wood-hi to wood-lo thin strip optional as a "shelf" under it. Tool column: same material, shorter.

## 4. Buttons, tabs, cards (soft 3D depth)
All raised elements = jewel gradient + gold rim + a hard "lip" shadow (`0 3px 0 var(--lip)`) that gives the soft-3D key look.
| State | Look |
|---|---|
| Primary (gold) | `linear-gradient(#FFE08A,#E4AE45 55%,#C48A2C)`, ink text, specular strip, lip `#8F5F1C`, glow `0 0 12px rgba(255,200,90,.35)` |
| Secondary (jewel) | panel recipe at button scale, gold 1.5px rim, cream text |
| Hover | translateY(-1px), sheen +10%, lip grows to 4px |
| Pressed | translateY(2px), lip 1px, `inset 0 3px 6px rgba(0,0,0,.4)`, sheen removed |
| Focus | 2px cream outer ring + 4px gold glow (only 2px-stroke state, per brief) |
| Disabled/locked | see section 7 |
| Tabs | inactive: deep jewel, no gold rim, text 70%. Active: tab fuses with the content tray below (same jewel, gold rim open at the bottom), brighter sheen, gold underline cap. |
| Build cards | cream "nameplate" bottom third (name + price in ink) under a jewel top with the icon; selected = gold rim thickens to 3px plus warm glow and "PLACING" brass tag; hover lifts 2px. Price chip: recessed dark pill, gold text. |

## 5. Icons: glossy filled, gold-rimmed (decision)
**Pick: filled, softly modelled 3D-ish icons with a gold rim.** Justification: the world props (lamps, plants, chairs, appliances) are filled, shaded, outlined-in-darker-tone objects; a thin line icon set would be the single flat/"wireframe" element on screen and would break material consistency. Filled icons also hold small-size legibility better on glossy backgrounds and carry state through colour.
- Build-card icons (large, 40-48px): the room's own sprite crop or a stylised 3-tone SVG (base, shade, highlight dot), 1.5px dark-tinted outline, soft shadow beneath. Prefer reusing the world prop art, so card and room match for free.
- Utility icons (tools, top bar, 20-24px): single-colour filled glyph in a gold gradient (`#FFE08A` to `#C48A2C`) with a 1px `#5A3A0F` outline and a 1px top highlight, seated in a round or squircle jewel "button disc".
- Alerts use fill colour (red/amber discs) plus shape, never colour alone.
- Cost: needs a rebuilt icon set (about 40 glyphs plus ~25 card icons). Fallback if scope-tight: keep the current line glyphs but render them in solid gold on jewel discs for phase 1, flagged as interim.

## 6. Typography, toasts
- **Display:** a warm, slightly chunky rounded serif or soft slab for tower name, panel headers, big numbers (candidates: Fraunces SemiBold or Rozha One; confirm licence). Text fill: gold gradient with `text-shadow: 0 2px 0 #5A3A0F`. Matches the brass signs and gilt frames on the sheet.
- **UI/body:** keep the humanist sans (Lato-like), 500/700, tabular numerals. Cream `#F6ECDA` on lacquer, ink `#3A2418` on cream. No pure white or black. Min 13px body, 11px caps labels with +0.06em tracking.
- Contrast floor: 4.5:1 body, 3:1 for large/gold display text on jewel; verify per tint.
- **Toasts:** a "gilt plaque": cream body with a jewel left badge, gold rim, drop shadow, slides in with a small overshoot. Severity = badge jewel (green good, amber warning, red alert) plus icon shape; alert toasts get a 2s pulsing rim glow and stay until dismissed, info toasts 5s. One toast visible at a time (brief section 6). Fire/danger banner: full red-lacquer bar with hazard-gold striping, the only place red fills a wide area.

## 7. Locked / unaffordable stay readable
Glossy plus saturated makes "greyed out" ambiguous, so we never rely on opacity alone.
- **Locked** (tier/requirement): desaturate to 35% (`filter: saturate(.35) brightness(.8)`) but keep text at full contrast; gold rim becomes dull bronze `#6E5A3A`; no sheen strip; a brass **padlock badge** top-right (filled, 16px) plus a one-line reason in the card ("Tier III"). Diagonal hatch overlay at 8% as a texture cue (colour-blind safe).
- **Unaffordable:** card stays fully saturated and lit (it is buildable later); only the price chip turns alert-red fill with cream text plus a "short $X" tooltip. Red is the single signal; shape cue is the chip's warning glyph.
- **Blocked placement:** red prohibition badge (as v3), card rim red.
- Never lower body-text contrast below 4.5:1 on disabled states; the reason text must always be legible.

## 8. Screens follow the system
- **Main menu:** the hero tower plate is the backdrop, with a vignette in warm brown (not violet). Title in the gold display type on a large lacquer-blue "marquee" panel with brass corner caps; menu entries are stacked jewel buttons (Play = gold primary, others jewel secondary, Quit = red tint, one per jewel colour rule). Optional strip of the sheet's room cutaways as a decorative frieze.
- **Build menu:** tray = lacquer-blue panel with wood-hi/lo shelf strip as the card ledge (cards "sit" on the wood floor line; echoes room floors). Category tabs as 4. Cards as 4. The helper line sits on a cream strip. Category jewel colour optional later (Work = blue, Living = red, Food = green), as a card top-tint only.
- **Info panels:** header band in the room's own jewel (office = red/blue per variant, food = green) with gold display title; body on cream content wells with ink text; stat bars are glossy tubes (dark recess, jewel fill with top specular, gold end cap); destructive actions at the bottom as red-tint buttons. Attention list rows = cream rows with jewel icon discs, 2 to 4 words per row (brief section 6).
- **HUD frame:** keep v3 layout and positions; swap material only. Floor ruler on the right becomes a brass rail with engraved ticks. Speed control = three jewel keys, active = gold.

## 9. Implementation notes and risks
- All CSS/SVG: gradients, inset shadows, one pseudo-element specular strip per element, SVG icon symbols with shared gradient defs. No filters on panels except `drop-shadow` on icons. `box-shadow` stacks up to 5 layers, cheap when static.
- Tokens: `--jewel`, `--jewel-deep`, `--gold-hi/-/lo`, `--lip`, `--cream`, `--ink` in the single `ui-tokens` file; the tint classes `.tint-blue|red|green` swap three vars.
- Risk 1, **gaudiness**: gold everywhere flattens hierarchy. Rule: gold only on rims, primary actions, display numbers and the selected state; never fill large areas with gold.
- Risk 2, **UI competes with the world**: the world is already maximal-saturation. Mitigate with a calm default (one blue panel colour, cream wells), small panel footprint, and summoned secondary panels.
- Risk 3, **icon rebuild cost**: see section 5 fallback.
- Acceptance: retained screenshots (top bar, tool column, build tray, info card, toast, main menu, a locked and an unaffordable card) in `production/qa/evidence/`, plus a grayscale check that states (locked, selected, unaffordable) remain distinguishable.

## 10. Decisions for Tsuda
1. Lacquer-blue as default panel jewel (red/green as tint classes)? Recommended.
2. Filled glossy icons (recommended) vs interim gold-on-disc line glyphs?
3. Cream content wells for dense text inside lacquer panels? Recommended for legibility.
4. Confirm display typeface (needs licence check).
