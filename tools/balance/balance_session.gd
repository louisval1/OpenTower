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
var action_bonus: int = 0  ## Extra daily actions a strategy grants itself (S2 only, when cash idles); 0 for every other bot.
var service_x: int = -1  ## Service lift column x once planned (kept free of rooms from `service_from` up), -1 none.
var service_from: int = 0
var service_top: int = -1  ## Top floor of the service lift, -1 = none placed.
var hub_hold: bool = false  ## Tier IV hub is wanted but unaffordable: other room purchases wait so funds can build up.
var lift_hold: bool = false  ## Lift growth is wanted but unaffordable: room purchases wait (spec 2.1 rule 4).
var lift_pressure: bool = false  ## A red facility sits on a floor with a long wait: force lift growth.

var stacks: Dictionary = {}  ## stack index k >= 1 -> {base, top, xs: Array[int]}: local lifts above a sky lobby (floor 30 k).
const GARDEN_RETRY_DAYS: int = 10
const GARDEN_REPLACEABLE: Array[String] = ["office", "condo", "hotel_double", "hotel_single", "snack_bar", "apartment"]
var util_plants: Dictionary = {}  ## shaft x -> {utility: plant uid} (BalanceUtilities registry, filled lazily).
var util_expansions: int = 0  ## Finished utility expansions (column `util_expansions`).
var util_bad_x: Array[int] = []  ## Shaft columns whose build was refused 3 times: never picked again.
var util_uppers: Dictionary = {}  ## lower shaft x -> true once an upper stack was built above its riser cap.
var util_blocked: Dictionary = {}  ## base stack x -> true once a non-removable room refused its riser.
var util_ties: Dictionary = {}  ## "upper_lower" -> true once an upper stack is branch-tied to a lower stack.
var util_pending: Dictionary = {}  ## Expansion in progress: {utility, x}; retried each day until done.
var express_top: int = -1  ## Top floor of the express lift column, -1 = none.
var sky_note: String = ""  ## Why a sky/express step the sim refused (first occurrence), "" when none.
var missing_ids: Dictionary = {}  ## build ids named by a tier row but absent from the catalog.

var event_counts: Dictionary = {"ev_started": 0, "ev_fire": 0, "ev_scare": 0, "ev_power_cut": 0, "ev_pests": 0,
		"ev_critic": 0, "ev_ended": 0, "ev_lost": 0, "ev_destroyed": 0}  ## Cumulative, filled by the event signals (read only).
const _EVENT_COLUMN: Dictionary = {"fire": "ev_fire", "security_scare": "ev_scare", "power_cut": "ev_power_cut",
		"pests": "ev_pests", "critic": "ev_critic"}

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
	s.sim.events.event_started.connect(s._on_event_started)
	s.sim.events.event_ended.connect(s._on_event_ended)
	StarterCore.apply(s.model, s.sim.utilities.cfg)  # new game: free plants and the 8-floor utility shaft
	return s


## Sets the sim event config's event_rate_scale (0 turns natural events off). Call before the first tick.
func set_event_rate_scale(scale: float) -> void:
	sim.events.config.event_rate_scale = scale


# --- small queries ---------------------------------------------------------------------

func action_cap() -> int:
	return int(cfg["actions_per_day"]) + action_bonus


## Top floor the bot may build now: `h_max` (29, the 30-floor limit of one lift) until the express lift is
## unlocked (tier III), then `h_max_sky` (spec 2.0: sky lobby at 30 and a second lift stack there).
func h_max() -> int:
	var sky: int = int(cfg.get("h_max_sky", 0))
	if sky > 0 and model.check_place("express_lift", Vector2i(int(cfg["express_x"]), 0)) != TowerModel.Result.LOCKED:
		return sky
	return int(cfg["h_max"])


func sky_every() -> int:
	return int(cfg.get("sky_every", 30))


## First sky-lobby floor (config `sky_first`, default `sky_every`): stack 0 always runs to it, so the pre-tier-III
## tower (one lift stack to floor 29) is the same whatever `sky_every` is.
func sky_first() -> int:
	return int(cfg.get("sky_first", sky_every()))


## Local-lift stack number of floor `f` (1 = the stack above the first sky lobby), 0 below `sky_first`.
func stack_k(f: int) -> int:
	return 0 if f < sky_first() else (f - sky_first()) / sky_every() + 1


