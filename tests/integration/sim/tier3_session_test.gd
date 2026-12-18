extends GdUnitTestSuite
## Deterministic headless session on the shipping data (design/quick-specs/m4-prestige-tier2.md
## section 7). PREBUILT-TOWER FIXTURE: instead of a greedy builder the 29-floor tower (4 shafts at
## x=24/48/72/96, zoned stop lists, 8 cars each, snack bars in 3 of 5 gaps on 6 floors) is placed in two
## stages with funds preset and the model tier forced to 3 only while placing (the tier state stays at I):
## stage 1 (floors 1-12) at the start of quarter STAGE1_Q, stage 2 (floors 13-29, service lift,
## security post, hotels) at the start of STAGE2_Q. The staging only sets the award pace (a fully
## prebuilt tower is awarded tier II in q1 and tier III in q3); everything else is the real simulation.
## Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const PRESTIGE_PATH: String = "res://assets/data/prestige_tiers.json"
const QUARTERS: int = 10  ## through the tier III award; 14 quarters would take ~2 min
const STAGE1_Q: int = 3
const STAGE2_Q: int = 7
const STAGE1_TOP: int = 7  ## stage 1 (116 people) now meets the tier III size gate (80); stage 2 is what lifts it via the security_post build gate
const TOP: int = 29
const LOT: int = 120
const SHAFT_XS: Array[int] = [24, 48, 72, 96]
const SERVICE_X: int = 112
const START_FUNDS: int = 20000000
const CARS: int = 8
## Zoned stop lists (lobby plus a zone; each shaft's top floor is always added by the model).
const ZONES: Array[Array] = [
	[0, 1, 2, 3, 4, 5, 6, 7, 8],
	[0, 9, 10, 11, 12, 13, 14, 15],
	[0, 16, 17, 18, 19, 20, 21, 22],
	[0, 23, 24, 25, 26, 27, 28],
]
const FOOD_FLOORS: Array[int] = [2, 6, 10, 14, 18, 24]
const BAR_XS: Array[int] = [28, 60, 84]  ## 3 of the 5 gaps per food floor
const APARTMENT_FLOOR: int = 21
const SERVICE_FLOOR: int = 22
const HOTEL_FLOORS: Array[int] = [26, 27]
const TIER2_BAND: Vector2i = Vector2i(3, 6)
const TIER3_BAND: Vector2i = Vector2i(6, 10)  ## measured 7 (stage 2 at q7; hold counter 3), band unchanged

var _model: TowerModel
var _sim: Simulation
var _trace: Array[Dictionary] = []


func _gaps() -> Array[Vector2i]:
	## Free x ranges (start, width) beside the four shafts.
	return [Vector2i(0, 24), Vector2i(28, 20), Vector2i(52, 20), Vector2i(76, 20), Vector2i(100, 20)]


func _place_in_gaps(def_id: String, f: int, count: int, width: int) -> int:
	var placed: int = 0
	for g: Vector2i in _gaps():
		var x: int = g.x
		while placed < count and x + width <= g.x + g.y:
			if _model.place(def_id, Vector2i(x, f)) == TowerModel.Result.OK:
				placed += 1
			x += width
	return placed


func _fill(f: int) -> void:
	if f in FOOD_FLOORS:
		for bx: int in BAR_XS:
			_model.place("snack_bar", Vector2i(bx, f))
		_place_in_gaps("office", f, 10, 9)
	elif f == APARTMENT_FLOOR:
		_place_in_gaps("apartment", f, 6, 14)
	elif f == SERVICE_FLOOR:
		_place_in_gaps("cleaning_crew", f, 2, 14)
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
		_place_in_gaps("office", f, 10, 9)


## Prebuilt-tower fixture: the whole recipe tower is placed at quarter 0 with funds and tier preset
## (tier 3 only while placing, so locked facilities can be placed; the tier state stays at I), then
## the real simulation runs from there.
func _prebuild() -> void:
	_model.funds = START_FUNDS
	_model.tier = 1


## Stage 1 at the start of STAGE1_Q: structure for every floor, lifts, floors 1..STAGE1_TOP filled.
func _stage1() -> void:
	_model.tier = 3
	var lobby_cells: Array[Vector2i] = []
	for x: int in range(LOT):
		lobby_cells.append(Vector2i(x, 0))
	_model.place_many("lobby", lobby_cells)
	for f: int in range(0, TOP + 1):
		if f > 0:
			var cells: Array[Vector2i] = []
			for x2: int in range(LOT):
				cells.append(Vector2i(x2, f))
			assert_int(_model.place_many("floor", cells)).is_equal(LOT)
		for sx: int in SHAFT_XS:
			assert_int(_model.place("lift", Vector2i(sx, f))).is_equal(TowerModel.Result.OK)
	for i2: int in range(SHAFT_XS.size()):
		var pl: TowerModel.Placement = _model.placement_at(Vector2i(SHAFT_XS[i2], 0))
		assert_int(_model.set_shaft_cars(pl.uid, CARS)).is_equal(TowerModel.Result.OK)
		var stops: Array[int] = []
		stops.assign(ZONES[i2])
		assert_int(_model.set_shaft_stops(pl.uid, stops)).is_equal(TowerModel.Result.OK)
	for f3: int in range(1, STAGE1_TOP + 1):
		_fill(f3)
	_model.tier = 1


