class_name BuildTab
extends Button
## One tab of the HUD build bar: 24 px icon, label and hotkey digit. A tab whose cheapest item is
## above the tower tier shows a padlock and "Tier N" instead of the digit (never colour alone).
## It stays clickable so the player can browse the locked items. Draws itself; see build_card.gd.

const ICON_PX := 24.0
const TAB_H := 48.0  ## >= BuildCard.MIN_HIT so a finger can hit it.
const MIN_TAB_W := 48.0

var label: String = ""
var digit: int = 0
var lock_reason: String = ""  ## "" when unlocked, else "Tier II".
var tab_icon: Texture2D
var min_height: float = 0.0  ## Touch minimum (virtual px) from LayoutMetrics.min_touch_size; 0 on desktop.
var compact: bool = false  ## Label shown only on the selected tab.
## Reduce motion: no scale dip, no glow fade, no underline slide (state colours only).
var reduce_motion: bool = false

const PRESS_SCALE := 0.96  ## Spec 3.4: dip about the centre.
const PRESS_IN_S := 0.07
const PRESS_OUT_S := 0.11
const GLOW_S := 0.12
const CAP_SLIDE_S := 0.14
const HOVER_LIFT := 1.0
const GLOW_PX := 6.0
## Hover plate fill: halfway between rest (CHARCOAL_LO) and selected (CHARCOAL_HI) so hover reads at a glance.
const HOVER_FILL := Color("#3B4250")

var _held: bool = false  ## Mouse or touch is down on the tab (before the toggle lands).
var _glow: float = 0.0  ## 0..1 brass glow ring strength (fades in over GLOW_S when active).
var _cap_off: float = 0.0  ## Horizontal offset of the underline cap while it slides in from the old tab.
var _press_tw: Tween
var _glow_tw: Tween
var _cap_tw: Tween


## Pure: the lock reason for a tab. `min_tier` is its cheapest item's tier (99 when empty).
static func lock_reason_for(min_tier: int, tier: int) -> String:
	if min_tier > tier and min_tier < 99:
		return HudFormat.tier_badge(min_tier)
	return ""


## Pure: the plate look of a tab for its state. Keys: bg, border, border_w, text. `held` is the mouse
## or touch pressed on an unselected tab (button_down before the toggle lands); `on` is the selected tab.
## Selected beats held beats hover beats rest, so each step is a visible step up from the one before.
static func plate_colors(on: bool, held: bool, hover: bool) -> Dictionary:
	if on:
		return {"bg": ThemeBuilder.CHARCOAL_HI, "border": ThemeBuilder.BRASS_HI, "border_w": 2, "text": ThemeBuilder.CREAM}
	if held:
		return {"bg": ThemeBuilder.CHARCOAL_HI, "border": ThemeBuilder.BRASS_HI, "border_w": 2, "text": ThemeBuilder.CREAM}
	if hover:
		return {"bg": HOVER_FILL, "border": ThemeBuilder.BRASS_HI, "border_w": 2, "text": ThemeBuilder.TEXT}
	return {"bg": ThemeBuilder.CHARCOAL_LO, "border": ThemeBuilder.BRASS_LO, "border_w": 1, "text": ThemeBuilder.TEXT_DIM}


## Binds label, icon and digit. Call once after creation.
func setup(text_label: String, icon_tex: Texture2D, hotkey_digit: int) -> void:
	label = text_label
	tab_icon = icon_tex
	digit = hotkey_digit
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	var empty := StyleBoxEmpty.new()
	for n: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(n, empty)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	toggled.connect(func(on: bool) -> void:
		_refit()
		_set_glow(on)
		queue_redraw())
	button_down.connect(func() -> void:
		_held = true
		_press(true)
		queue_redraw())
	button_up.connect(func() -> void:
		_held = false
		_press(false)
		queue_redraw())
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	_refit()


## Slides the underline cap in from `dx` px away (the previously active tab's offset). Instant under Reduce motion.
func slide_cap_from(dx: float) -> void:
	if _cap_tw != null and _cap_tw.is_valid():
		_cap_tw.kill()
	if reduce_motion or not is_inside_tree() or dx == 0.0:
		_cap_off = 0.0
		queue_redraw()
		return
	_cap_off = dx
	_cap_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cap_tw.tween_method(func(v: float) -> void:
		_cap_off = v
		queue_redraw(), dx, 0.0, CAP_SLIDE_S)


func _press(down: bool) -> void:
	if _press_tw != null and _press_tw.is_valid():
		_press_tw.kill()
	var target := Vector2.ONE * (PRESS_SCALE if down else 1.0)
	if reduce_motion or not is_inside_tree():
		scale = Vector2.ONE
		return
	pivot_offset = size * 0.5
	_press_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_press_tw.tween_property(self, "scale", target, PRESS_IN_S if down else PRESS_OUT_S)


