extends GdUnitTestSuite
## Pure mapping from facility ids to Glossy build-button icon paths.

## Facility ids whose Glossy art is pending; the build bar falls back to the old icon for them.
## Added on branch claude/tier45-rooms (penthouse_critic, transit_hub) alongside the condo.
## Added with the utility plants and shaft (ADR-0001 P1): power_station, water_pumphouse, utility_shaft.
## Remove each id when its art lands.
const PENDING_ART_IDS: Array[String] = ["condo", "penthouse_critic", "transit_hub", "plant_room", "sky_garden", "power_station", "water_pumphouse", "utility_shaft"]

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
		if PENDING_ART_IDS.has(id):
			continue  ## art is pending; the HUD falls back to the old icon
		for st in ["normal", "hover", "disabled"]:
			assert_bool(FileAccess.file_exists(Hud.glossy_icon_path(id, st))).is_true()


func test_m4_ids_map_to_glossy_names() -> void:
	var want := {"hotel_single": "hotel_single", "hotel_double": "hotel_double", "hotel_penthouse": "penthouse",
			"cleaning_crew": "cleaning", "security_post": "security", "service_lift": "servicelift"}
	for id: String in want:
		assert_str(Hud.glossy_icon_path(id, "hover")).ends_with("ui_btn_build_%s_hover_64.png" % want[id])


func test_every_m5_facility_has_glossy_icon_with_three_files() -> void:
	for id in ["sky_lobby", "express_lift", "escalator", "bistro", "boutique", "event_hall", "cinema", "clinic",
			"recycling_plant", "car_park"]:
		assert_bool(Hud.GLOSSY_NAMES.has(id)).is_true()
		for st in ["normal", "hover", "disabled"]:
			assert_bool(FileAccess.file_exists(Hud.glossy_icon_path(id, st))).is_true()


func test_every_facilities_json_item_except_condo_has_mapped_existing_icon() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/facilities.json"))
	for e: Dictionary in d["facilities"]:
		var id: String = e["id"]
		if PENDING_ART_IDS.has(id):
			continue  ## art is pending (see PENDING_ART_IDS)
		assert_bool(Hud.GLOSSY_NAMES.has(id)).is_true()
		assert_bool(FileAccess.file_exists(Hud.glossy_icon_path(id, "normal"))).is_true()


func test_condo_maps_to_condo() -> void:
	assert_str(Hud.glossy_icon_path("condo", "normal")).ends_with("ui_btn_build_condo_normal_64.png")
