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
const CHARCOAL := ThemeTokens.CHARCOAL
const CHARCOAL_HI := ThemeTokens.CHARCOAL_HI
const CHARCOAL_LO := ThemeTokens.CHARCOAL_LO
const BRASS := ThemeTokens.BRASS
const BRASS_HI := ThemeTokens.BRASS_HI
const BRASS_LO := ThemeTokens.BRASS_LO
const CREAM_LINE := ThemeTokens.CREAM_SHADE
const INK := ThemeTokens.INK
const TEXT := ThemeTokens.TEXT_ON_CHARCOAL
const TEXT_DIM := Color("#B9B4C6")
const TEXT_DISABLED := Color("#8A879A")

const VARIATION_PRIMARY := &"MenuPrimaryButton"
const VARIATION_DANGER := &"MenuDangerButton"
## Neutral charcoal secondary (main menu Quit): glyph and label carry the meaning, not a saturated fill.
const VARIATION_SECONDARY := &"MenuSecondaryButton"
const VARIATION_CARD := &"CardPanel"
const VARIATION_TITLE := &"TitleLabel"
const VARIATION_INK := &"InkLabel"
const VARIATION_CAPTION := &"CaptionLabel"

## HUD variations (neutral charcoal and brass, ui-glossy3d-alignment.md palette). Only in build_hud().
const HUD_BAR := &"HudBar"
const HUD_WINDOW := &"HudWindow"
const HUD_PAPER := &"HudPaper"
const HUD_PLATE := &"HudPlate"
const HUD_TOAST := &"HudToast"
## Alert toast (events, power cut): heavier red keyline and bold sans text, plus a triangle glyph in the text.
const HUD_TOAST_ALERT := &"HudToastAlert"
const HUD_ALERT_LABEL := &"HudAlertLabel"
## Dark red for text on cream: 4.5:1 or better on CREAM (ALERT_RED itself is about 3.4:1).
const ALERT_TEXT := Color("#9E2F2B")
const HUD_STRIP := &"HudStrip"
const HUD_BADGE := &"HudBadge"
## Attention dock panel (same rim and shadow as the report window) and its row plates and labels.
const HUD_DOCK := &"HudDock"
const HUD_ROW := &"HudRow"
const HUD_ROW_TEXT := &"HudRowTextLabel"
const HUD_ROW_META := &"HudRowMetaLabel"
const HUD_BUTTON := &"HudButton"
const HUD_TAB := &"HudTab"
const HUD_CARD := &"HudCard"
const HUD_GOLD_BUTTON := &"HudGoldButton"
## Compact round brass-ring button for icon-only glyphs (Help "?", compact report buttons).
const HUD_ICON_BUTTON := &"HudIconButton"
const HUD_VALUE := &"HudValueLabel"
## Single-line top bar value (18 px), design/ui/topbar-buildbar-redesign.md 2.3.
const HUD_VALUE_SM := &"HudValueSmLabel"
## Slim top bar panel: 12 px side, 4 px vertical padding.
const HUD_TOPBAR := &"HudTopBar"
const HUD_CLOCK := &"HudClockLabel"
const HUD_BRAND := &"HudBrandLabel"
const HUD_CAPTION := &"HudCaptionLabel"
const HUD_HEADING := &"HudHeadingLabel"
const HUD_PAPER_TEXT := &"HudPaperText"
const HUD_PAPER_HEAD := &"HudPaperHeadLabel"
## Facility inspector: panel title on charcoal, body and bold label on cream wells.
const HUD_PANEL_TITLE := &"HudPanelTitleLabel"
const HUD_PAPER_LABEL := &"HudPaperLabel"
const HUD_PAPER_HEAD_SMALL := &"HudPaperBoldLabel"
## Disabled text on the dark HUD plates (4.5:1 or better on CHARCOAL_LO).
const HUD_TEXT_DISABLED := Color("#A29FB2")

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
	_button(t, VARIATION_PRIMARY, BRASS, BRASS_HI, GOLD_DEEP, Color("#FBE3A0"), INK)
	t.set_type_variation(VARIATION_SECONDARY, &"Button")
	_button(t, VARIATION_SECONDARY, CHARCOAL, CHARCOAL_HI, CHARCOAL_LO, BRASS, TEXT)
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


