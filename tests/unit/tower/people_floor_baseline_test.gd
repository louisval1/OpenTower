extends GdUnitTestSuite
## Regression: people hovered ~64 px above the floor (Tsuda playtest). Feet must sit on the painted
## floor line (row 224 of a 256 px storey = slab top), and every art asset must share that line.

const MAX_LIFT := 20.0  ## px a foot may sit above the slab top (lane variety only)
const FLOOR_LINE_ROW := 224
const TOLERANCE := 2
const ART_DIRS: Array[String] = ["res://assets/sprites/glossy/rooms", "res://assets/sprites/glossy/lift"]
const SIM_JSON := "res://assets/data/simulation.json"


func _config_band_and_lanes() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SIM_JSON))
	var found: Dictionary = {}
	var stack: Array = [parsed]
	while not stack.is_empty():
		var node: Variant = stack.pop_back()
		if node is Dictionary:
			if node.has("band_height_frac") and node.has("lane_count"):
				found = node
			for v in node.values():
				stack.append(v)
		elif node is Array:
			stack.append_array(node)
	return found


func test_feet_stay_within_max_lift_of_slab_top_for_shipped_config() -> void:
	# Arrange
	var cfg := _config_band_and_lanes()
	assert_bool(cfg.is_empty()).is_false()
	var band: float = float(cfg["band_height_frac"])
	var lanes: int = int(cfg["lane_count"])
	# Act / Assert
	for floor_pos in [0.0, 1.0, 2.0, 7.0, 25.0, 1.5]:
		var slab_top: float = -floor_pos * TowerGrid.FLOOR_H - TowerGrid.SLAB_H
		for lane in lanes:
			var y: float = PeopleView.foot_position(0.0, floor_pos, lane, band, lanes).y
			assert_float(y).is_between(slab_top - MAX_LIFT, slab_top)


func test_lane_zero_stands_exactly_on_slab_top() -> void:
	var cfg := _config_band_and_lanes()
	var y: float = PeopleView.foot_position(0.0, 3.0, 0, float(cfg["band_height_frac"]), int(cfg["lane_count"])).y
	assert_float(y).is_equal(-3.0 * TowerGrid.FLOOR_H - TowerGrid.SLAB_H)


func test_sim_fixture_config_matches_shipped_band() -> void:
	var cfg := _config_band_and_lanes()
	var fixture_text := FileAccess.get_file_as_string("res://tests/unit/sim/sim_fixtures.gd")
	assert_bool(fixture_text.contains('"band_height_frac": %s' % str(cfg["band_height_frac"]))).is_true()


func _row_has_opaque(img: Image, y: int) -> bool:
	for x in range(0, img.get_width(), 4):
		if img.get_pixel(x, y).a > 0.5:
			return true
	return false


func _lowest_opaque_row(img: Image, y_from: int, y_to: int) -> int:
	for y in range(y_to, y_from - 1, -1):
		if _row_has_opaque(img, y):
			return y
	return -1


func test_art_floor_line_is_row_224_in_every_full_storey_sprite() -> void:
	var checked := 0
	for dir in ART_DIRS:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".png") or file.contains("_glow") or not file.begins_with("env_"):
				continue
			var img := Image.load_from_file(ProjectSettings.globalize_path(dir + "/" + file))
			if img == null or img.get_height() % TowerGrid.FLOOR_H != 0:
				continue  # cabs/caps are not storey-aligned
			for storey in img.get_height() / TowerGrid.FLOOR_H:
				var top: int = storey * TowerGrid.FLOOR_H
				var low: int = _lowest_opaque_row(img, top, top + TowerGrid.FLOOR_H - 1) - top
				# Slab-bearing art fills down to the storey bottom (255); overlay art (lift doors) ends at the floor line (223).
				var on_line: bool = absi(low - (FLOOR_LINE_ROW - 1)) <= TOLERANCE or low >= TowerGrid.FLOOR_H - 1 - TOLERANCE
				assert_bool(on_line).override_failure_message("%s storey %d lowest opaque row %d" % [file, storey, low]).is_true()
				checked += 1
	assert_int(checked).is_greater(50)
