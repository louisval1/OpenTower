class_name BalanceSession
extends RefCounted
## One headless game session plus the shared bot rules of spec 2.0: reserve cash, floor slabs, lift
## shafts (cars, zoning), red-facility rebuild, and per-quarter metric sampling. Strategies call the
## public helpers; nothing here writes model.funds or model.tier. All numbers come from
## tools/balance/balance_config.json and assets/data.

const LOT: int = TowerGrid.LOT_CELLS

var cfg: Dictionary
var model: TowerModel
var sim: Simulation
var seed_value: int = 0
var working_floor: int = 0  ## Floor the strategy is currently filling (0 = nothing built yet).
var shaft_top: int = -1  ## Top floor of the lift columns, -1 = no lift yet.
var open_shaft_xs: Array[int] = []
var actions_today: int = 0
var actions_total: int = 0
var rebuilds_q: int = 0
var idle_rich_q: int = 0
var actions_q: int = 0
var service_x: int = -1  ## Service lift column x once planned (kept free of rooms from `service_from` up), -1 none.
var service_from: int = 0
var service_top: int = -1  ## Top floor of the service lift, -1 = none placed.
var lift_hold: bool = false  ## Lift growth is wanted but unaffordable: room purchases wait (spec 2.1 rule 4).
var lift_pressure: bool = false  ## A red facility sits on a floor with a long wait: force lift growth.

var _pending: Array[Dictionary] = []  ## {def_id, floor, uid} rebuild queue from the last settlement
var _last_peak: Dictionary = {}  ## floor -> max sampled wait (s) of yesterday's peak windows
var _day_peak: Dictionary = {}
var _q_wait: Dictionary = {}  ## floor -> [sum, n] of this quarter's peak samples
var _shaft_peak: Dictionary = {}  ## shaft x -> last known peak-window mean wait (s)
var _depart_set: bool = false
var _rezone_top: int = -1
var _rezone_n: int = 0


## Builds model and simulation from the data files, with the RNG seed overridden in the in-memory config.
static func create(p_seed: int, p_cfg: Dictionary) -> BalanceSession:
	var s := BalanceSession.new()
	s.cfg = p_cfg
	s.seed_value = p_seed
	var d: Dictionary = p_cfg["data"] as Dictionary
	s.model = TowerModel.new(FacilityCatalog.load_from_file(str(d["catalog"])))
	var scfg: SimConfig = SimConfig.load_from_file(str(d["simulation"]))
	scfg.rng_seed = p_seed
	s.sim = Simulation.new(s.model, scfg, PrestigeConfig.load_from_file(str(d["prestige"])))
	return s


# --- small queries ---------------------------------------------------------------------

func action_cap() -> int:
	return int(cfg["actions_per_day"])


func h_max() -> int:
	return int(cfg["h_max"])


func sim_of(def_id: String) -> FacilitySim:
	return FacilitySim.from_def(model.catalog.get_def(def_id))


func occupants_of(def_id: String) -> int:
	return sim_of(def_id).occupants


func seats_of(def_id: String) -> int:
	return sim_of(def_id).seats


func count(def_id: String) -> int:
	var n: int = 0
	for p: TowerModel.Placement in model.placements():
		if p.def_id == def_id:
			n += 1
	return n


func count_on_floor(def_id: String, f: int) -> int:
	var n: int = 0
	for p: TowerModel.Placement in model.placements():
		if p.def_id == def_id and p.cell.y == f:
			n += 1
	return n


## Sum of last-quarter-style upkeep over everything placed (facilities plus shafts).
func upkeep_total() -> int:
	var u: int = 0
	for p: TowerModel.Placement in model.placements():
		u += sim_of(p.def_id).upkeep_per_quarter + model.shaft_upkeep(p)
	return u


## Current reserve cash (spec 2.0): see BalanceRules.reserve. No construction queue exists (the bot builds
## immediately), so the queue term is 0.
func reserve_cash() -> int:
	return BalanceRules.reserve(upkeep_total(), 0, not sim.ledgers().is_empty(), cfg)


