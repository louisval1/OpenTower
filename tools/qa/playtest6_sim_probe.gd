extends SceneTree
## Round 6 sim-level probe (PRs 205-235). Run: /tmp/gd/godot --headless --path . -s tools/qa/playtest6_sim_probe.gd
## Same probe tower as round 3 (playtest4_sim_probe.gd). 3 game days at x1 (day 0 warm-up, days 1-2 measured).
const OUT := "res://production/qa/evidence/playtest6/sim/"
const SX := 46
var sim: Simulation
var model: TowerModel
var catalog: FacilityCatalog
var dn: DayNight
var rv: RoomVariants

var step_hist := {}
var max_step := 0.0
var snap_bad := 0
var snap_roll := 0
var walk_frames := 0
var day_t0 := {}
var prev := {}
var prev_min := -1

var res_min := {}      # "role|uid|day" -> {label: minutes}
var res_seq := {}      # "role|uid|day" -> Array of [minute, label] transitions
var res_last := {}
var res_kinds := {}    # role -> "act/kind" -> minutes (home_life sprite kind)
var snap_sleep := {}   # "time|day|type" -> [asleep, awake, asleep_main_lit, asleep_lamp, asleep_dark]
var lit_mm := {}       # type -> [asleep_mainlit_min, asleep_lamp_min, asleep_dark_min, awake_dark_nolamp_min, asleep_total]
var lit_hour := {}     # "type|hour" -> asleep main lit minutes
var guest_room_min := {} # "uid|day" -> minutes drawn in room
var guest_hour := {}   # hour -> max guests in room
var clerk_spawn := {}
var room_day := {}     # "day|uid" -> {clerk_first, clerk_last, clerk_min, cust_first, cust_last, cust_min, unstaffed_cust_min, max_cust, def, roles}
var spawn_log := []    # [minute, role, home def]
var move_in := {}
var lunch_served := {}   # hour -> count (abs, days 1-2)
var snack_rows := {}     # "day|uid" -> [person_min, max_at_once, first, last, roles]
var hotel_pure := [0, 0]  # [asleep occupant-min in main-lit room where ALL occupants asleep, mixed]
var eve_zero := []
var hub_arr := {}
var tick_us := {}  # day -> [total_us, frames, max_us, solve_frame_us, solve_frames]
var occ_hour := {}  # "def|day|hour" -> [max_present, sum_present_min]
var util_log := []
var couch_rd := {}  # "uid|day" -> couch minutes


func fill_floor(f: int, defs: Array) -> void:
	var x := catalog.start_lobby_x
	var x_hi := x + catalog.start_lobby_width - 1
	var i := 0
	var guard := 0
	while x <= x_hi and guard < 4000:
		guard += 1
		var d: String = defs[i % defs.size()]
		var w: int = catalog.get_def(d).width
		if x + w - 1 <= x_hi and model.place(d, Vector2i(x, f)) == TowerModel.Result.OK:
			x += w; i += 1
		else:
			x += 1

