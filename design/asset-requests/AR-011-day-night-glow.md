# AR-011: Day/night glow masks, skyline, stars, sun and moon

- **Status:** in progress (batches A and B delivered; C waits for go)
- **Intended use:** design/quick-specs/day-night-lighting.md (engine night tint + additive glow). Same style rules as AR-005: Glossy 3D look, interior cutaway only, key light upper left, no text, no people, no red or amber glow (those are reserved for status).
- **Delivery split:** batch A (existing rooms) first, batch B (sky) second, batch C (M5 rooms) only after the AR-010 sprites are accepted.
- **Dimensions:** every `_glow` mask is the same pixel size as its day sprite (existing rooms are `<w> x 256`).
- **File format:** .png RGBA (sRGB). **Deliver to:** `assets/sprites/glossy/rooms/` (masks), `assets/sprites/glossy/sky/` (sky). No `.import` files needed.
- **Glow mask rules (the important part):**
  - Pure additive light: the mask is the light itself on **black with alpha 1.0** everywhere (RGB where there is no light is 0,0,0). The engine adds it on top of the tinted room, so anything non-black brightens the room.
  - Paint light only where it comes from: windowpane fill (flat warm #FFC477 with a soft inner gradient, leave the mullions dark), ceiling downlight pools on the floor (soft, 40-60 px radius, #FFD9A0), lamp shades and desk lamps, screens and monitors (cool #BFD9FF, small), wall lamps. Never repaint props or walls.
  - Peak value about 75% brightness (no pure white blown areas), because the engine scales by 0.6 alpha and adds. Keep windows around #E0A860 to #FFC477, lamps #F2C27A to #FFD9A0.
  - Align pixel-exactly to the day sprite (same window positions, same lamp positions). Verify by overlaying; one-pixel drift is a reject.
  - Back-wall windows only. No light spill past the slab or outside the room's edges (6 px cut-wall edges stay black).
  - One mask per sprite variant, because windows and lamps differ by layout and prop set.
- **Naming:** `env_<room>_<id>_<w>_glow.png`, for example `env_office_l1p1_576_glow.png`. Dirty hotel variants get no mask.

## Batch A: masks for existing rooms (29 files)
| Room | Variants | Mask files | Size | Contents |
|---|---|---|---|---|
| Office | l1p1, l1p2, l2p1, l2p2, l3p1, l3p2 | 6 | 576x256 | window panes, ceiling downlights, desk lamps, a few cool monitor screens |
| Apartment | l1p1, l1p2, l2p1, l2p2, l3p1, l3p2 | 6 | 896x256 | windows, floor and table lamps, warm downlights, small TV in cool blue |
| Snack bar | l1p1, l1p2, l2p1, l2p2 | 4 | 768x256 | windows, pendant lamps over tables, counter light, no sign |
| Hotel single | l1p1, l1p2, l1p3 | 3 | 256x256 | window, bedside lamp |
| Hotel double | l2p1, l2p2, l2p3 | 3 | 384x256 | window, two bedside lamps, soft downlight |
| Cleaning | l1p1, l1p2 | 2 | 896x256 | window, strip light, cool utility lights |
| Security | l1p1, l1p2 | 2 | 896x256 | window, cool monitor wall, desk lamp |
| Lobby | main | 1 | 768x256 | big windows, brass chandelier pool, reception lamp, door light |
| Lobby endcap | endcap | 1 | 128x256 | wall lamp only |
| Stairs | main | 1 | 384x256 | the one wall lamp pool, nothing else |
| Total | | 29 | | |

(Empty floor, vacant and under construction rooms have no mask. Recount against the filesystem if variants are added: one mask per day sprite except dirty and emptyfloor.)


## Batch B: sky (neutral source art, the engine tints it)
- **Skyline strips** (`assets/sprites/glossy/sky/`), horizontally seamless, flat silhouettes with simple blocky towers, antennas, a water tank, no text, no recognisable landmarks, no red:
  - `env_skyline_far_1024x192.png`: low, dense, light grey-blue #B9C9D8 shapes on transparent background.
  - `env_skyline_near_1024x256.png`: taller, darker, #8798AB, more variety, windows are dark flat panes only (no light).
  - Lit masks, additive, on black, aligned to the silhouette above: `env_skyline_far_litA_1024x192.png`, `env_skyline_far_litB_1024x192.png`, `env_skyline_near_litA_1024x256.png`, `env_skyline_near_litB_1024x256.png`. A and B light different windows (about 25% of windows each, no overlap), warm #FFC477 and a few cool #BFD9FF.
- **Stars:** `env_stars_a_1024x512.png` and `env_stars_b_1024x512.png`, tileable both ways, transparent background with about 120 small white to pale-blue stars (1-3 px, three brightness levels, a few 4-point glints). B is a different star set at the same density; the engine cross-fades A and B for a slow twinkle. No constellations, no shooting stars.
- **Moon:** `env_moon_disc_128.png` (soft grey-cream crescent-free full disc, subtle maria, glossy rim light upper left, transparent outside) and `env_moon_halo_256.png` (additive, black background, soft radial #BFD0FF falloff).
- **Sun:** `env_sun_disc_128.png` (warm white disc, no rays, transparent outside) and `env_sun_glow_512.png` (additive, black background, radial #FFE3A8 core to black, smooth falloff, no banding: 8-bit dither at the edge).
- **Verification:** deliver a composite preview `sky_preview_noon_dusk_night_1280x720.png` of the sky pieces over the keyframe colours in the spec (sky top and horizon from the table), to check tint behaviour.

## Batch C: M5 rooms (after AR-010 acceptance)
Same rules as batch A, same size as each AR-010 sprite, naming `env_<room>_<id>_<w>_glow.png`:
bistro l3p1-3 (1280x256, candle and chandelier pools), boutique l3p1-3 (768x256, display lights), event hall l3p1-2 (1536x256, stage spots, cool), cinema l3p1-2 (1920x512, screen glow cool plus aisle lights), clinic l3p1-2 (1536x256, cool mint light), recycling l3p1-2 (1536x256, lamps only), car park l3p1-2 (896x256, lamps only), sky lobby t1, t2 (512x256 tiles, seamless) plus endcaps (128x256). That is 16 room masks + 2 sky lobby tiles + 2 sky lobby endcaps = 20 masks.

- **Notes:** Generate one office mask first, overlay it on the day sprite in a night mock (multiply #5B6A9A 55% then add the mask at 60%) and send for review before the rest. Verify size, exact alignment and that no pixel outside lights is above 4/255. Report after each batch.
