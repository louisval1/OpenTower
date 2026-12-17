# OpenTower World Art Direction (tower, backdrop, people) v0.1

> SUPERSEDED (2026-12-17) by `design/art-bible.md` (world) and `design/ui/ui-glossy3d-alignment.md` (UI). Kept as archive; do not rewrite.

Scope: the WORLD layer only (layer 1 and 2 of ui-visual-direction.md §2.3): sky, city, ground, tower cutaway, rooms, people, lifts. Panels, docks and HUD stay in ui-visual-direction.md §10. Styles covered: gouache (§10.1), ink-wash (§10.4), midcentury print (§10.5). Vector gloss and lit diorama are out of scope.

Source of the problem (world.js, read 2026-12-17): one function draws every skin. The only per-skin differences are a palette swap, one SVG filter (`wob` for gouache), and a grain or halftone overlay. Rooms are rectangles plus rectangles; six of eleven floors repeat `off` with the same desk, same two workers, same window. People are 27 px tall in a 1200 px world that ends up about 850 px on screen. The result is the same clip-art in three colours. The fix below changes **structure and rendering per style**, not just colour.

---

## 0. Shared rules (all three styles)

### 0.1 Hero rule: the tower is the picture
- **Default dock state: both docks collapsed to 48 px rails** at 1920x1080 (§2.2). The Problem feed rail shows a count badge; the Info rail opens on selection only and auto-collapses 4 s after deselect. Mini-map hidden by default (the tower is the mini-map at this size).
- **Viewport share target: at least 80% of the screen width is world** in the default state (1824 of 1920 px), and the tower occupies **60-70% of viewport height** (650-750 px of 1080 minus bars).
- **Default camera zoom: 1.5x of the 16 px/m authoring scale** (floor = 96 px, interior 84 px). Camera centres on the tower; pans under docks. Authoring stays in 16 px/m SVG units; zoom is a `viewBox` or camera scale, so no redraw.
- **Tower is the only high-contrast, high-detail object.** Backdrop contrast and detail are capped (rule 0.4). Only the tower and its occupants get full-strength linework.
- Acceptance: at 1920x1080 default state, squint test (blur 8 px): the tower silhouette is the darkest or most saturated mass; the sky and city do not compete.

### 0.2 People
- **Scale:** exaggerated, not realistic. Person height = **60% of interior height** (about 34 px at authoring scale, 50 px at default zoom). Current is 27 px (48%). Head is 1/4 of body height (chibi-leaning) so faces and posture read at distance.
- **Shape language per style** in the style sections. All styles: no facial features beyond optional two dots at zoom above 1.5; silhouette must read at 24 px.
- **Stress is still carried by the existing marks and colour** (§7.3): halo ring at level 4, plus posture (see 0.3). Do not let style textures reduce halo contrast.
- **Count:** each occupied room gets **2-5 people** by type table (0.5), never an identical pair. Idle population is capped at about 60 visible figures; beyond that, aggregate into a crowd silhouette (overlapping figures at 0.8 scale, 30% fewer details). Lobby 6-10; lift queue stays 5 max visible plus "+N".
- Vary by 4 body templates x 3 colours; each template has a distinct silhouette (see style sections) so repetition is not obvious.

### 0.3 Poses (3 only, for hours-not-days scope)
`stand` (default), `sit` (office, restaurant; lower body hidden behind furniture so just torso and head), `walk` (2 leg angles, used in lobby, corridors, lift queue). Stress 3-4 adds `slump` (torso tilt 8 degrees) and `fidget` is not animated.

### 0.4 Room-kit principle: every room type differs in 4 ways
Each room type must differ from the others in **all four**: (a) wall treatment, (b) floor line and floor material, (c) a signature silhouette prop taller than 40% of the room, (d) light colour temperature and ceiling fixture. Same-type rooms differ by a **variant seed** (hash of room id): mirrored X, one of 3 prop arrangements, one of 3 wall tints (+/- 6% lightness), one of 2 window layouts. World.js currently has one arrangement per type; add `variant = hash(fi, x) * 3 | 0` and use it.