func _init() -> void:
	catalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	model = TowerModel.new(catalog)
	model.variants = RoomVariants.load_from_file("res://assets/data/room_variants.json")
	rv = model.variants
	model.funds *= 1000
	model.tier = 5
	dn = DayNight.load_from_file("res://assets/data/day_night.json")
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	if OS.get_environment("P6_SKY") == "1":
		build_sky(x_lo, x_hi)
		_finish_init()
		return
	var FL := 18
	var ucfg: UtilityConfig = model.lines.config
	ucfg.enforce = true
	ucfg.starter_core = true
	ucfg.starter_riser_floors = FL
	print("STARTER core applied ", StarterCore.apply(model, ucfg))
	for f in range(1, FL + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1): cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	model.place_shaft("lift", Vector2i(x_lo, 0), FL + 1)
	model.place_shaft("lift", Vector2i(x_hi - 3, 0), FL + 1)
	model.place_shaft("service_lift", Vector2i(SX, 0), FL + 1)
	if OS.get_environment("P6_HUBLIFT") == "1": print("HUBLIFT lift (54,-1) ", model.place_shaft("lift", Vector2i(54, -1), FL + 2))
	print("PLACE bistro f1 ", model.place("bistro", Vector2i(66, 1)), " snack f1 x52 ", model.place("snack_bar", Vector2i(52, 1)), " snack x34 ", model.place("snack_bar", Vector2i(34, 1)))
	fill_floor(2, ["office"])
	fill_floor(3, ["office"])
	for f in range(4, 10): fill_floor(f, ["apartment", "condo"])
	fill_floor(10, ["hotel_penthouse", "hotel_double", "hotel_single"])
	fill_floor(11, ["hotel_double", "hotel_single", "hotel_single"])
	fill_floor(12, ["security_post", "cleaning_crew"])
	fill_floor(13, ["event_hall"])
	fill_floor(14, ["clinic", "boutique"])
	fill_floor(15, ["boutique", "clinic"])
	var rc := model.place("cinema", Vector2i(52, 16))
	print("PLACE cinema f16 -> ", rc)
	# transit hub (below ground) and sky garden (floor 50+) attempts
	var hub_res := []
	var bcells: Array[Vector2i] = []
	for x in range(x_lo, x_hi + 1):
		for fy in [-1, -2, -3]: bcells.append(Vector2i(x, fy))
	print("BASEMENT slabs placed ", model.place_many("floor", bcells), " of ", bcells.size())
	var wpl: TowerModel.Placement = null
	for pl0 in model.placements():
		if pl0.def_id == "water_pumphouse" and pl0.cell.y == -1: wpl = pl0
	if wpl != null and OS.get_environment("P6_KEEP_CORE") != "1":
		print("BULLDOZE starter water plant ", model.bulldoze(wpl.cell))
		print("SHAFT down to -2 ", model.place_shaft("utility_shaft", Vector2i(50, -2), 1))
		for u in ["power", "water"]: print("RISER -2 ", u, model.add_line_cells(u, LineNetwork.RISER, [Vector2i(50, -2)] as Array[Vector2i]))
		print("PLACE water plant at -2 ", model.place("water_pumphouse", Vector2i(34, -2)))
		print("WATER branch under plant (49..50,-2) ", model.add_line_cells("water", LineNetwork.BRANCH, [Vector2i(49, -2), Vector2i(50, -2)] as Array[Vector2i]))
	for hy in [-3, -2, -1]:
		var r2 := model.place("transit_hub", Vector2i(x_hi - 29, hy)); hub_res.append([hy, r2])
		if r2 == TowerModel.Result.OK: break
	print("PLACE transit_hub tries ", hub_res)
	var sg := model.place("sky_garden", Vector2i(x_lo + 2, 50))
	print("PLACE sky_garden f50 (no tower below) -> ", sg)
	# hand-drawn power and water branches along every floor row (player-equivalent), tier-5 so no auto-branch
	var nb := {"power": 0, "water": 0}
	for u in ["power", "water"]:
		for f in range(1, FL + 1):
			var bc: Array[Vector2i] = []
			for x in range(x_lo, x_hi + 1): bc.append(Vector2i(x, f))
			nb[u] += model.add_line_cells(u, LineNetwork.BRANCH, bc)
	print("BRANCH cells drawn ", nb)
	var hb: Array[Vector2i] = []
	for x in range(51, x_hi - 28): hb.append(Vector2i(x, -1))
	print("HUB branches power/water (-1) ", model.add_line_cells("power", LineNetwork.BRANCH, hb), " ", model.add_line_cells("water", LineNetwork.BRANCH, hb))
	_finish_init()

func _finish_init() -> void:
	sim = Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	sim.sync_with_model()
	PeopleView.apply_cadence(sim.config)
	var counts := {}
	for pl in model.placements(): counts[pl.def_id] = counts.get(pl.def_id, 0) + 1
	print("PLACED ", counts)
	print("CFG default_speed ", sim.config.default_speed, " walk_speed ", sim.config.walk_speed, " move_in ", sim.config.move_in_min_minutes, "-", sim.config.move_in_max_minutes, " clerk_lead ", sim.config.clerk_lead_min, " tail ", sim.config.clerk_tail_min, " home_day_active ", PeopleView.home_day_active, " wake/bed/off/midday ", PeopleView.home_wake_min, " ", PeopleView.home_bed_min, " ", PeopleView.home_offset_min, " ", PeopleView.home_midday_at)
	sim.person_spawned.connect(func(u):
		var p := sim.person(u)
		var pl := model.placement(p.home_uid)
		spawn_log.append([sim.clock.minute, p.role, pl.def_id if pl != null else "-"])
		if p.role == "clerk": clerk_spawn[u] = [sim.clock.minute, -1, -1, p.home_uid])
	sim.lunch_served.connect(func(u, d): if sim.clock.minute / 1440 >= 1 and sim.clock.minute / 1440 <= 2: lunch_served[d + "|" + str(posmod(sim.clock.minute, 1440) / 60)] = lunch_served.get(d + "|" + str(posmod(sim.clock.minute, 1440) / 60), 0) + 1)
	sim.set_speed(sim.config.default_speed)
	var dt := 1.0 / 30.0
	var t := 0.0
	var t_end_min := 3 * 1440 + 360
	var rollover := false
	var first := true
	while sim.clock.minute < t_end_min:
		var _t0 := Time.get_ticks_usec()
		var _sv0: int = sim.utilities.solve_count
		sim.advance(dt)
		var _dtu := Time.get_ticks_usec() - _t0
		t += dt
		if sim._hub_minute >= 0:
			var _hs := 0
			for hk in sim._hub_arrivals: _hs += sim._hub_arrivals[hk]
			hub_arr[sim._hub_minute] = _hs
		var _dd: int = sim.clock.minute / 1440
		var _tk: Array = tick_us.get(_dd, [0, 0, 0, 0.0, 0])
		_tk[0] += _dtu; _tk[1] += 1; _tk[2] = maxi(_tk[2], _dtu)
		if sim.utilities.solve_count != _sv0: _tk[3] += _dtu; _tk[4] += 1
		tick_us[_dd] = _tk
		if first:
			first = false
			for pl in model.placements():
				var fs: FacilityState = sim.facility_state(pl.uid)
				if fs != null and fs.move_in_minute >= 0: move_in[pl.uid] = [pl.def_id, fs.move_in_minute]
		var m: int = sim.clock.minute
		if not day_t0.has(m / 1440): day_t0[m / 1440] = t
		rollover = m != prev_min
		var views := sim.people_views(false)
		var cur := {}
		for v in views:
			cur[v.uid] = v
			if prev.has(v.uid) and v.state == Person.State.WALKING:
				var p0: PersonView = prev[v.uid]
				if p0.state == Person.State.WALKING and p0.floor_pos == v.floor_pos:
					var dx := v.x - p0.x
					var a := absf(dx)
					walk_frames += 1
					max_step = maxf(max_step, a)
					var key := snappedf(a, 0.001)
					step_hist[key] = step_hist.get(key, 0) + 1
					if (v.facing != 0 and dx * v.facing < -0.001) or a > 1.0:
						snap_bad += 1
						if rollover: snap_roll += 1
		prev = cur
		if rollover:
			prev_min = m
			per_minute(m)
	var spd := {}
	for d in day_t0.keys(): spd[d] = snappedf(day_t0[d], 0.1)
	print("real s at first frame of each game day ", spd)
	report()
	quit()

