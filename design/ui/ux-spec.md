# OpenTower UX Spec (wireframe level, draft v0.1)

> Source of truth for mechanics is [../GDD.md](../GDD.md) (esp. §3, §5, §7, §9, §10, §11, §14).
> This spec is style-neutral: it fixes structure, zones, controls and states, not looks.
> Art style tokens are listed in section 8 so the art-director can fill them in.
> Status: draft for Tsuda / creative-director review. Not yet reviewed by accessibility-specialist or ui-programmer.

## 0. Conventions

- Reference resolution 1920x1080 (16:9). Proportions are of the full screen. Pixel values are at UI scale 100 %.
- Supported minimums (GDD §11): 1280x720 and 1024x600. Section 7 lists how each screen degrades.
- **Prestige** is the rating (tiers I to V, then Landmark). We never show stars (see section 9).
- Interaction: mouse + keyboard primary; gamepad and keyboard-only must reach every function (see section 6).
- State vocabulary used in every screen: **default, hover, focus, pressed, selected, disabled (cannot be used now, reason shown), locked (needs a tier or requirement, requirement shown), alert (needs attention).**
- Rule for every state: never colour alone. Each state has a second cue (icon, shape, text, pattern).

## Screen list

1. Main menu
2. Options
3. In-game HUD (top bar, left problem feed, right dock, bottom build bar, tool strip, floor navigator, minimap, toasts)
4. Build menu (the bottom build bar and its tooltip/placement mode)
5. Info panels: 5a Facility/tenant panel, 5b Lift inspector (editor window), 5c Tower report (overview and evaluation), 5d Finance report, 5e Events log
6. Pause menu (small, needed by flows; listed here for completeness)

---

## 1. Main menu

**Purpose.** Get a returning player into their tower in one action; get a new player into a first build with no setup friction.

**Zones (1920x1080).**
| Zone | Region | Content |
|---|---|---|
| Backdrop | full screen | Live, non-interactive skyline of the last saved tower (or a sample tower for new players), slowly panning; day/night follows real clock |
| Title block | left 8 % to 40 % width, 12 % to 30 % height | Game name, version string small below |
| Menu column | left 8 % to 30 % width, 36 % to 82 % height | Vertical button list, 360 px wide, 64 px tall buttons, 12 px gap |
| Save card | right 55 % to 92 % width, 36 % to 70 % height | Preview of most recent save: thumbnail, tower name, tier, population, funds, in-game date, real time saved |
| Footer | bottom 4 % | Credits, licence/third-party notices, build id |

**Menu items (top to bottom).**
1. **Continue** (loads newest save or autosave; the default focus when any save exists)
2. **New tower** (opens New Tower dialog)
3. **Load tower** (save list)
4. **Options**
5. **How to play** (rules reference: tiers, stress, lifts; same content as the in-game help)
6. **Quit** (Web build: hidden)

**New Tower dialog (modal, centred, 40 % width).** Name (text, default generated), Mode: *Standard* (fixed start funds) or *Sandbox* (unlimited funds), Start with guided tips on/off (default on for first tower). Buttons: Start, Cancel. Sandbox shows a one-line note that Landmark progress still counts but is marked sandbox.

**Load tower (full-width list over backdrop).** Rows: thumbnail, name, tier, population, in-game date, saved at, autosave badge. Sort by newest. Actions: Load, Delete (confirm), Rename. Saves from a newer version are shown disabled with the reason. Corrupt saves are shown with an alert icon and "Cannot be read".

**States.**
- Continue disabled and hidden when there are no saves; focus moves to New tower.
- Button hover/focus: raised plus focus ring (ring is mandatory, even with mouse, when the last input was keyboard/gamepad).
- Delete confirmation names the tower being deleted.

**Key flows.**
- First launch: New tower -> dialog (3 fields, Start pre-focused) -> HUD with guided tips on. Target: under 3 inputs to be building.
- Returning: Continue -> HUD, paused for the first 3 seconds with a "Resume" prompt so the player can orient (setting: Start paused on load, default on).
- Quit with unsaved progress is impossible from the menu (progress only exists in-game; in-game quit asks, see Pause menu).

---

## 2. Options

**Purpose.** All settings in one place, reachable from main menu and pause menu, applied live with a revert safety on display changes.