### 0.5 Room type table (shared content; each style renders it its own way)

| Type | Wall | Floor | Signature props (variant a / b / c) | Light | People |
|---|---|---|---|---|---|
| off (office) | cool pale | grey carpet | desk row + monitors / open-plan with partition / meeting table + whiteboard | cool white strip light | 2-4, mostly `sit` |
| apt (apartment) | warm, patterned | wood | sofa + TV / bed + lamp / kitchen counter + table | warm lamp, one window glow | 1-3, `stand`/`sit` |
| snack (restaurant) | bold accent band | checker | counter + stools / booths / buffet + hanging lamps | warm amber pendant lamps | 3-5, mix |
| sgl / dbl / pent (hotel) | neutral, curtain | carpet | bed + headboard / bed pair + desk / bed + chandelier | dim warm sconce | 0-2 |
| clean (laundry/cleaning) | pale blue | concrete | machines in a row / hanging garments / cart | cool light | 1-2 |
| lobby | tall, stone | marble pattern | desk + sign / plant + sofa / revolving door | brightest, warm-white | 6-10 |
| vac (vacant) | bare, desaturated | none | "FOR RENT" sign only | none (darkest) | 0 |
| cons (construction) | exposed frame | none | scaffolds + hazard bars | work-lamp | 0-1 |
| bare (basement) | raw concrete | none | pipes, crates | single bulb | 0 |
| stairs | wall + diagonal | steps | stair run | neutral | 0-1 walking |

### 0.6 Time of day (shared state machine, styled per style below)
Four states driven by game time: **dawn 05-08, day 08-17, dusk 17-20, night 20-05**. Implement as **one global overlay rect** (multiply or normal blend) over the tower group plus a **second sky gradient swap**, not per-element recolouring. Room "lit" rects (window glow) fade in from dusk: lit = alpha 0 at day, 0.9 at night, 600 ms ramp. Occupied rooms glow stronger than vacant (vacant never glows; an unlit vacant window is the clearest "empty" read). Style sections give the hexes.

### 0.7 Implementation shape
- One function per style: `world_gouache(o)`, `world_ink(o)`, `world_print(o)`, sharing `layout()` (floor plan, roomRects, lift positions; unchanged API) and `people()`. Only the draw layer forks. Replace `p.fx` branches with these three files.
- Budget: roughly 3 hours per style (2 for rooms and people, 1 for sky and filters). Do rooms by type kit once as data (props as small path strings keyed by type and variant), then each style supplies its own `draw(prop)`.

---

## 1. Gouache

**Idea:** a painted toy-book miniature. Opaque matte colour, visible brush edges, warm light that pools. Everything is shapes of paint, not outlines.

### 1.1 Palette
| Role | Hex |
|---|---|
| Day sky top / bottom | `#8FB6CF` / `#F2DDB5` |
| Dusk sky top / bottom | `#6C5B8C` / `#F0A35E` |
| Night sky top / bottom | `#26304D` / `#4B4A78` |
| Far city / near city (day) | `#B8C4CC` / `#8FA0AD` |
| Far city / near city (night) | `#38405E` / `#2B3150` |
| Line (umber, never black) | `#3A2E2A` |
| Ground / street | `#7A8A5B` / `#6B5F55` |
| Soil | `#8A6A4A` and `#6F523A` |
| Wall tints | off `#D9DEE0`, apt `#E8CFA8`, snack `#E9B66A`, hotel `#E5D9C4`, clean `#C9DCE0`, lobby `#EEDFC0`, vac `#CFC6B4`, bare `#9A8F82` |
| Lit window / lamp | `#F7C95A` day-off, `#FFB347` night glow |
| Furniture inks | `#B5694B` terracotta, `#4E8A55` sap, `#4E86B0` cerulean, `#E3A92F` ochre |

