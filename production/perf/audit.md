# Static performance audit (web build, gl_compatibility, WASM)

Scope: read-only audit of `src/`, `assets/`, `export_presets.cfg`, `project.godot` on branch `claude/web-perf`. Target: 5-11k people, 100 floors. Nothing here was profiled in a browser. Estimates marked (est.) are derived from `production/perf/baseline-sim.md` (native CPU; web GDScript 2-4x slower) and from reading the code. Every item needs a browser capture to confirm before and after a fix.

Note: `baseline-sim.md` refers to `tests/perf/view_bench.gd` for node counts. That file does not exist in the repo (only `sim_bench.gd`). The node counts below come from reading the code.

## Ranked findings (expected impact on web)

| # | Finding | Where | Expected impact |
|---|---|---|---|
| 1 | People view redraws every frame and re-walks every person, even when paused | `src/tower/people_view.gd:86-88`, `src/sim/simulation.gd:257-293` | Highest |
| 2 | Per-person draw command with a transform change, texture switching across 30 sheets (batch breaks) | `people_view.gd:249-287` | High |
| 3 | Lift view redraws every frame; tower view redraws on every sim minute and rebuilds/sorts the placement list | `lift_view.gd:82-84,174-186`, `tower_view.gd:55-62,245`, `tower_model.gd:244-250` | Medium-high |
| 4 | Texture memory: all room/people art is lossless RGBA8 on the GPU, plus mipmaps on 149 of 226 | `*.png.import`, `project.godot:38-39` | Medium-high (load time, heap, mobile browsers) |
| 5 | Per-person Dictionary state and per-frame Array allocations in the draw path | `people_view.gd:261-276` | Medium |
| 6 | Export: `.pck` carries all art uncompressed; no lazy loading; web server compression is outside the project | `export_presets.cfg` | Medium (download time) |

## 1. Rendering: how people and rooms are drawn

Architecture: no per-person nodes. `PeopleView`, `TowerView` and `LiftView` are three `CanvasItem`s that custom-draw everything in `_draw`. That is the right shape for 5-11k people (no scene-tree cost), so the cost sits in CPU work per frame and in canvas command count.

**People (`src/tower/people_view.gd`)**
- `_process` calls `queue_redraw()` every frame whenever `sim != null` (`:86-88`). It also connects `camera.moved` (`:75-76`), which is then redundant. At 0x speed (paused) and when nothing moves, it still redraws at full rate. Fix: redraw only when the sim minute/fractional time advances or the camera moves. People motion is interpolated by `clock.time_minutes()` (`simulation.gd:259`), so redraw is needed while the clock runs, but not while it is paused.
- Each `_draw` calls `sim.people_view_rows` (`:246`), which loops over ALL persons in the `_persons` dictionary (`simulation.gd:265`), not just the visible ones. The viewport culling is a per-person test inside that O(N) loop, and each person still costs `trip.segment_at(t)`, lerps, and `current_stress()` plus `stress.tint()` before the cull check for the stress part (`:289`) only on survivors. Native: 3.7 ms for 85 rows and 3.5 ms for the whole tower at 6870 people (`baseline-sim.md:70`). The cost is dominated by the walk over 6870 persons, so it does not shrink when zoomed in. Web at 2-4x: about 7-15 ms per frame (est.), which on its own is most of a 16.7 ms frame. At 11k people it scales linearly.
  - Fix options: (a) spatial index by floor (only walk floors in `y0..y1`, persons grouped per floor bucket and per HOME/trip state); (b) skip HOME persons by keeping a separate "moving" list, since `p.loc == HOME` persons are static and only need drawing in visible rooms; (c) run rows at a lower rate (for example 30 Hz) and interpolate. Owner: engine-programmer / gameplay programmer.
- Draw loop (`:249-276`): the lane loop runs `lane_count` (3, `assets/data/simulation.json:7`) passes over all `n` rows (`for li ... for i in n`), so rows are scanned 3 times with `continue` on non-matching lanes. Fix: bucket rows by lane when `people_view_rows` fills them (or sort once).
- Draw calls: one `draw_set_transform` + `draw_texture_rect_region` + a second `draw_set_transform` reset per person (`:282-287`). That is 3 canvas commands per person. In the compatibility renderer, consecutive items batch only when texture, modulate/state and transform allow it; the per-person transform and a texture chosen by `uid*13 mod 24` (`:112-113`) mean adjacent draws use different sheets, so effectively one GL draw per visible person (est.; verify with `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`). A zoomed-out 100-floor view with 3-7k visible people means thousands of GL draws per frame, which is the web bottleneck on mobile GPUs.
  - Fix options: (a) draw by sheet: group rows by sheet index and lane shade, so each sheet is one contiguous run (no texture switches), and avoid `draw_set_transform` for the flip by passing a negative-width `Rect2` for dst with `draw_texture_rect_region` (supported for flip) or keeping a left/right pair; (b) atlas the 30 sheets into one texture so everything batches into a few draws; (c) use `MultiMeshInstance2D` with per-instance custom data for frame and flip (one draw call for all people; best at 5-11k); (d) when zoomed far out (people under ~3 px) draw `draw_rect` dots or skip people and show density only. Owner: technical-artist (atlasing/batching) with the UI/gameplay programmer.
