extends SceneTree
## Round 3 sim-level probe (PRs 159-181). Run: /tmp/gd/godot --headless --path . -s tools/qa/playtest4_sim_probe.gd
## Builds a mixed tower (shops, offices, homes, hotels, security post, cleaning crew) at tier 5 and runs 3 game days at x1.
const OUT := "res://production/qa/evidence/playtest4/sim/"
const SX := 58
var sim: Simulation
var model: TowerModel
var catalog: FacilityCatalog
var dn: DayNight
var rv: RoomVariants

# movement
var step_hist := {}
var max_step := 0.0
var snap_bad := 0
var snap_roll := 0
var walk_frames := 0
var day_t0 := {}
var prev := {}
# per-minute
var prev_min := -1
var role_hour := {}     # "role|hour" -> max count visible
var snap23 := {}        # label counts at sample minutes
var res_log := {}       # uid -> Array [minute, label] transitions (days 1 and 2)
var res_last := {}
var bed_use := {}       # uid -> [def, variant, bed_x, head]
var mism := {"asleep_lit": 0, "awake_dark": 0, "asleep_lit_by_hour": {}, "awake_dark_by_hour": {}, "samples_by_hour": {}}
var mism_ex := []
var snap_lit := {}
var clerk_spawn := {}  # uid -> [spawn minute, first onsite minute, first USING minute]
var clerk_span := {}   # "day|uid" -> [first, last, minutes, def, max]
var light_acc := {}     # "def|hour" -> [n, present, lit, lit_empty, dark_present, samples]
var shop_acc := {}      # "def|hour" -> [placements, staff_want, clerks_drawn, customers_drawn, samples]
var guard_by_hour := {}
var guest_acts := {}
var guest_log := {}
var guest_seen := 0
var no_sleep_sheet := {}
var no_bath := {}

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
	var FL := 15
	for f in range(1, FL + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1): cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
		model.place_shaft("lift", Vector2i(x_lo, 0), FL + 1)
	model.place_shaft("lift", Vector2i(x_hi - 3, 0), FL + 1)
	print("LOBBY ", x_lo, "..", x_hi)
	model.place_shaft("service_lift", Vector2i(SX, 0), FL + 1)
	fill_floor(1, ["bistro", "snack_bar"])
	fill_floor(2, ["office"])
	fill_floor(3, ["office"])
	for f in range(4, 10): fill_floor(f, ["apartment", "condo"])
	fill_floor(10, ["hotel_penthouse", "hotel_double", "hotel_single"])
	fill_floor(11, ["hotel_double", "hotel_single", "hotel_single"])
	fill_floor(12, ["security_post", "cleaning_crew"])
	fill_floor(13, ["event_hall"])
	fill_floor(14, ["clinic", "boutique"])
	fill_floor(15, ["boutique", "clinic"])
	sim = Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	sim.sync_with_model()
	PeopleView.apply_cadence(sim.config)
	var counts := {}
	for pl in model.placements(): counts[pl.def_id] = counts.get(pl.def_id, 0) + 1
	print("PLACED ", counts)
	print("CFG default_speed ", sim.config.default_speed, " walk_speed ", sim.config.walk_speed, " pace_g ", sim.config.pace_g, " minutes_per_real_s_x1 ", sim.clock.minutes_per_real_second(), " walk cells/real s at x1 (cfg) ", sim.config.walk_speed * sim.clock.minutes_per_real_second())
	print("CADENCE home_segment_mean_min ", PeopleView.home_segment_mean_min, " jitter ", PeopleView.home_segment_jitter_min, " (real s at x1: ", PeopleView.home_segment_mean_min / sim.clock.minutes_per_real_second(), ")")
	sim.person_spawned.connect(func(u): if sim.person(u).role == "clerk": clerk_spawn[u] = [sim.clock.minute, -1, -1, sim.person(u).home_uid])
	sim.set_speed(sim.config.default_speed)
	var dt := 1.0 / 30.0
	var t := 0.0
	var t_end_min := 3 * 1440 + 360
	var wall0 := Time.get_ticks_msec()
	var rollover := false
	while sim.clock.minute < t_end_min:
		sim.advance(dt)
		t += dt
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
	var dbg := []
	for pl in model.placements():
		var fsim = sim._fsim(pl.def_id)
		if fsim.staff > 0: dbg.append([pl.def_id, pl.cell, fsim.staff, fsim.clerk_stints(false, 15, 15, 60), sim.planner.is_reachable_from_street(pl)])
	print("CLERKDBG ", dbg.slice(0, 6), " clerk_n ", sim._clerk_n)
	print("wall s ", (Time.get_ticks_msec() - wall0) / 1000.0, " sim real s ", snappedf(t, 0.1))
	var spd := {}
	for d in day_t0.keys(): spd[d] = snappedf(day_t0[d], 0.1)
	print("real s at first frame of each game day ", spd)
	report()
	quit()

