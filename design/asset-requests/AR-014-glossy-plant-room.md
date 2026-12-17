# AR-014: Glossy 3D Plant Room (tier III services)

- **Status:** delivered
- **Delivery 2026-12-17:** Added warm grey l3p2 with central twin boilers and both glow masks. Kept accepted l3p1 unchanged. Checked 1280 x 256 opaque PNGs and night composites. Mask peaks are 191 and 189 out of 255. Used AR-005 warm grey #C5C0B9 with custom plant-room anchors.
- **Intended use:** facility `plant_room` (Plant Room, 20 cells x 1 floor, services tab, tier III): building mechanical room with boilers, pipes and a control panel. Glossy 3D style (design/art-bible.md), same rules as AR-005 and AR-013: interior cutaway, straight-on orthographic, 64 px/m, key light upper left, fully opaque PNG at exact slot size, 110 px walking band clear, no text, no people.
- **Icons (first, 3 files):** `assets/sprites/glossy/ui/ui_btn_build_plant_room_<normal|hover|disabled>_64.png`: a brass boiler with a pressure gauge, same rounded tile style as AR-005.
- **Room variants (2):** `assets/sprites/glossy/rooms/env_plant_room_l3p1_1280.png`, `env_plant_room_l3p2_1280.png` (1280 x 256). Polished brass and steel boilers, copper pipework, a control panel with blank dials, valves, a ventilation duct. Distinct wall hue each (slate green, warm grey).
- **Glow masks (2):** `env_plant_room_<id>_1280_glow.png`, additive on black, lit areas only (gauges, indicator lamps, ceiling lights), peak ~75%.
- **Deliver to:** `assets/sprites/glossy/ui/` and `assets/sprites/glossy/rooms/` on branch `codex/glossy-plant`. Push the icons first and report, then the rooms and masks.
