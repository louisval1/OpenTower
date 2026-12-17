# OpenTower Touch Controls Spec (draft v0.1)

Scope: tablet (touch, portrait and landscape) at parity with PC (mouse and keyboard). Web export only.
Companion to `design/ui/ux-spec.md` (section 6 controls, section 7 responsive). Visual style is art-director's; code is ui-programmer's; tutorial copy is the tutorial thread's.
Sources read: `src/tower/camera_rig.gd`, `src/tower/build_controller.gd`, `src/ui/hud.gd`, `src/tutorial/tutorial_config.gd` (copy lives in `assets/data/tutorial.json`, not read).

## 1. Principles and input mode

1. Every action has a touch path with no hover, right-click, wheel or keyboard.
2. Precision before commitment: on touch, placement is ghost, adjust, then Confirm. The finger never hides the target.
3. Nothing is lost on a mistaken gesture: a second finger landing cancels the in-progress paint and starts pan/zoom, with no build.
4. Input mode is auto-detected from the last real event: ScreenTouch/Drag selects Touch mode; a non-emulated mouse motion or key selects Mouse mode (iPad with trackpad is hybrid). Mode drives glyphs, tutorial wording and visibility of on-screen controls. Settings can force either.
5. Mouse mode is unchanged. Everything below applies in Touch mode only unless stated.

**Technical note.** Godot's `emulate_mouse_from_touch` turns the first finger into mouse events, which is why UI buttons already work. Keep it ON for Controls, but in `CameraRig` and `BuildController` ignore mouse events with `device == InputEvent.DEVICE_ID_EMULATION` (-1) and drive the world from a new `TouchGestureRouter` that consumes `InputEventScreenTouch/Drag`. Without this, a finger-down is processed twice (mouse path plus touch path). Verify the device id behaviour on the 4.8 web build.

## 2. Gesture grammar (world area)

| Gesture | Meaning |
|---|---|
| Tap (up within 10 px and 350 ms) | Select (Inspect) or position ghost (Place) |
| One-finger drag, tool Inspect or Move | Pan |
| One-finger drag, tool Place structure or Bulldoze | Paint a run on the start floor |
| One-finger drag, tool Place facility | Move the ghost (offset above finger) |
| Two-finger drag | Pan (centroid delta) |
| Pinch | Zoom, pivot at centroid |
| Long-press (450 ms, within 10 px) | Inspect / context card |
| Second finger lands during a paint | Cancel paint (no build), switch to two-finger gesture |

**Paint vs pan disambiguation.** Intent comes from the active tool, never from guessing speed or direction.
- Paint tools (Place structure, Bulldoze): one finger paints, two fingers navigate. The tool strip shows a persistent hint chip ("Drag to paint, two fingers to move"). A visible Hand toggle (48 px, in the floating cluster) temporarily makes one finger pan while a paint tool stays armed; it exists for one-handed users and resets on tool change.
- Other tools: one finger pans. Slop is 10 px before a drag starts, so taps stay taps.
- Paint runs lock to the start floor and span start to current cell (as in `_drag_cells`). Auto-pan at the left/right 48 px of the world area while painting (touch replacement for edge scroll), speed 600 px/s.

**Zoom.** Zoom stays on the four steps in `CameraRig.ZOOM_STEPS`. Accumulate pinch ratio; step +1 above 1.30x, -1 below 0.77x, then reset the accumulator and reuse `_zoom_at(step, centroid)`. Add on-screen Zoom + / - buttons (48 px) for accessibility (pinch needs two-finger dexterity).

**Long-press.** A radial fill ring (16 px, visible after 150 ms) shows progress. On fire: haptic tick where supported (`Input.vibrate_handheld`, may be a no-op on web), then open the Inspect card for that cell as a bottom sheet (portrait) or right dock (landscape). Long-press on a build card, tool button or HUD stat opens its tooltip content as a card (see 5). Long-press never builds.

**Edge scroll.** Disabled in Touch mode. `_edge_direction` reads the last mouse position, which after a touch is stale and can sit on an edge and scroll forever.

## 3. Placement flow: ghost, then confirm

States: `IDLE -> GHOSTING -> (adjust) -> CONFIRMED | CANCELLED`.

