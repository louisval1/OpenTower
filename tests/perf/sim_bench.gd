extends SceneTree
## Headless simulation benchmark (measurement only; no gameplay code is touched).
##
## Run:  godot --headless -s res://tests/perf/sim_bench.gd [-- --quick | --only=<target pop> | --legs=<max_lift_legs>] [-- --out=res://production/perf/baseline-sim.md]
## Builds real towers (offices + apartments + stacked 30-floor lift shafts), lets the real Simulation move
## everyone in and run two full weekdays, and times Simulation.step_minute() per game minute.
## Occupants per room are scaled (data only, in memory) so a 100-floor tower reaches the target population;
## the shipped catalogue tops out near 7,800 on the 120x100 lot (see audit.md).
## Prints one `BENCH ...` line per scenario and writes a markdown report.

const CATALOG_PATH := "res://assets/data/facilities.json"
const SIM_PATH := "res://assets/data/simulation.json"
const LIFT_FLOORS := 29  ## each shaft covers 30 floors (y .. y+29); next shaft starts where this ends
const CARS := 8

## [floors, target population]
const SCENARIOS := [[20, 500], [50, 2000], [100, 5000], [100, 11000]]


## Simulation with phase timers: events, lift run (+cleaner dispatch), lift-event handling.
class TimedSim extends Simulation:
	var t_events: int = 0
	var t_lifts: int = 0
	var t_handle: int = 0
	var _mark: int = 0

	func _process_events(minute: int) -> void:
		var t0 := Time.get_ticks_usec()
		super(minute)
		_mark = Time.get_ticks_usec()
		t_events = _mark - t0

	func _handle_lift_events() -> void:
		var t0 := Time.get_ticks_usec()
		t_lifts = t0 - _mark
		super()
		t_handle = Time.get_ticks_usec() - t0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var quick := args.has("--quick")
	var out_path := "res://production/perf/baseline-sim.md"
	for a in args:
		if a.begins_with("--out="):
			out_path = a.substr(6)
	var legs_override := -1
	for a in args:
		if a.begins_with("--legs="):
			legs_override = int(a.substr(7))
	var only := -1
	for a in args:
		if a.begins_with("--only="):
			only = int(a.substr(7))
	var results: Array[Dictionary] = []
	for sc in SCENARIOS:
		if (quick and sc[1] > 2000) or (only > 0 and sc[1] != only):
			continue
		results.append(run_scenario(sc[0], sc[1], legs_override))
	var md := render(results, legs_override)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(md)
		f.close()
	print(md)
	quit(0)


static func catalog_dict(occ_office: int, occ_apt: int) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	d["rules"]["start_funds"] = 2000000000
	for fdef in d["facilities"]:
		if fdef["id"] == "office":
			fdef["sim"]["occupants"] = occ_office
		elif fdef["id"] == "apartment":
			fdef["sim"]["occupants"] = occ_apt
	return d


## Builds the tower; returns {model, offices, apts, shafts}.
func build(floors: int, occ_office: int, occ_apt: int) -> Dictionary:
	var cat := FacilityCatalog.from_dict(catalog_dict(occ_office, occ_apt))
	var m := TowerModel.new(cat)
	m.variants = RoomVariants.load_from_file("res://assets/data/room_variants.json")
	for f in range(1, floors + 1):
		var cells: Array[Vector2i] = []
		for x in TowerGrid.LOT_CELLS:
			cells.append(Vector2i(x, f))
		m.place_many("floor", cells)
	# Stacked shafts: level k covers floors k*29 .. k*29+29 (30 stops); two columns per level, 8 cars each.
	var shafts := 0
	var k := 0
	while k * LIFT_FLOORS < floors:
		var y0 := k * LIFT_FLOORS
		var n := mini(LIFT_FLOORS + 1, floors - y0 + 1)
		for col in 2:
			var x := 40 + k * 8 + col * 4
			if m.place_shaft("lift", Vector2i(x, y0), n) == TowerModel.Result.OK:
				var p := m.placement_at(Vector2i(x, y0))
				m.set_shaft_cars(p.uid, CARS)
				shafts += 1
		k += 1
	# One stairs flight per floor pair near the lobby for short hops.
	for y in range(0, mini(floors, 3)):
		m.place("stairs", Vector2i(30 if y % 2 == 0 else 34, y))
	var offices := 0
	var apts := 0
	for f in range(1, floors + 1):
		var id := "apartment" if f % 4 == 0 else "office"
		var x := 0
		while x < TowerGrid.LOT_CELLS:
			if m.placement_at(Vector2i(x, f)) != null:
				x = m.placement_at(Vector2i(x, f)).cell.x + m.placement_at(Vector2i(x, f)).width
				continue
			var w := cat.get_def(id).width
			if m.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += w
				if id == "office":
					offices += 1
				else:
					apts += 1
			else:
				x += 1
	return {"model": m, "offices": offices, "apts": apts, "shafts": shafts}