func _afford(cost: int) -> bool:
	return BalanceRules.can_afford(model.funds, cost, reserve_cash())


## Called at the start of every daily decision.
func begin_day() -> void:
	actions_today = 0
	_last_peak = _day_peak
	_day_peak = {}
	for x0: int in open_shaft_xs:
		var sh: LiftShaft = sim.lifts.shaft(_shaft_uid(x0))
		if sh != null and sh.peak_boardings >= 10:
			_shaft_peak[x0] = float(sh.peak_wait_steps * sim.lifts.cfg.step_seconds) / float(sh.peak_boardings)
	if not _depart_set and sim.population() > int(cfg["depart_wait_population"]):
		_depart_set = true
		for x: int in open_shaft_xs:
			model.set_shaft_depart_wait(_shaft_uid(x), int(cfg["depart_wait_s"]))


## Samples lift waits on every floor (called inside the peak windows; observation only).
func sample_waits() -> void:
	for f: int in range(0, model.top_floor() + 1):
		var w: float = sim.lift_avg_wait_s(f)
		if w < 0.0:
			continue
		_day_peak[f] = maxf(float(_day_peak.get(f, 0.0)), w)
		var acc: Array = _q_wait.get(f, [0.0, 0])
		acc[0] = float(acc[0]) + w
		acc[1] = int(acc[1]) + 1
		_q_wait[f] = acc


## Lowest possible wait info for a floor: yesterday's peak sample, -1 when none.
func floor_wait(f: int) -> float:
	return float(_last_peak.get(f, -1.0))


# --- placing ---------------------------------------------------------------------------

## Places one facility if the reserve rule passes and the model accepts it.
func place(def_id: String, cell: Vector2i) -> bool:
	var def: FacilityDef = model.catalog.get_def(def_id)
	if def == null or not _afford(def.cost):
		return false
	if lift_hold and def_id != "security_post":
		return false
	if model.place(def_id, cell) != TowerModel.Result.OK:
		return false
	actions_today += 1
	actions_total += 1
	actions_q += 1
	return true


## First free x (left to right inside the configured gaps) where `def_id` fits on floor `f`, else -1.
func find_slot(def_id: String, f: int) -> int:
	var w: int = model.catalog.get_def(def_id).width
	for g: Variant in cfg["gaps"]:
		var gx: int = int((g as Array)[0])
		var gw: int = int((g as Array)[1])
		for x: int in range(gx, gx + gw - w + 1):
			if _slot_free(x, f, w):
				return x
	return -1


func _slot_free(x: int, f: int, w: int) -> bool:
	if service_x >= 0 and f >= service_from and x < service_x + 4 and x + w > service_x:
		return false
	if f <= int(cfg["stairs_top_floor"]):
		var rx: int = int((cfg["stairs_xs"] as Array)[0])
		if x < rx + int(cfg["stairs_reserved_width"]) and x + w > rx:
			return false
	for cx: int in range(x, x + w):
		if model.structure_at(Vector2i(cx, f)) == "" or model.placement_at(Vector2i(cx, f)) != null:
			return false
	return true


## Places `def_id` on the lowest floor (1..working_floor) with a free slot.
func place_anywhere(def_id: String) -> bool:
	for f: int in range(1, working_floor + 1):
		var x: int = find_slot(def_id, f)
		if x >= 0:
			return place(def_id, Vector2i(x, f))
	return false


func note_idle_if_rich() -> void:
	if model.funds > 3 * reserve_cash():
		idle_rich_q += 1


## Builds the structure cells (lobby on floor 0, floor above) for x in [x0, x0+w) of floor f; false when
## unaffordable under the reserve rule.
func ensure_slab(f: int, x0: int, w: int) -> bool:
	var id: String = "lobby" if f == 0 else "floor"
	var cells: Array[Vector2i] = []
	for x: int in range(x0, x0 + w):
		if model.structure_at(Vector2i(x, f)) == "":
			cells.append(Vector2i(x, f))
	if cells.is_empty():
		return true
	if not _afford(cells.size() * model.catalog.get_def(id).cost):
		return false
	model.place_many(id, cells)
	actions_today += 1
	actions_total += 1
	actions_q += 1
	return true