## Base (sky lobby floor) of local-lift stack `k` >= 1.
func stack_base(k: int) -> int:
	return sky_first() + (k - 1) * sky_every()


## X cells of every express column: `express_x` plus the optional `express_extra_xs` (config).
func express_xs() -> Array[int]:
	var out: Array[int] = [int(cfg["express_x"])]
	for x: Variant in (cfg.get("express_extra_xs", []) as Array):
		out.append(int(x))
	return out


## True for the sky-lobby (concourse) floors 30, 60, 90: they hold lifts and a lobby, no rooms.
func is_concourse(f: int) -> bool:
	return BalanceRules.is_concourse(f, sky_every(), int(cfg.get("h_max_sky", 0)) > 0, sky_first())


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
	BalanceUtilities.sweep(self)
	_day_n += 1
	actions_today = 0
	_last_peak = _day_peak
	_day_peak = {}
	for e: Dictionary in _shaft_entries():
		var sh: LiftShaft = sim.lifts.shaft(_uid_at(int(e["x"]), int(e["base"])))
		if sh != null and sh.peak_boardings >= 10:
			_shaft_peak[_key(e)] = float(sh.peak_wait_steps * sim.lifts.cfg.step_seconds) / float(sh.peak_boardings)
	if not _depart_set and sim.population() > int(cfg["depart_wait_population"]):
		_depart_set = true
		for e2: Dictionary in _shaft_entries():
			if e2["def"] == "lift":
				model.set_shaft_depart_wait(_uid_at(int(e2["x"]), int(e2["base"])), int(cfg["depart_wait_s"]))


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
	if (lift_hold or hub_hold) and def_id != "security_post":
		return false
	if model.lines.config.loads.has(def_id):
		BalanceUtilities.ensure_headroom(self, def_id)
		if not _afford(def.cost):
			return false
		BalanceUtilities.extend_riser(self, cell.y + def.floors_tall - 1)  # the riser must reach the room first
	if model.place(def_id, cell) != TowerModel.Result.OK:
		return false
	BalanceUtilities.connect_room(self, cell)  # tier I auto-branch already drew what is in reach; this adds the rest
	actions_today += 1
	actions_total += 1
	actions_q += 1
	return true


## First free x (left to right inside the configured gaps) where `def_id` fits on floor `f`, else -1.
func find_slot(def_id: String, f: int) -> int:
	var w: int = model.catalog.get_def(def_id).width
	var gaps: Array = cfg["gaps"] as Array
	if int(cfg.get("h_max_sky", 0)) > 0 and f >= sky_first():
		if is_concourse(f):
			return -1
		if stack_k(f) % 2 == 1:
			gaps = cfg["upper_gaps"] as Array
	for g: Variant in gaps:
		var gx: int = int((g as Array)[0])
		var gw: int = int((g as Array)[1])
		for x: int in range(gx, gx + gw - w + 1):
			if _slot_free(x, f, w, def_id):
				return x
	return -1


## Reserved low-floor slot {floor, x, w} of `def_id` (`penthouse_critic` / `cleaning_crew`, config `critic_reserve`)
## while none is built, else an empty Dictionary. Other rooms keep off it so the Critic Suite and its crew land on
## a floor <= `critic_max_floor` even after the low floors fill (run-010).
func reserved_slot(def_id: String) -> Dictionary:
	var br: Dictionary = cfg.get("build_reserve", {}) as Dictionary
	if br.has(def_id):  ## Tier build-list rooms (clinic, recycling_plant) whose 24-wide slot the packed floors would eat
		if count(def_id) > 0:
			return {}
		var e: Dictionary = br[def_id] as Dictionary
		return {"floor": int(e["floor"]), "x": int(e["x"]), "w": int(e.get("w", model.catalog.get_def(def_id).width))}
	var rc: Dictionary = cfg.get("critic_reserve", {}) as Dictionary
	if rc.is_empty() or count(def_id) > 0:
		return {}
	var key: String = "suite_x" if def_id == "penthouse_critic" else ("crew_x" if def_id == "cleaning_crew" else "")
	if key == "" or not rc.has(key):
		return {}
	return {"floor": int(rc["floor"]), "x": int(rc[key]), "w": model.catalog.get_def(def_id).width}


