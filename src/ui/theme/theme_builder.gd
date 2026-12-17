class_name ThemeBuilder
extends RefCounted
## Builds the shared OpenTower UI Theme in code (no .tres): plates, panels, labels and button
## variations in the v8 mockup palette (/mnt/project-files/ui-mockups/v8). Pure construction;
## nothing here touches game state. Call `ThemeBuilder.build()` once and assign it to a root Control.

const UI_FONT_PATH := "res://assets/fonts/Inter-SemiBold.otf"
const FONT_PATH := "res://assets/fonts/Fraunces-Variable.ttf"

const NAVY := Color("#2F3550")
const NAVY_DEEP := Color("#232842")
const SLATE := Color("#4B5373")
const SLATE_HI := Color("#5B6485")
const GOLD := Color("#E6A93A")
const GOLD_HI := Color("#F6C860")
const GOLD_DEEP := Color("#9A6A1C")
const MAROON := Color("#7B4650")
const MAROON_HI := Color("#8C5560")
const CREAM := ThemeTokens.CREAM
const CREAM_LINE := ThemeTokens.CREAM_SHADE
const INK := ThemeTokens.INK
const TEXT := ThemeTokens.TEXT_ON_CHARCOAL
const TEXT_DIM := Color("#B9B4C6")
const TEXT_DISABLED := Color("#8A879A")

const VARIATION_PRIMARY := &"MenuPrimaryButton"
const VARIATION_DANGER := &"MenuDangerButton"
const VARIATION_CARD := &"CardPanel"
const VARIATION_TITLE := &"TitleLabel"
const VARIATION_INK := &"InkLabel"
const VARIATION_CAPTION := &"CaptionLabel"

## OpenType axis tags as ints ('wght', 'opsz'); TextServer.name_to_tag is not static.
const TAG_WGHT := 0x77676874
const TAG_OPSZ := 0x6F70737A

static var _display_cache: Dictionary = {}


## Returns the Fraunces display font at the given weight, or the engine fallback if the file is missing.
static func display_font(weight: int = 700) -> Font:
	if _display_cache.has(weight):
		return _display_cache[weight]
	var out: Font = ThemeDB.fallback_font
	if ResourceLoader.exists(FONT_PATH):
		var base := load(FONT_PATH) as Font
		if base != null:
			var fv := FontVariation.new()
			fv.base_font = base
			fv.variation_opentype = {TAG_WGHT: weight, TAG_OPSZ: 72}
			out = fv
	_display_cache[weight] = out
	return out


## Returns the UI font (Inter SemiBold, engine fallback if missing) used for buttons and captions.
## The `embolden` argument is kept for call-site compatibility and only applies to the fallback.
static func ui_font(embolden: float = 0.5) -> Font:
	if ResourceLoader.exists(UI_FONT_PATH):
		var f := load(UI_FONT_PATH) as Font
		if f != null:
			return f
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = embolden
	return fv


## Builds a rounded plate stylebox with border and soft drop shadow.
static func plate(fill: Color, border: Color, radius: int = 8, border_w: int = 2, shadow: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.05, 0.03, 0.02, 0.45)
	s.shadow_size = shadow
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	return s


## Builds the full Theme.
static func build() -> Theme:
	var t := Theme.new()
	t.default_font = ui_font()
	t.default_font_size = 16
	_button(t, &"Button", SLATE, SLATE_HI, Color("#3E4563"), Color("#7C86A8"), TEXT)
	t.set_type_variation(VARIATION_PRIMARY, &"Button")
	_button(t, VARIATION_PRIMARY, GOLD, GOLD_HI, GOLD_DEEP, Color("#FBE3A0"), INK)
	t.set_type_variation(VARIATION_DANGER, &"Button")
	_button(t, VARIATION_DANGER, MAROON, MAROON_HI, Color("#5E3139"), Color("#B07C85"), TEXT)

	t.set_stylebox(&"panel", &"PanelContainer", plate(NAVY, GOLD_DEEP, 12, 2, 8))
	t.set_type_variation(VARIATION_CARD, &"PanelContainer")
	t.set_stylebox(&"panel", VARIATION_CARD, plate(NAVY, GOLD_DEEP, 12, 2, 8))

	t.set_color(&"font_color", &"Label", TEXT)
	t.set_font_size(&"font_size", &"Label", 14)
	t.set_type_variation(VARIATION_TITLE, &"Label")
	t.set_font(&"font", VARIATION_TITLE, display_font(700))
	t.set_font_size(&"font_size", VARIATION_TITLE, 22)
	t.set_color(&"font_color", VARIATION_TITLE, GOLD_HI)
	t.set_type_variation(VARIATION_INK, &"Label")
	t.set_color(&"font_color", VARIATION_INK, INK)
	t.set_font(&"font", VARIATION_INK, ui_font(0.6))
	t.set_type_variation(VARIATION_CAPTION, &"Label")
	t.set_color(&"font_color", VARIATION_CAPTION, Color("#6B5A44"))
	t.set_font_size(&"font_size", VARIATION_CAPTION, 11)
	t.set_font(&"font", VARIATION_CAPTION, ui_font(0.5))
	return t


static func _button(t: Theme, type: StringName, fill: Color, hover: Color, pressed: Color, border: Color, text: Color) -> void:
	var normal := plate(fill, border.darkened(0.35), 9, 2, 5)
	var hov := plate(hover, border, 9, 2, 6)
	var prs := plate(pressed, border.darkened(0.2), 9, 2, 1)
	var dis := plate(fill.darkened(0.4).lerp(NAVY_DEEP, 0.4), Color("#4A4F66"), 9, 2, 2)
	var foc := StyleBoxFlat.new()
	foc.draw_center = false
	foc.border_color = Color("#FFF1B8")
	foc.set_border_width_all(3)
	foc.set_corner_radius_all(11)
	foc.set_expand_margin_all(2.0)
	for s in [normal, hov, prs, dis]:
		s.content_margin_left = 62.0
		s.content_margin_right = 52.0
	t.set_stylebox(&"normal", type, normal)
	t.set_stylebox(&"hover", type, hov)
	t.set_stylebox(&"pressed", type, prs)
	t.set_stylebox(&"hover_pressed", type, prs)
	t.set_stylebox(&"disabled", type, dis)
	t.set_stylebox(&"focus", type, foc)
	t.set_color(&"font_color", type, text)
	t.set_color(&"font_hover_color", type, text)
	t.set_color(&"font_pressed_color", type, text)
	t.set_color(&"font_focus_color", type, text)
	t.set_color(&"font_hover_pressed_color", type, text)
	t.set_color(&"font_disabled_color", type, TEXT_DISABLED)
	t.set_font(&"font", type, ui_font(0.6))
	t.set_font_size(&"font_size", type, 20)