- Allocations per frame in `_draw`: `_pending.append([foot, head_top, level])` creates an Array per stressed person (`:276`); `Color(shade, shade, shade)` and `Rect2` temporaries per person (`:285-286`); `Vector2` returns from `foot_position`. Small each, but with GC-free refcount it is still allocator churn in WASM. Use parallel PackedVector2Array/PackedInt32Array for pending.
- Per-person dictionary lookups per frame: `_role_of`, `_last_x`, `_facing_left`, `_head_tops` (`:261-271`, `:207-214`). Each is a hash lookup with boxed Variants, roughly 4-6 per person per frame, 30-60k lookups at 7-11k people if all are visible. The three uid-keyed dictionaries also grow without bound (no pruning on person removal) which is a slow leak. Fix: have the sim row buffer carry facing direction and sheet index (it already carries uid), or use PackedArrays indexed by dense person id.
- `_head_tops` and `_overlay_padding` call `get_image()` (`:199,:301`) once per sheet; for VRAM-compressed textures this would decompress, and on the web `get_image()` on a texture is a readback that can stall. Precompute at import time or from the source PNG.

**Rooms (`src/tower/tower_view.gd`)**
- Rooms are one `draw_texture_rect` per floor per placement (`:271-273`, "one flattened sprite per floor"). Placements are only drawn when intersecting the visible rect (`:247`), good. Stairs repeat per floor.
- `queue_redraw()` is called on `model.changed` (`:50`), camera move (`:26`), and every `sim.minute_ticked` via `bind_dirty` (`:57`, `main.gd:49`), i.e. 12/s at 1x and up to 120/s at 10x, regardless of whether any room changed state. Each redraw: `model.placements()` allocates a new Array and sorts all uids (`tower_model.gd:244-250`; 426 placements in the bench tower), `_placement_rect` per placement, `structure_at` per cell via Dictionary with `Vector2i` keys over the visible cells x floors (`:178-179`, `tower_model.gd:233-234`), `model.catalog.get_def` per placement. Fix: redraw only when a dirty-state actually flips (the sim knows when a room turns dirty/clean; emit a signal for that), keep a cached sorted placement array invalidated by `changed`, cull via a per-floor index.
- The room/floor labels use `draw_string` per visible floor each redraw (`:145-147`); text shaping is slow in WASM. Cache or draw fewer labels at far zoom.
- `_draw_facility_sprites` calls `_room_texture` and `variants.sprite_path`/`dirty_sprite_path` which build path strings per placement per redraw (`:66-72`); `_abs_sprite` then does a Dictionary lookup by String. String formatting per placement per redraw is avoidable: cache texture per placement uid and invalidate on dirty change.
- Batching: room textures differ per room type/variant (43 files), so draws batch only within runs of the same texture. Expected: roughly one GL draw per visible placement-floor. Acceptable (hundreds), but atlasing `glossy/rooms` would help on web (technical-artist).

**Lifts (`src/tower/lift_view.gd`)**
- `_process` -> `queue_redraw()` every frame (`:82-84`) plus camera connection. `_draw` loops over all placements via `model.placements()` (sort + alloc each frame, `:183`) and re-fetches `catalog.get_def` per placement. `_glossy_ready()` and `_service_ready()` (`:130-155`) loop over many `_tex()` Dictionary lookups with string concatenation; if called per shaft per frame this is wasteful (check call sites in `_draw_shaft`). Cache the ready flags once. Fix: redraw only while a car is in motion or the clock runs.

**HUD (`src/ui/hud.gd:364`)**: `_process` only refreshes when `_sim_dirty`; fine. `main.gd:211-214` calls `sim.sync_with_model()` every frame before `advance`; native cost after an edit is 0.5-8.4 ms (`baseline-sim.md:70`), and `step_minute` calls it again (`simulation.gd:139`). Confirm it early-outs when the model did not change (not measured per frame without edits).

**Other `_process` users in `src/`**: `camera_rig.gd:74`, `build_controller.gd:96` (not audited deeply; both small). No `_physics_process` anywhere in `src/` (grep), so no physics tick cost; keep it that way, and consider disabling the physics engine (`physics/2d` unused) in project settings for the web build.

## 2. Per-frame allocation summary (src/)

