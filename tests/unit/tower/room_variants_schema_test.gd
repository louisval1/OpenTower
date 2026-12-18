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
			if fl.size() != (s_lists[i] as Array).size():
				problems.append("seat_facing %s[%d]: %d facings for %d anchors" % [id, i, fl.size(), (s_lists[i] as Array).size()])
			for v: Variant in fl:
				if int(v) != 1 and int(v) != -1:
					problems.append("seat_facing %s[%d]: %s not 1 or -1" % [id, i, v])
	assert_array(problems).is_empty()
