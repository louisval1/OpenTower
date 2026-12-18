extends GdUnitTestSuite
## Deterministic headless session of the 61-floor sky lobby tower (design/quick-specs/m5-tier3-facilities.md
## section 7). PREBUILT-TOWER FIXTURE (as tier3_session_test.gd): the whole recipe tower is placed in one stage
## at quarter 0 with funds preset to 40,000,000 and the model tier forced to 3 while placing; the fixture also
## sets tier_state.current = 3 (tier IV is never awarded because Size < 4,000), then the real simulation runs.
## Recipe deviations from the spec text (placement conflicts only): the slab runs x 16-113 on every floor
## (car park x 100, service lift x 104, recycling plant x 81-104 need it); floor 31 stays empty (the cinema
## on floor 30 is two floors tall); hotel floors hold 15 rooms (7 left, 8 right).
## Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const TOP: int = 60
const LOT: int = 120
const SLAB_X0: int = 16
const SLAB_X1: int = 113
const SKY_X: int = 40
const SKY_W: int = 34
const SKY_FLOORS: Array[int] = [15, 30, 45, 60]
const START_FUNDS: int = 40000000
const QUARTERS: int = 5
const RUNTIME_GUARD_MSEC: int = 90000
## Peak-window wait bound in game seconds: the old 60 s screen-experience bound x19.2 (two-clock pace,
## design/quick-specs/two-clock-occupancy-gates.md wait gates; matches the tier III gate 1,150).
const WAIT_BOUND_GAME_S: float = 60.0 * 19.2
const EXPRESS_XS: Array[int] = [52, 58]
const EXPRESS_CARS: int = 8
## Local zone shafts: [x, bottom floor, top floor, cars].
const LOCALS: Array[Array] = [[44, 0, 15, 8], [48, 30, 45, 8], [64, 15, 30, 8], [68, 45, 60, 8]]
const OFFICE_XS: Array[int] = [16, 25, 34, 72, 81, 90]
const APT_XS: Array[int] = [16, 30, 72, 86]
const APT_FLOORS: Array[int] = [20, 21, 22, 23, 24, 25]
const HOTEL_FLOORS: Array[int] = [26, 27]
const SERVICE_FLOOR: int = 28
const CLINIC_FLOOR: int = 29
const RECYCLING_FLOOR: int = 59
const SERVICE_X: int = 104
const STAIRS_X: int = 108

var _model: TowerModel
var _sim: Simulation
var _trace: Array[Dictionary] = []
var _ledgers: Array[Ledger] = []
var _failed_by_q: Array[int] = []
var _served: Dictionary = {}
var _stress_sum: float = 0.0
var _stress_n: int = 0
## 20:00 weekday stress sums of the neighbour pair (floor 58 x34 quiet, floor 59 x72 under the plant) and sample count.
var _s58_sum: float = 0.0
var _s59_sum: float = 0.0
var _s_pair_n: int = 0
var _stress_from_day: int = 0
var _shaft_waits: Array[String] = []


func _special_floor(f: int) -> bool:
	return f in SKY_FLOORS or f in APT_FLOORS or f in HOTEL_FLOORS or f == SERVICE_FLOOR \
			or f == CLINIC_FLOOR or f == 31


func _put(def_id: String, x: int, f: int) -> void:
	assert_int(_model.place(def_id, Vector2i(x, f))).is_equal(TowerModel.Result.OK)


