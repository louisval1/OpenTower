# OpenTower Guided First Session: Presentation Spec (draft v0.1)

> Scope: how the guided session LOOKS and BEHAVES. Step content, order and pacing live in `design/quick-specs/tutorial-onboarding-design.md` (game-designer). HUD regions and names are reused from `ux-spec.md` section 3 and `hud.gd`; nothing here redesigns them. Look tokens come from `ui-glossy3d-alignment.md` (charcoal and brass, cream plates, jewel shapes). Pixel values at 1920x1080, UI scale 100 %.
> Status: draft for creative-director, accessibility-specialist and ui-programmer review. Not yet playtested.

## 1. Principles

1. **Guide, do not trap.** The player can always pause, look around, undo, open any window and skip. Pillar 3 (calm, fair) beats completion rate.
2. **One thing at a time.** One coach panel, one highlight target, one instruction sentence per step (progressive disclosure).
3. **Show it in the real UI.** Highlights sit on the real HUD nodes; no mock screens.
4. **Never colour alone.** Every cue (ring, pointer, badge) also has shape, text or pattern (glossy3d section 6).
5. **The tutorial is a layer.** It reads game signals and draws on its own CanvasLayer; it never edits HUD layout.

## 2. Entry points

| Entry | Where | Behaviour |
|---|---|---|
| New game prompt | New Tower dialog (ux-spec 1): existing toggle "Start with guided tips", default ON for the first tower, remembered OFF afterwards | Start with toggle ON launches the guided session in the new tower. |
| First-launch nudge | If no save exists and the toggle was turned off, the first HUD frame shows a small cream plaque (bottom centre of viewport): "Want a guided first build? [Yes, guide me] [No thanks]". Shown once, never again. | Keeps opt-out one click, opt-in one click. |
| Replay from Help | Persistent Help button (section 10), entry "Replay guided start" | Offers "Replay in this tower" (steps run, no forced resets) or "Practice tower" (sandbox copy, so the real tower is untouched). Confirm names which one. |
| Replay from Options | Options > Gameplay > "Guided tips": toggle on/off, button "Restart guide from step 1" | Same dialog as Help. |
| Main menu "How to play" | Existing rules reference | Gets a link "Start the guided session" at the top. |
| Resume | Guide progress is saved with the tower (current step id, completed ids) | Continue reopens at the current step, game paused for the first 3 s (existing Start paused on load). |

## 3. Coach panel

**Role.** The only text surface of the guide. Cream plate inside a charcoal-and-brass frame (panel recipe, glossy3d section 3). Display font for the step title, body font for text.

**Size and placement (1920x1080).**
- 440 x 220 px default (content grows to max 440 x 320, then scrolls; never wider).
- Default anchor: bottom of the left dock column, directly above the screen bottom edge, x 16 to 456. This is the least used area (the problem feed is mostly empty early) and it never overlaps the tower viewport, build bar or right dock.
- Auto-relocation: if the highlight target lies inside the left dock, the panel moves to the top of the right dock's empty Tower glance area (x 1480 to 1904, y 72 to 292). Panel never covers its own target and never covers another active highlight. Relocation animates in 200 ms (instant under Reduce motion).
- Draggable by its header; drag position persists per resolution. Keyboard: Alt+arrows nudges, Alt+0 resets.
- Default hides nothing the player needs: the viewport stays 100 % clear.