## Builds the Theme for the in-game HUD: build() plus the Hud* variations, with the base Button and
## PanelContainer types switched to the compact HUD look so unstyled controls still match.
static func build_hud() -> Theme:
	var t := build()
	t.default_font_size = 14
	var hud_btn := _hud_button_styles(CHARCOAL_HI, BRASS_LO)
	_apply_button(t, &"Button", hud_btn, TEXT, 14)
	t.set_type_variation(HUD_BUTTON, &"Button")
	_apply_button(t, HUD_BUTTON, hud_btn, TEXT, 14)
	t.set_type_variation(HUD_GOLD_BUTTON, &"Button")
	_apply_button(t, HUD_GOLD_BUTTON, _hud_button_styles(BRASS, BRASS_HI), INK, 14)
	t.set_type_variation(HUD_ICON_BUTTON, &"Button")
	var ring := {
		"normal": _hud_box(CHARCOAL_LO, BRASS, 12, 2, 2, 0, 0),
		"hover": _hud_box(CHARCOAL, BRASS_HI, 12, 2, 2, 0, 0),
		"pressed": _hud_box(BRASS, CREAM, 12, 2, 2, 0, 0),
		"disabled": _hud_box(CHARCOAL_LO, Color("#4A4F66"), 12, 2, 2, 0, 0),
	}
	_apply_button(t, HUD_ICON_BUTTON, ring, BRASS_HI, 14)
	t.set_type_variation(HUD_TAB, &"Button")
	var tab := {
		"normal": _hud_box(CHARCOAL_LO, BRASS_LO, 8, 1, 12, 6, 0),
		"hover": _hud_box(CHARCOAL, BRASS, 8, 1, 12, 6, 0),
		"pressed": _hud_box(CHARCOAL_HI, BRASS_HI, 8, 2, 12, 6, 0),
		"disabled": _hud_box(CHARCOAL_LO, Color("#4A4F66"), 8, 1, 12, 6, 0),
	}
	_apply_button(t, HUD_TAB, tab, TEXT, 15)
	t.set_type_variation(HUD_CARD, &"Button")
	var card := {
		"normal": _hud_box(CHARCOAL, BRASS_LO, 8, 2, 6, 6, 2),
		"hover": _hud_box(CHARCOAL_HI, BRASS, 8, 2, 6, 6, 3),
		"pressed": _hud_box(CHARCOAL_HI, BRASS_HI, 8, 4, 6, 6, 1),
		"disabled": _hud_box(CHARCOAL_LO, Color("#4A4F66"), 8, 2, 6, 6, 0),
	}
	_apply_button(t, HUD_CARD, card, TEXT, 13)
	for v: StringName in [&"Button", HUD_BUTTON, HUD_GOLD_BUTTON, HUD_TAB, HUD_CARD]:
		t.set_color(&"font_disabled_color", v, HUD_TEXT_DISABLED)

	t.set_stylebox(&"panel", &"PanelContainer", _hud_box(CHARCOAL, BRASS_LO, 10, 2, 12, 8, 6))
	_panel_variation(t, HUD_BAR, _hud_box(CHARCOAL, BRASS, 12, 2, 14, 8, 8))
	_panel_variation(t, HUD_TOPBAR, _hud_box(CHARCOAL, BRASS, 12, 2, 12, 4, 8))
	_panel_variation(t, HUD_WINDOW, _hud_box(CHARCOAL, BRASS, 14, 3, 12, 10, 10))
	_panel_variation(t, HUD_DOCK, _hud_box(CHARCOAL, BRASS, 14, ThemeTokens.ELEVATION_RIM_W, 10, 8, ThemeTokens.ELEVATION_SHADOW))
	_panel_variation(t, HUD_ROW, _hud_box(CHARCOAL_LO, BRASS_LO, 8, 1, 8, 4, 0))
	t.set_type_variation(HUD_ROW_TEXT, &"Label")
	t.set_font(&"font", HUD_ROW_TEXT, ui_font())
	t.set_font_size(&"font_size", HUD_ROW_TEXT, 14)
	t.set_color(&"font_color", HUD_ROW_TEXT, ThemeTokens.TEXT_ON_CHARCOAL)
	t.set_type_variation(HUD_ROW_META, &"Label")
	t.set_font(&"font", HUD_ROW_META, ui_font())
	t.set_font_size(&"font_size", HUD_ROW_META, 12)
	t.set_color(&"font_color", HUD_ROW_META, BRASS_HI)
	_panel_variation(t, HUD_PAPER, _hud_box(CREAM, CREAM_LINE, 10, 1, 14, 10, 0))
	_panel_variation(t, HUD_PLATE, _hud_box(CHARCOAL_LO, BRASS_LO, 8, 2, 12, 2, 0))
	_panel_variation(t, HUD_TOAST, _hud_box(CREAM, BRASS, 12, 3, 14, 10, 8))
	_panel_variation(t, HUD_TOAST_ALERT, _hud_box(CREAM, ThemeTokens.ALERT_RED, 12, 5, 14, 10, 8))
	_panel_variation(t, HUD_STRIP, _hud_box(CREAM, CREAM_LINE, 6, 1, 10, 3, 0))
	_panel_variation(t, HUD_BADGE, _hud_box(BRASS, BRASS_HI, 14, 2, 12, 3, 0))

	t.set_color(&"font_color", &"CheckBox", TEXT)
	t.set_color(&"font_color", &"OptionButton", TEXT)
	t.set_color(&"font_color", &"LineEdit", TEXT)
	t.set_stylebox(&"normal", &"LineEdit", _hud_box(CHARCOAL_LO, BRASS_LO, 6, 1, 8, 4, 0))
	t.set_stylebox(&"normal", &"OptionButton", hud_btn["normal"])
	t.set_stylebox(&"hover", &"OptionButton", hud_btn["hover"])
	t.set_stylebox(&"pressed", &"OptionButton", hud_btn["pressed"])
	t.set_stylebox(&"disabled", &"OptionButton", hud_btn["disabled"])
	t.set_stylebox(&"background", &"ProgressBar", _hud_box(CHARCOAL_LO, BRASS_LO, 5, 1, 0, 0, 0))
	t.set_stylebox(&"fill", &"ProgressBar", _hud_box(BRASS, BRASS, 5, 0, 0, 0, 0))

	t.set_type_variation(HUD_VALUE, &"Label")
	t.set_font(&"font", HUD_VALUE, display_font(700))
	t.set_font_size(&"font_size", HUD_VALUE, 22)
	t.set_color(&"font_color", HUD_VALUE, CREAM)
	t.set_type_variation(HUD_VALUE_SM, &"Label")
	t.set_font(&"font", HUD_VALUE_SM, display_font(700))
	t.set_font_size(&"font_size", HUD_VALUE_SM, 18)
	t.set_color(&"font_color", HUD_VALUE_SM, CREAM)
	t.set_type_variation(HUD_CLOCK, &"Label")
	t.set_font(&"font", HUD_CLOCK, display_font(700))
	t.set_font_size(&"font_size", HUD_CLOCK, 19)
	t.set_color(&"font_color", HUD_CLOCK, BRASS_HI)
	t.set_type_variation(HUD_BRAND, &"Label")
	t.set_font(&"font", HUD_BRAND, display_font(700))
	t.set_font_size(&"font_size", HUD_BRAND, 19)
	t.set_color(&"font_color", HUD_BRAND, BRASS_HI)
	t.set_type_variation(HUD_CAPTION, &"Label")
	t.set_font(&"font", HUD_CAPTION, ui_font())
	t.set_font_size(&"font_size", HUD_CAPTION, 11)
	t.set_color(&"font_color", HUD_CAPTION, TEXT_DIM)
	t.set_type_variation(HUD_HEADING, &"Label")
	t.set_font(&"font", HUD_HEADING, ui_font())
	t.set_font_size(&"font_size", HUD_HEADING, 12)
	t.set_color(&"font_color", HUD_HEADING, BRASS_HI)
	t.set_type_variation(HUD_PAPER_HEAD, &"Label")
	t.set_font(&"font", HUD_PAPER_HEAD, display_font(700))
	t.set_font_size(&"font_size", HUD_PAPER_HEAD, 22)
	t.set_color(&"font_color", HUD_PAPER_HEAD, INK)
	t.set_type_variation(HUD_ALERT_LABEL, &"Label")
	t.set_font(&"font", HUD_ALERT_LABEL, ui_font())
	t.set_font_size(&"font_size", HUD_ALERT_LABEL, 18)
	t.set_color(&"font_color", HUD_ALERT_LABEL, ALERT_TEXT)
	t.set_type_variation(HUD_PANEL_TITLE, &"Label")
	t.set_font(&"font", HUD_PANEL_TITLE, display_font(700))
	t.set_font_size(&"font_size", HUD_PANEL_TITLE, 22)
	t.set_color(&"font_color", HUD_PANEL_TITLE, TEXT)
	t.set_type_variation(HUD_PAPER_LABEL, &"Label")
	t.set_font(&"font", HUD_PAPER_LABEL, ui_font())
	t.set_font_size(&"font_size", HUD_PAPER_LABEL, 14)
	t.set_color(&"font_color", HUD_PAPER_LABEL, INK)
	t.set_type_variation(HUD_PAPER_HEAD_SMALL, &"Label")
	t.set_font(&"font", HUD_PAPER_HEAD_SMALL, display_font(700))
	t.set_font_size(&"font_size", HUD_PAPER_HEAD_SMALL, 15)
	t.set_color(&"font_color", HUD_PAPER_HEAD_SMALL, INK)
	t.set_type_variation(HUD_PAPER_TEXT, &"RichTextLabel")
	t.set_color(&"default_color", HUD_PAPER_TEXT, INK)
	t.set_font(&"normal_font", HUD_PAPER_TEXT, ui_font())
	t.set_font(&"bold_font", HUD_PAPER_TEXT, display_font(800))
	t.set_font_size(&"normal_font_size", HUD_PAPER_TEXT, 14)
	t.set_font_size(&"bold_font_size", HUD_PAPER_TEXT, 17)
	return t


