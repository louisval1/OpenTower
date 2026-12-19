class_name SupplyUtilityRowsTest
extends GdUnitTestSuite
## Derived power/water Shortage Report rows from UtilityService (Simulation.supply_report). Story type: Logic.

const OFFICE2: Vector2i = UtilityEffectsTest.OFFICE2


func _sim(enforce: bool, wire_all: bool = false) -> Simulation:
	var sim: Simulation = UtilityEffectsTest.new()._sim(enforce)
	if wire_all:
		UtilityEffectsTest.new()._wire_office2(sim)
	SimFixtures.run(sim, 30)
	return sim


func _rows(sim: Simulation, need: String) -> Array:
	return sim.supply_report().filter(func(r: Dictionary) -> bool: return r["need_id"] == need)


func test_served_rooms_give_no_utility_rows() -> void:
	var sim: Simulation = _sim(true, true)
	assert_array(_rows(sim, "power")).is_empty()
	assert_array(_rows(sim, "water")).is_empty()


func test_unconnected_room_gives_power_row_with_floor_and_severity() -> void:
	var sim: Simulation = _sim(true)
	ShortageStrings.install()
	var rows: Array = _rows(sim, "power")
	assert_int(rows.size()).is_equal(1)
	var r: Dictionary = rows[0]
	assert_str(r["class"]).is_equal("rooms")
	assert_array((r["affected"] as Dictionary)["floors"]).is_equal([OFFICE2.y])
	assert_int(r["severity"]).is_equal(3)  # 1 of 2 drawing rooms is more than 30%
	assert_str(HudFormat.shortage_amount_line(r)).is_equal("Power: 1 rooms without service")


func test_no_rows_when_enforce_off() -> void:
	var sim: Simulation = _sim(false)
	assert_array(_rows(sim, "power")).is_empty()
	assert_array(_rows(sim, "water")).is_empty()
