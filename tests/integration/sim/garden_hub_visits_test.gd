extends GdUnitTestSuite
## QA7 BUG-H3: sky garden and transit hub visits must actually happen in a big tower. Root cause: the fixed
## visitors_max_concurrent (40) saturated at population ~600 (pull 2.0), so every garden visit was deferred past
## its window; the cap now scales with VisitModel.pull (Simulation.visitor_cap).
## Deterministic prebuilt tower: 60 floors, sky lobbies, express lift, offices for population, garden on floor 50+.
## Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const R := TowerModel.Result
const TOP: int = 60
const DAYS: int = 5
const WARMUP_DAYS: int = 20

var _model: TowerModel
var _sim: Simulation


func _setup() -> void:
	_model = TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	_model.tier = 5
	_model.funds = 400000000
	for f: int in range(1, TOP + 1):
		_model.place_many("floor", TowerFixtures.row(30, f, 60))
	for f2: int in [15, 30, 45, 60]:
		assert_int(_model.place_sky_run("sky_lobby", TowerFixtures.row(60, f2, 20))).is_equal(R.OK)
	assert_int(_model.place_shaft("express_lift", Vector2i(70, 0), TOP + 1)).is_equal(R.OK)
	for z: int in range(0, TOP, 15):  # local lifts, one per sky zone (alternating columns: a shared floor cell would be OCCUPIED)
		assert_int(_model.place_shaft("lift", Vector2i(64 if (z / 15) % 2 == 0 else 60, z), 16)).is_equal(R.OK)
	assert_int(_model.place("sky_garden", Vector2i(30, 52))).is_equal(R.OK)
	for f3: int in range(1, 50):
		if f3 in [15, 30, 45]:
			continue
		for ox: int in [30, 39, 48, 79]:
			assert_int(_model.place("office", Vector2i(ox, f3))).override_failure_message("office %d,%d" % [ox, f3]).is_equal(R.OK)
	_sim = UtilityOff.apply(Simulation.new(_model, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file(PRESTIGE_PATH)))


func _garden() -> TowerModel.Placement:
	for pl: TowerModel.Placement in _model.placements():
		if pl.def_id == "sky_garden":
			return pl
	return null


func test_sky_garden_visits_happen_in_a_big_tower() -> void:
	_setup()
	var g: TowerModel.Placement = _garden()
	for pl: TowerModel.Placement in _model.placements():
		if pl.def_id == "express_lift":
			print("GARDEN stops ", pl.config.get("stops"), " has ", _model.garden_has_express_stop(g), " reach ", _sim.planner.is_reachable_from_street(g))
	assert_int(_sim.reached_gardens().size()).is_equal(1)
	var occupied_peak: int = 0
	var mpd: int = _sim.config.minutes_per_day
	for w: int in range(WARMUP_DAYS * mpd):  # tenants move in and the census grows
		_sim.step_minute()
	var day0: int = _sim.clock.minute / mpd
	var served: int = 0
	var wanted: int = 0
	var deferred: int = 0
	for i: int in range(DAYS * mpd):
		_sim.step_minute()
		var day: int = day0 + i / mpd
		var tm: int = i % mpd
		var fs: FacilityState = _sim.facility_state(g.uid)  # quarter counters reset at settlement: keep the peaks
		served = maxi(served, fs.visits_served)
		wanted = maxi(wanted, fs.wanted)
		deferred = maxi(deferred, fs.visits_deferred)
		if not _sim.config.is_weekend(day) and tm >= 1020 and tm <= 1260 and tm % 10 == 0:
			var n: int = 0
			for pu: int in _sim._persons:
				var pp: Person = _sim._persons[pu]
				if pp.role == "visitor" and pp.home_uid == g.uid and pp.guest_phase == 2:
					n += 1
			occupied_peak = maxi(occupied_peak, n)
	print("GARDEN pop ", _sim.population(), " wanted ", wanted, " served ", served, " defer ", deferred, " peak ", occupied_peak, " cap ", _sim.visitor_cap())
	assert_int(_sim.population()).is_greater(200)
	assert_int(served).is_greater(0)
	assert_int(occupied_peak).is_greater(0)
	assert_int(deferred).is_less(maxi(wanted / 10, 1))