**Zones.** Full-screen panel over the backdrop (or over a dimmed game when opened from pause). Left rail (tabs) 0 to 22 % width; content 22 % to 96 % width; footer bar (Reset to defaults for this tab, Back) bottom 8 %. Content scrolls; one setting per row, 56 px tall, label left, control right, description line under the label on focus.

**Tabs and settings.**
| Tab | Settings |
|---|---|
| Gameplay | Autosave interval (Off, every quarter [default], every 2 quarters, every 5 real minutes); Autosave slots kept (1 to 5); Default speed on load (Paused / 1x); Start paused on load; Speed per step (what 1x/2nd/3rd button mean; GDD §11 "speed per step": presets 1x/3x/10x or custom each 1 to 20x); Confirm bulldoze of occupied units; Show guided tips; Edge scroll on/off; Edge scroll speed; Camera pan speed; Zoom with wheel on/off; Auto-pause on events (Fire, Security scare, none) |
| Display | Window mode (Windowed, Fullscreen, Borderless); Resolution (windowed); VSync; Frame cap; **UI scale** (75 to 200 %, steps of 25; Auto default); Show FPS |
| Audio | Master, Music, Effects, Ambience (city/crowd), Lift chimes sliders 0 to 100 with numeric readout; Mute when unfocused; Subtitle/caption toggle for sound cues (see Accessibility) |
| Controls | Rebind table (action, primary, secondary, gamepad); Reset to default per row and all; Conflict warning inline; Mouse button swap; Scroll direction |
| Accessibility | Colour-blind palette for overlays (Off, Deuteranopia, Protanopia, Tritanopia); High-contrast UI; Pattern overlays always on (stress/wait shown with patterns as well as colour); Text size (independent of UI scale: 100/125/150 %); Reduce motion (stops camera easing, skyline pan, toast slide); Reduce flashing (no strobing alerts, fireworks static); Sound-cue captions ("Lift chime", "Alarm") shown as small on-screen text; Hold-to-confirm instead of click-timing; Cursor size; Screen-reader labels (Godot 4.5+ AccessKit, to be verified for 4.8, see open questions) |

**Display change safety.** Changing window mode or resolution shows "Keep these settings? Reverting in 10 s" with Keep/Revert; Revert is default focus.

**States.** Slider hover shows value tooltip; disabled rows (e.g. Resolution in Fullscreen on the Web build) are dimmed, carry a lock-style "n/a" icon and a reason line. Changed-from-default rows show a small dot marker.

**Key flows.**
- Rebind: select row -> "Press a key or button" (Esc cancels) -> conflict shows "Already used by <action>. Swap or Cancel".
- Settings persist immediately to the settings file (separate from the tower save, GDD §14 only versions the tower save).

---

## 3. In-game HUD

**Purpose.** Show the tower, keep the five key numbers visible, surface problems early, and keep every build action within two clicks. Pillar 3: calm, readable, fair; Pillar 1: movement readable at a glance.

### 3.1 Layout (1920x1080)

```
+--------------------------------------------------------------------------------+
| TOP BAR  (full width, 56 px, 5.2 %)                                            |
+--------+--+----------------------------------------------------+--+-----------+
| LEFT   |T |                                                    |F | RIGHT     |
| DOCK   |O |                  TOWER VIEWPORT                    |L | DOCK      |
| problem|O |                  (camera, 2D side view)            |O | context   |
| feed   |L |                                                    |O | info panel|
| 320 px |S |                                                    |R |           |
| 16.7 % |  |                                                    |  | 400 px    |
|        |  |                                                    |  | 20.8 %    |
|        |  +----------------------------------------------------+--+-----------+
|        |  | BUILD BAR (centre column, 168 px, 15.6 %)             | MINIMAP    |
+--------+--+-------------------------------------------------------+ 400 x 240  |
```

- Docks run from under the top bar to the bottom edge. The viewport takes the centre column; the build bar sits at the bottom of the centre column (it does not underlap the docks).
- Viewport (~1200 x 800 at 100 %, 62 % of screen width, 74 % of height) is the main area; the HUD never draws over the tower except toasts, tooltips and the tool strip/floor navigator rails.
- Docks are collapsible (button on the inner edge, keyboard Tab-cycle). Collapsed dock = 32 px handle with badge count (problems) or icon.

### 3.2 Top bar (56 px, full width)

