extends GdUnitTestSuite
## Schema check for assets/data/room_variants.json: every listed sprite and its night glow mask exists,
## and seat anchors / facings reference real variants with sane values. Story type: Logic (BLOCKING).

const DATA_PATH := "res://assets/data/room_variants.json"
const DIR := "res://assets/sprites/glossy/rooms/"
## Variant groups with no glow mask yet (audit-rooms.md item 7, requested in AR-023). Remove as art lands.
const GLOW_EXEMPT: Array[String] = ["floor"]
const MAX_SEAT_X := 2048.0

var _data: Dictionary
var _files: PackedStringArray


func before_test() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	assert_bool(parsed is Dictionary).is_true()
	_data = parsed as Dictionary
	_files = DirAccess.get_files_at(DIR)


## Sprite files `<base>_<digits>[x<digits>].png` (no glow, no twin suffix).
func _day_files(base: String) -> Array[String]:
	var re := RegEx.new()
	re.compile("^" + base + "_(\\d+)(x\\d+)?\\.png$")
	var out: Array[String] = []
	for f: String in _files:
		if re.search(f) != null:
			out.append(f)
	return out


func _width_of(file: String) -> float:
	var re := RegEx.new()
	re.compile("_(\\d+)(x\\d+)?\\.png$")
	return float(re.search(file).get_string(1))


func test_every_variant_has_day_sprite_and_glow() -> void:
	var problems: Array[String] = []
	var variants: Dictionary = _data.get("variants", {}) as Dictionary
	for id: Variant in variants:
		for base: Variant in variants[id] as Array:
			var days: Array[String] = _day_files(str(base))
			if days.is_empty():
				problems.append("%s: missing sprite %s" % [id, base])
				continue
			if GLOW_EXEMPT.has(str(id)):
				continue
			for f: String in days:
				if not _files.has(f.get_basename() + "_glow.png"):
					problems.append("%s: missing glow for %s" % [id, f])
	assert_array(problems).is_empty()


func test_dirty_twins_exist() -> void:
	var problems: Array[String] = []
	var infix: Dictionary = _data.get("dirty_infix", {}) as Dictionary
	var variants: Dictionary = _data.get("variants", {}) as Dictionary
	for id: Variant in infix:
		if not variants.has(id):
			problems.append("dirty_infix %s has no variants" % id)
			continue
		for base: Variant in variants[id] as Array:
			var found := false
			for f: String in _files:
				if f.begins_with("%s_%s_" % [base, infix[id]]) and f.ends_with(".png"):
					found = true
			if not found:
				problems.append("%s: no dirty twin for %s" % [id, base])
	assert_array(problems).is_empty()


func test_animation_tiles_and_runs_reference_existing_files() -> void:
	var problems: Array[String] = []
	var suffix: Dictionary = _data.get("size_suffix", {}) as Dictionary
	var anim: Dictionary = _data.get("animation", {}) as Dictionary
	for id: Variant in anim:
		for base: Variant in (anim[id] as Dictionary).get("frames", []) as Array:
			if not _files.has("%s_%s.png" % [base, suffix.get(id, "")]):
				problems.append("animation %s frame %s" % [id, base])
	for key: String in ["sky_lobby", "lobby_run"]:
		var d: Dictionary = _data.get(key, {}) as Dictionary
		for base: Variant in d.get("tiles", []) as Array:
			if not _files.has("%s_%d.png" % [base, int(d.get("tile_px", 0))]):
				problems.append("%s tile %s" % [key, base])
		for base: Variant in d.get("endcaps", []) as Array:
			if not _files.has("%s_%d.png" % [base, int(d.get("endcap_px", 0))]):
				problems.append("%s endcap %s" % [key, base])
	var tiles: Dictionary = _data.get("tiles", {}) as Dictionary
	for id: Variant in tiles:
		var t: Dictionary = tiles[id] as Dictionary
		if not _files.has("%s_%d.png" % [t.get("sprite", ""), int(t.get("width_px", 0))]):
			problems.append("tiles %s sprite %s" % [id, t.get("sprite", "")])
	assert_array(problems).is_empty()


