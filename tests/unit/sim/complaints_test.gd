extends GdUnitTestSuite
## Why tenants are not content: complaint kinds, grouping and counter capture. Story type: Logic (BLOCKING).

var _cfg: Complaints
var _sc: SimConfig


func before_test() -> void:
	_cfg = Complaints.load_default()
	_sc = SimFixtures.make_config()


func _fs(grade: FacilityState.Grade = FacilityState.Grade.RED) -> FacilityState:
	var fs := FacilityState.new()
	fs.grade = grade
	fs.occupied = true
	return fs


func _kinds(fs: FacilityState, reachable: bool = true, snack: bool = false, visit: bool = false,
		hotel: bool = false, tenants: bool = true) -> Array[String]:
	return _cfg.kinds_for(fs, reachable, snack, visit, hotel, tenants, _sc)


func _tower_sim(content: Array = ["office", "apartment", "snack_bar"]) -> Simulation:
	var m: TowerModel = SimFixtures.make_tower(4)
	SimFixtures.add_stairs_chain(m, 4)
	m.place("office", Vector2i(20, 2))
	m.place("office", Vector2i(24, 2))
	m.place("office", Vector2i(20, 4))
	var p: Dictionary = PrestigeFixtures.small_dict()
	p["content_types"] = content
	var sim: Simulation = PrestigeFixtures.make_sim(m, p)
	sim.sync_with_model()
	return sim


func _uid(sim: Simulation, x: int, y: int) -> int:
	var pl: TowerModel.Placement = sim.model.placement_at(Vector2i(x, y))
	sim._state_for(pl)
	return pl.uid


func test_config_file_has_every_kind_with_text() -> void:
	for k: String in ["no_route", "failed_trips", "long_waits", "crowding", "long_trips", "turned_away",
			"visits_lost", "visits_gave_up", "failed_checkin", "dirty_unservable", "vacant_unreached", "general"]:
		assert_str(_cfg.headline(k)).is_not_empty()
		assert_str(_cfg.want(k)).is_not_empty()
		assert_int(_cfg.severity(k)).is_between(1, 3)
	assert_str(_cfg.headline("long_waits")).is_equal("Long waits")


func test_long_waits() -> void:
	var fs: FacilityState = _fs()
	fs.wait_minutes = 40.0
	assert_array(_kinds(fs)).is_equal(["long_waits"])


func test_long_trips_and_crowding() -> void:
	var fs: FacilityState = _fs()
	fs.long_stress = 50.0
	assert_array(_kinds(fs)).is_equal(["long_trips"])
	var fs2: FacilityState = _fs()
	fs2.crowd_stress = 50.0
	assert_array(_kinds(fs2)).is_equal(["crowding"])


func test_failed_trips() -> void:
	var fs: FacilityState = _fs()
	fs.failed_trips = 5
	assert_array(_kinds(fs)).is_equal(["failed_trips"])


func test_unreachable_gives_no_route_first_and_suppresses_failed_trips() -> void:
	var fs: FacilityState = _fs()
	fs.failed_trips = 1
	fs.wait_minutes = 40.0
	var k: Array[String] = _kinds(fs, false)
	assert_str(k[0]).is_equal("no_route")
	assert_bool(k.has("failed_trips")).is_false()
	assert_bool(k.has("long_waits")).is_true()


func test_share_and_points_thresholds() -> void:
	var fs: FacilityState = _fs()
	fs.long_stress = 100.0
	fs.crowd_stress = 20.0  # share 0.167 < 0.25
	assert_array(_kinds(fs)).is_equal(["long_trips"])
	var fs2: FacilityState = _fs()
	fs2.crowd_stress = 2.0  # below min_points
	assert_array(_kinds(fs2)).is_equal(["general"])
	var fs3: FacilityState = _fs()
	fs3.long_stress = 50.0
	fs3.crowd_stress = 50.0  # both at 0.5
	assert_int(_kinds(fs3).size()).is_equal(2)


func test_snack_turned_away_ratio() -> void:
	var fs: FacilityState = _fs()
	fs.served = 8
	fs.turned_away = 2  # 0.2
	assert_array(_kinds(fs, true, true, false, false, false)).is_equal(["turned_away"])
	var ok: FacilityState = _fs()
	ok.served = 95
	ok.turned_away = 5  # 0.05
	assert_array(_kinds(ok, true, true, false, false, false)).is_equal(["general"])


func test_visit_counters() -> void:
	var fs: FacilityState = _fs()
	fs.visits_served = 10
	fs.visits_lost = 5
	fs.visits_gave_up = 5
	var k: Array[String] = _kinds(fs, true, false, true, false, false)
	assert_bool(k.has("visits_lost")).is_true()
	assert_bool(k.has("visits_gave_up")).is_true()


func test_hotel_counters() -> void:
	var fs: FacilityState = _fs()
	fs.failed_checkins = 1
	assert_array(_kinds(fs, true, false, false, true, false)).is_equal(["failed_checkin"])
	var d: FacilityState = _fs()
	d.room = FacilityState.Room.DIRTY
	d.unservable = true
	assert_array(_kinds(d, true, false, false, true, false)).is_equal(["dirty_unservable"])


func test_vacant_unreached_and_general_fallback() -> void:
	var fs: FacilityState = _fs()
	fs.occupied = false
	fs.vacancy = FacilityState.Vacancy.UNREACHABLE
	assert_array(_kinds(fs)).is_equal(["vacant_unreached"])
	assert_array(_kinds(_fs())).is_equal(["general"])


func test_old_four_key_last_causes_still_work() -> void:
	var fs: FacilityState = _fs()
	fs.last_causes = {"wait_minutes": 40.0, "long_stress": 0.0, "crowd_stress": 0.0, "failed_trips": 0}
	assert_array(_kinds(fs, true, true, true, true, true)).is_equal(["long_waits"])


