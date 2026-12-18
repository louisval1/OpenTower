extends GdUnitTestSuite
## Utilities Stage B part 1 (design/quick-specs/utilities-b-supply-demand.md s2, s4, s6): counters, EWMA,
## grace and ramp, severity, Shortage Report, save round-trip. Story type: Logic (BLOCKING).

func _cfg(over: Dictionary = {}) -> SupplyDemandConfig:
	var d: Dictionary = {"fill_alpha": 0.5, "need_grace_days": 3, "ramp_days": 4, "watch_fill": 0.9,
			"report_rows_max": 8,
			"weights": {"office": {"meals": 0.6, "lift": 0.2}, "hotel": {"clean": 0.25, "lift": 0.15}}}
	d.merge(over, true)
	return SupplyDemandConfig.from_dict(d)


## One office day: `dem` lunches demanded, `srv` served.
func _day(sd: SupplyDemand, uid: int, day: int, dem: int, srv: int, need: String = "meals", kind: String = "office") -> void:
	sd.count_demand(uid, kind, need, dem)
	sd.count_served(uid, kind, need, srv)
	sd.daily_update(day, true)


func test_config_loads_default_file() -> void:
	var c: SupplyDemandConfig = SupplyDemandConfig.load_default()
	assert_bool(c.loaded).is_true()
	assert_array(c.errors).is_empty()
	assert_float(c.weight("office", "meals")).is_equal(0.6)
	assert_bool(c.lift_in_effects).is_false()


func test_worked_example_eleven_offices_one_bar() -> void:
	var sd := SupplyDemand.new(_cfg())
	for day: int in range(1, 30):
		_day(sd, 1, day, 22, 15)
	var r: SupplyDemand.Rec = sd.record(1, "meals")
	assert_float(r.last_fill).is_equal_approx(0.682, 0.001)
	assert_float(r.fill_s).is_equal_approx(0.682, 0.005)
	assert_float(sd.shortage_u(1)).is_equal_approx(0.191, 0.005)


func test_ewma_starts_at_one() -> void:
	var sd := SupplyDemand.new(_cfg())
	_day(sd, 1, 1, 10, 0)
	assert_float(sd.record(1, "meals").fill_s).is_equal_approx(0.5, 0.0001)
	_day(sd, 1, 2, 10, 10)
	assert_float(sd.record(1, "meals").fill_s).is_equal_approx(0.75, 0.0001)


func test_below_min_demand_counts_as_full() -> void:
	var sd := SupplyDemand.new(_cfg())
	_day(sd, 1, 1, 0, 0)
	assert_float(sd.record(1, "meals").fill_s).is_equal(1.0)


func test_grace_and_ramp_timing() -> void:
	var sd := SupplyDemand.new(_cfg())
	var expect: Array[float] = [0.0, 0.0, 0.0, 0.25, 0.5, 0.75, 1.0, 1.0]
	for i: int in range(expect.size()):
		_day(sd, 1, i + 1, 10, 5)
		assert_float(sd.scale(sd.record(1, "meals"))).is_equal_approx(expect[i], 0.0001)


func test_recovery_resets_streak_at_once() -> void:
	var sd := SupplyDemand.new(_cfg())
	for i: int in range(6):
		_day(sd, 1, i + 1, 10, 5)
	assert_int(sd.record(1, "meals").c).is_equal(6)
	for i: int in range(3):  # fill 1.0 pulls fill_s back above 0.9 after a few days
		_day(sd, 1, 7 + i, 10, 10)
	assert_int(sd.record(1, "meals").c).is_equal(0)
	assert_float(sd.scale(sd.record(1, "meals"))).is_equal(0.0)


func test_severity_thresholds() -> void:
	var sd := SupplyDemand.new(_cfg())
	var r := SupplyDemand.Rec.new()
	r.fill_s = 0.95
	assert_int(sd.severity(r)).is_equal(0)
	r.fill_s = 0.8
	r.c = 2
	assert_int(sd.severity(r)).is_equal(1)
	r.c = 3
	assert_int(sd.severity(r)).is_equal(2)
	r.c = 0
	r.fill_s = 0.59
	assert_int(sd.severity(r)).is_equal(2)
	r.fill_s = 0.29
	assert_int(sd.severity(r)).is_equal(3)


func test_lift_excluded_from_u_but_in_report() -> void:
	var sd := SupplyDemand.new(_cfg())
	for i: int in range(10):
		_day(sd, 1, i + 1, 10, 0, "lift")
	assert_float(sd.shortage_u(1)).is_equal(0.0)
	assert_int(sd.build_report({1: {"floor": 2, "people": 2}}).size()).is_equal(1)
	var sd2 := SupplyDemand.new(_cfg({"lift_in_effects": true}))
	for i: int in range(10):
		_day(sd2, 1, i + 1, 10, 0, "lift")
	assert_float(sd2.shortage_u(1)).is_greater(0.15)