## Stage 2 at the start of STAGE2_Q: floors above STAGE1_TOP plus the service lift column.
func _stage2() -> void:
	_model.tier = 3
	assert_int(_model.place_shaft("service_lift", Vector2i(SERVICE_X, SERVICE_FLOOR), 6)) \
			.is_equal(TowerModel.Result.OK)
	for f: int in range(STAGE1_TOP + 1, TOP + 1):
		_fill(f)
	_model.tier = _sim.tier()


func _setup() -> void:
	_model = TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	var scfg: SimConfig = SimConfig.load_from_file(SIM_PATH)
	_sim = UtilityOff.apply(Simulation.new(_model, scfg, PrestigeConfig.load_from_file(PRESTIGE_PATH)))
	_prebuild()
	_trace = []
	_sim.quarter_settled.connect(_on_quarter)


func _on_quarter(q: int, ledger: Ledger) -> void:
	var h: Dictionary = _sim.tier_state.history.back() if not _sim.tier_state.history.is_empty() else {}
	_trace.append({"q": q, "tier": _sim.tier(), "pop": _sim.population(), "funds": _model.funds,
			"closing": ledger.closing_funds, "size": h.get("size", 0), "content": h.get("content", 0.0),
			"wait": h.get("wait", -1.0), "hold": h.get("hold_count", 0)})


func _run(quarters: int) -> void:
	var total: int = quarters * _sim.config.days_per_quarter * _sim.config.minutes_per_day
	var qlen: int = _sim.config.days_per_quarter * _sim.config.minutes_per_day
	for i: int in range(total):
		if i % qlen == 0:
			if i / qlen == STAGE1_Q:
				_stage1()
			elif i / qlen == STAGE2_Q:
				_stage2()
		_sim.step_minute()


func test_tier2_and_tier3_are_awarded_in_band_with_hold() -> void:
	_setup()
	var awards: Array[int] = []
	_sim.tier_changed.connect(func(t: int, _g: int) -> void: awards.append(t))
	_run(QUARTERS)
	var gate2: PrestigeConfig.Row = _sim.prestige.row_for(2)
	var gate3: PrestigeConfig.Row = _sim.prestige.row_for(3)
	var q2: int = int(_sim.tier_state.awarded_quarter.get(2, -1))
	var q3: int = int(_sim.tier_state.awarded_quarter.get(3, -1))
	print("T3 awards II=", q2, " III=", q3, " trace=", _trace)
	assert_int(q2).is_between(TIER2_BAND.x, TIER2_BAND.y)
	assert_int(q2).is_equal(4)  # frozen award quarter
	assert_int(q3).is_between(TIER3_BAND.x, TIER3_BAND.y)
	assert_int(q3).is_equal(7)  # frozen award quarter (was 8 at gate 250 / wait 1725 not yet set; f=1.5 gates III 80: stage 1 already meets size, the security_post build in stage 2 at q7 is what gates the award)
	assert_int(_sim.tier()).is_equal(3)
	assert_array(awards).is_equal([2, 3] as Array[int])  # each fires once
	var awarded_rows: Array = _sim.tier_state.history.filter(func(h: Dictionary) -> bool: return h.awarded)
	var frozen_holds: Array[int] = [2, 3]  # II: 2 (was 2); III: 3 (was 2): its numeric gates are met from q5, the build gate only at q7
	for i: int in range(awarded_rows.size()):
		var h: Dictionary = awarded_rows[i]
		assert_int(int(h.hold_count)).is_equal(frozen_holds[i])
		assert_int(int(h.hold_count)).is_greater_equal(_sim.prestige.hold_quarters)
		assert_float(float(h.size)).is_greater_equal(float(gate2.size))
		assert_float(float(h.content)).is_greater_equal(float(gate2.content))
	var row3: Dictionary = _sim.tier_state.history.filter(func(h: Dictionary) -> bool: return h.awarded)[1]
	assert_float(float(row3.size)).is_greater_equal(float(gate3.size))
	assert_float(float(row3.content)).is_greater_equal(float(gate3.content))
	assert_float(float(row3.wait)).is_less_equal(float(gate3.wait))
	assert_int(_model.check_place("hotel_single", Vector2i(0, 1))).is_not_equal(TowerModel.Result.LOCKED)


func test_same_recipe_twice_gives_identical_trace() -> void:
	_setup()
	_run(5)
	var first: Array[Dictionary] = _trace.duplicate(true)
	var first_hash: int = _sim.lifts.state_hash()
	_setup()
	_run(5)
	assert_array(_trace).is_equal(first)
	assert_int(_sim.lifts.state_hash()).is_equal(first_hash)


