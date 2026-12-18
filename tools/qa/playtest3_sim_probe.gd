extends SceneTree
## Round 2 sim-level probe (PRs 138, 145-152). Run: /tmp/gd/godot --headless --path . -s tools/qa/playtest3_sim_probe.gd
const OUT := "res://production/qa/evidence/playtest3/sim/"
const FL := 8
const SX := 58
var sim: Simulation
var model: TowerModel
var catalog: FacilityCatalog
var avail := {}      # placement uid -> minute first reachable
var spawn_min := {}  # person uid -> spawn minute
var spawn_pl := {}   # person uid -> placement uid
var first_view := {} # person uid -> {min,x,fp,state}
var paths := {}      # person uid -> Array of [min,x,fp,state]
var arrived := {}
var off_max := 0.0
var off_hist := {}
var states_seen := {}  # uid -> {state:true}
var trip_seen := {}
var walk_xs := {}
var snap_bad := []
var max_step := 0.0
var lift_wait_peak := 0
var queue_mismatch := 0
var stop_off_max := 0.0
var stop_off_min := 1e9
var car_stops := 0
var rider_mismatch := 0.0

func fill_floor(f: int, def: String, w: int) -> void:
	var x := catalog.start_lobby_x
	var x_hi := x + catalog.start_lobby_width - 1
	while x + w - 1 <= x_hi:
		if model.place(def, Vector2i(x, f)) == TowerModel.Result.OK: x += w
		else: x += 1