Left to right, with approximate share of width:
| Cluster | Width | Content |
|---|---|---|
| Tower name + menu | 12 % | Tower name; menu button (opens Pause menu) |
| Date and time | 20 % | Weekday name, day-in-quarter ("Day 2 of 4"), clock time, quarter number and year, a day/night glyph; thin quarter-progress bar underneath. Click opens a small calendar popover (days until next quarter settlement) |
| Speed controls | 18 % | Pause, 1x, 3x, 10x as a four-segment group (labels from settings). Space toggles pause; 1/2/3 keys select speeds. Current speed is filled **and** underlined; Paused shows a "PAUSED" text chip in the viewport top centre |
| Funds | 16 % | Funds number; delta since quarter start with up/down arrow glyph; click opens Finance report. Sandbox shows an infinity glyph. Negative funds: red value plus "!" icon and the word "Overdrawn" |
| Population | 14 % | People in tower (and "in transit" in tooltip); click opens Tower report |
| Prestige | 20 % | Tier numeral plus tier name, a progress bar to the next tier (the lowest of its Size, Standing and Build groups), and requirement pips for non-population needs (Security Post, Clinic, Critic review...). Click opens Tower report on the requirements tab |

Order is by update frequency and decision weight, not copied from any other game's strip.

**States.** Funds: normal, low (below one quarter of upkeep: amber + "Low" text), overdrawn (alert). Speed: current, hover (never disabled; windows are non-blocking and the game keeps running unless paused). Prestige: normal, near-threshold (progress >= 90 % shows a glow-free outline pulse unless Reduce motion), tier-up (toast and chime).

### 3.3 Left dock: problem feed (320 px)

**Purpose.** Pillar 3: you can always see trouble coming. Items from GDD §10 and §6 (tenants leaving, long queues, fires, dirty rooms, pests, security, power cut).

- Header: "Attention" with count badge; filter chips (All, Urgent, Lifts, Tenants, Services).
- Rows (64 px): category icon (shape-coded, not colour only), headline ("Office floor 12: tenants unhappy"), location chip ("Floor 12"), age, **Jump** button (centres camera and selects), **Dismiss/Snooze**.
- Severity grouping: Urgent (fire, security scare, power cut, overdrawn) pinned on top with a hatched edge pattern; Warning (long queue, dirty rooms, pests, red evaluation); Info (new tier, one-off bonus).
- Identical problems on the same facility merge ("Hotel rooms dirty x6").
- Empty state: "All quiet" with a reassuring line.
- States: new (slide-in, or fade if Reduce motion), hover (highlights the affected facility in viewport), resolved (strikes through for 3 s then removes), snoozed (hidden for one in-game day; counted in badge as muted).

### 3.4 Right dock: context panel (400 px)

Top 72 % (about 740 px): the info panel for the current selection (facility, person, lift shaft). Default when nothing is selected: **Tower glance** (tier, population by role, current quarter income/cost mini-graph, next goal). See section 5. Bottom 28 %: the **minimap** (400 x 240 incl. 24 px header; collapsible to the header).

### 3.5 Minimap and floor navigator

- **Minimap** (bottom-right, as GDD §11): whole-tower elevation. Each facility is a coloured-by-type block with a pattern per type; the camera view is a framed rectangle; click or drag to move the camera; mouse wheel zooms the main camera. Overlay layer shows problem dots with shape icons. Header has collapse button and overlay indicator.
- **Floor navigator**: a 48 px vertical ruler on the right edge of the viewport (inside the viewport, over the tower area). Shows floor numbers (ground = "G", negatives "B1"...), lobby/sky-lobby markers, current visible range as a highlighted span, problem pips next to floors. Click a floor to jump; scroll to step; Page Up/Down moves by one screen; Home goes to the lobby, End goes to the top floor. Type a number + Enter to go to a floor ("Go to floor" field in the header of the ruler, key G).
- Why both: the ruler is precise and fast for 110 floors; the minimap is spatial and shows the lot width (120 cells).

### 3.6 Tool strip

A 56 px vertical strip on the left edge of the viewport (inside the viewport, between the left dock and the tower), buttons 48 px, tooltips with hotkey:
1. **Inspect** (default; Q or Esc returns to it)
2. **Bulldoze** (X) shows refund 50 % in tooltip
3. **Pan** (hold Space+drag, or Middle mouse; toggle H)
4. **Overlays** (O) opens a small flyout: None, Stress, Lift waits, Noise and smells, Rent level, Unit evaluation. Legend shown in the flyout and as a compact legend chip in the viewport bottom-left while an overlay is active.
5. **Undo last placement** (Ctrl+Z; 100 % refund, GDD §9); shows count, disabled when empty.
6. **Redo** (Ctrl+Y)