**Anatomy.**
```
+--[ brass rim, charcoal frame ]-----------------------+
| (i)  STEP 3 OF 9            [ Hide ] [ ? ] [ Skip ]   |  header: teal circle "i" jewel,
|-------------------------------------------------------|  counter text, 32 px buttons
|  Build a lobby                                        |  title, brass display font 22 px
|  +-------------------------------------------------+  |
|  | Pick Lobby in the Build bar, then click the     |  |  cream plate, ink body 16 px,
|  | ground floor to place it.                       |  |  max 3 sentences
|  +-------------------------------------------------+  |
|  o o o * o o o o o                  [ Back ] [ Next ] |  progress pips + buttons
+-------------------------------------------------------+
```
- **Step counter:** text "STEP 3 OF 9" plus 9 pips (done = filled check-shaped pip, current = diamond with brass ring, upcoming = hollow). Text carries the information; pips are secondary.
- **Next** (primary brass): shown enabled only on read-only steps. On action steps it reads "Waiting for you..." and is disabled with an explanatory label, but see Skip step below. When the action is detected the button flips to "Next" and the step auto-advances after 1.2 s unless the player presses Next sooner (the panel shows a quiet "Done" check first, so success is acknowledged, not silent).
- **Back** (secondary): re-shows the previous step's text only; it never undoes player actions.
- **Skip** (secondary, with menu glyph): opens a small popover with two choices: "Skip this step" and "End guide" (confirms "You can restart it from Help"). Skip is never hidden, never red.
- **Hide** (secondary): collapses to a 56 x 56 brass "?" tab docked at the panel's corner showing the step number. Highlights stay (a hidden panel does not mean hidden target) unless the player also toggles "Hide highlights" in the Help flyout. Click, Enter or the Help key re-expands.
- Text length rule: title 4 words max, body 3 sentences max, 45 words max. Steps may also carry a "Why?" disclosure row (collapsed by default) for the rule behind the action.
- Voice: second person, calm, no exclamation marks, no jargon not already on the HUD labels.

## 4. Spotlight, highlight and pointer

All visuals live on one CanvasLayer (layer above Hud, below the Pause menu and modal dialogs). Targets are resolved by stable id (section 11), never by screen position.

**Highlight styles (choose per step in the step data).**
| Style | Use | Look | Non-colour cue |
|---|---|---|---|
| Ring | A button or label (speed group, funds, Build bar tab) | 3 px signal-amber ring offset 4 px outside the node rect, plus a 1 px cream inner keyline | Corner brackets at the four corners (shape cue) so it reads in greyscale |
| Dim spotlight | Optional per step; the rest of the screen dims 35 % charcoal with the target cut out | Click-through everywhere except where the step gates input | Target keeps full brightness; ring still drawn |
| Pointer | Always present when a target exists | 40 px brass arrow with cream outline pointing at the target from the side nearest the coach panel; a thin brass leader line connects panel to target when more than 200 px apart | Arrow shape plus leader line; text names the target ("the Lobby card") |
| Pulse | Draws the eye when the player is idle (section 8) | Ring scales 1.0 to 1.06 at 0.8 Hz, 2 cycles then rests | Reduce motion: static thicker ring (5 px) plus a "Look here" label tag |

- Amber is the "selection/interactive" colour, so it signals "interact here". Red is never used by the guide.
- The ring tracks the node if it moves (collapse, scroll in the build bar, resolution change). If the target is off screen (floor 14 not visible) the pointer pins to the nearest viewport edge with a distance label ("Floor 14 is above").
- If the target node is hidden or collapsed (dock collapsed, tab inactive), the guide first highlights the opener (dock handle or tab) with a sub-line in the panel. This is a "reveal path" defined by the hook `get_reveal_path(id)`.

## 5. Input gating

Default is soft guidance. Locks exist only to prevent unrecoverable confusion.

| Level | Mechanism | When |
|---|---|---|
| **Soft** (default) | Dim off, everything clickable. A step completes when its signal arrives; other actions are allowed and do not break the guide. Off-path actions get a gentle one-line note in the panel ("That's fine. When ready: ..."), at most once per step. | Almost all steps |
| **Nudge** | Non-target controls in the same cluster are dimmed 35 % and show a tooltip "Not needed right now" when clicked, but still work. | Build bar categories and tool strip, when a step is about one item |
| **Hard lock** | Click-blocking shield over specific nodes (only the nodes, never full screen). Blocked click plays a soft thud, shakes the target ring (static flash under Reduce motion) and the panel says why in one line. | Only for: Bulldoze and Undo while the guide's first build is incomplete (would loop the step); Quit-to-menu is never locked |

