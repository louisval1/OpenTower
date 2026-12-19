extends GdUnitTestSuite
## Every buildable facility card resolves art or a procedural fallback glyph (QA-PLAYTEST6 bug 2).


func test_every_card_has_art_or_fallback_glyph() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var checked := 0
	for def: FacilityDef in catalog.all_defs():
		var has_art := false
		for state in ["normal", "hover", "disabled"]:
			var p := Hud.glossy_icon_path(def.id, state)
			if p != "" and ResourceLoader.exists(p):
				has_art = true
		if ResourceLoader.exists("res://assets/ui/icons/%s_normal.png" % def.id):
			has_art = true
		if not has_art:
			assert_str(BuildCard.fallback_glyph(def)).is_not_empty()
		checked += 1
	assert_int(checked).is_greater(10)


func test_utility_cards_get_specific_glyphs() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	assert_str(BuildCard.fallback_glyph(catalog.get_def("power_station"))).is_equal("power")
	assert_str(BuildCard.fallback_glyph(catalog.get_def("water_pumphouse"))).is_equal("water")
	assert_str(BuildCard.fallback_glyph(catalog.get_def("utility_shaft"))).is_equal("shaft")
