extends GdUnitTestSuite
## Lift editor depart-wait override under the two-clock pace (design/quick-specs/two-clock-pace.md R5).
## Screen seconds, 0.1 s steps, min = board one rider + 1 tick, max 2 s; legacy 0-60 game s when pace is inactive.

const R := TowerModel.Result


func _world() -> Dictionary:
	var cfg: SimConfig = SimConfig.load_from_file("res://assets/data/simulation.json")
	var m: TowerModel = SimFixtures.make_tower(5)
	var sys: LiftSystem = LiftSystem.new(m, cfg)
	return {"model": m, "sys": sys, "cfg": cfg}


func test_pace_limits_derived_from_board_time() -> void:
	var w: Dictionary = _world()
	var m: TowerModel = w["model"] as TowerModel
	var cfg: SimConfig = w["cfg"] as SimConfig
	assert_bool(cfg.pace_active).is_true()
	assert_float(m.depart_pace_g).is_equal_approx(288.0, 0.001)
	# board_s 19.2 -> 4 ticks, +1 tick = 25 game s = 0.087 screen s -> 0.1 screen s
	assert_float(m.depart_pace_min_screen_s()).is_equal_approx(0.1, 0.0001)
	assert_int(m.depart_pace_min_s).is_equal(29)
	assert_int(m.depart_pace_max_s).is_equal(576)
	assert_bool(m.depart_pace_min_s >= 25).is_true()


func test_legacy_when_pace_inactive() -> void:
	var m: TowerModel = SimFixtures.make_tower(5)
	assert_float(m.depart_pace_g).is_equal(0.0)
	assert_int(m.set_shaft_depart_wait_screen(1, 0.5)).is_equal(R.INVALID_VALUE)


func test_screen_override_converts_and_validates() -> void:
	var m: TowerModel = SimFixtures.make_tower(5)
	var sys: LiftSystem = LiftSystem.new(m, SimConfig.load_from_file("res://assets/data/simulation.json"))
	var uid: int = LiftFixtures.place(m, LiftFixtures.SHAFT_X, 6)
	assert_int(m.set_shaft_depart_wait_screen(uid, 0.0)).is_equal(R.INVALID_VALUE)   # below minimum
	assert_int(m.set_shaft_depart_wait_screen(uid, 2.1)).is_equal(R.INVALID_VALUE)   # above 2 s
	assert_int(m.set_shaft_depart_wait_screen(uid, 0.55)).is_equal(R.INVALID_VALUE)  # off the 0.1 s grid
	assert_int(m.set_shaft_depart_wait(uid, 10)).is_equal(R.INVALID_VALUE)           # legacy 10 game s is too short
	assert_int(m.set_shaft_depart_wait_screen(uid, 0.1)).is_equal(R.OK)
	assert_int(int(m.shaft_config(uid)["depart_wait_s"])).is_equal(29)
	assert_int(m.set_shaft_depart_wait_screen(uid, 2.0)).is_equal(R.OK)
	assert_int(int(m.shaft_config(uid)["depart_wait_s"])).is_equal(576)
	assert_object(sys).is_not_null()


func test_minimum_override_boards_before_doors_close() -> void:
	var m: TowerModel = SimFixtures.make_tower(5)
	var sys: LiftSystem = LiftSystem.new(m, SimConfig.load_from_file("res://assets/data/simulation.json"))
	var uid: int = LiftFixtures.place(m, LiftFixtures.SHAFT_X, 6)
	assert_int(m.set_shaft_depart_wait_screen(uid, m.depart_pace_min_screen_s())).is_equal(R.OK)
	sys.sync()
	var sh: LiftShaft = sys.shaft(uid)
	# the stored wait covers at least one boarding plus one tick
	assert_int(sys.cfg.seconds_to_ticks(float(sh.depart_wait_s))).is_greater_equal(5)