### 1.2 Rendering recipe
- **Filter chain** (define once, apply per group, not per element):
  - `paint-edge`: `feTurbulence type="fractalNoise" baseFrequency="0.035" numOctaves="2" seed="3"` into `feDisplacementMap scale="5"` on all fills. Scale 3 on the people group (smaller shapes).
  - `bristle`: second `feTurbulence baseFrequency="0.02 0.4" numOctaves="2"` (streaks stretched horizontally) via `feColorMatrix` to alpha 0.06, composited `multiply` over wall fills. Gives dry-brush streaks.
  - `grain`: existing grain at opacity .35 (drop from .5; at .5 it muddies the people).
- **Linework:** thin and incomplete. Shapes have **no outline by default**; add a 2 px umber stroke only on people and the signature prop of each room, `stroke-linejoin="round"`, and offset the fill by -1,+1 px from the stroke (misregistration). Strokes run through `paint-edge` so they break up.
- **Fills** opaque, flat, two-tone: base plus a shadow shape (the same shape offset 3 px down-right at 18% umber). No gradients except the sky and window glow.
- **Walls:** 3 stacked horizontal bands (wainscot lower 30% darker by 8%, upper wall, a 4 px picture-rail line) so walls are not plain rectangles. Apartments get a dab-pattern wallpaper (3 px dots in a 14 px grid, tint +6% lightness, with `pattern`).
- **Floor:** 6 px floor strip, plank seams every 20 px (apt), checker 12 px (snack), carpet flat (off), marble 2-tone diamonds (lobby).

### 1.3 People
Rounded, bean-bodied: torso rx 6, head circle r = 1/4 height, stubby limbs as thick rounded strokes (4 px). Hair as a single cap shape in one of 5 colours, 1 dab of cheek colour optional. Templates: bean, tall bean, round, bean-with-hat. Stroke 2 px umber, skin `#E7B88F` / `#B98159` / `#7A4F34`. Counts as in 0.2.

### 1.4 Room lighting
Each room has a **pool of warm light** (radial gradient `#FFB347` at 35% to 0, r = 40% room width) under its ceiling fixture, drawn `multiply`-free (normal) so it reads as painted glow, plus a darker 10% umber **ceiling band** at top so rooms feel enclosed. Windows show sky colour with a light streak.

### 1.5 Sky and city
- Sky: gradient plus 5 clouds as **overlapping dab ellipses** (3-4 ellipses each, `paint-edge` filter, cream `#FFF4DC` at 85%), not 3 identical ellipses.
- City: 3 layers (far, mid, near). Buildings are simple rects with **painted roofs** (triangles, water tanks) and hand-spaced window dabs (random 3x4 rects at 35% of cells, not a regular pattern). Far layer lightened 30% toward sky (atmospheric perspective), no windows; near layer has windows. Contrast capped (rule 0.1).
- Ground: grass strip with tuft strokes, 6 trees with varied leaf-dab clusters (3 dabs each), a street lamp and a car, kept at 60% saturation.

### 1.6 Time of day
- Day: as above. Dawn: sky `#F2B8A0` to `#8FB6CF`, overlay `#FFB38A` multiply 12%. Dusk: sky above, overlay `#F0A35E` 15%. Night: sky above, overlay `#26304D` at 45% **multiply** on the tower group only (rooms keep warm pools, lit rooms stay readable), stars as 2 px cream dabs (30), city windows lit at 60%.

---

## 2. Ink-wash (sumi-e)

**Idea:** a Chinese scroll-painting of a tower. Mostly paper, tone built from grey washes, brush line with variable weight, one red accent. Empty space is a feature.

### 2.1 Palette
| Role | Hex |
|---|---|
| Paper (sky day) | `#F2EEE4` |
| Paper warm (dusk) / cool grey (night) | `#EFDFCB` / `#3A3B3E` |
| Ink | `#1E1D1B` |
| Wash greys | `#5A5A57`, `#9C9A94`, `#CFCCC3`, `#E4E0D5` |
| Seal red (alert, selection, and only chromatic accent for mood) | `#C8372D` |
| Pine / ochre / indigo (state only) | `#3F5E4E`, `#C99A3A`, `#3B4D6B` |
| Lit window | `#E9C46A` at 70% (only warm in the scene except red) |