## Draws a small padlock (non-colour "locked" cue) inside `rect` on a CanvasItem; call from its draw signal.
static func draw_padlock(ci: CanvasItem, rect: Rect2, color: Color) -> void:
	var body := Rect2(rect.position + Vector2(rect.size.x * 0.12, rect.size.y * 0.45), Vector2(rect.size.x * 0.76, rect.size.y * 0.55))
	var c := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.42)
	ci.draw_arc(c, rect.size.x * 0.27, PI, TAU, 12, color, maxf(2.0, rect.size.x * 0.12))
	ci.draw_line(c + Vector2(-rect.size.x * 0.27, 0), c + Vector2(-rect.size.x * 0.27, rect.size.y * 0.1), color, maxf(2.0, rect.size.x * 0.12))
	ci.draw_line(c + Vector2(rect.size.x * 0.27, 0), c + Vector2(rect.size.x * 0.27, rect.size.y * 0.1), color, maxf(2.0, rect.size.x * 0.12))
	ci.draw_rect(body, color)
	ci.draw_circle(body.get_center(), rect.size.x * 0.09, Color("#2B303B"))


## Compact plate stylebox with explicit content margins (HUD).
static func _hud_box(fill: Color, border: Color, radius: int, border_w: int, mh: int, mv: int, shadow: int) -> StyleBoxFlat:
	var s := plate(fill, border, radius, border_w, shadow)
	s.content_margin_left = float(mh)
	s.content_margin_right = float(mh)
	s.content_margin_top = float(mv)
	s.content_margin_bottom = float(mv)
	if shadow == 0:
		s.shadow_color = Color(0, 0, 0, 0)
	return s