func build_sky(x_lo: int, x_hi: int) -> void:
	model.lines.config.enforce = false
	var FL := 56
	for f in range(1, FL + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1): cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	print("SKY express lift ", model.place_shaft("express_lift", Vector2i(x_lo, 0), FL + 1))
	print("SKY lift ", model.place_shaft("lift", Vector2i(x_lo + 8, 0), 30))
	print("SKY garden f50 ", model.place("sky_garden", Vector2i(52, 50)))
	print("SKY garden f49 ", model.place("sky_garden", Vector2i(52, 49)))
	for pl0 in model.placements():
		if pl0.def_id == "express_lift":
			print("SKY express config before ", pl0.config)
			var st: Array = (pl0.config.get("stops", []) as Array).duplicate()
			for sf in [0, 50]:
				if not st.has(sf): st.append(sf)
			pl0.config["stops"] = st
			print("SKY stop valid 50 ", model.stop_floor_valid(pl0, 50), " garden express stop ", model.garden_has_express_stop(model.placements().filter(func(q): return q.def_id == "sky_garden")[0]))
	print("SKY office f2 ", model.place("office", Vector2i(46, 2)))

func darkness_at(m: int) -> float:
	return dn.sample(float(posmod(m, 1440))).darkness

var _out := PackedFloat64Array()
func home_label(u: int, p: Person, pl: TowerModel.Placement, m: int) -> String:
	var bed := PeopleView.sleep_setting(rv, "bed_minute", PeopleView.SLEEP_BED_MIN)
	var wake := PeopleView.sleep_setting(rv, "wake_minute", PeopleView.SLEEP_WAKE_MIN)
	var off := PeopleView.sleep_setting(rv, "offset_minutes", PeopleView.SLEEP_OFFSET_MIN)
	if PeopleView.is_asleep_time(u, float(m), 1440.0, bed, wake, off):
		return "SLEEP_BED" if rv.bed_anchor(pl.def_id, pl.variant) >= 0.0 else "SLEEP_STAND"
	var rhythm := PackedFloat32Array([1440.0, bed, wake, off, PeopleView.home_midday_at])
	PeopleView.home_life(u, float(m), float(pl.cell.x * 64), float(pl.width * 64), true, true, _out, sim.config.walk_speed * 64.0,
		rv.zone_couch(pl.def_id, pl.variant), rv.zone_couch_facing(pl.def_id, pl.variant), PeopleView.is_household_room(pl.def_id), true,
		rv.zone_pack(pl.def_id, pl.variant), rhythm, true, -1.0, rv.has_couch_pose(pl.def_id))
	var nm := str(PeopleView.HomeAct.keys()[PeopleView.last_act])
	var k := "%s/kind%d" % [nm, int(_out[1])]
	var rk: Dictionary = res_kinds.get(p.role, {})
	rk[k] = rk.get(k, 0) + 1
	res_kinds[p.role] = rk
	return nm