func darkness_at(m: int) -> float:
	return dn.sample(float(posmod(m, 1440))).darkness

func act_name(uid: int, gm: float, pl: TowerModel.Placement) -> String:
	var anchors := rv.zone_couch(pl.def_id, pl.variant)
	var zones := rv.zone_pack(pl.def_id, pl.variant)
	var rhythm := PackedFloat32Array([float(sim.config.minutes_per_day), rv.sleep_value("bed_minute", 1380.0), rv.sleep_value("wake_minute", 390.0), rv.sleep_value("offset_minutes", 45.0)])
	var phase := PeopleView._home_hf(uid, -1, 0) * PeopleView.home_segment_mean_min
	var k := floori((gm - phase) / PeopleView.home_segment_mean_min) + 1
	while PeopleView.home_segment_start(uid, k) > gm: k -= 1
	var a := PeopleView.home_zone_act(uid, k, anchors, PeopleView.is_household_room(pl.def_id), true, zones, rhythm)
	return str(PeopleView.HomeAct.keys()[a])

func label_of(v: PersonView, m: int) -> String:
	if v == null or v.state == Person.State.OFFSITE: return "away"
	if v.state != Person.State.USING: return "transit"
	var pl := model.placement(v.facility_uid)
	if pl == null or not PeopleView.is_home_room(pl.def_id): return "other"
	var bed := rv.sleep_value("bed_minute", 1380.0); var wake := rv.sleep_value("wake_minute", 390.0); var off := rv.sleep_value("offset_minutes", 45.0)
	if PeopleView.is_asleep_time(v.uid, float(m), 1440.0, bed, wake, off):
		return "ZZZ" if rv.bed_anchor(pl.def_id, pl.variant) >= 0.0 else "STAND_NIGHT"
	return act_name(v.uid, float(m), pl)