func _init() -> void:
	catalog = FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	model = TowerModel.new(catalog)
	model.variants = RoomVariants.load_from_file("res://assets/data/room_variants.json")
	model.funds *= 1000
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	for f in range(1, FL + 1):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1): cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	model.place_shaft("lift", Vector2i(SX, 0), FL + 1)
	for f in range(1, 5): fill_floor(f, "office", 9)
	for f in range(5, 7): fill_floor(f, "apartment", 14)
	sim = Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file())
	sim.sync_with_model()
	sim.person_spawned.connect(func(u): spawn_min[u] = sim.clock.minute; spawn_pl[u] = sim.person(u).home_uid)
	print("lobby ", x_lo, "..", x_hi, " pop0 ", sim.population(), " start ", sim.clock.time_text())
	print("speeds ", sim.config.speeds, " default ", sim.config.default_speed, " rspd ", sim.config.real_seconds_per_day, " walk ", sim.config.walk_speed, " band ", sim.config.band_height_frac, " lanes ", sim.config.lane_count)
	report_ladder()
	sim.set_speed(sim.config.default_speed)
	var dt := 1.0 / 30.0
	var t := 0.0
	var late_built := false
	var prev := {}
	var prev_min := -1
	var rollover_log := []
	var t_end_min := 3 * 1440 + 360
	var shaft := sim.lifts.shaft(model.placement_at(Vector2i(SX, 0)).uid)
	var wall0 := Time.get_ticks_msec()
	var day_t0 := {}
	while sim.clock.minute < t_end_min:
		sim.advance(dt)
		t += dt
		var m: int = sim.clock.minute
		if not day_t0.has(m / 1440): day_t0[m / 1440] = t
		# late build to test availability->move-in delay
		if not late_built and m >= 1440 + 600:
			late_built = true
			fill_floor(7, "apartment", 14); fill_floor(8, "office", 9)
			print("late build at min ", m, " day1 10:00")
		# availability
		if m != prev_min:
			prev_min = m
			for pl in model.placements():
				if not avail.has(pl.uid) and sim._fsim(pl.def_id).has_tenants() and sim.planner.is_reachable_from_street(pl):
					avail[pl.uid] = m
		var views := sim.people_views()
		var fmin := sim.clock.time_minutes()
		var cur := {}
		var waiting := {}
		for v in views:
			cur[v.uid] = v
			if not first_view.has(v.uid):
				first_view[v.uid] = [snappedf(fmin, 0.01), snappedf(v.x, 0.01), snappedf(v.floor_pos, 0.01), v.state]
				paths[v.uid] = []
			if not arrived.has(v.uid):
				var pa: Array = paths[v.uid]
				if pa.is_empty() or pa[-1][3] != v.state or absf(pa[-1][2] - v.floor_pos) > 0.99 or (pa.size() < 400 and int(fmin * 10) % 20 == 0 and absf(pa[-1][0] - fmin) > 0.5):
					pa.append([snappedf(fmin, 0.01), snappedf(v.x, 0.01), snappedf(v.floor_pos, 0.01), v.state])
				var pp := sim.person(v.uid)
				if v.state == Person.State.USING and absf(v.floor_pos - pp.home_floor) < 0.01 and absf(v.x - pp.home_x) < 1.0 and v.floor_pos == float(pp.home_floor):
					arrived[v.uid] = fmin
			# floor line offset
			var lane := v.lane
			var foot := PeopleView.foot_position(v.x, v.floor_pos, lane, sim.config.band_height_frac, sim.config.lane_count)
			var line := -v.floor_pos * 256.0 - 32.0
			var off := line - foot.y
			if v.state != Person.State.LIFT_RIDE:
				off_max = maxf(off_max, off)
				var key := "%s_lane%d" % [Person.State.keys()[v.state], lane]
				off_hist[key] = maxf(off_hist.get(key, 0.0), off)
			if v.state == Person.State.LIFT_WAIT:
				waiting[v.shaft_uid] = waiting.get(v.shaft_uid, 0) + 1
			if v.state == Person.State.LIFT_RIDE and v.car_index >= 0:
				var cr := shaft.cars[v.car_index] as LiftCar if v.car_index < shaft.cars.size() else null
				if cr != null: rider_mismatch = maxf(rider_mismatch, absf(sim.lifts.car_floor_pos(cr) - v.floor_pos))
			var d := int(m / 1440)
			if d >= 1 and d <= 1:
				if not states_seen.has(v.uid): states_seen[v.uid] = {}
				states_seen[v.uid][v.state] = true
			# snap-back
			if prev.has(v.uid):
				var p0: PersonView = prev[v.uid]
				if p0.state == Person.State.WALKING and v.state == Person.State.WALKING and p0.floor_pos == v.floor_pos:
					var dx := v.x - p0.x
					var sgn := v.facing
					max_step = maxf(max_step, absf(dx))
					if (sgn != 0 and dx * sgn < -0.001) or absf(dx) > 1.0:
						if snap_bad.size() < 40: snap_bad.append([snappedf(fmin, 0.001), v.uid, snappedf(p0.x, 0.001), snappedf(v.x, 0.001), v.facing])
		for su in waiting:
			lift_wait_peak = maxi(lift_wait_peak, waiting[su])
		prev = cur
		# car stops
		for car in shaft.cars:
			if car.state != LiftCar.State.MOVING:
				var fp := sim.lifts.car_floor_pos(car)
				var r := LiftView.car_rect(SX, 4, fp)
				var o := (-fp * 256.0 - 32.0) - r.end.y  # px car floor sits above the floor line (positive = above)
				stop_off_max = maxf(stop_off_max, o); stop_off_min = minf(stop_off_min, o); car_stops += 1
		# rollover trace: log frames within 0.5 s real around each minute change for first person walking
		if m != (sim.clock.minute) : pass
		if int(day_t0.get(1, 1e9)) <= t and rollover_log.size() < 40 and int(t * 30) % 1 == 0:
			pass
	print("wall s ", (Time.get_ticks_msec() - wall0) / 1000.0, " sim real s ", snappedf(t, 0.1))
	var spd := {}
	for d in day_t0.keys(): spd[d] = snappedf(day_t0[d], 0.1)
	print("real s at start of each game day ", spd)
	report_all()
	quit()

func report_ladder() -> void:
	var lad := []
	for s in sim.config.speeds:
		var mrs: float = 0.0 if s == 0 else s * float(sim.config.minutes_per_day) / sim.config.real_seconds_per_day
		lad.append({"speed": s, "game_min_per_real_s": mrs, "real_s_per_day": (1440.0 / mrs) if mrs > 0 else INF})
	print("LADDER ", lad)