static func _hud_button_styles(fill: Color, border: Color, pressed_fill: Color = GOLD, pressed_border: Color = BRASS_HI) -> Dictionary:
	var hover_fill := fill.lightened(0.12)
	if fill == BRASS:
		hover_fill = BRASS_HI
		pressed_fill = BRASS_HI
		pressed_border = CREAM
	elif pressed_fill == GOLD:
		pressed_fill = BRASS
	return {
		"normal": _hud_box(fill, border, 8, 2, 10, 5, 2),
		"hover": _hud_box(hover_fill, BRASS_HI if fill != BRASS else CREAM, 8, 2, 10, 5, 3),
		"pressed": _hud_box(pressed_fill, pressed_border, 8, 2, 10, 5, 0),
		"disabled": _hud_box(CHARCOAL_LO, Color("#4A4F66"), 8, 2, 10, 5, 0),
	}


static func _apply_button(t: Theme, type: StringName, boxes: Dictionary, text: Color, size: int) -> void:
	t.set_stylebox(&"normal", type, boxes["normal"])
	t.set_stylebox(&"hover", type, boxes["hover"])
	t.set_stylebox(&"pressed", type, boxes["pressed"])
	t.set_stylebox(&"hover_pressed", type, boxes["pressed"])
	t.set_stylebox(&"disabled", type, boxes["disabled"])
	t.set_stylebox(&"focus", type, FocusRing.new())
	var pressed_text: Color = INK if type != HUD_TAB and type != HUD_CARD else TEXT
	if type == &"Button" or type == HUD_BUTTON or type == HUD_GOLD_BUTTON:
		pressed_text = INK
	for c: StringName in [&"font_color", &"font_hover_color", &"font_focus_color"]:
		t.set_color(c, type, text)
	t.set_color(&"font_pressed_color", type, pressed_text)
	t.set_color(&"font_hover_pressed_color", type, pressed_text)
	t.set_font(&"font", type, ui_font())
	t.set_font_size(&"font_size", type, size)


static func _panel_variation(t: Theme, type: StringName, box: StyleBoxFlat) -> void:
	t.set_type_variation(type, &"PanelContainer")
	t.set_stylebox(&"panel", type, box)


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