World is **greyscale plus gold windows plus red**. People are ink silhouettes with one tint on level 3-4 (§10.4 stress rule).

### 2.2 Rendering recipe
- **Filters:**
  - `ink-edge`: `feTurbulence type="turbulence" baseFrequency="0.05" numOctaves="3" seed="8"` into `feDisplacementMap scale="3"` for line; add `feGaussianBlur stdDeviation="0.4"` before it so edges soften slightly (bleed).
  - `wash`: `feTurbulence type="fractalNoise" baseFrequency="0.012 0.03" numOctaves="3"` into `feColorMatrix` to produce a mottled alpha 0.10-0.22, composited **over** wash fills with `feComposite operator="in"` against SourceGraphic. This is the wet uneven tone.
  - `paper`: fibre grain at 5% (existing `grain` at opacity .3), turbulence baseFrequency `.6 .08` for horizontal fibres.
- **Linework:** brush lines with **variable width**. Use stroked paths with `stroke-width` 1.5-3.5 and `stroke-linecap="round"`; for major edges (floor slabs, outer walls) draw as a filled thin tapered polygon (width 4 at start, 1.5 at end) so they read as brush strokes. Interiors use **1 px dry-line strokes** at 60% ink. Corners are left **open** (gaps of 3-6 px) on 30% of room edges, since open corners are the cheapest "brush" cue.
- **Fills:** none by default. Tone is wall = wash grey (`#E4E0D5`) at 8% contrast vs paper, floor strip = `#CFCCC3`, vacant rooms = **no fill** (pure paper, which is a strong vacancy read). Occupied rooms get a gold-lit window and a darker wash at the floor.
- **Room differentiation under monochrome:** rely on **silhouette and hatching** instead of colour: offices = parallel hatch 45 degrees 1 px at 6 px spacing on the back wall (as `pattern`), apartments = dot stipple (2 px dots), restaurant = vertical stripe awning, hotel = blank wall with a slim curtain, lobby = tall columns (2 per room) plus floor tile lines, laundry = row of circles (machine doors), construction = diagonal hazard hatch.

### 2.3 People
Calligraphic silhouettes: a **single brush stroke body** (a tapering teardrop path, 10 px wide at shoulders), round head dot r = 1/4 height, no limbs shown when sitting; walking figures show 2 tapered leg strokes. Fill ink `#1E1D1B` at 85% (a hair lighter than the line so they sit in the wash). Level 3-4 figures get the **seal-red** body fill; level 4 keeps the halo ring (red ring 1.5 px). Templates: robed, narrow, wide, with-hat. Count rule 0.2, but **cap at 3 per room** (negative space).

### 2.4 Room lighting
No glow rects. Light is **a warm gold wash** (`#E9C46A` at 20%) filling the whole interior of occupied rooms at night, and **absent in the day** (rooms read as paper). A single bold gold window rectangle per occupied room at night. Ceiling fixtures are omitted; use a small ink dot only.

### 2.5 Sky and city
- Sky: **paper**; add a very slow vertical wash gradient `#F2EEE4` to `#E4E0D5` toward the horizon. Red is reserved for alerts, so the sun is a pale disc outline (ink ring 1.5 px, no fill) at `#D9D4C6`. Moon at night the same shape filled `#EDEAE0`.
- **Mist band** (existing `mist` gradient) at 2 heights: keeps the tower's base legible by fading the city into paper. This is the key ink-wash tool; use 60% opacity and 380 px height.
- City: **mountain-like** distant silhouettes: 2 layers of soft-topped wash shapes (towers rendered as vertical rects with rounded or pagoda-ish roofs, no windows), layer 1 `#CFCCC3`, layer 2 `#9C9A94` at 70%, edges through `wash` filter. No windows at all in the far layers; sparse 1 px dots on the near one.
- Ground: a single sweeping brush stroke across width; 4 trees as **ink-stroke pines**: a trunk line and 3 horizontal dry-brush clusters. No car (fewer objects supports the hero rule).