func _slot_free(x: int, f: int, w: int, def_id: String = "") -> bool:
	var rids: Array = ["penthouse_critic", "cleaning_crew"]
	rids.append_array((cfg.get("build_reserve", {}) as Dictionary).keys())
	for rid: String in rids:
		if rid == def_id:
			continue
		var r: Dictionary = reserved_slot(rid)
		if not r.is_empty() and int(r["floor"]) == f and x < int(r["x"]) + int(r["w"]) and x + w > int(r["x"]):
			return false
	for uc: int in BalanceUtilities.util_cols(self):  # keep the reserved utility shaft columns free of rooms
		if x < uc + 2 and x + w > uc:
			return false
	if f >= int(cfg.get("upper_from", 30)):  # future upper utility stack columns
		for uc2: int in BalanceUtilities.upper_cols(self):
			if x < uc2 + 2 and x + w > uc2:
				return false
	if int(cfg.get("h_max_sky", 0)) > 0 and f >= 1:
		for ex: int in express_xs():
			if x < ex + int(cfg["express_w"]) and x + w > ex:
				return false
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


## Transit Hub (tier IV, `floors: below`, anchored at its top floor `endgame.hub_top_floor`): slabs for the hub's
## floors, a stairs flight from that top floor up to the lobby (`hub_stairs_x`), then the hub at `hub_x`. Idempotent:
## slabs and stairs that already stand are kept, so a refused or unaffordable step is retried on a later call.
## False when none placed yet (locked, unaffordable, refused) or when a hub already stands.
func place_hub() -> bool:
	var def: FacilityDef = model.catalog.get_def("transit_hub")
	if def == null or count("transit_hub") > 0:
		hub_hold = false
		return false
	var top: int = model.endgame.hub_top_floor
	var x0: int = int(cfg.get("hub_x", 6))
	var sx: int = int(cfg.get("hub_stairs_x", 0))
	if model.check_place("transit_hub", Vector2i(x0, top)) == TowerModel.Result.LOCKED:
		hub_hold = false
		return false
	var stairs: FacilityDef = model.catalog.get_def("stairs")
	# Cost estimate with a x1.4 margin for the basement price slope; the hub itself is checked by `place`.
	var est: int = int(1.4 * (def.cost + stairs.cost + (def.width + stairs.width) * def.floors_tall * model.catalog.get_def("floor").cost))
	if not _afford(est):
		hub_hold = true  # save up: other room purchases wait until the hub is affordable
		return false
	hub_hold = false
	for f: int in range(top, top - def.floors_tall, -1):
		if not ensure_slab(f, x0, def.width):
			return false
	if not ensure_slab(top, sx, stairs.width):
		return false
	if model.placement_at(Vector2i(sx, top)) == null and not place("stairs", Vector2i(sx, top)):
		return false
	if model.check_place("transit_hub", Vector2i(x0, top)) == TowerModel.Result.OCCUPIED:
		# Plants built before tier III sit in the hub box: bulldoze them; the utility code rebuilds elsewhere.
		for pl: TowerModel.Placement in model.placements():
			if (pl.def_id == "power_station" or pl.def_id == "water_pumphouse") and pl.cell.x < x0 + def.width \
					and pl.cell.x + pl.width > x0 and pl.cell.y <= top and pl.cell.y + pl.floors_tall > top - def.floors_tall:
				var uid: int = pl.uid
				if model.bulldoze(pl.cell) == TowerModel.Result.OK:
					BalanceUtilities.forget_plant(self, uid)
	var okp: bool = place("transit_hub", Vector2i(x0, top))
	return okp


## Starts the next floor: lifts first when it is above the stairs, then slab, then the stairs flight.
func advance_floor() -> bool:
	var f: int = working_floor + 1
	if f > h_max() or lift_hold or hub_hold:
		return false
	var stairs_top: int = int(cfg["stairs_top_floor"])
	if f > stairs_top:
		if is_concourse(f):
			if not ensure_concourse(f):
				return false
		elif not ensure_lift_to(f):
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
	top = service_cap(from_floor, top)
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