## Starts the next floor: lifts first when it is above the stairs, then slab, then the stairs flight.
func advance_floor() -> bool:
	var f: int = working_floor + 1
	if f > h_max() or lift_hold:
		return false
	var stairs_top: int = int(cfg["stairs_top_floor"])
	if f > stairs_top and not ensure_lift_to(f):
		return false
	if f == 1 and not ensure_slab(0, 0, LOT):
		return false
	if not ensure_slab(f, 0, LOT):
		return false
	working_floor = f
	if f <= stairs_top:
		var sx: int = int((cfg["stairs_xs"] as Array)[(f - 1) % 2])
		if not place("stairs", Vector2i(sx, f - 1)):
			working_floor = f - 1  # retry next decision (slab already built)
			return false
	return true


# --- service lift ----------------------------------------------------------------------

## Reserves the service lift column from floor `from_floor` up and places it up to `top` (spec 2.3 rule 3).
## False when unaffordable or rejected (the reservation is kept only on success).
func place_service_lift(from_floor: int, top: int) -> bool:
	var x: int = int(cfg["service_lift_x"])
	var def: FacilityDef = model.catalog.get_def("service_lift")
	if def == null or top <= from_floor:
		return false
	var cost: int = model.shaft_cost(def, top - from_floor + 1, 1)
	if not _afford(cost):
		return false
	for f: int in range(from_floor, top + 1):
		if model.placement_at(Vector2i(x, f)) != null and not _is_lift_cell(x, f):
			return false
		if not ensure_slab(f, x, 4):
			return false
	if model.place_shaft("service_lift", Vector2i(x, from_floor), top - from_floor + 1) != TowerModel.Result.OK:
		return false
	service_x = x
	service_from = from_floor
	service_top = top
	actions_today += 1
	actions_total += 1
	actions_q += 1
	return true


func _is_lift_cell(x: int, f: int) -> bool:
	var p: TowerModel.Placement = model.placement_at(Vector2i(x, f))
	return p != null and p.def_id == "service_lift"


## Extends the service lift to `top` (chunked by the caller). False when unaffordable.
func extend_service_lift(top: int) -> bool:
	if service_top < 0 or top <= service_top:
		return false
	var def: FacilityDef = model.catalog.get_def("service_lift")
	var add: int = top - service_top
	if not _afford(model.shaft_cost(def, add, 1)):
		return false
	for f: int in range(service_top + 1, top + 1):
		if not ensure_slab(f, service_x, 4):
			return false
	if model.place_shaft("service_lift", Vector2i(service_x, service_top + 1), add) != TowerModel.Result.OK:
		return false
	service_top = top
	actions_today += 1
	actions_total += 1
	actions_q += 1
	return true


# --- lifts -----------------------------------------------------------------------------

func _shaft_uid(x: int) -> int:
	var p: TowerModel.Placement = model.placement_at(Vector2i(x, 0))
	return p.uid if p != null else 0


func _cars(x: int) -> int:
	return int(model.shaft_config(_shaft_uid(x)).get("cars", 1))


## Makes sure a lift reaches floor `f`: opens shaft 1 or extends all shafts in chunks (spec 2.0).
func ensure_lift_to(f: int) -> bool:
	if shaft_top >= f:
		return true
	var target: int = mini(h_max(), f + int(cfg["shaft_chunk_floors"]) - 1)
	if open_shaft_xs.is_empty():
		return _open_shaft(int((cfg["shaft_xs"] as Array)[0]), target)
	return _extend_shafts(target)


func _column_slab_cost(x: int, top: int) -> int:
	var c: int = 0
	for f: int in range(0, top + 1):
		for cx: int in range(x, x + 4):
			if model.structure_at(Vector2i(cx, f)) == "":
				c += model.catalog.get_def("lobby" if f == 0 else "floor").cost
	return c