func per_minute(m: int) -> void:
	var mod := posmod(m, 1440)
	var hour := mod / 60
	var day := m / 1440
	if day < 1 or day > 2: return
	var views := sim.people_views(true)
	var vmap := {}
	for v in views: vmap[v.uid] = v
	var bed := PeopleView.sleep_setting(rv, "bed_minute", PeopleView.SLEEP_BED_MIN)
	var wake := PeopleView.sleep_setting(rv, "wake_minute", PeopleView.SLEEP_WAKE_MIN)
	var off := PeopleView.sleep_setting(rv, "offset_minutes", PeopleView.SLEEP_OFFSET_MIN)
	# occupant labels
	var occ_at := {}  # placement uid -> [asleep, awake, awake_ids]
	var guests_in := 0
	for u in sim._persons:
		var p := sim.person(u)
		if p.role != "resident" and p.role != "guest": continue
		var v: PersonView = vmap.get(u, null)
		var lb := "away"
		if v != null and v.state != Person.State.OFFSITE:
			lb = "transit"
			if v.state == Person.State.USING and v.facility_uid == p.home_uid:
				var pl := model.placement(p.home_uid)
				if pl != null and PeopleView.is_home_room(pl.def_id):
					lb = home_label(u, p, pl, m)
					var oc: Array = occ_at.get(pl.uid, [0, 0])
					if lb.begins_with("SLEEP"): oc[0] += 1
					else: oc[1] += 1
					occ_at[pl.uid] = oc
					if p.role == "guest":
						guests_in += 1
						var gk := "%d|%d" % [u, day]
						guest_room_min[gk] = guest_room_min.get(gk, 0) + 1
					if lb.begins_with("SLEEP") and not PeopleView.is_asleep_time(u, float(m), 1440.0, bed, wake, off): pass
		var key := "%s|%d|%d" % [p.role, u, day]
		var dm: Dictionary = res_min.get(key, {})
		dm[lb] = dm.get(lb, 0) + 1
		res_min[key] = dm
		var sq: Array = res_seq.get(key, [])
		if res_last.get(key + "|l", "") != lb:
			sq.append([mod, lb]); res_last[key + "|l"] = lb
		res_seq[key] = sq
	guest_hour[hour] = maxi(guest_hour.get(hour, 0), guests_in)
	# new facilities occupancy + utilities
	for pl in model.placements():
		if pl.def_id in ["cinema", "transit_hub", "sky_garden", "bistro", "snack_bar", "event_hall", "clinic", "boutique"]:
			var pc: int = sim.present_count(pl.uid)
			var ok2 := "%s|%d|%02d" % [pl.def_id, day, hour]
			var oh: Array = occ_hour.get(ok2, [0, 0, 0])
			oh[0] = maxi(oh[0], pc); oh[1] += pc; oh[2] += 1
			occ_hour[ok2] = oh
	if mod % 60 == 0:
		var st := {}
		for pl in model.placements():
			for u in ["power", "water"]:
				if sim.utilities.draws(pl.uid, u):
					var k3 := "%s|%s|%d" % [pl.def_id, u, sim.utilities.state(pl.uid, u)]
					st[k3] = st.get(k3, 0) + 1
		util_log.append("d%d %02d:00 states %s" % [day, hour, str(st)])
	# lights
	var dark := darkness_at(m)
	for pl in model.placements():
		var d := pl.def_id
		if not (d in ["apartment", "condo", "hotel_single", "hotel_double", "hotel_penthouse"]): continue
		var fs: FacilityState = sim.facility_state(pl.uid)
		var leased: int = 1 if (fs != null and fs.occupied) else 0
		var present: int = sim.present_count(pl.uid)
		if d.begins_with("hotel"):
			present = 1 if (fs != null and fs.room == FacilityState.Room.OCCUPIED) else 0
		var uids: PackedInt32Array = sim.guests_of(pl.uid) if d.begins_with("hotel") else sim.residents_of(pl.uid)
		var ra := -1
		if GlowModel.follows_residents(d) and not (uids.is_empty() and GlowModel.legacy_when_empty(d)):
			ra = 1 if PeopleView.all_asleep_time(uids, float(m), 1440.0, bed, wake, off) else 0
		var lvl := GlowModel.glow_level(pl.uid, pl.cell, d, present, mod, dark, leased == 1, 1.0e9, ra)
		var nl := GlowModel.night_lamp_active(pl.uid, pl.cell, d, mod, dark, ra)
		var oc: Array = occ_at.get(pl.uid, [0, 0])
		var typ := "hotel" if d.begins_with("hotel") else d
		var acc: Array = lit_mm.get(typ, [0, 0, 0, 0, 0])
		var main_lit := lvl > 0.3 and not nl
		if oc[0] > 0:
			acc[4] += oc[0]
			if main_lit:
				acc[0] += oc[0]
				if oc[1] == 0: hotel_pure[0] += oc[0]
				else: hotel_pure[1] += oc[0]
				var hk := "%s|%02d" % [typ, hour]
				lit_hour[hk] = lit_hour.get(hk, 0) + oc[0]
			elif nl or lvl > 0.05: acc[1] += oc[0]
			else: acc[2] += oc[0]
		if oc[1] > 0 and lvl <= 0.05 and dark > 0.6 and not nl: acc[3] += oc[1]
		lit_mm[typ] = acc
		if mod == 1410 or mod == 180 or mod == 1380 or mod == 1440 - 1:
			var sk := "%s|d%d|%s" % [("%02d:%02d" % [hour, mod % 60]), day, typ]
			var sa: Array = snap_sleep.get(sk, [0, 0, 0, 0, 0, 0])
			sa[0] += oc[0]; sa[1] += oc[1]
			if oc[0] > 0 and main_lit: sa[2] += oc[0]
			if oc[0] > 0 and nl: sa[3] += oc[0]
			if oc[0] > 0 and lvl <= 0.05: sa[4] += oc[0]
			if oc[0] > 0 and lvl > 0.05 and not main_lit and not nl: sa[5] += oc[0]
			snap_sleep[sk] = sa
	# shops / staff
	var per := {}
	for pl in model.placements():
		var fsim = sim._fsim(pl.def_id)
		if fsim.staff <= 0: continue
		per[pl.uid] = [0, 0, {}]
	for v in views:
		if v.state != Person.State.USING or not per.has(v.facility_uid): continue
		if v.role == "clerk": per[v.facility_uid][0] += 1
		else:
			per[v.facility_uid][1] += 1
			per[v.facility_uid][2][v.role] = per[v.facility_uid][2].get(v.role, 0) + 1
	for uid in per:
		var r: Array = per[uid]
		var k := "%d|%d" % [day, uid]
		var e: Dictionary = room_day.get(k, {"def": model.placement(uid).def_id, "floor": model.placement(uid).cell.y, "cf": -1, "cl": -1, "cm": 0, "xf": -1, "xl": -1, "xm": 0, "unst": 0, "maxx": 0, "roles": {}, "unst_win": 0})
		if r[0] > 0:
			if e["cf"] < 0: e["cf"] = mod
			e["cl"] = mod; e["cm"] += 1
		if r[1] > 0:
			if e["xf"] < 0: e["xf"] = mod
			e["xl"] = mod; e["xm"] += 1
			e["maxx"] = maxi(e["maxx"], r[1])
			if r[0] == 0: e["unst"] += 1
			for rr in r[2]: e["roles"][rr] = e["roles"].get(rr, 0) + 1
		room_day[k] = e
	var rows := PackedFloat32Array()
	var n := sim.people_view_rows(Rect2(0, -2, 200, 40), rows)
	var cnt := {}
	for i in n:
		var ro := i * Simulation.VIEW_ROW_STRIDE
		if int(rows[ro + 4]) != Person.State.USING: continue
		for pl in model.placements():
			if pl.def_id == "snack_bar" and roundi(rows[ro + 1]) == pl.cell.y and rows[ro] >= pl.cell.x and rows[ro] < pl.cell.x + pl.width:
				var rl: String = sim.person(int(rows[ro + 5])).role
				var k := "%d|%d" % [day, pl.uid]
				var e: Array = snack_rows.get(k, [0, 0, -1, -1, {}])
				e[0] += 1; e[2] = mod if e[2] < 0 else e[2]; e[3] = mod
				e[4][rl] = e[4].get(rl, 0) + 1
				snack_rows[k] = e
				cnt[k] = cnt.get(k, 0) + 1
	for k in cnt: snack_rows[k][1] = maxi(snack_rows[k][1], cnt[k])
	for v in views:
		if clerk_spawn.has(v.uid):
			var cs: Array = clerk_spawn[v.uid]
			if cs[1] < 0 and v.state != Person.State.OFFSITE: cs[1] = m
			if cs[2] < 0 and v.state == Person.State.USING: cs[2] = m