## Highest floor a service lift may reach: it stops below the first sky-lobby (concourse) floor above `from_floor`,
## because the sky run owns every cell of that floor (check_place_sky_run refuses an occupied run, result OCCUPIED).
func service_cap(from_floor: int, top: int) -> int:
	if int(cfg.get("h_max_sky", 0)) <= 0:
		return top
	for c: int in range(sky_first(), top + 1, sky_every()):
		if c > from_floor and is_concourse(c):
			return c - 1
	return top


## Result text plus the first blocking placement (def_id, cell) among `cells`, for sky_note diagnostics.
func _refusal_detail(r: TowerModel.Result, cells: Array[Vector2i]) -> String:
	var txt: String = "%s (%d)" % [TowerModel.result_text(r), r]
	for c: Vector2i in cells:
		var p: TowerModel.Placement = model.placement_at(c)
		if p != null:
			return "%s, blocked by %s at %s" % [txt, p.def_id, str(c)]
	return txt


func _is_lift_cell(x: int, f: int) -> bool:
	var p: TowerModel.Placement = model.placement_at(Vector2i(x, f))
	return p != null and p.def_id == "service_lift"


## Extends the service lift to `top` (chunked by the caller). False when unaffordable.
func extend_service_lift(top: int) -> bool:
	if service_top < 0:
		return false
	top = service_cap(service_from, top)
	if top <= service_top:
		return true  # capped below a sky lobby: nothing to extend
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
	if f < sky_first() and shaft_top >= f:
		return true
	if f >= sky_first() and int(cfg.get("h_max_sky", 0)) > 0:
		return _ensure_stack_lift(stack_k(f), f)
	var cap0: int = sky_first() - 1 if int(cfg.get("h_max_sky", 0)) > 0 else h_max()
	var target: int = mini(cap0, f + int(cfg["shaft_chunk_floors"]) - 1)
	if open_shaft_xs.is_empty():
		return _open_shaft(int((cfg["shaft_xs"] as Array)[0]), target)
	if not _extend_shafts(target):
		return false
	_open_early_shafts(f)
	return true


## Variant knob `early_shafts` (n) from floor `early_shafts_floor`: opens shafts of stack 0 up to n as soon as the
## tower reaches that floor, instead of waiting for cars to fill (run-009).
func _open_early_shafts(f: int) -> void:
	var want: int = int(cfg.get("early_shafts", 0))
	if want <= 0 or f < int(cfg.get("early_shafts_floor", 0)):
		return
	var xs_all: Array = cfg["shaft_xs"] as Array
	while open_shaft_xs.size() < mini(want, xs_all.size()):
		if not _open_shaft(int(xs_all[open_shaft_xs.size()]), shaft_top):
			return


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


## Every shaft the bot runs: {x, base, def} for stack 0, the upper stacks and the express column.
func _shaft_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x: int in open_shaft_xs:
		out.append({"x": x, "base": 0, "def": "lift"})
	var ks: Array = stacks.keys()
	ks.sort()
	for k: Variant in ks:
		var st: Dictionary = stacks[k] as Dictionary
		for x2: Variant in (st["xs"] as Array):
			out.append({"x": int(x2), "base": int(st["base"]), "def": "lift"})
	if express_top >= 0:
		for ex: int in express_xs():
			out.append({"x": ex, "base": 0, "def": "express_lift"})
	return out


func _key(e: Dictionary) -> int:
	return int(e["base"]) * 1000 + int(e["x"])


func _uid_at(x: int, base: int) -> int:
	var p: TowerModel.Placement = model.placement_at(Vector2i(x, base))
	return p.uid if p != null else 0


func _cars_at(x: int, base: int) -> int:
	return int(model.shaft_config(_uid_at(x, base)).get("cars", 1))


