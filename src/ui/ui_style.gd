class_name UiStyle
extends RefCounted
## Charcoal-and-brass look shared by the full-screen menus (Options, Save/Load).
## Tokens from design/ui/ui-glossy3d-alignment.md section 2; HUD colours stay in hud.gd.

const CHARCOAL_HI := Color("#4A5262")
const CHARCOAL := Color("#3B4250")
const CHARCOAL_LO := Color("#2B303B")
const BRASS_HI := Color("#E3C56F")
const BRASS := Color("#C9A24A")
const BRASS_LO := Color("#7A5F22")
const CREAM := Color("#F4EFE6")
const CREAM_SHADE := Color("#DDD2BC")
const INK := Color("#2E2A24")
const SELECT := Color("#F2B33D")
const ALERT := Color("#D9534F")
const MUTED_INK := Color("#7A7468")


## Rounded flat box with optional border.
static func box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 8,
		margin: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	if border_w > 0:
		sb.set_border_width_all(border_w)
		sb.border_color = border
	return sb


## Charcoal panel with a brass rim (menu frames).
static func panel_box() -> StyleBoxFlat:
	var sb := box(CHARCOAL, BRASS, 2, 14, 16)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 12
	return sb


## Cream content plate (ink text on it).
static func plate_box() -> StyleBoxFlat:
	return box(CREAM, CREAM_SHADE, 1, 10, 4)


## Styles a button. kind: "primary" (brass), "secondary" (charcoal, brass rim), "danger" (red rim),
## "segment" (small control on a cream plate), "tab" (left rail).
static func style_button(b: Button, kind: String = "secondary") -> void:
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	var font: Color = CREAM
	match kind:
		"primary":
			normal = box(BRASS, BRASS_LO, 2, 8, 10)
			hover = box(BRASS_HI, BRASS_LO, 2, 8, 10)
			pressed = box(BRASS, BRASS_LO, 2, 8, 10)
			font = INK
		"danger":
			normal = box(CHARCOAL_LO, ALERT, 2, 8, 10)
			hover = box(CHARCOAL, ALERT, 2, 8, 10)
			pressed = box(CHARCOAL_HI, ALERT, 2, 8, 10)
		"segment":
			normal = box(CHARCOAL_LO, CHARCOAL_LO, 1, 6, 8)
			hover = box(CHARCOAL, BRASS_LO, 1, 6, 8)
			pressed = box(BRASS_HI, BRASS_LO, 1, 6, 8)
		"tab":
			normal = box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 8, 10)
			hover = box(CHARCOAL_HI, Color(0, 0, 0, 0), 0, 8, 10)
			pressed = box(BRASS, BRASS_LO, 2, 8, 10)
		_:
			normal = box(CHARCOAL_LO, BRASS, 1, 8, 10)
			hover = box(CHARCOAL_HI, BRASS_HI, 1, 8, 10)
			pressed = box(CHARCOAL, BRASS_HI, 2, 8, 10)
	var is_lit: bool = kind == "primary" or kind == "segment" or kind == "tab"
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", box(Color(CHARCOAL_LO, 0.6), CHARCOAL, 1, 8, 10))
	b.add_theme_stylebox_override("focus", focus_ring())
	b.add_theme_color_override("font_color", font)
	b.add_theme_color_override("font_hover_color", font if kind == "primary" else CREAM)
	b.add_theme_color_override("font_focus_color", font)
	b.add_theme_color_override("font_pressed_color", INK if is_lit else CREAM)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(CREAM, 0.4))


## Visible focus ring: cream line, no fill (mandatory for keyboard and gamepad).
static func focus_ring() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(3)
	sb.border_color = CREAM
	sb.set_corner_radius_all(8)
	sb.expand_margin_left = 2
	sb.expand_margin_right = 2
	sb.expand_margin_top = 2
	sb.expand_margin_bottom = 2
	return sb


## Label with colour and optional size override.
static func label(text: String, color: Color = CREAM, size: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l


static var _grabber: ImageTexture = null


## Brass round slider handle with a dark rim (visible on cream and charcoal).
static func grabber_texture() -> ImageTexture:
	if _grabber != null:
		return _grabber
	var n := 26
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0 - 0.5, n / 2.0 - 0.5)
	for x: int in n:
		for y: int in n:
			var d: float = Vector2(x, y).distance_to(c)
			var col := Color(0, 0, 0, 0)
			if d <= 12.5:
				col = BRASS_LO if d > 10.0 else BRASS.lerp(BRASS_HI, clampf((c.y - y) / 10.0 + 0.4, 0.0, 1.0))
			col.a *= clampf(13.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, col)
	_grabber = ImageTexture.create_from_image(img)
	return _grabber


## Dark recessed track with a brass filled part, for HSlider on a cream plate.
static func style_slider(s: HSlider) -> void:
	var track := box(CHARCOAL_LO, BRASS_LO, 1, 4, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := box(BRASS, BRASS_LO, 1, 4, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	for n: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(n, grabber_texture())
