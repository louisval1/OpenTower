# Top Bar and Build Bar Redesign: slim bar, sliding tray v0.1

Status: PROPOSED (art-director, 2026-12-17), answers Tsuda's playtest notes: top bar too tall and bunched to one side; bottom bar takes a quarter of the screen and should be a reactive slide-up menu, not a website menu. Material, tokens and state cues are NOT redefined here: `ui-glossy3d-alignment.md` (charcoal and brass) wins; `ux-spec.md` 3.2 and 4 stay the content authority except where this doc overrides them (heights, zones, tray behaviour). Code is out of scope; section 5 splits the work for a UI programmer.

Units are virtual px at the 1280x720 base layout (the project's canvas_items stretch). "Touch" means `_touch` is true in `hud.gd`.

## 1. What is wrong today (from code)
- `_build_top_bar` puts brand, help, one EXPAND spacer, then everything else after it, so all controls pile to the right and the bar is padded 14/8 with a second row stack, with two-line stat plates (caption + 22 px value). Result: tall and lopsided.
- `_build_bottom_bar` stacks tab row (48) + card scroll (`CARD_SIZE.y + 8`) + hint strip + (portrait) handle, all permanently visible. That is the "quarter of the screen".
- Tabs in the catalog (`assets/data/facilities.json`): **structure, work, living, food ("Food and Shops"), transport, hotel, services** (7). `ux-spec` 4.1 lists an eighth, Landmark; it is not in the catalog, so it is added to the strip only when the catalog gains it.

## 2. Top bar

### 2.1 Size
| Mode | Bar height | Notes |
|---|---|---|
| Desktop, 1280x720 | **48 px** (was about 64+) | outer padding 12 horizontal, 4 vertical; 2 px brass rail on the bottom edge counts inside the 48 |
| Touch | **56 px** | every control hit-box >= 48 px (`LayoutMetrics.min_touch_size`); visuals may stay smaller than the hit-box |
| Compact (`is_compact`, phones) | 48 + 48 second row, unchanged logic | rules in 2.4 |

`LayoutMetrics.TOP_BAR_MIN` (56) drops to 48 for non-touch and the `compute()` caller passes `top_h` 56 on touch. `RAIL_MIN_TOP` and `RULER_MIN_TOP` (76 / 88) must become `top_bar_bottom + GAP` driven, with the constants lowered to 60 / 68.

### 2.2 Three zones, one row
Row is one `HBoxContainer` of three children, no loose spacer: LEFT (EXPAND_FILL, stretch 1, align begin), CENTRE (SHRINK_CENTER, true centre of the screen), RIGHT (EXPAND_FILL, stretch 1, align end). Zone gap 16. Inner separation 8 (was 6; wider because the bar is no longer crowded). Equal stretch on both sides keeps the centre cluster on the screen midline; if the right zone's minimum is wider, the centre is allowed to drift but never overlaps (squeeze rules in 2.4 run first).

| Zone | Order, left to right | Form |
|---|---|---|
| LEFT | Menu button (hamburger glyph, opens Pause menu) , "OpenTower" brand label, Help "?" button | Menu and Help are 36 px round brass-rimmed icon discs (`HUD_ICON_BUTTON`, hit-box 48 on touch). Brand is `HUD_BRAND`, shrinks first |
| CENTRE | Date cluster (weekday, "Day 2 of 4", clock, quarter/year, day-night glyph; 3 px quarter progress bar under it), Speed group (Pause, 1x, 3x, 10x), Lift overlay button | Date is one cream-on-charcoal text line at 14 px with the progress bar as a recessed tube; Speed is one 4-key segmented group (active = brass fill plus filled-triangle count, per alignment doc section 8); Lift overlay is an icon disc with its on-state a brass fill |
| RIGHT | Funds plate, Population plate, Tier plate, Tower report button, Finance report button | Plates are single-height (2.3). Tier plate keeps `HUD_BADGE` (brass) with the tier numeral and name; the next-tier meter becomes a 3 px brass-on-recess bar along the plate's bottom edge instead of a separate widget. Report and Finance are secondary buttons with icon plus label, 36 tall |

The existing "menu" in the left zone is a new control only if it does not exist yet; otherwise reuse the current pause entry. Order inside RIGHT is by decision weight: money, people, rank, then the two windows that explain them. Plates open Tower report / Finance report on press (existing `_make_inspectable`); this stays.

### 2.3 Typography and plates (existing tokens only)
- Stat plate: `HUD_PLATE` (charcoal-lo body, brass-lo rim, radius 8), padding 10/2, height **36**. Single line inside: caption left (`HUD_CAPTION` 11 px caps, `TEXT_DIM`) then value right (`HUD_VALUE`, display font, drop from 22 to **18** px, cream). Funds minimum width 128 stays (`funds_plate_w`); the value never ellipsizes, the plate grows. Two-line caption-over-value form is retired in the top bar because it forces about 56 px of height.
- Date and quarter text: UI font 14 px, cream; weekday in 700 weight. Tabular numerals everywhere.
- Buttons: `HUD_BUTTON` at 36 tall (touch hit-box 48 via transparent margin, not visual bulk). Hover/press per alignment doc section 4. The brass rail on the bar's bottom edge is the only brass bar-wide element (gold rule).
- Funds warning states stay as `ux-spec` 3.2: amber plus "Low", red plus "!" plus "Overdrawn" (shape and word, not colour alone).

### 2.4 Narrow widths and collapse order
`_fit_top_bar` keeps its approach (hide or shrink until `get_combined_minimum_size().x <= avail`), but the order and the new zones are:
1. Brand label hides (below about 1180).
2. Date compresses to "Mon  14:30" (drops day-in-quarter and year), progress bar stays.
3. Tier plate loses its name, keeps numeral; Tower report and Finance report collapse to 36 px icon discs with the existing "T" / "F" glyph replaced by proper icons (tooltip keeps the full name; long-press shows it on touch).
4. Population plate collapses to icon plus number.
5. Speed group keeps 4 keys (never hidden); Funds plate never hidden.
6. Below `COMPACT_W` or touch portrait: the existing compact path (row 2 for lift, reports, help; icon-only speeds). Rows are 48 each, so the compact bar is 96 total, not today's taller one.
At no width may any control be clipped or overlap; no hover-only info (tooltips are a bonus, every plate also opens its window on tap).

## 3. Build bar: slim strip plus sliding tray

### 3.1 Structure
Two stacked parts at the bottom of the safe area:
- **Strip (always visible):** category tabs only, height **56 px desktop and touch** (tab hit-box 48 high, `BuildTab.TAB_H` stays 48, strip padding 4 top and bottom, brass rail on the top edge). Absolute max 64 including the safe-area-free part. Contents left to right: the 7 category tabs in catalog order (Structure, Work, Living, Food and Shops, Transport, Hotel, Services; Landmark when added), tab art kept as is (icon of the first item in the tab, `ICON_PX` 24, label as today). Label shows on every tab at >= 1100 virtual width; below that only on the selected tab (`compact` flag, existing). A thin hint line (the old footer strip) leaves the strip; it moves into the tray's footer (3.4) and the status/funds-after-purchase preview becomes a floating tag near the ghost (`ux-spec` 4.5).
- **Tray (hidden by default):** a panel that sits directly on top of the strip, same width as the strip, same charcoal-and-brass recipe, open at the bottom so it visually fuses with the active tab (alignment doc tabs rule). Contents: a horizontally scrolling row of item cards (existing `BuildCard`, `CARD_SIZE`) and a one-line footer (description of the focused card, hint text). No tool buttons in it; the left tool rail is unchanged.

### 3.2 Heights
| Part | Height | Limit |
|---|---|---|
| Strip | 56 | <= 64 |
| Tray body | card height + 8 + footer 24 + padding 12 (about card H + 44) | **tray plus strip <= 30% of viewport height** (216 px at 720; at 1080 a cap of 324 allows nothing more than the card row, so the cap is a ceiling, not a target) |
Tray height = `minf(natural, 0.30 * vp.y - strip_h)`. If the cap is smaller than `card H + 20`, the footer line is dropped first, then card names shrink to one line. Cards never scroll vertically; only horizontally. Landscape touch at 360 px tall viewports: tray is capped to the card row only and the strip tabs go icon-only.
The world viewport rect handed to `LayoutMetrics.compute()` uses **strip height only** as `bottom_h`; the tray overlays the world and never resizes it (no layout jump during animation, and the camera does not change).

### 3.3 Slide animation (reactive, not website)
Implemented as a position tween of the tray (clip the tray to the strip's top edge so it appears to rise out of the strip, not fade in). Never animate `size` (layout thrash); animate `position.y` and an alpha of 1.0 only (no fade needed).
| Event | Duration | Easing | Notes |
|---|---|---|---|
| Open (slide up) | **220 ms** | ease-out cubic (`TRANS_CUBIC`, `EASE_OUT`) | a 4 px overshoot is NOT used; it must feel firm, not bouncy |
| Close (slide down) | **180 ms** | ease-in cubic (`TRANS_CUBIC`, `EASE_IN`) | closing is a little quicker than opening |
| Switch tab while open | **140 ms** crossfade, see 3.5 | ease-in-out sine | the tray does not close and reopen |
| Reverse mid-flight | tween is killed; new tween starts from the current position with duration scaled by remaining distance (min 80 ms) | same easings | taps are never ignored while animating |
Reduce motion (existing setting): all of the above become an instant state change (position set, no tween, no crossfade). The tab press scale dip also becomes instant (no scale, only the state colour).
Input during the slide: the tray is interactive as soon as it is more than 50% open; the strip is always interactive.

### 3.4 Tab feedback (states in order of priority)
| State | Look and motion |
|---|---|
| Idle | charcoal-lo, no rim, text 70% (alignment doc 4) |
| Hover (desktop only) | lift 1 px, sheen +10%, 80 ms ease-out; no info lives only in hover |
| Press | scale to **0.96** about the tab's centre, 70 ms ease-out, inner shadow, sheen off; release springs back to 1.0 in 110 ms ease-out |
| Active (its tray is open) | fused with the tray: brass rim open at the bottom, brass underline cap, brighter sheen; a soft **brass glow** (outer 6 px, 35% alpha, `BRASS_HI`) fades in over 120 ms. The glow is a soft ring, not a colour fill, so grayscale still shows the thick rim and the underline cap |
| Locked tab (no unlocked items) | bronze rim, padlock badge, tooltip and long-press reason "Tier II"; tap still opens the tray so the locked cards show their requirement (`ux-spec` 4.3) |
| Focus (keyboard/gamepad) | cream plus brass double ring (alignment doc) |
Keyboard and gamepad: Shift+1-9 selects a tab and opens the tray (existing hotkeys unchanged); D-pad / bumpers move between tabs; Esc closes.

### 3.5 Tab-switch behaviour while open
Pressing another tab while the tray is open keeps the tray up and does a **crossfade** of its card row: old row alpha 1 to 0 over 70 ms, scroll reset to 0, new row alpha 0 to 1 over 70 ms (140 ms total), and the active-tab underline cap slides horizontally to the new tab (140 ms, ease-in-out sine). Tray height may change by at most a few px between tabs; it animates 140 ms and never exceeds the cap. No slide down/up between tabs.

### 3.6 Open and dismiss rules (decided)
| Action | Result |
|---|---|
| Tap a tab while closed | tray slides up, tab becomes active |
| Tap the active tab again | tray slides down; the tab stays "last used" (no highlight) |
| Tap another tab | crossfade (3.5) |
| Esc | if placing: cancel placement (existing). Else if tray open: slide down. Else normal pause menu |
| Click or tap on the world outside the tray and strip | tray slides down **and the tap is consumed only when it is a tap, not a drag** (a drag or two-finger pan on the world never closes the tray; `pointer_over_ui_changed` already tells us what is UI) |
| Pick a card (desktop) | tray **stays open** while the player places several items (ghost is visible above the tray as the tray is only ~30% max); Esc, right-click cancel, or tapping the active tab closes it |
| Pick a card (touch) | tray **auto-slides down** (180 ms) so the ghost and floors are visible; the picked card and its tab remain as a small "Placing: Office Suite" tag on the strip (selected state per alignment doc: amber ring, "PLACING"). Tapping that tag or its tab reopens the tray for the same tab |
| Cancel placement (Esc, right-click, or the touch cancel button) | tray stays in whatever state it was in (closed on touch, open on desktop) |
| After a successful placement | desktop: tray stays open; touch: tray stays closed, so rapid repeat placing works from the ghost; reopening is one tap |
Rationale: on a mouse the tray only covers 30% of the screen and repeated building is the dominant task, so keeping it open costs less than reopening. On touch the finger and tray cover the world, so the ghost wins. This replaces the current portrait-only `set_bar_collapsed` logic (`_bar_collapsed`, `_bar_handle`, "Show cards / Hide cards"): the handle is deleted; the strip tabs are the handle on every platform.
Opening the tray while a placement ghost is active is allowed; selecting a different card swaps the ghost. The tutorial's `get_reveal_path` (opens the tab to reveal a build item) must call `open_tray(tab_id)` instead of toggling the old bar.
Never keep the tray open while a modal window or the pause menu is showing: any modal slides it down (with 180 ms animation, instant under Reduce motion).

### 3.7 Other build-bar rules
- Pointer-over-UI: tray and strip both emit `pointer_over_ui_changed` (existing `_pointer_entered/_exited` pattern); during the slide the hit area follows the visible rect, not the full-height rect, so the world remains clickable above a closing tray.
- Left tool rail, attention dock, minimap and floor ruler position off the **strip** top (not the tray top). When the tray is open it may overlap the lower part of those docks; the tray draws above them (z order: world, docks, tray, strip, modals).
- No scrim or dimming behind the tray (it would hide the world the player is building in).
- All user text goes through `tr()`; all tween timings are constants in one place (`BuildTray` constants or a `UiMotion` table), not literals scattered in `hud.gd`.

## 4. Acceptance (retained screenshots in `production/qa/evidence/`)
1. Top bar at 1280x720 desktop: height <= 48, three zones visibly balanced (left cluster hugs left edge, date/speed/lift centred, funds to finance hugging right edge), no clipping.
2. Top bar at 1024x768 (squeeze), 1280x800 touch (56 px) and a compact phone portrait.
3. Bottom strip alone (closed): height <= 64 and <= 9% of the viewport height at 720.
4. Tray open on Structure and on Food and Shops: tray + strip <= 30% of the viewport; active tab fused, brass glow visible.
5. A tab-switch mid-crossfade capture (or a 3-frame strip), and a press state at 0.96.
6. Touch: card picked, tray closed, ghost visible, "Placing" tag on the strip.
7. Reduce motion on: tray appears and disappears in one frame; no scale dip.
8. Grayscale pass: active tab, selected card and locked tab are distinguishable without colour.
Timings (220/180/140 ms) are verified in-engine by the UI programmer's tween constants; a unit test on a pure `tray_height(vp_h, strip_h, natural)` function and on the dismiss-rule table (3.6) is expected (add to `LayoutMetrics` / a new pure helper).

## 5. Implementation split (UI programmer, two parts)
**Part 1: top bar.** Rebuild `_build_top_bar` into three zone containers (2.2) with the new order; add the menu button and merge the tier meter into the tier plate; single-line plates (2.3); new `_fit_top_bar` collapse order (2.4) and `LayoutMetrics` constants (`TOP_BAR_MIN` 48 plus a `TOP_BAR_TOUCH` 56, rail/ruler tops). Update `_layout_rail`, `_layout_navigation`, the attention rect and `_top_bar_height()` consumers. Tests: `LayoutMetrics` unit tests for the new heights and the compact threshold; screenshots 4.1 and 4.2.
**Part 2: build strip and tray.** Split `_build_bottom_bar` into strip (tabs) and tray (card scroll + footer); add `BuildTray` (open/close/switch tweens, constants from 3.3, Reduce motion path); `BuildTab` press/hover/active feedback (3.4, `_draw` plus a scale tween on `pivot_offset` = centre); dismiss rules (3.6), placement-ghost interaction (touch auto-slide), replace `_apply_bar_state`/`set_bar_collapsed`/`_bar_handle` and update the tutorial reveal path; world viewport rect uses the strip height. Tests: pure tray-height function, dismiss-rule table, and screenshots 4.3 to 4.8. Part 2 depends on Part 1 only for the `top_bar_bottom` constants, so the two can be built and merged in either order.

## 6. Open items
1. Landmark tab: add to the strip when the catalog defines it (7 tabs today; 8 in `ux-spec`).
2. Menu button: confirm whether the top bar currently has a menu entry (code shows brand and help only; the Pause menu is reached by Esc). Recommendation: add the hamburger, it makes touch reachable.
3. Display font for plates (18 px value): the same Fraunces weight 700 as today; no new typeface needed.
4. Sound on tray open/close and tab press is the audio-director's call through the audio event system; visual timing above is the only requirement.
