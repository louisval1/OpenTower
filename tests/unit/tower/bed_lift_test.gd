extends GdUnitTestSuite
## Per-variant bed lift (room_variants.json "bed_lift"): the lying sleeper sits on the mattress, loft beds higher.
## Story type: Logic (BLOCKING). Story: QA-PLAYTEST4 B1.

const VARIANTS_PATH := "res://assets/data/room_variants.json"
const LOFT_CONDO_PX := 131.0  ## condo variant 3 art: mattress top above the floor line
const LOFT_APT_PX := {4: 150.0, 5: 131.0}  ## apartment loft variants (easel loft, track-light loft)
const FLOOR_BED_PX := 58.0


func test_every_bed_anchor_has_a_lift() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VARIANTS_PATH)) as Dictionary
	var anchors: Dictionary = d["bed_anchors"] as Dictionary
	var lifts: Dictionary = d["bed_lift"] as Dictionary
	for id: String in anchors:
		assert_bool(lifts.has(id)).override_failure_message(id).is_true()
		assert_int((lifts[id] as Array).size()).override_failure_message(id).is_equal((anchors[id] as Array).size())
		for v: Variant in lifts[id] as Array:
			assert_float(float(v)).is_greater(0.0)


func test_loft_condo_lifts_to_deck_floor_beds_unchanged() -> void:
	var rv := RoomVariants.load_from_file(VARIANTS_PATH)
	assert_float(rv.bed_lift("condo", 3)).is_equal(LOFT_CONDO_PX)
	for v in 3:
		assert_float(rv.bed_lift("condo", v)).is_equal(FLOOR_BED_PX)
	for v: int in LOFT_APT_PX:
		assert_float(rv.bed_lift("apartment", v)).is_equal(float(LOFT_APT_PX[v]))
	assert_float(rv.bed_lift("apartment", 0)).is_equal(FLOOR_BED_PX)
	assert_float(rv.bed_lift("nonexistent", 0)).is_equal(FLOOR_BED_PX)
