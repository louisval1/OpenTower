class_name EventsUi
extends Control
## M6 UI (spec m6 section 10, B1): left problem-feed dock, order buttons for active events, Events log
## window (key E) and the auto-slow banner. Display only: orders go through `sim.events.order()`; the
## director already applies auto-slow, this node only announces it.

## Jump button / row: the camera should centre on this floor and x cell.
signal problem_jump_requested(floor_index: int, x_cell: int)
## Pointer entered/left a panel of this UI (Hud forwards to pointer_over_ui_changed).
signal pointer_over_changed(over: bool)
## The player folded or unfolded the dock (not emitted for layout-forced collapse). Hud forwards it as dock_toggled.
signal dock_collapsed_changed(collapsed: bool)

const DOCK_W: float = 320.0
const MIN_TOUCH: float = 48.0
const LOG_SIZE: Vector2 = Vector2(640, 600)

var _sim: Simulation
var _theme_ref: Theme
var _dock: PanelContainer
var _icon: Button  ## Folded form of the dock: open-problem badge, expands the dock (opens the log if the layout forces it folded)
var _fold_btn: Button  ## Header chevron that folds the dock again
var _user_collapsed: bool = true  ## Folded by default on every platform; OR-ed with the layout's collapsed result
var _layout_collapsed: bool = false
var _last_rect: Rect2 = Rect2(8.0, 68.0, DOCK_W, LayoutMetrics.ATTENTION_H)
var _icon_side: float = MIN_TOUCH
var _open_rect: Rect2 = Rect2()  ## Overlay rect for a blocker-forced icon (empty: none).
var _overlay_open: bool = false  ## Dock shown at _open_rect over the blockers after an icon tap.
var _last_total: int = 0
var _unseen: bool = false  ## A problem arrived while folded: badge shows "!N" until the dock is opened
var _pulse: Tween
## Reduce motion: no pulse on a new problem (the "!N" badge text is the cue either way).
var reduce_motion: bool = false
var _badge: Label
var _rows: VBoxContainer
var _empty: Label
var _log_win: PanelContainer
var _log_rows: VBoxContainer
var _filter: OptionButton
var _banner: PanelContainer
var _banner_label: Label
var _toast_stack: Control  ## Hud toast VBox the banner joins (may be null: banner floats).


## Builds the widgets and binds to the simulation. `toast_stack` is the Hud's toast VBox.
func setup(sim: Simulation, theme: Theme, toast_stack: Control) -> void:
	_sim = sim
	_theme_ref = theme
	_toast_stack = toast_stack
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 40  # urgent feed rows stay above other windows
	_build_dock()
	_build_log()
	_build_banner()
	sim.problem_feed_changed.connect(refresh_feed)
	sim.minute_ticked.connect(func(_m: int) -> void: refresh_countdowns())
	sim.event_log.changed.connect(refresh_log)
	sim.events.event_started.connect(_on_event_started)
	sim.events.event_phase_changed.connect(func(_r: EventRecord, _a: int, _b: int) -> void: refresh_feed())
	sim.events.event_ended.connect(func(_r: EventRecord) -> void: refresh_feed())
	refresh_feed()
	refresh_log()


func _now() -> int:
	return int(_sim.clock.time_minutes())


