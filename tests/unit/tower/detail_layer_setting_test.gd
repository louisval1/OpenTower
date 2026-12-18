extends GdUnitTestSuite
## "Room details" setting: schema entry and DetailLayer on/off behaviour. Story type: Logic (BLOCKING).

const CATALOG_PATH := "res://assets/data/facilities.json"


func _make_layer() -> DetailLayer:
	var cat := FacilityCatalog.load_from_file(CATALOG_PATH)
	var model := TowerModel.new(cat)
	var layer: DetailLayer = auto_free(DetailLayer.new())
	add_child(layer)
	layer.setup(model, RoomDetails.load_file(), null, func() -> float: return 600.0,
			func(_p: TowerModel.Placement) -> int: return 0)
	return layer


func test_schema_has_room_details_bool_default_on() -> void:
	var store := SettingsStore.new("user://test_room_details_%d.cfg" % Time.get_ticks_usec())
	var d: Dictionary = store.describe("room_details")
	assert_str(str(d["type"])).is_equal("bool")
	assert_str(str(d["tab"])).is_equal("display")
	assert_bool(store.get_value("room_details")).is_true()
	assert_bool(store.set_value("room_details", false)).is_true()
	assert_bool(store.get_value("room_details")).is_false()


func test_disabled_layer_hides_and_schedules_nothing() -> void:
	var layer := _make_layer()
	assert_bool(layer.visible).is_true()
	layer.set_details_enabled(false)
	assert_bool(layer.visible).is_false()
	layer._on_model_changed()
	assert_bool(layer._pending).is_false()
	layer._process(0.1)
	assert_bool(layer._pending).is_false()
	layer._draw()
	assert_int(layer.commands_last).is_equal(0)


func test_reenable_shows_and_queues_redraw() -> void:
	var layer := _make_layer()
	layer.set_details_enabled(false)
	layer.set_details_enabled(true)
	assert_bool(layer.visible).is_true()
	assert_bool(layer._pending).is_true()
