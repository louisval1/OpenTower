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
	assert_int(rv.count("office")).is_equal(14)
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


func test_seat_anchors_listed_sorted_and_in_room() -> void:
	var rv: RoomVariants = _variants()
	for v: int in rv.count("office"):
		var a: PackedFloat32Array = rv.seat_anchors("office", v)
		assert_int(a.size()).is_between(1, 6)
		for i: int in a.size():
			assert_float(a[i]).is_between(0.0, 576.0)
			if i > 0:
				assert_float(a[i]).is_greater_equal(a[i - 1])
	assert_int(rv.seat_anchors("office", 99).size()).is_equal(0)
	assert_int(rv.seat_anchors("snack_bar", 99).size()).is_equal(0)
	assert_int(rv.seat_anchors("apartment", 99).size()).is_equal(0)
	# Home rooms: anchors exist and stay inside the room.
	for id: String in ["apartment", "condo", "hotel_single", "hotel_double"]:
		for v: int in rv.count(id):
			for x: float in rv.seat_anchors(id, v):
				assert_float(x).is_between(0.0, 896.0)


func test_food_room_seat_tables_well_formed() -> void:
	var rv: RoomVariants = _variants()
	var rooms: Dictionary = {"snack_bar": [8, 768.0], "bistro": [7, 1280.0]}
	for id: String in rooms:
		assert_int(rv.count(id)).is_equal(int((rooms[id] as Array)[0]))
		for v: int in rv.count(id):
			var a: PackedFloat32Array = rv.seat_anchors(id, v)
			var f: PackedInt32Array = rv.seat_facings(id, v)
			assert_int(a.size()).is_between(0, 8)  # 0: wave 3 snack bar l3p2 has no seats
			assert_int(f.size()).is_equal(a.size())
			for i: int in a.size():
				assert_float(a[i]).is_between(0.0, float((rooms[id] as Array)[1]))
				assert_int(absi(f[i])).is_equal(1)
				if i > 0:
					assert_float(a[i]).is_greater_equal(a[i - 1])


func test_every_listed_facing_matches_its_anchors_and_offices_have_none() -> void:
	var rv: RoomVariants = _variants()
	for id: String in ["office", "snack_bar", "bistro"]:
		for v: int in rv.count(id):
			var n: int = rv.seat_facings(id, v).size()
			assert_bool(n == 0 or n == rv.seat_anchors(id, v).size()).is_true()
	assert_int(rv.seat_facings("office", 0).size()).is_equal(0)
	assert_int(rv.seat_facings("snack_bar", 99).size()).is_equal(0)


func test_seat_facing_lookup_helpers() -> void:
	var f := PackedInt32Array([1, -1, 1])
	assert_bool(RoomVariants.seat_faces_left(f, 0)).is_false()
	assert_bool(RoomVariants.seat_faces_left(f, 1)).is_true()
	assert_bool(RoomVariants.seat_faces_left(f, 3)).is_false()
	assert_bool(RoomVariants.seat_faces_left(f, -1)).is_false()
	assert_bool(RoomVariants.has_seat_facing(f, 2)).is_true()
	assert_bool(RoomVariants.has_seat_facing(f, 3)).is_false()
	assert_bool(RoomVariants.has_seat_facing(PackedInt32Array(), 0)).is_false()
	var rv: RoomVariants = _variants()
	var facings: PackedInt32Array = rv.seat_facings("snack_bar", 0)
	assert_bool(RoomVariants.seat_faces_left(facings, 1)).is_true()
	assert_bool(RoomVariants.seat_faces_left(facings, 0)).is_false()


func test_seat_x_snaps_deterministically_within_room() -> void:
	var anchors := PackedFloat32Array([64.0, 320.0, 576.0])
	for uid: int in 40:
		var a: float = RoomVariants.seat_x(12.3, 10, 9, anchors, uid)
		assert_float(a).is_equal(RoomVariants.seat_x(12.3, 10, 9, anchors, uid))
		assert_float(a).is_between(10.0, 19.0)
		assert_bool([11.0, 15.0, 19.0].has(a)).is_true()


func test_seat_x_without_anchors_is_unchanged() -> void:
	assert_float(RoomVariants.seat_x(12.3, 10, 9, PackedFloat32Array(), 7)).is_equal(12.3)
	assert_int(_variants().seat_anchors("office", 0).size()).is_greater(0)


func test_seat_index_gives_distinct_chairs_up_to_anchor_count() -> void:
	for puid: int in [1, 7, 42, 1000]:
		for n: int in [1, 2, 3, 5]:
			var seen: Dictionary = {}
			for rank: int in n:
				var i: int = RoomVariants.seat_index(rank, puid, n)
				assert_int(i).is_between(0, n - 1)
				seen[i] = true
			assert_int(seen.size()).is_equal(n)
			assert_int(RoomVariants.seat_index(n, puid, n)).is_equal(RoomVariants.seat_index(0, puid, n))
	assert_int(RoomVariants.seat_index(3, 5, 0)).is_equal(0)


func test_seat_x_at_maps_anchor_into_room() -> void:
	var anchors := PackedFloat32Array([64.0, 320.0, 576.0])
	assert_float(RoomVariants.seat_x_at(10, 9, anchors, 1)).is_equal(15.0)
	assert_float(RoomVariants.seat_x_at(10, 9, anchors, 4)).is_equal(15.0)
