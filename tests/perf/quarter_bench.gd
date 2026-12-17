extends SceneTree
## Quarter-hitch bench (measurement only): runs the scaled big tower across several quarters without
## rendering and prints, per quarter, the settlement step time, the slowest step, the to_dict snapshot
## cost, the JSON size of each sim/tower section and the largest sim keys (growth finder).
## Run: godot --headless -s res://tests/perf/quarter_bench.gd -- [--target=2500] [--quarters=5]

class TimedSim extends Simulation:
	var settle_usec: int = 0

	func _settle_quarter(day: int) -> void:
		var t0 := Time.get_ticks_usec()
		super(day)
		settle_usec = Time.get_ticks_usec() - t0


class Section extends RefCounted:
	var obj: Object

	func to_dict() -> Dictionary:
		return obj.call("to_dict")


func _bytes(v: Variant) -> int:
	return JSON.stringify(v).length()


func _init() -> void:
	var target := 2500
	var quarters := 5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--target="):
			target = int(a.substr(9))
		if a.begins_with("--quarters="):
			quarters = int(a.substr(11))
	var b := BigTower.build_scaled(100, target)
	var model: TowerModel = b["model"]
	var cfg := SimConfig.load_from_file("res://assets/data/simulation.json")
	var sim := TimedSim.new(model, cfg, PrestigeConfig.load_from_file())
	var save := SaveSystem.new()
	save.base_dir = "user://quarter_bench_saves"
	save.autosave_slots = 3
	var s1 := Section.new()
	s1.obj = model
	var s2 := Section.new()
	s2.obj = sim
	save.register_section("tower", s1)
	save.register_section("sim", s2)
	var mpd := cfg.minutes_per_day
	var qmin := cfg.days_per_quarter * mpd
	print("pop=%d days_per_quarter=%d" % [sim.population(), cfg.days_per_quarter])
	print("Q | settle_ms | worstStep_ms(minute) | tower_dict_ms | sim_dict_ms | tower_KB | sim_KB | stringify_ms")
	for q in range(1, quarters + 1):
		var end_min := q * qmin + 5
		var worst := 0.0
		var worst_m := 0
		var settle_ms := 0.0
		var wall0 := Time.get_ticks_msec()
		while sim.clock.minute < end_min:
			sim.settle_usec = 0
			var t0 := Time.get_ticks_usec()
			sim.step_minute()
			var ms := float(Time.get_ticks_usec() - t0) / 1000.0
			if sim.settle_usec > 0:
				settle_ms = sim.settle_usec / 1000.0
			if ms > worst:
				worst = ms
				worst_m = sim.clock.minute
		var tp0 := Time.get_ticks_usec()
		save._pick_autosave_slot()
		var pick_ms := float(Time.get_ticks_usec() - tp0) / 1000.0
		var tj0 := Time.get_ticks_usec()
		var job := save.begin_autosave_job()
		var begin_ms := float(Time.get_ticks_usec() - tj0) / 1000.0
		while not job.step(1 << 30):
			pass
		print("   AUTOSAVE slot-pick=%.1f ms begin_autosave_job(total capture)=%.1f ms" % [pick_ms, begin_ms])
		var t1 := Time.get_ticks_usec()
		var td: Dictionary = model.to_dict()
		var t2 := Time.get_ticks_usec()
		var sd: Dictionary = sim.to_dict()
		var t3 := Time.get_ticks_usec()
		var js := JSON.stringify({"tower": td, "sim": sd}, "", true)
		var t4 := Time.get_ticks_usec()
		print("Q%d | %.1f | %.1f (min %d) | %.1f | %.1f | %d | %d | %.1f  (wall %.1fs)" % [q, settle_ms, worst, worst_m,
				(t2 - t1) / 1000.0, (t3 - t2) / 1000.0, _bytes(td) / 1024, _bytes(sd) / 1024, (t4 - t3) / 1000.0,
				(Time.get_ticks_msec() - wall0) / 1000.0])
		var rows: Array = []
		for k: String in sd:
			var v: Variant = sd[k]
			var n: int = (v as Array).size() if v is Array else ((v as Dictionary).size() if v is Dictionary else 1)
			rows.append([_bytes(v), k, n])
		for k: String in td:
			var v: Variant = td[k]
			var n: int = (v as Array).size() if v is Array else ((v as Dictionary).size() if v is Dictionary else 1)
			rows.append([_bytes(v), "tower." + k, n])
		rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		var line := "   top keys:"
		for i in mini(6, rows.size()):
			line += " %s=%dKB(n=%d)" % [rows[i][1], int(rows[i][0]) / 1024, rows[i][2]]
		print(line)
		var grow := "   growth:"
		for k: String in ["settlement", "event_log", "problem_feed", "events", "tier_state", "census_days"]:
			grow += " %s=%dB" % [k, _bytes(sd.get(k))]
		print(grow)
	quit(0)
