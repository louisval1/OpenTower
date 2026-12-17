class_name MenuBackdrop
extends Control
## Code-drawn menu scenery: sky gradient, clouds, pink city skyline, tree, pavement and road.
## Placeholder art (static, no motion). `ground_ratio` is where the pavement starts.

@export var ground_ratio: float = 0.735

const SKY_TOP := Color("#5E8DB6")
const SKY_MID := Color("#8FC0E4")
const SKY_LOW := Color("#E9C9A8")
const CLOUD := Color("#FBEBD0")
const CLOUD_SHADE := Color("#E7CFAE")
const BUILDING_COLORS: Array[Color] = [Color("#D88F8E"), Color("#E6A89C"), Color("#C97C86"), Color("#E9B79F"), Color("#D49A94")]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Y of the pavement line for the current size.
func ground_y() -> float:
	return size.y * ground_ratio


func _draw() -> void:
	var g := ground_y()
	_sky(g)
	_cloud(Vector2(size.x * 0.62, size.y * 0.14), 0.9)
	_cloud(Vector2(size.x * 0.86, size.y * 0.12), 0.8)
	_cloud(Vector2(size.x * 0.97, size.y * 0.30), 0.6)
	_cloud(Vector2(size.x * 0.12, size.y * 0.45), 0.7)
	_cloud(Vector2(size.x * 0.60, size.y * 0.30), 1.5)
	_city(g)
	_tree(Vector2(size.x * 0.045, g))
	_ground(g)


func _sky(g: float) -> void:
	var steps := 48
	for i in steps:
		var t := float(i) / float(steps - 1)
		var c := SKY_TOP.lerp(SKY_MID, clampf(t * 1.7, 0.0, 1.0))
		c = c.lerp(SKY_LOW, clampf((t - 0.55) / 0.45, 0.0, 1.0))
		draw_rect(Rect2(0, g * float(i) / steps, size.x, g / steps + 1.0), c)


func _cloud(p: Vector2, s: float) -> void:
	var puffs := [Vector2(-70, 8), Vector2(-35, -14), Vector2(10, -26), Vector2(52, -10), Vector2(78, 8), Vector2(0, 8)]
	var radii := [22.0, 30.0, 38.0, 30.0, 20.0, 30.0]
	draw_set_transform(p, 0.0, Vector2(s, s))
	for i in puffs.size():
		draw_circle(puffs[i] + Vector2(0, 8), radii[i], CLOUD_SHADE)
	for i in puffs.size():
		draw_circle(puffs[i], radii[i], CLOUD)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _city(g: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # deterministic skyline
	var x := -10.0
	while x < size.x:
		var w := rng.randf_range(46.0, 90.0)
		var h := rng.randf_range(g * 0.12, g * 0.42)
		var col: Color = BUILDING_COLORS[rng.randi() % BUILDING_COLORS.size()]
		draw_rect(Rect2(x, g - h, w, h), col)
		draw_rect(Rect2(x, g - h, w, 5), col.lightened(0.15))
		var wy := g - h + 14.0
		while wy < g - 12.0:
			var wx := x + 8.0
			while wx < x + w - 10.0:
				var lit := rng.randf() < 0.45
				draw_rect(Rect2(wx, wy, 5, 7), Color("#F7D88C") if lit else col.darkened(0.12))
				wx += 13.0
			wy += 16.0
		x += w + rng.randf_range(-6.0, 4.0)


func _tree(base: Vector2) -> void:
	draw_rect(Rect2(base.x - 3, base.y - 50, 6, 50), Color("#6B4630"))
	draw_circle(base + Vector2(0, -78), 32.0, Color("#3F7A4A"))
	draw_circle(base + Vector2(-8, -86), 20.0, Color("#4E8F58"))


func _ground(g: float) -> void:
	var h := size.y - g
	draw_rect(Rect2(0, g, size.x, h * 0.28), Color("#D6B88A"))   # pavement
	draw_rect(Rect2(0, g, size.x, 3), Color("#EAD3A8"))
	var road_y := g + h * 0.28
	draw_rect(Rect2(0, road_y, size.x, h * 0.2), Color("#A98763"))
	var dash_y := road_y + h * 0.1
	var x := 8.0
	while x < size.x:
		draw_rect(Rect2(x, dash_y, 30, 3), Color("#E2CFAE"))
		x += 74.0
	var y0 := road_y + h * 0.2
	var steps := 24
	for i in steps:   # darkening foreground
		var t := float(i) / float(steps - 1)
		draw_rect(Rect2(0, y0 + (size.y - y0) * i / steps, size.x, (size.y - y0) / steps + 1.0), Color("#A58260").lerp(Color("#5E4128"), t))
