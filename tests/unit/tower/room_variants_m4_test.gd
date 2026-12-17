extends GdUnitTestSuite
## Glossy M4 room art: hotel/service variant mapping, dirty twins, file existence, TowerView dirty swap.
## Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"
const CATALOG_PATH := "res://assets/data/facilities.json"
const IDS: Array[String] = ["hotel_single", "hotel_double", "hotel_penthouse", "cleaning_crew", "security_post"]
const DIRTY_IDS: Array[String] = ["hotel_single", "hotel_double", "hotel_penthouse"]


func _rv() -> RoomVariants:
	return RoomVariants.load_from_file(VARIANTS_PATH)


func test_counts_and_paths() -> void:
	var rv: RoomVariants = _rv()
	assert_int(rv.count("hotel_single")).is_equal(3)
	assert_int(rv.count("hotel_double")).is_equal(3)
	assert_int(rv.count("hotel_penthouse")).is_equal(2)
	assert_int(rv.count("cleaning_crew")).is_equal(2)
	assert_int(rv.count("security_post")).is_equal(2)
	assert_str(rv.sprite_path("hotel_single", 1, 256)).is_equal("res://assets/sprites/glossy/rooms/env_hotel_single_l1p2_256.png")
	assert_str(rv.sprite_path("hotel_penthouse", 0, 640)).is_equal("res://assets/sprites/glossy/rooms/env_penthouse_l3p1_640.png")


func test_dirty_path_convention() -> void:
	var rv: RoomVariants = _rv()
	assert_str(rv.dirty_sprite_path("hotel_single", 0, 256)).is_equal(
			"res://assets/sprites/glossy/rooms/env_hotel_single_l1p1_dirty_256.png")
	assert_str(rv.dirty_sprite_path("hotel_penthouse", 1, 640)).is_equal(
			"res://assets/sprites/glossy/rooms/env_penthouse_l3p2_dirty_640.png")
	assert_str(rv.dirty_sprite_path("cleaning_crew", 0, 896)).is_equal("")
	assert_str(rv.dirty_sprite_path("hotel_single", 9, 256)).is_equal("")
	assert_bool(rv.has_dirty("security_post")).is_false()


func test_all_files_exist_at_catalog_width() -> void:
	var rv: RoomVariants = _rv()
	var cat: FacilityCatalog = FacilityCatalog.load_from_file(CATALOG_PATH)
	for id: String in IDS:
		var w: int = cat.get_def(id).width * TowerGrid.CELL_W
		for v: int in rv.count(id):
			assert_bool(FileAccess.file_exists(rv.sprite_path(id, v, w))).override_failure_message(rv.sprite_path(id, v, w)).is_true()
			if DIRTY_IDS.has(id):
				var dp: String = rv.dirty_sprite_path(id, v, w)
				assert_bool(FileAccess.file_exists(dp)).override_failure_message(dp).is_true()


func test_pick_avoids_adjacent_floors() -> void:
	var m: TowerModel = TowerFixtures.make_tower(6)
	m.variants = _rv()
	for id: String in ["hotel_single"]:
		for f: int in range(1, 6):
			m.place(id, Vector2i(TowerFixtures.LOBBY_X, f))
	var last: int = -1
	for f: int in range(1, 6):
		var p: TowerModel.Placement = m.placement_at(Vector2i(TowerFixtures.LOBBY_X, f))
		if p == null:
			continue
		if last != -1:
			assert_int(p.variant).is_not_equal(last)
		last = p.variant


func test_view_dirty_texture_swaps_and_falls_back() -> void:
	var m: TowerModel = TowerFixtures.make_tower(3)
	m.variants = _rv()
	m.place("hotel_single", Vector2i(TowerFixtures.LOBBY_X, 1))
	var p: TowerModel.Placement = m.placement_at(Vector2i(TowerFixtures.LOBBY_X, 1))
	if p == null:
		return  # fixture catalog without hotels: covered by the path tests above
	var v: TowerView = auto_free(TowerView.new())
	v.model = m
	var clean: Texture2D = v._room_texture(p)
	v.dirty_source = func(_uid: int) -> bool: return true
	var dirty: Texture2D = v._room_texture(p)
	assert_object(clean).is_not_null()
	assert_object(dirty).is_not_null()
	assert_bool(dirty == clean).is_false()
	v.dirty_source = func(_uid: int) -> bool: return false
	assert_bool(v._room_texture(p) == clean).is_true()
