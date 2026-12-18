class_name LiftEditor
extends PanelContainer
## Right-dock editor for one lift shaft: cars, departure wait, stop floors, mode per time block and a
## live readout (spec design/quick-specs/m3-lifts.md, FL1/FL3). Display and requests only: every edit
## goes through the TowerModel set_shaft_* setters and their Result message is shown on failure.

## Fraction of car capacity assumed filled in the FL3 design aid (spec default; never used by the sim).
const FILL: float = 0.7
## Message colours on the charcoal window (4.5:1 or better); the glyph prefix means colour is never the only cue.
const MSG_OK := ThemeTokens.TEXT_ON_CHARCOAL
const MSG_BAD := ThemeTokens.MSG_BAD_ON_CHARCOAL
const TOUCH_MIN := 48.0

var _model: TowerModel
var _sim: Simulation
var _uid: int = -1
var _syncing: bool = false

var _title: Label
var _cars: SpinBox
var _car_hint: Label
var _depart: SpinBox
var _stops_grid: GridContainer
var _stops_label: Label
var _stop_boxes: Dictionary = {}  ## floor -> CheckBox
var _mode_box: VBoxContainer
var _mode_menus: Dictionary = {}  ## block id -> OptionButton
var _readout: Label
var _message: Label
var _depart_label: Label  ## Touch mode: the depart tooltip text, visible (no hover on touch)
var _close: Button
var _touch: bool = false

const TOUCH_MIN_HEIGHT := 48.0
var _touch_h: float = TOUCH_MIN_HEIGHT


## Builds the controls and binds them to the model (and the sim for the live readout; may be null).
func setup(model: TowerModel, sim: Simulation) -> void:
	_model = model
	_sim = sim
	visible = false
	set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	offset_left = -300.0  # explicit width: a zero-width right-anchored rect grew off screen to the left
	offset_right = 0.0
	offset_top = 68.0  # below the top bar
	offset_bottom = -235.0  # above the build bar (cards are 112 px tall)
	custom_minimum_size = Vector2(300, 0)
	theme_type_variation = ThemeBuilder.HUD_WINDOW  # opaque charcoal and brass; the theme comes from the Hud
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)
	_title = Label.new()
	_title.theme_type_variation = ThemeBuilder.VARIATION_TITLE
	col.add_child(_title)
	col.add_child(_heading("Cars"))
	_cars = SpinBox.new()
	_cars.step = 1.0
	_cars.value_changed.connect(_on_cars)
	col.add_child(_cars)
	_car_hint = Label.new()
	_car_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_car_hint)
	col.add_child(_heading("Departure wait"))
	_depart = SpinBox.new()
	_depart.min_value = 0.0
	_depart.max_value = float(TowerModel.SHAFT_DEPART_MAX_S)  # re-scaled to screen seconds by _refresh()
	_depart.step = float(TowerModel.SHAFT_DEPART_STEP_S)
	_depart.suffix = "s"
	_depart.value_changed.connect(_on_depart)
	col.add_child(_depart)
	_depart_label = Label.new()
	_depart_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_depart_label.visible = false
	col.add_child(_depart_label)
	col.add_child(_heading("Stops"))
	_stops_label = Label.new()
	_stops_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_stops_label)
	_stops_grid = GridContainer.new()
	_stops_grid.columns = 4
	col.add_child(_stops_grid)
	col.add_child(_heading("Mode by time of day"))
	_mode_box = VBoxContainer.new()
	col.add_child(_mode_box)
	col.add_child(_heading("Live"))
	_readout = Label.new()
	_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_readout)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_message)
	var close := Button.new()
	close.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	close.text = tr("Close")
	close.pressed.connect(show_shaft.bind(-1))
	col.add_child(close)
	_close = close
	model.changed.connect(_refresh)
	if sim != null:
		sim.minute_ticked.connect(func(_m: int) -> void: _refresh_readout())


## Style hook: touch mode gives every control a 48 px minimum height and shows the depart text as a label.
func set_touch_mode(on: bool) -> void:
	_touch = on
	_apply_touch()


## Sets the touch minimum height (virtual px) so controls render at least 48 px on screen.
func set_target_px(px: float) -> void:
	_touch_h = px
	_apply_touch()


func _apply_touch() -> void:
	var h := maxf(_touch_h if _touch else 0.0, TOUCH_MIN)  # 48 px floor on every input, touch or not
	var ctrls: Array = [_cars, _depart, _close]
	ctrls.append_array(_stop_boxes.values())
	ctrls.append_array(_mode_menus.values())
	for c in ctrls:
		if c != null:
			(c as Control).custom_minimum_size.y = h
	if _depart_label != null:
		_depart_label.visible = _touch
		_depart_label.text = _depart.tooltip_text


## Shows the editor for a shaft uid; -1 (or a uid that is not a shaft) hides it.
func show_shaft(uid: int) -> void:
	if uid >= 0 and _model != null and _model.shaft(uid) != null:
		_uid = uid
		_message.text = ""
		_rebuild()
		visible = true
	else:
		_uid = -1
		visible = false


