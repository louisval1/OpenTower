# OpenTower UI Visual Direction (style-neutral, v0.1)

> SUPERSEDED (2026-12-17) by `design/ui/ui-glossy3d-alignment.md` (neutral charcoal-and-brass panel look, Tsuda's decision). Kept as archive; do not rewrite.

> Status: draft by art-director for Tsuda. Source inputs: `design/GDD.md` §11 (Interface), §12 (Art direction), `design/asset-requests/AR-004-build-bar-icons.md`.
> Art style is NOT chosen. This document defines structure, metrics, roles and states that hold for every style. Section 10 gives the per-style skin deltas. A mockup builder renders the neutral version first (sections 1-9), then applies one skin at a time (section 10).
> Original IP: no layout, icon, glyph or colour scheme is copied from SimTower or any other game (see section 6).

---

## 1. Principles

1. **Style lives in the skin layer, never in the structure.** Grid, hierarchy, hit sizes, state logic and semantic colour roles are fixed. Skins change surface (frame, texture, ornament, type, motion) only.
2. **The tower is the hero.** UI frames the cutaway; it never covers more than about 30% of the 1920x1080 viewport at default dock widths. Docks are collapsible.
3. **Never colour alone.** Every semantic colour is paired with an icon shape or pattern (GDD §12). Passes a greyscale test.
4. **Readable at all zooms and scales.** Authoring is 1920x1080 at 100% UI scale. Must reflow to 1280x720 and 1024x600 (GDD §11) by the rules in section 2.4.
5. **Two registers:** *chrome* (frames, buttons, decoration; skinnable) and *data* (numbers, graphs, overlays; kept clean and high-contrast in every skin).

---

## 2. Layout grid (1920 x 1080 reference)

### 2.1 Base unit
- Base unit **U = 8 px**. All margins, paddings, sizes are multiples of 4 px (half-unit allowed only for line weights and icon-internal detail).
- Safe margin to screen edge: **16 px** for floating elements; docks sit flush to the edge with their own inner padding.
- 12-column grid inside each dock/window, 16 px gutters (windows) or 8 px (docks).

### 2.2 Screen regions

| Region | Rect (x, y, w, h) | Contents |
|---|---|---|
| Top bar | 0, 0, 1920, 64 | Date and time, speed buttons, funds, population, Prestige tier + progress |
| Build bar (bottom) | 0, 904, 1920, 176 | Tab row (48 px) + item row (128 px) |
| Left dock | 0, 64, 320, 840 | Problem feed (collapsible to a 48 px rail) |
| Right dock | 1600, 64, 320, 840 | Info panel (facility / person / lift) (collapsible to a 48 px rail) |
| Tool cluster | 336, 80, 56 x (5 x 56) vertical | Inspect, bulldoze, move-camera, overlays, undo |
| Mini-map | 1616, 664, 288, 224 | Collapsible tower overview, sits on the bottom of the right dock zone |
| Viewport | whole screen, below UI layers | Tower cutaway, camera pans under docks (docks are translucent-capable, see 4.1) |
| Modal windows | centred, 960 x 640 default (max 1280 x 800) | Lift editor, Finance report, Tower report, Events log |
| Toasts | 480 x 64, anchored bottom of left dock, stack upward | Short notices |

The mini-map shares the right dock column: when an info panel is open, the mini-map collapses to a 288 x 48 header bar.

### 2.3 Layer order (back to front)
1. World, 2. World overlays (stress, lift wait), 3. Docks and top and build bars, 4. Floating tool cluster and tooltips, 5. Modal windows with 50% scrim of the "ink" colour, 6. Toasts and drag ghosts.

### 2.4 Reflow
- UI scale option: 75 / 100 / 125 / 150%. Layout is authored at 100%.
- 1280x720: docks drop to 280 px wide, top bar to 56, build bar to 152 (item cell 96 instead of 112), mini-map hidden by default.
- 1024x600: docks default to collapsed rails, the build bar shows one row, windows go full-screen.
- Everything is built from Godot Containers (Margin, HBox, VBox, Grid); no absolute positions except the tool cluster and toasts.

---

## 3. Spacing and type scale

### 3.1 Spacing tokens

| Token | px | Use |
|---|---|---|
| space-1 | 4 | Icon-to-label gap, inner chip padding |
| space-2 | 8 | Default gap between related items, dock gutter |
| space-3 | 12 | Panel inner padding (compact) |
| space-4 | 16 | Panel inner padding (default), window gutter |
| space-5 | 24 | Section separation |
| space-6 | 32 | Window outer padding |

### 3.2 Type scale (1920x1080, 100%)
Two families per skin: **Display** (titles, tier name, big numbers) and **Text** (everything else). Numerals are **tabular (fixed-width)** in all skins for funds, time and population.

| Role | Size / line height | Weight | Use |
|---|---|---|---|
| display-xl | 40 / 48 | Display | Prestige tier name on tier-up screen, main menu title |
| display-l | 28 / 36 | Display | Window titles |
| title | 22 / 28 | Semibold | Panel headers, tab labels |
| body | 18 / 24 | Regular | Default text, list rows, tooltips |
| label | 16 / 20 | Medium | Button labels, field labels |
| caption | 14 / 18 | Regular | Cost chips, secondary stats (minimum shipped size) |
| num-l | 28 / 32 | Tabular semibold | Funds, population in the top bar |
| num-m | 20 / 24 | Tabular medium | Time, date, costs |

Rules: minimum size 14 px at 100%. Contrast of text on its surface at least 4.5:1 (body) and 3:1 (display-xl, display-l, num-l). Line length in panels at most 40 characters. No all-caps body text; all-caps allowed for labels of 16 px and below with +4% tracking.

---

## 4. Panels and containers

### 4.1 Panel anatomy (nine-slice)
- **Frame** (outer edge, 2-4 px depending on skin), **Surface** (fill), **Header band** (optional, 40 px), **Content area** (padding space-4), **Footer** (optional, 48 px for actions).
- Corner radius token: **r = 8** (neutral). Skins override (section 10). Nine-slice margins must equal the corner radius + frame width so skins can swap textures without changing layout.
- Elevation tokens: **e0** flat (docks, bars), **e1** floating (tool cluster, tooltips; 2 px offset shadow), **e2** modal (4 px offset, scrim behind).
- Dock surface opacity: 92% default; the user option "solid UI" sets 100%.

### 4.2 Panel types
| Type | Frame | Notes |
|---|---|---|
| Bar (top, build) | Edge toward the world only | Full-bleed to screen edge |
| Dock | Edge toward the world only, 2 px | Collapsible with a 24 x 64 handle tab on the inner edge |
| Card | Full frame | Item inside a panel (a problem entry, a facility stat block); 8 px radius, e0 |
| Window | Full frame + header band + close button (40 x 40, top-right) | Draggable by header; modal |
| Tooltip | Full frame, e1, max width 320 | Appears after 400 ms hover, immediately on focus |

### 4.3 Info panel structure (right dock)
1. Header: facility icon (48) + name (title) + evaluation chip (green / amber / red + shape).
2. Primary stat row: three stat tiles (rent, occupancy, stress), each icon + num-m + caption.
3. Likes and dislikes: two chip rows with icons (positive / negative).
4. People inside: avatar-dot grid, 12 px dots coloured by stress with shape marks.
5. Footer actions: rent level segmented control (Low / Normal / High), Bulldoze, Move.

---

## 5. Controls and states

### 5.1 Button sizes

| Size | Height | Min width | Padding x | Use |
|---|---|---|---|---|
| S | 32 | 32 | 12 | Inline, chips |
| M | 40 | 64 | 16 | Default, window footers |
| L | 56 | 120 | 24 | Primary actions, menu |
| Tool / icon | 56 x 56 | | | Tool cluster, speed buttons (48 x 48 in the top bar) |
| Build item | 112 x 112 | | | Build bar cell |

Hit area is never smaller than 40 x 40 (S buttons get an invisible padded hit box). Gap between adjacent buttons at least 8.

### 5.2 State table (applies to buttons, tabs, list rows, build cells, toggles)

| State | Visual rule (neutral) | Required non-colour cue |
|---|---|---|
| Normal | Surface at base tone, frame at base tone | |
| Hover | Surface lifted +6% lightness, icon scales 1.04, cursor changes | Cursor + tooltip delay |
| Pressed | Surface -8% lightness, content offset 1 px down, frame inset | Offset |
| Focused (keyboard / pad) | 3 px Focus ring in **signal amber**, 2 px outside the frame | Ring shape |
| Selected / active | Amber 4 px indicator bar (bottom edge for tabs, left edge for lists) + filled surface tint | Bar |
| Disabled | 40% opacity content, no hover response | Strike-through on cost if unaffordable |
| Locked (tier gated) | Greyscale icon, lock glyph 20 px at bottom-right, caption "Tier III" in place of cost | Lock glyph + text |
| Unaffordable | Normal icon, cost text in alert red, no lock | Cost underlined with a dashed line |
| Alert / needs attention | 2 px alert-red frame, 8 px badge with "!" glyph, pulses (see motion) | Badge |

Transitions: 120 ms ease-out on hover, 80 ms on press, 160 ms for select. Skins may change easing and duration within the motion budget in section 9.

### 5.3 Other controls
- **Tabs (build bar):** 48 px tall, min width 128, icon 24 + label (title), selected tab joins the item row surface (no gap).
- **Segmented control:** 40 tall, 2-4 segments, selected segment filled.
- **Toggle:** 56 x 28 track, 20 knob; the on state also shows a check glyph, off shows a dash.
- **Slider:** 8 px track, 24 px knob, value readout num-m at right.
- **Progress bar (Prestige):** 12 px tall in the top bar, tick marks for sub-goals, numeric readout "4,210 / 5,000".
- **Scrollbar:** 8 px, hides until hover or scroll.
- **Build cell (112 x 112):** 64 icon centred (top 12), name caption (14 px) below, cost chip bottom-left, size chip ("9 m") bottom-right, hotkey digit top-left 16 px.

---

## 6. Iconography

### 6.1 Grid and sizes
- **Master 64 x 64 px**, live area 56 x 56 (4 px padding), keylines: circle 52, square 48, wide rect 56 x 44, tall rect 44 x 56.
- Derived sizes: 48 (info header), 32 (inline lists), 24 (tab, chips), 16 (glyph in text). Hand-tuned 24 and 16 versions for the 12 most used icons; others scale.
- Line weight: 3 px at 64 (neutral). Corner: 2 px radius on interior joins, round caps. Skins may change the stroke character (section 10) but the geometry and silhouette stay.
- States per AR-004: normal, hover, locked. Add **pressed** (offset only) and **disabled**. State changes by compositing, not by separate art, except locked (lock glyph overlay).
- Formats: PNG 64 transparent sRGB per AR-004; SVG where possible. Naming: `ui_icon_[name]_[variant]_[size].png`, e.g. `ui_icon_lift_locked_64.png`.

### 6.2 Silhouette and metaphor rules (originality)
1. Each icon is drawn from the facility's own cutaway view in OpenTower's world (what the room looks like from the side), not from a symbol library of another game. Reference our own sprites, not other games' icons.
2. Use one **primary shape** plus at most **one accent detail**. Test: recognisable as a 24 px black silhouette.
3. Forbidden: reproducing any SimTower icon, lift button, star-rating glyph, or tool glyph set; any trademark; the exact stacked-star tier motif. Prestige uses a **tower-crown tier pip** (a stepped stack of 1-5 slabs plus a crown chip for Landmark), original to OpenTower.
4. Unique per-category colour accent is NOT used on icons; icons are single-ink in the skin's ink colour with an optional one-tone fill. Category identity comes from tab placement, not icon colour.
5. Metaphors (starter list, all new drawings): lobby = door with awning; floor = slab section; stairs = zigzag run; lift = shaft with a car and a slim door gap; office = desk with a monitor; apartment = window pair with a plant; snack bar = counter with a cup; inspect = magnifier; bulldoze = wedge blade; undo = curved arrow; overlays = layered sheets; speed = chevrons (1, 2, 3 chevrons); pause = two bars.
6. Semantic icons (section 7) have fixed shapes across all skins: alert = triangle with "!", warning = diamond, ok = circle with check, stress levels = see 7.3, locked = padlock.

---

## 7. Colour roles (semantic)

Roles are fixed by meaning. Hex values below are the **neutral skin**, based on the GDD §12 draft palette. Skins re-tint within the allowed hue range (section 10) but must keep every role pair above its contrast floor and keep the role hue family recognisable.

### 7.1 Structural roles (neutral)

| Role | Hex | Use |
|---|---|---|
| ink | `#1F2530` | Primary text and icon line on light surfaces |
| ink-inverse | `#F4EFE6` | Text on dark surfaces |
| surface-1 | `#E9E1D3` | Panel fill (wall cream) |
| surface-2 | `#DCD2C0` | Cards, inset fields |
| surface-dark | `#3B4250` | Bars, dock headers (slab grey) |
| frame | `#2A303B` | Frame lines |
| scrim | `#1E2A3F` at 50% | Modal backdrop (night navy) |
| focus / selection | `#F2B33D` | Focus ring, selected indicator (signal amber) |
| info | `#4F8FBF` | Informational links, selection highlight in the world |

### 7.2 State and money roles

| Role | Hex | Cue (non-colour) | Use |
|---|---|---|---|
| funds-positive | `#2F7D4F` | Up arrow, "+" | Income, profit, funds above the safe line |
| funds-negative | `#B8332F` | Down arrow, "-" parentheses | Costs, debit, negative balance |
| funds-neutral | ink | none | Current balance in the top bar |
| funds-low | `#C98512` | Hollow coin glyph | Funds under 2 quarters of upkeep |
| good / evaluation green | `#3E8E5A` | Circle + check | Evaluation green, healthy |
| warning / evaluation amber | `#D99A1E` | Diamond + "!" | Evaluation amber |
| alert / evaluation red | `#D9534F` | Triangle + "!" | Problems only (GDD §12); never used decoratively |
| locked | `#8A8F99` (surface) / `#6B7079` (text) | Padlock + tier text | Tier-gated items |
| disabled | ink at 40% | | |

Text on amber and red fills uses ink (dark); text on green and blue fills uses ink-inverse. Verify at 4.5:1.

### 7.3 Stress scale (people, overlay, avatar dots)
Five steps; each has a colour **and** a mark so it survives colour-blindness and greyscale.

| Level | Name | Hex (neutral) | Mark |
|---|---|---|---|
| 0 | Calm | `#4FA3A5` (teal) | Empty circle |
| 1 | Fine | `#7DB35A` (green) | Circle with dot |
| 2 | Uneasy | `#E3C13B` (yellow) | Half-filled circle |
| 3 | Stressed | `#E8862E` (orange) | Filled circle |
| 4 | Critical | `#D9534F` (red) | Filled circle with ring (double ring) |

Ramp is perceptually ordered by lightness (light to dark runs calm to critical on the overlay). A colour-blind palette option swaps the ramp to blue - white - magenta-purple with the same marks (GDD §11 option). Overlay opacity 55% on floors.

### 7.4 Overlay for lift wait
Same five steps mapped to wait time bands (0-15 s, 15-30, 30-60, 60-90, 90+). Different mark family (bars: 1 to 5 vertical ticks) so users do not confuse it with stress.

### 7.5 Do-not rules
- Red appears only for problems and negative money. Amber appears only for selection, focus, warning.
- No gradients across semantic fills; semantic fills are flat or single-tone textured (skins may texture, never recolour).
- Never put a semantic fill and a decorative fill of similar hue adjacent without a 2 px ink separator.

---

## 8. Key screens (blocks to build in the mockup)

Mockup builder deliverables for the neutral version, at 1920x1080:
1. **Gameplay HUD**, mid-game: top bar, build bar (Work tab selected, one locked item, one unaffordable item), tool cluster, left dock with 3 problem entries (fire alert, long queue, tenants leaving), right dock with an Office Suite info panel, mini-map collapsed.
2. **Build menu state sheet:** one cell in each of the 9 states from 5.2.
3. **Info panel:** facility, person, and lift variants.
4. **Finance report window** (income and costs table, trend graph).
5. **Lift editor window** (shaft list, per-time-block mode selector).
6. **Main menu:** New tower (Normal / Sandbox), Load, Options, Quit.
7. **Stress overlay legend** and **tier-up toast**.
Sample copy and numbers: use values from GDD §9 (e.g. funds $2,000,000; Office Suite $18,000, 9 m).

The world area in mockups shows a placeholder cutaway strip (3 floors, cream wall, slab grey) in the candidate style so the UI is judged against it.

---

## 9. Motion budget (neutral)
- Hover and press: see 5.2. Panel open and close: 180 ms slide plus fade, ease-out; windows 200 ms scale 0.98 to 1.
- Toast: 200 ms in, 4 s hold, 200 ms out.
- Alert pulse: 1.2 s loop, opacity 100% to 70%, shape stays still; honours a "reduce motion" option (static badge).
- Number changes (funds, population): 300 ms count tween; a quick 120 ms flash of funds-positive or funds-negative tint.
- Tier-up: a 1.5 s sequence max, skippable.
- Skins may change character (easing, flourish) but not exceed: 250 ms for any interaction feedback, 1.5 s for any celebratory sequence, and no motion that moves text under the cursor.

---

## 10. Adaptation: per-style skins

Applied on top of sections 1-9. Anything not mentioned stays neutral. Each skin lists: **Frame and panel**, **Palette**, **Typography**, **Ornament**, **Texture**, **Motion**. Font names are directions (suggestions to be licence-checked; use open-licence fonts, SIL OFL or equivalent). Role contrast floors from sections 3 and 7 always win over style.

### 10.1 Gouache
- **Frame and panel:** Soft hand-painted edge, 3 px wobble, slightly uneven; r = 12. Panels are opaque painted paper cards with a thin darker body-colour outline (not black). Docks look like painted card strips pinned to the screen edge. Shadow: soft, 20% opacity, 4 px blur, warm.
- **Palette:** Matte, chalky, opaque colours; no pure white or black. Surface-1 warm cream `#EFE4CE`, ink deep umber `#3A2E2A`, surface-dark ink-blue `#3A4660`. Semantic hues shift toward pigment names: alert vermilion `#D8503B`, good sap green `#4E8A55`, info cerulean `#4E86B0`, amber yellow ochre `#E3A92F`. Saturation 55-75%.
- **Typography:** Display: friendly humanist with brush-lettered feel (open-licence "Caveat Brush" or "Fraunces" soft as fallback). Text: rounded humanist sans (e.g. "Nunito Sans"). Tabular figures forced in num-l, num-m.
- **Ornament:** Hand-painted dry-brush underline under tab labels; small paint-dab corner accents on windows (4 px); no heavy borders.
- **Texture:** Subtle paper grain at 6% on surfaces, flat opaque fills with a faint brush-streak overlay at 4% on large panels. Icons: opaque two-tone gouache fill with a loose 3 px outline in umber; fill may misregister 1 px from the line. Keep data views (graphs, overlays) flat.
- **Motion:** Gentle, 180-220 ms ease-out; paint "dab" scale-pop on select (1.0 to 1.06 to 1.0, 160 ms); slight 1 px jitter-free wobble allowed on the tier pip only.

### 10.2 Vector gloss
- **Frame and panel:** Crisp 1 px inner highlight plus 2 px outer frame; r = 10; glassy top-sheen on bars (a 40% white to 0% gradient over the top 35%). Docks are frosted glass at 85% opacity with a blur-behind where the renderer allows (Compatibility renderer: fake with a pre-baked tint, no live blur). Shadows e1/e2 crisp, 25% black.
- **Palette:** Saturated, clean, cool-leaning; surface-1 `#EEF2F7`, surface-dark gradient `#2B3A55` to `#1B2638`, ink `#14202F`. Semantic: alert `#F0443B`, good `#2DB36B`, info `#2F8BFF`, amber `#FFB81F`. Allow 2-stop gradients inside neutral surfaces only (never semantic fills; semantic fills get a gloss highlight overlay but keep their flat hue).
- **Typography:** Display and Text: geometric or neo-grotesque sans (e.g. "Inter" Display weights, "Manrope"). Slight positive tracking on labels. Tabular figures.
- **Ornament:** Specular glints on buttons, thin glowing accent line on the active tab, small gloss bubble on the tier pip. No hand-drawn marks.
- **Texture:** None (pure vector). Icons: filled shapes with a vertical 2-stop gradient and a 1 px white inner highlight, 3 px stroke becomes a 2 px darker-edge on the fill.
- **Motion:** Snappy 100-140 ms, ease-out-quint; a light sweep (glint) across a button on hover (180 ms, once); panel open with a slight scale from 0.97; funds tick with a glossy flash.

### 10.3 Lit diorama
- **Frame and panel:** UI as physical miniature props: panels look like laser-cut card or painted resin signage with real thickness (6 px bevel, a visible bottom edge in a darker tone), r = 6. Docks read as shelves or display-case ledges on the screen sides. Drop shadows are directional from top-left, 35% opacity, 6 px offset, with a soft contact shadow.
- **Palette:** Warm key light, cool fill; surfaces `#E8DCC6` (warm) with shadows tinted `#4A4A66` (cool). Ink `#2A2622`. Semantic hues are slightly desaturated and "painted model" like: alert `#CF4B3E`, good `#4F8F5C`, amber `#EDB040` which also **emits** (additive glow 6 px at 30%). Night mode: UI picks up a cool rim light, lit elements (funds, alerts, selected tab) glow in warm light.
- **Typography:** Display: slab or typewriter-leaning signage face (e.g. "Zilla Slab", "Roboto Slab"). Text: sturdy sans (e.g. "Source Sans 3"). Labels look embossed or printed on card (1 px highlight below).
- **Ornament:** Screws or pins at panel corners (4 px dots), small tape strips on tooltips, tiny model-railway-style tier pip plates, "diorama base" lip along the bottom of the build bar.
- **Texture:** Fine matte plastic or card texture at 5%; light vignette inside panels toward the edges (6%). Icons: slightly extruded, with a top-left highlight and bottom-right shade (2 px), drawn in the skin ink with a single colour fill.
- **Motion:** Weighty and physical: 160-220 ms ease-in-out; buttons physically depress by 2 px with a contact-shadow shrink; panels slide in on a track with a 2 px overshoot; lights fade on 300 ms ramps.

### 10.4 Ink-wash
- **Frame and panel:** Frameless or hairline: a 1.5 px brush-edged line on **one or two sides only** plus generous negative space; r = 0 to 2 (organic edges via a rough-edge mask, 2 px). Panels are rice-paper washes (translucent, 90%) with a soft bleeding edge. Dividers are single ink strokes that taper. Header band replaced by a title with a brush stroke beneath.
- **Palette:** Near-monochrome: paper `#F2EEE4`, ink `#1E1D1B` with greys `#5A5A57`, `#9C9A94`. One accent allowed: vermilion seal `#C8372D` which doubles as **alert red** and the "seal stamp" for selection and tier. Semantic mapping: good = pine ink `#3F5E4E` (very low saturation), amber = ochre wash `#C99A3A`, info = indigo wash `#3B4D6B`. Stress ramp stays readable by marks and by lightness (grey ramp plus colour on levels 3 and 4 only).
- **Typography:** Display: calligraphic brush or high-contrast serif (e.g. "Zen Antique", "Shippori Mincho"; Latin fallback "Cormorant Garamond"). Text: clean humanist sans or light serif (e.g. "Noto Serif" / "Source Sans 3") at 18 px minimum; keep weight at Regular or above for readability on paper. Numerals tabular, in the Text face for data.
- **Ornament:** Red seal chip (24 x 24) for the selected tab and Prestige tier; ink-splash dots as list bullets; empty-space composition (extra space-5 gaps). No gradients, no bevels.
- **Texture:** Paper fibre at 5%, ink bleed edges on strokes, wash gradients inside large panels (2 tone, 8% contrast). Icons: single-stroke brush lines with variable width (2-4 px at 64), minimal or no fill, one seal-red accent allowed on the active state only. Data views (graphs) use clean 2 px ink lines and wash fills.
- **Motion:** Slow, calm: 220-280 ms ease-in-out; ink-bloom fade-ins (opacity plus a 2 px blur-to-sharp); strokes draw on over 240 ms for underlines; seal stamps down with a 120 ms scale 1.15 to 1.0. No bouncing. Reduce-motion replaces draw-on with a fade.

### 10.5 Midcentury print
- **Frame and panel:** Flat, graphic, **hard-edged**: r = 0 to 4; 3 px solid ink border; offset "misprinted" shadow (a solid second-colour block, 4 px right and 4 px down, no blur). Panels in flat blocks with colour-field headers; docks as a single colour field with a thick inner rule. Grid-aligned, modular, asymmetrical layouts welcome (header block left, content right).
- **Palette:** Limited screen-print palette (5-6 inks plus paper): paper `#F1E8D4`, ink `#232A33`, teal `#2B7A78`, mustard `#E0A82E` (amber role), tomato `#D9482F` (alert role), olive `#7D8F3F` (good role), sky `#8FB8C9` (info). Colours are flat; overlapping fills use multiply (overprint) for a third colour. Stress ramp rendered as 5 flat inks with halftone dot density increasing with level plus the standard marks.
- **Typography:** Display: geometric or atomic-age sans or slab with strong personality (e.g. "Josefin Sans" bold, "Bebas Neue"-like condensed, "Alfa Slab One"); Text: neutral grotesque (e.g. "DM Sans", "Work Sans"). Labels in tracked all-caps at 16 px and below (+6%). Numerals tabular.
- **Ornament:** Starburst, boomerang, and atomic dot motifs used sparingly (corner of windows, Prestige tier medallion); thick-thin rule pairs under headers; a coloured tab "notch" at the active tab. Must remain original: no replicas of period posters or specific brand marks.
- **Texture:** Halftone dots at 8-12% in shadows and large fields; slight registration offset (1 px) between fill and outline; paper tooth at 4%. Icons: flat two-ink fill with a 3 px ink outline, offset fill 1-2 px from the outline (misregistration), geometric simplified.
- **Motion:** Stepped and graphic: 100-160 ms linear or ease-out; "slide and snap" of colour blocks; wipe transitions (block wipes) for windows; tier-up as a poster-style title-card wipe (1.2 s). No blur, no soft glows.

### 10.6 Skin comparison cheat-sheet

| Axis | Gouache | Vector gloss | Lit diorama | Ink-wash | Midcentury print |
|---|---|---|---|---|---|
| Radius | 12 | 10 | 6 | 0-2 (rough) | 0-4 |
| Edge | Painted wobble | Crisp + sheen | Bevel + thickness | Hairline, 1-2 sides | 3 px ink + offset shadow |
| Fill | Opaque matte | Gradient glass | Matte card, lit | Translucent wash | Flat ink fields |
| Shadow | Soft warm | Crisp | Directional + contact | None / bleed | Hard offset block |
| Display type | Brush/soft | Geometric sans | Slab signage | Brush/serif | Atomic geometric |
| Accent | Ochre | Bright amber, glow | Emissive amber | Red seal | Mustard + tomato |
| Motion | Gentle, dab | Snappy, glint | Weighty, physical | Slow, bloom | Stepped, wipe |

### 10.7 Skin build rules
- Build the skin as a **theme resource** (Godot Theme + StyleBoxes + font set) plus a token table. No per-style layout forks.
- Swappable tokens: colour roles (7), radius, frame width, shadow, fonts, texture overlays, icon set (same silhouettes, restyled), motion curves.
- The same 9 screens (section 8) are rendered per skin. Review each against: structure unchanged, all contrast floors pass, greyscale test passes, icons recognisable at 24 px, state table complete.
- Skin acceptance gate: art-director review plus the world strip next to the HUD reading as one picture.

---

## 11. Open questions for Tsuda
1. Which of the five styles should the first full UI skin target? The mockup compares them; the structure above does not depend on the answer.
2. Is a **solid-UI** default (docks 100% opaque) preferred over 92% translucent? It affects the diorama and gloss skins most.
3. Is 1920x1080 the right authoring size, given GDD §2 says the world uses 32 px per metre and pixel-snapped zoom? If a pixel-art look is not chosen, the HUD can be vector-rendered at any UI scale.
4. Fonts: confirm open-licence only (SIL OFL) so the final list can be locked after style choice.
5. GDD §11 says layouts are tested at 1280x720 and 1024x600; the 1920x1080 here is the authoring reference and the GDD should be updated to say so once approved.

## 12. Hand-offs
- **ux-designer:** screen flows, tab order, and controller navigation for sections 2 and 5.
- **ui-programmer:** Theme resource structure and Container layout per 2.4 and 10.7.
- **technical-artist:** feasibility of glass, glow and overlay effects under the Compatibility renderer.
- **creative-director:** style selection (open question 1) and the tier pip original-mark sign-off.