States: selected tool has a filled background and a left-edge bar; disabled Undo shows a dash glyph and "Nothing to undo"; Bulldoze on an occupied unit shows a confirm (per setting).

### 3.7 Notifications and alerts

- **Toasts**: top centre of the viewport, 480 px wide, max 3 stacked, 4 s (Urgent: stay until acknowledged). Each has an icon, one line and an optional Jump/Details button. Same events always also go to the problem feed and Events log (toasts are never the only record).
- **Alert flash**: Urgent events show a thin viewport frame marker and a caption line ("Fire on floor 18"). With Reduce flashing there is no pulsing; the marker is static with an icon.
- **Auto-pause**: configurable per event type (Options > Gameplay); when triggered the PAUSED chip shows the reason.
- **Tier-up**: a modal-less banner for 6 s listing newly unlocked facilities with a "Open build menu" button.
- **Capture of sound cues**: when sound-cue captions are on, chimes and alarms show small text near the top bar.

### 3.8 Key flows

1. **Place a facility**: click a build-bar item (or hotkey 1-9 within the open tab) -> placement ghost on grid, snapping to floor and cell; ghost is valid (outline plus tick glyph) or invalid (outline plus cross glyph and reason line: "Needs lobby below", "Too narrow", "Blocked by lift shaft"); left-click places, right-click/Esc cancels, Shift keeps placing; Ctrl+Z undoes.
2. **Respond to a problem**: feed row -> Jump -> viewport centres, facility selected, right dock shows cause and suggested fixes ("Add a car", "Add a stop at floor 12").
3. **Check progress to the next tier**: click Prestige cluster -> Tower report (requirements tab).
4. **Read a quarter**: quarter-end settlement banner -> Open Finance report -> close returns to the game, speed unchanged.
5. **Navigate a tall tower**: ruler click, or minimap drag, or G + number.

---

## 4. Build menu

**Purpose.** Let the player find and place anything unlocked, see why anything locked is locked, and know cost and footprint before committing. Layout is a docked bottom bar (GDD §11), not a floating palette.

### 4.1 Zones (build bar, centre column ~1200 x 168 px at 1920x1080)

| Zone | Region of the bar | Content |
|---|---|---|
| Tab rail | top 28 % (about 44 px), full bar width | Eight tabs: **Structure, Transport, Work, Living, Hotel, Food and Shops, Services, Landmark** (GDD §11). Each: icon plus label; label hides below 1280 px but tooltip remains |
| Item row | middle 60 % (about 100 px) | Horizontally scrollable row of item cards, 96 x 96 px: icon, name under, cost chip. Arrow buttons and mouse-wheel scroll the row |
| Footer strip | bottom 12 % (about 24 px) | One-line description of hovered/focused item, funds-after-purchase preview, hint text ("Left-click place, Right-click cancel") |
| Collapse handle | top-right of bar | Collapses the bar to the tab rail to maximise the viewport |

### 4.2 Categories (mapped to GDD §4)

| Tab | Items |
|---|---|
| Structure | Lobby, Sky Lobby (III), Floor (extends a floor; per-cell cost), Dig down (basement floor), Foundation items |
| Transport | Stairs, Escalator, Lift (standard), Service Lift (II), Express Lift (III) |
| Work | Office Suite |
| Living | Apartment |
| Hotel (II) | Hotel Room Single, Double, Penthouse; Cleaning Crew (shown also in Services) |
| Food and Shops | Snack Bar, Bistro (III), Boutique (III) |
| Services | Cleaning Crew (II), Security Post (II), Clinic (III), Recycling Plant (III), Car Park (III), Plant Room (III), Event Hall (III), Cinema (III), Transit Hub (IV) |
| Landmark | Sky Garden (V) |

(Entertainment items that draw crowds, Event Hall and Cinema, appear under Services in M1; art/gdd may move them to their own tab. Open question 4.)

### 4.3 Item card states

