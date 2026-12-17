# AR-007: Glossy 3D lift set (shaft, caps, doors, cab, lamps, icon)

- **Status:** requested
- **Intended use:** A lift shaft through the tower: shaft stacked per floor, cab moving inside it, a door on each served floor. Draw order shaft, cab, door. Brushed steel frame, brass door, dots-only lamps, visible shaft interior with a cable, cream and brass cab.
- **Dimensions:** shaft slot 2 m wide = 128 px; floor module 256 px.
- **Grid footprint:** 2 cells wide, 1 floor high per segment
- **Perspective:** straight-on orthographic, 64 px/m, key light upper left
- **Color palette:** steel #8E9DAC with #CFD8E0 highlights; shaft interior #2B303B to #3B4250; brass #C9A24A; cab cream #EDE6D6, cab floor wood #B88A5A; lamp lit #FFE6A8, unlit #6B6F78. No amber, no red.
- **Transparency:** shaft, caps and cab opaque; doors, lamps and overlays alpha. PNG sRGB, no text or numerals.
- **Deliver to:** `assets/sprites/glossy/lift/`; icons `assets/sprites/glossy/ui/`
- **Files (names `env_lift_<part>_<size>.png`):**
  - Shaft segment `env_lift_shaft_128x256.png` (8 px steel frame each side, centred 4 px cable, guide rails; tiles vertically with no seam, floor-beam band y 224-255 repeats) plus `env_lift_shaft_tilecheck_128x768.png` (3 stacked).
  - Caps `env_lift_cap_top_128x128.png` (motor sheave) and `env_lift_cap_pit_128x96.png` (buffer springs); join edges match the segment frame.
  - Doors 128x256 overlay, opening 96 px wide x 140 px high, bottom at y 224: `env_lift_door_closed_128x256.png`, `env_lift_door_open_01_128x256.png` to `_04_` (04 fully open; closing is the reverse).
  - Cab `env_lift_cab_empty_112x160.png` (cutaway, brass handrail, downlight, plain back wall) and passenger overlays `env_lift_cab_pax2_`, `pax4`, `pax6` (flat #4A5163 silhouettes, same size).
  - Lamps: `ui_lift_lamp_strip_0_48x12.png` to `_4_` (five dots, dot N lit); `ui_lift_lamp_call_off_16x32.png`, `_up_`, `_down_`.
  - Icon `ui_btn_build_lift_normal_64.png`, `_hover_`, `_disabled_` (glossy miniature of a brass lift door on a steel-grey rounded tile).
  - Not in this request: sky-lobby variant (later AR).
- **References (original only):** brushed steel, brass fittings, miniature toy elevator. No other game's lifts.
- **Notes:** 28 files. Acceptance: exact sizes; tile check shows no seam; the 5 door frames share one opening rectangle; the 112 px cab fits the 128 px shaft with 8 px frames; cable and rails run behind the cab; no text or numerals.
