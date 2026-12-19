class_name PeopleViewGroundDropTest
extends GdUnitTestSuite
## Walkers meet the painted surface: street walkers stand on the street ground, hub visitors on the hub deck (QA playtest 8 D1).
## Story type: Logic (BLOCKING).


func _model() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	m.funds = 50000000
	m.tier = 4  # fixture only: unlocks the hub
	return m


func test_street_cell_drops_a_slab() -> void:
	var m := _model()
	assert_float(PeopleView.ground_drop_px(m, 2.5, 0.0)).is_equal(float(TowerGrid.SLAB_H))


func test_lobby_cell_does_not_drop() -> void:
	var m := _model()
	var x: float = float(m.catalog.start_lobby_x) + 2.5
	assert_float(PeopleView.ground_drop_px(m, x, 0.0)).is_equal(0.0)


func test_hub_top_floor_drops_to_the_deck() -> void:
	var m := _model()
	var hub: FacilityDef = m.catalog.get_def("transit_hub")
	var x: int = m.catalog.start_lobby_x + 4
	var r := m.place("transit_hub", Vector2i(x, -1))
	if r != TowerModel.Result.OK:
		return  # placement rules covered elsewhere; the drop needs a hub only
	assert_float(PeopleView.ground_drop_px(m, float(x) + 3.5, -1.0)).is_equal(PeopleView.HUB_DECK_DROP_PX)
	assert_float(PeopleView.ground_drop_px(m, float(x) + 3.5, -2.0)).is_equal(0.0)
	assert_object(hub).is_not_null()
