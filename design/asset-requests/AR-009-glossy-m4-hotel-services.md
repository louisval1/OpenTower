# AR-009: Glossy 3D M4 art (hotel rooms, cleaning crew, security post, service lift, staff people)

- **Status:** in progress
- **Intended use:** Milestone 4 facilities from GDD section 3 tier II, in the Glossy 3D style (design/art-bible.md). Same rules as AR-005: interior cutaway only, straight-on orthographic, 64 px/m, key light upper left, calm wall ramps, wood floor #B88A5A, slab #3B4250, one flattened fully opaque PNG per variant at exact slot size, 110 px walking band kept clear, 10-15 props per room with one story prop, no text, no people, no crimson or royal blue walls.
- **Dimensions** (slot width x 256 px, 1 cell = 64 px): hotel single 4 cells = 256; hotel double 6 = 384; penthouse 10 = 640; cleaning crew 14 = 896; security post 14 = 896. Service lift reuses the 256 px shaft slot.
- **File format:** .png (sRGB)
- **Deliver to:** `assets/sprites/glossy/rooms/` (rooms), `assets/sprites/glossy/lift/` (service lift), `assets/sprites/glossy/people/` (staff), icons `assets/sprites/glossy/ui/`
- **Naming:** rooms `env_<room>_<id>_<w>.png`; dirty overlay is a full flattened second image `env_<room>_<id>_dirty_<w>.png`; icons `ui_btn_build_<name>_<state>_64.png` with state normal | hover | disabled.
- **Variants:**
  - **Hotel single (3):** l1p1 | l1p2 | l1p3. Compact bed, desk, small window; hospitality palette (warm cream, sage, soft plum walls, calm). Story props: luggage trolley, brass desk bell, orchid.
  - **Hotel double (3):** l2p1 | l2p2 | l2p3. Larger bed, sofa corner, bathroom door; different wall hue and layout each. Story props: champagne bucket, framed city print, grand piano miniature.
  - **Penthouse (2):** l3p1 | l3p2. Panoramic window wall, lounge, bar, plants. Story props: telescope, sculpture. Richest props.
  - **Dirty state (8 files):** for every hotel variant above a second flattened image with the same room unmade and messy (rumpled bed, towels on floor, glasses, open luggage), same walls and layout so the engine can swap it in.
  - **Cleaning crew (2):** `env_cleaning_l1p1_896.png`, `l1p2`. Janitor depot: mops and buckets, linen shelves, folded towels, laundry cart, soap and spray rows, a story prop (brass bell on a hotel cart).
  - **Security post (2):** `env_security_l1p1_896.png`, `l1p2`. Monitor wall of CCTV screens, desk, lockers, first-aid cabinet, key rack, a story prop (brass patrol clock). Use steel blue-grey, never red or blue-saturated.
  - **Service lift (lift folder):** same layout as AR-007 but staff style (brushed steel, brass trim, no passenger silhouettes): `env_servicelift_shaft_256x256.png`, `env_servicelift_door_closed_256x256.png`, `env_servicelift_door_open_01..04_256x256.png`, `env_servicelift_cab_empty_224x160.png`, `env_servicelift_cab_cart_224x160.png` (a linen cart inside).
  - **Staff people** (people folder, same 96x128, 8 frames: stand, sit, walk1-4, stand-slump, sit-slump, as AR-006): `char_staff_cleaner1/2_sheet_96x128.png` (apron, cart-less), `char_staff_guard1/2_sheet_96x128.png` (cap, belt, calm blue-grey uniform), `char_guest_luggage1/2_sheet_96x128.png` (hotel guest rolling a small suitcase). Mix skin tone and hair independently.
  - **Build icons (18 files):** hotel_single, hotel_double, penthouse, cleaning, security, servicelift, each normal/hover/disabled. Literal and recognisable: a hotel bed with a bell, a double bed, a crown over a skyline window, a mop and bucket, a security monitor with shield, a lift door with a cart. Same rounded tile style as AR-005 (4 px margin, one specular, soft shadow lower right).
- **Notes:** Generate one variant first, look at it, then continue. Verify sizes and opacity before reporting. Report which files exist.
