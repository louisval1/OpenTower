class_name EventsUi
extends Control
## M6 UI (spec m6 section 10, B1): left problem-feed dock, order buttons for active events, Events log
## window (key E) and the auto-slow banner. Display only: orders go through `sim.events.order()`; the
## director already applies auto-slow, this node only announces it.

## Jump button / row: the camera should centre on this floor and x cell.
signal problem_jump_requested(floor_index: int, x_cell: int)
## Pointer entered/left a panel of this UI (Hud forwards to pointer_over_ui_changed).
signal pointer_over_changed(over: bool)

const DOCK_W: float = 320.0
const LOG_SIZE: Vector2 = Vector2(640, 600)

var _sim: Simulation
var _theme_ref: Theme
var _dock: PanelContainer
var _icon: Button  ## 48 px collapsed form of the dock (opens the log)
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
	_dock.theme_type_variation = ThemeBuilder.HUD_WINDOW
	_dock.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dock.offset_left = 8.0
	_dock.offset_right = 8.0 + DOCK_W
	_dock.offset_top = 68.0
	_dock.offset_bottom = 68.0 + 190.0
	_dock.mouse_entered.connect(func() -> void: pointer_over_changed.emit(true))
	_dock.mouse_exited.connect(func() -> void: pointer_over_changed.emit(false))
	add_child(_dock)
	_icon = Button.new()
	_icon.visible = false
	_icon.theme = _theme_ref
	_icon.tooltip_text = tr("Attention")
	_icon.pressed.connect(toggle_log)
	_icon.mouse_entered.connect(func() -> void: pointer_over_changed.emit(true))
	_icon.mouse_exited.connect(func() -> void: pointer_over_changed.emit(false))
	add_child(_icon)
	var col := VBoxContainer.new()
	_dock.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = tr("Attention")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_badge = Label.new()
	head.add_child(_badge)
	var log_btn := Button.new()
	log_btn.text = tr("Log (E)")
	log_btn.pressed.connect(toggle_log)
	head.add_child(log_btn)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_empty = Label.new()
	_empty.text = tr("All quiet")
	col.add_child(_empty)


## Places the dock at `rect` (from LayoutMetrics.attention_rect) or, when `collapsed`, shows the icon there.
func set_dock_rect(rect: Rect2, collapsed: bool) -> void:
	if _dock == null:
		return
	_dock.visible = not collapsed
	_icon.visible = collapsed
	var target: Control = _icon if collapsed else _dock
	target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	target.offset_left = rect.position.x
	target.offset_top = rect.position.y
	target.offset_right = rect.end.x
	target.offset_bottom = rect.end.y
	if collapsed:
		_icon.text = _badge.text if _badge.text != "" else "!"
		_icon.custom_minimum_size = rect.size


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
	_banner.theme_type_variation = ThemeBuilder.HUD_TOAST
	_banner.visible = false
	_banner.mouse_entered.connect(func() -> void: pointer_over_changed.emit(true))
	_banner.mouse_exited.connect(func() -> void: pointer_over_changed.emit(false))
	var bcol := VBoxContainer.new()
	_banner.add_child(bcol)
	_banner_label = Label.new()
	_banner_label.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD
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
	_log_win.visible = on
	if on:
		refresh_log()


## Hides the auto-slow banner.
func dismiss_banner() -> void:
	_banner.visible = false
	pointer_over_changed.emit(false)


## True while the auto-slow banner shows.
func is_banner_visible() -> bool:
	return _banner != null and _banner.visible


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_E and not k.ctrl_pressed \
			and not k.alt_pressed and not k.shift_pressed and not k.meta_pressed:
		toggle_log()
		get_viewport().set_input_as_handled()


func _on_event_started(rec: EventRecord) -> void:
	if not rec.is_major or not _sim.events.config.auto_slow_on_event:
		return
	_banner_label.text = tr(HudFormat.event_banner(rec.type, _sim.speed()))
	_banner.visible = true


## Rebuilds the feed rows from `sim.problem_feed.ranked()` and the active events' order buttons.
func refresh_feed() -> void:
	if _sim == null:
		return
	var now: int = _now()
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var ranked: Array[Dictionary] = _sim.problem_feed.ranked(now)
	for row: Dictionary in ranked:
		_rows.add_child(_make_row(row, now))
	_empty.visible = ranked.is_empty()
	_badge.text = HudFormat.feed_badge(_sim.problem_feed.urgent_count(now), ranked.size())
	if _icon != null and _icon.visible:
		_icon.text = _badge.text if _badge.text != "" else "!"


## Re-renders the row text (countdown) in place each game minute. Rows are otherwise rebuilt only when the
## feed changes, so a deadline such as the outage end would read stale; buttons are kept so clicks are not lost.
func refresh_countdowns() -> void:
	if _sim == null or _rows == null:
		return
	var now: int = _now()
	for box: Node in _rows.get_children():
		var line: Label = box.get_child(0) as Label if box.get_child_count() > 0 else null
		if line != null and line.has_meta("feed_row"):
			var row: Dictionary = line.get_meta("feed_row")
			line.text = HudFormat.feed_row_text(row, now, _headline(row))


func _headline(row: Dictionary) -> String:
	var k: String = str(row["text_key"])
	if k.begins_with("event_"):
		return tr(HudFormat.event_type_name(k.substr(6)))
	return tr(k)


func _make_row(row: Dictionary, now: int) -> Control:
	var box := VBoxContainer.new()
	var line := Label.new()
	line.text = HudFormat.feed_row_text(row, now, _headline(row))
	line.set_meta("feed_row", row)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = DOCK_W - 24.0
	box.add_child(line)
	var btns := HBoxContainer.new()
	box.add_child(btns)
	var src: Dictionary = row["source"]
	var jump := Button.new()
	jump.text = tr("Jump")
	jump.pressed.connect(func() -> void: problem_jump_requested.emit(int(src["floor"]), int(src["x"])))
	btns.add_child(jump)
	if int(row["severity"]) < ProblemFeed.URGENT:  # urgent cannot be snoozed
		var snooze := Button.new()
		snooze.text = tr("Snooze")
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
	return box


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
		var fl: int = int(r["floor"])
		j.pressed.connect(func() -> void: problem_jump_requested.emit(fl, 0))
		h.add_child(j)
		_log_rows.add_child(h)