| State | Visual (second cue in brackets) |
|---|---|
| Default | Full-colour icon, cost chip |
| Hover / focus | Raised, tooltip after 250 ms (immediate on focus); focus ring |
| Selected (in placement) | Filled background (plus "Placing" tag) |
| Unaffordable | Cost chip in alert style (plus a coin-with-slash glyph); still selectable so planning is possible; placing is blocked with "Need $X more" |
| Locked | Greyed icon with a padlock glyph and a requirement chip ("Tier III", "Needs Security Post", "1,200 people"); not selectable for placement but selectable for tooltip/detail; Enter on a locked card opens its requirement in the Tower report |
| New | Small "New" tag for the first time unlocked (persisted; cleared on hover) |
| Unavailable here | Placement-only: item is fine but nothing valid exists (e.g. Cleaning Crew with no hotel); shown in tooltip, not on the card |

Hidden vs locked: all tiers are visible as locked from the start (shows the goal ladder). Option to "Hide locked items" in Options > Gameplay is open question 5.

### 4.4 Tooltip content (anchored above the card, 320 px wide)

Name, one-line role, **Cost** (and refund note), **Size** (width x floors), **Quarterly upkeep**, **Income** type (rent, sale, per visit), **Capacity** (people), **Likes / Dislikes** (neighbour icons with text, GDD §8), **Needs** (e.g. lobby floor, lift access) and the **Tier** line. For locked items a red-free requirement checklist with each line ticked or not (tick/cross glyphs). Lift cards additionally show shaft range and cars.

### 4.5 Placement mode

- Ghost follows the cursor; the viewport highlights valid floors; a small cost tag follows the ghost ("$18,000 + upkeep $300/q").
- Variable-size items (Lobby, Floor, Lift shaft) use drag to set width or height; the tag shows total cost live.
- Lift placement ends by opening the Lift inspector with defaults (section 5b).
- Shortcuts: 1 to 8 select tab, then 1 to 9 select item, `[ ]` cycle item, Esc cancels.

### 4.6 Key flows

1. **Build first office**: Work tab -> Office Suite -> hover a floor with lobby/stairs access -> click -> toast "Office placed. Add a lift to bring workers" if no vertical access.
2. **Find out why an item is locked**: hover the card -> checklist -> click the chip -> Tower report scrolled to that requirement.
3. **Plan while broke**: unaffordable item stays selectable; ghost shows cost shortfall.

---

## 5. Info panels

### 5a. Facility / tenant panel (right dock, top 72 %)

**Purpose.** Answer "what is this, is it OK, why, what can I do?" (GDD §6, §8, §9, §11).

**Zones (400 x ~740).**
| Zone | Share of panel height | Content |
|---|---|---|
| Header | 8 % | Icon, facility name, floor, close button; prev/next sibling buttons ([ and ]) |
| Evaluation strip | 12 % | Evaluation with three levels (Good, Warning, Failing), each with its own icon shape; the quarter trend (last 4 quarters as small bars); "Failing for N quarters: tenants leave after 2" countdown when red |
| Stats | 25 % | Occupancy (n / capacity), people inside by role, average stress, service score, rent level control (Low / Normal / High segmented), quarter income, upkeep |
| Neighbours | 20 % | "Likes" and "Dislikes" lists, each showing nearby facilities currently satisfying/violating them (with distance in floors) and a "Show on map" toggle highlighting them |
| Problems and advice | 15 % | Active issues with one-line causes and fix buttons ("Add lift stop here", "Build Cleaning Crew") |
| Actions | 10 % | Move (if allowed), Bulldoze (refund shown), Set rent, Rename; Hotel: housekeeping state |
| People | 10 % | Collapsed list of people inside; selecting one shows the person view (role, home, destination, schedule, stress bar with icon, current path) |

**Person view.** Replaces the stats area when a person is clicked: portrait/silhouette, role, stress meter with number and face glyph, today's schedule as a timeline strip, current trip as a path over floors; "Follow" button locks the camera.

**States.** No selection -> Tower glance. Multi-select (drag box) -> summary of count, average stress, bulk rent control. Hover on viewport facility shows a slim hover card (name, evaluation icon, occupancy) without moving selection. Under construction facilities show a progress bar and ETA. Vacant: "For rent" with days vacant.

### 5b. Lift inspector (floating window, opens from lift shaft selection or after placement; GDD §7)

**Purpose.** Edit and diagnose a shaft: cars, stops, departure wait, mode per time block, with queue/wait stress visible.