func test_seat_anchors_and_facings_reference_valid_variants() -> void:
	var problems: Array[String] = []
	var variants: Dictionary = _data.get("variants", {}) as Dictionary
	var seats: Dictionary = _data.get("seat_anchors", {}) as Dictionary
	var facing: Dictionary = _data.get("seat_facing", {}) as Dictionary
	for id: Variant in seats:
		if not variants.has(id):
			problems.append("seat_anchors %s: unknown facility" % id)
			continue
		var names: Array = variants[id] as Array
		var lists: Array = seats[id] as Array
		if lists.size() != names.size():
			problems.append("seat_anchors %s: %d lists for %d variants" % [id, lists.size(), names.size()])
			continue
		for i: int in lists.size():
			var days: Array[String] = _day_files(str(names[i]))
			var limit: float = _width_of(days[0]) if not days.is_empty() else MAX_SEAT_X
			for x: Variant in lists[i] as Array:
				if not (x is float or x is int) or float(x) < 0.0 or float(x) > limit:
					problems.append("seat_anchors %s[%d]: bad anchor %s (width %d)" % [id, i, x, int(limit)])
	for id: Variant in facing:
		if not seats.has(id):
			problems.append("seat_facing %s: no seat_anchors" % id)
			continue
		var f_lists: Array = facing[id] as Array
		var s_lists: Array = seats[id] as Array
		if f_lists.size() != s_lists.size():
			problems.append("seat_facing %s: variant count differs" % id)
			continue
		for i: int in f_lists.size():
			var fl: Array = f_lists[i] as Array
			if not fl.is_empty() and fl.size() != (s_lists[i] as Array).size():
				problems.append("seat_facing %s[%d]: %d facings for %d anchors" % [id, i, fl.size(), (s_lists[i] as Array).size()])
			for v: Variant in fl:
				if int(v) != 1 and int(v) != -1:
					problems.append("seat_facing %s[%d]: %s not 1 or -1" % [id, i, v])
	assert_array(problems).is_empty()


func test_wave3_office_variants_have_anchors_inside_sprite() -> void:
	var names: Array = (_data["variants"] as Dictionary)["office"] as Array
	var lists: Array = (_data["seat_anchors"] as Dictionary)["office"] as Array
	for base: String in ["env_office_l4p1", "env_office_l4p2", "env_office_l5p1", "env_office_l5p2", "env_office_l6p1", "env_office_l6p2"]:
		var i: int = names.find(base)
		assert_int(i).is_greater_equal(0)
		var days: Array[String] = _day_files(base)
		assert_int(days.size()).is_equal(1)
		var w: float = _width_of(days[0])
		assert_float(w).is_equal(576.0)
		var xs: Array = lists[i] as Array
		assert_int(xs.size()).is_greater_equal(2)
		for x: Variant in xs:
			assert_float(float(x)).is_between(0.0, w)


func test_escalator_alt_variants_have_own_step_frames() -> void:
	var rv: RoomVariants = RoomVariants.load_from_file(DATA_PATH)
	assert_int(rv.count("escalator")).is_equal(3)
	assert_int(rv.count("stairs")).is_equal(3)
	for v: int in [1, 2]:
		for f: int in 4:
			var path: String = rv.anim_frame_path("escalator", f, v)
			assert_str(path).contains("alt%d_step_0%d" % [v, f + 1])
			assert_bool(FileAccess.file_exists(path)).is_true()
	assert_str(rv.anim_frame_path("escalator", 0, 0)).contains("env_escalator_step_01")


const SHOP_IDS: Array[String] = ["boutique", "snack_bar", "bistro"]
const WAVE3_SHOPS: Dictionary = {"boutique": 768, "snack_bar": 768, "bistro": 1280}


func _width_for(base: String) -> float:
	var days: Array[String] = _day_files(base)
	return _width_of(days[0]) if not days.is_empty() else MAX_SEAT_X


func test_shop_staff_and_browse_keys_match_variants_and_stay_inside_sprite() -> void:
	var problems: Array[String] = []
	var variants: Dictionary = _data.get("variants", {}) as Dictionary
	for key: String in ["staff_anchors", "staff_facing", "browse_spots"]:
		var table: Dictionary = _data.get(key, {}) as Dictionary
		for id: String in SHOP_IDS:
			var names: Array = variants[id] as Array
			if not table.has(id) or (table[id] as Array).size() != names.size():
				problems.append("%s %s: needs one list per variant" % [key, id])
				continue
			for i: int in names.size():
				var lst: Array = (table[id] as Array)[i] as Array
				var limit: float = _width_for(str(names[i]))
				for x: Variant in lst:
					if key == "staff_facing":
						if int(x) != 1 and int(x) != -1:
							problems.append("%s %s[%d]: %s not 1 or -1" % [key, id, i, x])
					elif float(x) < 0.0 or float(x) > limit:
						problems.append("%s %s[%d]: %s outside width %d" % [key, id, i, x, int(limit)])
	for id: String in SHOP_IDS:
		var names2: Array = variants[id] as Array
		for i: int in names2.size():
			var sa: Array = ((_data["staff_anchors"] as Dictionary)[id] as Array)[i] as Array
			var sf: Array = ((_data["staff_facing"] as Dictionary)[id] as Array)[i] as Array
			if sa.size() != sf.size():
				problems.append("staff %s[%d]: %d anchors, %d facings" % [id, i, sa.size(), sf.size()])
	assert_array(problems).is_empty()