Per frame at 7k people, steady state (est. counts, to verify with a profiler):
- `people_view_rows`: no allocation (reuses `_rows`); good (`people_view.gd:62`, `simulation.gd:258`). But `p.trip.segment_at(t)` may return an object reference only (no alloc). Fine.
- `_draw` in people view: per stressed person one Array, per person several Vector2/Rect2/Color value temporaries (stack, cheap in GDScript but each is a Variant op).
- `TowerView._draw` and `LiftView._draw`: `model.placements()` builds and sorts a new `Array[Placement]` every redraw (tower: 12-120/s; lift: 60/s). 426 placements sorted per call. Cache.
- Path strings via `sprite_path`/`dirty_sprite_path` per placement per redraw.
- Sim: heap growth of 39 MB and 47k objects over 3 days at 6870 pop (`baseline-sim.md:70`) is fine; route cache entries 10k.
- Day-1 spikes: max step 5.3 s at 6870 pop (`baseline-sim.md:46`) is a visible hang on the single web thread (no threads, see section 4). Even 2.5 s for 200 cold route plans (`:70`) would freeze the browser tab. This is a sim item, not a rendering one, but it is the largest hitch risk on web: spread the move-in work over frames or time-slice it.

## 3. Texture memory

226 PNGs under `assets/` (456 files including `.import`), 13 MB of PNG source, 48.3 MB as RGBA8 in GPU memory without mipmaps. All have `compress/mode=0` (lossless) in their `.import`; 149 of 226 also generate mipmaps (`project.godot:38-39` sets `mipmaps/generate=true` as the importer default; 77 files override it off). Mipmaps add about one third: about 64 MB if everything were resident (est.).

| Folder | Files | RGBA8 MB | Notes |
|---|---|---|---|
| `assets/sprites/glossy/rooms` | 43 | 26.1 | largest: 896x256 rooms are 0.92 MB each (apartment, security, cleaning x2 variants), 768x256 snackbar/lobby 0.79 MB; dirty twins for hotel/penthouse |
| `assets/sprites/glossy/people` | 38 | 12.1 | 30 character sheets 768x128 (0.39 MB each = 11.8 MB), plus crowd sprites and overlays |
| `assets/sprites/glossy/lift` | 29 | 5.0 | cabs 224x160, door frames |
| `assets/sprites/facilities` | 18 | 3.0 | legacy sprites (office_suite_*, apartment_*, snack_bar_*, day/night/vacant): used only as fallback in `tower_view.gd:283-291` |
| `assets/ui/icons`, `glossy/ui` | 84 | 1.4 | small |
| `assets/sprites/transport`, `structure` | 14 | 0.7 | |

Resident set in play: `load()` on demand per texture (`tower_view.gd:94-107`, `people_view.gd:217-221`), so only used variants are in VRAM: people sheets (all 24-30 get touched because uid hashing spreads them) = about 12 MB; rooms in use maybe 10-20 MB. Expect about 25-45 MB of texture memory in a typical game, up to about 64 MB with all variants and mipmaps. That fits desktop browsers but is heavy for mobile Safari/Chrome (and web heap limits at 2 GB / 4 GB, plus a 16-bit-friendly budget on phones).

Import-setting recommendations (technical-artist; no change made here):
- Web export: `vram_texture_compression/for_desktop=true` and `for_mobile=false` (`export_presets.cfg`). Set `for_mobile=true` too, otherwise mobile browsers get no VRAM-compressed textures (they lack S3TC/BPTC; they need ETC2/ASTC). But `compress/mode=0` (lossless) currently means VRAM compression is never used for any texture, so those export flags currently do nothing. Switch room/people/lift art to `compress/mode=2` (VRAM Compressed) or 3 (Basis Universal, smaller download, slower transcode) only after checking quality: pixel-art-like people sheets with sharp alpha edges will artifact under S3TC/ETC2; keep people sheets and small UI lossless, compress the big flat-lit room art (26 MB of the 48 MB), which is the best win (about 4x on GPU: 26 MB -> about 6.5 MB at DXT5/ETC2 8 bpp... roughly 4x).
- Mipmaps: keep them only where the camera zooms out (rooms, people at far zoom); with `default_texture_filter=2` (linear mipmap, `project.godot:34`) zoomed-out views need them to avoid shimmer. Turn them off for UI icons and for people sheets if people are drawn at near 1:1; the 8-frame sheet cells also bleed into neighbours under mipmapping (frames are packed with no gutter). Saves about a third of the mipmapped set.
- Redundant art: day/night duplicates in `facilities/` are byte-identical in several cases (e.g. `office_suite_occupied_day_furniture.png` and `..._night_furniture.png` both 19346 bytes; `apartment_vacant_wall` equals `apartment_occupied_day_wall`, 40577 bytes). These legacy files are fallback only (glossy sprites exist for all rooms). Candidates to cut from the web build if the glossy set is complete: `assets/sprites/facilities/*` (3 MB GPU, about 0.5 MB PNG) and `assets/sprites/transport/*` once confirmed unused by checking `_sprite("transport/stairs.png")` fallbacks (`tower_view.gd:276`).
- `stairs_stack_check_384x512.png` (244 KB, in `glossy/rooms`) looks like a test image, not a game asset. Verify and exclude.