func run_scenario(floors: int, target: int, legs_override: int) -> Dictionary:
	var probe := build(floors, 6, 2)
	var base: int = 6 * int(probe["offices"]) + 2 * int(probe["apts"])
	var factor := maxf(float(target) / float(base), 0.05)
	var occ_o := maxi(1, roundi(6.0 * factor))
	var occ_a := maxi(1, roundi(2.0 * factor))
	var b := build(floors, occ_o, occ_a)
	var model: TowerModel = b["model"]
	var cfg := SimConfig.load_from_file(SIM_PATH)
	if legs_override > 0:
		cfg.lifts.max_lift_legs = legs_override
	var mem0 := OS.get_static_memory_usage()
	var obj0 := Performance.get_monitor(Performance.OBJECT_COUNT)
	var sim := TimedSim.new(model, cfg, PrestigeConfig.load_from_file())
	var mpd := cfg.minutes_per_day
	var total: Array[float] = []  ## per step, ms
	var phase: Array[Vector3] = []  ## events, lifts, handle (ms)
	var absmin: Array[int] = []
	var pop_at: Dictionary = {}
	var steps := 3 * mpd - cfg.start_minute_of_day
	var t_wall := Time.get_ticks_usec()
	for i in steps:
		var t0 := Time.get_ticks_usec()
		sim.step_minute()
		total.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		phase.append(Vector3(sim.t_events, sim.t_lifts, sim.t_handle) / 1000.0)
		absmin.append(sim.clock.minute)
		if sim.clock.minute % mpd == 0:
			pop_at[sim.clock.minute / mpd] = sim.population()
	var wall_s := float(Time.get_ticks_usec() - t_wall) / 1.0e6
	if OS.get_cmdline_user_args().has("--spikes"):
		var order: Array[int] = []
		for i in total.size():
			order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool: return total[a] > total[b])
		for k in mini(8, order.size()):
			var i: int = order[k]
			print("SPIKE pop=%d minute=%d (day %d %02d:%02d) total=%.1f ms events=%.1f lifts=%.1f handle=%.1f" % [
					target, absmin[i], absmin[i] / mpd, (absmin[i] % mpd) / 60, absmin[i] % 60,
					total[i], phase[i].x, phase[i].y, phase[i].z])
	var mem1 := OS.get_static_memory_usage()
	var obj1 := Performance.get_monitor(Performance.OBJECT_COUNT)

	# Windows: day 1 (move-in day) and day 2 (steady weekday); rush 07:30-09:30; lunch 12:00-13:30; evening 17:00-19:00.
	var windows := {
		"day1_all": [mpd, 2 * mpd], "day2_all": [2 * mpd, 3 * mpd],
		"day2_rush_0730_0930": [2 * mpd + 450, 2 * mpd + 570],
		"day2_lunch_1200_1330": [2 * mpd + 720, 2 * mpd + 810],
		"day2_evening_1700_1900": [2 * mpd + 1020, 2 * mpd + 1140],
		"day2_night_0000_0600": [2 * mpd, 2 * mpd + 360],
	}
	var stats: Dictionary = {}
	for key: String in windows:
		var lo: int = windows[key][0]
		var hi: int = windows[key][1]
		var tt := PackedFloat64Array()
		var pe := 0.0
		var pl := 0.0
		var ph := 0.0
		for i in total.size():
			if absmin[i] > lo and absmin[i] <= hi:
				tt.append(total[i])
				pe += phase[i].x
				pl += phase[i].y
				ph += phase[i].z
		tt.sort()
		var n := tt.size()
		var sum := 0.0
		for v in tt:
			sum += v
		stats[key] = {"n": n, "mean": sum / maxf(n, 1.0), "p50": tt[n / 2] if n > 0 else 0.0,
				"p95": tt[mini(n - 1, int(n * 0.95))] if n > 0 else 0.0, "max": tt[n - 1] if n > 0 else 0.0,
				"events": pe / maxf(n, 1.0), "lifts": pl / maxf(n, 1.0), "handle": ph / maxf(n, 1.0)}

	# Pathing: cold plan (tower version bump forces a planner rebuild) vs cached.
	var pl: RoutePlanner = sim.planner
	var cache_n := pl.cache_size()
	var placements := model.placements()
	var dests: Array[TowerModel.Placement] = []
	for p in placements:
		if p.def_id == "office" or p.def_id == "apartment":
			dests.append(p)
	model.version += 1  # invalidate caches exactly as an edit would
	var t0c := Time.get_ticks_usec()
	var ok_cold := 0
	var sample := mini(dests.size(), 200)
	for i in sample:
		if pl.plan_from_street(dests[(i * 7919) % dests.size()]).ok:
			ok_cold += 1
	var cold_ms := float(Time.get_ticks_usec() - t0c) / 1000.0
	var t0w := Time.get_ticks_usec()
	for i in sample:
		pl.plan_from_street(dests[(i * 7919) % dests.size()])
	var warm_ms := float(Time.get_ticks_usec() - t0w) / 1000.0
	# Full re-validation after an edit: sync_with_model walks every person.
	model.version += 1
	var t0s := Time.get_ticks_usec()
	sim.sync_with_model()
	var sync_ms := float(Time.get_ticks_usec() - t0s) / 1000.0

	# Per-frame draw feed: people_view_rows for a typical camera and for the whole tower.
	var rows := PackedFloat32Array()
	var cam := Rect2(30.0, 20.0, 60.0, 10.0)
	var t0r := Time.get_ticks_usec()
	var cam_n := 0
	for i in 5:
		cam_n = sim.people_view_rows(cam, rows)
	var rows_cam_ms := float(Time.get_ticks_usec() - t0r) / 5000.0
	t0r = Time.get_ticks_usec()
	var all_n := 0
	for i in 5:
		all_n = sim.people_view_rows(Rect2(-5.0, -5.0, 200.0, float(floors) + 10.0), rows)
	var rows_all_ms := float(Time.get_ticks_usec() - t0r) / 5000.0

	var in_trip := 0
	var segs := 0
	for uid in sim.person_ids():
		var p := sim.person(uid)
		if p.trip != null:
			in_trip += 1
	var r := {
		"floors": floors, "target": target, "pop": sim.population(), "occ_office": occ_o, "occ_apt": occ_a,
		"offices": b["offices"], "apts": b["apts"], "shafts": b["shafts"], "placements": model.placements().size(),
		"stats": stats, "wall_s": wall_s, "mem_mb": float(mem1 - mem0) / 1048576.0, "objs": obj1 - obj0,
		"cache": cache_n, "cold_ms": cold_ms, "warm_ms": warm_ms, "ok_cold": ok_cold, "sample": sample,
		"sync_ms": sync_ms, "rows_cam_ms": rows_cam_ms, "rows_all_ms": rows_all_ms, "cam_n": cam_n, "all_n": all_n,
		"pop_by_day": pop_at, "in_trip": in_trip,
	}
	print("BENCH floors=%d target=%d pop=%d day2 mean=%.3f p50=%.3f p95=%.3f max=%.3f ms" % [
		floors, target, r["pop"], stats["day2_all"]["mean"], stats["day2_all"]["p50"], stats["day2_all"]["p95"], stats["day2_all"]["max"]])
	return r


