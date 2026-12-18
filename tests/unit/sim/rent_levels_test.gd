extends GdUnitTestSuite
## Rent levels (spec m5 3.9 / FR1): table, setter, income, start stress, demand. Story type: Logic.


func test_level_table_and_normal_neutral() -> void:
	var r: RentLevels = RentLevels.load_default()
	assert_array(r.validate()).is_empty()
	assert_float(r.income("low")).is_equal(0.75)
	assert_float(r.income("normal")).is_equal(1.0)
	assert_float(r.income("high")).is_equal(1.3)
	assert_float(r.start_stress("low")).is_equal(-4.0)
	assert_float(r.start_stress("normal")).is_equal(0.0)
	assert_float(r.start_stress("high")).is_equal(10.0)
	assert_float(r.demand("low")).is_equal(1.15)
	assert_float(r.demand("high")).is_equal(0.8)
	assert_bool(r.income("low") < r.income("normal") and r.income("normal") < r.income("high")).is_true()


func test_setter_validation_signal_and_versions() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var office: int = NeighbourFixtures.put(m, "office", 40, 1)
	var stairs: int = NeighbourFixtures.put(m, "stairs", 80, 0)
	assert_str(m.rent_level(office)).is_equal("normal")
	var seen: Array = []
	m.rent_level_changed.connect(func(uid: int, level: String) -> void: seen.append([uid, level]))
	var version: int = m.version
	var econ: int = m.econ_version
	assert_bool(m.can_undo()).is_true()
	assert_bool(m.set_rent_level(office, "extreme")).is_false()
	assert_bool(m.set_rent_level(stairs, "high")).is_false()  # earns nothing
	assert_bool(m.set_rent_level(9999, "high")).is_false()
	assert_int(m.econ_version).is_equal(econ)
	assert_bool(m.set_rent_level(office, "high")).is_true()
	assert_str(m.rent_level(office)).is_equal("high")
	assert_int(m.version).is_equal(version)  # no re-plan
	assert_int(m.econ_version).is_equal(econ + 1)
	assert_bool(m.can_undo()).is_false()
	assert_array(seen).is_equal([[office, "high"]])
	assert_bool(m.set_rent_level(office, "normal")).is_true()
	assert_str(m.rent_level(office)).is_equal("normal")


func test_office_income_high_with_one_like() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var office: int = NeighbourFixtures.put(m, "office", 40, 1)
	NeighbourFixtures.put(m, "clinic", 52, 1)  # +1 like, gap 3
	var sim: Simulation = NeighbourFixtures.sim(m)
	assert_float(sim.neighbour_dl(office).y).is_equal(1.0)
	assert_bool(sim.set_rent_level(office, "high")).is_true()
	assert_int(roundi(5000.0 * sim.rent_income(office) * sim.rent_mult_n(office))).is_equal(6695)
	sim.set_rent_level(office, "normal")
	assert_int(roundi(5000.0 * sim.rent_income(office) * sim.rent_mult_n(office))).is_equal(5150)
	sim.set_rent_level(office, "low")
	assert_int(roundi(5000.0 * sim.rent_income(office) * sim.rent_mult_n(office))).is_equal(3863)


func _run_quarter_rent(level: String) -> int:
	var m: TowerModel = NeighbourFixtures.tower(1)
	var office: int = NeighbourFixtures.put(m, "office", 40, 1)
	NeighbourFixtures.put(m, "stairs", 60, 0)
	var sim: Simulation = NeighbourFixtures.sim(m)
	m.set_rent_level(office, level)
	var rents: Array[int] = []
	sim.quarter_settled.connect(func(_q: int, ledger: Ledger) -> void: rents.append(ledger.rent))
	while rents.is_empty():
		sim.step_minute()
	return rents[0]


func test_quarter_rent_scales_with_level_monotonic() -> void:
	var low: int = _run_quarter_rent("low")
	var normal: int = _run_quarter_rent("normal")
	var high: int = _run_quarter_rent("high")
	assert_int(normal).is_greater(0)
	assert_bool(low < normal and normal < high).is_true()
	assert_int(absi(high * 5000 - normal * 6500)).is_less(5000 * 4)  # integer rounding only