## Shaft uid being edited, or -1 when hidden.
func shaft_uid() -> int:
	return _uid


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = tr(text).to_upper()
	l.theme_type_variation = ThemeBuilder.HUD_HEADING
	return l


func _fs() -> FacilitySim:
	var p: TowerModel.Placement = _model.shaft(_uid)
	return FacilitySim.from_def(_model.catalog.get_def(p.def_id))


## Rebuilds the stop and mode rows (the shaft may have another height or block list), then refreshes.
func _rebuild() -> void:
	var p: TowerModel.Placement = _model.shaft(_uid)
	_syncing = true
	for c in _stops_grid.get_children():
		c.queue_free()
	_stop_boxes.clear()
	var lo: int = p.cell.y
	var hi: int = lo + p.floors_tall - 1
	for f: int in range(hi, lo - 1, -1):
		var cb := CheckBox.new()
		cb.text = EndgameUi.stop_label(f, _model.garden_base_at(f) != null, _is_transit_stop(f))
		cb.disabled = f == lo or f == hi  # end stops are always served
		cb.custom_minimum_size.y = maxf(_touch_h if _touch else 0.0, TOUCH_MIN)
		cb.toggled.connect(_on_stop_toggled)
		_stops_grid.add_child(cb)
		_stop_boxes[f] = cb
	for c in _mode_box.get_children():
		c.queue_free()
	_mode_menus.clear()
	if _sim != null:
		for b: LiftConfig.Block in _sim.lifts.cfg.blocks:
			var row := HBoxContainer.new()
			var l := Label.new()
			l.text = tr(HudFormat.block_label(b.id))
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			var ob := OptionButton.new()
			for m: String in LiftConfig.MODES:
				ob.add_item(tr(HudFormat.mode_label(m)))
			ob.item_selected.connect(_on_mode.bind(b.id))
			row.add_child(ob)
			_mode_box.add_child(row)
			_mode_menus[b.id] = ob
	_syncing = false
	_apply_touch()
	_refresh()


func _refresh() -> void:
	if _uid < 0:
		return
	var p: TowerModel.Placement = _model.shaft(_uid)
	if p == null:
		show_shaft(-1)
		return
	var fs: FacilitySim = _fs()
	var cfg: Dictionary = p.config
	var lo: int = p.cell.y
	var hi: int = lo + p.floors_tall - 1
	_syncing = true
	_title.text = tr("Lift, floors %d-%d") % [lo, hi]
	_cars.min_value = float(fs.cars_min)
	_cars.max_value = float(fs.cars_max)
	_cars.set_value_no_signal(float(cfg.get("cars", 1)))
	_car_hint.text = tr("Each added car costs %s; removing refunds %s.") % [
			HudFormat.money(fs.car_cost), HudFormat.money(floori(fs.car_cost * _model.catalog.refund_ratio))]
	var g: float = _screen_g()
	if _model.depart_pace_g > 0.0:  # pace active: screen seconds, 0.1 s steps, min = board one rider + 1 tick
		_depart.min_value = _model.depart_pace_min_screen_s()
		_depart.max_value = TowerModel.DEPART_PACE_MAX_SCREEN_S
		_depart.step = TowerModel.DEPART_PACE_STEP_S
	else:  # legacy: the shaft stores game s; the editor shows game s / g
		_depart.min_value = 0.0
		_depart.max_value = float(TowerModel.SHAFT_DEPART_MAX_S) / g
		_depart.step = float(TowerModel.SHAFT_DEPART_STEP_S) / g
	_depart.set_value_no_signal(float(cfg.get("depart_wait_s", 0)) / g)
	_depart.tooltip_text = HudFormat.depart_text(float(cfg.get("depart_wait_s", 0)) / g)
	var stops: Array[int] = _stops(cfg)
	for f: int in _stop_boxes:
		(_stop_boxes[f] as CheckBox).set_pressed_no_signal(stops.has(f))
	_stops_label.text = HudFormat.stop_summary(stops, lo, hi) + "\n" + tr(EndgameUi.shaft_extent_text(lo, hi))
	var modes: Dictionary = cfg.get("modes", {}) as Dictionary
	for id: String in _mode_menus:
		var cur: String = str(modes.get(id, _default_mode(id)))
		(_mode_menus[id] as OptionButton).select(maxi(0, LiftConfig.MODES.find(cur)))
	_syncing = false
	if _depart_label != null:
		_depart_label.text = _depart.tooltip_text
	_refresh_readout()


## True when floor `f` is the top floor of a placed Transit Hub (a basement transit stop, spec m7 3.1).
func _is_transit_stop(f: int) -> bool:
	for pl: TowerModel.Placement in _model.placements_cached():
		var d: FacilityDef = _model.catalog.get_def(pl.def_id)
		if d != null and bool(d.sim.get("hub", false)) and pl.cell.y + pl.floors_tall - 1 == f:
			return true
	return false