func hhmm(m: int) -> String:
	var mod := posmod(m, 1440)
	return "%02d:%02d" % [mod / 60, mod % 60]

func report() -> void:
	var sfx := "_sky" if OS.get_environment("P6_SKY") == "1" else ("_hublift" if OS.get_environment("P6_HUBLIFT") == "1" else "")
	var f := FileAccess.open(OUT + "report" + sfx + ".txt", FileAccess.WRITE)
	var out := func(s: String) -> void:
		print(s); f.store_line(s)
	var modal := 0.0; var modal_n := 0
	for k in step_hist:
		if float(k) > 0.0 and step_hist[k] > modal_n: modal = float(k); modal_n = step_hist[k]
	out.call("MOVE walking frame pairs %d, max step/frame %.4f (x30 = %.2f cells/s), modal step %.3f (x30 = %.2f), snap_bad %d (at rollover %d)" % [walk_frames, max_step, max_step * 30.0, modal, modal * 30.0, snap_bad, snap_roll])
	var spd := {}
	for d in day_t0.keys(): spd[d] = snappedf(day_t0[d], 0.1)
	out.call("CLOCK real s at first frame of each game day " + str(spd))
	# move-in
	var mi := []
	for u in move_in: mi.append(move_in[u][1])
	mi.sort()
	out.call("MOVEIN cfg %d-%d ; scheduled move_in_minute (abs, n=%d) min %s max %s list %s" % [sim.config.move_in_min_minutes, sim.config.move_in_max_minutes, mi.size(), str(mi[0]) if mi else "-", str(mi[-1]) if mi else "-", str(mi)])
	var sp := {}
	for e in spawn_log:
		if e[1] == "resident": sp[e[0]] = sp.get(e[0], 0) + 1
	var spk := sp.keys(); spk.sort()
	out.call("MOVEIN first resident spawn minutes (abs minute: count) " + str(spk.slice(0, 40).map(func(k): return "%d:%d" % [k, sp[k]])))
	# home routine
	var STEPS := {"morning": ["SHOWER", "TOWEL", "TEETH", "FACE", "COOK"], "evening": ["COOK", "TV", "DISHES", "TEETH"]}
	var NOM := {"SHOWER": 15, "TOWEL": 10, "TEETH": 10, "FACE": 10, "COOK": 25}
	var lf := FileAccess.open(OUT + "resident_day_logs" + sfx + ".txt", FileAccess.WRITE)
	for role in ["resident", "guest"]:
		var rd := 0
		var any_step := {}      # step -> resident-days with >=1 min anywhere in the day
		var step_min := {}      # label -> total minutes
		var morn_n := {}; var morn_full := 0; var morn_all := 0; var morn_cnt := 0; var morn_hist := {}
		var eve_n := {}; var eve_hist := {}; var eve_all := 0; var eve_full := 0; var eve_cnt := 0
		var bed_n := 0
		var home_min_total := 0
		var leave_list := []; var back_list := []
		var morn_steps_per_day := {}
		for key in res_min:
			if not key.begins_with(role + "|"): continue
			var dm: Dictionary = res_min[key]
			var sq: Array = res_seq[key]
			var home := 0
			for lb in dm:
				if lb != "away" and lb != "transit": home += dm[lb]
			if home == 0 and role == "guest": continue
			rd += 1
			for lb in dm:
				step_min[lb] = step_min.get(lb, 0) + dm[lb]
				any_step[lb] = any_step.get(lb, 0) + 1
			if dm.has("SLEEP_BED") or dm.has("SLEEP_STAND"): bed_n += 1
			lf.store_line(key + ": " + " | ".join(sq.map(func(e): return "%s %s" % [hhmm(e[0]), e[1]])))
			if role != "resident": continue
			var evlab := []
			for e in sq:
				if e[0] >= 1020: evlab.append("%s %s" % [hhmm(e[0]), e[1]])
			# morning window: 05:00 - 12:00 labels while at home, minutes per step
			var mm := {}; var em := {}
			var leave := -1; var back := -1
			var cur_lb := ""; var cur_t := 0
			for i in range(sq.size()):
				var t0: int = sq[i][0]
				var t1: int = sq[i + 1][0] if i + 1 < sq.size() else 1440
				var lb: String = sq[i][1]
				if lb == "SLEEP_BED" or lb == "SLEEP_STAND" or lb == "away" or lb == "transit":
					if lb == "away" and leave < 0 and t0 > 300 and t0 < 840: leave = t0
					continue
				var a: int = maxi(t0, 300); var b: int = mini(t1, 720)
				if b > a: mm[lb] = mm.get(lb, 0) + (b - a)
				var a2: int = maxi(t0, 1020)
				if t1 > a2: em[lb] = em.get(lb, 0) + (t1 - a2)
			var ms := 0; var mfull := 0
			for st in STEPS["morning"]:
				if mm.get(st, 0) >= 3: ms += 1
				if mm.get(st, 0) >= NOM[st] * 0.9: mfull += 1
			morn_hist[ms] = morn_hist.get(ms, 0) + 1
			if ms == 5: morn_all += 1
			if mfull == 5: morn_full += 1
			var es := 0
			var evs := {"COOK": 30, "TV": 75, "DISHES": 15, "TEETH": 10}
			for st in evs:
				var got: int = em.get(st, 0) + (em.get("REST_SIT", 0) if st == "TV" else 0) + (em.get("READ", 0) if st == "TV" else 0)
				if got >= 3: es += 1
			eve_hist[es] = eve_hist.get(es, 0) + 1
			if es < 3: out.call("EVE-LOW %s steps %d: %s" % [key, es, " | ".join(evlab)])
			if es == 4: eve_all += 1
			for st in mm: morn_n[st] = morn_n.get(st, 0) + 1
			for st in em: eve_n[st] = eve_n.get(st, 0) + 1
			morn_cnt += 1
		var avg := {}
		for lb in step_min: avg[lb] = snappedf(float(step_min[lb]) / maxi(rd, 1), 0.1)
		out.call("HOME[%s] person-days with time at home %d; avg minutes per person-day per label %s" % [role, rd, str(avg)])
		var anyp := {}
		for lb in any_step: anyp[lb] = "%d/%d" % [any_step[lb], rd]
		out.call("HOME[%s] person-days with >=1 min of label: %s ; slept(bed/stand) %d" % [role, str(anyp), bed_n])
		if role == "resident":
			out.call("HOME[resident] MORNING 05:00-12:00: steps seen (>=3 min each) histogram n_steps:person-days %s ; all 5 steps seen %d/%d ; all 5 at >=90%% of nominal length %d/%d ; person-days per step %s" % [str(morn_hist), morn_all, morn_cnt, morn_full, morn_cnt, str(morn_n)])
			out.call("HOME[resident] EVENING 17:00-bed: steps seen (COOK, TV/seat, DISHES, TEETH) histogram %s ; all 4 seen %d/%d ; person-days per label %s" % [str(eve_hist), eve_all, morn_cnt, str(eve_n)])
	lf.close()
	out.call("HOME sprite kinds used (act/HomeKind 0=old 1=anim 2=home 3=home2 4=bath) per role: " + str(res_kinds))
	# leave/return times of residents (first away after 05:00, first non-away after 15:00)
	var lv := []; var rt := []; var wk := []; var bd := []
	for key in res_seq:
		if not key.begins_with("resident|"): continue
		var sq: Array = res_seq[key]
		var prevlb := ""
		var got_leave := false; var got_ret := false; var got_wake := false
		for e in sq:
			var lb: String = e[1]
			if not got_wake and prevlb.begins_with("SLEEP") and not lb.begins_with("SLEEP") and e[0] > 240 and e[0] < 600:
				wk.append(e[0]); got_wake = true
			if not got_leave and e[0] > 360 and e[0] < 840 and lb == "away" and prevlb != "away":
				lv.append(e[0]); got_leave = true
			if got_leave and not got_ret and e[0] > 900 and lb != "away" and prevlb == "away":
				rt.append(e[0]); got_ret = true
			if lb.begins_with("SLEEP") and not prevlb.begins_with("SLEEP") and e[0] > 1200: bd.append(e[0])
			prevlb = lb
	for pair in [["wake", wk], ["leave", lv], ["return(first non-away after 15:00)", rt], ["bed", bd]]:
		var a: Array = pair[1]; a.sort()
		if a.is_empty(): out.call("TIMES %s: none" % pair[0]); continue
		out.call("TIMES %s n=%d min %s p25 %s median %s p75 %s max %s" % [pair[0], a.size(), hhmm(a[0]), hhmm(a[a.size() / 4]), hhmm(a[a.size() / 2]), hhmm(a[a.size() * 3 / 4]), hhmm(a[-1])])
	# lights
	for typ in lit_mm:
		var a: Array = lit_mm[typ]
		out.call("LIGHTS %s asleep occupant-minutes total %d ; in MAIN-lit room %d ; lamp/dim only %d ; dark %d ; awake-in-dark-no-lamp %d" % [typ, a[4], a[0], a[1], a[2], a[3]])
	var lh := lit_hour.keys(); lh.sort()
	out.call("LIGHTS asleep-in-main-lit by type|hour " + str(lh.map(func(k): return "%s=%d" % [k, lit_hour[k]])))
	var sk := snap_sleep.keys(); sk.sort()
	for k in sk: out.call("LIGHTS snap %s [asleep, awake, asleep+main-lit, asleep+night-lamp, asleep+dark, asleep+other-dim] %s" % [k, str(snap_sleep[k])])
	out.call("LIGHTS hotel asleep-in-main-lit split: all occupants asleep %d min ; mixed (another occupant awake) %d min" % [hotel_pure[0], hotel_pure[1]])
	for pl in model.placements():
		if pl.def_id == "snack_bar":
			var bfs: FacilityState = sim.facility_state(pl.uid)
			out.call("SNACKDBG bar uid %d f%d reachable %s turned_away %d completed %d" % [pl.uid, pl.cell.y, str(bfs.reachable), bfs.turned_away, bfs.completed])
			for fl in [2, 3]:
				var r: RoutePlanner.Route = sim.planner.plan(fl, 40.0, pl.cell.y, RoutePlanner.anchor_x(pl))
				out.call("SNACKDBG route from floor %d x40 ok %s minutes %.1f (lunch_trip_max %.0f)" % [fl, str(r.ok), r.minutes, sim.config.lunch_trip_max_minutes])
	out.call("SNACK lunch_served by def|hour " + str(lunch_served))
	for k in snack_rows: out.call("SNACKROWS day|uid %s person-min %d max %d first %s last %s roles %s" % [k, snack_rows[k][0], snack_rows[k][1], hhmm(snack_rows[k][2]), hhmm(snack_rows[k][3]), str(snack_rows[k][4])])
	# guests
	var gm := {}; var gtot := 0; var gn := 0
	for k in guest_room_min: gtot += guest_room_min[k]; gn += 1
	out.call("GUEST in-room guest-days %d, total in-room minutes %d, mean %.1f h per guest-day ; max guests in rooms by hour %s" % [gn, gtot, float(gtot) / maxi(gn, 1) / 60.0, str(range(24).map(func(h): return guest_hour.get(h, 0)))])
	# staff
	var keys := room_day.keys(); keys.sort()
	for k in keys:
		var e: Dictionary = room_day[k]
		if e["cm"] == 0 and e["xm"] == 0: continue
		out.call("ROOMDAY day %s %s@f%d clerk %s-%s (%d min) | customers/others %s-%s (%d person-min, max %d at once, unstaffed %d min) roles %s" % [k.split("|")[0], e["def"], e["floor"], hhmm(e["cf"]) if e["cf"] >= 0 else "-", hhmm(e["cl"]) if e["cl"] >= 0 else "-", e["cm"], hhmm(e["xf"]) if e["xf"] >= 0 else "-", hhmm(e["xl"]) if e["xl"] >= 0 else "-", e["xm"], e["maxx"], e["unst"], str(e["roles"])])
	for defn in ["bistro", "snack_bar", "boutique", "clinic", "event_hall"]:
		var fsim = sim._fsim(defn)
		out.call("STINTS %s open_hours %s windows %s dwell %d stints %s" % [defn, str(fsim.open_hours), str(fsim.windows_for(false)), fsim.dwell_min, str(fsim.clerk_stints(false, sim.config.clerk_lead_min, sim.config.clerk_tail_min, sim.config.clerk_leave_gap_min))])
	for u in clerk_spawn:
		var cs: Array = clerk_spawn[u]
		var plc := model.placement(cs[3])
		if plc == null or cs[0] / 1440 != 1: continue
		out.call("CLERKTIME uid %d %s@f%d spawn %s first onsite %s first at room %s" % [u, plc.def_id, plc.cell.y, hhmm(cs[0]), hhmm(cs[1]) if cs[1] >= 0 else "never", hhmm(cs[2]) if cs[2] >= 0 else "never"])
	report_extra(out)
	f.close()

