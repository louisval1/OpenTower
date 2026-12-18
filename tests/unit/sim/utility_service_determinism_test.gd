extends GdUnitTestSuite
## UtilityService determinism (ADR-0001 P3a): 1x vs 16x pacing, rebuild after save/load. Story type: Logic (BLOCKING).

const P: String = "power"
const B: String = LineNetwork.BRANCH
const MINUTES: int = 40
const EDIT_AT: int = 17


func _row(x0: int, x1: int, f: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(x0, x1 + 1):
		out.append(Vector2i(x, f))
	return out


func _edit(m: TowerModel) -> void:
	m.add_line_cells(P, B, _row(UtilityStateTest.SX + 2, UtilityStateTest.SX + 3, 2))
	m.add_line_cells(P, B, _row(UtilityStateTest.SX + 1, UtilityStateTest.SX + 1, 2))


## Runs MINUTES game minutes with one edit before minute EDIT_AT; `per_frame` minutes per advance() frame.
func _run(per_frame: int) -> Simulation:
	var m: TowerModel = UtilityStateTest.make_model()
	var sim: Simulation = SimFixtures.make_sim(m)
	var spm: float = 1.0 / sim.clock.minutes_per_real_second()
	var done: int = 0
	while done < MINUTES:
		var n: int = mini(per_frame, MINUTES - done)
		if done == EDIT_AT:
			_edit(m)
		var limit: int = EDIT_AT - done if done < EDIT_AT and done + n > EDIT_AT else n
		sim.advance(spm * float(limit) + 0.0001)
		done += limit
	return sim


func test_1x_and_16x_match() -> void:
	sim_check(_run(1), _run(16))


func sim_check(a: Simulation, b: Simulation) -> void:
	assert_int(a.clock.minute).is_equal(b.clock.minute)
	assert_str(a.utilities.digest()).is_equal(b.utilities.digest())
	assert_int(a.utilities.state_hash()).is_equal(b.utilities.state_hash())
	assert_int(a.utilities.solve_count).is_equal(b.utilities.solve_count)
	assert_int(a.utilities.solve_count).is_equal(2)  # first minute, then the edit


func test_rebuild_after_save_load_matches() -> void:
	var m: TowerModel = UtilityStateTest.make_model()
	var a := UtilityService.new(m)
	a.update(1)
	var data: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict())) as Dictionary
	var m2 := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	assert_bool(m2.load_dict(data)).is_true()
	var b := UtilityService.new(m2)
	b.update(1)
	assert_str(b.digest()).is_not_empty()
	assert_str(b.digest()).is_equal(a.digest())
	assert_int(b.state_hash()).is_equal(a.state_hash())
	for p: TowerModel.Placement in m.placements_cached():
		assert_int(b.state(p.uid, P)).is_equal(a.state(p.uid, P))
