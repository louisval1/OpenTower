class_name PlateButton
extends Button
## Menu button: themed plate with a glyph disc on the left and a shortcut chip on the right.
## The label stays in Button.text so focus, gamepad and screen readers behave as for any Button.

var glyph: String = "play"
var chip_text: String = ""
## Minimum height in touch mode (px); hover colours are untouched (theme-driven).
const TOUCH_MIN_HEIGHT := 48.0

var _icon: GlyphIcon
var _base_min_height: float = -1.0


func _ready() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	_icon = GlyphIcon.new(glyph)
	add_child(_icon)
	_icon.position = Vector2(12, 0)
	resized.connect(_place_icon)
	_place_icon()


## Style hook: touch mode enforces a 48 px minimum height; mouse mode restores the original.
func set_touch_mode(on: bool) -> void:
	if _base_min_height < 0.0:
		_base_min_height = custom_minimum_size.y
	custom_minimum_size.y = maxf(_base_min_height, TOUCH_MIN_HEIGHT) if on else _base_min_height
	if on and size.y < TOUCH_MIN_HEIGHT:
		size.y = TOUCH_MIN_HEIGHT


func _place_icon() -> void:
	if _icon != null:
		_icon.position = Vector2(12.0, (size.y - _icon.size.y) / 2.0)


func _draw() -> void:
	# Soft top sheen for the glossy look (the plate itself is a flat StyleBoxFlat).
	draw_rect(Rect2(8, 4, size.x - 16, size.y * 0.32), Color(1, 1, 1, 0.07 if not disabled else 0.02))
	if chip_text == "":
		return
	var font := ThemeBuilder.ui_font(0.5)
	var fs := 11
	var tw := font.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cw := maxf(22.0, tw + 14.0)
	var rect := Rect2(size.x - cw - 12.0, (size.y - 20.0) / 2.0, cw, 20.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.07, 0.04, 0.55 if not disabled else 0.25)
	sb.set_corner_radius_all(5)
	draw_style_box(sb, rect)
	var col := Color("#F3EBDD") if not disabled else ThemeBuilder.TEXT_DISABLED
	draw_string(font, rect.position + Vector2((cw - tw) / 2.0, 14.0), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