**Window.** Resizable, default 1100 x 760 (57 % x 70 %), centred over the viewport; the game keeps running; draggable; Esc closes. A "Dock to right" button reuses the dock at reduced width on small screens.

| Zone | Region | Content |
|---|---|---|
| Title bar | top 6 % | "Shaft <name>", type (Standard, Service, Express), floors served, rename, close |
| Floor strip | left 38 % width, full height under title | Vertical floor list for the shaft range. Each row: floor number, **stop toggle** (checkbox with tick glyph), live queue count with people icons, **wait stress bar** for that floor (colour plus length plus pattern), the facilities there as small icons. Express shafts only allow lobby/sky lobby rows (others shown disabled with "Express: lobbies only") |
| Car panel | middle 30 % | Car count stepper (1 to 8, cost per extra car and refund), cars drawn as a live mini diagram (position, direction, load), speed note, "Add car" and "Remove car" with costs |
| Schedule panel | right 32 %, top 55 % | **Time-block grid**: rows Weekday morning, Midday, Evening, Night, Weekend; columns: Mode (Normal, Up-peak, Down-peak, as a 3-state segmented control with distinct icons: arrow up, double arrow, arrow down), Departure wait (seconds stepper). The current block is outlined; a "now" marker shows on the day timeline |
| Diagnostics | right 32 %, bottom 45 % | Last 24 h chart of average wait per floor group, worst floor, riders per hour, "Suggestions" (e.g. "Floors 10 to 14 wait over 40 s in morning: switch to Up-peak or add a car"). Dispatch rule note (GDD §7: nearest car moving the right way, else nearest idle) as a collapsed help line |

**Controls.** Click a floor row to toggle its stop; Shift-click for range; "Select all", "Only lobbies", "Every second floor" presets; Copy settings to another shaft; Reset. Changes apply immediately (no Apply button) and are undoable in the window (Ctrl+Z inside window).

**States.** Row: default, stop on, stop off (dimmed), blocked (no floor space, shows reason), hot (wait over threshold: bar full, hatched, warning icon), selected. Car: moving, idle, loading, out of service (power cut shows "No power" with a plug-off icon). Window title shows an alert icon when any floor is hot.

**Key flows.**
1. Place lift -> window opens with sensible defaults (all floors stop, 1 car, Normal) -> player trims stops.
2. Fix a queue: feed row "Long queue at floor 12" -> Jump -> select shaft -> Lift inspector opens scrolled to floor 12 -> change mode or add car -> watch the wait bar fall.
3. Sky lobby transfers: Express shaft shows only lobby rows; the diagnostics list "transfer wait" separately.

### 5c. Tower report (overview and evaluation; window, GDD §5, §10, §11)

**Purpose.** One place to understand progress toward the next Prestige tier and the health of the whole tower.

**Window.** 1200 x 800 (62 % x 74 %), tabbed (hotkey T).

| Tab | Content |
|---|---|
| Progress | Big tier ladder I to V and Landmark, current tier highlighted; for the next tier a **requirements checklist** in three groups matching GDD §5: **Size** (population n / target), **Standing** (Content %, lift Wait seconds, role Mix; each shows quarters held n / 2, or n / 4 for Landmark) and **Build** (Security Post; Penthouse with good Critic review; Clinic; Recycling Plant; Transit Hub; Sky Lobbies n / 1 or 3; for Landmark: Sky Garden on floor 50 or higher with an Express Lift stop). Each line has tick/cross glyph, number, and "Show me" (jump or open the build menu on that item); also "What unlocks" preview list |
| Population | Population by role (workers, residents, guests, visitors, staff) with trend, peak hour graph, in-transit count |
| Health | Facility evaluations summary: counts of Good / Warning / Failing by type, worst ten facilities list with Jump, average stress, average lift wait, vacancy rate |
| Records | Highest floor, peak population, best quarter, Critic reviews received |