func _open_shaft(x: int, top: int) -> bool:
	var def: FacilityDef = model.catalog.get_def("lift")
	var cost: int = model.shaft_cost(def, top + 1, 1) + _column_slab_cost(x, top)
	if not _afford(cost):
		return false
	for f: int in range(0, top + 1):
		if not ensure_slab(f, x, 4):
			return false
	if model.place_shaft("lift", Vector2i(x, 0), top + 1) != TowerModel.Result.OK:
		return false
	open_shaft_xs.append(x)
	open_shaft_xs.sort()
	shaft_top = top
	actions_today += 1
	actions_total += 1
	actions_q += 1
	if _depart_set:
		model.set_shaft_depart_wait(_shaft_uid(x), int(cfg["depart_wait_s"]))
	_rezone()
	return true


func _extend_shafts(top: int) -> bool:
	var def: FacilityDef = model.catalog.get_def("lift")
	var add: int = top - shaft_top
	var cost: int = 0
	for x: int in open_shaft_xs:
		cost += add * def.cost
		for f: int in range(shaft_top + 1, top + 1):
			cost += 4 * model.catalog.get_def("floor").cost
	if not _afford(cost):
		return false
	for x2: int in open_shaft_xs:
		for f2: int in range(shaft_top + 1, top + 1):
			if not ensure_slab(f2, x2, 4):
				return false
		if model.place_shaft("lift", Vector2i(x2, shaft_top + 1), add) != TowerModel.Result.OK:
			return false
	shaft_top = top
	actions_today += 1
	actions_total += 1
	actions_q += 1
	_rezone()
	return true


## Re-applies zoned stop lists (every shaft added or every shaft_chunk_floors of growth).
func _rezone() -> void:
	var n: int = open_shaft_xs.size()
	for i: int in range(n):
		model.set_shaft_stops(_shaft_uid(open_shaft_xs[i]), BalanceRules.zone_stops(i, n, shaft_top))
	_rezone_top = shaft_top
	_rezone_n = n


## Wait gate the lift rule works against: 0.8 x next tier's wait gate, or the default gate.
func wait_trigger_s() -> float:
	var gate: float = float(cfg["default_wait_gate_s"])
	var row: PrestigeConfig.Row = sim.prestige.row_for(sim.tier() + 1)
	if row != null and row.wait >= 0.0:
		gate = row.wait
	return float(cfg["wait_add_car_frac"]) * gate


## Daily lift rule (spec 2.0): add a car to a shaft whose served floors waited too long; when all shafts are
## full open the next one. `lift_pressure` (red facility on a slow floor) forces one growth step.
func lift_step() -> void:
	if open_shaft_xs.is_empty():
		return
	var thr: float = wait_trigger_s()
	lift_hold = false
	var fired: bool = false
	var any_over: bool = false
	var cars_max: int = sim_of("lift").cars_max
	for x: int in open_shaft_xs:
		var worst: float = float(_shaft_peak.get(x, 0.0))
		if worst > thr or (lift_pressure and not fired):
			any_over = true
			# A quarter has only a few decisions (days_per_quarter), so one car per day cannot keep pace:
			# add one car per full threshold of overshoot (1..max_cars_per_day), each under the reserve rule.
			var want: int = clampi(int(ceilf(worst / maxf(thr, 1.0))), 1, int(cfg["max_cars_per_day"]))
			for _i: int in range(want):
				if _cars(x) >= cars_max:
					break
				if not _afford(sim_of("lift").car_cost):
					lift_hold = true  # lifts take precedence over rooms (spec 2.1 rule 4): save for the car
					break
				if model.set_shaft_cars(_shaft_uid(x), _cars(x) + 1) != TowerModel.Result.OK:
					break
				fired = true
				actions_total += 1
				actions_q += 1
	if any_over and not fired and open_shaft_xs.size() < (cfg["shaft_xs"] as Array).size():
		var all_full: bool = true
		for x2: int in open_shaft_xs:
			all_full = all_full and _cars(x2) >= cars_max
		if all_full:
			if not _open_shaft(int((cfg["shaft_xs"] as Array)[open_shaft_xs.size()]), shaft_top):
				lift_hold = true
	lift_pressure = false