## 4. Web export

`export_presets.cfg` (preset 0 "Web"):
- `variant/thread_support=false`: single-threaded WASM. Good for hosting (no COOP/COEP headers needed, works on itch.io), but everything (sim, draw, audio mixing) shares one thread, so the sim spikes in section 2 stall the frame. Do not turn threads on without a hosting plan for cross-origin isolation. `variant/extensions_support=false` is fine.
- `export_filter="all_resources"` with excludes for `addons/gdUnit4`, `tests`, `tools`, `design`, `production`, `docs`, `devlog`, `studio-tests`. Reasonable. Also consider excluding `*.import` sources: Godot already ships only the `.ctex`, not the PNG, so the pck size is the imported size: `.godot/imported` is 15 MB total (assets 13 MB of PNG, lossless ctex is about the same). Plus fonts/themes, `assets/data` 20 KB, `assets/ui` 476 KB, and `addons` 3.0 MB (all gdUnit4, excluded). Expect a `.pck` of about 14-16 MB (est.) and an engine `.wasm` of about 30-40 MB uncompressed for 4.8 (not project-controlled; serve with gzip/brotli: wasm compresses to about 25-30% and PNG-based ctex barely compresses). `script_export_mode=2` is compressed binary tokens; fine. No `encrypt_pck`; fine.
- `html/export_icon=true`, `progressive_web_app/enabled=false`: fine. Consider enabling PWA caching only if offline play is wanted (it needs the COOP/COEP headers workaround with threads off; not required).
- `vram_texture_compression/for_mobile=false`: see section 3.
- Renderer: `rendering_method="gl_compatibility"` with `rendering_method.mobile` also gl_compatibility (`project.godot:31-32`): correct for web. `stretch/mode=canvas_items`, 1280x720 base with `expand` aspect: on a high-DPI display the canvas backbuffer can be large (a 4K window means the tower redraws at 3840x2160, fill-rate heavy on integrated GPUs); consider capping the render scale for web.

What could be cut or lazy-loaded (largest first):
1. Room art VRAM compression (not a size cut in the pck unless Basis Universal is used, but a 4x memory cut): about 26 MB GPU.
2. Lazy-load room variants: only `load()` the variants for facility types the player has unlocked or built (the code already loads on demand, so this is mostly about not `preload`-ing and about excluding unused variants from the first-load pck via a second pck or a `ResourceLoader.load_threaded_request` after the first frame, which on single-threaded web falls back to the main thread, so spread loads across frames).
3. Dirty-room twins (`*_dirty_*`, 8 files, about 0.9 MB PNG): load only when the first room goes dirty.
4. The 6 role sheets plus `char_crowd_*` sprites: load when the role first appears.
5. Duplicate/legacy art in `facilities/` and the `stairs_stack_check` image: cut.
6. Start-up: `ResourceLoader.exists()` is called before every first `load()` (`tower_view.gd:97`, `people_view.gd:220`, `lift_view.gd:104-111`); on web (pck lookup) it is cheap but each `load()` of a 0.9 MB lossless texture is a synchronous decode/upload on the main thread: expect hitches the first time each variant appears. Preload the people sheets during a loading screen, behind a progress bar.

## Recommended order of work

1. Add a browser capture first (`Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `RENDER_TOTAL_OBJECTS_IN_FRAME`, frame time, `TIME_PROCESS`) on the 100-floor/6870-pop bench tower, so every change below is measured. (Owner: devops-engineer for the export/serve harness; performance-analyst reads it.)
2. People view: stop redraw while paused/idle, floor-bucket the sim row query, group by sheet to cut texture switches (findings 1 and 2). Owner: engine-programmer / gameplay programmer; batching and atlas by technical-artist.
3. Lift and tower views: cached placement list, redraw on actual change only (finding 3). Owner: UI/gameplay programmer.
4. Texture import: VRAM-compress the room art, drop mipmaps where unused, remove legacy duplicates (finding 4). Owner: technical-artist (needs an art-quality sign-off from art-director).
5. Sim day-1 spike (5 s) time-slicing for the web build. Owner: gameplay programmer; decision on acceptable hitch to technical-director.

Open questions for the user: which browsers/devices are the target (desktop-only or mobile Safari/Chrome)? That decides whether ETC2/ASTC export and the 25-45 MB texture budget are acceptable. What frame target (30 or 60 fps) at the 11k population?