- **Facility (Place).** Tap a cell: ghost appears centred on it (existing `_facility_cell` rule). Drag moves it; while the finger is down the ghost renders 64 px above the contact point (offset, scaled with zoom) and snaps to cells. Release leaves the ghost in place with valid/invalid styling, the reason text (`TowerModel.result_text`) and cost beside it. Confirm builds; tapping another cell moves the ghost.
- **Structure and Bulldoze paint.** Release leaves the run as a pending ghost with a 48 px handle at each end (drag to extend/shrink). Confirm applies via `place_many` / `bulldoze_many`.
- **Confirm bar.** Floating bar above the build bar: Cancel (X), Undo, Confirm (check). Confirm is disabled and labelled with the reason when invalid; validity is shown by icon and text as well as colour (ux-spec section 6). 56 px high, 48 px minimum width per button, 16 px gaps.
- **Quick build setting** (Options, default OFF on touch, always ON for mouse): skips Confirm and builds on release, as mouse does today. Tutorial teaches the default path.
- **Pause.** Placement works while paused (unchanged); the bar never auto-dismisses on a timer.

Hit-testing UI vs world: `set_pointer_over_ui` currently depends on `mouse_entered` (hud.gd `_pointer_entered`), which never fires for touch. The router must do a hit test on touch-down against HUD blocker rects and ignore the touch for the world if it started on UI. A touch that starts in the world and ends over UI still ends the gesture (same rule as `_input` release handling).

## 4. Input action table (everything in code today)

| Action (source) | Mouse / keyboard today | Touch equivalent |
|---|---|---|
| Pan (`cam_left/right/up/down`, camera_rig) | WASD, arrows | Two-finger drag; one-finger drag in Inspect/Move |
| Edge scroll (camera_rig) | Pointer at left/right/top edge | Auto-pan near edges while painting only |
| Middle-drag pan (camera_rig) | Middle button drag | Two-finger drag |
| Zoom (camera_rig `_zoom_at`) | Wheel up/down | Pinch; Zoom +/- buttons |
| Hover preview (build_controller `_process`, motion) | Mouse move | None: ghost set by tap or drag, no hover state |
| Select / inspect (`_inspect`) | Left click in Inspect | Tap; long-press for card |
| Place facility (`_left_pressed`, PLACE) | Left click | Tap, adjust, Confirm |
| Paint structure (press, drag, `_finish_drag`) | Left press-drag-release | One-finger drag, handles, Confirm |
| Bulldoze (press, drag, release) | Left press-drag-release | Same as paint |
| Pan tool (`Tool.PAN`) | Left drag | One-finger drag (Hand toggle) |
| Cancel drag / leave tool (`_cancel_or_exit`) | Right click, Esc | Cancel button; second finger cancels a paint; tapping the active tool button exits it |
| Undo (`undo`) | Ctrl/Cmd+Z; Undo button | Undo button in floating cluster (existing button, enlarge) |
| Pause / resume (hud `_unhandled_key_input`) | Space | Pause button in top bar (exists) |
| Speed 1 / 2 / 3 | Keys 1, 2, 3 | Speed buttons (exist, enlarge, never tooltip-only) |
| Tower report | T | Report button (exists) |
| Finance report | F | Finance button (exists); quarter prev/next buttons exist |
| Lift overlay | L | Lift button (exists) |
| Tool choice | Tool strip clicks | Same, 48 px |
| Build card choice | Click card | Tap card; long-press opens detail sheet |
| Tooltips (hud: undo, speeds, tier, report, finance, lift, cards, lift editor depart) | Hover | Long-press detail card; text also on visible labels where short |
| Card hover icon (hud line ~333) | `mouse_entered` | Pressed/selected state only |
| `set_pointer_over_ui` (all HUD panels) | `mouse_entered` | Touch-down hit test on blocker rects |
| Lift editor, menus (`lift_editor.gd`, `plate_button`) | Not fully audited | Audit item in batch C |

No action in code is keyboard-only: every key shortcut already has a button, so batch work there is sizing and tooltip replacement, not new features.

## 5. Targets, tooltips and feedback