func render(results: Array[Dictionary], legs_override: int) -> String:
	var s := "# Simulation baseline (headless, no GPU)\n\n"
	s += "Generated by `tests/perf/sim_bench.gd` on Godot %s, GDScript, headless (dummy renderer), cloud container CPU.\n" % Engine.get_version_info()["string"]
	s += "Numbers are **cloud CPU, not a browser**: web GDScript runs roughly 2-4x slower (WASM), treat as a lower bound.\n"
	if legs_override > 0:
		s += "\n`max_lift_legs` overridden to %d for this run (shipped value: 2).\n" % legs_override
	s += "\nMethod: real `Simulation.step_minute()` over 3 game days (06:00 day 0 to midnight day 2), each tower filled with offices"
	s += " (3 of 4 floors) and apartments (every 4th floor), two 8-car shafts per 30-floor level, 3 stairs flights at the lobby."
	s += " Occupants per room are scaled in memory to hit the target population. Day 1 is the move-in day, day 2 is a steady weekday.\n\n"
	s += "## Tower set-up\n\n| Floors | Target pop | Actual pop (end d2) | Offices | Apartments | Shafts | Placements | Occupants/office | Occupants/apt |\n|---|---|---|---|---|---|---|---|---|\n"
	for r in results:
		s += "| %d | %d | %d | %d | %d | %d | %d | %d | %d |\n" % [r["floors"], r["target"], r["pop"], r["offices"], r["apts"], r["shafts"], r["placements"], r["occ_office"], r["occ_apt"]]
	s += "\nPopulation at each midnight: "
	for r in results:
		s += "[%d fl/%d] %s  " % [r["floors"], r["target"], str(r["pop_by_day"])]
	s += "\n\n## Sim step cost, ms per game minute (day 2, steady weekday)\n\n"
	s += "| Floors / pop | Window | Steps | mean | p50 | p95 | max | events | lift run | lift events |\n|---|---|---|---|---|---|---|---|---|---|\n"
	for r in results:
		for key: String in ["day2_all", "day2_rush_0730_0930", "day2_lunch_1200_1330", "day2_evening_1700_1900", "day2_night_0000_0600", "day1_all"]:
			var st: Dictionary = r["stats"][key]
			s += "| %d / %d | %s | %d | %.3f | %.3f | %.3f | %.3f | %.3f | %.3f | %.3f |\n" % [r["floors"], r["pop"], key, st["n"], st["mean"], st["p50"], st["p95"], st["max"], st["events"], st["lifts"], st["handle"]]
	s += "\n`events` = `_process_events`; `lift run` = cleaner dispatch + `LiftSystem.run_minute` (time between the two hooks); `lift events` = `_handle_lift_events`. The rest of the step (clock, tenancy at 06:00, census, signals) is `max - sum` in spike steps.\n"
	s += "\n## Frame budget at game speed\n\n"
	s += "`SimClock` runs 1440 min / 120 s = 12 steps/s at 1x, 36 at 3x, 120 at 10x (cap 240 steps/frame). Sim ms per 16.7 ms frame at the day-2 rush mean:\n\n"
	s += "| Floors / pop | 1x | 3x | 10x | 10x at rush p95 |\n|---|---|---|---|---|\n"
	for r in results:
		var m: float = r["stats"]["day2_rush_0730_0930"]["mean"]
		var p95: float = r["stats"]["day2_rush_0730_0930"]["p95"]
		s += "| %d / %d | %.2f ms | %.2f ms | %.2f ms | %.2f ms |\n" % [r["floors"], r["pop"], m * 12.0 / 60.0, m * 36.0 / 60.0, m * 120.0 / 60.0, p95 * 2.0]
	s += "\n(Per frame at 60 fps: steps/frame = 0.2 / 0.6 / 2. A 16.7 ms frame budget also has to hold drawing; web is slower than this CPU.)\n"
	s += "\n## Pathing, edits, draw feed\n\n"
	s += "| Floors / pop | Route cache entries after 3 days | 200 cold plans (ms, incl. graph rebuild) | reachable of 200 | same 200 cached (ms) | `sync_with_model` after an edit (ms) | `people_view_rows` camera 60x10 cells (ms, rows) | whole tower (ms, rows) | Sim heap growth (MB) | Objects created |\n|---|---|---|---|---|---|---|---|---|---|\n"
	for r in results:
		s += "| %d / %d | %d | %.2f | %d | %.2f | %.2f | %.3f (%d) | %.3f (%d) | %.1f | %d |\n" % [r["floors"], r["pop"], r["cache"], r["cold_ms"], r["ok_cold"], r["warm_ms"], r["sync_ms"], r["rows_cam_ms"], r["cam_n"], r["rows_all_ms"], r["all_n"], r["mem_mb"], r["objs"]]
	s += "\nThe sim is `RefCounted` objects only, so it adds no scene nodes; node counts come from `tests/perf/view_bench.gd` (see audit.md).\n"
	return s