### 2.6 Time of day
Day: paper. Dawn: top wash `#EFD9C0` 40%. Dusk: whole backdrop multiply `#C9A98A` 18% plus gold windows start. Night: **invert paper to `#3A3B3E`**, ink lines swap to `#E4E0D5`. Ship this as a night palette object and redraw, since drawing is data-driven. Night windows `#E9C46A`, stars omitted, moon disc.

---

## 3. Midcentury print

**Idea:** a screen-printed travel poster. 5-6 flat inks, hard shapes, halftone for shade, overprint for the third colour, deliberate misregistration. Geometric and stylised, not detailed.

### 3.1 Palette (6 inks plus paper; nothing else is allowed in the world)
| Ink | Hex |
|---|---|
| Paper | `#F1E8D4` |
| Ink (key) | `#232A33` |
| Teal | `#2B7A78` |
| Mustard | `#E0A82E` |
| Tomato | `#D9482F` |
| Olive | `#7D8F3F` |
| Sky | `#8FB8C9` |

Derived by **multiply overprint** (blend `mix-blend-mode: multiply` on the top layer): teal x mustard = dark olive-green, tomato x mustard = orange, sky x teal = deep teal. Use 2 overprints max in the world.
- Sky day: flat `#8FB8C9`, band of paper `#F1E8D4` at the bottom 200 px. Dusk: flat `#E0A82E` sky with tomato sun. Night: flat `#232A33` with paper stars and mustard moon. Dawn: tomato to mustard stepped bands.

### 3.2 Rendering recipe
- **No blur, no gradients, no displacement filter.** The look is hard edges.
- **Halftone shading:** two `pattern` defs: `ht-s` (dots r=1 on 5 px grid, rotate 45 = 15% coverage) and `ht-d` (r=1.8 on 5 px grid, ~35% coverage), ink or teal. Shade = same shape filled with `url(#ht-s)` on the shadowed lower third of each wall and under furniture. SVG filter variant for a free dithered shadow: `feTurbulence baseFrequency=".9"` into `feComponentTransfer type="discrete"` to threshold to dots; but the `pattern` is cheaper and crisper. Use patterns. (The threshold-filter alternative is `feTurbulence baseFrequency=".9"` into `feComponentTransfer type="discrete"`, usable for large fields only.)
- **Misregistration:** each shape drawn **twice**: fill layer and outline layer; translate the fill by (+1.5, +1) px (at authoring scale). Do this with a `<use>` of the same group (fill-only and stroke-only variants), not with a filter.
- **Linework:** 2 px ink stroke, `stroke-linejoin="miter"`, uniform width, closed shapes. Outlines on every prop and person; **no outlines on walls and sky** (colour fields).
- **Walls:** flat colour field per type (below) with a **diagonal or geometric motif** in one other ink at low coverage: off = paper with teal 15% hatch lines; apt = paper with tomato dot grid; snack = mustard solid with tomato stripe band; hotel = paper with olive stripes; clean = sky solid; lobby = teal solid with paper columns; vac = paper only; cons = paper with mustard/ink hazard bars; bare = ink at 85% with halftone.
- **Room differentiation:** by **colour field plus shape motif** (the poster approach). Each room reads as a single bold block; the tower becomes a stack of colour blocks, which is the hero read. Avoid two adjacent same-type rooms having the same wall ink: alternate by variant (e.g. off: teal-hatch or olive-hatch).
- **Props are simplified to 3-5 shapes:** desk = rect + circle (lamp), sofa = rounded rect + 2 arm rects, bed = 2 rects, pendant lamps = line + semicircle. Atomic motifs sparingly: a starburst on the lobby sign, a boomerang table in the restaurant, atom-dot light fixtures (circle with 3 satellite dots) as ceiling lamps in offices.

