extends GdUnitTestSuite
## Utility room tags, inspector rows and strings (UtilityTags, UtilityTagStrings). Story type: Logic/UI.

const KINDS := [UtilityTags.Kind.SERVED, UtilityTags.Kind.UNCONNECTED, UtilityTags.Kind.SHED, UtilityTags.Kind.DEAD]
const UTILITIES := ["power", "water"]


func before_test() -> void:
	UtilityTagStrings.install()
	TranslationServer.set_locale("en")


func _state_for(kind: int) -> int:
	match kind:
		UtilityTags.Kind.SERVED: return UtilityService.OK
		UtilityTags.Kind.SHED: return UtilityService.SHED
		UtilityTags.Kind.DEAD: return UtilityService.DEAD
	return UtilityService.NONE


func test_should_show_truth_table() -> void:
	assert_bool(UtilityTags.should_show(false, false)).is_false()
	assert_bool(UtilityTags.should_show(true, false)).is_true()
	assert_bool(UtilityTags.should_show(false, true)).is_true()
	assert_bool(UtilityTags.should_show(true, true)).is_true()


func test_kind_of_maps_every_state_constant() -> void:
	assert_int(UtilityTags.kind_of(UtilityService.NONE)).is_equal(UtilityTags.Kind.UNCONNECTED)
	assert_int(UtilityTags.kind_of(UtilityService.DEAD)).is_equal(UtilityTags.Kind.DEAD)
	assert_int(UtilityTags.kind_of(UtilityService.FAULT)).is_equal(UtilityTags.Kind.DEAD)
	assert_int(UtilityTags.kind_of(UtilityService.SHED)).is_equal(UtilityTags.Kind.SHED)
	assert_int(UtilityTags.kind_of(UtilityService.STRAINED)).is_equal(UtilityTags.Kind.SERVED)
	assert_int(UtilityTags.kind_of(UtilityService.OK)).is_equal(UtilityTags.Kind.SERVED)


func test_kind_of_unknown_state_is_unconnected() -> void:
	assert_int(UtilityTags.kind_of(99)).is_equal(UtilityTags.Kind.UNCONNECTED)


func test_tag_has_all_fields_and_served_label_empty() -> void:
	for u in UTILITIES:
		for k in KINDS:
			var t: Dictionary = UtilityTags.tag(_state_for(k), u)
			assert_int(t["kind"]).is_equal(k)
			for key in ["glyph", "pattern", "color", "label", "a11y"]:
				assert_bool(t.has(key)).is_true()
			assert_str(t["glyph"]).is_not_empty()
			assert_str(t["pattern"]).is_not_empty()
			assert_str(t["a11y"]).is_not_empty()
			if k == UtilityTags.Kind.SERVED:
				assert_str(t["label"]).is_empty()
			else:
				assert_str(t["label"]).is_not_empty()


func test_tag_kinds_are_distinct_by_glyph_and_pattern() -> void:
	var glyphs := {}
	var patterns := {}
	for k in KINDS:
		var t: Dictionary = UtilityTags.tag(_state_for(k), "power")
		assert_bool(glyphs.has(t["glyph"])).is_false()
		glyphs[t["glyph"]] = true
		if k != UtilityTags.Kind.SERVED:
			assert_bool(patterns.has(t["pattern"])).is_false()
			assert_str(t["pattern"]).is_not_equal(UtilityTags.PATTERN_NONE)
			patterns[t["pattern"]] = true
	assert_str(UtilityTags.tag(UtilityService.OK, "power")["pattern"]).is_equal(UtilityTags.PATTERN_NONE)


func test_tag_colours_are_distinct() -> void:
	var seen := {}
	for k in KINDS:
		var c: Color = UtilityTags.tag(_state_for(k), "power")["color"]
		assert_bool(seen.has(c)).is_false()
		seen[c] = true


func test_unconnected_label_names_the_utility() -> void:
	assert_str(UtilityTags.tag(UtilityService.NONE, "power")["label"]).is_equal("No power")
	assert_str(UtilityTags.tag(UtilityService.NONE, "water")["label"]).is_equal("No water")


