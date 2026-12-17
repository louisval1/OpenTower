extends GdUnitTestSuite
## Pure mapping from facility ids to Glossy build-button icon paths.

func test_floor_maps_to_emptyfloor() -> void:
	assert_str(Hud.glossy_icon_path("floor", "normal")).is_equal(
		"res://assets/sprites/glossy/ui/ui_btn_build_emptyfloor_normal_64.png")


func test_snack_bar_maps_to_snackbar_disabled() -> void:
	assert_str(Hud.glossy_icon_path("snack_bar", "disabled")).ends_with("ui_btn_build_snackbar_disabled_64.png")


func test_unmapped_ids_have_no_glossy_path() -> void:
	for id in ["bulldoze", "inspect", "undo", "nope"]:
		assert_str(Hud.glossy_icon_path(id, "normal")).is_empty()


func test_every_mapped_icon_file_exists_for_all_states() -> void:
	for id: String in Hud.GLOSSY_NAMES:
		for st in ["normal", "hover", "disabled"]:
			assert_bool(FileAccess.file_exists(Hud.glossy_icon_path(id, st))).is_true()


func test_m4_ids_map_to_glossy_names() -> void:
	var want := {"hotel_single": "hotel_single", "hotel_double": "hotel_double", "hotel_penthouse": "penthouse",
			"cleaning_crew": "cleaning", "security_post": "security", "service_lift": "servicelift"}
	for id: String in want:
		assert_str(Hud.glossy_icon_path(id, "hover")).ends_with("ui_btn_build_%s_hover_64.png" % want[id])