# --- red facilities --------------------------------------------------------------------

## Reads grades at quarter settlement and queues rebuilds (executed at the next daily decision).
func scan_red(rebuildable: Array[String]) -> void:
	_pending.clear()
	var slow: float = float(cfg["rebuild_red_wait_s"])
	var streak: int = int(cfg["rebuild_red_streak"])
	for p: TowerModel.Placement in model.placements():
		var fs: FacilityState = sim.facility_state(p.uid)
		if fs == null or fs.grade != FacilityState.Grade.RED:
			continue
		var w: float = _quarter_floor_wait(p.cell.y)
		if w > slow:
			lift_pressure = true
		elif fs.red_streak >= streak and rebuildable.has(p.def_id) \
				and _pending.size() < int(cfg["rebuild_per_quarter"]):
			_pending.append({"def_id": p.def_id, "floor": p.cell.y, "uid": p.uid})


func _quarter_floor_wait(f: int) -> float:
	var acc: Array = _q_wait.get(f, [0.0, 0])
	return -1.0 if int(acc[1]) == 0 else float(acc[0]) / float(acc[1])


## Executes queued rebuilds: bulldoze, then re-place on the floor with the lowest wait (nearest on ties).
func run_rebuilds(_rebuildable: Array[String]) -> void:
	var todo: Array[Dictionary] = _pending.duplicate()
	_pending.clear()
	for job: Dictionary in todo:
		var old: TowerModel.Placement = _placement_by_uid(int(job["uid"]))
		if old == null:
			continue
		var best_f: int = -1
		var best_w: float = INF
		var id: String = str(job["def_id"])
		var oldf: int = int(job["floor"])
		if model.bulldoze(old.cell) != TowerModel.Result.OK:
			continue
		for f: int in range(1, working_floor + 1):
			if find_slot(id, f) < 0:
				continue
			var w: float = maxf(floor_wait(f), 0.0)
			if w < best_w or (w == best_w and absi(f - oldf) < absi(best_f - oldf)):
				best_w = w
				best_f = f
		if best_f >= 0 and place(id, Vector2i(find_slot(id, best_f), best_f)):
			rebuilds_q += 1


func _placement_by_uid(uid: int) -> TowerModel.Placement:
	for p: TowerModel.Placement in model.placements():
		if p.uid == uid:
			return p
	return null


# --- metrics ---------------------------------------------------------------------------

