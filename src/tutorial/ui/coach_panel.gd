class_name TutorialCoachPanel
extends PanelContainer
## The coach panel: step counter, title, body plate, hint line and Back / Next / Skip / Hide
## (design/ui/tutorial-ux-spec.md section 3).
##
## Pure view. It holds no tutorial logic: the layer feeds it resolved strings through show_content()
## and listens to its signals. All strings arrive localised (the layer resolves tutorial.ui.* keys).
## Not implemented here: drag and Alt+arrow nudging, the "Why?" disclosure, body scrolling past 320 px.

signal back_pressed
signal next_pressed
signal skip_step_pressed
signal end_guide_pressed
signal collapsed_changed(collapsed: bool)

enum Mode { LIVE, DONE, REVIEW }

const BASE_WIDTH: float = 440.0
const BASE_MIN_HEIGHT: float = 220.0
const MAX_WIDTH_SCALED: float = 560.0
const MEDIUM_WIDTH: float = 360.0
const COMPACT_BELOW_W: float = 1100.0  ## Under this the panel becomes a full-width top bar (1024x600).
const MEDIUM_BELOW_W: float = 1600.0
const TAB_SIZE: float = 56.0
const MARGIN: float = 16.0
const TOP_INSET: float = 72.0  ## Assumed top bar height; spec places the right candidate at y 72.
const COMPACT_HEIGHT: float = 96.0

var is_collapsed: bool = false
var mode: Mode = Mode.LIVE

var _labels: Dictionary = {}
var _scale: float = 1.0
var _width: float = BASE_WIDTH
var _full: VBoxContainer
var _tab: Button
var _jewel: _Jewel
var _counter: Label
var _title: Label
var _plate: PanelContainer
var _body: Label
var _action: Label
var _hint: Label
var _pips: _Pips
var _back: Button
var _next: Button
var _skip: Button
var _hide: Button
var _skip_row: VBoxContainer
var _skip_step: Button
var _end_guide: Button
var _end_confirm: Label
var _end_yes: Button
var _end_keep: Button


func _init() -> void:
	theme = ThemeBuilder.build_hud()
	theme_type_variation = ThemeBuilder.HUD_WINDOW
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


## Width, and minimum height, of the panel for a viewport (spec sections 3 and 12). `text_scale` is
## the 0.75 to 2.0 UI scale; the width grows with it up to 560.
static func panel_size(viewport: Vector2, text_scale: float = 1.0) -> Vector2:
	if viewport.x < COMPACT_BELOW_W:
		return Vector2(viewport.x, COMPACT_HEIGHT)
	var w: float = BASE_WIDTH if viewport.x >= MEDIUM_BELOW_W else MEDIUM_WIDTH
	return Vector2(minf(w * maxf(text_scale, 1.0), MAX_WIDTH_SCALED), BASE_MIN_HEIGHT if viewport.x >= MEDIUM_BELOW_W else 200.0)


## Where to put a panel of `size`: the first candidate (bottom left, top right, top left, bottom right)
## that does not overlap `avoid` (the highlight target). `bottom_inset` keeps clear of a build bar.
static func choose_rect(viewport: Vector2, size: Vector2, avoid: Rect2, bottom_inset: float = 0.0) -> Rect2:
	if viewport.x < COMPACT_BELOW_W:
		return Rect2(0.0, TOP_INSET, viewport.x, size.y)
	var bottom_y: float = viewport.y - size.y - MARGIN - bottom_inset
	var right_x: float = viewport.x - size.x - MARGIN
	var cands: Array[Rect2] = [
		Rect2(MARGIN, bottom_y, size.x, size.y),
		Rect2(right_x, TOP_INSET, size.x, size.y),
		Rect2(MARGIN, TOP_INSET, size.x, size.y),
		Rect2(right_x, bottom_y, size.x, size.y),
	]
	var keep_clear: Rect2 = avoid.grow(8.0)
	for c: Rect2 in cands:
		if not avoid.has_area() or not c.intersects(keep_clear):
			return c
	return cands[0]


