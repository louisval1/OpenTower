class_name TutorialHighlight
extends Control
## Ring, corner brackets and pointer drawn over a target rect (design/ui/tutorial-ux-spec.md section 4).
##
## Pure presentation: it never takes input (mouse_filter IGNORE). Shape cues carry the meaning
## (brackets, arrow, leader line, "Look here" tag), so it reads without colour. Coordinates are the
## layer's canvas coordinates, which equal viewport coordinates for the tutorial layer.

const RING_WIDTH: float = 3.0
const RING_WIDTH_STATIC: float = 5.0  ## Reduce motion: thicker static ring.
const RING_OFFSET: float = 4.0
const BRACKET_LEN: float = 12.0
const POINTER_SIZE: float = 40.0
const LEADER_MIN_DIST: float = 200.0
const PULSE_HZ: float = 0.8
const PULSE_CYCLES: int = 2
const PULSE_SCALE: float = 0.06
const EDGE_PIN_INSET: float = 28.0

var reduce_motion: bool = false
var pointer_size: float = POINTER_SIZE  ## 32 at 1280x720 (spec section 12).
var look_here_text: String = "Look here"

var _rect: Rect2 = Rect2()
var _has_target: bool = false
var _panel_rect: Rect2 = Rect2()
var _pulse_t: float = -1.0  ## < 0 when not pulsing.
var _tag: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	set_process(false)  # Not in _init: a script with _process is switched on again at ready.


## Shows the highlight on `rect` (canvas coordinates).
func set_target(rect: Rect2) -> void:
	if _has_target and rect == _rect:
		return
	_rect = rect
	_has_target = true
	queue_redraw()


## Removes the highlight and any pulse or tag.
func clear() -> void:
	_has_target = false
	_pulse_t = -1.0
	_tag = false
	set_process(false)
	queue_redraw()


## The coach panel's rect, used to choose the pointer side and the leader line.
func set_panel_rect(rect: Rect2) -> void:
	if rect == _panel_rect:
		return
	_panel_rect = rect
	queue_redraw()


## Draws attention: two ring pulses, or under reduce motion a static "Look here" tag.
func pulse() -> void:
	if not _has_target:
		return
	if reduce_motion:
		_tag = true
	else:
		_pulse_t = 0.0
		set_process(true)
	queue_redraw()


## True while a target is shown.
func has_target() -> bool:
	return _has_target


## Which side of the target the pointer sits on: "left", "right", "top" or "bottom" (nearest the panel).
func pointer_side() -> String:
	var d: Vector2 = _panel_rect.get_center() - _rect.get_center() if _panel_rect.has_area() \
			else Vector2(0.0, 1.0)
	if absf(d.x) > absf(d.y):
		return "right" if d.x > 0.0 else "left"
	return "bottom" if d.y > 0.0 else "top"


## True when the target lies entirely outside the viewport (the pointer then pins to an edge).
func is_off_screen() -> bool:
	return _has_target and not Rect2(Vector2.ZERO, _view_size()).intersects(_rect)


func _process(delta: float) -> void:
	if _pulse_t < 0.0:
		set_process(false)
		return
	_pulse_t += delta
	if _pulse_t >= float(PULSE_CYCLES) / PULSE_HZ:
		_pulse_t = -1.0
		set_process(false)
	queue_redraw()


func _view_size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else size


func _draw() -> void:
	if not _has_target:
		return
	if is_off_screen():
		_draw_edge_pointer()
		return
	var ring: Rect2 = _rect.grow(RING_OFFSET)
	if _pulse_t >= 0.0:
		var k: float = 0.5 - 0.5 * cos(TAU * PULSE_HZ * _pulse_t)
		var s: float = 1.0 + PULSE_SCALE * k
		var c: Vector2 = ring.get_center()
		ring = Rect2(c - ring.size * s * 0.5, ring.size * s)
	var w: float = RING_WIDTH_STATIC if reduce_motion else RING_WIDTH
	draw_rect(ring, ThemeTokens.SIGNAL_AMBER, false, w)
	draw_rect(ring.grow(-w * 0.5 - 0.5), ThemeTokens.CREAM, false, 1.0)
	_draw_brackets(ring.grow(w + 2.0))
	_draw_pointer(ring)
	if _tag:
		_draw_tag(ring)