## Builds the metrics row for a settled quarter and resets the per-quarter accumulators.
func sample_quarter(quarter: int, ledger: Ledger) -> Dictionary:
	var h: Dictionary = sim.tier_state.history.back() if not sim.tier_state.history.is_empty() else {}
	var cen: Dictionary = sim.last_census()
	var r: Dictionary = {}
	r["q"] = BalanceMetrics.report_quarter(quarter)
	r["population"] = int(cen.get("total", 0))
	r["pop_worker"] = int(cen.get("worker", 0))
	r["pop_resident"] = int(cen.get("resident", 0))
	r["pop_guest"] = int(cen.get("guest", 0))
	r["pop_visitor"] = int(cen.get("visitor", 0))
	r["live_population"] = sim.population()
	r["size_gate"] = float(h.get("size", -1.0))
	r["funds"] = model.funds
	r["closing_funds"] = ledger.closing_funds
	r["rent"] = ledger.rent
	r["sales"] = ledger.snack_sales + ledger.apartment_sales
	r["hotel"] = ledger.hotel_stays
	r["grants"] = ledger.grants
	r["upkeep"] = ledger.upkeep
	r["construction"] = ledger.construction_net()
	r["income"] = ledger.income_total()
	r["expense"] = ledger.costs_total()
	r["net"] = ledger.income_total() - ledger.costs_total()
	r["content"] = float(h.get("content", -1.0))
	r["wait_s"] = float(h.get("wait", -1.0))
	r["mix"] = float(h.get("mix", -1.0))
	r["tier"] = sim.tier()
	var aw: PackedStringArray = PackedStringArray()
	for t: Variant in sim.tier_state.awarded_quarter.keys():
		aw.append("%d:%d" % [int(t), int(sim.tier_state.awarded_quarter[t])])
	r["awarded_q"] = ";".join(aw) if not aw.is_empty() else "-1"
	r["hold_count"] = int(h.get("hold_count", 0))
	r["qualifies"] = bool(h.get("qualifies", false))
	r["build_met"] = bool(h.get("build_met", false))
	var wmax: float = -1.0
	var wsum: float = 0.0
	var wn: int = 0
	for f: Variant in _q_wait:
		var acc: Array = _q_wait[f]
		var m: float = float(acc[0]) / float(acc[1])
		wmax = maxf(wmax, m)
		wsum += m
		wn += 1
	r["lift_wait_max_s"] = wmax
	r["lift_wait_mean_s"] = wsum / float(wn) if wn > 0 else -1.0
	var grades: Dictionary = {FacilityState.Grade.RED: 0, FacilityState.Grade.AMBER: 0,
			FacilityState.Grade.GREEN: 0, FacilityState.Grade.GREY: 0}
	var counts: Dictionary = {}
	var shafts: int = 0
	var cars: int = 0
	for p: TowerModel.Placement in model.placements():
		counts[p.def_id] = int(counts.get(p.def_id, 0)) + 1
		var fs: FacilityState = sim.facility_state(p.uid)
		if fs != null:
			grades[fs.grade] = int(grades[fs.grade]) + 1
		if p.def_id == "lift":
			shafts += 1
			cars += int(p.config.get("cars", 1))
	r["red_count"] = grades[FacilityState.Grade.RED]
	r["amber_count"] = grades[FacilityState.Grade.AMBER]
	r["green_count"] = grades[FacilityState.Grade.GREEN]
	r["grey_count"] = grades[FacilityState.Grade.GREY]
	r["negative_funds"] = model.funds < 0
	_add_diagnosis(r)
	r["floors"] = working_floor
	r["shafts"] = shafts
	r["cars"] = cars
	for id: String in counts:
		r["n_" + id] = counts[id]
	r["rebuilds"] = rebuilds_q
	r["idle_rich"] = idle_rich_q
	r["actions"] = actions_q
	rebuilds_q = 0
	idle_rich_q = 0
	actions_q = 0
	_q_wait = {}
	scan_red(_rebuildable)
	return r

var _rebuildable: Array[String] = []


## Ids the rebuild rule may touch (set by the runner from the strategy).
func set_rebuildable(ids: Array[String]) -> void:
	_rebuildable = ids


## Diagnosis columns: unmet next-tier requirements ("size|content|build:x", "-" when none) and the mean
## stress / service / score over rated (non-grey) content facilities of the next tier row's content types.
func _add_diagnosis(r: Dictionary) -> void:
	var prog: Dictionary = sim.tier_progress()
	var unmet: PackedStringArray = PackedStringArray()
	for row: Dictionary in (prog["rows"] as Array):
		if not bool(row["met"]):
			unmet.append(str(row["id"]))
	r["unmet"] = "|".join(unmet) if not unmet.is_empty() else "-"
	var n: int = 0
	var st: float = 0.0
	var sv: float = 0.0
	var sc: float = 0.0
	for p: TowerModel.Placement in model.placements():
		var fs: FacilityState = sim.facility_state(p.uid)
		if fs == null or fs.grade == FacilityState.Grade.GREY or not sim.prestige.content_types.has(p.def_id):
			continue
		n += 1
		st += fs.last_stress_avg
		sv += fs.last_service
		sc += fs.last_score
	r["fac_stress"] = st / float(n) if n > 0 else -1.0
	r["fac_service"] = sv / float(n) if n > 0 else -1.0
	r["fac_score"] = sc / float(n) if n > 0 else -1.0
