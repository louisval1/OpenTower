class_name PerfOverlay
extends CanvasLayer
## Tiny perf readout for `--evidence-bigtower` / `?perf=bigtower` runs: frame ms mean/p95/max over a
## 2 s window, population and draw calls per frame. Debug only; never added in normal play.

const WINDOW_S := 2.0

var _label: Label
var _frames := PackedFloat64Array()
var _elapsed := 0.0
var _sim: Simulation


func setup(sim: Simulation) -> void:
	_sim = sim


func _ready() -> void:
	layer = 100
	_label = Label.new()
	_label.position = Vector2(270, 72)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 16)
	add_child(_label)


func _process(delta: float) -> void:
	_frames.append(delta * 1000.0)
	_elapsed += delta
	if _elapsed < WINDOW_S:
		return
	var s := summarize(_frames)
	_label.text = format_text(s, _sim.population() if _sim != null else 0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	_frames.clear()
	_elapsed = 0.0


## Frame-time stats in ms for the samples: {mean, p95, max, n}. Empty input gives zeros.
static func summarize(samples_ms: PackedFloat64Array) -> Dictionary:
	var n := samples_ms.size()
	if n == 0:
		return {"mean": 0.0, "p95": 0.0, "max": 0.0, "n": 0}
	var sorted := samples_ms.duplicate()
	sorted.sort()
	var sum := 0.0
	for v in sorted:
		sum += v
	return {"mean": sum / n, "p95": sorted[mini(n - 1, int(n * 0.95))], "max": sorted[n - 1], "n": n}


static func format_text(stats: Dictionary, population: int, draw_calls: int) -> String:
	return "frame ms mean %.1f  p95 %.1f  max %.1f  (n=%d)\npeople %d  draw calls %d" % [
			stats["mean"], stats["p95"], stats["max"], stats["n"], population, draw_calls]
