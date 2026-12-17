extends GdUnitTestSuite
## RoomVariants and Placement.variant: deterministic, avoids the floors directly above/below.
## Implements design/art-bible.md section 7. Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"


func _variants() -> RoomVariants:
	return RoomVariants.load_from_file(VARIANTS_PATH)


func _tower() -> TowerModel:
	var m: TowerModel = TowerFixtures.make_tower(6)
	m.variants = _variants()
	return m


func test_pick_is_deterministic() -> void:
	var a: int = RoomVariants.pick("office", Vector2i(12, 3), 6, [])
	var b: int = RoomVariants.pick("office", Vector2i(12, 3), 6, [])
	assert_int(a).is_equal(b)
	assert_int(a).is_between(0, 5)


func test_pick_skips_avoided_variants() -> void:
	for x: int in 20:
		var v: int = RoomVariants.pick("office", Vector2i(x, 2), 3, [0, 1])
		assert_int(v).is_equal(2)


func test_pick_single_or_no_variant_is_zero() -> void:
	assert_int(RoomVariants.pick("stairs", Vector2i(5, 1), 1, [])).is_equal(0)
	assert_int(RoomVariants.pick("kiosk", Vector2i(5, 1), 0, [])).is_equal(0)


func test_pick_falls_back_when_all_avoided() -> void:
	var v: int = RoomVariants.pick("office", Vector2i(1, 1), 2, [0, 1])
	assert_int(v).is_between(0, 1)


func test_json_lists_sprite_paths_with_width() -> void:
	var rv: RoomVariants = _variants()
	assert_int(rv.count("office")).is_equal(6)
	assert_str(rv.sprite_path("office", 0, 9 * TowerGrid.CELL_W)).is_equal(
			"res://assets/sprites/glossy/rooms/env_office_l1p1_576.png")
	assert_str(rv.sprite_path("office", 99, 576)).is_equal("")
	assert_str(rv.sprite_path("nope", 0, 576)).is_equal("")
	assert_int(int(rv.tile_info("lobby")["width_px"])).is_equal(768)


func test_same_placements_get_same_variants_in_two_models() -> void:
	var m1: TowerModel = _tower()
	var m2: TowerModel = _tower()
	for f: int in range(1, 7):
		m1.place("office", Vector2i(TowerFixtures.LOBBY_X, f))
		m2.place("office", Vector2i(TowerFixtures.LOBBY_X, f))
	for f: int in range(1, 7):
		assert_int(m1.placement_at(Vector2i(TowerFixtures.LOBBY_X, f)).variant).is_equal(
				m2.placement_at(Vector2i(TowerFixtures.LOBBY_X, f)).variant)


func test_stacked_offices_differ_from_neighbour_floors() -> void:
	var m: TowerModel = _tower()
	var x: int = TowerFixtures.LOBBY_X
	for f: int in range(1, 7):
		m.place("office", Vector2i(x, f))
	for f: int in range(1, 6):
		var lower: TowerModel.Placement = m.placement_at(Vector2i(x, f))
		var upper: TowerModel.Placement = m.placement_at(Vector2i(x, f + 1))
		assert_int(lower.variant).is_not_equal(upper.variant)


func test_placement_between_two_rooms_avoids_both() -> void:
	var m: TowerModel = _tower()
	var x: int = TowerFixtures.LOBBY_X
	m.place("office", Vector2i(x, 1))
	m.place("office", Vector2i(x, 3))
	m.place("office", Vector2i(x, 2))
	var mid: int = m.placement_at(Vector2i(x, 2)).variant
	assert_int(mid).is_not_equal(m.placement_at(Vector2i(x, 1)).variant)
	assert_int(mid).is_not_equal(m.placement_at(Vector2i(x, 3)).variant)


func test_facility_without_variants_gets_zero() -> void:
	var m: TowerModel = _tower()
	m.place("kiosk", Vector2i(TowerFixtures.LOBBY_X, 1))
	assert_int(m.placement_at(Vector2i(TowerFixtures.LOBBY_X, 1)).variant).is_equal(0)


func test_default_model_without_variants_gets_zero() -> void:
	var m: TowerModel = TowerFixtures.make_tower(2)
	m.place("office", Vector2i(TowerFixtures.LOBBY_X, 1))
	assert_int(m.placement_at(Vector2i(TowerFixtures.LOBBY_X, 1)).variant).is_equal(0)
