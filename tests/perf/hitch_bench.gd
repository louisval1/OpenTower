extends SceneTree
## Hitch bench (measurement only): big tower, N game days past a quarter boundary, prints the slowest
## single steps with the sub-step that dominated, plus the quarter autosave cost split (to_dict vs JSON vs file).
## Run: godot --headless -s res://tests/perf/hitch_bench.gd -- [--target=9650] [--minutes=N]

class TimedSim extends Simulation:
	var marks: Dictionary = {}

	func refresh_reachability() -> void:
		var t0 := Time.get_ticks_usec()
		super()
		marks["reach"] = int(marks.get("reach", 0)) + Time.get_ticks_usec() - t0

	func _run_tenancy(day: int) -> void:
		var t0 := Time.get_ticks_usec()
		super(day)
		marks["tenancy"] = Time.get_ticks_usec() - t0

	func _on_midnight(day: int) -> void:
		var t0 := Time.get_ticks_usec()
		super(day)
		marks["midnight"] = Time.get_ticks_usec() - t0

	func _settle_quarter(day: int) -> void:
		var t0 := Time.get_ticks_usec()
		super(day)
		marks["settle"] = Time.get_ticks_usec() - t0

	func _process_events(minute: int) -> void:
		var t0 := Time.get_ticks_usec()
		super(minute)
		marks["events"] = Time.get_ticks_usec() - t0

	func _dispatch_cleaners(now: float) -> void:
		var t0 := Time.get_ticks_usec()
		super(now)
		marks["cleaners"] = Time.get_ticks_usec() - t0


class Section extends RefCounted:
	var obj: Object
	func to_dict() -> Dictionary:
		return obj.call("to_dict")


func _init() -> void:
	var target := 9650
	var extra := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--target="):
			target = int(a.substr(9))
		if a.begins_with("--minutes="):
			extra = int(a.substr(10))
	var b := BigTower.build_scaled(100, target)
	var model: TowerModel = b["model"]
	var cfg := SimConfig.load_from_file("res://assets/data/simulation.json")
	var sim := TimedSim.new(model, cfg, PrestigeConfig.load_from_file())
	var save := SaveSystem.new()
	save.base_dir = "user://hitch_bench_saves"
	var s1 := Section.new()
	s1.obj = model
	var s2 := Section.new()
	s2.obj = sim
	save.register_section("tower", s1)
	save.register_section("sim", s2)
	var mpd := cfg.minutes_per_day
	var end_min := cfg.days_per_quarter * mpd + extra
	var rows: Array = []
	while sim.clock.minute < end_min:
		sim.marks = {}
		var t0 := Time.get_ticks_usec()
		sim.step_minute()
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		var m := sim.clock.minute
		var worst := ""
		var wv := 0
		for k: String in sim.marks:
			if int(sim.marks[k]) > wv:
				wv = int(sim.marks[k])
				worst = k
		if sim.marks.has("tenancy"):
			print("TENANCY day %d %.1f ms (step %.1f)" % [m / mpd, int(sim.marks["tenancy"]) / 1000.0, ms])
		rows.append([ms, m, "%s=%.1f" % [worst, wv / 1000.0], sim.marks.duplicate()])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for i in mini(14, rows.size()):
		var r: Array = rows[i]
		var m: int = r[1]
		print("SPIKE pop=%d day %d %02d:%02d total=%.1f ms  top=%s  all=%s" % [sim.population(), m / mpd, (m % mpd) / 60, m % 60, r[0], r[2], r[3]])
	var t0 := Time.get_ticks_usec()
	var st: Dictionary = {"tower": model.to_dict(), "sim": sim.to_dict()}
	var t1 := Time.get_ticks_usec()
	var js := JSON.stringify(st, "", true)
	var t2 := Time.get_ticks_usec()
	var res := save.autosave()
	var t3 := Time.get_ticks_usec()
	print("SAVE to_dict=%.1f ms stringify=%.1f ms (%d KB) full autosave=%.1f ms result=%d" % [
			(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, js.length() / 1024, (t3 - t2) / 1000.0, res])
	quit(0)