func report_all() -> void:
	var f := FileAccess.open(OUT + "movein_paths.json", FileAccess.WRITE)
	var rows := []
	var bad_inside := 0
	var delays := []
	var x_lo := catalog.start_lobby_x
	for u in first_view:
		var pp := sim.person(u)
		if pp == null: continue
		var pl := model.placement(pp.home_uid)
		var fv: Array = first_view[u]
		var sm: int = spawn_min.get(u, -1)
		var av: int = avail.get(pp.home_uid, -1)
		var outside: bool = float(fv[1]) < 0.0 or float(fv[1]) >= 120.0
		var ok: bool = sm >= 0 and outside and fv[2] == 0.0
		if sm >= 0 and not ok: bad_inside += 1
		if sm >= 0 and av >= 0: delays.append(sm - av)
		rows.append({"uid": u, "def": pl.def_id if pl else "", "home": [pp.home_x, pp.home_floor], "avail_min": av, "spawn_min": sm, "first_view": fv, "first_view_ok": ok, "arrived_min": arrived.get(u, -1), "path": paths[u]})
	f.store_string(JSON.stringify(rows, "\t")); f.close()
	var first_rows := []
	for r in rows:
		if r.spawn_min >= 0: first_rows.append(r)
	print("MOVEIN tenants ", rows.size(), " first_view_bad ", bad_inside, " spawn-avail delay min/max ", (delays.min() if delays else -1), "/", (delays.max() if delays else -1), " n ", delays.size())
	var by := {}
	for r in rows:
		by[r.def] = by.get(r.def, 0) + 1
	print("MOVEIN by def ", by)
	for i in range(mini(6, rows.size())):
		var r = rows[i]
		print("  uid ", r.uid, " ", r.def, " avail ", r.avail_min, " spawn ", r.spawn_min, " first ", r.first_view, " arrived ", r.arrived_min, " path ", str(r.path).substr(0, 260))
	var first_after_spawn := []
	for r in rows:
		if r.spawn_min >= 0: first_after_spawn.append(r.first_view[0] - r.spawn_min)
	print("  first-view lag after spawn (game min) min/max ", first_after_spawn.min(), "/", first_after_spawn.max())
	var narr := 0; var notarr := []
	for r in rows:
		if r.arrived_min >= 0: narr += 1
		else: notarr.append(r.uid)
	print("  arrived ", narr, "/", rows.size(), " not arrived ", notarr.slice(0, 10))
	# late built rooms
	for r in rows:
		if r.avail_min >= 1440 + 600 and r.spawn_min >= 0:
			print("  LATE uid ", r.uid, " ", r.def, " avail ", r.avail_min, " spawn ", r.spawn_min, " delay ", r.spawn_min - r.avail_min)
	# item 5 staffing
	var offs := 0; var occ := {}
	for pl in model.placements():
		if pl.def_id == "office":
			var fs: FacilityState = sim._state_for(pl)
			offs += 1
			occ[fs.tenants.size()] = occ.get(fs.tenants.size(), 0) + 1
	print("STAFF offices ", offs, " tenants-per-office histogram ", occ, " catalog occupants ", sim._fsim("office").occupants)
	print("LIFTQ peak waiting at one shaft (views) ", lift_wait_peak, " queue_draw_max ", sim.lifts.cfg.queue_draw_max, " draw slots ", PeopleView.QUEUE_MAX_PER_ROW * PeopleView.QUEUE_ROWS)
	# item 3
	print("FLOORLINE max person offset px ", snappedf(off_max, 0.01), " by state_lane ", off_hist)
	print("FLOORLINE car floor above floor line px at stops min/max ", snappedf(stop_off_min, 0.01), "/", snappedf(stop_off_max, 0.01), " stops sampled ", car_stops, " rider-car fp mismatch ", rider_mismatch)
	# item 4 snap
	print("SNAP max walking dx per 1/30s frame ", snappedf(max_step, 0.0001), " expected ", 18.75 / 30.0, " bad ", snap_bad.size(), " ", snap_bad.slice(0, 8))
	# idle persons day 1
	var idle := []
	for u in sim._persons:
		var ss: Dictionary = states_seen.get(u, {})
		var p := sim.person(u)
		if p.role != "office_worker" and p.role != "resident": continue
		if ss.is_empty() or (ss.size() == 1 and ss.has(Person.State.USING)) or (ss.size() == 1 and ss.has(Person.State.OFFSITE)):
			idle.append([u, p.role, ss.keys()])
	print("IDLE day1 (never left one state) ", idle.size(), " of ", sim.population(), " ", idle.slice(0, 12))
	home_check()

