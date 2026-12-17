class_name UiStyle
extends RefCounted
## Menu-screen helpers layered on the shared theme (ThemeBuilder / ThemeTokens). Screens set
## `theme = ThemeBuilder.build()` on their root; this file only adds what the theme lacks:
## compact buttons (the theme's plate buttons carry wide icon margins), segment and tab controls,
## cream plates, labels and the slider look. Colours come from ThemeBuilder and ThemeTokens.

const CHARCOAL_HI := ThemeTokens.CHARCOAL_HI
const CHARCOAL := ThemeTokens.CHARCOAL
const CHARCOAL_LO := ThemeTokens.CHARCOAL_LO
const BRASS_HI := ThemeTokens.BRASS_HI
const BRASS := ThemeTokens.BRASS
const BRASS_LO := ThemeTokens.BRASS_LO
const CREAM := ThemeTokens.CREAM
const CREAM_SHADE := ThemeTokens.CREAM_SHADE
const INK := ThemeTokens.INK
const SELECT := ThemeTokens.SIGNAL_AMBER
const ALERT := ThemeTokens.ALERT_RED
const MUTED_INK := Color("#6B5A44")  ## ThemeBuilder caption colour; 5.6:1 on cream

static var _theme: Theme = null


## The shared theme, built once.
static func theme() -> Theme:
	if _theme == null:
		_theme = ThemeBuilder.build()
	return _theme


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


## Cream content plate (ink text on it).
static func plate_box() -> StyleBoxFlat:
	return box(CREAM, CREAM_SHADE, 1, 10, 4)


## Styles a button. kind: "primary" (gold), "secondary" (slate), "danger" (maroon) use the theme
## variations with compact margins; "segment" (small control on a cream plate) and "tab" (left rail).
static func style_button(b: Button, kind: String = "secondary") -> void:
	var th := theme()
	match kind:
		"primary", "secondary", "danger":
			var type: StringName = &"Button"
			if kind == "primary":
				type = ThemeBuilder.VARIATION_PRIMARY
			elif kind == "danger":
				type = ThemeBuilder.VARIATION_DANGER
			b.theme_type_variation = type if type != &"Button" else &""
			for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				var sb := th.get_stylebox(state, type).duplicate() as StyleBoxFlat
				sb.content_margin_left = 14.0
				sb.content_margin_right = 14.0
				b.add_theme_stylebox_override(state, sb)
			b.add_theme_font_size_override("font_size", 17)
			return
		"segment":
			var normal := box(ThemeBuilder.SLATE, ThemeBuilder.NAVY_DEEP, 1, 6, 8)
			var hover := box(ThemeBuilder.SLATE_HI, ThemeBuilder.GOLD_DEEP, 1, 6, 8)
			var pressed := box(ThemeBuilder.GOLD, ThemeBuilder.GOLD_DEEP, 1, 6, 8)
			_apply(b, normal, hover, pressed, ThemeBuilder.TEXT, INK)
		_:  # tab
			var clear := Color(0, 0, 0, 0)
			var normal := box(clear, clear, 0, 8, 10)
			var hover := box(ThemeBuilder.SLATE, clear, 0, 8, 10)
			var pressed := box(ThemeBuilder.GOLD, ThemeBuilder.GOLD_DEEP, 2, 8, 10)
			_apply(b, normal, hover, pressed, ThemeBuilder.TEXT, INK)
	b.add_theme_font_size_override("font_size", 16)


static func _apply(b: Button, normal: StyleBox, hover: StyleBox, pressed: StyleBox, font: Color, lit_font: Color) -> void:
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("focus", focus_ring())
	b.add_theme_color_override("font_color", font)
	b.add_theme_color_override("font_hover_color", font)
	b.add_theme_color_override("font_focus_color", font)
	b.add_theme_color_override("font_pressed_color", lit_font)
	b.add_theme_color_override("font_hover_pressed_color", lit_font)
	b.add_theme_color_override("font_disabled_color", ThemeBuilder.TEXT_DISABLED)


## Visible focus ring: pale-gold line, no fill (mandatory for keyboard and gamepad).
static func focus_ring() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(3)
	sb.border_color = Color("#FFF1B8")
	sb.set_corner_radius_all(8)
	sb.set_expand_margin_all(2.0)
	return sb


## Dim backdrop colour for full-screen menus opened over the game or the title backdrop.
static func dim_color() -> Color:
	return Color(ThemeBuilder.NAVY_DEEP, 0.94)


## Themed card frame (navy plate with gold rim) with roomy margins, for the menu frame.
static func frame(variation_margin: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = ThemeBuilder.VARIATION_CARD
	var sb := th_card()
	sb.set_content_margin_all(variation_margin)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func th_card() -> StyleBoxFlat:
	return theme().get_stylebox(&"panel", ThemeBuilder.VARIATION_CARD).duplicate() as StyleBoxFlat


## Display-font heading label in the theme's title colour.
static func title(text: String, size: int = 26) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = ThemeBuilder.VARIATION_TITLE
	l.add_theme_font_size_override("font_size", size)
	return l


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
