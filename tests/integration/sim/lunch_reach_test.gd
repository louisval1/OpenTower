extends GdUnitTestSuite
## Regression (lunch reach): with the shipping data, offices high in a lift tower reach the snack bar and bistro on
## floors 1-2 for lunch (the planner's lift wait estimate used to charge every served floor a full stop, so every
## trip looked over the lunch trip limit and everyone stayed at the desk). Spec: m3-lifts.md FL1.
## Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"

var _served: int = 0
var _served_in_window: int = 0
var _snack_served: int = 0
var _snack_in_window: int = 0
var _sim: Simulation


func _on_served(_uid: int, dest: String) -> void:
	_served += 1
	var mod: int = _sim.clock.minute_of_day()
	var in_window: bool = mod >= 12 * 60 and mod <= 14 * 60
	if in_window:
		_served_in_window += 1
	if dest == "snack_bar":
		_snack_served += 1
		if in_window:
			_snack_in_window += 1


func _tower(with_lift: bool) -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	m.tier = 3  # the bistro is a tier 3 facility
	m.funds = 100000000
	for f: int in range(1, 13):
		m.place_many("floor", TowerFixtures.row(30, f, 80))
	if with_lift:
		assert_int(m.place_shaft("lift", Vector2i(40, 0), 13)).is_equal(TowerModel.Result.OK)
		m.set_shaft_cars(m.placement_at(Vector2i(40, 0)).uid, 4)
	for f: int in [3, 5, 7, 9, 11, 12]:
		m.place("office", Vector2i(50, f))
		m.place("office", Vector2i(62, f))
	assert_int(m.place("snack_bar", Vector2i(75, 1))).is_equal(TowerModel.Result.OK)
	assert_int(m.place("bistro", Vector2i(62, 2))).is_equal(TowerModel.Result.OK)
	return m


func _run(m: TowerModel, days: int) -> int:
	_served = 0
	_served_in_window = 0
	_snack_served = 0
	_snack_in_window = 0
	_sim = UtilityOff.apply(Simulation.new(m, SimConfig.load_from_file(SIM_PATH)))
	_sim.lunch_served.connect(_on_served)
	var best_using_low: int = 0
	var rows := PackedFloat32Array()
	for _i: int in range(days * 1440):
		_sim.step_minute()
		var mod: int = _sim.clock.minute_of_day()
		if mod < 12 * 60 or mod > 14 * 60:
			continue
		var n: int = _sim.people_view_rows(Rect2(0, -2, 400, 4), rows)
		var using: int = 0
		for i: int in n:
			if int(rows[i * Simulation.VIEW_ROW_STRIDE + 4]) == Person.State.USING:
				using += 1
		best_using_low = maxi(best_using_low, using)
	return best_using_low


func test_high_offices_reach_the_low_venues_through_the_lift_at_lunch() -> void:
	var peak: int = _run(_tower(true), 3)
	assert_int(_served).is_greater(0)
	assert_int(_snack_served).is_greater(0)      # the snack bar itself serves lunch
	assert_int(_snack_in_window).is_greater(0)
	assert_int(_served_in_window).is_greater(0)  # visits fill during 12:00-14:00
	assert_int(peak).is_greater(0)               # diners are drawn using floors 1-2 rooms


## QA tower shape (playtest 6, BUG-6.1): two lifts, 19 floors, the snack bar one floor from the offices. The planner
## used to price the one-floor hop at over an hour (W = RT/(2N) = 3939 s) so nobody ever left the desk.
func _qa_tower() -> TowerModel:
	var m := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	m.funds = 100000000
	for f: int in range(1, 20):
		m.place_many("floor", TowerFixtures.row(30, f, 80))
	for x: int in [40, 44]:
		assert_int(m.place_shaft("lift", Vector2i(x, 0), 20)).is_equal(TowerModel.Result.OK)
		m.set_shaft_cars(m.placement_at(Vector2i(x, 0)).uid, 1)
	for f: int in [3, 5, 7, 9, 11]:
		m.place("office", Vector2i(50, f))
		m.place("office", Vector2i(62, f))
	assert_int(m.place("snack_bar", Vector2i(75, 2))).is_equal(TowerModel.Result.OK)
	return m


func test_qa_tower_one_floor_lunch_trip_is_planned_realistically() -> void:
	var m: TowerModel = _qa_tower()
	var sim: Simulation = UtilityOff.apply(Simulation.new(m, SimConfig.load_from_file(SIM_PATH)))
	var bar: TowerModel.Placement = m.placement_at(Vector2i(75, 2))
	var r: RoutePlanner.Route = sim.planner.plan(2, 40.0, 1, RoutePlanner.anchor_x(bar))
	print("QA6 plan minutes: ", r.minutes)
	assert_float(r.minutes).is_greater(15.0)
	assert_float(r.minutes).is_less(35.0)


func test_qa_tower_serves_lunch() -> void:
	_run(_qa_tower(), 3)
	assert_int(_served).is_greater(0)


func test_unreachable_venues_stay_a_desk_lunch() -> void:
	_run(_tower(false), 3)  # no lift, no stairs: floors 3-12 cannot reach floors 1-2
	assert_int(_served).is_equal(0)
	assert_int(_snack_served).is_equal(0)
	assert_int(_served_in_window).is_equal(0)
