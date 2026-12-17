extends GdUnitTestSuite
## TutorialProbe on the sim hooks: facility_reachable from Simulation.reachability_changed /
## is_facility_reachable, and the derived wait_improved from lift_avg_wait_tower_s samples.
## Covers design/quick-specs/tutorial-onboarding-design.md 6.1, T04, T07, T08. Story type: Logic.


## Real simulation whose tower-wide wait sample is scripted.
class WaitSim extends Simulation:
	var wait_s: float = 0.0

	func lift_avg_wait_tower_s() -> float:
		return wait_s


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


## facility_reachable payloads for one placement uid (the fixture tower has other reachable facilities).
func _reach_for(uid: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in _named("facility_reachable"):
		if int(p["uid"]) == uid:
			out.append(p)
	return out


func _office_sim() -> Simulation:
	var m: TowerModel = HotelFixtures.make_model(2, 2)
	assert_int(m.place("office", Vector2i(HotelFixtures.ROOM_X, 2))).is_equal(TowerModel.Result.OK)
	return HotelFixtures.make_sim(m)


func _wait_sim() -> WaitSim:
	var m: TowerModel = SimFixtures.make_tower(4)
	var s := WaitSim.new(m, SimConfig.from_dict(SimFixtures.config_dict()))
	_probe.bind_simulation(s)
	return s


# --- facility_reachable --------------------------------------------------------------------------------

func test_facility_reachable_fires_once_from_reachability_changed() -> void:
	var sim: Simulation = _office_sim()
	_probe.bind_tower(sim.model)
	_probe.bind_simulation(sim)
	var uid: int = HotelFixtures.uid_at(sim.model, HotelFixtures.ROOM_X, 2)
	SimFixtures.run(sim, 1)
	var got: Array[Dictionary] = _reach_for(uid)
	assert_int(got.size()).is_equal(1)
	assert_int(int(got[0]["uid"])).is_equal(uid)
	assert_str(str(got[0]["def_id"])).is_equal("office")
	assert_int(int(got[0]["floor"])).is_equal(2)
	SimFixtures.run(sim, 20)  # past REACH_TICK_MINUTES
	assert_int(_reach_for(uid).size()).is_equal(1)


func test_facility_reachable_fires_while_paused_via_poll() -> void:
	var sim: Simulation = _office_sim()
	_probe.bind_tower(sim.model)
	_probe.bind_simulation(sim)
	var uid: int = HotelFixtures.uid_at(sim.model, HotelFixtures.ROOM_X, 2)
	_probe.poll_reachability()  # no minute ticked: the sim is paused
	assert_int(_reach_for(uid).size()).is_equal(1)


func test_facility_reachable_refires_after_route_is_lost_and_regained() -> void:
	var sim: Simulation = _office_sim()
	_probe.bind_tower(sim.model)
	_probe.bind_simulation(sim)
	var uid: int = HotelFixtures.uid_at(sim.model, HotelFixtures.ROOM_X, 2)
	SimFixtures.run(sim, 1)
	assert_int(sim.model.bulldoze(Vector2i(SimFixtures.STAIRS_ODD_X, 1))).is_equal(TowerModel.Result.OK)
	SimFixtures.run(sim, 1)
	assert_int(_reach_for(uid).size()).is_equal(1)  # losing a route emits nothing
	assert_int(sim.model.place("stairs", Vector2i(SimFixtures.STAIRS_ODD_X, 1))).is_equal(TowerModel.Result.OK)
	SimFixtures.run(sim, 1)
	assert_int(_reach_for(uid).size()).is_equal(2)


func test_unbind_stops_reachability_events() -> void:
	var sim: Simulation = _office_sim()
	_probe.bind_tower(sim.model)
	_probe.bind_simulation(sim)
	_probe.unbind()
	SimFixtures.run(sim, 1)
	assert_array(_named("facility_reachable")).is_empty()


# --- wait_improved -------------------------------------------------------------------------------------

func test_zero_wait_counts_a_no_data_try() -> void:
	var s: WaitSim = _wait_sim()
	s.wait_s = 0.0
	assert_float(_probe.sample_wait_baseline()).is_equal(0.0)
	s.wait_s = 10.0
	assert_bool(_probe.sample_wait_rerun()).is_true()  # no baseline: a try, not a verdict
	s.wait_s = 20.0
	assert_float(_probe.sample_wait_baseline()).is_equal(20.0)
	s.wait_s = 0.0
	assert_bool(_probe.sample_wait_rerun()).is_true()  # nobody boarded in the re-run
	var got: Array[Dictionary] = _named("wait_improved")
	assert_int(got.size()).is_equal(2)
	assert_str(str(got[0]["reason"])).is_equal("no_data")
	assert_str(str(got[1]["reason"])).is_equal("no_data")
	assert_float(float(got[1]["gain_pct"])).is_equal(0.0)
	assert_int(int(got[1]["tries"])).is_equal(1)


func test_no_data_tries_accumulate_to_retry_max() -> void:
	var s: WaitSim = _wait_sim()
	s.wait_s = 0.0
	_probe.sample_wait_baseline()
	_probe.sample_wait_rerun()
	_probe.sample_wait_rerun()
	assert_int(int(_named("wait_improved")[1]["tries"])).is_equal(2)


func test_improvement_reports_gain_pct_and_try_count() -> void:
	var s: WaitSim = _wait_sim()
	s.wait_s = 20.0
	_probe.sample_wait_baseline()
	s.wait_s = 15.0
	assert_bool(_probe.sample_wait_rerun()).is_true()
	var got: Array[Dictionary] = _named("wait_improved")
	assert_int(got.size()).is_equal(1)
	assert_float(float(got[0]["gain_pct"])).is_equal_approx(25.0, 0.001)
	assert_int(int(got[0]["tries"])).is_equal(1)
	assert_float(float(got[0]["baseline_s"])).is_equal(20.0)
	assert_float(float(got[0]["wait_s"])).is_equal(15.0)
	assert_str(str(got[0]["reason"])).is_equal("verdict")


func test_worse_wait_is_a_negative_gain_and_tries_accumulate() -> void:
	var s: WaitSim = _wait_sim()
	s.wait_s = 10.0
	_probe.sample_wait_baseline()
	s.wait_s = 12.0
	_probe.sample_wait_rerun()
	s.wait_s = 11.0
	_probe.sample_wait_rerun()
	var got: Array[Dictionary] = _named("wait_improved")
	assert_float(float(got[0]["gain_pct"])).is_equal_approx(-20.0, 0.001)
	assert_int(int(got[1]["tries"])).is_equal(2)


func test_new_baseline_resets_tries() -> void:
	var s: WaitSim = _wait_sim()
	s.wait_s = 10.0
	_probe.sample_wait_baseline()
	s.wait_s = 9.0
	_probe.sample_wait_rerun()
	_probe.sample_wait_baseline()
	s.wait_s = 8.0
	_probe.sample_wait_rerun()
	assert_int(int(_named("wait_improved")[1]["tries"])).is_equal(1)


func test_wait_sampling_without_a_sim_is_inert() -> void:
	assert_float(_probe.sample_wait_baseline()).is_equal(0.0)
	assert_bool(_probe.sample_wait_rerun()).is_false()
	assert_array(_named("wait_improved")).is_empty()
