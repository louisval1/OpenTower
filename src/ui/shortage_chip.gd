class_name ShortageChip
extends HBoxContainer
## Severity chip for the Shortages tab: a drawn shape plus the severity word, so the level never
## depends on colour alone. OK circle, Watch triangle, Short square, Critical diamond with a bar.
## Static, no animation (nothing to reduce for Reduce motion).

const SIDE: float = 18.0
const COLORS: Array[Color] = [Color("#2A7448"), Color("#8A6100"), Color("#B8561A"), Color("#B03A36")]

var severity: int = 0

var _shape: Control
var _label: Label


func _init(p_severity: int = 0) -> void:
	severity = clampi(p_severity, 0, 3)
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape = Control.new()
	_shape.custom_minimum_size = Vector2(SIDE, SIDE)
	_shape.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.draw.connect(_draw_shape)
	add_child(_shape)
	_label = Label.new()
	_label.text = HudFormat.shortage_severity_name(severity)
	_label.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD_SMALL
	_label.add_theme_color_override(&"font_color", COLORS[severity])
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


## Shape outline points inside a SIDE x SIDE box (empty for the circle, drawn as an arc).
static func polygon_for(sev: int) -> PackedVector2Array:
	var s: float = SIDE
	match clampi(sev, 0, 3):
		1: return PackedVector2Array([Vector2(s * 0.5, 1.0), Vector2(s - 1.0, s - 2.0), Vector2(1.0, s - 2.0)])
		2: return PackedVector2Array([Vector2(2.0, 2.0), Vector2(s - 2.0, 2.0), Vector2(s - 2.0, s - 2.0), Vector2(2.0, s - 2.0)])
		3: return PackedVector2Array([Vector2(s * 0.5, 0.0), Vector2(s, s * 0.5), Vector2(s * 0.5, s), Vector2(0.0, s * 0.5)])
	return PackedVector2Array()


func _draw_shape() -> void:
	var col: Color = COLORS[severity]
	var poly: PackedVector2Array = polygon_for(severity)
	if poly.is_empty():
		_shape.draw_circle(Vector2(SIDE, SIDE) * 0.5, SIDE * 0.5 - 1.0, col)
		# a tick mark so OK reads differently from a plain dot
		_shape.draw_polyline(PackedVector2Array([Vector2(5, 9), Vector2(8, 12), Vector2(13, 6)]), Color.WHITE, 2.0)
		return
	_shape.draw_colored_polygon(poly, col)
	_shape.draw_rect(Rect2(SIDE * 0.5 - 1.0, 5.0, 2.0, 5.0), Color.WHITE)  # "!" stem
	_shape.draw_rect(Rect2(SIDE * 0.5 - 1.0, 12.0, 2.0, 2.0), Color.WHITE)  # "!" dot