func _draw_brackets(r: Rect2) -> void:
	var col: Color = ThemeTokens.BRASS_HI
	var l: float = BRACKET_LEN
	var tl: Vector2 = r.position
	var br: Vector2 = r.end
	var tr: Vector2 = Vector2(br.x, tl.y)
	var bl: Vector2 = Vector2(tl.x, br.y)
	draw_polyline(PackedVector2Array([tl + Vector2(0, l), tl, tl + Vector2(l, 0)]), col, 3.0)
	draw_polyline(PackedVector2Array([tr + Vector2(-l, 0), tr, tr + Vector2(0, l)]), col, 3.0)
	draw_polyline(PackedVector2Array([br + Vector2(0, -l), br, br + Vector2(-l, 0)]), col, 3.0)
	draw_polyline(PackedVector2Array([bl + Vector2(l, 0), bl, bl + Vector2(0, -l)]), col, 3.0)


func _draw_pointer(ring: Rect2) -> void:
	var dir: Vector2 = _side_vector(pointer_side())  ## From the target toward where the arrow sits.
	var tip: Vector2 = _edge_point(ring, dir) + dir * 4.0
	_draw_arrow(tip, -dir)
	if _panel_rect.has_area():
		var base: Vector2 = tip + dir * pointer_size
		var near: Vector2 = Vector2(clampf(base.x, _panel_rect.position.x, _panel_rect.end.x),
				clampf(base.y, _panel_rect.position.y, _panel_rect.end.y))
		if base.distance_to(near) > LEADER_MIN_DIST:
			draw_line(base, near, ThemeTokens.BRASS, 2.0)


func _draw_edge_pointer() -> void:
	var vp: Vector2 = _view_size()
	var c: Vector2 = _rect.get_center()
	var pin: Vector2 = Vector2(clampf(c.x, EDGE_PIN_INSET, vp.x - EDGE_PIN_INSET),
			clampf(c.y, EDGE_PIN_INSET, vp.y - EDGE_PIN_INSET))
	var dir: Vector2 = (c - pin).normalized()
	_draw_arrow(pin + dir * pointer_size * 0.5, dir)


## Arrow whose tip is at `tip` and which points along `heading`.
func _draw_arrow(tip: Vector2, heading: Vector2) -> void:
	var back: Vector2 = -heading
	var side: Vector2 = Vector2(-heading.y, heading.x)
	var s: float = pointer_size
	var pts := PackedVector2Array([tip, tip + back * s + side * s * 0.4, tip + back * s * 0.7,
			tip + back * s - side * s * 0.4])
	draw_colored_polygon(pts, ThemeTokens.BRASS)
	var outline := PackedVector2Array(pts)
	outline.append(pts[0])
	draw_polyline(outline, ThemeTokens.CREAM, 2.0)


func _draw_tag(ring: Rect2) -> void:
	var font: Font = ThemeBuilder.ui_font()
	var fs: int = 14
	var ts: Vector2 = font.get_string_size(look_here_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var box := Rect2(Vector2(ring.get_center().x - ts.x * 0.5 - 8.0, ring.position.y - ts.y - 18.0),
			ts + Vector2(16.0, 8.0))
	draw_rect(box, ThemeTokens.CREAM)
	draw_rect(box, ThemeTokens.BRASS, false, 2.0)
	draw_string(font, box.position + Vector2(8.0, 4.0 + font.get_ascent(fs)), look_here_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ThemeTokens.INK)


static func _side_vector(side: String) -> Vector2:
	match side:
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		"top":
			return Vector2.UP
	return Vector2.DOWN


static func _edge_point(r: Rect2, dir: Vector2) -> Vector2:
	var c: Vector2 = r.get_center()
	return c + Vector2(dir.x * r.size.x * 0.5, dir.y * r.size.y * 0.5)