func per_minute(m: int) -> void:
	var mod := posmod(m, 1440)
	var hour := mod / 60
	var day := m / 1440
	var views := sim.people_views(true)
	var vmap := {}
	var rc := {}
	for v in views:
		vmap[v.uid] = v
		if v.state == Person.State.OFFSITE: continue
		var k := "%s|%02d" % [v.role, hour]
		rc[k] = rc.get(k, 0) + 1
	for k in rc: role_hour[k] = maxi(role_hour.get(k, 0), rc[k])
	# labels
	var cnt := {}
	for u in sim._persons:
		var p := sim.person(u)
		if p.role != "resident": continue
		var lb := label_of(vmap.get(u, null), m)
		if day >= 1 and day <= 2:
			if not res_log.has(u): res_log[u] = []
			if res_last.get(u, "") != lb or not res_last.has(u):
				res_log[u].append([m, lb]); res_last[u] = lb
			if mod == 1410 or mod == 180:
				var kk := "%s|%d|%s" % ["23:30" if mod == 1410 else "03:00", day, lb]
				snap23[kk] = snap23.get(kk, 0) + 1
			if lb == "ZZZ" and not bed_use.has(u):
				var pl := model.placement(p.home_uid)
				bed_use[u] = [pl.def_id, pl.variant, rv.bed_anchor(pl.def_id, pl.variant), rv.bed_head_dir(pl.def_id, pl.variant), pl.width * 64]
			if lb == "ZZZ":
				var path := PeopleView.sleep_path_for(PeopleView.sheet_path_for_index(PeopleView.sheet_index_for(p.role, u)))
				if not ResourceLoader.exists(path): no_sleep_sheet[path] = true
	# guests
	if day >= 1 and day <= 2:
		for u in sim._persons:
			var p := sim.person(u)
			if p.role != "guest": continue
			var v: PersonView = vmap.get(u, null)
			if v == null or v.state != Person.State.USING: continue
			var pl := model.placement(v.facility_uid)
			if pl == null or not PeopleView.is_home_room(pl.def_id): continue
			var lb := label_of(v, m)
			if mod >= 960 or mod < 420:
				if not guest_log.has(u): guest_log[u] = []; guest_seen += 1
				if guest_log[u].is_empty() or guest_log[u][-1][1] != lb:
					guest_log[u].append([m, lb, pl.def_id, pl.variant])
				guest_acts[lb] = guest_acts.get(lb, 0) + 1
	# lights (live) + mismatch
	var dark := darkness_at(m)
	for pl in model.placements():
		var d := pl.def_id
		if not GlowModel.has_glow(d) or not (d in ["office", "apartment", "condo", "hotel_single", "hotel_double", "hotel_penthouse"]): continue
		var fs: FacilityState = sim.facility_state(pl.uid)
		var leased: int = 1 if (fs != null and fs.occupied) else 0
		var present: int = sim.present_count(pl.uid)
		if d.begins_with("hotel"):
			present = 1 if (fs != null and fs.room == FacilityState.Room.OCCUPIED) else 0
		var lvl := GlowModel.glow_level(pl.uid, pl.cell, d, present, mod, dark, leased == 1)
		if day >= 1 and day <= 2 and mod % 60 == 30:
			var key := "%s|%02d" % [d, hour]
			var a: Array = light_acc.get(key, [0, 0, 0, 0, 0, 0, 0])
			a[0] += 1
			if present > 0 and GlowModel.has_glow(d) and dark > GlowModel.threshold(pl.uid, pl.cell, d) and not (d != "office" and GlowModel._asleep_for(GlowModel.rules()[d], GlowModel.hash01(3, pl.uid, pl.cell), mod)) and lvl > 0.3: a[5] += 1
			if GlowModel.night_lamp_active(pl.uid, pl.cell, d, mod, dark) and present > 0: a[6] += 1
			if present > 0: a[1] += 1
			if lvl > 0.05: a[2] += 1
			if lvl > 0.05 and present == 0: a[3] += 1
			if lvl <= 0.05 and present > 0: a[4] += 1
			light_acc[key] = a
		# resident asleep vs room lit
		if day >= 1 and day <= 2 and d != "office" and present > 0:
			var rule: Dictionary = GlowModel.rules()[d]
			var h3 := GlowModel.hash01(3, pl.uid, pl.cell)
			var th := GlowModel.threshold(pl.uid, pl.cell, d)
			var gate_open := dark > th
			var glow_asleep := GlowModel._asleep_for(rule, h3, mod)
			var main_lit := gate_open and not glow_asleep and lvl > 0.3
			var nl := GlowModel.night_lamp_active(pl.uid, pl.cell, d, mod, dark)
			var occupants_asleep := 0
			var occupants_awake := 0
			var bed := rv.sleep_value("bed_minute", 1380.0); var wake := rv.sleep_value("wake_minute", 390.0); var off := rv.sleep_value("offset_minutes", 45.0)
			var tenants: Array = fs.tenants if not d.begins_with("hotel") else []
			for tu in tenants:
				var tv: PersonView = vmap.get(tu, null)
				if tv == null or tv.state != Person.State.USING: continue
				if PeopleView.is_asleep_time(tu, float(m), 1440.0, bed, wake, off): occupants_asleep += 1
				else: occupants_awake += 1
			if d.begins_with("hotel"):
				for u in sim._persons:
					var gp := sim.person(u)
					if gp.role == "guest" and gp.home_uid == pl.uid:
						var gv: PersonView = vmap.get(u, null)
						if gv == null or gv.state != Person.State.USING: continue
						if PeopleView.is_asleep_time(u, float(m), 1440.0, bed, wake, off): occupants_asleep += 1
						else: occupants_awake += 1
			var hk := "%02d" % hour
			mism["samples_by_hour"][hk] = mism["samples_by_hour"].get(hk, 0) + occupants_asleep + occupants_awake
			if mod == 1410 or mod == 180:
				var sk := "%s|%s" % ["23:30" if mod == 1410 else "03:00", d]
				var sa: Array = snap_lit.get(sk, [0, 0, 0, 0])
				sa[0] += occupants_asleep; sa[1] += occupants_awake
				if occupants_asleep > 0 and main_lit: sa[2] += occupants_asleep
				if occupants_asleep > 0 and nl: sa[3] += occupants_asleep
				snap_lit[sk] = sa
			if occupants_asleep > 0 and main_lit:
				mism["asleep_lit"] += occupants_asleep
				mism["asleep_lit_by_hour"][hk] = mism["asleep_lit_by_hour"].get(hk, 0) + occupants_asleep
				if mism_ex.size() < 6: mism_ex.append(["asleep_lit", m, d, pl.uid, snappedf(dark, 0.01), "glow bed window says awake"])
			if occupants_awake > 0 and dark > th + 0.2 and glow_asleep and not nl:
				mism["awake_dark"] += occupants_awake
				mism["awake_dark_by_hour"][hk] = mism["awake_dark_by_hour"].get(hk, 0) + occupants_awake
				if mism_ex.size() < 12: mism_ex.append(["awake_dark", m, d, pl.uid, snappedf(dark, 0.01), "glow bed window says asleep"])
	# shops / staff
	if day >= 1 and day <= 2:
		var cc := {}
		for v in views:
			if v.role == "clerk" and v.state == Person.State.USING: cc[v.facility_uid] = cc.get(v.facility_uid, 0) + 1
		for v in views:
			if clerk_spawn.has(v.uid):
				var cs: Array = clerk_spawn[v.uid]
				if cs[1] < 0 and v.state != Person.State.OFFSITE: cs[1] = m
				if cs[2] < 0 and v.state == Person.State.USING: cs[2] = m
		for cu in cc:
			if model.placement(cu) == null: continue
			var ck := "%d|%d" % [day, cu]
			var ce: Array = clerk_span.get(ck, [m, m, 0, model.placement(cu).def_id, 0])
			ce[1] = m; ce[2] += 1; ce[4] = maxi(ce[4], cc[cu])
			clerk_span[ck] = ce
	if day >= 1 and day <= 2 and mod % 60 == 30:
		var per := {}
		for pl in model.placements():
			var fsim = sim._fsim(pl.def_id)
			if fsim.staff <= 0: continue
			var a := [0, 0, 0, 0]
			for u in sim._persons:
				pass
			per[pl.uid] = [pl.def_id, fsim.staff, 0, 0]
		for v in views:
			if v.state != Person.State.USING or not per.has(v.facility_uid): continue
			if v.role == "clerk": per[v.facility_uid][2] += 1
			elif v.role == "visitor": per[v.facility_uid][3] += 1
		for uid in per:
			var r: Array = per[uid]
			var key := "%s|%02d" % [r[0], hour]
			var a: Array = shop_acc.get(key, [0, 0, 0, 0, 0])
			a[0] += 1; a[1] += r[1]; a[2] += r[2]; a[3] += r[3]; a[4] += 1
			shop_acc[key] = a
	if day >= 1 and day <= 2 and mod % 60 == 0:
		var g := 0
		for v in views:
			if v.role == "guard" and v.state != Person.State.OFFSITE: g += 1
		guard_by_hour["%d|%02d" % [day, hour]] = g

