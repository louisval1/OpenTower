extends GdUnitTestSuite
## Glossy M5 room art: variant mapping, file existence, cinema/escalator whole-footprint art, escalator frame
## selection, sky lobby tile/endcap selection and glow mask resolution.
## Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"
const CATALOG_PATH := "res://assets/data/facilities.json"
const COUNTS := {"bistro": 7, "boutique": 7, "event_hall": 2, "cinema": 2, "clinic": 2, "car_park": 2, "recycling_plant": 2, "escalator": 3}


func _rv() -> RoomVariants:
	return RoomVariants.load_from_file(VARIANTS_PATH)


func test_counts_and_paths() -> void:
	var rv: RoomVariants = _rv()
	for id: String in COUNTS:
		assert_int(rv.count(id)).override_failure_message(id).is_equal(int(COUNTS[id]))
	assert_str(rv.sprite_path("bistro", 2, 1280)).is_equal("res://assets/sprites/glossy/rooms/env_bistro_l3p3_1280.png")
	assert_str(rv.sprite_path("event_hall", 1, 1536)).is_equal("res://assets/sprites/glossy/rooms/env_eventhall_l3p2_1536.png")
	assert_str(rv.sprite_path("car_park", 0, 896)).is_equal("res://assets/sprites/glossy/rooms/env_carpark_l3p1_896.png")
	assert_str(rv.sprite_path("recycling_plant", 1, 1536)).is_equal("res://assets/sprites/glossy/rooms/env_recycling_l3p2_1536.png")


func test_two_floor_art_uses_size_suffix() -> void:
	var rv: RoomVariants = _rv()
	assert_str(rv.sprite_path("cinema", 1, 1920)).is_equal("res://assets/sprites/glossy/rooms/env_cinema_l3p2_1920x512.png")
	assert_str(rv.sprite_path("escalator", 0, 384)).is_equal("res://assets/sprites/glossy/rooms/env_escalator_main_384x512.png")
	assert_bool(rv.is_whole_footprint("cinema")).is_true()
	assert_bool(rv.is_whole_footprint("escalator")).is_true()
	assert_bool(rv.is_whole_footprint("bistro")).is_false()
	assert_bool(rv.is_whole_footprint("stairs")).is_false()


func test_all_files_exist_at_catalog_width() -> void:
	var rv: RoomVariants = _rv()
	var cat: FacilityCatalog = FacilityCatalog.load_from_file(CATALOG_PATH)
	for id: String in COUNTS:
		var w: int = cat.get_def(id).width * TowerGrid.CELL_W
		for v: int in rv.count(id):
			var path: String = rv.sprite_path(id, v, w)
			assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()
			var mask: String = GlowLayer.mask_path(rv, id, v, w)
			assert_str(mask).is_equal(path.get_basename() + "_glow.png")
			assert_bool(FileAccess.file_exists(mask)).override_failure_message(mask).is_true()


func test_whole_footprint_image_size_matches_footprint() -> void:
	var rv: RoomVariants = _rv()
	var cat: FacilityCatalog = FacilityCatalog.load_from_file(CATALOG_PATH)
	for id: String in ["cinema", "escalator"]:
		var def: FacilityDef = cat.get_def(id)
		var img := Image.load_from_file(rv.sprite_path(id, 0, def.width * TowerGrid.CELL_W))
		assert_int(img.get_width()).is_equal(def.width * TowerGrid.CELL_W)
		assert_int(img.get_height()).is_equal(def.floors_tall * TowerGrid.FLOOR_H)


func test_escalator_frame_selection() -> void:
	assert_int(RoomVariants.anim_frame(0.0, 6.0, 4)).is_equal(0)
	assert_int(RoomVariants.anim_frame(0.17, 6.0, 4)).is_equal(1)
	assert_int(RoomVariants.anim_frame(0.34, 6.0, 4)).is_equal(2)
	assert_int(RoomVariants.anim_frame(0.5, 6.0, 4)).is_equal(3)
	assert_int(RoomVariants.anim_frame(4.0 / 6.0, 6.0, 4)).is_equal(0)  # loops
	assert_int(RoomVariants.anim_frame(100.0, 6.0, 0)).is_equal(0)
	assert_int(RoomVariants.anim_frame(100.0, 0.0, 4)).is_equal(0)
	assert_int(RoomVariants.anim_frame(-0.1, 6.0, 4)).is_between(0, 3)


