# Day/Night Lighting (art spec)

Status: draft for director approval. Owner: art-director. Implementation: technical-artist and gameplay-programmer. Art bible section 8 summarises this. Assets: `design/asset-requests/AR-011-day-night-glow.md`.

## 0. Principles
- Day art is baked and is the default. Night is **one ambient multiply on structure + additive glow sprites + a sky backdrop**. No `Light2D` anywhere (art bible section 8 originally said downlights as Light2D; superseded, downlights are painted into the `_glow` masks).
- Clock: `hour = (minute % minutes_per_day) / 60.0` (1440 min per day, 120 real s at 1x, so 1 game hour = 5 real s; 10x = 0.5 s). Every transition below must read as a calm drift at 1x and not strobe at 10x.
- Lighting follows the people: windows glow because the room is occupied, not because the clock says so (see section 2). Sunset 19:15 lands inside the apartment come-home window (18:00-21:00) and just after the office leave window (17:00-18:00), so the first lit windows read as "people got home".

## 1. Keyframes (game hour, wraps at 24)
`d` = darkness scalar (0 day, 1 full night), drives glow gating and star/lit-skyline alpha. Ambient = `Color.WHITE.lerp(tint, strength)`, applied as `self_modulate` on the tower structure draw (not on children, so people, glow and UI are not double-tinted).

| Key | Hour | Sky top | Sky horizon | Ambient tint / strength | d | Sun / moon | Stars |
|---|---|---|---|---|---|---|---|
| Night | 00:00 | #0F1632 | #27386B | #55608E / 90% | 1.00 | moon high-left of centre, full | 100% |
| Pre-dawn | 05:00 | #1E2A55 | #5A6A9E | #6970A0 / 75% | 0.85 | moon sets right, sun not up | 60% |
| Dawn | 06:30 | #5E7DB5 | #F2A27A | #FFD2B0 / 25% | 0.40 | sun disc at horizon left, glow warm | 0% |
| Day | 08:30 | #7FB6E6 | #9CC9E8 | white / 0% | 0.00 | sun high | 0% |
| Day (end) | 16:30 | #7FB6E6 | #9CC9E8 | white / 0% | 0.00 | sun high right | 0% |
| Golden hour | 17:45 | #7FA3D0 | #F5C27A | #FFC98F / 30% | 0.15 | sun low right, large warm glow | 0% |
| Dusk | 19:15 | #3A3F7A | #E0805C | #756AA5 / 65% | 0.70 | sun gone, moon rising left | 30% |
| Night | 21:00 | #0F1632 | #27386B | #55608E / 90% | 1.00 | moon | 100% |

Between 21:00 and 24:00 and 00:00 the night key holds. Day hold 08:30-16:30 gives about 40 real s of clean baked art per day at 1x. `SKY` const #9CC9E8 in `src/main.gd` equals the day horizon colour; keep it as the clear-colour fallback and update it to the current horizon colour on each quantised step.

**Sun and moon.** Screen-space discs on a shallow arc: x runs 10% to 90% of viewport width, y follows a parabola from the horizon line (about 68% of screen height) to 18% at the apex. Sun is up 06:00-18:30 (apex 12:15), moon 18:30-06:00 (apex 00:15). Only a 5% vertical parallax from camera pan so they stay in the sky when the player climbs the tower. Sun glow and moon halo are additive and scale 1.0 at the horizon keys, 0.7 at apex.

