extends GdUnitTestSuite
## Regression: lunch seats are re-picked on arrival (lift runs only peeked a seat when leaving the desk,
## so hundreds of people queued 100s of minutes on one seat). Based on the tier III builder. Deterministic headless session: a greedy scripted builder grows the tier III recipe tower of
## design/quick-specs/m4-prestige-tier2.md section 7 on the shipping data, and the Simulation is
## stepped quarter by quarter. Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const QUARTERS: int = 1
const TOP: int = 27
const LOT: int = 120
const SHAFT_XS: Array[int] = [37, 58, 79]
const SERVICE_X: int = 112
const BUILD_MINUTE: int = 360  ## 06:00
const RESERVE: int = 50000  ## the builder keeps this much in hand
## Snack bars (spec: floors 6 and 13) are left out: with them Content collapses to about 0.05 (lunch trips
## stress every office), so tier II is never reached. See the calibration report; re-add when fixed.
const FOOD_FLOORS: Array[int] = [6, 13]
const APARTMENT_FLOOR: int = 21
const SERVICE_FLOOR: int = 22
const HOTEL_FLOORS: Array[int] = [26, 27]
const SHORT_OFFICE_FLOORS: Array[int] = [23, 24, 25]  ## 9 offices: the service shaft column runs here
const CARS_BY_FLOORS: Array[Array] = [[0, 2], [8, 4], [16, 6]]  ## [floors built, cars per shaft]
const FINAL_CARS: Array[int] = [8, 8, 8]  ## shafts A, B, C once the tower is complete
const STOPS_A: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]  ## 27 is always added
const STOPS_B: Array[int] = [0, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27]
## Banded assertions (spec section 7): tier II awarded in quarters 3-6, tier III in 9-13.
const TIER2_BAND: Vector2i = Vector2i(3, 6)
const TIER3_BAND: Vector2i = Vector2i(9, 13)

var _model: TowerModel
var _sim: Simulation
var _queue: Array[Dictionary] = []
var _trace: Array[Dictionary] = []


func _ops() -> Array[Dictionary]:
	var ops: Array[Dictionary] = [{"kind": "lobby", "floor": 0, "tier": 1}]
	for f: int in range(1, TOP + 1):
		ops.append({"kind": "slab", "floor": f, "tier": 1})
		ops.append({"kind": "fill", "floor": f, "tier": 2 if (f == SERVICE_FLOOR or f in HOTEL_FLOORS) else 1})
	ops.append({"kind": "service_lift", "floor": SERVICE_FLOOR, "tier": 2})
	return ops


func _gaps() -> Array[Vector2i]:
	## Free x ranges (start, width) beside the three shafts.
	return [Vector2i(0, 37), Vector2i(41, 17), Vector2i(62, 17), Vector2i(83, 37)]


func _place_in_gaps(def_id: String, f: int, count: int, width: int, skip_from: int = 1000) -> int:
	var placed: int = 0
	for g: Vector2i in _gaps():
		var x: int = g.x
		while placed < count and x + width <= g.x + g.y:
			if x >= skip_from:
				break
			if _model.place(def_id, Vector2i(x, f)) == TowerModel.Result.OK:
				placed += 1
			x += width
	return placed


func _fill(f: int) -> void:
	if f in FOOD_FLOORS:
		_place_in_gaps("snack_bar", f, 8, 12)
	elif f == APARTMENT_FLOOR:
		_place_in_gaps("apartment", f, 6, 14)
	elif f == SERVICE_FLOOR:
		_place_in_gaps("cleaning_crew", f, 2, 14)
		_place_in_gaps("security_post", f, 1, 14, 0)
		_place_in_gaps("security_post", f, 1, 14)
	elif f in HOTEL_FLOORS:
		var singles: int = 0
		var doubles: int = 0
		for g: Vector2i in _gaps():
			var x: int = g.x
			var i: int = 0
			while x + 4 <= g.x + g.y and (singles < 10 or doubles < 10):
				var want_double: bool = i % 2 == 1 and doubles < 10 or singles >= 10
				var w: int = 6 if want_double else 4
				if x + w > g.x + g.y:
					w = 4 if want_double else 6
					want_double = not want_double
				if x + w > g.x + g.y:
					break
				var id: String = "hotel_double" if want_double else "hotel_single"
				if _model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
					if want_double:
						doubles += 1
					else:
						singles += 1
				x += w
				i += 1
	else:
		var skip: int = 110 if f in SHORT_OFFICE_FLOORS else 1000
		_place_in_gaps("office", f, 10, 9, skip)


func _op_cost(op: Dictionary) -> int:
	var cat: FacilityCatalog = _model.catalog
	match op.kind:
		"lobby": return 60 * cat.get_def("lobby").cost + 3 * (cat.get_def("lift").cost + 8000)
		"slab": return LOT * 150 + 3 * cat.get_def("lift").cost
		"service_lift": return 6 * 2000 + 6000
		"fill":
			var f: int = op.floor
			if f in FOOD_FLOORS: return 8 * 12000
			if f == APARTMENT_FLOOR: return 6 * 30000
			if f == SERVICE_FLOOR: return 2 * 20000 + 25000
			if f in HOTEL_FLOORS: return 10 * 6000 + 10 * 10000
			return (9 if f in SHORT_OFFICE_FLOORS else 10) * 18000
	return 0