## Transit Hub (below ground, top floor -1) now also takes day visitors: reachable via a basement stair,
## visits happen in both weekday windows and book visit income.
func test_transit_hub_visits_happen_and_book_income() -> void:
	var m := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	m.tier = 4
	m.funds = 100000000
	for f: int in range(-1, -4, -1):  # top-down: each basement slab needs the one above
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	m.place_many("floor", TowerFixtures.row(30, 1, 60))
	assert_int(m.place("stairs", Vector2i(32, -1))).is_equal(R.OK)  # -1 up to the lobby
	assert_int(m.place("transit_hub", Vector2i(60, -1))).is_equal(R.OK)
	for ox: int in [30, 39, 48, 57, 66, 75]:
		assert_int(m.place("office", Vector2i(ox, 1))).is_equal(R.OK)
	var sim: Simulation = UtilityOff.apply(Simulation.new(m, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file(PRESTIGE_PATH)))
	assert_int(sim.reached_hubs().size()).is_equal(1)
	var hub: TowerModel.Placement = sim.reached_hubs()[0]
	var visit_sales: Array[int] = [0]
	sim.quarter_settled.connect(func(_q: int, l: Ledger) -> void: visit_sales[0] += l.visit_sales)
	var mpd: int = sim.config.minutes_per_day
	var served: int = 0
	var wanted: int = 0
	var peak: int = 0
	for i: int in range(DAYS * mpd):
		sim.step_minute()
		var fs: FacilityState = sim.facility_state(hub.uid)
		if fs == null:
			continue  # the visit state is created by the first daily roll
		served = maxi(served, fs.visits_served)
		wanted = maxi(wanted, fs.wanted)
		if i % 5 == 0:
			var n: int = 0
			for pu: int in sim._persons:
				var pp: Person = sim._persons[pu]
				if pp.role == "visitor" and pp.home_uid == hub.uid and pp.guest_phase == 2:
					n += 1
			peak = maxi(peak, n)
	print("HUB wanted ", wanted, " served ", served, " peak ", peak, " visit_sales ", visit_sales[0])
	assert_int(served).is_greater(0)
	assert_int(peak).is_greater(0)
	assert_int(visit_sales[0]).is_greater(0)


func _hub_tower(with_stairs: bool) -> Simulation:
	var m := TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	m.tier = 4
	m.funds = 100000000
	for f: int in range(-1, -4, -1):
		m.place_many("floor", TowerFixtures.row(30, f, 60))
	m.place_many("floor", TowerFixtures.row(30, 1, 60))
	if with_stairs:
		assert_int(m.place("stairs", Vector2i(32, -1))).is_equal(R.OK)
	assert_int(m.place("transit_hub", Vector2i(60, -1))).is_equal(R.OK)
	return UtilityOff.apply(Simulation.new(m, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file(PRESTIGE_PATH)))


## A reached Transit Hub (base floor -3, top floor -1) counts its parking spaces; an unreached one does not.
## The reach rule is _build_reached (top floor for hubs), not the base-cell check.
func test_reached_hub_spaces_raise_park_multiplier_and_fee() -> void:
	var reached: Simulation = _hub_tower(true)
	var cut_off: Simulation = _hub_tower(false)
	assert_int(reached.reached_hubs().size()).is_equal(1)
	assert_int(cut_off.reached_hubs().size()).is_equal(0)
	reached._roll_visits(0)
	cut_off._roll_visits(0)
	assert_float(cut_off._park_mult).is_equal(1.0)
	assert_int(cut_off._park_fee).is_equal(0)
	assert_float(reached._park_mult).is_greater(1.0)
	assert_int(reached._park_fee).is_greater(0)
	var hub: TowerModel.Placement = reached.reached_hubs()[0]
	reached.refresh_reachability()
	cut_off.refresh_reachability()
	assert_bool(reached.is_facility_reachable(hub.uid)).is_true()
	assert_bool(cut_off.is_facility_reachable(cut_off.model.placements()[-1].uid)).is_false()