## Region-aware placement (pure rect math). Picks the first candidate (bottom left, bottom right, top left,
## top right) that overlaps neither `avoid` (the panel's own highlight target) nor any rect in `blocked`
## (build bar, minimap, docks, tools, open windows). The bottom candidates sit directly above the highest
## blocked rect that lies in the lower half of the screen, so the panel rests on the build bar instead of
## covering it. When nothing is fully free, the candidate with the least overlap area wins.
## `top_inset` is the height of the top bar. Compact viewports keep the full-width top strip.
static func choose_rect_avoiding(viewport: Vector2, size: Vector2, avoid: Rect2, blocked: Array[Rect2],
		top_inset: float = TOP_INSET) -> Rect2:
	if viewport.x < COMPACT_BELOW_W:
		return Rect2(0.0, top_inset, viewport.x, size.y)
	var floor_y: float = viewport.y - MARGIN
	for b: Rect2 in blocked:
		if b.has_area() and b.position.y + b.size.y * 0.5 > viewport.y * 0.5:
			floor_y = minf(floor_y, b.position.y - MARGIN)
	var bottom_y: float = maxf(floor_y - size.y, top_inset)
	var right_x: float = viewport.x - size.x - MARGIN
	var cands: Array[Rect2] = [
		Rect2(MARGIN, bottom_y, size.x, size.y),
		Rect2(right_x, bottom_y, size.x, size.y),
		Rect2(MARGIN, top_inset + MARGIN * 0.5, size.x, size.y),
		Rect2(right_x, top_inset + MARGIN * 0.5, size.x, size.y),
	]
	var keep_clear: Rect2 = avoid.grow(8.0)
	var best: Rect2 = cands[0]
	var best_area: float = INF
	for c: Rect2 in cands:
		var area: float = 0.0
		if avoid.has_area() and c.intersects(keep_clear):
			area += c.intersection(keep_clear).get_area() + 1.0
		for b: Rect2 in blocked:
			if b.has_area() and c.intersects(b):
				area += c.intersection(b).get_area() + 1.0
		if area == 0.0:
			return c
		if area < best_area:
			best_area = area
			best = c
	return best


## Sets the localised strings; keys are the tutorial.ui.* suffixes ("next", "back", ...).
## "counter" and "region" must already have {n} and {total} filled by show_content().
func set_labels(labels: Dictionary) -> void:
	_labels = labels
	_back.text = _l("back")
	_skip.text = _l("skip")
	_hide.text = _l("hide")
	_skip_step.text = _l("skip_step")
	_end_guide.text = _l("end_guide")
	_end_confirm.text = _l("end_confirm")
	_end_yes.text = _l("end_confirm_yes")
	_end_keep.text = _l("keep_going")
	_back.accessibility_name = _l("a11y_back")
	_next.accessibility_name = _l("a11y_next")
	_skip.accessibility_name = _l("a11y_skip")
	_hide.accessibility_name = _l("a11y_hide")
	_tab.accessibility_name = _l("show")
	_set_next_text()


## Applies the viewport size and the text scale (resizes fonts and the wrap width).
func apply_layout(viewport: Vector2, text_scale: float) -> void:
	_scale = clampf(text_scale, 0.75, 2.0)
	var sz: Vector2 = panel_size(viewport, _scale)
	_width = sz.x
	var compact: bool = viewport.x < COMPACT_BELOW_W
	var body_px: int = roundi((14.0 if viewport.x < MEDIUM_BELOW_W else 16.0) * _scale)
	_title.add_theme_font_size_override("font_size", roundi(22.0 * _scale))
	_body.add_theme_font_size_override("font_size", body_px)
	_action.add_theme_font_size_override("font_size", body_px)
	_hint.add_theme_font_size_override("font_size", body_px)
	_counter.add_theme_font_size_override("font_size", roundi(13.0 * _scale))
	for b: Button in [_back, _next, _skip, _hide]:
		b.custom_minimum_size = Vector2(0.0, 32.0 * _scale)
	var wrap_w: float = _width - 56.0
	for l: Label in [_body, _action, _hint]:
		l.custom_minimum_size = Vector2(wrap_w, 0.0)
	custom_minimum_size = Vector2(_width, 0.0 if not compact else COMPACT_HEIGHT)
	_pips.visible = not compact
	if not is_collapsed:
		size = Vector2(_width, 0.0)