## Daily lift rule (spec 2.0): add a car to a shaft whose served floors waited too long; when all shafts of a
## stack are full open that stack's next shaft. `lift_pressure` (red facility on a slow floor) forces one growth
## step. The express column only gets cars (one column).
func lift_step() -> void:
	if open_shaft_xs.is_empty():
		return
	var thr: float = wait_trigger_s()
	lift_hold = false
	var fired: bool = false
	var over_base: Dictionary = {}  ## stack base -> true when a shaft of it was over the trigger and bought nothing
	var full_base: Dictionary = {}  ## stack base -> false once a shaft of it still has room for cars
	for e: Dictionary in _shaft_entries():
		var base: int = int(e["base"])
		var x: int = int(e["x"])
		var is_lift: bool = e["def"] == "lift"
		var cars_max: int = sim_of(str(e["def"])).cars_max
		var worst: float = float(_shaft_peak.get(_key(e), 0.0))
		var uid: int = _uid_at(x, base)
		if is_lift:
			full_base[base] = bool(full_base.get(base, true)) and _cars_at(x, base) >= cars_max
		if worst > thr or (lift_pressure and not fired and base == 0 and is_lift):
			over_base[base] = true
			# A quarter has only a few decisions (days_per_quarter), so one car per day cannot keep pace:
			# add one car per full threshold of overshoot (1..max_cars_per_day), each under the reserve rule.
			var want: int = clampi(int(ceilf(worst / maxf(thr, 1.0))), 1, int(cfg["max_cars_per_day"]))
			for _i: int in range(want):
				if _cars_at(x, base) >= cars_max:
					break
				if not _afford(sim_of(str(e["def"])).car_cost):
					lift_hold = true  # lifts take precedence over rooms (spec 2.1 rule 4): save for the car
					break
				if model.set_shaft_cars(uid, _cars_at(x, base) + 1) != TowerModel.Result.OK:
					break
				fired = true
				over_base[base] = false
				actions_total += 1
				actions_q += 1
	var xs_all: Array = cfg["shaft_xs"] as Array
	if bool(over_base.get(0, false)) and open_shaft_xs.size() < xs_all.size() and bool(full_base.get(0, false)):
		if not _open_shaft(int(xs_all[open_shaft_xs.size()]), shaft_top):
			lift_hold = true
	for k: Variant in stacks.keys():
		var st: Dictionary = stacks[k] as Dictionary
		var b: int = int(st["base"])
		var sxs: Array = st["xs"] as Array
		if bool(over_base.get(b, false)) and sxs.size() < xs_all.size() and bool(full_base.get(b, false)) and not bool(st.get("closed", false)):
			if not _stack_open_shaft(st, int(xs_all[sxs.size()]) + _stack_dx(int(k), int(xs_all[sxs.size()])), int(st["top"])):
				# A refused (not unaffordable) column is closed for good: holding rooms and the climb on it stalls the tower.
				lift_hold = not bool(st.get("closed", false))
	lift_pressure = false


# --- sky lobbies, express lift, upper lift stacks ---------------------------------------

## Local-lift x shift of stack k: odd stacks sit one cell right of the lower stack's columns, because a lift
## segment directly above a lift segment of the same x merges into one shaft and `floors_max` (30) rejects it.
## Column offset of stack k's lifts from stack 0's (odd stacks shift one cell so the shaft does not merge with the
## column below). The 4-wide lift must keep clear of the 2-wide utility riser columns (`util_cols`): shifted right it
## ran into the riser at x=28 (shaft 24 -> 25..28), the sim refused stack 1 and the tower stalled at floor 30 with
## millions in funds (gate run 8). Then shift left instead.
func _stack_dx(k: int, x0: int = -1) -> int:
	if k % 2 != 1:
		return 0
	if x0 >= 0:
		for uc: int in BalanceUtilities.util_cols(self):
			if x0 + 1 < uc + 2 and x0 + 1 + 4 > uc:
				return -1
	return 1