func test_escalator_frame_files() -> void:
	var rv: RoomVariants = _rv()
	assert_int(rv.anim_frame_count("escalator")).is_equal(4)
	assert_float(rv.anim_fps("escalator")).is_equal(6.0)
	assert_str(rv.anim_frame_path("escalator", 2)).is_equal("res://assets/sprites/glossy/rooms/env_escalator_step_03_384x512.png")
	assert_str(rv.anim_frame_path("escalator", 4)).is_equal("")
	assert_int(rv.anim_frame_count("bistro")).is_equal(0)
	for i: int in 4:
		assert_bool(FileAccess.file_exists(rv.anim_frame_path("escalator", i))).is_true()


func test_sky_lobby_art_files_and_paths() -> void:
	var rv: RoomVariants = _rv()
	assert_int(rv.sky_variant_count()).is_equal(2)
	assert_int(rv.sky_tile_cells()).is_equal(8)
	assert_int(rv.sky_endcap_cells()).is_equal(2)
	assert_str(rv.sky_tile_path(1)).is_equal("res://assets/sprites/glossy/rooms/env_skylobby_tile_t2_512.png")
	assert_str(rv.sky_endcap_path(0)).is_equal("res://assets/sprites/glossy/rooms/env_skylobby_endcap_t1_128.png")
	assert_str(rv.sky_tile_path(2)).is_equal("")
	for v: int in 2:
		for path: String in [rv.sky_tile_path(v), rv.sky_endcap_path(v)]:
			assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()
			var mask: String = path.get_basename() + "_glow.png"
			assert_bool(FileAccess.file_exists(mask)).override_failure_message(mask).is_true()


func test_sky_variant_is_deterministic_and_in_range() -> void:
	var seen := {}
	for x: int in range(0, 40):
		var v: int = RoomVariants.sky_variant(15, x, 2)
		assert_int(v).is_between(0, 1)
		assert_int(RoomVariants.sky_variant(15, x, 2)).is_equal(v)
		seen[v] = true
	assert_int(seen.size()).is_equal(2)  # both appear across runs
	assert_int(RoomVariants.sky_variant(15, 3, 1)).is_equal(0)
	assert_int(RoomVariants.sky_variant(15, 3, 0)).is_equal(0)


func test_sky_segments_cover_run_exactly() -> void:
	var segs: Array[Dictionary] = RoomVariants.sky_segments(30, 90, 8, 2)  # 60 cells
	assert_str(segs[0]["kind"]).is_equal("endcap_l")
	assert_int(segs[0]["x"]).is_equal(30)
	assert_int(segs[0]["n"]).is_equal(2)
	assert_str(segs[segs.size() - 1]["kind"]).is_equal("endcap_r")
	assert_int(segs[segs.size() - 1]["x"]).is_equal(88)
	var cursor: int = 30
	var tiles: int = 0
	for s: Dictionary in segs:
		assert_int(s["x"]).is_equal(cursor)  # contiguous, no gap or overlap
		cursor += int(s["n"])
		if s["kind"] == "tile":
			tiles += 1
			assert_int(s["n"]).is_less_equal(8)
	assert_int(cursor).is_equal(90)
	assert_int(tiles).is_equal(7)  # 56 cells = seven full tiles


func test_sky_segments_short_and_empty_runs() -> void:
	assert_int(RoomVariants.sky_segments(5, 5, 8, 2).size()).is_equal(0)
	var short: Array[Dictionary] = RoomVariants.sky_segments(5, 8, 8, 2)  # 3 cells: no room for two caps
	assert_int(short.size()).is_equal(1)
	assert_str(short[0]["kind"]).is_equal("tile")
	assert_int(short[0]["n"]).is_equal(3)
	var nocap: Array[Dictionary] = RoomVariants.sky_segments(0, 16, 8, 0)
	assert_int(nocap.size()).is_equal(2)
	assert_str(nocap[0]["kind"]).is_equal("tile")


func test_pick_avoids_adjacent_floors_bistro() -> void:
	var m: TowerModel = TowerFixtures.make_tower(6)
	m.variants = _rv()
	m.funds = 100000000
	for f: int in range(1, 6):
		m.place("bistro", Vector2i(TowerFixtures.LOBBY_X, f))
	var last: int = -1
	for f: int in range(1, 6):
		var p: TowerModel.Placement = m.placement_at(Vector2i(TowerFixtures.LOBBY_X, f))
		if p == null:
			continue
		assert_bool(p.variant != last).is_true()
		last = p.variant
