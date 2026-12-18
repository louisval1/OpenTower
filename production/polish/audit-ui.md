# UI Audit: neutral charcoal/brass look (2026-12-18)

Scope: HUD, top bar, build bar, inspectors, reports, menus, toasts, attention log, lift editor. Method: read `ui-glossy3d-alignment.md` (the decided look), scanned `src/ui`, viewed screenshots in `/mnt/project-files/ui-godot/` and `production/qa/evidence/`. Screens are 1280x720 or 1024x600/768 captures. Nothing was launched, so hover/pressed findings come from code and specs, not live observation.

Evidence caveat: `m3-lift-editor-cloud-capture.png` (the only lift editor shot) is PRE-theme (flat dark grey, orange title, default checkboxes/spinboxes). The code now uses `HUD_WINDOW`, but there is no retained post-theme screenshot of the lift editor, so its current look is unverified.

## Ranked weakest screens/panels

1. **Lift editor** (`src/ui/lift_editor.gd`). Evidence is stale and pre-theme. It is built from stock SpinBox, CheckBox grid (4 cols x 26 floors) and OptionButton. Only the Close button gets the brass variation. The cream-plate content-well rule is not applied. The 300 px fixed width with a 26-floor checkbox grid is cramped. Touch mode sets 48 px height on controls, but stock SpinBox arrows stay tiny. Message colours (`#E9E1D3`, `#D9534F`) are hardcoded and carry no glyph (colour-only error).
2. **Top bar (touch widths)**. At 1024 the bar drops the Tier plate and funds/pop plates, and the Tower/Finance report buttons become "T" and "F". Those letters are cryptic and unlabelled. The tier meter is a near-empty 36x3 px slot that reads as a dead pill (`hud.gd:1643`).
3. **Reports (Tower and Finance)**. The cream body is a wall of plain serif text. Requirement lines use ASCII markers: "[NO]", "[OK]", "> [NO] Population 72 / 250" in raw red/green. That breaks the shaped-jewel rule (`hud_format.gd:344`). There are no stat tubes or icons. Population by role has no visual weight. The finance bar chart is orange/navy, off-palette. Orange (Q1 bar) reads as warning without meaning. The reports float over the tower and cover the top bar's context.
4. **Toasts**. The quarter-settled toast is a cream box with no brass rim weight or jewel badge, and it is a text list. The "Power cut!" toast uses the large display serif for a danger message, with no red badge or hazard cue. Spec: cream plaque, shaped jewel badge, one at a time. Alert and info toasts look identical.
5. **Attention log (left dock)**. Rows use text markers ("[!] URGENT"), not shaped icon discs on cream rows. The panel is a big empty charcoal box with 2 small buttons. Jump/Hire buttons are about 28 px tall on the tablet capture (below 48 px). The panel overlaps the tool strip area and the tower.
6. **Main menu**. Off-neutral: bright orange-gold Continue and a saturated burgundy Quit fill (spec: Quit is a secondary with a labelled glyph, not a coloured fill). The pink/orange skyline competes with panels. Bottom links "Credits" and "Licences and third-party notices" are bare text with no hover frame and are tiny touch targets. Title is good.
7. **Build bar**. Strongest screen. Issues: the hint strip is an empty cream bar most of the time (looks like an unfilled text field, `ui-hud-neutral-tower.png`). The Visitors tab renders its icon blank when locked. The Hotel/Services tabs show "(Tier II)" text in one build and a lock badge in another. At 1024x600 the open tray plus top bar leave about 30% of the screen for the tower. Tab hint numbers (1..7) are noise on touch.
8. **Facility inspector**. Good layout. Weak points: "Not evaluated yet" with an empty ring has no guidance. The Low/Normal/High buttons use "-", "=", "+" as glyphs. "* Normal =" is a plain ASCII star. Close "X" is a letter, not a glyph. Inspector at 1024x600 overlaps the floor ruler (clipped "G -" visible at the panel edge) and the minimap pill.
9. **Floor ruler / minimap pill**. Dense, small text (about 11-12 px ticks), "-" tick marks look like dashes rather than engraved ticks. The MINIMAP pill is sparse; the whole pill at touch scale is fine, but the label has no icon.
10. **Lift overlay world labels**. Queue text is `#FFE9A8` on a plate of alpha 0.85 at base 10 px (min 9 px, `lift_view.gd:62-67`). Colour contrast is fine on the plate, but size at default zoom is the problem on a 7-inch tablet. This is the known low-contrast/legibility item.

