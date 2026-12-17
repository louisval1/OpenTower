# Texture pass (perf audit section 3 / web export)

Branch `claude/web-perf`. Look-preserving changes only; no lossy compression applied.

## Changes made

| Change | Files | Effect |
|---|---|---|
| Mipmaps off for `assets/sprites/glossy/ui/*.png` | 39 (64x64) | Drawn 1:1 as 64 px item icons (`hud.gd` `ITEM_ICON_PX=64`, not under the world camera). About 0.33 MB RGBA8 saved of 0.64 MB GPU incl. mips (est.). Look unchanged. |
| Deleted legacy `assets/sprites/facilities/*_occupied_day_*` and `*_occupied_night_*` (+ `.import`) | 12 PNGs | Zero references: `tower_view.gd:285` only loads `<name>_vacant_{wall,furniture}.png`. Several were byte-identical duplicates. |
| Deleted `glossy/rooms/stairs_stack_check_384x512.png` (+ `.import`) | 1 PNG | Zero references (only mentioned in design/asset-requests/AR-005 as a delivery check image). |

Before/after: 226 -> 213 PNGs; PNG source on disk about 12.8 MB -> about 12.5 MB (facilities 18 -> 6 files, 3.0 MB RGBA8 -> about 1.0 MB, plus the check image 0.75 MB RGBA8). GPU RGBA8 estimate 48.3 MB -> about 46.5 MB (no mips) and about 64 MB -> about 61 MB with mips. `.godot/imported` was 14.9 MB before this pass (re-measure after a clean import for the exact figure).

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