## Shows one step's content. `state` is Mode; `pips` holds 0 upcoming, 1 done, 2 current per step.
func show_content(n: int, total: int, title: String, body: String, action: String, hint: String,
		state: Mode, pips: Array[int]) -> void:
	mode = state
	var counter: String = str(_labels.get("step_counter", "{n}/{total}")).format({"n": n, "total": total})
	_counter.text = counter
	_title.text = title
	_body.text = body
	_action.text = action
	_action.visible = not action.is_empty()
	_hint.text = hint
	_hint.visible = not hint.is_empty()
	_pips.set_states(pips)
	_jewel.done = state == Mode.DONE
	_jewel.queue_redraw()
	_tab.text = "? %d" % n
	var region: String = str(_labels.get("region", "Guide")).format({"n": n, "total": total})
	accessibility_name = region
	_set_next_text()
	_next.disabled = state == Mode.LIVE
	reset_size()


## Back and Skip enable state.
func set_buttons(back_enabled: bool, skip_enabled: bool) -> void:
	_back.disabled = not back_enabled
	_skip.disabled = not skip_enabled
	_skip.tooltip_text = "" if skip_enabled else _l("skip_locked")


## Collapses to the 56 px "?" tab (or expands). Emits collapsed_changed when it changes.
func set_hidden(value: bool) -> void:
	if value == is_collapsed:
		return
	is_collapsed = value
	_full.visible = not value
	_tab.visible = value
	custom_minimum_size = Vector2(TAB_SIZE, TAB_SIZE) if value else Vector2(_width, 0.0)
	reset_size()
	collapsed_changed.emit(value)


## Size the panel will take, valid straight after content changes.
func current_size() -> Vector2:
	return get_combined_minimum_size()


## Puts keyboard focus on the first usable control (Alt+G).
func focus_panel() -> void:
	if is_collapsed:
		_tab.grab_focus()
	elif not _next.disabled:
		_next.grab_focus()
	else:
		_hide.grab_focus()


## True when focus is inside the panel.
func has_focus_inside() -> bool:
	var f: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return f != null and (f == self or is_ancestor_of(f))


## Esc with the panel focused collapses it (spec section 11); otherwise Esc is left alone.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and visible and not is_collapsed and has_focus_inside():
		set_hidden(true)
		_tab.grab_focus()
		get_viewport().set_input_as_handled()


func _l(key: String) -> String:
	return str(_labels.get(key, key))


func _set_next_text() -> void:
	if _next == null:
		return
	match mode:
		Mode.LIVE:
			_next.text = _l("waiting")
		Mode.DONE:
			_next.text = _l("done")
		_:
			_next.text = _l("next")


func _build() -> void:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)
	_tab = Button.new()
	_tab.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	_tab.custom_minimum_size = Vector2(TAB_SIZE - 20.0, TAB_SIZE - 20.0)
	_tab.visible = false
	_tab.pressed.connect(set_hidden.bind(false))
	root.add_child(_tab)
	_full = VBoxContainer.new()
	_full.add_theme_constant_override("separation", 6)
	root.add_child(_full)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_full.add_child(header)
	_jewel = _Jewel.new()
	header.add_child(_jewel)
	_counter = Label.new()
	_counter.theme_type_variation = ThemeBuilder.HUD_CAPTION
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_counter)
	_skip = Button.new()
	_skip.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_skip.pressed.connect(_on_skip_pressed)
	_hide = Button.new()
	_hide.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_hide.pressed.connect(set_hidden.bind(true))
	header.add_child(_hide)
	header.add_child(_skip)

	_title = Label.new()
	_title.theme_type_variation = ThemeBuilder.HUD_HEADING
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_full.add_child(_title)

	_plate = PanelContainer.new()
	_plate.theme_type_variation = ThemeBuilder.HUD_PAPER
	_full.add_child(_plate)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	_plate.add_child(pv)
	_body = _paper_label()
	_body.accessibility_live = AccessibilityServer.LIVE_POLITE  # AccessKit live region: unverified at runtime.
	pv.add_child(_body)
	_action = _paper_label()
	pv.add_child(_action)
	_hint = _paper_label()
	pv.add_child(_hint)

	_skip_row = VBoxContainer.new()
	_skip_row.visible = false
	_full.add_child(_skip_row)
	var choices := HBoxContainer.new()
	_skip_row.add_child(choices)
	_skip_step = Button.new()
	_skip_step.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_skip_step.pressed.connect(_on_skip_step)
	choices.add_child(_skip_step)
	_end_guide = Button.new()
	_end_guide.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_end_guide.pressed.connect(_on_end_guide)
	choices.add_child(_end_guide)
	_end_confirm = Label.new()
	_end_confirm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_confirm.visible = false
	_skip_row.add_child(_end_confirm)
	var confirm := HBoxContainer.new()
	confirm.visible = false
	_skip_row.add_child(confirm)
	_end_yes = Button.new()
	_end_yes.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_end_yes.pressed.connect(func() -> void:
		_reset_skip_row()
		end_guide_pressed.emit())
	confirm.add_child(_end_yes)
	_end_keep = Button.new()
	_end_keep.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_end_keep.pressed.connect(_reset_skip_row)
	confirm.add_child(_end_keep)
	_end_confirm.set_meta("confirm_row", confirm)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_full.add_child(foot)
	_pips = _Pips.new()
	_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_pips)
	_back = Button.new()
	_back.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_back.pressed.connect(func() -> void: back_pressed.emit())
	foot.add_child(_back)
	_next = Button.new()
	_next.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	_next.pressed.connect(func() -> void: next_pressed.emit())
	foot.add_child(_next)