func test_shop_seat_lists_cover_every_variant_with_matching_facings() -> void:
	var problems: Array[String] = []
	var variants: Dictionary = _data.get("variants", {}) as Dictionary
	for id: String in SHOP_IDS:
		var n: int = (variants[id] as Array).size()
		var seats: Array = (_data["seat_anchors"] as Dictionary)[id] as Array
		var facing: Array = (_data["seat_facing"] as Dictionary)[id] as Array
		var kinds: Array = (_data["seat_kind"] as Dictionary)[id] as Array
		if seats.size() != n or facing.size() != n or kinds.size() != n:
			problems.append("%s: seat lists %d/%d/%d for %d variants" % [id, seats.size(), facing.size(), kinds.size(), n])
			continue
		for i: int in n:
			if (facing[i] as Array).size() != (seats[i] as Array).size() or (kinds[i] as Array).size() != (seats[i] as Array).size():
				problems.append("%s[%d]: facing/kind length differs from anchors" % [id, i])
	assert_array(problems).is_empty()


const WAVE3_LATER := {"snack_bar": 1, "bistro": 1}


func test_wave3_shop_variants_are_appended_with_day_and_glow_and_no_dirty_twin() -> void:
	var variants: Dictionary = _data.get("variants", {}) as Dictionary
	var expect: Dictionary = {
		"boutique": ["env_boutique_l3p4", "env_boutique_l3p5", "env_boutique_l3p6", "env_boutique_l3p7"],
		"snack_bar": ["env_snackbar_l3p1", "env_snackbar_l3p2", "env_snackbar_l3p3", "env_snackbar_l3p4"],
		"bistro": ["env_bistro_l3p4", "env_bistro_l3p5", "env_bistro_l3p6", "env_bistro_l3p7"]}
	for id: String in expect:
		var names: Array = variants[id] as Array
		var w: int = int(WAVE3_SHOPS[id])
		var base_count: int = names.size() - 4 - int(WAVE3_LATER.get(id, 0))  # AR-027 appends one later variant
		for k: int in 4:
			assert_str(str(names[base_count + k])).is_equal((expect[id] as Array)[k])
			assert_bool(_files.has("%s_%d.png" % [names[base_count + k], w])).is_true()
			assert_bool(_files.has("%s_%d_glow.png" % [names[base_count + k], w])).is_true()
		assert_bool((_data.get("dirty_infix", {}) as Dictionary).has(id)).is_false()
	assert_int((variants["boutique"] as Array).size()).is_equal(7)
	assert_int((variants["snack_bar"] as Array).size()).is_equal(9)
	assert_int((variants["bistro"] as Array).size()).is_equal(8)
	assert_str(str((variants["snack_bar"] as Array)[8])).is_equal("env_snackbar_l3p5")
	assert_str(str((variants["bistro"] as Array)[7])).is_equal("env_bistro_l3p8")


func test_loader_staff_and_browse_accessors() -> void:
	var rv: RoomVariants = RoomVariants.load_from_file(DATA_PATH)
	assert_array(rv.staff_anchors("boutique", 3)).is_equal(PackedFloat32Array([140.0]))
	assert_array(rv.staff_facings("bistro", 4)).is_equal(PackedInt32Array([-1, 1]))
	assert_array(rv.browse_spots("snack_bar", 5)).is_equal(PackedFloat32Array([55.0, 151.0, 252.0, 374.0, 565.0, 646.0, 727.0]))
	assert_array(rv.staff_anchors("snack_bar", 0)).is_equal(PackedFloat32Array([620.0]))  # old variants now have a clerk spot
	assert_int(rv.staff_anchors("office", 0).size()).is_equal(0)
	assert_int(rv.staff_facings("boutique", 99).size()).is_equal(0)
	assert_int(rv.browse_spots("nope", 0).size()).is_equal(0)
	assert_int(rv.browse_spots("bistro", -1).size()).is_equal(0)
