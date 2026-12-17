# OpenTower Premium Look Brief v0.1

> SUPERSEDED (2026-12-17) by `design/ui/ui-glossy3d-alignment.md` (neutral charcoal-and-brass panel look, Tsuda's decision). Kept as archive; do not rewrite.

Status: proposal for Tsuda. Supersedes the three-style approach in `world-art-direction.md` (gouache, ink-wash, midcentury print) as the target look. Those documents stay as archive; their structural rules (hero rule 0.1, room-kit 0.4, room type table 0.5, time-of-day state machine 0.6) are KEPT and reused here.

Trigger: Tsuda rejected all three v2 HUD mockups (`/mnt/project-files/ui-mockups/v2/03-hud-*.png`) and the original `03-hud.png`: "None of them work. I want polished, crisp graphics. Make this visually stunning."

Reviewed: the three v2 PNGs, `03-hud.png`, and `world-art-direction.md`.

---

## 1. Blunt diagnosis: why they read as flat vector clip-art

1. **There is no light.** Every room is evenly lit by the same flat fill. No light source exists, so nothing has a lit side and a shadow side. Depth is the single biggest separator between clip-art and "premium", and all four mockups have none. The 3 v2 styles even forbid it (print: "no gradients", gouache: "no gradients except sky").
2. **The tower is a flat grid of boxes.** Slabs are 1 colour with a stroke. There is no ambient occlusion where slab meets wall, no thickness to the floor, no shadow cast by the slab above onto the room below, no facade depth. Each room is a sticker pasted into a rectangle.
3. **The style trick is doing the work the craft should do.** Wobble filters, halftone, hatching and misregistration are used to disguise low detail as "style". Reviewers read it as "cheap but intentionally rough", not "crafted". Tsuda asked for the opposite: crisp and polished. The gouache and ink-wash filters (`feDisplacementMap`) actively blur crispness. This was the wrong axis.
4. **Props are 3-5 primitives, tiled.** Same desk, same worker, same window repeated down 6 floors (clearly visible in ink-wash floors 1-3 and gouache floors 2-3). Repetition is the strongest "clip-art" tell. Variant rule 0.4 was specified but the mockups do not show it.
5. **Characters are icons, not people.** Beans and silhouettes with no shading, no consistent proportion logic, no pose variety, no contact shadow on the floor. They float on top of rooms instead of standing in them.
6. **The sky and city are flat bands.** Sky is a 2-stop gradient, city is silhouettes with a grid of identical windows. No atmospheric perspective, no sun, no glow, no horizon haze. The hero moment (a tower against a sky) is the weakest area of every mockup.
7. **HUD chrome is flat coloured rectangles.** Solid fills, 2 px strokes in the same colour as the content, emoji-weight icons of mixed stroke widths, no material (nothing glass, nothing metal, nothing paper). The top bar in all three is a flat slab of navy, teal or cream.
8. **Too much on screen, all at the same volume.** In `03-hud.png` four panels (Attention list, Info panel, Overview, build bar) plus two toasts plus lift rail plus tools cover about half the screen, in dense small text. The tower is 40% of the width. There is no hierarchy: everything is shouting, so nothing is stunning. The v2 mockups fixed the panel clutter (good) but did not replace it with beauty.
9. **Saturation and value are uniform.** Everything sits in the mid-values with similar chroma. A stunning image has a controlled value structure: deep darks, a few brilliant lights, big calm mid areas. Light only reads as light against dark.
10. **Scale of detail is wrong.** Rooms are about 85 px tall on a 1080 screen; detail inside is sized as if for 4K. The result is mush at 1x and sameness at 2x.

Summary: three different paint-jobs on one flat structure. Re-skinning will never fix it; the fix is lighting, material, depth and detail, in one unified direction.

---

## 2. The ONE direction: "Golden Hour Cutaway"

A **lit architectural diorama**: a photoreal-leaning stylised cutaway of a tower at dusk, in the manner of high-end mobile and indie "premium miniature" games (think Monument Valley's light discipline, Two Point-style readable rooms, and Alto's Odyssey sky). Not painterly, not print. Soft, physically motivated light; crisp edges; rich materials; warm interior glows against a cool blue-violet exterior shell.

### 2.1 Pillars of the look
- **Light tells the story.** One sun (low, warm, from the right-front), room lamps as secondary sources, window glow as tertiary. Every shape gets a lit and a shadowed side.
- **Warm in, cool out.** Interiors 2700-3200 K amber, exterior shadow side cool violet-blue. This complementary split is what makes golden hour feel rich.
- **Crisp, not rough.** Vector-sharp silhouettes, 1 px hairline accents; texture lives INSIDE shapes (noise, gradient), never on edges. No displacement filters on outlines.
- **Calm outside the tower, detailed inside it.** Sky and city are soft and atmospheric (low contrast, blur); the tower is crisp and high contrast. Preserves hero rule 0.1.
- **Restraint in UI.** Chrome is quiet frosted glass so the picture can be loud.

### 2.2 Value and colour structure (the quality gate)
Target the squint test at 8 px blur: three clear masses.
1. Brightest: sun glow on horizon, then lit windows and lamps.
2. Darkest: tower slab shadows and the sky's upper zenith.
3. Mid: city haze, tower walls.

Palette anchors (hero shot, dusk golden hour). These are starting values, tuned in the Stage 1 review:

| Role | Hex |
|---|---|
| Sky zenith | `#2A3568` |
| Sky upper | `#5B5A9A` |
| Sky mid (violet to rose) | `#C77A9A` |
| Sky horizon glow | `#FFB765` |
| Sun core / halo | `#FFF1C9` / `#FFC070` |
| Tower facade (lit side) | `#D8C3B0` |
| Tower facade (shade side) | `#4A4468` |
| Slab edge dark | `#1B1830` |
| Interior warm light | `#FFC27A` falling to `#E58A4A` |
| Interior cool (office strip) | `#CFE4FF` |
| City far / mid / near | `#C99AAE` / `#8E7AA3` / `#4B4570` |
| Accent alert (fire, danger) | `#FF5A3C` |
| UI glass tint | `rgba(18,16,38,0.55)` |
| UI accent | `#FFC070` (reuses sun gold; one accent only) |

Day, dawn and night are variants of the same system (section 4.6), but dusk is the hero and the only state that must be perfect first.

---

## 3. Quality bar (acceptance: all must be true to approve a stage)

1. **Depth stack, at least 6 readable layers:** sky, sun glow, far city haze, near city, tower, foreground ground/trees; and within the tower: back wall, room contents, front slab lip.
2. **Lighting:** every room has a light falloff gradient; every slab casts a soft AO shadow onto the room below; windows carry a reflection; lamps bloom; people and furniture have a rim light on the sun side.
3. **Materials:** brushed metal, glass, wood, carpet, marble, concrete are each distinguishable by texture alone at 100% zoom.
4. **Variety:** each room type has at least 4 prop variants; no two adjacent rooms of a type are identical; no two people identical in the same room.
5. **Characters:** proportioned (7 heads for adults if drawn at zoom, 4 heads at default stylised scale; see 4.5), shaded with 3 tone steps, contact shadow, 3 poses with a subtle idle motion.
6. **Crispness:** at 1920x1080 and 3840x2160 (devicePixelRatio 2) no blurry edges except intentional glow; all text and hairlines on pixel grid.
7. **Squint test** passes (2.2). **Grey test:** convert to greyscale; room types still readable.
8. **Performance:** at least 60 fps on a mid laptop (see 5.3 for budgets). If a technique fails the budget it is replaced, not kept.
9. **Retained screenshot** per stage in `production/qa/evidence/`, per the coding standards.

---

## 4. Technique specification

### 4.1 Authoring and layering
- Author in SVG at 16 px/m (as `world-art-direction.md`), rasterise-friendly: the tower is composed of **static layers rendered once** and animated overlays on top.
- Layer order (back to front): sky gradient, sun and halo, stars (night), clouds (2 layers, parallax), far city, mid city, atmospheric haze, near city, ground, **tower back wall layer**, **room interiors**, **people**, **glass layer** (reflections), **slab/frame layer** (front lips and AO), **light bloom layer** (screen blend), **global grade layer** (colour overlay and vignette), **overlays** (selection, fire, badges: untouched from `world-art-direction.md` acceptance 6).
- Use `will-change: transform` only on the camera container and moving people/lifts. Everything else is static.

### 4.2 Depth and lighting

**Per-room light falloff.** Each occupied room draws an interior gradient stack:
- Base wall: linear gradient top (shade) to bottom (lit by bounce), 8% lightness difference.
- Light pool: `radial-gradient(ellipse 70% 90% at 50% 0%, rgba(255,194,122,.55), rgba(255,194,122,0) 70%)` anchored under the fixture.
- Floor bounce: `linear-gradient(to top, rgba(255,170,90,.25), transparent 30%)`.
- Back-corner darkening: `inset` box-shadow `inset 0 18px 24px -12px rgba(0,0,0,.45), inset 0 -10px 20px -10px rgba(0,0,0,.25), inset 12px 0 18px -14px rgba(0,0,0,.35)` for a room box feel.
- Vacant rooms: no pool, 40% darker, cold desaturated. A dark vacant window next to a glowing one is the clearest "empty" signal.

**Ambient occlusion between slabs.** Under every slab, a 10-14 px soft shadow cast into the room below: `linear-gradient(to bottom, rgba(10,8,25,.55), rgba(10,8,25,0))` height 14 px, plus a contact line `1px solid rgba(255,230,190,.18)` on the top edge of the slab (lit lip). Slab thickness is 6 px with a top highlight and bottom dark.

**Glass reflections on windows.** Each window gets: sky-gradient fill (the same sky gradient, so the tower reflects its environment), a diagonal specular streak (`linear-gradient(115deg, transparent 40%, rgba(255,255,255,.28) 48%, transparent 56%)`), a faint interior ghost via `mix-blend-mode: screen`, and 1 px inner bevel. At dusk the reflection is the horizon glow (orange to rose).

**Soft bloom on lamps and windows.** Duplicate the emissive layer (lit windows, lamps, sun), blur it, composite with `mix-blend-mode: screen`: SVG `feGaussianBlur stdDeviation="6"` then a second wider pass `stdDeviation="18"` at 40% alpha. Apply once to the bloom layer group, not per element.

**Rim light.** On people and furniture: a 1 px offset duplicate in warm light colour on the sun-facing side (`drop-shadow(1px -1px 0 rgba(255,214,150,.8))` via CSS `filter`, or a second path with a lighter fill). Facade edge: 2 px lit vertical strip on the right edge of the tower.

**Atmospheric perspective on the city.** Each city layer is tinted toward the horizon glow and lowered in contrast with distance: far `#C99AAE` at 60% contrast and 2 px blur, mid `#8E7AA3` 1 px blur, near `#4B4570` crisp. A haze gradient (transparent to `rgba(255,183,101,.35)`) sits over the lower 40% of each layer. Buildings' windows lit sparsely (6-12%) only in the near layer, tiny amber dots with bloom.

**Facade and shell.** The tower outer frame has real thickness: 18 px side walls with a cool-shade inner gradient, a roof cornice with lit top edge and a cast shadow on the sky haze, a rooftop with water tank, antenna with a red blinking beacon (2 s pulse, bloom), and a name sign with an emissive letterform.

### 4.3 Material rendering (all via gradients, noise, SVG filters)

| Material | Recipe |
|---|---|
| **Brushed metal** (lift doors, frames, rails, desk legs) | `repeating-linear-gradient(90deg, rgba(255,255,255,.06) 0 1px, rgba(0,0,0,.06) 1px 2px)` over a base `linear-gradient(180deg,#9aa0ad,#5a5f6e 50%,#8a909d)`; specular band via a second gradient at 20% alpha. Lift doors split in the centre with a hairline and a vertical highlight. |
| **Glass** | Sky-reflecting gradient plus diagonal specular streak, 1 px light border `rgba(255,255,255,.35)`, 1 px dark outer border; optional `backdrop-filter: blur(2px)` only on UI, not on the world. |
| **Wood** (apartment floors, desks, bar counter) | Base warm gradient, grain from SVG `feTurbulence type="fractalNoise" baseFrequency="0.02 0.4" numOctaves="3"` through `feColorMatrix` to a brown alpha 0.25, plank seams every 22 px at 8% dark, top edge highlight. Generate the texture once to an `<image>` or `pattern` and reuse. |
| **Carpet** (offices, hotels) | `feTurbulence baseFrequency="0.9"` thresholded with `feComponentTransfer` to a fine speckle at 10% alpha over a flat tinted base; faint tile grid at 4% for offices. |
| **Marble** (lobby floor) | Diamond checker in two close greys plus `feTurbulence baseFrequency="0.008 0.02" numOctaves="4"` veining at 12%; a mirror reflection of the lobby lights (flipped gradient, 18% alpha). |
| **Concrete** (basement, laundry) | Fine noise 0.7 baseFrequency, 8% alpha, plus 2-3 cracks as hairline paths and a stained gradient. |
| **Plaster walls** | 2% noise, a soft vertical gradient, a baseboard strip with a top highlight and AO line, optional picture rail. |
| **Fabric** (sofas, curtains) | Base gradient plus diagonal weave `repeating-linear-gradient(45deg, ...)` at 4% alpha, soft highlight on the crown of the cushion. |

Surface lighting via SVG: use `feDiffuseLighting` with a `feTurbulence` bump map and `feDistantLight azimuth="45" elevation="55"` for **three** hero surfaces only (lobby marble, brick or stone cladding, carpet), baked into reusable textures at load. Use `feSpecularLighting` (specularExponent 20-35) for the lift doors and the name sign. Do not run lighting filters live on animated or large areas.

### 4.4 Rooms: rich props, at least 4 variants per room type
Rooms follow room-kit 0.4 and table 0.5 of `world-art-direction.md`. Every prop is a small SVG `<symbol>` with its own gradient shading, drop shadow (soft ellipse on floor) and rim light. Variant chosen by `hash(floor, x)`; also apply per-instance tint of +/-6% lightness and mirror X.

| Type | Variants (minimum 4) | Required details |
|---|---|---|
| **Office** | (a) open-plan desk row with dual monitors, (b) glass meeting room with whiteboard and table, (c) cubicle partitions with plants, (d) executive office with large desk, sofa, city view | Monitor glow (cool light, screen blend), desk lamp, filing cabinet, ceiling strip light, wall clock, paper stacks, potted plant, coffee mug; monitors show faint UI lines |
| **Apartment** | (a) living: sofa, TV (glow), rug, lamp, (b) bedroom: bed, nightstand lamp, wardrobe, (c) kitchen: counter, fridge, hanging pots, table, (d) studio: desk, bookshelf, bed, window plants | Wallpaper pattern, framed pictures, rug with fringe, TV light flicker, curtain with folds |
| **Restaurant** | (a) counter and stools with menu board, (b) booths with candles, (c) buffet with heat lamps, (d) bar with bottle shelf glow | Pendant lamps with bloom, tablecloth, steam wisps, neon sign, checker floor with reflection |
| **Hotel** (single, double, penthouse) | (a) bed + headboard + sconces, (b) twin beds + desk, (c) suite with chaise and chandelier, (d) bed + window seat | Folded sheets, pillows, bedside lamp pools, curtain, luggage, minibar |
| **Laundry / cleaning** | (a) machine row with round glass doors, (b) hanging garments rail, (c) cart and supplies shelf, (d) folding table and baskets | Glass door reflection and spinning swirl (slow, 4 s), steam, cool light, linoleum shine |
| **Lobby** | (a) reception desk and sign, (b) plants and sofas, (c) revolving door and security gate, (d) info board and elevator bank | Marble reflective floor, columns with lit capital, chandelier or pendant array, brass accents, tall windows with the sun beam (volumetric light shaft: skewed gradient polygon, screen blend, 12% alpha) |
| **Vacant** | (a) bare with "FOR RENT" sign, (b) boxes and dust, (c) peeled paint, (d) bare bulb | Dark, desaturated, cold; no glow |
| **Construction** | (a) scaffold and hazard tape, (b) concrete mixer and sacks, (c) crane hook and beams, (d) rebar and work lamp | Work lamp bloom, hazard stripes, dust particles (static) |
| **Basement** | (a) pipes and valves, (b) crates, (c) boiler with glow, (d) electrical panel | Single bulb, steam, damp floor reflection |
| **Stairs** | (a) straight run with handrail, (b) landing with window | Step edge highlights, shadow under each step |

Each prop gets: (1) base fill gradient, (2) a top highlight line, (3) a contact shadow ellipse `radial-gradient(ellipse, rgba(0,0,0,.35), transparent 70%)` squashed to 20% height, (4) occlusion gradient where it meets the wall. Budget: 6-14 props per room, but the symbol library is shared so DOM cost is a `<use>` per prop.

### 4.5 Characters
- **Proportion:** keep hero rule 0.2 scale (60% of interior height), but fix the shape logic: body about 4.5 heads tall at default zoom (stylised, readable), 6.5 heads when zoomed above 2.5x with a detail LOD (shoes, hands, face with two eyes and a hint of brow). Shoulders 1.7 head-widths; legs 45% of height.
- **Shading:** 3 tone steps per figure (base, shade on the side away from sun, rim on the sun side) as gradient fills, skin and cloth separated, hair with one specular dot. Soft contact shadow ellipse beneath, tinted by room light.
- **Variety:** 4 body templates x 8 clothing palettes x 5 hair x 3 skin tones; accessories (tie, bag, hat, glasses, coffee cup) at 25% chance. Same-room pairs are never identical.
- **Poses:** `stand`, `sit`, `walk` (from `world-art-direction.md` 0.3) plus `work` (typing, arm motion) and `slump` for stress 3-4. Two keyframes each.
- **Subtle animation (CSS, transform-only, GPU):** idle breathe (scaleY 1.0 to 1.015, 3.2 s, phase offset per person), head tilt (1.5 degree, 5 s), walk cycle (2-frame leg swap at 0.35 s plus 1 px bob), typing (arm rotates 4 degrees at 0.5 s), stress fidget (x jitter 0.5 px at 1.2 s). Randomise `animation-delay`. Pause everything when the camera is zoomed far out or the game is paused-speed 0.
- **Stress carried by the existing halo ring and colour (`§7.3`)**, drawn above all effects.

### 4.6 Sky and time of day (the hero shot is dusk golden hour)

**Dusk golden hour (hero):**
- Sky: 5-stop vertical gradient (zenith to horizon, palette 2.2), plus a **conic or radial sun glow**: `radial-gradient(circle at 78% 82%, #FFF1C9 0 2%, #FFC070 6%, rgba(255,150,90,.55) 18%, rgba(200,90,140,.25) 38%, transparent 62%)`.
- Sun disc low on the horizon, partially occluded by the far city, plus a lens-style soft halo (`mix-blend-mode: screen`) and 6-8 faint **god rays**: a conic gradient `conic-gradient(from 250deg at 78% 82%, transparent, rgba(255,200,120,.12) 4deg, transparent 8deg, ...)` masked by a radial fade.
- Clouds: 3 layers, built from 5-9 overlapping blurred ellipses each, lit from below with a warm underside and a violet top (`linear-gradient` per cloud), slow parallax drift (60-120 s loop). Rim-lit edges via a slightly offset lighter copy.
- Birds: 5-7 tiny silhouettes crossing slowly (optional, Stage 1 polish).
- Tower grade: global overlay, `mix-blend-mode: soft-light` warm `#FF9A5A` at 25% on the lit side, and a cool `#2A2560` multiply gradient at 30% on the shade side and bottom. Long soft shadow from tower onto the city and ground, skewed gradient polygon at 25% alpha.
- City windows begin to light, lamps bloom, the roof beacon pulses.

**Other states (derived, Stage 3-ish):** dawn (rose to gold, cooler interiors still lit), day (blue gradient, white sun glare, interiors dim, windows reflect bright sky), night (deep indigo, moon, 60-90 stars with twinkle, all interiors glowing, strong bloom). One shared structure; states change gradient stops, grade overlay and lit alpha, with a 600 ms ramp (0.6 of `world-art-direction.md`).

### 4.7 Crisp HUD chrome

**Materials:** a single family. **Frosted dark glass** for bars and panels; **fine brushed-metal or warm paper** only for small inset pieces (buttons, badges).
- Panel: `background: linear-gradient(180deg, rgba(34,30,62,.62), rgba(18,16,38,.58))`, `backdrop-filter: blur(18px) saturate(1.4)`, `border: 1px solid rgba(255,255,255,.10)`, top inner highlight `inset 0 1px 0 rgba(255,255,255,.16)`, inner shadow `inset 0 -12px 24px -16px rgba(0,0,0,.45)`.
- Elevation (box-shadow stack): `0 1px 1px rgba(0,0,0,.25), 0 4px 8px rgba(0,0,0,.25), 0 16px 32px rgba(0,0,0,.30), 0 0 0 .5px rgba(255,255,255,.06)`.
- Hairlines: 1 px at 10-16% white; never thicker than 1 px for chrome (2 px only for focus/selection).
- Buttons: 3 states with real change (default, hover lift 1 px with brighter top highlight, pressed inset). Primary button uses the sun-gold gradient `#FFD38A` to `#F2A547` with a dark text and a soft outer glow.
- Typography: one display serif for the tower name and big numbers (e.g. a refined transitional face), one humanist sans for UI (the current Lato-like is fine), tabular numerals for money and time, weights 400/600 only, letter-spacing +0.02em on small caps labels, 12/14/18/28 px scale. Large numbers get a subtle top-lit gradient text fill.
- Icons: a single custom set, **1.75 px stroke at 24 px grid, round caps and joins, no fills**, optical size consistent; active state fills with the accent. Never mix emoji or filled icons with outline icons.
- Status colours are used only for state (alert `#FF5A3C`, success `#6FD3A0`, warning `#FFC070`), never decoration.
- Micro-motion: panels fade/slide 180 ms ease-out, numbers tick up, toasts slide with a soft overshoot. All animation respects reduced-motion.

---

## 5. Reference-quality techniques toolbox

### 5.1 What to use
| Technique | Use |
|---|---|
| **CSS box-shadow stacks** (3-5 layers, doubling blur and offset) | UI elevation; AO under props; slab shadows |
| **inset box-shadow** | Room box depth, inner shadows on panels, pressed buttons |
| **`radial-gradient` / `conic-gradient`** | Light pools, sun glow, god rays, vignette, lamp cones |
| **`linear-gradient` stacks and `repeating-linear-gradient`** | Metal brushing, fabric weave, wood planks, glass streaks |
| **`mix-blend-mode`** (`screen` for light/bloom, `multiply` for shadow/AO, `soft-light`/`overlay` for grade) | Lighting without redrawing colours |
| **`backdrop-filter: blur() saturate()`** | HUD glass only, max 4 panels visible, never over the animating world on large areas at 4K without a perf check |
| **SVG `feGaussianBlur`** | Bloom, soft shadows, atmospheric haze |
| **SVG `feTurbulence` + `feColorMatrix` + `feComponentTransfer`** | Noise textures, carpet, concrete, marble veins, paper grain; **bake once** |
| **SVG `feDiffuseLighting` / `feSpecularLighting`** | Bumped surfaces (marble, stone) and metal glints; bake once |
| **SVG `feDropShadow`, `feMorphology`** | Rim light, outline thickness for emissive signs |
| **`<symbol>` + `<use>`** | Prop library, 1 definition many instances |
| **CSS `filter: drop-shadow()`** | Rim light on characters, small props |
| **`mask-image` with gradients** | Haze fades, light shafts, glass vignettes |
| **CSS `@property` animated gradients** | Cloud drift, window flicker, beacon pulse without layout |
| **Offscreen bake** (`OffscreenCanvas` or SVG-to-image, then `<img>`/CSS background) | Every expensive filter result: static layers become bitmaps at 2x DPR |

### 5.2 What to avoid
- `feDisplacementMap` on linework (this is what made the v2 styles read as blurry/rough).
- Live lighting filters on moving content; large `feGaussianBlur` on animated nodes.
- More than one `backdrop-filter` stack over the moving world per frame.
- Any gradient banding: add 1-2% noise dither over big sky gradients.
- Pure black (`#000`) and pure white in the world; use tinted darks and lights.
- Hard 2 px outlines around everything: outlines only where a silhouette needs to separate, as dark tinted hairlines (0.75-1 px).

### 5.3 Performance budget (Chromium, mid laptop)
- Static world baked into 3-5 bitmaps at 2x DPR: no cost per frame.
- Live nodes: people (at most 60 animated with transform only), lifts, clouds (3), beacon, selection and fire overlays.
- Live filters: bloom layer re-blurred only when time-of-day or a light changes (cache). Fire may use one animated turbulence filter on a small region.
- Frame budget: under 6 ms scripting+paint at 1080p, under 10 ms at 4K. Test in Chromium DevTools with Paint Flashing and the Layers panel; a layer count under 60.

---

## 6. What to cut

1. **The dense text.** No list panels with 4-line items in the default state. Alerts become icon plus 2-4 word label. Problem details move behind a click or a hover card.
2. **Too many panels at once.** Default state shows only: slim top bar (name, date/time, speed, money, population, prestige), a left tool column of 5 icons, a 1-line bottom build bar that expands on demand, and at most **one** toast. Attention feed, Info panel and Overview map are summoned (rails as in `world-art-direction.md` 0.1), not permanent.
3. **Redundant prestige/progress chrome** in the top bar: merge prestige into a single compact pill.
4. **Per-skin style options.** One look ships first; skin switching is not a priority (flag for Tsuda: it is also a scope cut).
5. **Floor numbers on both sides plus a lift rail.** Keep one subtle numeral column hugging the tower.
6. **Decorative outlines, bevels and drop-shadows on HUD items** that do not serve hierarchy.
7. **Always-on badges** on every room (green checks). Show on hover/selection or only on exceptions.
8. **Cars, trees and street furniture beyond 3 hero objects** (a lamp post, 2 trees, a car) until Stage 3.

---

## 7. Prioritised work plan

### Stage 1: Hero tower shot, no HUD (the make-or-break stage)
Goal: a single 3840x2160 screenshot at dusk golden hour that Tsuda calls stunning on sight. If this fails, stop and revisit the approach (see section 8) before spending on UI.
1. Sky: gradient, sun, halo, god rays, 3 cloud layers, haze. (Day 1)
2. City: 3 atmospheric layers, lit windows, bloom, long tower shadow. (Day 1)
3. Tower shell: facade, slab thickness, AO, roof furniture, sign, beacon. (Day 2)
4. Materials library (baked textures): metal, glass, wood, carpet, marble, concrete, plaster, fabric. (Day 2)
5. Room kits: Office, Apartment, Lobby first (4 variants each = 12 rooms), then Restaurant, Hotel, Laundry, Vacant. (Days 3-5)
6. Characters: 4 templates, 3 poses, animation, shading, contact shadows. (Days 4-5)
7. Global grade, bloom layer, vignette, noise dither. (Day 6)
8. Perf pass, retained screenshots (dusk hero, day, night minimum) to `production/qa/evidence/`. (Day 6)

Exit review: art-director plus Tsuda sign-off on the dusk shot at 100% and 200% zoom, squint and grey tests.

### Stage 2: HUD chrome
1. Design tokens (glass, hairline, elevation, type scale, icon grid) in a single `ui-tokens` file. (Day 1)
2. Top bar, left tools, speed controls, one toast, build bar (collapsed and expanded). (Days 2-3)
3. Icon set at 1.75 px stroke (about 40 icons). (Days 2-4)
4. Right info card (selection) and attention rail (summoned). (Days 4-5)
5. Retained screenshots of each touched screen. HUD on top of the Stage 1 hero shot.

### Stage 3: Other screens
Main menu (the hero tower becomes the backdrop), options, build menu, facility info, lift inspector, tower report, finance report. Reuse the Stage 2 tokens. Remaining time-of-day states (dawn, day, night) and the remaining room types. Optional: secondary skins only if scope allows.

---

## 8. Honest view: can HTML/SVG/CSS reach "stunning"?

**For the UI chrome: yes, without reservation.** Frosted glass, hairlines, inner shadows, consistent icons and refined type are exactly what CSS does best, and Chromium renders it crisp at any DPR. This part will look premium.

**For the tower art: partially.** HTML/SVG can reach "polished, atmospheric and clean": a good sky, glowing windows, soft bloom, glass reflections, shaded props. I am confident this reaches a solid **"premium indie"** level (think a well-crafted web experience). What it struggles to reach is **"visually stunning" in the illustration sense**: painterly or rendered richness, subtle form modelling on characters and furniture, believable materials, and the thousand micro-decisions an illustrator makes per prop. Procedural gradients and noise get materials to "convincing at a glance" but not "beautiful up close". Characters are the weakest link: shaded, animated vector people can look good, but rarely lovely. With 10 room types times 4 variants plus the character set, the hand-authoring volume in SVG is also very large for the budget, which pushes toward simplification, which is the very thing that produced the clip-art.

**Recommendation: hybrid.**
- **Illustrated pipeline (Codex image generation on Tsuda's PC) for the tower art:** the dusk sky plate, the city layers, the facade and roof, the room interior backdrops (empty rooms, with light baked in), prop sprites and the character sheets. Generate as layered or separable assets: sky plate, city layers (3), tower shell, room backgrounds per type x variant (4), props as transparent PNGs, characters as sprite sheets (templates x poses). 
- **HTML/SVG/CSS for everything dynamic and the UI chrome:** time-of-day grade, bloom, window lit states (mask layers), light pools over the painted rooms, people animation (transform on sprite parts), clouds drift, fire, selection and badges, and the whole HUD.

Why this is the better bet: image generation gives the richness and surface quality that procedural SVG cannot, while CSS/SVG keeps the game live, crisp (UI), and re-lightable. The risks need to be named: (1) **consistency**: image generation drifts between rooms and sessions, so lock a style frame, a prompt template, a fixed palette and a light direction, and generate in batches against that reference; (2) **separability**: rooms and props must be transparent or modular, and dynamic lighting needs masks, so brief the generator for flat-lit assets and add the lighting in CSS; (3) **scale and sharpness**: generate at 2-4x target and downsample, and watch for AI artefacts at small sizes (hands, text, perspective). Text and signage (FOR RENT, tower name) stay in HTML. (4) Perspective: a flat elevation (orthographic side cutaway) generates far more reliably than perspective rooms, which matches the game's cutaway view anyway. Ask the creative director to confirm the pipeline and licence/usage position before committing.

**Suggested decision path (cheap and fast):** run Stage 1's sky + city + one office room + one lobby + one character set in BOTH ways (pure SVG, and Codex-generated plates with CSS lighting) and compare at 100% on Tsuda's screen. That is about 2 days of work and settles the question with evidence, not opinion. My expectation is the hybrid wins on the tower; the HTML-only path is the fallback if image generation cannot hold consistency.

---

## 9. Open questions for Tsuda
1. Approve one direction (Golden Hour Cutaway, section 2) and retire the three styles?
2. Approve the hybrid pipeline test (section 8), or insist on HTML/SVG only?
3. Accept the default minimal HUD (section 6), with the attention feed and info card summoned rather than permanent?
4. Dusk as the hero state; are day and night acceptable as derived variants?
5. Are skin options (multiple styles) now out of scope?
