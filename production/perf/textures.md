# Texture pass (perf audit section 3 / web export)

Branch `claude/web-perf`. Look-preserving changes only; no lossy compression applied.

## Changes made

| Change | Files | Effect |
|---|---|---|
| Mipmaps off for `assets/sprites/glossy/ui/*.png` | 39 (64x64) | Drawn 1:1 as 64 px item icons (`hud.gd` `ITEM_ICON_PX=64`, not under the world camera). About 0.33 MB RGBA8 saved of 0.64 MB GPU incl. mips (est.). Look unchanged. |
| Deleted legacy `assets/sprites/facilities/*_occupied_day_*` and `*_occupied_night_*` (+ `.import`) | 12 PNGs | Zero references: `tower_view.gd:285` only loads `<name>_vacant_{wall,furniture}.png`. Several were byte-identical duplicates. |
| Deleted `glossy/rooms/stairs_stack_check_384x512.png` (+ `.import`) | 1 PNG | Zero references (only mentioned in design/asset-requests/AR-005 as a delivery check image). |

Before/after: 226 -> 213 PNGs; PNG source on disk (du) 12,792 KB -> 12,140 KB (facilities 18 -> 6 files, 3.0 MB RGBA8 -> about 1.0 MB, plus the check image 0.75 MB RGBA8). GPU RGBA8 estimate 48.3 MB -> about 46.5 MB (no mips) and about 64 MB -> about 61 MB with mips. `.godot/imported` was 14.9 MB before this pass (re-measure after a clean import for the exact figure).

Verified: `godot --headless --import` completes; gdUnit4 suite 399/399 passed, 0 failures (CI command from coding-standards.md).

## Mipmaps kept (judgement from src/)

Camera zoom steps are 0.25, 0.5, 1.0, 2.0 (`camera_rig.gd:13`, default index 1 = 0.5), filter is linear-mipmap (`project.godot:34`). Rooms (`tower_view.gd:273`, drawn at native 64 px/cell, 256 px floors), lift parts (`lift_view.gd`) and people (`people_view.gd:316`) are all world-space draws, so at 0.5 and 0.25 they are minified 2x-4x. Turning mipmaps off there would shimmer/alias while panning; kept. Structure, transport and `assets/ui/icons` were already off. People sheets also have no gutter between frames; mip bleed is a known risk but is a separate fix (pad cells) and needs art input.

## Unreferenced files (literal-name grep; dynamic names checked by hand)

Deleted: see above. Left in place, proposed for removal after owner/art-director confirmation:
- `assets/sprites/glossy/lift/env_lift_shaft_tilecheck_256x768.png`: check image, no reference.
- `assets/sprites/transport/escalator.png`: no reference in src or data (only stairs.png used as fallback).
- Lift door-open frames 01-04 (`env_lift_door_open_*`, `env_servicelift_door_open_*`) and `ui_lift_lamp_strip_0-4`, structure `lobby_*`/`empty_floor_*`: show as unreferenced by literal grep but are loaded through format strings (`lift_view.gd:32,38,41`, `tower_view.gd:188`); KEEP.
- Legacy `facilities/*_vacant_*` (6 files): still the fallback for office, apartment, snack_bar (`tower_view.gd:34-38,285`). Removable only if glossy coverage is guaranteed.

## Proposal: VRAM compression (NOT applied, needs art-director sign-off)

Everything is `compress/mode=0` (lossless), so the export preset's `vram_texture_compression` flags do nothing today.

- Candidate: room art, 43 files, 26.1 MB RGBA8 (about 34.8 MB with mips). Mode 2 VRAM-compressed with DXT5/BC3 (S3TC) or ETC2 RGBA8 is 8 bpp: about 6.5 MB (about 8.7 MB with mips). Saving about 20-26 MB GPU. Lift (5.0 MB) could follow, giving about 4 MB more saved.
- Quality risk: glossy gradients and soft specular highlights show 4x4 block banding and chroma bleed; alpha edges of the room silhouettes soften; dark areas band most. "Glossy 3D, crisp" is exactly where this shows. Keep people sheets (sharp alpha, packed frames) and UI icons lossless. Needs an A/B screenshot review at zoom 1.0 and 2.0 by art-director.
- Web: desktop browsers expose S3TC/BPTC, mobile browsers expose ETC2/ASTC, so both `for_desktop` and `for_mobile` must be on in the preset to get compression everywhere; the exported pck then holds both encodings (roughly doubling that texture set in the pck, so pck grows rather than shrinks). Mode 3 (Basis Universal) ships one small file and transcodes at load to whatever the GPU supports, but costs load time on the single-threaded web build and is lower quality; test it on room art before choosing. In gl_compatibility ETC2 on desktop may be software-decoded, so verify the fallback path.
- Alternative with no quality risk: lazy-load variants and dirty twins (audit section 4).