func test_start_stress_by_level_clamped_at_zero() -> void:
	var results: Dictionary = {}
	for level: String in ["low", "normal", "high"]:
		var m: TowerModel = NeighbourFixtures.tower(1)
		var office: int = NeighbourFixtures.put(m, "office", 40, 1)
		NeighbourFixtures.put(m, "stairs", 60, 0)
		m.set_rent_level(office, level)
		var sim: Simulation = NeighbourFixtures.sim(m)
		var fs: FacilityState = sim.facility_state(office)
		while fs == null or not fs.occupied:  # first move-in happens 10-30 min after the build
			sim.step_minute()
			fs = sim.facility_state(office)
			assert_int(sim.clock.minute).is_less(sim.config.minutes_per_day)
		results[level] = sim.person(fs.tenants[0]).stress
	assert_float(results["low"] as float).is_equal(0.0)
	assert_float(results["normal"] as float).is_equal(0.0)
	assert_float(results["high"] as float).is_equal(10.0)


func test_demand_multiplier_in_visit_formula() -> void:
	var fsim: FacilitySim = FacilitySim.from_def(NeighbourFixtures.catalog().get_def("bistro"))
	var cfg: SimConfig = SimFixtures.make_config()
	var normal: int = VisitModel.v_day(fsim, 1300.0, false, FacilityState.Grade.GREEN, 1.0, cfg)
	var high: int = VisitModel.v_day(fsim, 1300.0, false, FacilityState.Grade.GREEN, 1.0, cfg, 1.0, 0.8)
	var low: int = VisitModel.v_day(fsim, 1300.0, false, FacilityState.Grade.GREEN, 1.0, cfg, 1.0, 1.15)
	assert_int(normal).is_equal(20)
	assert_int(high).is_equal(16)
	assert_int(low).is_equal(22)


func test_sold_apartment_never_reprices() -> void:
	var m: TowerModel = NeighbourFixtures.tower(1)
	var apt: int = NeighbourFixtures.put(m, "apartment", 40, 1)
	NeighbourFixtures.put(m, "stairs", 60, 0)
	var sim: Simulation = NeighbourFixtures.sim(m)
	SimFixtures.run_to(sim, 1, sim.config.tenant_check_minute + 1)
	var sales: int = sim.settlement.current.apartment_sales
	assert_int(sales).is_equal(42000)
	sim.set_rent_level(apt, "high")
	SimFixtures.run_to(sim, 2, sim.config.tenant_check_minute + 1)
	assert_bool(sim.facility_state(apt).sold).is_true()
	assert_int(sim.settlement.current.apartment_sales).is_equal(sales)


## Mean tenant stress (recovery included) of a one-office tower at `hour` on `day`.
func _tenant_stress_at(level: String, day: int, hour: int) -> float:
	var m: TowerModel = NeighbourFixtures.tower(1)
	var office: int = NeighbourFixtures.put(m, "office", 40, 1)
	NeighbourFixtures.put(m, "stairs", 60, 0)
	m.set_rent_level(office, level)
	var sim: Simulation = NeighbourFixtures.sim(m)
	SimFixtures.run_to(sim, day, hour * 60)
	var fs: FacilityState = sim.facility_state(office)
	assert_bool(fs.occupied).is_true()
	var sum: float = 0.0
	for t: int in fs.tenants:
		sum += sim.current_stress(sim.person(t), sim.clock.time_minutes())
	return sum / float(fs.tenants.size())


func test_stress_monotonic_by_level_on_later_days() -> void:
	var cfg: SimConfig = SimFixtures.make_config()
	for day: int in range(1, 8):
		if cfg.is_weekend(day):
			continue  # at home all day: 3/h recovery erases the +10 by the afternoon
		for hour: int in [7, 17]:
			var low: float = _tenant_stress_at("low", day, hour)
			var normal: float = _tenant_stress_at("normal", day, hour)
			var high: float = _tenant_stress_at("high", day, hour)
			assert_bool(low <= normal and normal < high).override_failure_message(
				"day %d %02d:00 low=%s normal=%s high=%s" % [day, hour, low, normal, high]).is_true()


func test_relet_delay_by_level() -> void:
	var m: TowerModel = NeighbourFixtures.tower(1)
	var office: int = NeighbourFixtures.put(m, "office", 40, 1)
	var sim: Simulation = NeighbourFixtures.sim(m)
	sim.config.relet_days = 10
	assert_int(sim.relet_delay_days(office)).is_equal(10)  # normal unchanged
	sim.set_rent_level(office, "low")
	assert_int(sim.relet_delay_days(office)).is_equal(9)  # round(10 / 1.15)
	sim.set_rent_level(office, "high")
	assert_int(sim.relet_delay_days(office)).is_equal(13)  # round(10 / 0.8) = 12.5 -> 13
	sim.config.relet_days = 0
	assert_int(sim.relet_delay_days(office)).is_equal(0)