func _build_dock() -> void:
	_dock = PanelContainer.new()
	_dock.theme = _theme_ref
	_dock.theme_type_variation = ThemeBuilder.HUD_DOCK
	_dock.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dock.offset_left = 8.0
	_dock.offset_right = 8.0 + DOCK_W
	_dock.offset_top = 68.0
	_dock.offset_bottom = 68.0 + LayoutMetrics.ATTENTION_H
	_dock.mouse_entered.connect(func() -> void: pointer_over_changed.emit(true))
	_dock.mouse_exited.connect(func() -> void: pointer_over_changed.emit(false))
	add_child(_dock)
	_icon = Button.new()
	_icon.visible = false
	_icon.theme = _theme_ref
	_icon.tooltip_text = tr("Attention")
	_icon.pressed.connect(_on_icon_pressed)
	_icon.mouse_entered.connect(func() -> void: pointer_over_changed.emit(true))
	_icon.mouse_exited.connect(func() -> void: pointer_over_changed.emit(false))
	add_child(_icon)
	var col := VBoxContainer.new()
	_dock.add_child(col)
	var sheen := ColorRect.new()  # 1 px top highlight: the same sheen as the report window and toast
	sheen.name = "Sheen"
	sheen.color = Color(ThemeTokens.BRASS_HI, ThemeTokens.SHEEN_ALPHA)
	sheen.custom_minimum_size.y = 1.0
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sheen)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.theme_type_variation = ThemeBuilder.HUD_PANEL_TITLE
	title.text = tr("Attention")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_badge = Label.new()
	_badge.theme_type_variation = ThemeBuilder.HUD_ROW_META
	head.add_child(_badge)
	var log_btn := Button.new()
	log_btn.text = tr("Log (E)")
	log_btn.pressed.connect(toggle_log)
	head.add_child(log_btn)
	_fold_btn = Button.new()
	_fold_btn.text = "<"  # chevron pointing at the left edge the dock folds toward
	_fold_btn.tooltip_text = tr("Fold Attention")
	_fold_btn.custom_minimum_size = Vector2(MIN_TOUCH, MIN_TOUCH)
	_fold_btn.pressed.connect(func() -> void: set_user_collapsed(true))
	head.add_child(_fold_btn)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	_empty = Label.new()
	_empty.theme_type_variation = ThemeBuilder.HUD_ROW_TEXT
	_empty.text = HudFormat.JEWEL_OK + " " + tr("All quiet")
	_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(_empty)


## Places the dock at `rect` (from LayoutMetrics.attention_rect) or, when `collapsed` (layout too tight) or the
## player has folded it, shows the icon at the rect's corner.
func set_dock_rect(rect: Rect2, collapsed: bool, open_rect: Rect2 = Rect2()) -> void:
	if _dock == null:
		return
	_last_rect = rect
	_layout_collapsed = collapsed
	_open_rect = open_rect
	if not collapsed:
		_overlay_open = false
	_apply_state()


## Minimum side of the folded icon (virtual px that render >= 48 screen px; Hud passes its touch size).
func set_icon_side(px: float) -> void:
	_icon_side = maxf(px, MIN_TOUCH)
	_apply_state()


## Folds (true) or unfolds (false) the dock. Default folded. Unfolding does not open the Events log.
func set_user_collapsed(on: bool) -> void:
	if on == _user_collapsed:
		return
	_user_collapsed = on
	if on:
		_overlay_open = false
	else:
		_unseen = false
	_apply_state()
	dock_collapsed_changed.emit(on)


## True when the player folded the dock (the default).
func is_user_collapsed() -> bool:
	return _user_collapsed


## True when only the icon shows (player fold or layout-forced).
func is_dock_folded() -> bool:
	return (_user_collapsed or _layout_collapsed) and not _overlay_open


## Fold-only hook for build mode: folds if open and never re-expands.
func fold() -> void:
	set_user_collapsed(true)


## The visible control that stands for the dock: the icon while folded, else the dock panel.
func attention_control() -> Control:
	return _icon if is_dock_folded() else _dock


## Text on the folded icon: open problem count, "!N" while a new one has not been seen.
func icon_text() -> String:
	return _icon.text if _icon != null else ""


func _apply_state() -> void:
	var folded: bool = is_dock_folded()
	_dock.visible = not folded
	_icon.visible = folded
	var rect: Rect2 = _open_rect if _overlay_open else _last_rect
	var target: Control = _dock
	if folded:
		target = _icon
		var side: float = maxf(_icon_side, MIN_TOUCH)
		rect = Rect2(_last_rect.position, Vector2(side, side))
		_icon.custom_minimum_size = rect.size
		_refresh_icon()
	target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	target.offset_left = rect.position.x
	target.offset_top = rect.position.y
	target.offset_right = rect.end.x
	target.offset_bottom = rect.end.y


func _on_icon_pressed() -> void:
	if _layout_collapsed and _open_rect.size.x >= LayoutMetrics.ATTENTION_MIN_W and _open_rect.size.y > 0.0:
		_overlay_open = true  # a blocker (not the screen) forced the fold: open over it, folding returns the icon
		_user_collapsed = false
		_unseen = false
		_apply_state()
		dock_collapsed_changed.emit(false)
	elif _layout_collapsed:  # no room even as an overlay: the icon keeps its old job of opening the log
		toggle_log()
	else:
		set_user_collapsed(false)