func _row(x0: int, x1: int, f: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: int in range(x0, x1 + 1):
		cells.append(Vector2i(x, f))
	return cells


## Builds the whole recipe tower. `with_express` false skips both express shafts (control run).
func _build(with_express: bool = true) -> void:
	_model.funds = START_FUNDS
	_model.tier = 3
	_sim.tier_state.current = 3
	_model.place_many("lobby", _row(0, LOT - 1, 0))  # the start lobby already exists; this extends it
	for f: int in range(1, TOP + 1):
		assert_int(_model.place_many("floor", _row(SLAB_X0, SLAB_X1, f))).is_equal(SLAB_X1 - SLAB_X0 + 1)
	for f2: int in SKY_FLOORS:
		assert_int(_model.place_sky_run("sky_lobby", _row(SKY_X, SKY_X + SKY_W - 1, f2))).is_equal(TowerModel.Result.OK)
	if with_express:
		for ex: int in EXPRESS_XS:
			assert_int(_model.place_shaft("express_lift", Vector2i(ex, 0), TOP + 1)).is_equal(TowerModel.Result.OK)
			var pl: TowerModel.Placement = _model.placement_at(Vector2i(ex, 0))
			assert_int(_model.set_shaft_cars(pl.uid, EXPRESS_CARS)).is_equal(TowerModel.Result.OK)
	for lc: Array in LOCALS:
		var bottom: int = lc[1] as int
		assert_int(_model.place_shaft("lift", Vector2i(lc[0] as int, bottom), (lc[2] as int) - bottom + 1)) \
				.is_equal(TowerModel.Result.OK)
		var pl2: TowerModel.Placement = _model.placement_at(Vector2i(lc[0] as int, bottom))
		assert_int(_model.set_shaft_cars(pl2.uid, lc[3] as int)).is_equal(TowerModel.Result.OK)
		var stops: Array[int] = []
		for sf: int in range(bottom, (lc[2] as int) + 1):
			if sf % 2 == 0 or sf in SKY_FLOORS or sf == bottom or sf == (lc[2] as int):
				stops.append(sf)
		assert_int(_model.set_shaft_stops(pl2.uid, stops)).is_equal(TowerModel.Result.OK)
	## One stair flight beside the car park column links every odd floor to the even stop below it.
	for sfl: int in range(0, TOP, 2):
		if (sfl + 1) not in SKY_FLOORS:
			_put("stairs", 92 if sfl == 0 else STAIRS_X, sfl)  # floor 1 holds the car park at x 100
	assert_int(_model.place_shaft("service_lift", Vector2i(SERVICE_X, 26), 4)).is_equal(TowerModel.Result.OK)
	for f3: int in range(1, TOP + 1):
		_fill(f3)
	_model.tier = 3


func _fill(f: int) -> void:
	if f in APT_FLOORS:
		for ax: int in APT_XS:
			_put("apartment", ax, f)
	elif f in HOTEL_FLOORS:
		for hx: int in range(16, 44 - 3, 4):
			_put("hotel_single", hx, f)
		for hx2: int in range(72, 104 - 3, 4):
			_put("hotel_single", hx2, f)
	elif f == SERVICE_FLOOR:
		_put("cleaning_crew", 16, f)
		_put("cleaning_crew", 30, f)
		_put("security_post", 72, f)
	elif f == CLINIC_FLOOR:
		_put("clinic", 16, f)
	elif f == 15:
		_put("bistro", 16, f)
		_put("boutique", 76, f)
	elif f == 30:
		_put("event_hall", 16, f)
		_put("cinema", 74, f)
	elif f == 45:
		_put("bistro", 76, f)
	elif f == 60:
		_put("boutique", 16, f)
	elif f == RECYCLING_FLOOR:
		for ox: int in [16, 25, 34, 72]:
			_put("office", ox, f)
		_put("recycling_plant", 81, f)
	elif f == 1:
		for ox2: int in [16, 25, 34, 72, 81]:
			_put("office", ox2, f)
		_put("car_park", 100, f)
	elif f == 31:
		pass
	else:
		for ox3: int in OFFICE_XS:
			_put("office", ox3, f)


func _setup(with_express: bool = true) -> void:
	_model = TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	_sim = UtilityOff.apply(Simulation.new(_model, SimConfig.load_from_file(SIM_PATH), PrestigeConfig.load_from_file(PRESTIGE_PATH)))
	_trace = []
	_ledgers = []
	_failed_by_q = []
	_build(with_express)
	_sim.quarter_settled.connect(_on_quarter)


func _on_quarter(q: int, ledger: Ledger) -> void:
	var h: Dictionary = _sim.tier_state.history.back() if not _sim.tier_state.history.is_empty() else {}
	_ledgers.append(ledger)
	_trace.append({"q": q, "tier": _sim.tier(), "pop": _sim.population(), "funds": _model.funds,
			"closing": ledger.closing_funds, "wait": h.get("wait", -1.0), "rent": ledger.rent,
			"visit": ledger.visit_sales, "park": ledger.parking_fees, "hash": _sim.lifts.state_hash()})


func _minutes(days: float) -> int:
	return int(days * _sim.config.minutes_per_day)


func _run_minutes(n: int) -> void:
	for i: int in range(n):
		_sim.step_minute()


## Steps `total` minutes; before the last minute of each quarter the per-quarter counters (reset at settlement)
## are sampled: visits served per facility (max over quarters) and the peak wait per public shaft.
func _run_sampled(total: int, offset: int = 0) -> void:
	var mpd: int = _sim.config.minutes_per_day
	for i: int in range(total):
		if (i + offset) % mpd == mpd - 1:
			_sample((i + offset) / mpd)
		if (i + offset) % mpd == 20 * 60:
			_sample_pair((i + offset) / mpd)
		if (i + offset) % mpd == 8 * 60:
			_sample_stress((i + offset) / mpd)
		_sim.step_minute()


func _sample(day: int) -> void:
	for pl: TowerModel.Placement in _model.placements():
		var fs: FacilityState = _sim.facility_state(pl.uid)
		if fs != null and fs.visits_served > 0:
			_served[pl.uid] = maxi(int(_served.get(pl.uid, 0)), fs.visits_served)
	var line: Array[String] = []
	for uid: int in _sim.lifts.shaft_uids():
		var sh: LiftShaft = _sim.lifts.shaft(uid)
		if not sh.staff_only and sh.peak_boardings > 0:
			var w: float = float(sh.peak_wait_steps * _sim.lifts.cfg.step_seconds) / float(sh.peak_boardings)
			line.append("%d@%d-%d:%.0fs/%d" % [uid, _model.shaft(uid).cell.x, sh.bottom, w, sh.peak_boardings])
	if day % 4 == 2:
		_shaft_waits.append("d%d " % day + ", ".join(line))


## Defined stress sample: mean tenant stress (recovery included) of offices on floors 1-10 at 08:00 on a
## weekday from `_stress_from_day`. The start-of-day rent stress mostly recovers at home overnight, so a
## 23:59 or weekend sample would hide it.
func _sample_stress(day: int) -> void:
	if day < _stress_from_day or _sim.config.is_weekend(day):
		return
	for po: TowerModel.Placement in _model.placements():
		if po.def_id == "office" and po.cell.y >= 1 and po.cell.y <= 10:
			_stress_sum += _mean_stress(po)
			_stress_n += 1


## Neighbour pair sample at 20:00 on a weekday. Measured (r7): the neighbour nuisance (2.0 dislike weight) shows
## as 8.4 stress at 59/x72 at 20:00 and 0.0 at 58/x34; at 17:00 and 06:00 both read 0.0 (recovered) and at
## 08:00 both read ~4.3 (commute), so those hours cannot show it at the real-time pace.
func _sample_pair(day: int) -> void:
	if _sim.config.is_weekend(day):
		return
	var p58: TowerModel.Placement = _first_at("office", 58, 34)
	var p59: TowerModel.Placement = _first_at("office", 59, 72)
	if p58 != null and p59 != null and _sim.facility_state(p58.uid) != null and _sim.facility_state(p59.uid) != null:
		_s58_sum += _mean_stress(p58)
		_s59_sum += _mean_stress(p59)
		_s_pair_n += 1


func _run_quarters(quarters: int) -> void:
	_run_minutes(quarters * _sim.config.days_per_quarter * _sim.config.minutes_per_day)


## [occupied, total] of offices and apartments.
func _occupancy() -> Vector2i:
	var occ: int = 0
	var total: int = 0
	for pl: TowerModel.Placement in _model.placements():
		if pl.def_id == "office" or pl.def_id == "apartment":
			total += 1
			if _sim.facility_state(pl.uid).occupied:
				occ += 1
	return Vector2i(occ, total)


func _first_at(def_id: String, floor_index: int, x: int = -1) -> TowerModel.Placement:
	for pl: TowerModel.Placement in _model.placements():
		if pl.def_id == def_id and pl.cell.y == floor_index and (x < 0 or pl.cell.x == x):
			return pl
	return null


func _mean_stress(pl: TowerModel.Placement) -> float:
	var fs: FacilityState = _sim.facility_state(pl.uid)
	var sum: float = 0.0
	for t: int in fs.tenants:
		sum += _sim.current_stress(_sim.person(t), _sim.clock.time_minutes())
	return 0.0 if fs.tenants.is_empty() else sum / float(fs.tenants.size())


func _gave_up_share() -> float:
	var g: int = 0
	var b: int = 0
	for uid: int in _sim.lifts.shaft_uids():
		var sh: LiftShaft = _sim.lifts.shaft(uid)
		if not sh.staff_only:
			g += sh.gave_up
			b += sh.boardings
	return float(g) / float(maxi(b, 1))


func test_sky_tower_five_quarters_meets_the_session_assertions() -> void:
	_setup()
	var t0: int = Time.get_ticks_msec()
	_run_minutes(_minutes(4))
	var occ: Vector2i = _occupancy()
	var r50: RoutePlanner.Route = _sim.planner.plan_from_street(_first_at("office", 50))
	var r22: RoutePlanner.Route = _sim.planner.plan_from_street(_first_at("apartment", 22))
	var lowest: int = 99
	for pl: TowerModel.Placement in _model.placements():
		if pl.def_id == "office" and not _sim.planner.is_reachable_from_street(pl):
			lowest = mini(lowest, pl.cell.y)
	print("SKY day4 occupancy=", occ, " r50 ok/legs=", r50.ok, "/", r50.lift_legs, " r22 ok/legs=", r22.ok,
			"/", r22.lift_legs, " first unreachable office floor=", lowest, " pop=", _sim.population())
	_run_sampled(QUARTERS * _sim.config.days_per_quarter * _sim.config.minutes_per_day - _minutes(4), _minutes(4))
	var elapsed: int = Time.get_ticks_msec() - t0
	print("SKY runtime_ms=", elapsed, " trace=", _trace, " gave_up_share=", _gave_up_share(), "\nSKY shaft waits ", _shaft_waits)
	# (a) reachability and occupancy after day 4
	assert_bool(r50.ok).is_true()
	assert_int(r50.lift_legs).is_less_equal(3)
	assert_bool(r22.ok).is_true()
	assert_int(r22.lift_legs).is_less_equal(3)
	assert_float(float(occ.x) / float(occ.y)).is_greater_equal(0.95)
	# (c) wait, gave up
	assert_int(_trace.size()).is_equal(QUARTERS)
	for q: int in [QUARTERS - 2, QUARTERS - 1]:
		var w: float = float(_trace[q]["wait"])
		assert_float(w).is_between(0.0, WAIT_BOUND_GAME_S)
	assert_float(_gave_up_share()).is_less_equal(0.02)
	# (d) visit facilities and ledger lines
	var served: int = 0
	for pl2: TowerModel.Placement in _model.placements():
		if pl2.def_id in ["bistro", "boutique", "event_hall", "cinema"]:
			assert_int(int(_served.get(pl2.uid, 0))).is_greater(0)
			served += 1
	assert_int(served).is_equal(6)
	var visit_total: int = 0
	var park_total: int = 0
	for l: Ledger in _ledgers:
		visit_total += l.visit_sales
		park_total += l.parking_fees
	assert_int(visit_total).is_greater(0)
	assert_int(park_total).is_greater(0)
	# (e) neighbour check
	var o58: TowerModel.Placement = _first_at("office", 58, 34)
	var o59: TowerModel.Placement = _first_at("office", 59, 72)
	assert_float(_sim.neighbour_dl(o59.uid).x).is_greater_equal(2.0)
	assert_float(_sim.rent_mult_n(o59.uid)).is_less(1.0)
	## Compared at the 20:00 weekday sample (the 06:00 end-of-run state has recovered overnight, both 0.0).
	assert_int(_s_pair_n).is_greater(0)
	assert_float(_s59_sum / float(_s_pair_n)).is_greater(_s58_sum / float(_s_pair_n))
	# (g) funds and tier
	for row: Dictionary in _trace:
		assert_int(int(row["funds"])).is_greater_equal(0)
		assert_int(int(row["tier"])).is_equal(3)
	assert_int(elapsed).is_less(RUNTIME_GUARD_MSEC)


func test_without_express_shafts_upper_floors_are_unreachable() -> void:
	_setup(false)
	_run_minutes(_minutes(1))
	var low: RoutePlanner.Route = _sim.planner.plan_from_street(_first_at("apartment", 22))
	var high: RoutePlanner.Route = _sim.planner.plan_from_street(_first_at("office", 50))
	var near: RoutePlanner.Route = _sim.planner.plan_from_street(_first_at("office", 40))
	assert_bool(low.ok).is_true()
	assert_bool(near.ok).is_true()
	assert_int(near.lift_legs).is_equal(3)
	assert_bool(high.ok).is_false()  # legs 4 needed above the third zone


func test_one_quarter_twice_gives_identical_trace_and_hash() -> void:
	_setup()
	_run_quarters(1)
	var first: Array[Dictionary] = _trace.duplicate(true)
	var h1: int = _sim.lifts.state_hash()
	var funds1: int = _model.funds
	_setup()
	_run_quarters(1)
	assert_array(_trace).is_equal(first)
	assert_int(_sim.lifts.state_hash()).is_equal(h1)
	assert_int(_model.funds).is_equal(funds1)


func test_high_rent_on_floors_one_to_ten_raises_rent_and_stress() -> void:
	var qlen: int = 4 * 1440
	_setup()
	qlen = _sim.config.days_per_quarter * _sim.config.minutes_per_day
	_stress_from_day = _sim.config.days_per_quarter
	_stress_sum = 0.0
	_stress_n = 0
	_run_sampled(3 * qlen)
	var base_rent: int = _ledgers[2].rent
	var base_stress: float = _stress_sum / float(maxi(_stress_n, 1))
	_setup()
	_stress_sum = 0.0
	_stress_n = 0
	_run_sampled(qlen)
	for pl: TowerModel.Placement in _model.placements():
		if pl.def_id == "office" and pl.cell.y >= 1 and pl.cell.y <= 10:
			assert_bool(_sim.set_rent_level(pl.uid, "high")).is_true()
	_run_sampled(2 * qlen, qlen)
	var high_stress: float = _stress_sum / float(maxi(_stress_n, 1))
	print("SKY rent normal=", base_rent, " high=", _ledgers[2].rent, " mean A ", base_stress, " -> ", high_stress)
	assert_int(_ledgers[2].rent).is_greater(base_rent)
	assert_float(high_stress).is_greater(base_stress)
