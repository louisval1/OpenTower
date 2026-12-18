extends GdUnitTestSuite
## People audit fixes 4 and 7: chairless rooms get stand-and-stroll spots (data-driven), tablet camera insets,
## and a stress overlay that grows at low zoom. Source: production/polish/audit-people.md.

const STAND_IDS: Array[String] = ["clinic", "security_post", "plant_room", "recycling_plant", "cinema"]
const SPRITE_DIR := "res://assets/sprites/glossy/rooms/"


func _variants() -> RoomVariants:
	return RoomVariants.load_from_file("res://assets/data/room_variants.json")


func test_every_statue_room_variant_lists_spots_inside_its_sprite() -> void:
	var rv := _variants()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/room_variants.json"))
	for id in STAND_IDS:
		var names: Array = (raw["variants"] as Dictionary)[id]
		for v in names.size():
			var spots := rv.stand_spots(id, v)
			assert_bool(spots.size() >= 3).is_true()
			var w := _sprite_width(id, v)
			for x in spots:
				assert_bool(x > 0.0 and x < float(w)).is_true()


func _sprite_width(id: String, v: int) -> int:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/room_variants.json"))
	var base: String = (raw["variants"] as Dictionary)[id][v]
	var dir := DirAccess.open(SPRITE_DIR)
	for f in dir.get_files():
		if f.begins_with(base + "_") and f.ends_with(".png"):
			var tail := f.trim_prefix(base + "_").trim_suffix(".png")
			return int(tail.split("x")[0])
	return 0


func test_stand_plan_is_deterministic_and_on_spots_when_still() -> void:
	var spots := PackedFloat32Array([100.0, 400.0, 800.0])
	var a := RoomVariants.stand_plan(7, 600.0, spots, 40.0, 0.2)
	var b := RoomVariants.stand_plan(7, 600.0, spots, 40.0, 0.2)
	assert_dict(a).is_equal(b)
	var still := 0
	for m in range(0, 2000, 3):
		var p := RoomVariants.stand_plan(7, float(m), spots, 40.0, 0.2)
		if not bool(p["moving"]):
			still += 1
			assert_bool(spots.has(float(p["x"]))).is_true()
		else:
			assert_bool(float(p["x"]) >= 100.0 and float(p["x"]) <= 800.0).is_true()
	assert_bool(still > 400).is_true()


func test_stand_plan_actually_moves_between_spots() -> void:
	var spots := PackedFloat32Array([100.0, 400.0, 800.0])
	var seen_moving := false
	for m in range(0, 4000, 2):
		if bool(RoomVariants.stand_plan(3, float(m), spots, 40.0, 0.2)["moving"]):
			seen_moving = true
	assert_bool(seen_moving).is_true()


func test_stand_plan_empty_spots() -> void:
	assert_bool(bool(RoomVariants.stand_plan(1, 5.0, PackedFloat32Array(), 40.0, 0.2)["moving"])).is_false()


func test_inset_shift_centres_in_free_area() -> void:
	var s := CameraRig.inset_shift(Vector4(0, 0, 60, 300), 0.5)
	assert_float(s.x).is_equal(-60.0)
	assert_float(s.y).is_equal(-300.0)
	assert_vector(CameraRig.inset_shift(Vector4.ZERO, 1.0)).is_equal(Vector2.ZERO)


func test_overlay_scale_grows_at_low_zoom() -> void:
	assert_float(PeopleView.overlay_scale(1.0)).is_equal(1.0)
	assert_float(PeopleView.overlay_scale(0.5)).is_greater(1.2)
	assert_float(PeopleView.overlay_scale(0.01)).is_equal(PeopleView.OVERLAY_MAX_SCALE)