func _refresh_icon() -> void:
	var total: int = _last_total
	var t: String = str(total) if total > 0 else "0"
	_icon.text = ("!" + t) if _unseen else t
	_icon.tooltip_text = tr("Attention") + ": " + t


func _note_total(total: int) -> void:
	if total > _last_total and is_dock_folded():
		_unseen = true
		_pulse_icon()
	_last_total = total
	if _icon != null and _icon.visible:
		_refresh_icon()


func _pulse_icon() -> void:
	if reduce_motion or _icon == null or not _icon.is_inside_tree():
		return
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_icon.pivot_offset = _icon.size * 0.5
	_pulse = create_tween()
	_pulse.tween_property(_icon, "scale", Vector2(1.25, 1.25), 0.15)
	_pulse.tween_property(_icon, "scale", Vector2.ONE, 0.3)


func _build_log() -> void:
	_log_win = PanelContainer.new()
	_log_win.theme = _theme_ref
	_log_win.theme_type_variation = ThemeBuilder.HUD_WINDOW
	_log_win.visible = false
	_log_win.custom_minimum_size = LOG_SIZE
	_log_win.set_anchors_preset(Control.PRESET_CENTER)
	_log_win.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_log_win.grow_vertical = Control.GROW_DIRECTION_BOTH
	_log_win.mouse_entered.connect(func() -> void: pointer_over_changed.emit(true))
	_log_win.mouse_exited.connect(func() -> void: pointer_over_changed.emit(false))
	add_child(_log_win)
	var col := VBoxContainer.new()
	_log_win.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = tr("Events log")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_filter = OptionButton.new()
	_filter.add_item(tr("All"))
	_filter.set_item_metadata(0, "")
	for t: String in HudFormat.EVENT_TYPE_NAMES:
		_filter.add_item(tr(HudFormat.event_type_name(t)))
		_filter.set_item_metadata(_filter.item_count - 1, t)
	_filter.item_selected.connect(func(_i: int) -> void: refresh_log())
	head.add_child(_filter)
	var close := Button.new()
	close.text = tr("Close")
	close.pressed.connect(func() -> void: set_log_open(false))
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_log_rows = VBoxContainer.new()
	_log_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_log_rows)


func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.theme_type_variation = ThemeBuilder.HUD_TOAST_ALERT
	_banner.visible = false
	_banner.mouse_entered.connect(func() -> void: pointer_over_changed.emit(true))
	_banner.mouse_exited.connect(func() -> void: pointer_over_changed.emit(false))
	var bcol := VBoxContainer.new()
	_banner.add_child(bcol)
	_banner_label = Label.new()
	_banner_label.theme_type_variation = ThemeBuilder.HUD_ALERT_LABEL
	bcol.add_child(_banner_label)
	var ok := Button.new()
	ok.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	ok.text = tr("Dismiss")
	ok.pressed.connect(dismiss_banner)
	bcol.add_child(ok)
	if _toast_stack != null:
		_toast_stack.add_child(_banner)  # stacks with the tier banner and quarter toast
	else:
		add_child(_banner)


## True while the Events log window is open.
func is_log_open() -> bool:
	return _log_win != null and _log_win.visible


func toggle_log() -> void:
	set_log_open(not is_log_open())


func set_log_open(on: bool) -> void:
	if on:
		_fit_log_to_viewport()
	_log_win.visible = on
	if on:
		refresh_log()


## Size the log window never exceeds: LOG_SIZE shrunk to fit inside the viewport with a margin.
static func log_size_for(vp: Vector2) -> Vector2:
	return Vector2(minf(LOG_SIZE.x, maxf(vp.x - 16.0, 0.0)), minf(LOG_SIZE.y, maxf(vp.y - 16.0, 0.0)))


func _fit_log_to_viewport() -> void:
	var vp := Vector2(1280.0, 720.0)
	if is_inside_tree():
		vp = get_viewport().get_visible_rect().size
	_log_win.custom_minimum_size = log_size_for(vp)
	_log_win.size = _log_win.custom_minimum_size


