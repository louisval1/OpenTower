extends SceneTree
## DetailLayer redraw bench (measurement only): times DetailLayer._draw (clocks, monitors, steam, LEDs, neon)
## on a dense 100-floor office tower and on a food/office tower, at every zoom step, nightfall and day.
## Prints mean and worst ms over many camera positions plus the draw-command count (cap MAX_COMMANDS).
## Run: godot --headless -s res://tests/perf/detail_bench.gd   (desktop numbers; tablet is about 25x slower)
## Spec: design/quick-specs/room-detail-animation.md.

class TimedLayer extends DetailLayer:
	var samples: Array[float] = []

	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		super()
		samples.append(float(Time.get_ticks_usec() - t0) / 1000.0)


const CATALOG_PATH := "res://assets/data/facilities.json"

var _game_min: float = 750.0
var _real_s: float = 100.0


func _init() -> void:
	var big := BigTower.build_scaled(100, 9650)
	await _run("big office tower (100 floors)", big["model"])
	var cat := FacilityCatalog.load_from_file(CATALOG_PATH)
	var food := TowerModel.new(cat)
	food.variants = RoomVariants.load_from_file("res://assets/data/room_variants.json")
	food.tier = 3
	food.funds = 1_000_000_000
	var x_lo := cat.start_lobby_x
	for f in range(1, 21):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 108):
			cells.append(Vector2i(x, f))
		food.place_many("floor", cells)
	var plan: Array[String] = ["snack_bar", "snack_bar", "snack_bar", "bistro", "bistro", "office", "office"]
	for f in range(1, 21):
		var x := x_lo + 12
		for id in plan:
			if food.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += cat.get_def(id).width
	await _run("food + office tower (20 floors)", food)
	# Wave 5: every room carries a tank or baked-tube neon (office 14, bistro 7, snack bar 8, apartment 12).
	var tanks := TowerModel.new(cat)
	tanks.variants = food.variants
	tanks.tier = 3
	tanks.funds = 1_000_000_000
	for f in range(1, 21):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 108):
			cells.append(Vector2i(x, f))
		tanks.place_many("floor", cells)
	var tank_plan: Array = [["office", 14], ["bistro", 7], ["snack_bar", 8], ["apartment", 12], ["office", 14], ["office", 14]]
	for f in range(1, 21):
		var tx := x_lo + 2
		for e: Array in tank_plan:
			if tanks.place(str(e[0]), Vector2i(tx, f)) == TowerModel.Result.OK:
				tanks.placement_at(Vector2i(tx, f)).variant = int(e[1])
				tx += cat.get_def(str(e[0])).width
	await _run("tank + neon tower (20 floors)", tanks)
	# Wave 6: homes tower, every floor is apartments and condos with clocks and TVs (apartment 0,2,3,5,6,8,9,11; condo 0,1,3).
	var homes := TowerModel.new(cat)
	homes.variants = food.variants
	homes.tier = 3
	homes.funds = 1_000_000_000
	for f in range(1, 21):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_lo + 108):
			cells.append(Vector2i(x, f))
		homes.place_many("floor", cells)
	var home_plan: Array = [["apartment", 2], ["condo", 0], ["apartment", 11], ["condo", 3], ["apartment", 9], ["apartment", 6], ["condo", 1]]
	for f in range(1, 21):
		var hx := x_lo + 2
		for e: Array in home_plan:
			if homes.place(str(e[0]), Vector2i(hx, f)) == TowerModel.Result.OK:
				homes.placement_at(Vector2i(hx, f)).variant = int(e[1])
				hx += cat.get_def(str(e[0])).width
	await _run("homes tower (20 floors)", homes)
	quit(0)


func _run(label: String, model: TowerModel) -> void:
	var cam := CameraRig.new()
	root.add_child(cam)
	var layer := TimedLayer.new()
	root.add_child(layer)
	layer.setup(model, RoomDetails.load_file(), cam, func() -> float: return _game_min,
			func(_p: TowerModel.Placement) -> int: return 99,
			func() -> float: return _real_s,
			func() -> float: return 0.9)
	var all: Array[float] = []
	var worst_cmds := 0
	for zi in CameraRig.ZOOM_STEPS.size():
		cam.set_zoom_index(zi)
		layer.samples.clear()
		var worst_cmds_zoom := 0
		var ext: Rect2 = model_extent(model)
		for i in 60:
			cam.center_on(ext.position + ext.size * Vector2(0.15 + 0.7 * float(i % 10) / 9.0, 0.1 + 0.8 * float(i / 10) / 5.0))
			_game_min += 1.0
			_real_s += 0.25
			layer.queue_redraw()
			await process_frame
			worst_cmds_zoom = maxi(worst_cmds_zoom, layer.commands_last)
		var s := layer.samples
		var sum := 0.0
		var worst := 0.0
		var steady := 0.0  ## worst after the first 2 draws of a zoom step (those rebuild the entry cache)
		for vi in s.size():
			var v: float = s[vi]
			sum += v
			worst = maxf(worst, v)
			if vi >= 2:
				steady = maxf(steady, v)
		var mean := sum / maxf(1.0, float(s.size()))
		print("%-34s zoom %.2f  draws %3d  mean %.3f ms  worst %.3f ms  steady %.3f ms  cmds<=%d" % [label, CameraRig.ZOOM_STEPS[zi], s.size(), mean, worst, steady, worst_cmds_zoom])
		all.append_array(s)
		worst_cmds = maxi(worst_cmds, worst_cmds_zoom)
	var total := 0.0
	var w := 0.0
	for v in all:
		total += v
		w = maxf(w, v)
	print("== %s: mean %.3f ms worst %.3f ms (x25 tablet: %.2f / %.2f ms) max cmds %d" % [label, total / maxf(1.0, float(all.size())), w, total / maxf(1.0, float(all.size())) * 25.0, w * 25.0, worst_cmds])
	layer.queue_free()
	cam.queue_free()


## Bounding rect of every placement (world px), the camera sweeps across it.
func model_extent(model: TowerModel) -> Rect2:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p: TowerModel.Placement in model.placements():
		var r := DetailLayer._room_rect(p)
		lo = lo.min(r.position)
		hi = hi.max(r.end)
	return Rect2(lo, hi - lo)