## Builds the sky lobby run over floor `f` (30, 60, 90) and extends the express lift to it (spec 2.0: sky lobby
## at floor 30, a second lift stack from there). False when unaffordable or the sim refuses (sky_note says why).
func ensure_concourse(f: int) -> bool:
	if express_top >= f:
		return true
	var edef: FacilityDef = model.catalog.get_def("express_lift")
	var from_f: int = express_top + 1 if express_top >= 0 else 0
	var n: int = f - from_f + 1
	var exs: Array[int] = express_xs()
	var cost: int = exs.size() * model.shaft_cost(edef, n, 1 if express_top < 0 else 0) + LOT * (model.catalog.get_def("sky_lobby").cost + model.catalog.get_def("floor").cost)
	if not _afford(cost):
		return false
	if not ensure_slab(f, 0, LOT):
		return false
	var cells: Array[Vector2i] = []
	for x: int in range(LOT):
		cells.append(Vector2i(x, f))
	var r: TowerModel.Result = model.place_sky_run("sky_lobby", cells)
	if r != TowerModel.Result.OK:
		sky_note = sky_note if sky_note != "" else "sky_lobby run floor %d refused: %s" % [f, _refusal_detail(r, cells)]
		return false
	for ex: int in exs:
		r = model.place_shaft("express_lift", Vector2i(ex, from_f), n)
		if r != TowerModel.Result.OK:
			sky_note = sky_note if sky_note != "" else "express_lift %d..%d refused: %s" % [from_f, f, TowerModel.result_text(r)]
			return false
	express_top = f
	var stops: Array[int] = [0]
	for c: int in range(sky_first(), f + 1, sky_every()):
		stops.append(c)
	for ex2: int in exs:
		# Keep the stops already on the shaft: a placed Sky Garden's express stop (Landmark reach test) lives there.
		var all_stops: Array[int] = stops.duplicate()
		var held: TowerModel.Placement = model.placement_at(Vector2i(ex2, 0))
		if held != null:
			for old_f: Variant in (held.config.get("stops", []) as Array):
				if not all_stops.has(int(old_f)):
					all_stops.append(int(old_f))
		model.set_shaft_stops(_uid_at(ex2, 0), all_stops)
		var ecars: int = int(cfg.get("express_cars_min", 1))
		while _cars_at(ex2, 0) < ecars and _afford(sim_of("express_lift").car_cost):
			if model.set_shaft_cars(_uid_at(ex2, 0), _cars_at(ex2, 0) + 1) != TowerModel.Result.OK:
				break
	actions_today += 1
	actions_total += 1
	actions_q += 1
	return true


## Makes the local lifts of stack k reach floor f (opens the stack's first shaft, then extends in chunks).
func _ensure_stack_lift(k: int, f: int) -> bool:
	var base: int = stack_base(k)
	if not stacks.has(k):
		stacks[k] = {"base": base, "top": -1, "xs": [] as Array}
	var st: Dictionary = stacks[k] as Dictionary
	if int(st["top"]) >= f:
		return true
	var target: int = mini(mini(base + sky_every() - 1, h_max()), f + int(cfg["shaft_chunk_floors"]) - 1)
	var xs: Array = st["xs"] as Array
	if xs.is_empty():
		if not _stack_open_shaft(st, int((cfg["shaft_xs"] as Array)[0]) + _stack_dx(k, int((cfg["shaft_xs"] as Array)[0])), target):
			return false
		var xs_cfg: Array = cfg["shaft_xs"] as Array
		var want: int = mini(int(cfg.get("stack_shafts_initial", 1)), xs_cfg.size())
		while (st["xs"] as Array).size() < want:
			if not _stack_open_shaft(st, int(xs_cfg[(st["xs"] as Array).size()]) + _stack_dx(k, int(xs_cfg[(st["xs"] as Array).size()])), target):
				break
		return true
	var def: FacilityDef = model.catalog.get_def("lift")
	var add: int = target - int(st["top"])
	if not _afford(add * def.cost * xs.size() + add * xs.size() * 4 * model.catalog.get_def("floor").cost):
		return false
	for x: Variant in xs:
		for ff: int in range(int(st["top"]) + 1, target + 1):
			if not ensure_slab(ff, int(x), 4):
				return false
		if model.place_shaft("lift", Vector2i(int(x), int(st["top"]) + 1), add) != TowerModel.Result.OK:
			sky_note = sky_note if sky_note != "" else "stack %d extend refused" % k
			return false
	st["top"] = target
	actions_today += 1
	actions_total += 1
	actions_q += 1
	_stack_rezone(k)
	return true


func _stack_open_shaft(st: Dictionary, x: int, top: int) -> bool:
	var base: int = int(st["base"])
	var def: FacilityDef = model.catalog.get_def("lift")
	var cost: int = model.shaft_cost(def, top - base + 1, 1) + 4 * (top - base + 1) * model.catalog.get_def("floor").cost
	if not _afford(cost):
		return false
	for f: int in range(base, top + 1):
		if not ensure_slab(f, x, 4):
			return false
	var r: TowerModel.Result = model.place_shaft("lift", Vector2i(x, base), top - base + 1)
	if r != TowerModel.Result.OK:
		if r == TowerModel.Result.OCCUPIED and not (st["xs"] as Array).is_empty():
			st["closed"] = true  # rooms already stand in this column: keep the stack's existing shafts
		var cells: Array[Vector2i] = []
		for ff: int in range(base, top + 1):
			cells.append(Vector2i(x, ff))
		sky_note = sky_note if sky_note != "" else "stack %d lift at x=%d refused: %s" % [stack_k(base), x, _refusal_detail(r, cells)]
		return false
	(st["xs"] as Array).append(x)
	st["top"] = top
	actions_today += 1
	actions_total += 1
	actions_q += 1
	if _depart_set:
		model.set_shaft_depart_wait(_uid_at(x, base), int(cfg["depart_wait_s"]))
	_stack_rezone(stack_k(base))
	return true