func test_last_causes_preferred_over_current() -> void:
	var fs: FacilityState = _fs()
	fs.last_causes = {"long_stress": 50.0}
	fs.wait_minutes = 40.0
	assert_array(_kinds(fs)).is_equal(["long_trips"])


func test_counters_survive_reset_quarter() -> void:
	var fs: FacilityState = _fs()
	fs.served = 8
	fs.turned_away = 2
	fs.failed_checkins = 3
	fs.lost_nights = 1
	fs.visits_lost = 4
	fs.visits_gave_up = 2
	fs.reset_quarter()
	assert_int(fs.turned_away).is_equal(0)
	assert_int(int(fs.last_causes["turned_away"])).is_equal(2)
	assert_int(int(fs.last_causes["served"])).is_equal(8)
	assert_int(int(fs.last_causes["failed_checkins"])).is_equal(3)
	assert_int(int(fs.last_causes["lost_nights"])).is_equal(1)
	assert_int(int(fs.last_causes["visits_lost"])).is_equal(4)
	assert_int(int(fs.last_causes["visits_gave_up"])).is_equal(2)
	assert_array(_kinds(fs, true, true, false, false, false)).is_equal(["turned_away"])


func test_facility_state_save_round_trip_and_old_save() -> void:
	var fs: FacilityState = _fs()
	fs.served = 8
	fs.turned_away = 2
	fs.reset_quarter()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(fs.to_dict()))
	var b := FacilityState.new()
	assert_bool(b.load_dict(saved)).is_true()
	assert_int(int(b.last_causes["turned_away"])).is_equal(2)
	var old: Dictionary = saved.duplicate(true)
	old["last_causes"] = {"wait_minutes": 40.0, "long_stress": 0.0, "crowd_stress": 0.0, "failed_trips": 0}
	var c := FacilityState.new()
	assert_bool(c.load_dict(old)).is_true()
	assert_array(_cfg.kinds_for(c, true, false, false, false, true, _sc)).is_equal(["long_waits"])


func test_complaints_for_grade_and_type_gating() -> void:
	var sim: Simulation = _tower_sim()
	var uid: int = _uid(sim, 20, 2)
	var fs: FacilityState = sim.facility_state(uid)
	fs.wait_minutes = 40.0
	fs.grade = FacilityState.Grade.GREEN
	assert_array(sim.complaints_for(uid)).is_empty()
	fs.grade = FacilityState.Grade.GREY
	assert_array(sim.complaints_for(uid)).is_empty()
	fs.grade = FacilityState.Grade.AMBER
	assert_array(sim.complaints_for(uid)).is_equal(["long_waits"])
	assert_array(sim.complaints_for(99999)).is_empty()
	var other: Simulation = _tower_sim(["snack_bar"])
	var ouid: int = _uid(other, 20, 2)
	other.facility_state(ouid).wait_minutes = 40.0
	other.facility_state(ouid).grade = FacilityState.Grade.RED
	assert_array(other.complaints_for(ouid)).is_empty()


func test_content_complaints_grouping_order_and_determinism() -> void:
	var sim: Simulation = _tower_sim()
	var a: int = _uid(sim, 20, 2)
	var b: int = _uid(sim, 24, 2)
	var c: int = _uid(sim, 20, 4)
	for u: int in [a, b, c]:
		sim.facility_state(u).wait_minutes = 40.0
	sim.facility_state(a).grade = FacilityState.Grade.RED
	sim.facility_state(b).grade = FacilityState.Grade.AMBER
	sim.facility_state(c).grade = FacilityState.Grade.RED
	sim.facility_state(c).wait_minutes = 0.0
	sim.facility_state(c).failed_trips = 5
	var rows: Array[Dictionary] = sim.content_complaints()
	assert_int(rows.size()).is_equal(2)
	# failed_trips: severity 3, 1 red, 1 facility = 33; long_waits: sev 2, 1 red, 2 facilities = 24
	assert_str(rows[0]["kind"]).is_equal("failed_trips")
	assert_int(rows[0]["impact"]).is_equal(33)
	assert_array(rows[0]["floors"]).is_equal([4])
	var w: Dictionary = rows[1]
	assert_str(w["kind"]).is_equal("long_waits")
	assert_int(w["count"]).is_equal(2)
	assert_int(w["red_count"]).is_equal(1)
	assert_int(w["impact"]).is_equal(2 * 10 + 1 * 2 + 2)
	assert_array(w["floors"]).is_equal([2])
	var expect: Array[int] = [a, b]
	expect.sort()
	assert_array(w["uids"]).is_equal(expect)
	assert_str(w["headline"]).is_equal("Long waits")
	assert_str(w["what_they_want"]).is_equal("Add a lift car or an express lift")
	assert_bool(sim.content_complaints() == rows).is_true()


func test_swapped_config_changes_wording() -> void:
	var sim: Simulation = _tower_sim()
	var uid: int = _uid(sim, 20, 2)
	sim.facility_state(uid).wait_minutes = 40.0
	sim.facility_state(uid).grade = FacilityState.Grade.RED
	sim.complaint_cfg = Complaints.from_dict({"kinds": {"long_waits": {"severity": 1, "headline": "Slow lifts",
			"want": "More lifts"}}})
	var rows: Array[Dictionary] = sim.content_complaints()
	assert_str(rows[0]["headline"]).is_equal("Slow lifts")
	assert_str(rows[0]["what_they_want"]).is_equal("More lifts")
	assert_int(rows[0]["impact"]).is_equal(10 + 2 + 1)


func test_nothing_unhappy_gives_empty_report() -> void:
	assert_array(_tower_sim().content_complaints()).is_empty()
