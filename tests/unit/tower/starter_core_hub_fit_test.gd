class_name StarterCoreHubFitTest
extends GdUnitTestSuite
## The starter core (power plant, Utility Shaft, water pumphouse on floor -1) must leave room on the default lot
## for the 30-wide, below-ground Transit Hub at its normal slots (QA round 6). Story type: Logic (BLOCKING).

const HUB: String = "transit_hub"


func _model() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	m.funds = 50000000
	m.tier = 4  # fixture only: unlocks the hub
	var c := UtilityConfig.load_from_file(UtilityConfig.DEFAULT_PATH)
	c.enforce = true
	c.starter_core = true
	assert_bool(StarterCore.apply(m, c)).is_true()
	return m


## Slots (the hub needs the lobby above it): right-aligned in the lobby run, and flush against the core (x_lo + 22).
func _slots(m: TowerModel) -> Array[int]:
	var hw: int = m.catalog.get_def(HUB).width
	var lobby_end: int = m.catalog.start_lobby_x + m.catalog.start_lobby_width
	return [lobby_end - hw, m.catalog.start_lobby_x + 22]


func test_core_leaves_the_hub_slots_free() -> void:
	var m: TowerModel = _model()
	var hub: FacilityDef = m.catalog.get_def(HUB)
	for x: int in _slots(m):
		for f: int in range(hub.floors_tall):  # footprint floors -1, -2, -3 (hub anchored at floor -1)
			for dx: int in range(hub.width):
				var pl: TowerModel.Placement = m.placement_at(Vector2i(x + dx, -1 - f))
				assert_bool(pl == null or not StarterCore.is_core_def(pl.def_id)).is_true()


func test_hub_can_be_placed_at_its_normal_slots() -> void:
	for x: int in _slots(_model()):
		var m: TowerModel = _model()
		# Basement slabs under the hub are the player's job (as in the balance bot); the core must not block them.
		for f: int in [-1, -2, -3]:
			var cells: Array[Vector2i] = []
			for dx: int in range(30):
				cells.append(Vector2i(x + dx, f))
			m.place_many("floor", cells)
		assert_int(m.check_place(HUB, Vector2i(x, -1))).is_equal(TowerModel.Result.OK)