func _stops(cfg: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for f: Variant in cfg.get("stops", []):
		out.append(int(f))
	return out


func _default_mode(block_id: String) -> String:
	for b: LiftConfig.Block in _sim.lifts.cfg.blocks:
		if b.id == block_id:
			return b.mode
	return LiftConfig.MODE_NORMAL


## Average wait now (last-hour boardings at this shaft's stops) plus the FL1/FL3 design aid.
func _refresh_readout() -> void:
	var p: TowerModel.Placement = _model.shaft(_uid) if _uid >= 0 else null
	if p == null:
		return
	var cfg: Dictionary = p.config
	var stops: Array[int] = _stops(cfg)
	var cars: int = int(cfg.get("cars", 1))
	var lines := PackedStringArray()
	if _sim != null and _sim.lifts.shaft(_uid) != null:
		var lc: LiftConfig = _sim.lifts.cfg
		var minute: int = int(_sim.clock.time_minutes())
		var sum_steps: int = 0
		var count: int = 0
		for f: int in stops:
			var v: Vector2i = _sim.lifts.shaft(_uid).window_stats(f, minute)
			sum_steps += v.x
			count += v.y
		var g: float = _screen_g()  # readout lines are screen seconds (game s / G)
		var avg: float = -1.0 if count == 0 else float(sum_steps * lc.step_seconds) / float(count) / g
		lines.append(tr("Average wait now: %s") % HudFormat.wait_text(avg))
		var rt_game: float = HudFormat.round_trip_s(p.floors_tall - 1, stops.size(), lc.floor_s(), lc.door_s(),
				float(cfg.get("depart_wait_s", 0)))
		var rt: float = rt_game / g
		lines.append(tr("Estimated round trip: %s") % HudFormat.wait_text(rt))
		lines.append(tr("Estimated wait at a stop: %s") % HudFormat.wait_text(HudFormat.est_wait_s(rt, cars)))
		lines.append(tr("Capacity (design aid): %.1f people per minute") % HudFormat.throughput_per_min(
				cars, lc.car_capacity, FILL, rt_game))  # per game minute
	_readout.text = "\n".join(lines)


## Game seconds per screen second at the default speed (1 without a sim or pace data).
func _screen_g() -> float:
	if _sim == null or _sim.config == null or not _sim.config.pace_active or _sim.config.pace_g <= 0.0:
		return 1.0
	return _sim.config.pace_g


func _say(r: TowerModel.Result, ok_text: String = "") -> void:
	_message.add_theme_color_override("font_color", MSG_OK if r == TowerModel.Result.OK else MSG_BAD)
	_message.text = (HudFormat.JEWEL_OK + " " + ok_text if ok_text != "" else "") if r == TowerModel.Result.OK \
			else (HudFormat.JEWEL_NO + " " + tr(TowerModel.result_text(r)))


func _on_cars(value: float) -> void:
	if _syncing or _uid < 0:
		return
	var old: int = int(_model.shaft_config(_uid).get("cars", 1))
	var r: TowerModel.Result = _model.set_shaft_cars(_uid, int(value))
	_say(r, tr(HudFormat.car_change_text(int(value) - old, _fs().car_cost, _model.catalog.refund_ratio)))
	if r != TowerModel.Result.OK:
		_refresh()  # snap the spinner back


func _on_depart(value: float) -> void:
	if _syncing or _uid < 0:
		return
	if _model.depart_pace_g > 0.0:
		var rs: TowerModel.Result = _model.set_shaft_depart_wait_screen(_uid,
				roundf(value / TowerModel.DEPART_PACE_STEP_S) * TowerModel.DEPART_PACE_STEP_S)
		_say(rs)
		if rs != TowerModel.Result.OK:
			_refresh()
		return
	var step: int = TowerModel.SHAFT_DEPART_STEP_S  # the spinner is in screen s; the shaft stores game s in model steps
	var game_s: int = clampi(roundi(value * _screen_g() / float(step)) * step, 0, TowerModel.SHAFT_DEPART_MAX_S)
	var r: TowerModel.Result = _model.set_shaft_depart_wait(_uid, game_s)
	_say(r)
	if r != TowerModel.Result.OK:
		_refresh()


func _on_stop_toggled(_on: bool) -> void:
	if _syncing or _uid < 0:
		return
	var stops: Array[int] = []
	for f: int in _stop_boxes:
		if (_stop_boxes[f] as CheckBox).button_pressed:
			stops.append(f)
	var r: TowerModel.Result = _model.set_shaft_stops(_uid, stops)
	_say(r)
	if r != TowerModel.Result.OK:
		_refresh()


func _on_mode(index: int, block_id: String) -> void:
	if _syncing or _uid < 0:
		return
	var r: TowerModel.Result = _model.set_shaft_mode(_uid, block_id, LiftConfig.MODES[index])
	_say(r)
	if r != TowerModel.Result.OK:
		_refresh()