Rules:
- Never lock: pause and speed controls, camera pan and zoom, Esc, Help, Options, Skip, windows opened by the player.
- Hard locks never persist across steps; every lock has a visible reason and ends when the step ends or is skipped.
- If the player puts the game in a state the step cannot recover from (deleted the lobby), the step re-offers its action ("Place a lobby again") rather than blocking progress. The designer's recovery rules supersede this where they conflict.
- Keyboard and gamepad shortcuts that trigger a gated action are gated the same way as the button (single check in the guide's input filter).

## 6. World-space callouts (tower view)

Anchored to world cells or placed facilities, drawn in the guide layer with the camera transform.

- **Ground marker**: a brass-edged dashed outline of the target cell range with a corner-bracket cap (for "place the lobby here"). Pattern is dashed so it reads without colour.
- **Callout tag**: cream plaque with brass rim, 220 px max width, 1 to 2 lines, small arrow tail toward the object. Capped at 2 on screen. Used for "These are your first tenants", "Queue forming here".
- **Follow tag**: attaches to a person or lift car; follows with a 100 ms smooth, hides when off screen and falls back to a pinned edge arrow.
- **Camera help**: if a step's target is off screen, the pointer pins to the edge and the panel offers "Show me" which pans the camera in 600 ms (instant under Reduce motion). Never moves the camera unasked.
- Callouts are zoom-independent in size (screen-space plaques, world-space anchors) and pixel-snapped at the four zoom steps.
- Never covers the placement ghost or its reason line; tags re-seat to avoid it.

## 7. Pause and speed during steps

- The guide starts **paused** (existing PAUSED chip) and unpauses only when the step asks the player to watch something.
- Steps flagged "watch" show a speed hint with a ring around the Speed controls and the panel says "Press Space to let time run". The guide never changes speed silently, with one exception: a "watch" step auto-resumes at 1x once, announced in the panel, and the PAUSED chip reason reads "Guide".
- When a step needs the player to think (reading the Finance report), the guide pauses and the chip reason reads "Guide paused". The player can resume with Space at any time; the guide never fights it, it just proceeds.
- If the player pauses or changes speed during a step, the step state is unchanged; timeouts (section 8) stop counting while paused.
- Auto-pause events (fire, overdrawn) during guide steps: the guide steps aside, collapses to the "?" tab and re-expands when the player dismisses the event.
- Quarter-settlement banners and tier-up banners take priority over coach text; the guide queues its next prompt until they close.

## 8. Hint escalation when stuck

Timers count only unpaused real time with no relevant input. Defaults are tuning knobs (`tutorial.hint_*` in the config, values for the designer to confirm).

| Level | Trigger | Response |
|---|---|---|
| 0 | Step start | Panel text, ring and pointer |
| 1 | 20 s idle | Pulse on the target (2 cycles) |
| 2 | 45 s idle, or 3 off-target clicks | Panel gains a second line with the exact control name and key ("Press 1 for the first tab") |
| 3 | 90 s idle, or 2 failed placements | A "Show me" button appears. It plays a ghost demonstration: a translucent pointer travels to the target and the ghost placement appears; the player still performs the action |
| 4 | 150 s idle | Offer: "Want to skip this step?" with Skip this step and Keep going. The guide never auto-skips |

Failed placement reasons reuse the existing reason line ("Needs lobby below") and the panel mirrors it in plain words with the fix. Escalation resets on any correct progress.

## 9. Completion and reward moments

- **Step complete**: panel plays a 1.2 s "Done" state: green check-circle jewel, "+" glyph on counters, soft chime with caption if sound captions are on. No full-screen effects.
- **Mid-guide milestones** (e.g. first tenant arrives, first income): a cream toast using the existing toast stack (top centre of viewport) with a success jewel; the guide does not make its own toast system.
- **Guide complete**: a centred modal-less plaque (cream, 560 x 300) that reads "Your first floors are open." Lists 3 things learned (check-shaped bullets) and 2 actions: primary "Keep building", secondary "Open Help". Brass rim shimmer 600 ms once, a single chime, a few static confetti-like brass flecks that do not move under Reduce motion. Game stays paused until the player presses Keep building, then resumes at the previous speed.
- **Reward** (content owned by game-designer; presentation only): if a funds bonus or unlock is granted it appears as a labelled row in the plaque ("+$X start bonus", "Build menu: Restaurant unlocked") and the Funds cluster briefly shows the existing delta arrow. Unlocked build tab gets the existing "new" badge, not a guide-specific one.
- **Skipped guide**: a one-line toast "Guide ended. You can restart it from Help." and the Help button gets a one-time ring for 5 s (static under Reduce motion).

## 10. Persistent Help / Tips re-access

- **Help button**: round brass "?" disc in the top bar, placed inside the existing Tower name + menu cluster (ux-spec 3.2) as a second button next to the menu button, so no top-bar cluster is resized. Key: F1 (rebindable, listed in Options > Controls). Gamepad: Back/View press.
- **Help flyout** (cream plate, 360 px wide, below the top bar at the left): Replay guided start; Tips for this screen (context-aware: shows 2 to 3 tips for the open window or selected facility); How to play (opens the main-menu reference); Controls (opens Options > Controls); Toggle "Hide highlights".
- **Contextual tips**: after the guide ends, an unlock or first-time event can show a "Tip" toast with a teal circle "i" jewel and "Don't show tips" link. Max one tip per 3 in-game days, never during an alert, each shown once (tracked by id, listed in Help > Tips seen).
- Help is always available, including during the guide, and is not blocked by any lock.

## 11. Accessibility

- **Keyboard only**: Tab reaches the coach panel as one focus stop from the HUD (shortcut Alt+G focuses it from anywhere). Inside: Left/Right moves between Back, Next, Skip, Hide; Enter activates; Esc collapses (Hide) when the panel has focus, otherwise normal Esc behaviour. The guide highlight is not a focus trap; the highlighted control remains in the normal Tab order and the panel names it.
- **Gamepad only**: panel is on the existing dock-cycle focus ring (LB/RB with Back held); A activates, B hides; Skip lives on Y. Pointer, ring and tags are focusable-free overlays so they never steal virtual-pointer clicks.
- **Text scale**: panel body honours the 75 to 200 % UI scale and the separate text size setting (min 14 px body at 1080p; 12 px absolute at 1024x600). At 200 % the panel width grows to a 560 px cap, body scrolls inside the plate, buttons stay visible.
- **Colour-blind safe**: ring uses brackets plus pointer plus text; dim spotlight is luminance-based; success is check shape, not green alone; nothing depends on amber versus red. Checked in grayscale, deuteranopia and protanopia as part of acceptance (glossy3d section 6).
- **Reduced motion / flashing**: Reduce motion replaces pulses, slides and camera pans with static states (section 4, 6, 9). Nothing flashes above 3 Hz; Reduce flashing removes the pulse and the completion shimmer.
- **Screen-reader labels**: use Godot 4.5+ AccessKit properties. Coach panel is a region labelled "Guide, step 3 of 9"; the body is announced politely when a step changes (live region, not repeated on re-focus); highlight overlays are decorative (hidden from the tree) and the target control gets an extra accessibility description "Highlighted by the guide". Buttons have explicit names ("Next step", "Skip guide options", "Hide guide"). Needs testing on the project's supported platforms (Web build screen-reader support is limited; open question 4).
- **Captions**: guide has no voice; any chime shows the sound-cue caption when that option is on.
- **Time**: nothing requires speed or timing; timeouts never fail a step.

## 12. Responsive behaviour

| Resolution | Coach panel | Highlights |
|---|---|---|
| 1920x1080 | 440 x 220, left dock bottom | As specified |
| 1280x720 | 360 px wide, max 280 tall; anchors above the minimap-free area of the left dock (dock is 280 px, so panel overlays the dock bottom with 8 px margin and becomes translucent while dragged); body 14 px | Ring 2 px min, pointer 32 px |
| 1024x600 | Docks are collapsed, so the panel docks along the top of the viewport as a 100 % width, 96 px bar (title, one-line body, buttons, counter as "3/9"); "Why?" disclosure opens a full-bleed sheet with a Back button | Highlight rings use the collapsed dock handles as reveal targets first |

Layout rules: panel is a container in the guide layer using the theme and scale tokens (no pixel literals); relocation rules in section 3 apply at every size; when a window (Tower report, Finance report) is open, the panel moves to its nearest free edge and never sits on top of the window's close button.

## 13. Required HUD hooks (for ui-programmer)

The HUD's nodes are currently fields in `hud.gd` with no stable names. Required, additive only:

**A. Stable ids.** Each node below gets `set_meta("tutorial_id", ...)` (or node name) and registration with `Hud.get_ui_target(id: StringName) -> Control` returning null if not built. Prefix `hud.`

| Id | Node (current field) | Notes |
|---|---|---|
| `hud.top.menu` | menu button (new, or Tower name cluster) | Help button sits next to it, id `hud.top.help` |
| `hud.top.date` | `_clock_label` cluster incl. `_quarter_label` | |
| `hud.top.speed` | `_speed_buttons` group container | Also `hud.top.speed.pause`, `.x1`, `.x3`, `.x10` |
| `hud.top.funds` | `_funds_label` | Click target `hud.top.funds` |
| `hud.top.population` | `_pop_label` | |
| `hud.top.prestige` | `_tier_label` plus `_tier_bar` | Also `hud.top.report` for `_report_button` |
| `hud.top.finance` | `_fin_button` | |
| `hud.dock.left` | left dock / problem feed | Plus handle `hud.dock.left.handle` |
| `hud.dock.right` | right dock / context panel | Plus handle |
| `hud.minimap` | minimap | |
| `hud.floor_nav` | floor navigator ruler | |
| `hud.tools.inspect`, `.bulldoze`, `.pan`, `.overlays`, `.undo`, `.redo` | `_tool_buttons` entries | |
| `hud.build.tab.<tab_id>` | `_tab_buttons` | e.g. `hud.build.tab.lobby` |
| `hud.build.item.<def_id>` | `_item_buttons` | e.g. `hud.build.item.lobby` |
| `hud.lift.button` | `_lift_button` | |
| `hud.window.tower_report`, `hud.window.finance`, `hud.window.lift_editor` | `_report`, `_fin`, `_lift_editor` | |
| `hud.status` | `_status` | |
| `hud.toast` | `_toast_stack` | |

Item and tab ids derive from existing catalog ids, so the designer's step data can name them without HUD changes.

**B. Queries.**
- `get_ui_target(id) -> Control`, `get_target_rect(id) -> Rect2` (global, updates on resize).
- `is_target_visible(id) -> bool`; `get_reveal_path(id) -> Array[StringName]` (ids to open first: dock handle, tab).
- `world_to_screen(cell: Vector2i) -> Vector2` from the camera for world callouts, and `placement_ghost_rect() -> Rect2`.

**C. Signals the guide listens to** (existing ones reused first):
- Existing: `item_chosen(def_id)`, `tool_chosen(tool)`, `undo_pressed`, `lift_overlay_toggled(on)`, `tower_report_toggled(on)`, `finance_report_toggled(on)`, `pointer_over_ui_changed(over)`.
- Needed, additive: `tab_chosen(tab_id)`, `speed_changed(speed: int)`, `pause_toggled(on: bool)`, `placement_committed(def_id, cell, floor)`, `placement_rejected(def_id, reason)`, `facility_selected(placement_uid)`, `window_closed(window_id)`, `camera_moved(rect)`, `dock_toggled(side, collapsed)`.
- Sim side (from the sim thread; names are suggestions): `first_tenant_arrived`, `quarter_settled(quarter, ledger)` (exists), `tier_changed(new_tier, grant)` (exists), `person_waiting_long`.

**D. Gate API.** `Hud.set_input_filter(Callable)` that receives (action_id, target_id) before an input is applied; the guide returns allow/deny with a reason string. Must also cover hotkeys in `_unhandled_key_input`.

**E. Guide layer.** `TutorialLayer` (CanvasLayer, between Hud and Pause menu) owning the coach panel, rings, pointer, callouts. Pure presentation; reads step data from the designer's resource format (fields: `id`, `title`, `body`, `target_id`, `style`, `gate`, `complete_on` signal, `watch` flag, `world_anchor`).

**F. Persistence.** `tutorial_state` in the save (current step id, completed ids, hidden, seen tips) and a global setting `guided_tips` in Options.

**G. Tests.** Id registry unit test (every id above resolves or returns null safely); screenshot evidence in `production/qa/evidence/` for the three wireframed moments at 1920x1080, 1280x720 and 1024x600.

## 14. Wireframes (1920x1080, schematic)

**W1. Step 1, start: orient, paused, spotlight on Speed controls.**
```
+---------------------------------------------------------------------------------+
| Tower  [?][=] | Day 1 of 4 09:00 | [[ II ][1x][3x][10x]]<-- | $ 120,000 | Pop 0 |
+---------+-------------------------------------------------------------+---------+
| (feed)  |   dim 35 %             [ PAUSED: Guide ]                   | (glance)|
|         |                                                             |         |
|         |            ground line  ====[ Ground marker ]====          |         |
|+-------+|                                                             |         |
|| i STEP||                                                             |         |
|| 1 OF 9||        ( empty plot, camera centred )                      |         |
|| Welcome|                                                             |         |
|| Time is||                                                             |         |
|| paused.||                                                           +---------+
|| o*oooo ||  [Skip]            [Next]       build bar (dimmed)          | minimap |
|+-------+|                                                              +---------+
```

**W2. Step 3, action: place the lobby (soft guidance, nudge on other tabs).**
```
+-----------------------------------------------------------------------------+
| top bar unchanged                                                           |
+---------+---------------------------------------------------+---------------+
|         |                                                   |               |
|         |      [Callout tag: "Click the ground floor"]       |               |
|         |             v                                      |               |
|         |      +-----------[ dashed ground marker ]------+   |               |
|(coach   |      |  lobby ghost  (check glyph, valid)       |   |               |
| panel)  |      +-----------------------------------------+   |               |
|STEP 3/9 +---------------------------------------------------+---------------+
|Build a  | build bar:  [Lobby]<-ring+brackets  [Office] [Shop] ... (dimmed)    |
|lobby    |               ^ pointer (brass arrow), leader line to panel         |
|[Waiting]|                                                                     |
+---------+---------------------------------------------------------------------+
```

**W3. Completion plaque, game paused.**
```
+-----------------------------------------------------------------------------+
| top bar, speed shows PAUSED                                                 |
+---------+---------------------------------------------------+---------------+
|         |                                                   |               |
|         |      +-----------------------------------+        |               |
|         |      |  Your first floors are open.      |        |               |
|         |      |  [check] Place rooms on a lobby   |        |               |
|         |      |  [check] Time and speed           |        |               |
|         |      |  [check] Read funds and prestige  |        |               |
|         |      |  +$ start bonus   Restaurant new  |        |               |
|         |      |  [ Keep building ]   [ Open Help ]|        |               |
|         |      +-----------------------------------+        |               |
+---------+---------------------------------------------------+---------------+
```

## 15. Open questions

1. Help button placement (inside the Tower name cluster) needs confirmation from the HUD thread, since it touches top-bar layout.
2. Reward content and whether the guide may grant funds is the game-designer's call; the plaque is built to show 0 to 3 reward rows.
3. Hint timers (20/45/90/150 s) are first guesses; confirm with the designer or tune after playtests.
4. Screen reader support on the Web build is limited; do we ship AccessKit labels on desktop only and add a text-only transcript of the steps in Help?
5. Should "Practice tower" replay exist in M1, or only "Replay in this tower"?
6. Accessibility tier is still unrecorded (ux-spec open question 3); this spec assumes the tier includes screen-reader labels and reduced motion.
7. Where does the tutorial_state live in the save format (sim thread)?