- **Minimum target 48 x 48 px at reference scale (UI scale 100 %)**, 8 px minimum gap, 56 px for primary actions (Confirm, build cards' primary tap area). Hit area may exceed the visual (use invisible padding) but never overlap a neighbour.
- Current offenders to resize: tool strip and Undo (`HUD_BUTTON`), speed buttons, top-bar report/finance/lift buttons, finance prev/next, 14 px swatches (`custom_minimum_size 14x14`, hud.gd, decorative only: fine if non-interactive), `CARD_SIZE` build cards (spec has 72 px at 1024x600: fine).
- Touch mode raises the minimum UI scale to 100 % (ux-spec allows 75 %). Confirm stretch mode so px are logical, not device pixels.
- Tooltip content moves to **detail cards** opened by long-press (or a small "i" 48 px button on build cards). Cards hold: name, cost, upkeep, requirements, and what the tooltip said before. Any information that exists only in a tooltip today (tier tooltip, lift depart text) must also be reachable from a visible panel.
- Feedback per tap: immediate pressed state (<= 1 frame), ghost snap, status text via `status_changed`. Optional haptics (settings toggle, default on). Honour reduce-motion for ghost pulse and ring animations.
- Selected cell/placement gets an amber outline plus a handle icon (not colour alone).

## 6. Responsive layout (tablet)

Layout is chosen by aspect, then by short side (extends ux-spec section 7). Targets: 1280x800, 1024x768 and 2360x1640 landscape; the same rotated for portrait. Touch UI scale auto: 100 % (short side <= 800), 125 % (larger).

**Safe areas.** Minimum 16 px margin from every screen edge in Touch mode (rounded corners, iPadOS home indicator is ~20 px at bottom, add 24 px bottom). Honour real insets: `DisplayServer.get_display_safe_area()` first; on web read CSS `env(safe-area-inset-*)` through `JavaScriptBridge` (needs `viewport-fit=cover` in the export shell). If neither is available use the 16/24 px defaults. Nothing interactive in the inset; the world may draw underneath.

**Landscape (w >= h).**
- Top bar 56 px: money, population, date, speed cluster (pause + 3 speeds, each 48 px).
- Build bar bottom, 132 px at >= 720 high (112 px below): category tabs (48 px high) above a horizontally scrolling card row with 72 to 80 px cards, kinetic scroll, no scrollbar-only access.
- Right dock slide-over 320 px; left problem feed collapsed to a 48 px badge. One dock open at a time. Close by the visible X (48 px), by swiping away, or by tapping the world.
- Floating cluster (Undo, Cancel, Confirm, Zoom +/-, Hand) at the bottom-right above the build bar, mirrored to bottom-left by a Left-handed setting.

**Portrait (h > w).**
- Top bar two rows if needed: row 1 stats, row 2 speed cluster; or speed cluster moves to a 48 px column on the left edge below the bar. Pick whichever keeps the world area >= 55 % of height.
- Build bar becomes a bottom sheet: collapsed state shows tabs and one card row (about 124 px); drag handle or tap expands to about 45 % of height for a 2-row card grid. It auto-collapses on selecting a card so the ghost is visible.
- Docks and windows (reports, finance, inspector, lift editor) become bottom sheets at 60 % height, or full-bleed with a Back button under 600 px width. Never two sheets at once.
- Minimap collapsed to a header chip; floor navigator becomes a 48 px floor stepper (up / down plus floor label) on the right edge.
- Rotation: layout recomputes live; pending ghost, selected placement and open sheet persist; camera keeps its world centre point.

**Camera framing on rotate.** Re-run `frame_rect` only when the current view no longer intersects the lot; otherwise keep centre and zoom.

**Web shell** (ui-programmer plus build owner): `touch-action: none` on the canvas, `overscroll-behavior: none`, block page pinch-zoom and double-tap-zoom, prevent context menu on long-press, Fullscreen button in Options (browsers require a user gesture; 4.8 Alt+Enter is keyboard-only), warn before page unload.

## 7. Tutorial text variants (tutorial thread owns the copy)

Copy lives in `assets/data/tutorial.json` (`goal_key`, `action_key`, `hint_keys`). Each prompt that names an input needs a Touch variant, resolved live from the current input mode (re-resolve when the mode changes mid-step). Suggested: key suffix `.touch`, falling back to the base key.

| Intent | Mouse wording | Touch wording |
|---|---|---|
| Select | Click | Tap |
| Place a facility | Click to build | Tap where it should go, then press Confirm |
| Paint floors | Click and drag along a floor | Drag a finger along a floor, then press Confirm |
| Adjust paint | n/a | Drag the end handles to resize |
| Pan | Drag, WASD or screen edges | Drag with two fingers (or one finger on empty ground with no tool armed) |
| Zoom | Mouse wheel | Pinch, or press the + and - buttons |
| Cancel | Right click or Esc | Press Cancel (X) |
| Undo | Ctrl+Z or Undo button | Press Undo |
| Inspect | Click a facility | Tap a facility; press and hold for details |
| Bulldoze | Choose Bulldoze, click or drag | Choose Bulldoze, drag, then Confirm |
| Pause / speed | Space, 1 2 3 | Press Pause or a speed button |
| Reports / lift view | T, F, L or buttons | Press the Report, Finance or Lift button |
| Tooltips / info | Hover for details | Press and hold for details |

Also required: no mouse-only glyphs in tutorial highlights (arrows point at buttons, not cursors); hint chips and pointers positioned outside safe-area insets and never over the Confirm bar; any "move the cursor" or "hover" step needs a touch-equivalent goal (the step `trigger` should be satisfied by the tap or the placed event, not by a hover event).

## 8. Implementation tasks

**Batch 1: input foundation (gameplay-programmer or ui-programmer)**
1. Input-mode service: detect Touch vs Mouse, setting override, signal `input_mode_changed`.
2. `TouchGestureRouter`: pure classifier (tap, long-press, drag, two-finger pan, pinch) with injected clock, slop and timing from a data file; unit tests in `tests/unit/touch/`.
3. Make `CameraRig` and `BuildController` ignore emulated-mouse events; add router-driven pan, pinch-to-step zoom, and Touch-mode edge-scroll disable.
4. Touch-down UI hit test replacing `mouse_entered` for `set_pointer_over_ui`.

**Batch 2: build interaction (gameplay-programmer, then ui-programmer)**
5. Pending-placement state in `BuildController` (`GHOSTING`, `confirm()`, `cancel()`, handles, ghost offset above finger); reuse `set_hover_cell` pinning; tests for confirm/cancel/second-finger cancel.
6. Floating cluster and Confirm bar (Undo, Cancel, Confirm, Zoom +/-, Hand toggle, left-handed mirror); Cancel button routes to `_cancel_or_exit`.
7. Long-press inspect card and build-card detail sheet; move tooltip-only information to visible panels.
8. Paint-tool auto-pan near world edges; Quick-build setting.

**Batch 3: layout, shell, content, evidence (ui-programmer, tutorial thread, qa-tester)**
9. Size pass: 48 px targets, 8 px gaps, touch UI scale rules; audit `lift_editor.gd`, menus and `plate_button` for hover-only behaviour.
10. Landscape and portrait layouts: bottom-sheet build bar, slide-over docks, floor stepper, rotation persistence.
11. Safe areas: display safe area plus CSS inset bridge, export shell flags (touch-action, overscroll, fullscreen button).
12. Tutorial `.touch` variants and mode-aware resolution (tutorial thread).
13. Evidence: retained screenshots in `production/qa/evidence/` at 1280x800 and 800x1280 (plus 1024x600 and 600x1024) for Inspect, ghost-with-Confirm, paint with handles, long-press card, portrait build sheet; on-device test on one iPad and one Android tablet (paint vs pan, pinch, rotate mid-placement).

## 9. Open questions for the director

1. Confirm-by-default on touch (this spec) versus build-on-release everywhere. Default costs one tap per build but prevents finger-occlusion errors; Quick build is the escape hatch.
2. Is the Hand toggle acceptable, or should one-finger-pan-always plus a dedicated paint mode be used instead?
3. Which tablets and browsers are the support floor (iPadOS Safari, Android Chrome)? Safe-area and fullscreen behaviour differ.
4. Haptics: web support is patchy; keep as optional polish?
