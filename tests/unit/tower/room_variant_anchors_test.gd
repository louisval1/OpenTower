extends GdUnitTestSuite
## Data checks on room_variants.json: bed lift per bed, boutique clerk inside the room, no shower zone without a fixture.
## Story type: Logic (BLOCKING). Story: QA-PLAYTEST5 B1, B6, B7, B9.

const VARIANTS_PATH := "res://assets/data/room_variants.json"
const ROOM_W_PX := 768.0  ## boutique room width (12 cells)
const WALL_MARGIN_PX := 80.0  ## clerk body half-width plus wall
const NO_SHOWER_APT := [0, 1, 2, 3, 4, 5]  ## apartment variants whose art has no shower fixture
const NO_BED_APT := [2, 3]  ## apartment variants whose art has no bed


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(VARIANTS_PATH)) as Dictionary


func test_every_home_bed_anchor_has_lift() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	var anchors: Dictionary = _data()["bed_anchors"] as Dictionary
	for id: String in ["apartment", "condo"]:
		var xs: Array = anchors[id] as Array
		for v in xs.size():
			if float(xs[v]) >= 0.0:
				assert_float(rv.bed_lift(id, v, -1.0)).override_failure_message("%s %d" % [id, v]).is_greater(0.0)


func test_boutique_staff_anchors_inside_room() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	for v in rv.count("boutique"):
		for x: float in rv.staff_anchors("boutique", v):
			assert_float(x).override_failure_message("boutique %d" % v).is_between(WALL_MARGIN_PX, ROOM_W_PX - WALL_MARGIN_PX)


func test_variants_without_shower_fixture_have_no_shower_zone() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	for v: int in NO_SHOWER_APT:
		assert_float(rv.zone_pack("apartment", v)[1]).override_failure_message("apartment %d" % v).is_less(0.0)


func test_variants_without_bed_art_have_no_bed_anchor() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	for v: int in NO_BED_APT:
		assert_float(rv.bed_anchor("apartment", v)).override_failure_message("apartment %d" % v).is_less(0.0)