func hhmm(m: int) -> String:
	var mod := posmod(m, 1440)
	return "%02d:%02d" % [mod / 60, mod % 60]

func report() -> void:
	var f := FileAccess.open(OUT + "report.txt", FileAccess.WRITE)
	var out := func(s: String) -> void:
		print(s); f.store_line(s)
	# movement
	var modal := 0.0; var modal_n := 0
	for k in step_hist:
		if float(k) > 0.0 and step_hist[k] > modal_n: modal = float(k); modal_n = step_hist[k]
	out.call("MOVE walking frame pairs %d, max step/frame %.4f cells (x30 = %.2f cells/real s), modal nonzero step %.3f (x30 = %.2f), snap_bad %d (at minute rollover frames %d), expected %.4f" % [walk_frames, max_step, max_step * 30.0, modal, modal * 30.0, snap_bad, snap_roll, sim.config.walk_speed * sim.clock.minutes_per_real_second() / 30.0])
	var top := []
	for k in step_hist: top.append([step_hist[k], k])
	top.sort_custom(func(a, b): return a[0] > b[0])
	out.call("MOVE step histogram top8 " + str(top.slice(0, 8)))
	# role by hour
	for r in ["resident", "worker", "guest", "visitor", "clerk", "guard", "staff", "office_worker"]:
		var row := []
		for h in range(24): row.append(role_hour.get("%s|%02d" % [r, h], 0))
		out.call("VISIBLE max onsite by hour %s %s" % [r, str(row)])
	# sleep
	var nres := 0
	for u in sim._persons: if sim.person(u).role == "resident": nres += 1
	out.call("SLEEP residents %d" % nres)
	for kk in snap23.keys(): out.call("SLEEP snap %s = %d" % [kk, snap23[kk]])
	var bed_hist := {}; var wake_list := []; var bed_list := []
	var morning_seqs := {}; var evening_seqs := {}
	var lf := FileAccess.open(OUT + "resident_day_logs.txt", FileAccess.WRITE)
	for u in res_log:
		var lg: Array = res_log[u]
		var line := "uid %d: " % u
		for e in lg: line += "%s %s | " % [hhmm(e[0]), e[1]]
		lf.store_line(line)
		# per day analysis on absolute minutes of day 1 and 2
		for day in [1, 2]:
			var seq := []
			var carry = null
			for e in lg:
				if e[0] < day * 1440: carry = e
				elif e[0] < (day + 1) * 1440: seq.append(e)
			if carry != null: seq.push_front([day * 1440, carry[1]])
			# morning: first label change from ZZZ/STAND to non-sleep, until first away/transit
			var wake_i := -1
			for i in range(seq.size()):
				if seq[i][1] != "ZZZ" and seq[i][1] != "STAND_NIGHT" and i > 0 and (seq[i - 1][1] == "ZZZ" or seq[i - 1][1] == "STAND_NIGHT"):
					wake_i = i; break
			if wake_i >= 0:
				wake_list.append(posmod(seq[wake_i][0], 1440))
				var ms := []
				for i in range(wake_i, seq.size()):
					if seq[i][1] == "away" or seq[i][1] == "transit": break
					if ms.is_empty() or ms[-1] != seq[i][1]: ms.append(seq[i][1])
				var key := " > ".join(ms.slice(0, 6))
				morning_seqs[key] = morning_seqs.get(key, 0) + 1
			var bed_i := -1
			for i in range(seq.size()):
				if seq[i][1] == "ZZZ" or seq[i][1] == "STAND_NIGHT": bed_i = i
			if bed_i >= 0:
				bed_list.append(posmod(seq[bed_i][0], 1440))
				var es := []
				var j := bed_i - 1
				while j >= 0 and seq[j][1] != "away" and seq[j][1] != "transit":
					es.push_front(seq[j][1]); j -= 1
				var key2 := " > ".join(es)
				evening_seqs[key2] = evening_seqs.get(key2, 0) + 1
	lf.close()
	wake_list.sort(); bed_list.sort()
	out.call("SLEEP bed minute-of-day (as drawn) n=%d min %s median %s max %s" % [bed_list.size(), hhmm(bed_list[0]) if bed_list else "-", hhmm(bed_list[bed_list.size() / 2]) if bed_list else "-", hhmm(bed_list[-1]) if bed_list else "-"])
	out.call("SLEEP wake minute-of-day (as drawn) n=%d min %s median %s max %s" % [wake_list.size(), hhmm(wake_list[0]) if wake_list else "-", hhmm(wake_list[wake_list.size() / 2]) if wake_list else "-", hhmm(wake_list[-1]) if wake_list else "-"])
	var mt := []
	for k in morning_seqs: mt.append([morning_seqs[k], k])
	mt.sort_custom(func(a, b): return a[0] > b[0])
	out.call("ROUTINE morning (wake until leaving home), top: " + str(mt.slice(0, 8)))
	var et := []
	for k in evening_seqs: et.append([evening_seqs[k], k])
	et.sort_custom(func(a, b): return a[0] > b[0])
	out.call("ROUTINE evening (arrive home until bed), top: " + str(et.slice(0, 8)))
	var bh := {}
	for u in bed_use:
		var e: Array = bed_use[u]
		var k := "%s v%d bed_x %d head %d of room_px %d" % [e[0], e[1], e[2], e[3], e[4]]
		bh[k] = bh.get(k, 0) + 1
	out.call("BED used by residents (def variant bed_x head): " + str(bh))
	out.call("SLEEP sheets missing for drawn sleepers: " + str(no_sleep_sheet.keys()))
	# lights
	out.call("LIGHTS darkness by hour (:30) " + str(range(24).map(func(h): return snappedf(darkness_at(h * 60 + 30), 0.01))))
	for d in ["office", "apartment", "condo", "hotel_single", "hotel_double", "hotel_penthouse"]:
		var rows := []
		for h in range(24):
			var a: Array = light_acc.get("%s|%02d" % [d, h], [0, 0, 0, 0, 0, 0, 0])
			if a[0] == 0: rows.append("-"); continue
			rows.append("%d/%d/%d/%d/%d/%d/%d" % [a[0] / 2, a[1] / 2, a[2] / 2, a[3] / 2, a[4] / 2, a[5] / 2, a[6] / 2])
		out.call("LIGHTS %s per hour (:30, mean of day1-2) n/present/lit/lit_empty/dark_present/main_lit/night_lamp: %s" % [d, str(rows)])
	out.call("LIGHTS mismatch asleep-in-lit-room occupant-minutes %d by hour %s ; awake-in-dark-room (glow says bedtime, no night lamp) occupant-minutes %d by hour %s ; occupant-minutes sampled by hour %s" % [mism["asleep_lit"], str(mism["asleep_lit_by_hour"]), mism["awake_dark"], str(mism["awake_dark_by_hour"]), str(mism["samples_by_hour"])])
	out.call("LIGHTS snapshots day1+2 key time|def = [asleep occupants, awake occupants, asleep in MAIN-lit room, asleep with only bedside/TV night lamp]: " + str(snap_lit))
	out.call("LIGHTS examples " + str(mism_ex))
	# staff
	var defs := {}
	for k in shop_acc: defs[k.split("|")[0]] = true
	for d in defs:
		var rows := []
		for h in range(24):
			var a: Array = shop_acc.get("%s|%02d" % [d, h], [0, 0, 0, 0, 0])
			if a[4] == 0: rows.append("-"); continue
			rows.append("%.1f/%.1f/%.1f" % [float(a[1]) / a[4], float(a[2]) / a[4], float(a[3]) / a[4]])
		out.call("STAFF %s per hour (:30) mean per room staff_want/clerks_drawn/customers_drawn: %s" % [d, str(rows)])
	for ck in clerk_span:
		var ce: Array = clerk_span[ck]
		var plc := model.placement(int(ck.split("|")[1]))
		out.call("CLERKSPAN day %s %s@floor%d drawn %s-%s (%d min, max %d at once) stints %s" % [ck.split("|")[0], ce[3], plc.cell.y, hhmm(ce[0]), hhmm(ce[1]), ce[2], ce[4], str(sim._fsim(ce[3]).clerk_stints(false, 15, 15, 60))])
	var n_c := 0
	for u in clerk_spawn:
		var cs: Array = clerk_spawn[u]
		var plc := model.placement(cs[3])
		if plc == null or cs[0] / 1440 != 1: continue
		out.call("CLERKTIME uid %d %s@floor%d spawn %s first onsite %s first at room %s" % [u, plc.def_id, plc.cell.y, hhmm(cs[0]), hhmm(cs[1]) if cs[1] >= 0 else "never", hhmm(cs[2]) if cs[2] >= 0 else "never"])
	out.call("GUARDS visible by hour (day|hour) " + str(guard_by_hour))
	var posts := 0; var crews := 0
	for pl in model.placements():
		if pl.def_id == "security_post": posts += 1
		if pl.def_id == "cleaning_crew": crews += 1
	var split := Settlement.staff_split(Settlement.staff_rows(model))
	out.call("FINANCE staff_split %s ; posts %d crews %d ; expected security %d cleaning %d ; guards persons %d (posts x occupants %d) ; population() %d ; persons total %d clerks %d" % [str(split), posts, crews, posts * 1500, crews * 2400, sim._guard_n, posts * sim._fsim("security_post").occupants, sim.population(), sim._persons.size(), sim._clerk_n])
	var cen = sim.census_counts() if sim.has_method("census_counts") else {}
	out.call("CENSUS " + str(cen))
	# guests
	out.call("GUEST persons seen at room: %d, label-minutes %s" % [guest_seen, str(guest_acts)])
	var gi := 0
	for u in guest_log:
		if gi >= 8: break
		gi += 1
		var line := "guest %d: " % u
		for e in guest_log[u]: line += "%s %s(%s v%d) | " % [hhmm(e[0]), e[1], e[2], e[3]]
		out.call(line)
	f.close()
