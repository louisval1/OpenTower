extends GdUnitTestSuite
## Regression: consecutive walking legs overlap by up to a minute, and the old LEG_END released the
## person's *current* bucket instead of its own leg's, so the earlier bucket's count leaked forever and
## crowd stress grew without bound. Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const QUIET_MINUTE: int = 240  ## 04:00, everyone is at home or offsite (first arrivals walk in from about 05:00)


func _build() -> Simulation:
	var model := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	model.funds = 5000000
	var lobby: Array[Vector2i] = []
	for x: int in range(60):
		lobby.append(Vector2i(x, 0))
	model.place_many("lobby", lobby)
	for f: int in range(0, 10):
		if f > 0:
			var cells: Array[Vector2i] = []
			for x2: int in range(60):
				cells.append(Vector2i(x2, f))
			model.place_many("floor", cells)
		model.place("lift", Vector2i(10, f))
		if f > 0:
			if f in [3, 6]:
				model.place("snack_bar", Vector2i(14, f))
			for ox: int in [28, 38, 48]:
				model.place("office", Vector2i(ox, f))
	return UtilityOff.apply(Simulation.new(model, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file(PRESTIGE_PATH)))


func _counted(sim: Simulation) -> int:
	var n: int = 0
	for key: Variant in sim.crowd._counts:
		n += int(sim.crowd._counts[key])
	return n


func _held(sim: Simulation) -> int:
	var n: int = 0
	for uid: int in sim._persons:
		n += (sim._persons[uid] as Person).buckets.size()
	return n


func test_crowd_counts_match_buckets_held_after_several_days() -> void:
	var sim: Simulation = _build()
	var mpd: int = sim.config.minutes_per_day
	var peak_pop: int = 0
	# The clock starts at start_minute_of_day (06:00), not 00:00, so sample on the clock's own minute of
	# day: indexing by loop counter landed at 11:01, when lunch walkers are legitimately mid-leg.
	var last_quiet_minute: int = 5 * mpd + QUIET_MINUTE
	var steps: int = 0
	while sim.clock.minute < last_quiet_minute or steps == 0:
		sim.step_minute()
		steps += 1
		if sim.clock.minute % mpd == QUIET_MINUTE and sim.clock.minute > mpd:
			peak_pop = maxi(peak_pop, sim.population())
			assert_int(_counted(sim)).is_equal(_held(sim))
	assert_int(peak_pop).is_greater(0)
	assert_int(_counted(sim)).is_equal(0)