func report_extra(out: Callable) -> void:
	# couch
	var rdays := {}
	for key in res_min:
		if key.begins_with("resident|"):
			var dm: Dictionary = res_min[key]
			var home := 0
			for lb in dm:
				if lb != "away" and lb != "transit": home += dm[lb]
			if home > 0: rdays[key] = home
	var cu := 0; var cmin := 0; var cl := []
	for key in rdays:
		var pr: PackedStringArray = key.split("|")
		var cm: int = couch_rd.get("%s|%s" % [pr[1], pr[2]], 0)
		if cm > 0: cu += 1; cmin += cm; cl.append(cm)
	cl.sort()
	out.call("COUCH resident-days at home %d ; with >=1 couch minute %d ; total couch minutes %d ; mean per using day %.1f ; median %s max %s" % [rdays.size(), cu, cmin, float(cmin) / maxi(cu, 1), str(cl[cl.size() / 2]) if cl else "-", str(cl[-1]) if cl else "-"])
	var cacts := {}
	for role in res_kinds:
		for k in res_kinds[role]:
			if k.begins_with("COUCH") or k.begins_with("REST_SIT") or k.begins_with("TV"): cacts["%s %s" % [role, k]] = res_kinds[role][k]
	out.call("COUCH act/kind minutes " + str(cacts))
	# occupancy
	var ks := occ_hour.keys(); ks.sort()
	for k in ks:
		var e: Array = occ_hour[k]
		if (k.begins_with("cinema") or k.begins_with("transit_hub") or k.begins_with("sky_garden")) and e[1] > 0:
			out.call("OCC %s max_present %d mean %.2f" % [k, e[0], float(e[1]) / e[2]])
	var tot := {}
	for k in ks:
		var pr: PackedStringArray = k.split("|")
		var kk := pr[0] + "|d" + pr[1]
		var a: Array = tot.get(kk, [0, 0])
		a[0] += occ_hour[k][1]; a[1] = maxi(a[1], occ_hour[k][0]); tot[kk] = a
	for k in tot: out.call("OCCDAY %s person-minutes %d peak %d" % [k, tot[k][0], tot[k][1]])
	for pl in model.placements():
		if pl.def_id in ["cinema", "transit_hub", "sky_garden"]:
			var fs: FacilityState = sim.facility_state(pl.uid)
			out.call("FAC %s uid %d f%d reachable %s served %d turned_away %d completed %d" % [pl.def_id, pl.uid, pl.cell.y, str(fs.reachable) if fs else "?", fs.served if fs else -1, fs.turned_away if fs else -1, fs.completed if fs else -1])
	# utilities
	for l in util_log: out.call("UTIL " + l)
	out.call("UTIL solve_count %d" % sim.utilities.solve_count)
	for pl in model.placements():
		if pl.def_id in ["power_station", "water_pumphouse"]:
			out.call("PLANT %s uid %d usage %s" % [pl.def_id, pl.uid, str(sim.utilities.plant_usage(pl.uid))])
	var rep := sim._utility_report_rows()
	out.call("SHORTAGE rows %d : %s" % [rep.size(), str(rep.slice(0, 6))])
	var nfo := 0
	for pl in model.placements():
		var fs: FacilityState = sim.facility_state(pl.uid)
		if fs != null and (fs.no_power_minutes > 0 or fs.no_water_minutes > 0): nfo += 1; out.call("DOWNMIN %s uid %d f%d nopower %.0f nowater %.0f" % [pl.def_id, pl.uid, pl.cell.y, fs.no_power_minutes, fs.no_water_minutes])
	out.call("DOWNMIN rooms with any down minutes %d" % nfo)
	for d in tick_us:
		var tk: Array = tick_us[d]
		out.call("TIMING day %d frames %d mean %.1f us/frame max %.1f ms ; frames with a utility solve %d (mean %.1f ms)" % [d, tk[1], float(tk[0]) / maxi(tk[1], 1), tk[2] / 1000.0, tk[4], float(tk[3]) / maxi(tk[4], 1) / 1000.0])
	var ha := {}; var hn := 0
	for mn in hub_arr:
		hn += hub_arr[mn]
		var hk2 := "d%d h%02d" % [mn / 1440, posmod(mn, 1440) / 60]
		ha[hk2] = ha.get(hk2, 0) + hub_arr[mn]
	out.call("HUB reached_hubs %d ; hub arrivals total %d ; per day-hour %s" % [sim.reached_hubs().size(), hn, str(ha)])
	out.call("POP people %d" % sim.population())