## Art director verdict

Date 2026-12-17. Verdict: **APPROVE FOR A SUBSET, pending A/B captures. Reject for the rest.** Reviewed: art bible sections 1, 4 (polished and crisp, one specular, no blur), a sample room (`env_penthouse_l3p1_640.png`), and `production/qa/evidence/perf-lifts-cloud-capture.png`. I did not run an encoder; the judgement is from the art and from known S3TC/ETC2 behaviour, so the captures below decide, not this text.

What the art shows: the rooms are smooth painted-render surfaces: a window sky gradient (the worst banding case, a slow blue ramp), long lacquered-wood floor gradients, soft brass highlights and cream plaster walls. Alpha is mostly full-rect (room slabs), so alpha-edge softening is a minor risk for rooms; it matters for the `_glow` overlays and endcaps. At the default zoom 0.5 the textures are minified 2x and the cloud capture shows rooms as small, busy thumbnails: 4x4 block artefacts average out there. At 1x they are visible on skies and floors; at 2x (2x magnification) blocks and chroma bleed on the brass/wood edges will read as a quality drop, which contradicts pillar 1 and Tsuda's HD/crisp/polished goal. Zoom is player-controlled, so "default zoom only" is not a safe basis for approving hero art.

| Category | Decision | Reason |
|---|---|---|
| Dirty-room twins (`*_dirty_*`, 8 files: hotel single x3, double x3, penthouse x2) | APPROVE (after capture check) | Transient state, already degraded by design, lowest scrutiny, same gradients as the clean twin so the test is cheap. |
| Tier-3 large rooms (bistro, boutique, carpark, cinema, clinic, eventhall, recycling; 1280-1920 px wide) | CONDITIONAL: approve only if captures at 1x and 2x pass | Biggest memory win per file, and mostly viewed zoomed out, but each is a hero shop front. Decide per file. |
| Office, apartment, cleaning, security, snackbar (repeated tiles) | HOLD; second wave after the subset ships | Seen many times side by side, so any block pattern repeats and reads as a texture flaw. |
| Lobby main/endcaps, stairs, escalator and steps, skylobby, emptyfloor, hotel single/double clean, penthouse clean | REJECT (stay lossless) | First-read hero art, brass and glass highlights, sky ramps; or small enough that the saving is negligible. |
| All `*_glow` overlays | REJECT | Soft additive radial gradients: the worst case for banding, and alpha is the content. |
| People sheets, UI icons, lift art | REJECT (as proposed) | Sharp alpha and packed frames. |

Also: the proposal says 43 files, but the folder holds roughly 100 PNGs including glow and escalator frames; re-count the real candidate set before quoting savings. Prefer BC7 (BPTC) over DXT5 on desktop web if the browser exposes it: same 8 bpp, much better gradients; ETC2 on mobile. Do not use Basis Universal for room art until it passes the same captures (lower quality, load-time cost). Zoom-out-only assets would need a zoom-aware texture swap, which is out of scope; do not assume it.

### Test plan (all must pass before shipping)

1. Build two web exports of the same save from one commit: lossless baseline and compressed subset. Store pairs in `production/qa/evidence/` named `perf-tex-<asset>-<zoom>-{lossless,vram}.png`.
2. Capture at zoom 0.5 (default), 1.0 and 2.0, for each subset file, at native browser resolution; also a 2x-DPR capture at 1.0.
3. Crop and enlarge (nearest, 400 percent) these regions: window sky gradient, floor gradient, brass fixtures/lamps, darkest wall area, and room edges against the slab. Place lossless and compressed side by side plus an abs-difference image amplified 8x.
4. Pass criteria: no visible contour steps in skies or floors at 1.0 and 2.0 at normal viewing size; brass and wood edges show no chroma fringing; dirty and clean twins still read as the same room. Any file failing at 2.0 goes back to lossless.
5. Repeat on a mobile browser (ETC2 path) and on desktop with the S3TC/BPTC fallback. Check the pck size growth noted above.
6. Art director signs off on the captures; record the approved file list in this document before any `compress/mode` change is merged. Re-run the gdUnit4 suite and capture one full-tower shot (as in `perf-lifts-cloud-capture.png`) after.