func test_shed_tag_label_says_what_to_do_per_utility() -> void:
	var p: Dictionary = UtilityTags.tag(UtilityService.SHED, "power")
	var w: Dictionary = UtilityTags.tag(UtilityService.SHED, "water")
	assert_str(p["label"]).is_equal("Overloaded: add a power station or another shaft")
	assert_str(p["a11y"]).is_equal(p["label"])
	assert_str(w["label"]).is_equal("Overloaded: add a water pumphouse or another shaft")
	assert_str(w["a11y"]).is_equal(w["label"])


func test_room_row_connected_not_connected_overloaded_line_cut() -> void:
	var ok: Dictionary = UtilityTags.room_row(UtilityService.OK, "power")
	assert_str(ok["id"]).is_equal("power")
	assert_str(ok["label"]).is_equal("Power")
	assert_str(ok["value"]).is_equal("Connected")
	assert_str(UtilityTags.room_row(UtilityService.STRAINED, "water")["value"]).is_equal("Connected")
	assert_str(UtilityTags.room_row(UtilityService.NONE, "water")["label"]).is_equal("Water")
	assert_str(UtilityTags.room_row(UtilityService.NONE, "water")["value"]).is_equal("Not connected: draw a line here")
	assert_str(UtilityTags.room_row(UtilityService.SHED, "power")["value"]).is_equal("Overloaded: add a power station or another shaft")
	assert_str(UtilityTags.room_row(UtilityService.SHED, "water")["value"]).is_equal("Overloaded: add a water pumphouse or another shaft")
	assert_str(UtilityTags.room_row(UtilityService.DEAD, "power")["value"]).is_equal("Line cut")
	assert_str(UtilityTags.room_row(UtilityService.FAULT, "power")["value"]).is_equal("Line cut")


func test_plant_text_formats_load_of_capacity() -> void:
	assert_str(UtilityTags.plant_text("Power Station", 214, 400)).is_equal("Power Station: 214 of 400")
	assert_str(UtilityTags.plant_text("Water Tower", 0, 0)).is_equal("Water Tower: 0 of 0")


func test_every_translation_key_resolves_to_a_non_key_string() -> void:
	for key in UtilityTagStrings.EN:
		var s: String = TranslationServer.translate(key)
		assert_str(s).is_not_empty()
		assert_str(s).is_not_equal(key)


func test_every_key_used_by_tags_and_rows_resolves() -> void:
	for u in UTILITIES:
		for k in KINDS:
			var st := _state_for(k)
			var t: Dictionary = UtilityTags.tag(st, u)
			var r: Dictionary = UtilityTags.room_row(st, u)
			for s in [t["a11y"], r["label"], r["value"]]:
				assert_str(s).is_not_empty()
				assert_bool(String(s).begins_with("util.")).is_false()
	assert_bool(UtilityTags.plant_text("X", 1, 2).begins_with("util.")).is_false()
	assert_str(TranslationServer.translate("util.row.load")).is_equal("Load")


func test_hatch_segments_and_spacing() -> void:
	assert_int(UtilityTags.hatch_segments(Rect2(0, 0, 0, 10), 5.0).size()).is_equal(0)
	assert_int(UtilityTags.hatch_segments(Rect2(0, 0, 10, 10), 0.0).size()).is_equal(0)
	var segs := UtilityTags.hatch_segments(Rect2(5, 5, 20, 10), 10.0)
	assert_bool(segs.size() > 0 and segs.size() % 2 == 0).is_true()
	for p in segs:
		assert_bool(Rect2(5, 5, 20, 10).grow(0.001).has_point(p)).is_true()
	assert_float(UtilityTags.spacing_of(UtilityTags.PATTERN_HATCH_DENSE)).is_less(UtilityTags.spacing_of(UtilityTags.PATTERN_HATCH_FWD))
	assert_float(UtilityTags.spacing_of(UtilityTags.PATTERN_NONE)).is_equal(0.0)