func home_check() -> void:
	var f := FileAccess.open(OUT + "home_activity.txt", FileAccess.WRITE)
	var names := PeopleView.HomeAct.keys()
	var bad_sit := 0; var sit_n := 0; var tot := 0
	var act_hist := {}; var variants_noanch := []
	var vmax_gap := 0.0
	var per_room := {}
	for p in sim._persons.values():
		if p.role != "resident": continue
		var pl := model.placement(p.home_uid)
		var anchors := model.variants.seat_anchors(pl.def_id, pl.variant)
		var facings := model.variants.seat_facings(pl.def_id, pl.variant)
		if anchors.is_empty() and not variants_noanch.has([pl.def_id, pl.variant]): variants_noanch.append([pl.def_id, pl.variant])
		var org := float(pl.cell.x * 64); var wpx := float(pl.width * 64)
		var out := PackedFloat64Array()
		var hist := {}
		var sat := 0
		for i in range(0, 1440 * 4):
			var gm := i * 0.25
			PeopleView.home_life(p.uid, gm, org, wpx, true, true, out, 75.0 * 64.0, anchors, facings, PeopleView.is_household_room(pl.def_id), true)
			tot += 1
			var sitting := int(out[1]) == PeopleView.HomeKind.OLD_SHEET and int(out[2]) == PeopleView.F_SIT
			var xin: float = out[0] - org
			if xin < 0.0 or xin > wpx: vmax_gap = maxf(vmax_gap, maxf(-xin, xin - wpx))
			if sitting:
				sit_n += 1; sat += 1
				var best := 1e9
				for a in anchors: best = minf(best, absf(xin - a))
				if anchors.is_empty() or best > 1.0:
					bad_sit += 1
			# activity name
			var phase := PeopleView._home_hf(p.uid, -1, 0) * PeopleView.HOME_SEGMENT_MEAN_MIN
			var k := floori((gm - phase) / PeopleView.HOME_SEGMENT_MEAN_MIN) + 1
			while PeopleView.home_segment_start(p.uid, k) > gm: k -= 1
			var a := PeopleView.home_effective_act(p.uid, k, anchors, PeopleView.is_household_room(pl.def_id), true)
			var nm: String = names[a]
			hist[nm] = hist.get(nm, 0) + 1
			act_hist[nm] = act_hist.get(nm, 0) + 1
		f.store_line("uid %d %s var %d anchors %s sit_samples %d acts %s" % [p.uid, pl.def_id, pl.variant, anchors, sat, hist])
	f.close()
	print("HOME residents ", per_room.size(), " samples ", tot, " sitting ", sit_n, " sit_not_on_anchor ", bad_sit, " x_outside_room_px ", vmax_gap)
	print("HOME activity histogram (effective, 15-min-quarter samples) ", act_hist)
	print("HOME variants with no anchors ", variants_noanch)
	var defs := ["apartment", "condo", "hotel_single", "hotel_double", "hotel_penthouse", "penthouse_critic", "office"]
	for d in defs:
		var n := model.variants.count(d)
		var em := []
		for v in range(n):
			if model.variants.seat_anchors(d, v).is_empty(): em.append(v)
		print("VARIANTS ", d, " count ", n, " variants-without-anchors ", em)