## Inconsistencies versus the neutral look

- Hardcoded Color literals: 120 across 18 UI files; `build_card.gd` (12), `menu_backdrop.gd` (15), `theme_builder.gd` (26, expected). Some are outside tokens (`lift_editor.gd` MSG_OK/MSG_BAD, finance graph orange, lift_view `CAR_FILL #4C8DB5`, `#E8D44D`, `#E8893A`).
- ASCII status glyphs ("[OK]", "[NO]", "[!]", "[X]", "[+]", "[...]") in `hud_format.gd` contradict section 6 (distinct shaped jewels, glyph not text).
- Mixed typography: serif display for toast headline and report titles, humanist sans in lists, plain default font in the lift editor.
- Elevation inconsistency: the report window has a heavy gold rim; the toast has a thin one; the attention panel has no sheen.
- Placeholder: `glyph_icon.gd` is flagged "placeholder until the art pipeline supplies the real icon set" and drives menu and tool-strip icons (the tool column icons are small, grey, and low-detail). `landmark_ceremony.gd` wording is placeholder and plain Control theming. `menu_backdrop.gd` is static placeholder art. Empty hint strip and empty tier meter at start.

## Contrast / legibility

- Lift queue text (see 10).
- Locked tab labels (greyed "Tier II" text on charcoal-lo) look under 4.5:1 in captures. Needs an eyedropper check with `ThemeTokens.contrast`.
- Build-bar footer key hints ("Click place / Right-click cancel / Shift+1-9 tabs") are about 10 px grey on cream. Also irrelevant on touch.
- Red "[NO]" on cream (`#D9534F` on `#F4EFE6`) is about 3.4:1, which fails 4.5:1 for body text; red text on cream should use a darker red.
- Inactive tab text at 70% on charcoal-lo is borderline.

## Touch targets (spec 48 px)

- Pass: top bar buttons, tool strip, tabs, build cards, close X in inspector (code uses 48 px minimums via `LayoutMetrics`).
- Fail or unverified: attention Jump/Hire buttons, Low/Normal/High (about 40 px), main menu footer links, lift editor SpinBox arrows and CheckBox glyphs (row height 48 but the tick target is the small glyph, not the row), report "<" ">" pagers (about 32 px), inspector detail rows, floor ruler ticks (hit area OK, labels small).

## Missing hover / pressed / focus states

- Verified present only by code for build tabs/cards and `PlateButton`. No evidence image shows a hover, pressed, or keyboard-focus ring (spec: cream + brass double ring). Needs one retained capture per state.
- Likely gaps: lift editor SpinBox/CheckBox/OptionButton, report pager arrows, minimap pill, main menu footer links, toast Dismiss, close X.

## Top fixes (max 8)

1. **Lift editor reskin + fresh evidence (medium).** Theme SpinBox/CheckBox/OptionButton, cream content wells, 48 px tick rows, icon+text message, retained 1024x600 screenshot.
2. **Replace ASCII markers with shaped jewel glyphs and darker-red-on-cream text (medium).** Reports, attention rows, events log; add a grayscale/colour-blind pass.
3. **Toast redesign (small).** Cream plaque, brass rim, shape badge (octagon for alert, circle for info), alert stays; sans body not display serif.
4. **Touch top bar labels (small).** Replace "T"/"F" with icon + short label ("Tower", "Money") or an icon disc and tooltip; make the tier meter either filled or hidden when empty.
5. **Attention log rework (medium).** Cream rows with shaped icon discs, 48 px action buttons, collapse to a badge by default on tablet; fix the empty-panel look.
6. **Lift overlay queue legibility (small).** Raise the minimum font to about 12-13 px screen-space at any zoom, scale plate with zoom, add a brass keyline.
7. **State-capture sweep (medium).** Retain hover/pressed/focus screenshots for buttons, tabs, cards, inputs. Fix gaps found (sweep covers touch targets under 48 px: report pagers, Low/Normal/High, menu footer links).
8. **Menu and backdrop neutralisation plus real icon set (large).** Quit as secondary with glyph, tone down backdrop saturation, replace `glyph_icon.gd` placeholders with the brass-rimmed glossy utility icons, theme the footer links.