func test_meals_inactive_without_snack_bar() -> void:
	var sd := SupplyDemand.new(_cfg())
	for i: int in range(10):
		sd.count_demand(1, "office", "meals", 10)
		sd.daily_update(i + 1, false)
	assert_float(sd.shortage_u(1)).is_equal(0.0)
	assert_float(sd.record(1, "meals").fill_s).is_equal(1.0)


func test_out_of_reach_stays_out_of_effects() -> void:
	var sd := SupplyDemand.new(_cfg())
	for i: int in range(10):
		sd.count_demand(1, "office", "meals", 10)
		for k: int in range(10):
			sd.reclassify_unreach(1, "office")
		sd.daily_update(i + 1, true)
	assert_float(sd.shortage_u(1)).is_equal(0.0)
	assert_int(sd.record(1, "meals").last_unreach).is_equal(10)
	var sd2 := SupplyDemand.new(_cfg({"count_out_of_reach_in_effects": true}))
	for i: int in range(10):
		sd2.count_demand(1, "office", "meals", 10)
		for k: int in range(10):
			sd2.reclassify_unreach(1, "office")
		sd2.daily_update(i + 1, true)
	assert_float(sd2.shortage_u(1)).is_greater(0.3)


func test_report_sorted_capped_and_shaped() -> void:
	var sd := SupplyDemand.new(_cfg({"report_rows_max": 2}))
	var info: Dictionary = {}
	# office meals short (many people), hotel clean short, office lift short
	for day: int in range(1, 5):
		sd.count_demand(1, "office", "meals", 10)
		sd.count_demand(2, "hotel", "clean", 10)
		sd.count_demand(1, "office", "lift", 10)
		sd.daily_update(day, true)
	info = {1: {"floor": 3, "people": 20}, 2: {"floor": 5, "people": 2}}
	var rows: Array[Dictionary] = sd.build_report(info)
	assert_int(rows.size()).is_equal(2)
	assert_str(rows[0]["need_id"]).is_equal("meals")
	for k: String in ["need_id", "class", "severity", "affected", "amount", "reach_floors", "root_cause",
			"since_day", "trend", "fix"]:
		assert_bool(rows[0].has(k)).is_true()
	assert_str(rows[0]["fix"]["build_id"]).is_equal("snack_bar")
	assert_str(rows[0]["caused_by"]).is_equal("lift")  # same floor, lift row present
	var all: Array[Dictionary] = SupplyDemand.new(_cfg()).build_report(info)
	assert_int(all.size()).is_equal(0)


func test_report_nine_rows_in_eight_out() -> void:
	var sd := SupplyDemand.new(_cfg({"weights": {"a": {"meals": 0.3}, "b": {"meals": 0.3}, "c": {"meals": 0.3},
			"d": {"meals": 0.3}, "e": {"meals": 0.3}, "f": {"meals": 0.3}, "g": {"meals": 0.3},
			"h": {"meals": 0.3}, "i": {"meals": 0.3}}}))
	var info: Dictionary = {}
	var kinds: Array[String] = ["a", "b", "c", "d", "e", "f", "g", "h", "i"]
	for i: int in range(kinds.size()):
		sd.count_demand(i + 1, kinds[i], "meals", 10)
		info[i + 1] = {"floor": i + 2, "people": i + 1}
	sd.daily_update(1, true)
	sd.daily_update(2, true)
	var rows: Array[Dictionary] = sd.build_report(info)
	assert_int(rows.size()).is_equal(8)
	assert_str(rows[0]["class"]).is_equal("i")  # most people first


func test_save_round_trip_and_determinism() -> void:
	var a := SupplyDemand.new(_cfg())
	var b := SupplyDemand.new(_cfg())
	for day: int in range(1, 6):
		_day(a, 2, day, 10, 4)
		_day(a, 1, day, 7, 6, "lift")
		_day(b, 2, day, 10, 4)
		_day(b, 1, day, 7, 6, "lift")
	assert_dict(a.to_dict()).is_equal(b.to_dict())
	var json: Variant = JSON.parse_string(JSON.stringify(a.to_dict()))
	var c := SupplyDemand.new(_cfg())
	assert_bool(c.load_dict(json as Dictionary)).is_true()
	assert_float(c.record(2, "meals").fill_s).is_equal(a.record(2, "meals").fill_s)
	assert_int(c.record(2, "meals").c).is_equal(a.record(2, "meals").c)
	_day(a, 2, 6, 10, 4)
	_day(c, 2, 6, 10, 4)
	assert_str(JSON.stringify(a.to_dict())).is_equal(JSON.stringify(c.to_dict()))


func test_load_rejects_malformed() -> void:
	var c := SupplyDemand.new(_cfg())
	assert_bool(c.load_dict({"x": {"needs": {}}})).is_false()
	assert_bool(c.load_dict({"1": {"kind": "office", "needs": {"bogus": {}}}})).is_false()