func _paper_label() -> Label:
	var l := Label.new()
	# HudPaperText is a RichTextLabel variation and does not style a Label: set the ink colour and font here.
	l.add_theme_color_override("font_color", ThemeBuilder.INK)
	l.add_theme_font_override("font", ThemeBuilder.ui_font())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _on_skip_pressed() -> void:
	_skip_row.visible = not _skip_row.visible
	reset_size()


func _on_skip_step() -> void:
	_reset_skip_row()
	skip_step_pressed.emit()


func _on_end_guide() -> void:
	_end_confirm.visible = true
	(_end_confirm.get_meta("confirm_row") as Control).visible = true
	reset_size()


func _reset_skip_row() -> void:
	_skip_row.visible = false
	_end_confirm.visible = false
	(_end_confirm.get_meta("confirm_row") as Control).visible = false
	reset_size()


## Teal "i" jewel; a green check jewel in the Done state (shape, not colour alone).
class _Jewel extends Control:
	var done: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(22.0, 22.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		draw_circle(c, 10.0, ThemeTokens.JEWEL_GREEN if done else ThemeTokens.JEWEL_TEAL)
		draw_arc(c, 10.0, 0.0, TAU, 24, ThemeTokens.BRASS_HI, 1.5)
		if done:
			draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5, -4)]),
					ThemeTokens.CREAM, 2.5)
		else:
			draw_rect(Rect2(c + Vector2(-1.5, -1.0), Vector2(3.0, 7.0)), ThemeTokens.CREAM)
			draw_circle(c + Vector2(0, -5.0), 1.8, ThemeTokens.CREAM)


## Progress pips: filled for done, diamond for current, hollow for upcoming.
class _Pips extends Control:
	const STEP: float = 14.0
	var _states: Array[int] = []

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 18.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func set_states(s: Array[int]) -> void:
		_states = s
		queue_redraw()

	func _draw() -> void:
		var y: float = size.y * 0.5
		var step: float = minf(STEP, (size.x - 12.0) / maxf(float(_states.size() - 1), 1.0)) if size.x > 0.0 else STEP
		for i: int in _states.size():
			var c := Vector2(6.0 + float(i) * step, y)
			match _states[i]:
				1:
					draw_circle(c, 4.5, ThemeTokens.BRASS)
					draw_polyline(PackedVector2Array([c + Vector2(-2.5, 0), c + Vector2(-0.5, 2), c + Vector2(2.5, -2)]),
							ThemeTokens.INK, 1.5)
				2:
					var d := PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)])
					draw_colored_polygon(d, ThemeTokens.BRASS_HI)
					d.append(d[0])
					draw_polyline(d, ThemeTokens.CREAM, 1.5)
				_:
					draw_arc(c, 4.0, 0.0, TAU, 16, ThemeTokens.BRASS, 1.5)