## Zoned stops of stack k: its base (sky lobby) plus an equal band of the stack's floors per shaft.
func _stack_rezone(k: int) -> void:
	var st: Dictionary = stacks[k] as Dictionary
	var xs: Array = st["xs"] as Array
	var base: int = int(st["base"])
	var n: int = xs.size()
	for i: int in range(n):
		model.set_shaft_stops(_uid_at(int(xs[i]), base), BalanceRules.stack_stops(i, n, base, int(st["top"])))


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
	# 03-economy s8: recurring income = rent + sales + hotel + visitor + parking (no grants, no capsule cash).
	r["recurring_income"] = ledger.income_total()
	# Staff rooms' flat room upkeep (wages plus premises, not split by wage_share) by trade.
	r["staff_clean"] = int(counts.get("cleaning_crew", 0)) * _room_upkeep("cleaning_crew")
	r["staff_security"] = int(counts.get("security_post", 0)) * _room_upkeep("security_post")
	_add_diagnosis(r)
	r["floors"] = working_floor
	r["shafts"] = shafts
	r["cars"] = cars
	for id: String in counts:
		r["n_" + id] = counts[id]
	r["rebuilds"] = rebuilds_q
	r["idle_rich"] = idle_rich_q
	r["actions"] = actions_q
	var cf: int = -1
	var cs: int = -1
	for p2: TowerModel.Placement in model.placements():
		if p2.def_id == "penthouse_critic":
			cf = p2.cell.y
			cs = sim.room_state(p2.uid)
			break
	r["critic_floor"] = cf
	r["critic_room_state"] = cs
	r["critic_good"] = sim.events.critic_good
	r["dirty_count"] = sim.dirty_count()
	r["gate_wait_s"] = _gate_wait_s(h)
	var lm: Dictionary = landmark_state()
	r["landmark_count"] = lm["landmark_count"]
	r["landmark_achieved"] = lm["landmark_achieved"]
	r["sky_lobby_count"] = lm["sky_lobby_count"]
	r["garden_ok"] = lm["garden_ok"]
	r["util_unserved"] = BalanceUtilities.unserved(self)
	r["util_expansions"] = util_expansions
	if OS.get_environment("BALANCE_UTIL_DEBUG") != "":
		BalanceUtilities.debug_dump(self, int(r.get("q", -1)))
	r.merge(event_counts)
	rebuilds_q = 0
	idle_rich_q = 0
	actions_q = 0
	_q_wait = {}
	scan_red(_rebuildable)
	return r

## Flat per-quarter upkeep of one placed room of this def id (0 when the def has no sim block).
func _room_upkeep(def_id: String) -> int:
	var d: FacilityDef = model.catalog.get_def(def_id)
	return FacilitySim.from_def(d).upkeep_per_quarter if d != null else 0


var _rebuildable: Array[String] = []
var _garden_retry_day: int = -1  ## Day counter value before which the garden site scan is not repeated.
var _day_n: int = 0


## Landmark progress read from the sim (observation only, never written): hold count, achieved flag,
## sky lobby runs and whether a reached Sky Garden stands at or above the garden floor minimum.
func landmark_state() -> Dictionary:
	return {
		"landmark_count": sim.tier_state.landmark_count,
		"landmark_achieved": sim.tier_state.landmark_achieved,
		"sky_lobby_count": sim.sky_lobby_count(),
		"garden_ok": sim.garden_ok(),
	}