func _apply(op: Dictionary) -> void:
	match op.kind:
		"lobby":
			var cells: Array[Vector2i] = []
			for x: int in range(LOT):
				cells.append(Vector2i(x, 0))
			_model.place_many("lobby", cells)
			for sx: int in SHAFT_XS:
				assert_int(_model.place("lift", Vector2i(sx, 0))).is_equal(TowerModel.Result.OK)
		"slab":
			var cells2: Array[Vector2i] = []
			for x2: int in range(LOT):
				cells2.append(Vector2i(x2, op.floor))
			assert_int(_model.place_many("floor", cells2)).is_equal(LOT)
			for sx2: int in SHAFT_XS:
				assert_int(_model.place("lift", Vector2i(sx2, op.floor))).is_equal(TowerModel.Result.OK)
		"fill":
			_fill(op.floor)
		"service_lift":
			assert_int(_model.place_shaft("service_lift", Vector2i(SERVICE_X, SERVICE_FLOOR), 6)) \
					.is_equal(TowerModel.Result.OK)


func _built_floors() -> int:
	return _model.top_floor()


func _tune_lifts() -> void:
	var cars: int = 0
	for row: Array in CARS_BY_FLOORS:
		if _built_floors() >= int(row[0]):
			cars = int(row[1])
	var done: bool = _built_floors() >= TOP
	for i: int in range(SHAFT_XS.size()):
		var pl: TowerModel.Placement = _model.placement_at(Vector2i(SHAFT_XS[i], 0))
		if pl == null:
			continue
		var want: int = FINAL_CARS[i] if done else cars
		if int(_model.shaft_config(pl.uid).get("cars", 0)) != want:
			_model.set_shaft_cars(pl.uid, want)
		if done and not bool(pl.config.get("tuned", false)):
			if i == 0:
				_model.set_shaft_stops(pl.uid, STOPS_A)
			elif i == 1:
				_model.set_shaft_stops(pl.uid, STOPS_B)
				_model.set_shaft_mode(pl.uid, "weekday_morning", "up_peak")
			pl.config["tuned"] = true


## Greedy deterministic builder: next affordable, unlocked item of the queue, 06:00 each day.
func _build_pass() -> void:
	var guard: int = 0
	var progressed: bool = true
	while progressed and guard < 200:
		progressed = false
		guard += 1
		for op: Dictionary in _queue:
			if int(op.tier) > _model.tier:
				continue
			if _model.funds >= _op_cost(op) + RESERVE:
				_apply(op)
				_queue.erase(op)
				progressed = true
			break
	_tune_lifts()


func _setup() -> void:
	_model = TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	var scfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	_sim = UtilityOff.apply(Simulation.new(_model, scfg, PrestigeConfig.load_from_file(PRESTIGE_PATH)))
	_queue = _ops()
	_trace = []
	_sim.quarter_settled.connect(_on_quarter)


func _on_quarter(q: int, ledger: Ledger) -> void:
	var h: Dictionary = _sim.tier_state.history.back() if not _sim.tier_state.history.is_empty() else {}
	_trace.append({"q": q, "tier": _sim.tier(), "pop": _sim.population(), "funds": _model.funds,
			"closing": ledger.closing_funds, "size": h.get("size", 0), "content": h.get("content", 0.0),
			"wait": h.get("wait", -1.0), "hold": h.get("hold_count", 0), "left": _queue.size()})


func _run(quarters: int) -> void:
	var mpd: int = _sim.config.minutes_per_day
	var total: int = quarters * _sim.config.days_per_quarter * mpd
	for i: int in range(total):
		_sim.step_minute()
		if _sim.clock.minute % mpd == BUILD_MINUTE:
			_build_pass()

func test_snack_bar_seat_wait_stays_bounded_with_lift_lunch_runs() -> void:
	_setup()
	_model.funds = 500000000
	_build_pass()
	var mpd: int = 1440
	var offices: Array = []
	var bars: Array = []
	for pl: TowerModel.Placement in _model.placements():
		if pl.def_id == "office": offices.append(pl)
		elif pl.def_id == "snack_bar": bars.append(pl)
	for day: int in range(3):
		for i: int in range(mpd):
			_sim.step_minute()
		var w: float = 0.0
		var lg: float = 0.0
		var cr: float = 0.0
		var ft: int = 0
		var sc: int = 0
		var cp: int = 0
		var sv: int = 0
		var ta: int = 0
		for o: TowerModel.Placement in offices:
			var fs: FacilityState = _sim.facility_state(o.uid)
			w += fs.wait_minutes; lg += fs.long_stress; cr += fs.crowd_stress; ft += fs.failed_trips; sc += fs.scheduled; cp += fs.completed
		for b: TowerModel.Placement in bars:
			var bs: FacilityState = _sim.facility_state(b.uid)
			sv += bs.served; ta += bs.turned_away
		var st: float = 0.0
		var n: int = 0
		var pk: float = 0.0
		for p: Person in _sim._persons.values():
			if p.role == "office_worker":
				st += p.stress; n += 1; pk = maxf(pk, p.day_peak)
		if day == 2:
			assert_int(ta).is_greater(0)  # full bars turn people away instead of queuing them
			assert_float(w).is_less(100000.0)  # unfixed: about 1.2 million minutes of waiting