**Skyline silhouettes (two parallax layers, behind the tower).**
- Far layer: scroll factor 0.15, tinted to a colour between the sky horizon and the ground (day #A9C4DA at 70% alpha, night #1A2447). Near layer: scroll factor 0.30, day #8FA9C2, night #121A38. Both are neutral-grey source art, tinted by `modulate` per keyframe (colour lerped like the sky).
- Anchored to street level: they sink as the camera climbs and are fully off screen above about floor 25 (no hard edge, sky gradient only).
- **Lit windows:** each layer has two additive masks (`_litA`, `_litB`) of different windows. Alpha A = smoothstep(0.35, 0.75, d), B = smoothstep(0.60, 0.95, d), so the city fills in unevenly. Colour baked warm; no per-frame animation.

## 2. Lit windows and lamp glow per room
One `_glow` mask per room sprite variant (see AR-011): additive, black = nothing, pre-coloured (windows warm, lamps warmer, screens cool). The engine draws it at the exact room rect after structure, with `modulate.a = glow_level * 0.6`.

`glow_level(placement, t)` = `gate_dark * gate_use`, smoothed (fade 15 game min, about 1.25 s at 1x; fade out delayed by the placement's `off_delay`).

- `gate_dark = smoothstep(th, th + 0.2, d)` where `th = 0.15 + 0.55 * h1`. This makes windows switch on one by one across golden hour to dusk instead of all at once.
- Determinism: `h1`, `h2`, `h3` are three hashes in [0,1) of `(placement uid, cell.x, cell.y)`, with no RNG state and no per-frame random, and they are the same after load. `h2` picks the glow tint, `h3` jitters bedtime. The variant seed in the save is not reused, so the mapping stays stable when variants change.
- Tint pick (multiply on the baked mask colour, then clamp): `h2 < 0.45` neutral warm (white), `< 0.80` softer #FFD9A0, else deeper #FFB066 at 90%. Offices also get 20% cool screen colour already baked in the mask.

Rules are data: `assets/data/glow_rules.json` (schema in its `_doc`), evaluated by `GlowModel`. Inputs: `present` (people inside this game minute; hotel rooms count 1 while the guest is checked in, 0 when vacant or dirty; apartment residents count while asleep at home, 0 when out), `leased`, minute of day, `empty_minutes` (game minutes since the last person left, tracked by `GlowLayer`; unknown after load = no closing lamp). `glow = gate_dark * night_level + (1 - gate_dark) * day_level`, where `day_level` (rule field, default 0) applies only while someone is inside (always-rooms: steady). Staffed workplaces (office 0.55, snack bar, bistro, boutique, event hall, cinema, clinic, cleaning crew 0.5, lobby 0.25 steady) show interior lights by day; homes and hotel rooms use 0. A room lights while someone is inside and goes dark when the last person leaves (after `off_delay`). The fade smooths flicker to a gentle shimmer.

| Room | Rule |
|---|---|
| Office | Lit while a worker is inside, also by day (`day_level` 0.55: subtle against the day art; off a few minutes after the last worker leaves). Empty at night: 10% keep a desk lamp (level 0.35, leased, 18:00-23:00), 8% a cleaner light (0.3, 19:00-21:00). Vacant never lit. |
| Apartment, condo | Lights OFF by day even when home (`day_level` 0); switch on one by one as it gets dark (per-placement `th`) while a resident is home and awake; wake-up lights show only while still dark, then fade off with the day. Lit while a resident is home and awake. Home `th = 0.40 + 0.40 * h1` (on staggered 18:30-21:00, all off by 06:30 while dawn d=0.40; no home lamp at 07:00). Bedtime `23:00 + 45 * h3` min, wake `05:45 + 45 * h3` (data: `sleep`, matches `room_variants.json`; wake capped 06:45). Condo uses the same rule. After bedtime 12% (`h4`) keep a dim cool TV-flicker level (0.2 +/- 0.06, steps every 3 game min). Residents out: dark. |
| Hotel single / double | Lit while the guest is checked in and awake (same bedtime). After bedtime 30% keep a bedside lamp (0.2). Vacant or dirty: dark. |
| Hotel penthouse | Same, bedtime and wake 90 min later, 50% bedside lamp (0.25). |
| Snack bar, bistro, boutique | Lit while a customer or staff is inside. After the last leaves, a dim "closing-up" lamp (0.35; boutique 0.3) for 30 game min, then dark. Bistro `th = 0.1`. |
| Event hall, cinema | Like the above with `th = 0.1` (brightest at dusk), closing lamp 20 min at 0.3. Cinema also keeps a marquee lamp (0.25) 17:00-23:00 when empty. |
| Clinic | Lit while someone is inside; empty keeps a cool night-light (0.2) all night. |
| Car park, recycling plant | Steady lamps, level 0.6, whenever dark enough. |
| Cleaning crew | Lit while staff are inside. |
| Security | Always (24h post), level 0.8, cool-white. |
| Lobby | Always, `th = 0.35` fixed (lights first at dusk, mild 0.25 by day), brass #FFD08A, level 1.0. |
| Sky lobby | Always, level 0.9, `th = 0.35`, brass. |
| Stairs | Always, single wall lamp, level 0.7; `th` 0.40..0.70 by hash (off by day, on from about 18:30; car park, recycling, security same band). |
| Empty floor / vacant / under construction | Never. |

`GlowModel.night_lamp_active(uid, cell, def_id, minute, darkness) -> bool` is true in the asleep bedside/TV subset state (layer draws the `_glow_night` mask instead of the main-lights mask).

Status stays readable without colour: glow never carries state (art bible: icons and overlays do that). Alert red and signal amber are never used in glow tints.

## 3. Transition curves
- Between consecutive keys at hours `h0 < h1`: `u = smoothstep(0, 1, (h - h0) / (h1 - h0))`. Lerp sky top, sky horizon, tint colour, tint strength, `d`, sunglow scale, star alpha, skyline colours with that `u`. Linear sRGB lerp is acceptable because adjacent keys are hue-near; the two crossings that are not (golden to dusk, dusk to night) already have the intermediate keys placed to avoid grey mid-points.
- Wrap: the key list is evaluated at `h` and `h + 24` for the final segment; the night key at 21:00 holds until 24:00 (same values as 00:00).
- Glow fade is time-based (game minutes), not frame-based, so pause freezes it and 10x speeds it with the clock.
- Skipping time (load, jump): evaluate the pure function at the current minute and snap, with no animation.
- Keys live in data (`assets/data/day_night.json`), not code, per the data-driven rule. The art values above are the defaults.

## 4. Web performance budget (gl_compatibility)
- **Zero `Light2D`, zero `CanvasModulate`-per-room, zero `SubViewport`, zero screen-reading shaders** (no `hint_screen_texture`: forces a framebuffer copy on web).
- At most **one** custom shader: sky gradient (`canvas_item`, two colour uniforms, vertical lerp, no texture reads, no branching). Everything else uses stock sprites and `CanvasItemMaterial`.
- Structure tint = one `self_modulate` on the tower draw node. People get a gentler tint (60% of structure strength) on their own node.
- Glow: `CanvasItemMaterial` with `blend_mode = BLEND_MODE_ADD` on a single sibling node (not a child of the tinted node), drawn only for placements inside the visible rect (the existing cull) with `glow_level > 0.02`. Budget: 80 visible glow draws and 6 sky/skyline draws per frame (4 skyline masks counted); batched where texture order allows.
- Redraw discipline: quantise `d` to 1/32 steps and the clock to 5 game minutes for sky and tint; call `queue_redraw` on the glow node only when a level step changes or an occupancy flag flips. At 1x that is a few redraws per real second at most.
- Texture memory: glow masks are mostly black; deliver them as RGBA PNG with VRAM compression off (banding on gradients) but cap total glow set at 6 MB decoded. Starfield and skyline strips are tiled, not full-screen.
- Sky layers sit on a `CanvasLayer` at layer -10 so they ignore camera zoom; skyline and stars scale with zoom by a fixed 0.5 factor so zoom 3 does not blow up softness.

## 5. Verification
- Retained screenshots in `production/qa/evidence/` for: dawn (06:30), day (12:00), golden (17:45), dusk (19:15), night (00:00), pre-dawn (05:00) with a mixed tower (office, apartments, snack bar, lobby, stairs).
- Contrast check: structure at night must keep text-free props readable; wall luminance after tint at least 35% of day luminance.
- A frame-time capture on the web export at night with 60 rooms visible, compared with day: the delta must be under 0.5 ms on the reference browser.

**Hotel lights follow guests (PR after #188).** Hotel rooms use `sleep_from_residents` with `Simulation.guests_of`: main lights go off exactly when the room's guests are drawn asleep; an empty room falls back to the hash bedtime (`legacy_when_empty`). Suites (hotel_double, hotel_penthouse) use a fixed `#FFE6B8` tint; window glow must read as interior lamp light, never as sunset (art director ruling; masks to be corrected by AR-028).
