extends GdUnitTestSuite
## TutorialProbe `undone` (TowerModel.undone) and `lunch_served` (Simulation.lunch_served) emitters.
## Covers design/quick-specs/tutorial-onboarding-design.md 6.1. Story type: Logic.

var _probe: TutorialProbe
var _events: Array[Dictionary] = []


func before_test() -> void:
	_probe = TutorialProbe.new()
	_events.clear()
	_probe.event_emitted.connect(func(e: String, p: Dictionary) -> void: _events.append({"e": e, "p": p}))


func _named(event: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in _events:
		if r["e"] == event:
			out.append(r["p"] as Dictionary)
	return out


func _tower() -> TowerModel:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	return m


func test_undo_emits_model_signal_only_on_success() -> void:
	var m: TowerModel = _tower()
	var count: Array[int] = [0]
	m.undone.connect(func() -> void: count[0] += 1)
	var before: int = count[0]
	assert_int(m.place("office", Vector2i(20, 2))).is_equal(TowerModel.Result.OK)
	assert_bool(m.undo()).is_true()
	assert_int(count[0]).is_equal(before + 1)
	while m.can_undo():
		m.undo()
	var drained: int = count[0]
	assert_bool(m.undo()).is_false()
	assert_int(count[0]).is_equal(drained)


func test_probe_emits_undone_and_stops_after_unbind() -> void:
	var m: TowerModel = _tower()
	_probe.bind_tower(m)
	m.place("office", Vector2i(20, 2))
	assert_bool(m.undo()).is_true()
	assert_int(_named("undone").size()).is_equal(1)
	_probe.unbind()
	m.place("office", Vector2i(20, 2))
	m.undo()
	assert_int(_named("undone").size()).is_equal(1)


func test_probe_emits_lunch_served_once_per_visit_with_payload() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	m.place("snack_bar", Vector2i(30, 0))
	var sim: Simulation = SimFixtures.make_sim(m)
	_probe.bind_simulation(sim)
	SimFixtures.run_to(sim, 3, 1000)
	var got: Array[Dictionary] = _named("lunch_served")
	assert_int(got.size()).is_greater(0)
	var bar_uid: int = -1
	for p: TowerModel.Placement in m.placements():
		if p.def_id == "snack_bar":
			bar_uid = p.uid
	for g: Dictionary in got:
		assert_int(int(g["uid"])).is_equal(bar_uid)
		assert_str(str(g["def_id"])).is_equal("snack_bar")
	assert_int(got.size()).is_equal(sim.facility_state(bar_uid).served)


func test_lunch_served_stops_after_unbind() -> void:
	var m: TowerModel = _tower()
	m.place("office", Vector2i(20, 2))
	m.place("snack_bar", Vector2i(30, 0))
	var sim: Simulation = SimFixtures.make_sim(m)
	_probe.bind_simulation(sim)
	_probe.unbind()
	SimFixtures.run_to(sim, 3, 1000)
	assert_int(_named("lunch_served").size()).is_equal(0)