## Hides the auto-slow banner.
func dismiss_banner() -> void:
	_banner.visible = false
	pointer_over_changed.emit(false)


## True while the auto-slow banner shows.
func is_banner_visible() -> bool:
	return _banner != null and _banner.visible


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE and is_log_open():
		set_log_open(false)  # Esc closes the log before the pause menu or tray see it
		get_viewport().set_input_as_handled()
		return
	if k != null and k.pressed and not k.echo and k.keycode == KEY_E and not k.ctrl_pressed \
			and not k.alt_pressed and not k.shift_pressed and not k.meta_pressed:
		toggle_log()
		get_viewport().set_input_as_handled()


## A press outside the open log window closes it (mouse or touch). Presses the HUD consumed never arrive.
func _unhandled_input(event: InputEvent) -> void:
	if not is_log_open():
		return
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pos = (event as InputEventScreenTouch).position
	else:
		return
	if not _log_win.get_global_rect().has_point(pos):
		set_log_open(false)


func _on_event_started(rec: EventRecord) -> void:
	if not rec.is_major or not _sim.events.config.auto_slow_on_event:
		return
	_banner_label.text = HudFormat.JEWEL_NO + " " + tr(HudFormat.event_banner(rec.type, _sim.speed(), _sim.config.default_speed))
	_banner.visible = true


## Rebuilds the feed rows from `sim.problem_feed.ranked()` and the active events' order buttons.
func refresh_feed() -> void:
	if _sim == null:
		return
	var now: int = _now()
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var ranked: Array[Dictionary] = ordered(_sim.problem_feed.ranked(now))
	for row: Dictionary in ranked:
		_rows.add_child(_make_row(row, now))
	_empty.visible = ranked.is_empty()
	_badge.text = HudFormat.feed_badge(_sim.problem_feed.urgent_count(now), ranked.size())
	_note_total(ranked.size())


## Re-renders the row text (countdown) in place each game minute. Rows are otherwise rebuilt only when the
## feed changes, so a deadline such as the outage end would read stale; buttons are kept so clicks are not lost.
func refresh_countdowns() -> void:
	if _sim == null or _rows == null:
		return
	var now: int = _now()
	for box: Node in _rows.get_children():
		if box.has_meta("feed_label"):
			var line: Label = box.get_meta("feed_label")
			var row: Dictionary = line.get_meta("feed_row")
			line.text = HudFormat.feed_row_body(row, now, _headline(row))


func _headline(row: Dictionary) -> String:
	var k: String = str(row["text_key"])
	if k.begins_with("event_"):
		return tr(HudFormat.event_type_name(k.substr(6)))
	return tr(k)


## Pure: icon id of a feed severity (1 info, 2 warning, 3 urgent).
static func severity_icon_id(severity: int) -> String:
	if severity >= 3:
		return "alert"
	return "warning" if severity == 2 else "info"