## Builds the Sky Garden once: on a base floor >= the Landmark minimum, below the express top (so the express shaft
## passes its base floor and the stop is switched on by the model), clear of lifts, stairs and sky lobby floors.
## Rooms in the footprint (offices, condos, hotels, bars) are bulldozed. False when no site, unaffordable or refused;
## the site scan then waits `GARDEN_RETRY_DAYS` days. Needs the express lift column (`express_top`).
func place_garden() -> bool:
	var def: FacilityDef = model.catalog.get_def("sky_garden")
	if def == null or count("sky_garden") > 0 or express_top < 0:
		return false
	if model.check_place("sky_garden", Vector2i(0, 1)) == TowerModel.Result.LOCKED:
		return false
	if _day_n < _garden_retry_day or not _afford(def.cost + 2 * model.catalog.get_def("floor").cost):
		return false
	var min_f: int = int(sim.prestige.landmark_garden_min_floor)
	var best: Vector2i = Vector2i(-1, -1)
	var best_n: int = 1 << 30
	var hi: int = mini(express_top - 1, working_floor - def.floors_tall + 1)
	for f: int in range(min_f, hi + 1):
		var blocked: bool = false
		for ff: int in range(f, f + def.floors_tall):
			if is_concourse(ff):
				blocked = true
		if blocked:
			continue
		for x: int in range(LOT - def.width, -1, -1):
			var n: int = _garden_site_rooms(x, f, def)
			if n >= 0 and n < best_n:
				best_n = n
				best = Vector2i(x, f)
	if best.x < 0:
		_garden_retry_day = _day_n + GARDEN_RETRY_DAYS
		sky_note = sky_note if sky_note != "" else "sky_garden: no lift-free %d-wide site on floors %d..%d" % [def.width, min_f, hi + def.floors_tall - 1]
		return false
	var seen: Dictionary = {}
	for ff2: int in range(best.y, best.y + def.floors_tall):
		for x2: int in range(best.x, best.x + def.width):
			var pl: TowerModel.Placement = model.placement_at(Vector2i(x2, ff2))
			if pl != null and not seen.has(pl.uid):
				seen[pl.uid] = true
				model.bulldoze(pl.cell)
	if not place("sky_garden", best):
		_garden_retry_day = _day_n + GARDEN_RETRY_DAYS
		sky_note = sky_note if sky_note != "" else "sky_garden at %d,%d refused: %s" % [best.x, best.y, TowerModel.result_text(model.check_place("sky_garden", best))]
		return false
	return true


## Rooms a garden footprint at (x, f) would replace, -1 when it holds anything not replaceable (lifts, stairs,
## service lift, security, crews, the critic suite, sky lobby cells) or lacks a floor slab.
func _garden_site_rooms(x: int, f: int, def: FacilityDef) -> int:
	var n: int = 0
	var seen: Dictionary = {}
	for ff: int in range(f, f + def.floors_tall):
		for x2: int in range(x, x + def.width):
			if model.structure_at(Vector2i(x2, ff)) != "floor":
				return -1
			var pl: TowerModel.Placement = model.placement_at(Vector2i(x2, ff))
			if pl == null or seen.has(pl.uid):
				continue
			seen[pl.uid] = true
			if not GARDEN_REPLACEABLE.has(pl.def_id) or pl.floors_tall != 1:
				return -1
			n += 1
	return n


## Wait threshold (game s) the last tier check compared the measured peak wait against: the wait gate of the row
## it targeted (`history.target_tier`), -1 when there is no check yet or the row has no wait gate. Observation only.
func _gate_wait_s(h: Dictionary) -> float:
	if h.is_empty():
		return -1.0
	var row: PrestigeConfig.Row = sim.prestige.row_for(int(h.get("target_tier", 0)))
	return row.wait if row != null and row.wait >= 0.0 else -1.0


func _on_event_started(rec: EventRecord) -> void:
	event_counts["ev_started"] = int(event_counts["ev_started"]) + 1
	var col: String = str(_EVENT_COLUMN.get(rec.type, ""))
	if col != "":
		event_counts[col] = int(event_counts[col]) + 1


func _on_event_ended(rec: EventRecord) -> void:
	event_counts["ev_ended"] = int(event_counts["ev_ended"]) + 1
	if rec.outcome == EventRecord.LOST:
		event_counts["ev_lost"] = int(event_counts["ev_lost"]) + 1
	event_counts["ev_destroyed"] = int(event_counts["ev_destroyed"]) + rec.destroyed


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
