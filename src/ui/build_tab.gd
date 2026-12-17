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
var compact: bool = false  ## Label shown only on the selected tab.


## Pure: the lock reason for a tab. `min_tier` is its cheapest item's tier (99 when empty).
static func lock_reason_for(min_tier: int, tier: int) -> String:
	if min_tier > tier and min_tier < 99:
		return HudFormat.tier_badge(min_tier)
	return ""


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
	toggled.connect(func(_on: bool) -> void:
		_refit()
		queue_redraw())
	_refit()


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
	custom_minimum_size = Vector2(maxf(w + 8.0, MIN_TAB_W), TAB_H)


func _draw() -> void:
	var f := ThemeBuilder.ui_font()
	var on := button_pressed
	var hover := is_hovered()
	var locked := lock_reason != ""
	var sb := StyleBoxFlat.new()
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.bg_color = ThemeBuilder.CHARCOAL_HI if on else (ThemeBuilder.CHARCOAL if hover else ThemeBuilder.CHARCOAL_LO)
	sb.border_color = ThemeBuilder.BRASS_HI if on else (ThemeBuilder.BRASS if hover else ThemeBuilder.BRASS_LO)
	sb.set_border_width_all(2 if on else 1)
	sb.border_width_bottom = 0
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	if on:
		draw_rect(Rect2(8.0, size.y - 3.0, size.x - 16.0, 3.0), ThemeBuilder.BRASS_HI)
	var col: Color = ThemeBuilder.CREAM if on else (ThemeBuilder.TEXT if hover else ThemeBuilder.TEXT_DIM)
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