func _make_row(row: Dictionary, now: int) -> Control:
	var sev: int = int(row.get("severity", 1))
	var plate := PanelContainer.new()
	plate.theme_type_variation = ThemeBuilder.HUD_ROW
	plate.custom_minimum_size.x = DOCK_W - 40.0
	var box := VBoxContainer.new()
	plate.add_child(box)
	var tag := Label.new()  # shaped jewel plus the word: the shape and text carry the status, colour reinforces it
	tag.name = "Tag"
	tag.theme_type_variation = ThemeBuilder.HUD_ROW_META
	tag.text = HudFormat.severity_tag(sev)
	tag.add_theme_color_override("font_color", ThemeTokens.severity_color(sev))
	var tag_row := HBoxContainer.new()  # severity icon (shape) + the word; colour only reinforces
	tag_row.add_theme_constant_override("separation", 6)
	box.add_child(tag_row)
	var sev_tex := UiIcons.texture(severity_icon_id(sev), 24)
	if sev_tex != null:
		var sev_icon := TextureRect.new()
		sev_icon.name = "SeverityIcon"
		sev_icon.texture = sev_tex
		sev_icon.custom_minimum_size = Vector2(24, 24)
		sev_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sev_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sev_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_row.add_child(sev_icon)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag_row.add_child(tag)
	var line := Label.new()
	line.theme_type_variation = ThemeBuilder.HUD_ROW_TEXT
	line.text = HudFormat.feed_row_body(row, now, _headline(row))
	line.set_meta("feed_row", row)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = DOCK_W - 60.0
	box.add_child(line)
	plate.set_meta("feed_label", line)
	var btns := HBoxContainer.new()
	box.add_child(btns)
	var src: Dictionary = row["source"]
	var jump := Button.new()
	jump.theme_type_variation = ThemeBuilder.HUD_BUTTON
	jump.text = tr("Jump")
	jump.custom_minimum_size = Vector2(MIN_TOUCH, MIN_TOUCH)
	jump.pressed.connect(func() -> void: problem_jump_requested.emit(int(src["floor"]), int(src["x"])))
	btns.add_child(jump)
	if sev < ProblemFeed.URGENT:  # urgent cannot be snoozed
		var snooze := Button.new()
		snooze.theme_type_variation = ThemeBuilder.HUD_BUTTON
		snooze.text = tr("Snooze")
		snooze.custom_minimum_size = Vector2(MIN_TOUCH, MIN_TOUCH)
		var key: String = str(row["key"])
		snooze.pressed.connect(func() -> void: _sim.problem_feed.snooze(key, _now()))
		btns.add_child(snooze)
	var rec: EventRecord = null
	for r: EventRecord in _sim.events.active():  # the feed source uid is the target facility, so match by feed key
		if r.feed_key() == str(row["key"]):
			rec = r
	if rec != null and rec.is_active():
		for b: Button in make_order_buttons(rec):
			btns.add_child(b)
	return plate


## Rows most severe first (urgent, warning, info); a stable sort keeps the feed's own rank within a severity.
static func ordered(rows: Array[Dictionary]) -> Array[Dictionary]:
	var idx: Array[int] = []
	for i in rows.size():
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool:
		var sa: int = int(rows[a].get("severity", 1))
		var sb: int = int(rows[b].get("severity", 1))
		return sa > sb if sa != sb else a < b)
	var out: Array[Dictionary] = []
	for i: int in idx:
		out.append(rows[i])
	return out


## Order buttons for an active event record, with cost text and disabled state/tooltip when unaffordable
## or already ordered. Pressing one calls `sim.events.order(sim, rec.uid, id, now)`.
func make_order_buttons(rec: EventRecord) -> Array[Button]:
	var out: Array[Button] = []
	var defs: Array = HudFormat.EVENT_ORDERS.get(rec.type, [])
	for d: Dictionary in defs:
		var id: String = d["id"]
		var cost: int = _sim.events.config.ev_int(rec.type, d["cost_key"], 0) if d["cost_key"] != "" else 0
		var done: bool = false
		for o: Dictionary in rec.orders:
			if o["id"] == id:
				done = true
		var why: String = HudFormat.order_disabled_reason(cost, _sim.model.funds, done)
		var b := Button.new()
		b.text = tr(HudFormat.order_button_text(d["label"], cost))
		b.disabled = why != ""
		b.tooltip_text = tr(why)
		b.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
		b.custom_minimum_size = Vector2(MIN_TOUCH, MIN_TOUCH)
		var uid: int = rec.uid
		b.pressed.connect(func() -> void:
			_sim.events.order(_sim, uid, id, _now())
			refresh_feed())
		out.append(b)
	return out


## Rebuilds the Events log rows (newest first) honouring the type filter.
func refresh_log() -> void:
	if _sim == null or _log_rows == null:
		return
	for c: Node in _log_rows.get_children():
		_log_rows.remove_child(c)
		c.queue_free()
	var type: String = str(_filter.get_item_metadata(_filter.selected)) if _filter.selected >= 0 else ""
	var rows: Array[Dictionary] = _sim.event_log.rows(type)
	rows.reverse()
	for r: Dictionary in rows:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text = HudFormat.log_row_text(r, HudFormat.quarter_of_minute(int(r["started_min"]), _sim.config.days_per_quarter))
		h.add_child(l)
		var j := Button.new()
		j.text = tr("Jump")
		j.custom_minimum_size.y = MIN_TOUCH
		var fl: int = int(r["floor"])
		j.pressed.connect(func() -> void: problem_jump_requested.emit(fl, 0))
		h.add_child(j)
		_log_rows.add_child(h)