func _set_glow(on: bool) -> void:
	if _glow_tw != null and _glow_tw.is_valid():
		_glow_tw.kill()
	var target := 1.0 if on else 0.0
	if reduce_motion or not is_inside_tree():
		_glow = target
		return
	_glow_tw = create_tween()
	_glow_tw.tween_method(func(v: float) -> void:
		_glow = v
		queue_redraw(), _glow, target, GLOW_S)


## Sets the lock reason and tooltip, then redraws.
func set_lock(reason: String) -> void:
	lock_reason = reason
	var tip := label
	if digit > 0:
		tip += " (Shift+%d)" % digit
	if reason != "":
		tip += "\n" + TranslationServer.translate("Locked") + ": " + reason
	tooltip_text = tip
	_refit()
	queue_redraw()


func _show_label() -> bool:
	return not compact or button_pressed


## Sizes the tab to icon, label and badge (Button's own minimum size ignores the script hook).
func _refit() -> void:
	var f := ThemeBuilder.ui_font()
	var w := 10.0 + ICON_PX + 6.0
	if _show_label():
		w += f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 8.0
	if lock_reason != "":
		w += 14.0 + f.get_string_size(lock_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	elif digit > 0:
		w += 18.0
	custom_minimum_size = Vector2(maxf(w + 8.0, MIN_TAB_W), maxf(TAB_H, min_height))


func _draw() -> void:
	var f := ThemeBuilder.ui_font()
	var on := button_pressed
	var hover := is_hovered()
	var locked := lock_reason != ""
	var lift := HOVER_LIFT if hover and not on and not DisplayServer.is_touchscreen_available() else 0.0
	if on:
		_glow = maxf(_glow, 1.0 if reduce_motion else _glow)
		# Soft brass ring (not a fill): readable in greyscale as a thick rim plus the cap.
		for i in 3:
			var g := GLOW_PX * (1.0 - i / 3.0)
			var gc := Color(ThemeBuilder.BRASS_HI, 0.35 * _glow * (0.34 + 0.22 * i))
			var gs := StyleBoxFlat.new()
			gs.bg_color = Color(0, 0, 0, 0)
			gs.border_color = gc
			gs.set_border_width_all(2)
			gs.border_width_bottom = 0
			gs.set_corner_radius_all(8 + int(g))
			draw_style_box(gs, Rect2(Vector2.ZERO, size).grow(g))
	draw_set_transform(Vector2(0.0, -lift))
	var sb := StyleBoxFlat.new()
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	var held := _held and not on
	var look := plate_colors(on, held, hover)
	sb.bg_color = look["bg"]
	sb.border_color = look["border"]
	sb.set_border_width_all(int(look["border_w"]))
	sb.border_width_bottom = 0
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	if on:
		draw_rect(Rect2(8.0 + _cap_off, size.y - 4.0, size.x - 16.0, 4.0), ThemeBuilder.BRASS_HI)
	var col: Color = look["text"]
	var x := 10.0
	if tab_icon != null:
		draw_texture_rect(tab_icon, Rect2(x, (size.y - ICON_PX) * 0.5, ICON_PX, ICON_PX), false,
			Color(1, 1, 1, 0.6) if locked and not on else Color.WHITE)
	x += ICON_PX + 6.0
	if _show_label():
		draw_string(f, Vector2(x, size.y * 0.5 + 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		x += f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 8.0
	if locked:
		ThemeBuilder.draw_padlock(self, Rect2(x, size.y * 0.5 - 7.0, 11.0, 14.0), ThemeBuilder.BRASS_HI)
		draw_string(f, Vector2(x + 14.0, size.y * 0.5 + 4.0), lock_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeBuilder.TEXT_DIM)
	elif digit > 0:
		var r := Rect2(x, size.y * 0.5 - 8.0, 16.0, 16.0)
		var key := StyleBoxFlat.new()
		key.bg_color = ThemeBuilder.CHARCOAL_LO
		key.border_color = ThemeBuilder.BRASS_LO
		key.set_border_width_all(1)
		key.set_corner_radius_all(4)
		draw_style_box(key, r)
		draw_string(f, Vector2(r.position.x + 4.5, r.position.y + 12.0), str(digit), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeBuilder.TEXT_DIM)
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), ThemeBuilder.CREAM, false, 2.0)


## Called by Hud after `set_pressed_no_signal` (which skips `toggled`): fades the glow to match `on`.
func sync_active(on: bool) -> void:
	var target := 1.0 if on else 0.0
	if absf(_glow - target) > 0.001 and (_glow_tw == null or not _glow_tw.is_running()):
		_set_glow(on)
	queue_redraw()
