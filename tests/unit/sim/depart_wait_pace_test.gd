extends GdUnitTestSuite
## Two-clock pace: a shaft facility's door hold is authored in screen seconds (`depart_wait_screen_s`) and
## converted via G; it must always cover boarding at least one rider. Story type: Logic (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"


func _shaft_kinds() -> Array[FacilityDef]:
	var out: Array[FacilityDef] = []
	var cat: FacilityCatalog = FacilityCatalog.load_from_file(CATALOG_PATH)
	for id: String in ["lift", "express_lift", "service_lift"]:
		var d: FacilityDef = cat.get_def(id)
		assert_object(d).is_not_null()
		out.append(d)
	return out


func test_screen_seconds_convert_via_g() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var fs: FacilitySim = FacilitySim.new()
	fs.depart_wait_screen_s = 0.4
	fs.default_depart_wait_s = 10
	assert_int(LiftSystem.depart_wait_for(fs, cfg)).is_equal(roundi(0.4 * cfg.pace_g))
	assert_int(roundi(0.4 * 288.0)).is_equal(115)


func test_legacy_value_when_pace_inactive_or_unset() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var fs: FacilitySim = FacilitySim.new()
	fs.default_depart_wait_s = 10
	assert_int(LiftSystem.depart_wait_for(fs, cfg)).is_equal(10)  # no screen value
	fs.depart_wait_screen_s = 0.4
	cfg.pace_active = false
	assert_int(LiftSystem.depart_wait_for(fs, cfg)).is_equal(10)  # pace inactive: legacy game seconds


func test_depart_wait_covers_boarding_one_rider_for_every_lift_kind() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	assert_bool(cfg.pace_active).is_true()
	var lc: LiftConfig = cfg.lifts
	var board_ticks: int = ceili(1000.0 / float(lc.board_milli))
	for d: FacilityDef in _shaft_kinds():
		var fs: FacilitySim = FacilitySim.from_def(d)
		var wait_s: int = LiftSystem.depart_wait_for(fs, cfg)
		if wait_s < 0:
			wait_s = lc.default_depart_wait_s
		var wait_ticks: int = lc.seconds_to_ticks(wait_s)
		assert_bool(wait_ticks >= board_ticks + 1).override_failure_message(
				"%s depart wait %d ticks < boarding %d ticks + margin" % [d.id, wait_ticks, board_ticks]).is_true()


func test_express_wait_is_shorter_than_local() -> void:
	var cfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	var cat: FacilityCatalog = FacilityCatalog.load_from_file(CATALOG_PATH)
	var ex: int = LiftSystem.depart_wait_for(FacilitySim.from_def(cat.get_def("express_lift")), cfg)
	assert_bool(ex > 0 and ex < cfg.lifts.default_depart_wait_s).is_true()