### 3.3 People
**Geometric stylised:** head = circle (1/4 height), body = trapezoid or rounded rect, legs = 2 rects, arms omitted (silhouette cut). Fills in 1 ink per person (tomato, teal, mustard, olive, ink) so a crowd looks like a printed pattern. Ink outline 2 px, misregistered fill. Templates: coat (long trapezoid), suit (rect), dress (triangle), kid (smaller, 0.75 scale). Stress: level 3 = tomato fill with halftone, level 4 = tomato fill plus tomato halo and a halftone ring. Count: 2-5 per room (0.2) arranged on a deliberate **rhythm** (equal gaps), because print likes order.

### 3.4 Room lighting
No glow. Light is shown as **ink block shapes**: a window = flat sky or mustard rect (day sky, night mustard), a lamp cone = a **mustard triangle** under the fixture at 100% opacity with multiply (overlap with wall ink produces a darker, richer third colour). At night rooms with people get a mustard window and a mustard cone; vacant rooms get an ink-halftone window.

### 3.5 Sky and city
- Sky: flat colour fields in 2 or 3 horizontal bands (stepped, not gradient). Sun: a flat disc with **3 concentric rings** (tomato disc, then 2 offset arcs) or a starburst; clouds as **flat paper shapes** built from 3 circles plus a flat bottom (one repeated 2-variant shape, scaled).
- City: skyline as **stepped, geometric blocks** in 2 inks (teal far, ink near) with **window grids as halftone/pattern** and a few mustard windows at night. Vary rooflines: flat, stepped, spire (triangle), dome (half circle). Top 30% of each building has a lighter halftone to describe daylight.
- Ground: flat olive strip, street ink, trees as **lollipops** (circle on rect) or triangular pines in alternating olive and teal. A car as 2 rects plus 2 circles in tomato (one only, small).

### 3.6 Time of day
Stepped swaps rather than blends (matches the style): day, dusk, night are 3 palettes for the sky and the city layers; the tower itself changes only via **window and lamp-cone colour** (day: sky-blue windows; night: mustard) plus a global **ink multiply overlay** at 15% in the evening and 30% at night (flat rect `#232A33`, `mix-blend-mode: multiply`, applied to the tower group so lit mustard elements are drawn *above* the overlay).

---

## 4. Style summary

| Axis | Gouache | Ink-wash | Midcentury print |
|---|---|---|---|
| Line | broken umber 2 px, fill offset | tapered brush, open corners | uniform 2 px ink, misregistered fill |
| Filter | feTurbulence + feDisplacementMap (paint-edge, bristle, grain) | blurred displaced line + mottled wash alpha | none; patterns and `<use>` offsets |
| Walls | 3-band painted + dab wallpaper | paper, hatch or stipple per type | flat colour field + one motif |
| Light | warm radial pool | gold wash fill + window | mustard cone, multiply |
| People | beans, 2 px umber stroke | ink teardrops, red at stress | geometric, one ink each |
| Sky | gradient + dab clouds | paper + mist + mountain towers | flat bands, stepped skyline |
| Mood | cosy, toy-book | calm, sparse | graphic, rhythmic |

## 5. Acceptance (visual review)
1. Side by side with world.js output: no one can mistake any style for a palette swap.
2. No two vertically adjacent rooms of the same type are identical (variant rule).
3. Each room type is identifiable in greyscale at 50% zoom.
4. People readable at 24 px; stress halo and marks pass §7.3.
5. Squint test and viewport share (0.1) pass at 1920x1080 default.
6. Night state: lit rooms and fire and queue badges remain the brightest elements; evaluation badges, selection and fire highlights (world.js overlays) are unchanged and draw above all style effects.
7. A retained screenshot per style x time-of-day (day, night minimum) in `production/qa/evidence/` before the story closes.

## 6. Open questions for Tsuda
1. Is the default-collapsed docks plus 1.5x zoom acceptable, or should the Problem feed stay open by default (it then needs to be 240 px, dropping world share to about 70%)?
2. Ink-wash night: cheaper palette-swap redraw (recommended) or true inverted paper?
3. Accept the exaggerated people scale (60% of room height)?