**States.** Requirements: met, unmet, in progress. Landmark section is locked until tier V and shows only "Reach tier V" and a silhouette (no spoilers of the final build beyond the GDD's name).

### 5d. Finance report (window, GDD §9)

**Window.** 1100 x 760. Opens automatically as a banner action at quarter end (not forced), or from the Funds cluster (hotkey F).
| Zone | Content |
|---|---|
| Summary strip (top 15 %) | Funds now, quarter net, change vs last quarter |
| Left (45 %) | Income and costs by category (Office rent, Apartment sales, Hotel bills, Shop and food sales; Construction, Upkeep, Lift cars), as sortable table with totals and delta arrows |
| Right (55 %) | Trend graph (selectable 4 / 8 / 16 quarters; line + stacked toggles; patterns on series) with hover readout |
| Bottom (20 %) | Rent level quick table by facility type (Low/Normal/High with note "higher rent, more stress"), and a forecast ("Next quarter at current rates: +$X") |

**States.** Quarter open (partial, marked "so far"), settled, overdrawn (alert banner with the facilities costing most). Sandbox: funds fields show infinity and finance still reports.

### 5e. Events log (window, small)

List of events with icon, type, floor, time, outcome; filter by type; Jump. Includes Critic visits, fire, pests, scares, power cuts, time capsule bonus. 640 x 600.

---

## 6. Controls, input and accessibility

Defaults (all rebindable):
| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Pan camera | WASD or arrows, edge scroll, middle-drag | Left stick |
| Zoom (4 pixel-snapped steps) | Wheel, +/- | LT / RT |
| Select / place | Left click | A |
| Cancel / back | Right click, Esc | B |
| Pause / speed | Space; 1, 2, 3 | Start; D-pad left/right to step |
| Tab cycle (build bar) | Tab / Shift+Tab, or 1 to 8 | LB / RB |
| Item cycle | `[` `]` or arrows | D-pad |
| Overlays | O | Y (radial menu) |
| Floor jump | G + number | Right stick click, then D-pad |

**Gamepad model.** A virtual pointer (cursor on the grid, snapping to cells) drives placement; UI uses focus navigation. Panels are reachable with a "dock cycle" (LB/RB with Back held). Every function in this spec has a no-mouse path (checklist items: keyboard only, gamepad only).

**Accessibility checklist applied (tier to be recorded via the accessibility command, see open question 3):**
- Keyboard only: yes (all windows focusable, Esc closes).
- Gamepad only: yes via virtual pointer and focus map; to be verified in prototype.
- Minimum text size: 14 px at 1080p (body), 12 px absolute minimum at 1024x600 after scaling; text size independent setting.
- Not colour alone: evaluation levels, stress, wait bars, lift modes, valid/invalid ghost, locked/unaffordable all carry icon/pattern/text.
- Flashing: nothing strobes above 3 Hz; Reduce flashing/motion options exist; fireworks (year-end) have a toggle.
- Captions: sound cues captioned; the game has no spoken dialogue in M1 (if added, subtitles are required).
- UI scale 75 to 200 % with layout tests at 1920x1080, 1280x720, 1024x600.
- Colour-blind palette for overlays (GDD §11); palette amber `#F2B33D` is selection/interactive and red `#D9534F` is problems only (GDD §12); both always paired with icons.
- Time pressure: pause anywhere, including while placing and in menus; all windows are non-blocking.

---

## 7. Responsive behaviour

| Resolution | Changes |
|---|---|
| 1920x1080 | As specified above |
| 1280x720 | Docks 280 and 320 px (22 % and 25 %); build bar 132 px with 80 px cards; top bar hides date detail (weekday and clock only; rest in tooltip); minimap shrinks to 280 x 168; left dock auto-collapses to a badge handle when the Lift inspector is open |
| 1024x600 | Left dock collapsed by default; right dock 280 px and overlays viewport edge in narrow mode (slide-over); build bar 112 px with tab icons only and 72 px cards; minimap collapsed to a header; windows go to full-bleed with a Back button; UI scale auto picks 75 % to 100 % |

All sizes are in a container-based layout (docks as containers, GDD §11); ui-programmer should confirm that anchors and min-sizes are expressed in the theme/scale rather than pixel literals.

---

## 8. Style tokens that vary per art style (art-director to fill)

| Token | What it controls |
|---|---|
| Frame treatment | Panel border, corner radius, inner bevel or flat, drop shadow, header strip style, divider style |
| Surface | Panel fills (opaque, translucent, textured), viewport frame, scrim opacity for modals |
| Type | Heading and body typefaces, numeric (tabular) face for funds and time, size scale (min 14 px at 1080p), weight, letter-spacing, title wordmark |
| Ornament | Corner pieces, tab-rail shapes, progress-bar ends, tier crest shape, icon outline weight, decorative flourishes on windows |
| Iconography | Icon set style (outline, filled, duotone), 64 px source, category glyph set (shape-coded) |
| Colour roles | Surface, text, accent (selection/interactive), alert, success, neutral, overlay ramp for stress and waits (with colour-blind variants) |
| Motion | Panel slide durations, toast easing, button feedback; all reducible |
| Audio | Click, hover, place, deny, tier-up, alert sounds |

Layout, zones, states and controls in this spec do not depend on these tokens. Draft palette from GDD §12 (slab grey, wall cream, sky blue, night navy, brick, leaf green, signal amber, alert red) is a starting point only.

---

## 9. Distance from SimTower (what we avoided)

| Risk | What the original does (per research doc, general genre knowledge) | What we did |
|---|---|---|
| Rating shown as stars | Star count as the rating | **Prestige tiers** with numerals, a name, a progress bar and requirement pips; the Landmark is its own state. No stars anywhere, including icons and tooltips |
| Floating tool palette | A free-floating palette of facility icons | Docked bottom build bar with eight named tabs, left problem feed, right context dock, minimap |
| Layout of the top strip | Single title/menu strip with funds and population | Different clusters, order, and click-throughs; a tier progress cluster instead of stars |
| Facility names and categories | Original names for rooms and categories | Own names (Office Suite, Snack Bar, Cleaning Crew, Security Post, Sky Garden etc., GDD §4) and tab names (Structure, Transport, Work, Living, Hotel, Food and Shops, Services, Landmark) |
| Lift editor | Specific tabular schedule dialog | Our own inspector: floor strip with live queues and wait bars, car diagram, time-block mode grid with diagnostics and suggestions |
| Event presentation | Dialogs, advisor character, text prompts | Toasts and a problem feed with Jump buttons and fix suggestions; no mascot or advisor character |
| Icons and look | Original pixel icons and colours | Icons are authored fresh by our art direction; tokens in section 8 deliberately empty; no reuse of reference screenshots |
| Wording | Original phrases ("Funds", "Quarter", etc. are generic) | Prefer plain wording ("Attention", "Tower report", "Tower glance", "Prestige"); avoid phrases specific to the original (e.g. VIP, advisor lines). Generic terms like funds, population, floor stay |

Residual similarity (genre-inherent and acceptable): side-view cross-section, quarterly finance, per-floor lift stops, stress shown as colour. These are mechanics, not expression.

---

## 10. Key layout decisions (summary)

1. Docked frame, not floating palettes: top bar, left problem feed, right context dock, bottom build bar; the viewport is 62 % x 74 % of the screen at 1080p.
2. Prestige is shown as tier numeral + progress bar + requirement pips, never stars.
3. A persistent problem feed (left, 16.7 %) with Jump buttons supports the "calm, readable, fair" pillar; problems also toggle via overlays.
4. Two navigation aids for a 110-floor tower: a floor ruler (precise, keyboard-typed) and a minimap (spatial), both feed the same camera.
5. Build bar shows locked tiers as visible goals with requirement checklists, and unaffordable items remain selectable for planning.
6. Lift inspector is a non-blocking window combining stops, cars, per-time-block modes and live wait stress, with plain-language suggestions.
7. Every state has a second, non-colour cue; Reduce motion and Reduce flashing are first-class options.
8. Layout is container-based, with defined degradation at 1280x720 and 1024x600 (collapsible docks, slide-over panels).

---

## 11. Open questions

1. Tier names: only numerals exist in the GDD; art/creative-director to name tiers (avoid star or rank words from other games).
2. GDD §11 puts the minimap bottom-right; this spec places it in the bottom of the right dock (still bottom-right). Confirm.
3. Accessibility tier is not yet recorded in `design/accessibility-requirements.md`; run the accessibility step and align section 6 to it.
4. Event Hall and Cinema: under Services (this draft) or a separate Entertainment tab?
5. Show or hide locked items by default; this spec shows them.
6. Screen-reader support: Godot 4.5 added AccessKit; confirm status in 4.8 in `docs/engine-reference/godot/` before promising it.
7. The research doc cites "GDD §10" for art direction; art direction is §12 in GDD v0.2. Doc fix needed (not changed here).
8. Speed labels: GDD §3 says 1x/3x/10x; "speed per step" in §11 is interpreted as editable presets.
9. Web build: quit hidden, window mode options reduced.
10. Minimum text sizes need a check with the ui-programmer against the pixel-snapped font rendering.
