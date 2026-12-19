class_name Hud
extends CanvasLayer
## Top bar (funds, population, Prestige tier) and bottom build bar (tabs, items, tools).
## Built in code; never mutates the model. See design/GDD.md section 11.

## Emitted when a build item button is pressed.
signal item_chosen(def_id: String)
## Emitted when a tool button is pressed (a BuildController.Tool value).
signal tool_chosen(tool: int)
## Emitted when the Undo button is pressed.
signal undo_pressed
## A Lines utility chip (Power / Water) was pressed.
signal lines_utility_chosen(utility: String)
## Emitted when the pointer enters or leaves either bar.
signal pointer_over_ui_changed(over: bool)
## Emitted when the Lift overlay toggle (button or L key) changes.
signal lift_overlay_toggled(on: bool)
## Emitted when the Tower report window opens or closes (button or T key).
signal tower_report_toggled(on: bool)
## Emitted when the Finance report window opens or closes (button or F key).
signal finance_report_toggled(on: bool)
## Emitted when a build-bar tab is chosen by the player (button press), with the catalog tab id.
signal tab_chosen(tab_id: String)
## Emitted when the top bar menu button is pressed; main.gd opens the pause menu.
signal menu_requested
## Emitted when the sim speed changes (button, hotkey or auto-pause); 0 is paused.
signal speed_changed(speed: int)
## Emitted when the sim enters (true) or leaves (false) pause.
signal pause_toggled(on: bool)
## Emitted via notify_placement_committed() when a placement was built.
signal placement_committed(def_id: String, cell: Vector2i, floor: int)
## Emitted via notify_placement_rejected() when a placement attempt failed; reason is player text.
signal placement_rejected(def_id: String, reason: String)
## Emitted by inspect_placement() when a facility is selected (uid) or the selection is cleared (-1).
signal facility_selected(placement_uid: int)
## Emitted when a window closes; window_id is the target id, e.g. `hud.window.tower_report`.
signal window_closed(window_id: StringName)
## Emitted via notify_dock_toggled() when a dock collapses or expands; side is &"left" or &"right".
signal dock_toggled(side: StringName, collapsed: bool)
## Emitted when the visible world rect (camera view) changes; rect is in world pixels.
signal camera_moved(rect: Rect2)
## Emitted when the Help button or F1 is used and the input filter allows it.
signal help_requested
## Floor ruler jump request (floor); main.gd routes it to CameraRig.jump_to_floor.
signal floor_jump_requested(floor: int)
## Minimap pan request (world point); main.gd routes it to CameraRig.pan_to_world.
signal minimap_pan_requested(world_pos: Vector2)

## Touch Confirm bar buttons (routed to BuildController by Main).
signal confirm_pressed
signal cancel_pressed
## Floating Zoom +/- buttons: +1 in, -1 out.
signal zoom_pressed(step: int)
## Hand toggle: one finger pans even with a paint tool armed.
signal hand_toggled(on: bool)
## Quick build toggle: build on release without Confirm (touch only).
signal quick_build_toggled(on: bool)
## A top-bar number was tapped, clicked or long-pressed. which is &"funds", &"population", &"clock" or &"tier".
signal hud_numbers_inspected(which: StringName)
## A person was selected (people view calls notify_person_selected). tint is StressModel.Tint (0 calm, 1 uneasy, 2 angry).
signal person_selected(uid: int, tint: int)
## The facility panel closed (or switched facility) after being visible visible_s real seconds.
signal facility_panel_viewed(uid: int, def_id: String, visible_s: float)
## The Tower report section header was tapped. tab_id is &"population" or &"requirements".
signal tower_report_tab(tab_id: StringName)
## A requirement row in the Tower report was tapped. row_id is the prestige requirement row id.
signal requirement_row_inspected(row_id: StringName)
## The tutorial's Continue control was pressed (notify_continue_pressed; the coach panel has no such control yet).
signal continue_pressed
## Shortage Report Show button: Main enters the utility view for `utility` and pans to its first down room.
signal show_in_utility_view(utility: String)

const COST_OK := Color("#E9E1D3")
const COST_SHORT := Color("#D9534F")
## Short-of-funds text on the dark card (lighter than COST_SHORT so it reads at 4.5:1).
const COST_SHORT_ON_DARK := Color("#FF8C86")
const SELECT := Color("#F2B33D")
## Gap between the three top bar zones and inside a zone (design/ui/topbar-buildbar-redesign.md 2.2).
const TOP_ZONE_GAP := 10
const TOP_INNER_GAP := 6
const ICON_DIR := "res://assets/ui/icons/"
const GLOSSY_ICON_DIR := "res://assets/sprites/glossy/ui/"
## Facility id -> Glossy build-button name (ui_btn_build_<name>_<state>_64.png). Ids not listed
## (or whose file is missing) fall back to the old Codex icons in ICON_DIR.
const GLOSSY_NAMES := {
	"floor": "emptyfloor", "snack_bar": "snackbar", "lobby": "lobby", "office": "office",
	"apartment": "apartment", "stairs": "stairs", "lift": "lift",
	"hotel_single": "hotel_single", "hotel_double": "hotel_double", "hotel_penthouse": "penthouse",
	"cleaning_crew": "cleaning", "security_post": "security", "service_lift": "servicelift",
	"sky_lobby": "sky_lobby", "express_lift": "express_lift", "escalator": "escalator", "bistro": "bistro",
	"boutique": "boutique", "event_hall": "event_hall", "cinema": "cinema", "clinic": "clinic",
	"recycling_plant": "recycling_plant", "car_park": "car_park",
	"plant_room": "plant_room", "penthouse_critic": "critic", "transit_hub": "transithub", "sky_garden": "skygarden",
	"condo": "condo",  ## art may be missing: _item_icon falls back to the old icon
}
const ITEM_ICON_PX := 64
const TRAY_MIN_W := 360.0  ## Narrowest tray shelf (few cards).
const CARD_SIZE := Vector2(BuildCard.CARD_W, BuildCard.CARD_H)
const HINT_TEXT := "Click place   Right-click cancel   Shift+1-9 tabs   Alt+1-9 cards"
const HINT_TEXT_TOUCH := "Tap place | Drag paint | Two fingers pan and zoom | Hold inspect"
## Status colours readable on the cream report paper (the bright set above is for dark plates).
const PAPER_STATUS_COLORS := {"green": "#2A7448", "amber": "#8A6100", "red": "#B03A36"}
const TOOL_ICON_PX := 24
const SPEED_ICON_PX := 20
const CARD_WIDTH := 320.0
const TOOL_RAIL_W := 60.0

var _theme: Theme
var _touch: bool = false
var _cluster: TouchCluster
var _bottom_bar: PanelContainer
var _brand: Label
var _item_scroll: ScrollContainer
var _tray: BuildTray  ## Sliding card tray above the strip (`_bottom_bar` is the strip: tabs only).
var _active_tab_id: String = ""
var _placing_tag: Button  ## Touch: 'Placing: X' tag on the strip while the tray is closed and a card is armed.
var _tap_start: Vector2 = Vector2.ZERO  ## World press position, to tell a tap from a drag (tray dismiss).
var _tap_down: bool = false
const TAP_SLOP := 10.0  ## Px a press may move and still count as a tap.
## Reduce motion setting (wired by Main from SettingsStore "reduce_motion"): the tray changes state instantly.
var reduce_motion: bool = false:
	set(v):
		reduce_motion = v
		if _tray != null:
			_tray.reduce_motion = v
## Left-handed setting (SettingsStore "left_handed", wired by Main): mirrors the floating cluster to the bottom-left.
var left_handed: bool = false:
	set(v):
		left_handed = v
		_layout_touch()
var _tier_plate: Control
var _model: TowerModel
var _catalog: FacilityCatalog
var _tab: String = ""
var _active_item: String = ""
var _focus_floor: int = 0  ## floor in focus (hover or camera); `below` cards show only when < 0 (spec m7 11 B1)
var _last_cam_floor: int = 0
var _endgame_card: EndgameCard  ## Transit Hub / Sky Garden info card
var _active_tool: int = BuildController.Tool.INSPECT
var _utility_view: bool = false
var _over_count: int = 0

var _funds_label: Label
var _pop_label: Label
var _tier_label: Label
var _status: Label
var _hint_label: Label
var _touch_px: float = TouchCluster.MIN_TARGET  ## Virtual min size giving >= 48 screen px.
var _tab_row: HBoxContainer
var _item_row: HBoxContainer
var _undo_button: Button
var _tool_buttons: Dictionary = {}
var _lines_chips: Control  ## Power / Water chip row, shown while the Lines tool is armed.
var _lines_chip_buttons: Dictionary = {}
var _item_buttons: Dictionary = {}
var _status_base: String = ""  ## Last set_status text; the footer shows it unless a card is hovered.
var _hover_def: FacilityDef
var _preview_label: Label
var _tab_buttons: Dictionary = {}
var _tab_digits: Dictionary = {}  ## tab id -> hotkey digit, restored when touch mode ends
var _top_row: HBoxContainer
var _top_row2: HBoxContainer  ## Second top-bar row, shown only in the compact (phone) bar: lift, report and finance buttons.
var _top_bar: Control
var _zone_left: HBoxContainer  ## Top bar zones: menu, brand, help
var _zone_centre: HBoxContainer  ## date, speeds, lift overlay
var _pad_l: Control  ## Centre-zone spacers that keep the speed-button cluster (not the whole zone) on the midline
var _pad_r: Control
var _zone_right: HBoxContainer  ## funds, population, tier, reports
var _menu_button: Button
var _tier_short: bool = false  ## Tier plate shows only the numeral (narrow bar)
var _date_short: bool = false  ## Date shows "Day N  HH:MM" only (narrow bar)
var _row2_home: Dictionary = {}  ## Button -> [parent zone, index], captured when it moves to the second row.
var _sim: Simulation
var _ruler: FloorRuler
var _minimap: Minimap
var _clock_label: Label
var _quarter_label: Label
var _speed_buttons: Dictionary = {}  ## speed (int) -> Button
var _last_run_speed: int = 4  ## Last non-zero speed seen; the compact cycle button shows it while paused.
var _speeds_folded: bool = false  ## True while the speed row is folded into pause + the cycle button (compact bar, or squeeze step 5).
var _speed_cycle: Button  ## Compact bar only: one button that steps through the running speeds (replaces the speed row).
var _speed_before_pause: int = 4
var _sim_dirty: bool = false
var _toast: PanelContainer
var _toast_label: Label
var _lift_editor: LiftEditor
var _lift_button: Button
var _legend: PanelContainer
var _legend_row: HBoxContainer
var _editor_over: bool = false
var _tier_bar: ProgressBar
var _report_button: Button
var _report: PanelContainer
var _report_label: RichTextLabel
var _touch_mode_applied: bool = false  ## False until set_touch_mode ran once.
var _report_last_bbcode: String = ""  ## Last BBCode assigned to _report_label (skip identical re-assigns).
var _report_text_assigns: int = 0  ## Count of real _report_label.text assignments (test hook).
var _report_tab: String = "overview"  ## Tower report tab: "overview" or "shortages".
var _report_tab_buttons: Dictionary = {}  ## tab id -> toggle Button
var _shortage_scroll: ScrollContainer
var _shortage_box: VBoxContainer
var _shortage_last_sig: String = ""  ## Signature of the rows last built (skip identical rebuilds).
var _shortage_builds: int = 0  ## Count of real Shortages rebuilds (test hook).
var _banner: PanelContainer
var _banner_label: Label
var _toast_stack: VBoxContainer
var _fin_button: Button
var _fin: PanelContainer
var _fin_heading: Label
var _fin_table: RichTextLabel
var _fin_todate: Label
var _fin_graph: FinanceGraph
var _fin_staff: RichTextLabel  ## Staff ledger view under the table (view only, from Settlement.staff_split).
var _fin_prev: Button
var _fin_next: Button
var _fin_index: int = -1  ## Selected closed-quarter index; -1 follows the latest.
var _title_label: Label
var _help_button: Button
var _rail: PanelContainer
var _funds_plate: Control
var _pop_plate: Control
var _brand_squeezed: bool = false  ## Title hidden by _squeeze_top_row
var _compact: bool = false  ## Compact top bar (LayoutMetrics.is_compact)
var _speed_box: HBoxContainer
var _input_filter: Callable = Callable()
var _ev_card_state := Vector2i(-1, -1)  ## Evidence only: (funds, tier) the cards show instead of the model's.
var _popup: CardDetailPopup  ## Card detail popup (hover, long-press, right-click, (i) button).
var _extra_targets: Dictionary = {}  ## id (StringName) -> Control, set by register_target()
var _last_speed: int = -1
var _last_camera_rect: Rect2 = Rect2()
var _shaft_editor_hooked: bool = false
const STATUS_COLORS := {"green": "#7DB35A", "amber": "#E3C13B", "red": "#D9534F"}

const WAIT_COLORS: Array[Color] = [Color("#9C9A94"), Color("#7DB35A"), Color("#E3C13B"), Color("#E8862E"),
		Color("#D9534F")]  ## grey, green, yellow, orange, red (ui-visual-direction 7.3)


## Builds the bars and binds them to the model.
func setup(model: TowerModel, catalog: FacilityCatalog) -> void:
	_model = model
	_catalog = catalog
	_theme = ThemeBuilder.build_hud()
	ShortageStrings.install()  # feed.shortage.<need> lines
	UtilityTagStrings.install()  # utility room tags and inspector rows
	_build_top_bar()
	_build_bottom_bar()
	_build_lift_overlay_ui()
	_build_touch_ui()
	_build_navigation()
	# Draw order (spec 3.7): world, docks, tray, strip, then windows and popups added after this.
	move_child(_tray, get_child_count() - 1)
	move_child(_bottom_bar, get_child_count() - 1)
	_popup = CardDetailPopup.new()
	add_child(_popup)
	_endgame_card = EndgameCard.new()
	_endgame_card.setup(model, null)
	_endgame_card.theme_type_variation = ThemeBuilder.HUD_BAR
	_endgame_card.custom_minimum_size = Vector2(300.0, 0.0)
	_endgame_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_endgame_card.offset_left = -380.0  # Fixed 300 px wide, clear of the floor ruler at the right edge.
	_endgame_card.offset_right = -80.0
	_endgame_card.offset_top = 90.0
	_endgame_card.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_endgame_card)
	_apply_evidence_popup_args(OS.get_cmdline_user_args())
	model.funds_changed.connect(func(_f: int) -> void: _refresh_numbers())
	model.changed.connect(_refresh_numbers)
	if not catalog.tabs.is_empty():
		_show_tab(String(catalog.tabs[0]["id"]))
	_refresh_numbers()


## Floor ruler (right edge) and minimap (bottom-right): ui targets `hud.floor_nav` and `hud.minimap`.
## Both read the model and camera rect only; see FloorRuler / Minimap for the camera hand-off.
func _build_navigation() -> void:
	var provider := Callable(self, "_nav_problems")
	_ruler = FloorRuler.new()
	_ruler.theme = _theme
	add_child(_ruler)
	_ruler.bind(_model, provider)
	_ruler.drive_camera = false
	_ruler.floor_jump_requested.connect(func(f: int) -> void: floor_jump_requested.emit(f))
	_minimap = Minimap.new()
	_minimap.theme = _theme
	add_child(_minimap)
	_minimap.bind(_model, provider)
	_minimap.drive_camera = false
	_minimap.minimap_pan_requested.connect(func(w: Vector2) -> void: minimap_pan_requested.emit(w))
	camera_moved.connect(func(r: Rect2) -> void:
		_ruler.set_view_rect(r)
		_minimap.set_view_rect(r))
	_minimap.collapse_toggled.connect(func(c: bool) -> void:
		_layout_navigation()
		notify_dock_toggled(&"minimap", c))
	get_viewport().size_changed.connect(_layout_navigation)
	_bottom_bar.resized.connect(_layout_navigation)
	_layout_navigation()
	register_target(&"hud.floor_nav", _ruler)
	register_target(&"hud.minimap", _minimap)


func _layout_navigation() -> void:
	if _ruler == null or _minimap == null or not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var bar_top := vp.y
	if _bottom_bar != null and _bottom_bar.is_inside_tree():
		bar_top = _bottom_bar.global_position.y if _bottom_bar.size.y > 0.0 else vp.y
	_minimap.layout(vp, bar_top)
	var bar_bottom := _top_bar.position.y + _top_bar.size.y if _top_bar != null else 0.0
	_ruler.layout(vp, LayoutMetrics.ruler_top(bar_bottom), vp.y - _minimap.position.y + Minimap.DOCK_GAP)
	_layout_toast_stack(vp)
	_layout_touch()


## Screen x the touch run handles must stay left of: the floor ruler's left edge minus a gap (INF if none).
func right_dock_left_edge() -> float:
	return _ruler.position.x - LayoutMetrics.GAP if _ruler != null and _ruler.visible else INF


## Toast stack right edge sits GAP left of the floor ruler, top GAP below the top bar (never over the ruler).
func _layout_toast_stack(vp: Vector2) -> void:
	if _toast_stack == null or _ruler == null:
		return
	var bar_bottom := _top_bar.position.y + _top_bar.size.y if _top_bar != null else 0.0
	_toast_stack.offset_right = -(vp.x - _ruler.position.x + LayoutMetrics.GAP)
	_toast_stack.offset_top = maxf(LayoutMetrics.RAIL_MIN_TOP, bar_bottom + LayoutMetrics.GAP)


## Actual rects of the floor ruler and minimap (empty when hidden), reserved by LayoutMetrics.compute.
func _nav_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c: Control in [_ruler, _minimap]:
		if c != null and c.visible:
			out.append(Rect2(c.position, c.size))
	return out


func _nav_problems() -> Dictionary:
	if OS.get_cmdline_user_args().has("--evidence-nav-pips"):
		return {2: FloorRuler.SEV_WARN, 5: FloorRuler.SEV_CRIT, 9: FloorRuler.SEV_WARN, 17: FloorRuler.SEV_CRIT}
	return FloorRuler.collect_problems(_model, _sim)


## Shows a short message above the build bar.
func set_status(text: String) -> void:
	_status_base = text
	_update_footer()


## Mirrors BuildController.utility_view (chips and the second-tap exit read it).
func set_utility_view(on: bool) -> void:
	_utility_view = on
	_update_lines_chips()


## Highlights the active tool and item (and switches to the item's tab).
func set_active(tool: int, def_id: String) -> void:
	_active_tool = tool
	if tool != BuildController.Tool.INSPECT:
		hide_inspect_card()  # another tool: the pop-up goes away
	_active_item = def_id if tool == BuildController.Tool.PLACE else ""
	if tool == BuildController.Tool.PLACE or tool == BuildController.Tool.BULLDOZE or tool == BuildController.Tool.MOVE \
			or tool == BuildController.Tool.LINES:
		_fold_attention()  # building: the problem feed must not cover the tower (fold only, never re-expands)
	if _active_item != "":
		var def := _catalog.get_def(_active_item)
		if def != null and def.tab != _tab:
			_show_tab(def.tab, true)
	_refresh_highlights()
	_update_lines_chips()
	_update_footer()


func _panel(anchor_bottom: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.theme = _theme
	p.theme_type_variation = ThemeBuilder.HUD_BAR
	p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if anchor_bottom else Control.PRESET_TOP_WIDE)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN if anchor_bottom else Control.GROW_DIRECTION_END
	p.mouse_entered.connect(_pointer_entered)
	p.mouse_exited.connect(_pointer_exited)
	add_child(p)
	return p


## True when a screen point lies on interactive HUD (touch-down hit test; mouse_entered never fires for touch).
## Wire with CameraRig.set_touch_ui_blocker(hud.blocks_point).
func blocks_point(pos: Vector2) -> bool:
	for c in get_children():
		if c is Control and _blocks(c as Control, pos):
			return true
	return false


func _blocks(c: Control, pos: Vector2) -> bool:
	if not c.visible:
		return false
	if c.mouse_filter == Control.MOUSE_FILTER_STOP and c.get_global_rect().has_point(pos):
		return true
	for ch in c.get_children():
		if ch is Control and _blocks(ch as Control, pos):
			return true
	return false


## Switches touch presentation: floating cluster, 48 px targets, portrait/landscape layout.
func set_touch_mode(on: bool) -> void:
	if _touch_mode_applied and on == _touch:
		return  # unchanged: do not re-layout (and shift the report) during a press
	_touch_mode_applied = true
	_touch = on
	_cluster.visible = on
	_refresh_touch_px()
	_layout_inspector()
	var floor_px := _touch_px if on else 0.0
	var sized: Array[Control] = [_help_button, _undo_button, _report_button, _fin_button, _lift_button, _fin_prev, _fin_next]
	sized.append_array(_speed_buttons.values())
	sized.append_array(_tool_buttons.values())
	for c in sized:
		if c != null:
			c.custom_minimum_size = Vector2(floor_px, floor_px)
	var lines_btn: Button = _tool_buttons.get(BuildController.Tool.LINES)
	if lines_btn != null:  # the utility view entry is a 48 px target on every input mode (QA round 6)
		lines_btn.custom_minimum_size = Vector2(maxf(floor_px, LayoutMetrics.TOUCH_TARGET_PX), maxf(floor_px, LayoutMetrics.TOUCH_TARGET_PX))
	for id: String in _item_buttons:
		(_item_buttons[id] as BuildCard).show_number = not on
		(_item_buttons[id] as BuildCard).touch_mode = on
	if _lift_editor != null:
		_lift_editor.set_touch_mode(on)
	_apply_touch_hints(on)
	if _bottom_bar != null:
		_bottom_bar.custom_minimum_size.y = LayoutMetrics.strip_height(_touch_px, on)
	for tb: Button in _report_tab_buttons.values():
		tb.custom_minimum_size.y = maxf(36.0, floor_px)
	_style_top_controls()
	_fit_top_bar()
	_update_footer()
	_layout_touch()


## Recomputes the virtual min size that renders >= 48 px on screen under the canvas_items stretch.
func _refresh_touch_px() -> void:
	var win := get_window()
	var scale := LayoutMetrics.stretch_scale(Vector2(win.size) if win != null else Vector2.ZERO,
			get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO)
	_touch_px = LayoutMetrics.min_touch_size(scale, LayoutMetrics.target_px_for(LayoutMetrics.TOUCH_TARGET_PX, _device_pixel_ratio()))
	_cluster.set_target_px(_touch_px)
	if _lift_editor != null:
		_lift_editor.set_target_px(_touch_px)


## Physical px per CSS px (web and hidpi); 1.0 when unknown.
func _device_pixel_ratio() -> float:
	return maxf(DisplayServer.screen_get_scale(), 1.0)


## Touch wording on the hint strip, and no Shift/Alt hotkey digits on the tabs.
func _apply_touch_hints(on: bool) -> void:
	if _hint_label != null:
		_hint_label.text = tr(HINT_TEXT_TOUCH) if on else tr(HINT_TEXT)
		_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF  # one line on the slim strip; clipped when narrow
		_hint_label.clip_text = true
		_hint_label.custom_minimum_size.x = 0.0
	for id in _tab_buttons:
		var t := _tab_buttons[id] as BuildTab
		t.digit = 0 if on else _tab_digits.get(id, 0)
		t.min_height = _touch_px if on else 0.0
		t.set_lock(t.lock_reason)  # refits and refreshes the tooltip without the Shift hint


## Mirrors BuildController.pending_changed into the Confirm bar.
func set_pending(active: bool, info: Dictionary) -> void:
	_cluster.set_pending(active, info)
	_layout_touch()


## Syncs the Hand / Quick build toggle buttons.
func set_touch_toggles(hand_on: bool, quick_on: bool) -> void:
	_cluster.set_toggles(hand_on, quick_on)


## Long-press on a cell: opens the facility inspector for a placement. Empty cells and structures
## (stairs, lifts) show nothing; the old InspectCard is gone.
func show_cell_card(cell: Vector2i) -> void:
	show_inspector_at(cell)


## Closes the facility inspector (tap on empty world, tool change).
func close_card() -> void:
	if _inspector != null:
		_inspector.close()  # emits closed -> _on_inspector_closed
	hide_inspect_card()


func _build_touch_ui() -> void:
	_cluster = TouchCluster.new()
	_cluster.visible = false
	_cluster.theme = _theme
	add_child(_cluster)
	_cluster.layout_changed.connect(_on_cluster_layout_changed, CONNECT_DEFERRED)
	_cluster.cancel_pressed.connect(func() -> void: cancel_pressed.emit())
	_cluster.undo_pressed.connect(func() -> void: undo_pressed.emit())
	_cluster.confirm_pressed.connect(func() -> void: confirm_pressed.emit())
	_cluster.zoom_pressed.connect(func(step: int) -> void: zoom_pressed.emit(step))
	_cluster.hand_toggled.connect(func(on: bool) -> void: hand_toggled.emit(on))
	_cluster.quick_build_toggled.connect(func(on: bool) -> void: quick_build_toggled.emit(on))
	_bottom_bar.resized.connect(_layout_touch)
	get_viewport().size_changed.connect(_layout_touch)


## Applies LayoutMetrics: cluster above the bottom bar, card sized to content above the cluster, all inside
## the safe area (16 px, 24 px bottom, or real display insets). Portrait (h > w) hides the brand title and
## collapses the build bar to a drag handle plus tabs (spec section 6).
func _layout_touch() -> void:
	if _cluster == null or not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var portrait := vp.y > vp.x
	if _brand != null:
		_brand.visible = not _compact and not _brand_squeezed and not (_touch and portrait)
	_layout_tray()
	_layout_rail()
	_layout_attention()
	if not _touch:
		if _bottom_bar != null:
			_bottom_bar.offset_left = 0.0
			_bottom_bar.offset_right = 0.0
		return
	_refresh_touch_px()
	_cluster.reset_size()
	var cs := _cluster.get_combined_minimum_size()
	_cluster.size = cs
	var bar_h := _bottom_bar.size.y if _bottom_bar != null else 0.0
	var top_h := maxf(_top_bar_height(), LayoutMetrics.TOP_BAR_MIN)
	var m := LayoutMetrics.compute(vp, LayoutMetrics.display_insets(), {"top_h": top_h, "bottom_h": bar_h,
			"cluster": cs, "left_handed": left_handed, "reserved": _nav_rects(), "card": Vector2(CARD_WIDTH, 4000.0), "rail_w": TOOL_RAIL_W})
	_cluster.position = (m["cluster"] as Rect2).position
	if _bottom_bar != null:  # span the safe rect, not the anchor rect (no gap on the right)
		var off := LayoutMetrics.bar_offsets(LayoutMetrics.display_insets())
		_bottom_bar.offset_left = off["left"]
		_bottom_bar.offset_right = off["right"]
	_layout_inspect_card()  # the card must stay clear of the zoom buttons


## Folds the left Attention dock when open (build mode started). No-op before it is attached.
func _fold_attention() -> void:
	if _events_ui != null:
		_events_ui.fold()


## Keeps the Attention dock right of the tool rail and clear of the ruler, minimap and cluster.
func _layout_attention() -> void:
	if _events_ui == null or not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var bar_bottom: float = 0.0
	if _top_bar != null:
		bar_bottom = _top_bar.position.y + _top_bar.size.y
	var blocked: Array = _nav_rects()
	if _touch and _cluster != null:
		blocked.append(Rect2(_cluster.position, _cluster.size))
	var rail_w := TOOL_RAIL_W
	var ins := LayoutMetrics.display_insets()
	if _rail != null and _rail.is_inside_tree():  # the rail's real right edge, not the nominal width
		rail_w = maxf(rail_w, _rail.get_global_rect().end.x - float(ins["left"]))
	var a := LayoutMetrics.attention_rect(vp, ins, bar_bottom, rail_w, blocked, _touch_px)
	_events_ui.set_icon_side(_touch_px if _touch else LayoutMetrics.TOUCH_TARGET_PX)
	_events_ui.set_dock_rect(a["rect"], a["collapsed"], a["open_rect"])


## Top bar height (the first full-width top panel), or 0 when not built.
func _top_bar_height() -> float:
	return _top_bar.size.y if _top_bar != null else 0.0


## Compatibility shim for the old portrait build-bar handle: true when the card tray is closed.
func is_bar_collapsed() -> bool:
	return _tray == null or not _tray.is_open()


## Compatibility shim: `true` slides the card tray down, `false` opens it on the current tab.
func set_bar_collapsed(on: bool) -> void:
	if on:
		close_tray()
	else:
		open_tray(_tab)


## Opens the card tray on `tab_id` ("" keeps the current tab). A tab change while open crossfades the cards.
func open_tray(tab_id: String = "") -> void:
	if _tray == null:
		return
	if tab_id != "" and tab_id != _tab:
		_show_tab(tab_id, _tray.is_open())
	_layout_tray()
	_tray.open()
	_refresh_highlights()


## Slides the card tray down (no-op when it is closed).
func close_tray() -> void:
	if _tray != null:
		_tray.close()


## Drops keyboard focus from the build tabs so no stray focus ring stays after Esc or a tap outside
## closes the tray (Tab navigation still shows the ring).
func _release_tab_focus() -> void:
	for id: String in _tab_buttons:
		var b := _tab_buttons[id] as Control
		if b != null and b.has_focus():
			b.release_focus()


## True when the card tray is open or opening.
func is_tray_open() -> bool:
	return _tray != null and _tray.is_open()


## Places the tray window directly above the strip, capped so strip plus tray stay within 30% of the viewport.
## The world rect never sees it: `_bottom_bar` (the strip) is the only bottom height LayoutMetrics gets.
func _layout_tray() -> void:
	if _tray == null or _bottom_bar == null or not is_inside_tree():
		return
	var strip := _bottom_bar.get_global_rect()
	if strip.size.y <= 0.0:
		return
	var vp := get_viewport().get_visible_rect().size
	var w := _tray_panel_width(strip.size.x)  # first: it sets the scroll's minimum height
	var h := LayoutMetrics.tray_height(vp.y, strip.size.y, _tray.natural_height(), _tray.natural_height())
	_tray.place(Rect2(strip.position.x, strip.position.y - h, strip.size.x, h), w)


## Pure: width of the tray panel. It hugs `content_w` (cards plus padding) but never under `min_w`, and is the
## full strip width once the cards overflow (they then scroll).
static func tray_panel_width(content_w: float, strip_w: float, min_w: float = TRAY_MIN_W) -> float:
	if content_w >= strip_w:
		return strip_w
	return minf(maxf(content_w, min_w), strip_w)


func _tray_panel_width(strip_w: float) -> float:
	var pad := _tray.panel.get_theme_stylebox("panel").get_minimum_size().x
	var content := _item_row.get_combined_minimum_size().x + pad
	var overflow := content > strip_w
	# The 8 px under the cards is scrollbar room, needed only while the row scrolls.
	_item_scroll.custom_minimum_size.y = CARD_SIZE.y + (8.0 if overflow else 0.0)
	return tray_panel_width(content, strip_w)


## Y of the tray's visible top edge (the strip's top when closed); card popups sit above it.
func _tray_top_y() -> float:
	if _tray != null and _tray.visible:
		return _tray.global_position.y + _tray.visible_top_local()
	return _bottom_bar.global_position.y if _bottom_bar != null else INF


## Screen px the HUD covers at the edges (left, top, right, bottom) while touch mode is on: the tray or strip at the
## bottom, the floor ruler at the right. Zero otherwise. Feeds CameraRig.set_view_insets (People audit fix 7).
func camera_insets() -> Vector4:
	if not _touch or _ruler == null or _bottom_bar == null:
		return Vector4.ZERO
	var vp := get_viewport().get_visible_rect().size
	var bottom := clampf(vp.y - _tray_top_y(), 0.0, vp.y * 0.6)
	var right := clampf(vp.x - _ruler.global_position.x, 0.0, vp.x * 0.2)
	if _minimap != null and _minimap.visible:
		bottom = maxf(bottom, clampf(vp.y - _minimap.global_position.y, 0.0, vp.y * 0.4))
	return Vector4(0.0, 0.0, right, bottom)


func _on_tray_open_changed(_open: bool) -> void:
	if _popup != null:
		_popup.close()
	_refresh_highlights()


## Touch: shows 'Placing: <name>' on the strip while a card is armed and the tray is closed; tapping it
## reopens the tray on that item's tab.
func _update_placing_tag() -> void:
	if _placing_tag == null:
		return
	var def: FacilityDef = _catalog.get_def(_active_item) if _active_item != "" and _catalog != null else null
	var show_tag := _touch and def != null and not is_tray_open()
	_placing_tag.visible = show_tag
	if show_tag:
		_placing_tag.text = tr("Placing: %s") % tr(def.name)


func _pointer_entered() -> void:
	_over_count += 1
	pointer_over_ui_changed.emit(true)


func _pointer_exited() -> void:
	_over_count = maxi(0, _over_count - 1)
	if _over_count == 0:
		pointer_over_ui_changed.emit(false)


## Top bar (design/ui/topbar-buildbar-redesign.md part 1): one slim row of three zones. LEFT (menu, brand,
## help) and RIGHT (funds, population, tier, reports) expand equally, CENTRE (date, speeds, lift) keeps the
## screen midline; _balance_zones() keeps the two outer zones the same minimum width so that holds.
func _build_top_bar() -> void:
	var bar := _panel(false)
	bar.theme_type_variation = ThemeBuilder.HUD_TOPBAR
	bar.custom_minimum_size.y = LayoutMetrics.top_bar_height(false)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", TOP_ZONE_GAP)
	row.size_flags_vertical = Control.SIZE_FILL
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	bar.add_child(stack)
	stack.add_child(row)
	_top_bar = bar
	_top_row = row
	_zone_left = _make_zone(true, HORIZONTAL_ALIGNMENT_LEFT)
	_zone_centre = _make_zone(false, HORIZONTAL_ALIGNMENT_CENTER)
	_zone_right = _make_zone(true, HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(_zone_left)
	row.add_child(_zone_centre)
	row.add_child(_zone_right)
	_top_row2 = HBoxContainer.new()
	_top_row2.add_theme_constant_override("separation", 6)
	_top_row2.visible = false
	stack.add_child(_top_row2)
	bar.resized.connect(_layout_rail)
	bar.resized.connect(func() -> void:
		if _ruler != null:
			_layout_navigation())
	_menu_button = Button.new()
	_menu_button.theme_type_variation = ThemeBuilder.HUD_ICON_BUTTON
	_menu_button.text = "\u2261"
	_menu_button.custom_minimum_size = Vector2(LayoutMetrics.TOP_CONTROL_H, LayoutMetrics.TOP_CONTROL_H)
	_menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.tooltip_text = tr("Menu (Esc)")
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())
	_zone_left.add_child(_menu_button)
	var title := Label.new()
	title.text = tr("OpenTower")
	title.theme_type_variation = ThemeBuilder.HUD_BRAND
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_brand = title
	_zone_left.add_child(title)
	_title_label = title
	_help_button = Button.new()
	_help_button.theme_type_variation = ThemeBuilder.HUD_ICON_BUTTON
	_help_button.text = "?"
	_help_button.custom_minimum_size = Vector2(LayoutMetrics.TOP_CONTROL_H, LayoutMetrics.TOP_CONTROL_H)
	_help_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_help_button.focus_mode = Control.FOCUS_NONE
	_help_button.tooltip_text = tr("Help (F1)")
	_help_button.pressed.connect(_request_help)
	_zone_left.add_child(_help_button)
	_funds_label = Label.new()
	_pop_label = Label.new()
	_tier_label = Label.new()
	_funds_label.clip_text = false  # funds are never truncated; the plate grows instead
	_funds_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_funds_plate = _stat_plate("Funds", _funds_label, 112.0)
	_pop_plate = _stat_plate("Population", _pop_label, 72.0)
	_make_inspectable(_funds_plate, &"funds")
	_make_inspectable(_pop_plate, &"population")
	_zone_right.add_child(_funds_plate)
	_zone_right.add_child(_pop_plate)
	_tier_label.theme_type_variation = ThemeBuilder.HUD_HEADING
	_tier_label.add_theme_color_override("font_color", ThemeTokens.INK)
	_tier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tier_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tier_plate = PanelContainer.new()
	_tier_plate.theme_type_variation = ThemeBuilder.HUD_BADGE
	_tier_plate.custom_minimum_size.y = LayoutMetrics.TOP_CONTROL_H
	_tier_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tier_col := VBoxContainer.new()
	tier_col.add_theme_constant_override("separation", 1)
	_tier_plate.add_child(tier_col)
	tier_col.add_child(_tier_label)
	_make_inspectable(_tier_plate, &"tier")
	_zone_right.add_child(_tier_plate)
	_style_top_controls()


## One top bar zone: a tight HBox. Outer zones expand with equal stretch; the centre keeps its minimum.
func _make_zone(expand: bool, align: int) -> HBoxContainer:
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", TOP_INNER_GAP)
	z.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if expand:
		z.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z.size_flags_stretch_ratio = 1.0
	else:
		z.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	z.alignment = BoxContainer.ALIGNMENT_BEGIN if align == HORIZONTAL_ALIGNMENT_LEFT \
			else (BoxContainer.ALIGNMENT_END if align == HORIZONTAL_ALIGNMENT_RIGHT else BoxContainer.ALIGNMENT_CENTER)
	return z


## Gives the left and right zones the same minimum width (the wider one) so the centre cluster stays on the
## screen midline. Call after any change to what the zones contain.
func _balance_zones() -> void:
	if _zone_left == null or _zone_right == null:
		return
	_zone_left.custom_minimum_size.x = 0.0
	_zone_right.custom_minimum_size.x = 0.0
	var m := maxf(_zone_left.get_combined_minimum_size().x, _zone_right.get_combined_minimum_size().x)
	_zone_left.custom_minimum_size.x = m
	_zone_right.custom_minimum_size.x = m


## Top bar controls share one 36 px height (hit-box grows to 48 on touch through _touch_px).
func _style_top_controls() -> void:
	var h := maxf(LayoutMetrics.TOP_CONTROL_H, _touch_px if _touch else 0.0)
	for c: Control in [_menu_button, _help_button, _lift_button, _report_button, _fin_button]:
		if c != null:
			c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, h)
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c: Control in [_menu_button, _help_button]:
		if c != null:
			c.custom_minimum_size.x = maxf(c.custom_minimum_size.x, h)
	for s: int in _speed_buttons:
		var b := _speed_buttons[s] as Button
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, h)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _top_bar != null:
		_top_bar.custom_minimum_size.y = LayoutMetrics.top_bar_height(_touch)


## Makes a top-bar number tappable: a press (mouse click, tap, or the start of a long-press, which is the same
## press held 0.4 s like the card popup) emits hud_numbers_inspected(which). Display only, nothing else changes.
func _make_inspectable(c: Control, which: StringName) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				hud_numbers_inspected.emit(which))


## Captioned numeric readout on a dark inset plate (funds, population): one 36 px line, caption left (11 px caps)
## then the Fraunces value (18 px) right. The caption label is kept in meta "caption" so it can collapse.
func _stat_plate(caption: String, value: Label, min_w: float) -> Control:
	var plate := PanelContainer.new()
	plate.theme_type_variation = ThemeBuilder.HUD_PLATE
	plate.custom_minimum_size = Vector2(min_w, LayoutMetrics.TOP_CONTROL_H)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	plate.add_child(line)
	var plate_icon := UiIcons.texture(caption.to_lower(), SPEED_ICON_PX)
	if plate_icon != null:
		var tr_icon := TextureRect.new()
		tr_icon.texture = plate_icon
		tr_icon.custom_minimum_size = Vector2(SPEED_ICON_PX, SPEED_ICON_PX)
		tr_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(tr_icon)
	var cap := Label.new()
	cap.text = tr(caption).to_upper()
	cap.theme_type_variation = ThemeBuilder.HUD_CAPTION
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(cap)
	plate.set_meta("caption", cap)
	if plate_icon != null:
		plate.set_meta("plate_icon", line.get_child(0))
	value.theme_type_variation = ThemeBuilder.HUD_VALUE_SM
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(value)
	return plate


func _build_bottom_bar() -> void:
	var bar := _panel(true)
	_bottom_bar = bar
	bar.custom_minimum_size.y = LayoutMetrics.STRIP_H
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 4)
	row.add_child(_tab_row)
	_placing_tag = Button.new()
	_placing_tag.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_placing_tag.focus_mode = Control.FOCUS_NONE
	_placing_tag.visible = false
	_placing_tag.pressed.connect(func() -> void:
		var def := _catalog.get_def(_active_item)
		open_tray(def.tab if def != null else _tab))
	row.add_child(_placing_tag)
	_status = Label.new()
	_status.text = ""
	_status.theme_type_variation = ThemeBuilder.VARIATION_INK
	_status.clip_text = false
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.max_lines_visible = 2
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.custom_minimum_size.x = 120.0
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_status)
	_preview_label = Label.new()
	_preview_label.theme_type_variation = ThemeBuilder.VARIATION_INK
	row.add_child(_preview_label)
	var hints := Label.new()
	_hint_label = hints
	hints.text = tr(HINT_TEXT)
	hints.clip_text = true  # never widens the strip
	hints.theme_type_variation = ThemeBuilder.VARIATION_CAPTION
	hints.add_theme_color_override("font_color", Color("#5A5566"))
	row.add_child(hints)
	var tab_no := 0
	for t in _catalog.tabs:
		var b := BuildTab.new()
		tab_no += 1
		var id := String(t["id"])
		var defs := _catalog.defs_in_tab(id)
		var old_icon: Texture2D = _item_icon(String(defs[0].id), "normal") if not defs.is_empty() else null
		b.setup(tr(String(t["name"])), UiIcons.texture("tab_" + id, TOOL_ICON_PX, old_icon), tab_no)
		b.pressed.connect(_on_tab_pressed.bind(id))
		_tab_row.add_child(b)
		_tab_buttons[id] = b
		_tab_digits[id] = tab_no
	# The card tray: a clip window above the strip; Hud places it (`_layout_tray`) and re-orders it in setup().
	_tray = BuildTray.new()
	_tray.panel.theme = _theme
	_tray.panel.theme_type_variation = ThemeBuilder.HUD_BAR
	_tray.reduce_motion = reduce_motion
	_tray.hover_changed.connect(func(over: bool) -> void: if over: _pointer_entered() else: _pointer_exited())
	_tray.open_changed.connect(_on_tray_open_changed)
	add_child(_tray)
	# Tools live in a vertical rail at the left edge (mockup v8), not in the tab row.
	var rail := PanelContainer.new()
	rail.mouse_filter = Control.MOUSE_FILTER_STOP
	rail.theme = _theme
	rail.theme_type_variation = ThemeBuilder.HUD_BAR
	rail.position = Vector2(8, LayoutMetrics.RAIL_MIN_TOP)
	_rail = rail
	rail.mouse_entered.connect(_pointer_entered)
	rail.mouse_exited.connect(_pointer_exited)
	add_child(rail)
	var tools := VBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	rail.add_child(tools)
	_add_tool(tools, "Inspect", BuildController.Tool.INSPECT)
	_add_tool(tools, "Bulldoze", BuildController.Tool.BULLDOZE)
	_add_tool(tools, "Move", BuildController.Tool.MOVE, "Move a placed room")
	_add_tool(tools, "Pan", BuildController.Tool.PAN)
	_add_tool(tools, "Lines", BuildController.Tool.LINES, "Utilities view (U)")
	_build_lines_chips()
	_undo_button = Button.new()
	_undo_button.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_undo_button.icon = _icon("undo")
	_undo_button.add_theme_constant_override("icon_max_width", TOOL_ICON_PX)
	_undo_button.tooltip_text = tr("Undo the last placement (Ctrl+Z)")
	_undo_button.pressed.connect(func() -> void:
		if _allow(&"undo", &"hud.tools.undo"):
			undo_pressed.emit())
	tools.add_child(_undo_button)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, CARD_SIZE.y)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_scroll = scroll
	_tray.body.add_child(scroll)
	_item_row = HBoxContainer.new()
	_item_row.add_theme_constant_override("separation", 6)
	scroll.add_child(_item_row)


## Builds the Power / Water chip row (48 px min height, 04-ux 2.1). Hidden until the Lines tool is armed.
func _build_lines_chips() -> void:
	var panel := PanelContainer.new()
	panel.theme = _theme
	panel.theme_type_variation = ThemeBuilder.HUD_BAR
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_entered.connect(_pointer_entered)
	panel.mouse_exited.connect(_pointer_exited)
	panel.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	for u: String in LinesStroke.UTILITIES:
		var b := Button.new()
		b.theme_type_variation = ThemeBuilder.HUD_BUTTON
		b.toggle_mode = true
		b.text = tr(LinesStroke.label_of(u))
		b.tooltip_text = tr("%s lines (%s)" % [LinesStroke.label_of(u), "dashed" if LinesStroke.is_dashed(u) else "solid"])
		b.custom_minimum_size = Vector2(96.0, LayoutMetrics.TOUCH_TARGET_PX)
		b.add_theme_color_override("font_color", LinesStroke.color_of(u))
		b.add_theme_color_override("font_pressed_color", ThemeTokens.INK)  # dark ink on the lit fill
		b.add_theme_color_override("font_hover_pressed_color", ThemeTokens.INK)
		for st: String in ["pressed", "hover_pressed"]:
			var sb := _theme.get_stylebox(st, ThemeBuilder.HUD_BUTTON).duplicate() as StyleBoxFlat
			if sb != null:  # utility colour stays as the border of the lit chip
				sb.border_color = LinesStroke.color_of(u)
				sb.set_border_width_all(3)
				b.add_theme_stylebox_override(st, sb)
		b.button_pressed = u == "power"
		b.pressed.connect(func() -> void: lines_utility_chosen.emit(u))
		row.add_child(b)
		_lines_chip_buttons[u] = b
	_lines_chips = panel
	add_child(panel)


## Shows the chip row beside the rail while the Lines tool is armed.
func _update_lines_chips() -> void:
	if _lines_chips == null:
		return
	_lines_chips.visible = _utility_view or _active_tool == BuildController.Tool.LINES
	# Below the rail, clear of the attention badge that sits right of it at the top-left.
	_lines_chips.position = Vector2(_rail.position.x, _rail.position.y + _rail.get_combined_minimum_size().y + 8.0)


## Highlights the chip of the utility the Lines tool draws.
func set_lines_utility(u: String) -> void:
	for k: String in _lines_chip_buttons:
		(_lines_chip_buttons[k] as Button).set_pressed_no_signal(k == u)


func _add_tool(parent: Control, label: String, tool: int, tooltip: String = "") -> void:
	var b := Button.new()
	b.tooltip_text = tr(tooltip if tooltip != "" else label)
	b.theme_type_variation = ThemeBuilder.HUD_BUTTON
	b.icon = _icon(label.to_lower())
	b.add_theme_constant_override("icon_max_width", TOOL_ICON_PX)
	if b.icon == null:
		b.text = tr(label)  # pending art: a text label until the glossy icon lands
	b.toggle_mode = true
	if tool == BuildController.Tool.LINES:
		b.custom_minimum_size = Vector2(LayoutMetrics.TOUCH_TARGET_PX, LayoutMetrics.TOUCH_TARGET_PX)
	b.pressed.connect(func() -> void:
		if _allow(&"choose_tool", _tool_target_id(tool)):
			# Second tap on Lines leaves the Utility view (Inspect disarms it).
			tool_chosen.emit(BuildController.Tool.INSPECT if tool == BuildController.Tool.LINES and _utility_view else tool)
		else:
			_refresh_highlights())
	parent.add_child(b)
	_tool_buttons[tool] = b


## Gives a text button its Glossy chrome icon (the text stays); no-op when the file is missing.
func _set_chrome_icon(b: Button, id: String, px: int = SPEED_ICON_PX) -> void:
	var t := UiIcons.texture(id, px)
	if t != null:
		b.icon = t
		b.add_theme_constant_override("icon_max_width", px)


## Pure: icon id for a speed button: pause, play (the default speed), fast (above it), faster (twice that or more);
## "" for slower-than-default speeds (text only).
static func _speed_icon_id(speed: int, default_speed: int) -> String:
	if speed <= 0:
		return "pause"
	if speed == default_speed:
		return "play"
	if speed >= default_speed * 4:
		return "faster"
	if speed > default_speed:
		return "fast"
	return ""


## Returns the Codex icon for an id (state "normal" or "locked"), or null when none exists.
func _icon(id: String, locked: bool = false) -> Texture2D:
	var glossy := UiIcons.texture(id, TOOL_ICON_PX) if UiIcons.has_id(id) else null
	if glossy != null:
		return glossy
	var path := "%s%s_%s.png" % [ICON_DIR, id, "locked" if locked else "normal"]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Pure: Glossy icon path for a facility id and state ("normal", "hover" or "disabled"),
## or "" when the id has no Glossy mapping.
static func glossy_icon_path(id: String, state: String) -> String:
	if not GLOSSY_NAMES.has(id):
		return ""
	return "%sui_btn_build_%s_%s_64.png" % [GLOSSY_ICON_DIR, GLOSSY_NAMES[id], state]


## Build-item icon: Glossy when present, else the old icon. state: normal, hover or disabled.
func _item_icon(id: String, state: String) -> Texture2D:
	var path := glossy_icon_path(id, state)
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return _icon(id, state == "disabled")


## Pure: build card text. Locked cards show the tier they need, unaffordable ones add a "Short $X"
## line (a non-colour cue), otherwise name and cost.
static func card_text(display_name: String, cost: int, is_structure: bool, need_tier: int, tier: int, funds: int) -> String:
	if need_tier > tier:
		return "%s\n%s\n%s" % [display_name, TranslationServer.translate("Locked"), HudFormat.tier_badge(need_tier)]
	var cost_text := HudFormat.money(cost) + (" /cell" if is_structure else "")
	if funds < cost:
		return "%s\n%s\n%s" % [display_name, TranslationServer.translate("Short") + " " + HudFormat.money(cost - funds), cost_text]
	return "%s\n%s" % [display_name, cost_text]


## Pure: tab caption; a tab whose cheapest tier is above the current tier shows that tier.
static func tab_text(display_name: String, min_tier: int, tier: int) -> String:
	if min_tier > tier and min_tier < 99:
		return "%s (%s)" % [display_name, HudFormat.tier_badge(min_tier)]
	return display_name


func _tab_name(tab_id: String) -> String:
	for t in _catalog.tabs:
		if String(t["id"]) == tab_id:
			return String(t["name"])
	return tab_id


## Opens a build-bar tab by id (used by evidence captures; same as pressing its button).
func show_tab(tab_id: String) -> void:
	_show_tab(tab_id)
	_refresh_highlights()


## Selects a tab and rebuilds its cards; with `fade` (tray open) the card row crossfades (70 ms out, 70 ms in).
func _show_tab(tab_id: String, fade: bool = false) -> void:
	_tab = tab_id
	if _popup != null:
		_popup.close()
	if fade and _tray != null and _tray.is_open():
		_refresh_highlights()
		_tray.crossfade(_rebuild_cards)
	else:
		_rebuild_cards()


func _rebuild_cards() -> void:
	var tab_id := _tab
	_layout_tray.call_deferred()  # card row height may differ a few px between tabs
	if _item_scroll != null:
		_item_scroll.scroll_horizontal = 0
	for c in _item_row.get_children():
		_item_row.remove_child(c)  # out of the layout now, so the tray measures only the new cards
		c.queue_free()
	_item_buttons.clear()
	var index := 0
	for def in _catalog.defs_in_tab(tab_id):
		var basement_only: bool = not EndgameUi.offers_item(def, _focus_floor) and def.id != _active_item
		index += 1
		var b := BuildCard.new()
		b.setup(def, index, [_item_icon(def.id, "normal"), _item_icon(def.id, "hover"), _item_icon(def.id, "disabled")],
				_theme, tr(_tab_name(tab_id)), _catalog.refund_for(def))
		b.show_number = not _touch
		b.touch_mode = _touch
		b.basement_only = basement_only
		b.refresh(_card_funds(), _card_tier())
		var hover_def: FacilityDef = def
		b.mouse_entered.connect(_on_card_hover.bind(hover_def))
		b.focus_entered.connect(_on_card_hover.bind(hover_def))
		b.mouse_exited.connect(_on_card_hover.bind(null))
		b.focus_exited.connect(_on_card_hover.bind(null))
		b.detail_requested.connect(_on_card_detail)
		b.detail_hide_requested.connect(_on_card_detail_hide)
		b.pressed.connect(func() -> void:
			if b.take_press_suppressed():
				_refresh_highlights()  # A long-press showed the popup; do not also select the card.
				return
			if _allow(&"choose_item", StringName(HudTargets.ITEM_PREFIX + String(def.id))):
				item_chosen.emit(def.id)
				_fold_attention()
				if BuildTray.card_pick_closes(_touch):
					close_tray()  # ghost must be visible (spec 3.6); desktop keeps the tray open
			else:
				_refresh_highlights())
		_item_row.add_child(b)
		_item_buttons[def.id] = b
	_hover_def = null
	_refresh_highlights()
	_refresh_numbers()


func _refresh_numbers() -> void:
	if _model == null or _funds_label == null:
		return
	_funds_label.text = HudFormat.money(_model.funds)
	_pop_label.text = "%d" % _model.population()
	_refit_if_stats_changed()
	if _sim == null:
		_tier_label.text = _tier_text(_model.tier)
	_undo_button.disabled = not _model.can_undo()
	for id: String in _item_buttons:
		(_item_buttons[id] as BuildCard).refresh(_card_funds(), _card_tier())
	var compact: bool = get_viewport().get_visible_rect().size.x < 1280.0
	for tid: String in _tab_buttons:
		var first_tier := 99
		for d in _catalog.defs_in_tab(tid):
			first_tier = mini(first_tier, d.tier)
		var tb := _tab_buttons[tid] as BuildTab
		tb.compact = compact
		tb.set_lock(BuildTab.lock_reason_for(first_tier, _model.tier))
	_update_footer()


## Footer: description of the hovered (else the selected) card plus the funds-after-purchase
## preview; falls back to the last status message when nothing is hovered or selected.
func _update_footer() -> void:
	if _status == null or _model == null:
		return
	var shown: FacilityDef = _hover_def
	if shown == null and _active_item != "":
		shown = _catalog.get_def(_active_item)
	if _endgame_card != null:
		_endgame_card.show_for(shown.id if shown != null else "", _focus_floor)
	_status.visible = shown != null or _status_base != ""  # idle: no status line (touch or desktop)
	if shown == null:
		_status.text = _status_base
		_preview_label.text = ""
		return
	if _hover_def == null and _status_base != "":
		_status.text = _status_base
	else:
		_status.text = BuildCard.description_text(shown, tr(shown.name))
	_preview_label.text = BuildCard.funds_preview(_model.funds, shown, BuildCard.resolve_state(_model.funds, _model.tier, shown))


func _card_funds() -> int:
	return _ev_card_state.x if _ev_card_state.x >= 0 else _model.funds


func _card_tier() -> int:
	return _ev_card_state.y if _ev_card_state.y >= 0 else _model.tier


func _on_card_detail(card: BuildCard, mode: int) -> void:
	if _popup != null and _model != null:
		_popup.right_limit = _ruler.position.x - LayoutMetrics.GAP if _ruler != null and _ruler.visible else INF
		_popup.show_for(card, mode, _card_tier(), _theme, _tray_top_y())


func _on_card_detail_hide(card: BuildCard) -> void:
	if _popup != null and _popup.mode == CardDetailPopup.Mode.HOVER and _popup.shown_card() == card:
		_popup.close()


## Evidence only (additive, no main.gd change): `--evidence-card-popup=<facility id>` opens that
## card's tab and its pinned detail popup shortly after boot. Does nothing without the flag.
func _apply_evidence_popup_args(args: PackedStringArray) -> void:
	for a in args:
		if a.begins_with("--evidence-card-state="):  # funds,tier: cards show SHORT / NEW / locked for it
			var p := a.substr("--evidence-card-state=".length()).split(",")
			if p.size() == 2:
				_ev_card_state = Vector2i(int(p[0]), int(p[1]))
	for a in args:
		if not a.begins_with("--evidence-card-popup="):
			continue
		var id := a.substr("--evidence-card-popup=".length())
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			var def := _catalog.get_def(id)
			if def == null:
				return
			_show_tab(def.tab)
			await get_tree().process_frame
			await get_tree().process_frame
			if _item_buttons.has(id):
				_on_card_detail(_item_buttons[id] as BuildCard, CardDetailPopup.Mode.PINNED))


func _on_card_hover(def: FacilityDef) -> void:
	_hover_def = def
	_update_footer()


func _refresh_highlights() -> void:
	for id: String in _item_buttons:
		(_item_buttons[id] as Button).set_pressed_no_signal(id == _active_item)
	for t: int in _tool_buttons:
		(_tool_buttons[t] as Button).set_pressed_no_signal(t == _active_tool and _active_item == "")
	var tray_open := is_tray_open()
	var active_id := _tab if tray_open else ""
	if active_id != _active_tab_id:
		var old: BuildTab = _tab_buttons.get(_active_tab_id)
		var nt: BuildTab = _tab_buttons.get(active_id)
		if old != null and nt != null and old.is_inside_tree() and nt.is_inside_tree():
			nt.slide_cap_from(old.global_position.x - nt.global_position.x)
		_active_tab_id = active_id
	for id: String in _tab_buttons:
		(_tab_buttons[id] as BuildTab).reduce_motion = reduce_motion
		(_tab_buttons[id] as Button).set_pressed_no_signal(id == active_id)  # active = its tray is open
		(_tab_buttons[id] as BuildTab).sync_active(id == active_id)
	_update_placing_tag()


# --- Milestone 2: simulation binding -------------------------------------------------------

## Binds the top bar to a Simulation: clock (day, time, weekday/weekend), quarter, population,
## speed buttons (pause, then each non-zero config speed) and a dismissable quarter-settlement
## toast. Call once, after setup(). Keys: Space toggles pause, 1/2/3 pick the 1st/2nd/3rd
## non-zero speed. The HUD only calls sim.set_speed(); it never mutates other sim state.
func bind_simulation(sim: Simulation) -> void:
	if _top_row == null:
		push_warning("Hud.bind_simulation called before setup(); ignoring")
		return
	_sim = sim
	if _minimap != null:
		_minimap.bind_sim(sim)
	if _endgame_card != null:
		_endgame_card.setup_sim(sim)
	_last_speed = sim.speed()
	_last_run_speed = sim.config.default_speed
	_speed_before_pause = sim.config.default_speed
	_refresh_legend()
	_clock_label = Label.new()
	_clock_label.theme_type_variation = ThemeBuilder.HUD_CLOCK
	_quarter_label = Label.new()
	_quarter_label.theme_type_variation = ThemeBuilder.HUD_CAPTION
	_make_inspectable(_clock_label, &"clock")
	_clock_label.add_theme_font_size_override("font_size", 14)
	_clock_label.add_theme_color_override("font_color", ThemeTokens.CREAM)
	_clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_quarter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zone_centre.add_child(_clock_label)
	_zone_centre.add_child(_quarter_label)
	_zone_centre.move_child(_clock_label, 0)  # date, then speeds, then the lift overlay toggle
	_zone_centre.move_child(_quarter_label, 1)
	var speeds := HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 4)
	for s: int in sim.config.speeds:
		var b := Button.new()
		b.theme_type_variation = ThemeBuilder.HUD_BUTTON
		b.text = HudFormat.speed_label(s, sim.config.default_speed)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE  # keep Space for the pause shortcut
		b.tooltip_text = tr(HudFormat.speed_tooltip(s, sim.config.real_seconds_per_day, sim.config.default_speed))
		b.pressed.connect(_choose_speed.bind(s))
		var sp_icon := UiIcons.texture(_speed_icon_id(s, sim.config.default_speed), SPEED_ICON_PX)
		if sp_icon != null:  # the text stays: shape and word both carry the speed
			b.icon = sp_icon
			b.set_meta("chrome_icon", sp_icon)
			b.add_theme_constant_override("icon_max_width", SPEED_ICON_PX)
		speeds.add_child(b)
		_speed_buttons[s] = b
	_speed_cycle = Button.new()
	_speed_cycle.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_speed_cycle.focus_mode = Control.FOCUS_NONE
	_speed_cycle.visible = false
	_speed_cycle.pressed.connect(_cycle_speed)
	speeds.add_child(_speed_cycle)
	_zone_centre.add_child(speeds)
	_speed_box = speeds
	_zone_centre.move_child(speeds, 2)
	_pad_l = Control.new()
	_pad_r = Control.new()
	for pad: Control in [_pad_l, _pad_r]:
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.visible = false
	_zone_centre.add_child(_pad_l)
	_zone_centre.move_child(_pad_l, 0)
	_zone_centre.add_child(_pad_r)
	_clock_label.minimum_size_changed.connect(_center_speed_cluster, CONNECT_DEFERRED)
	_style_top_controls()
	_build_toast()
	_build_tier_ui()
	sim.tier_changed.connect(_on_tier_changed)
	sim.speed_changed.connect(func(_s: int) -> void: _sim_dirty = true)
	sim.minute_ticked.connect(func(_m: int) -> void: _sim_dirty = true)
	sim.quarter_settled.connect(_on_quarter_settled)
	sim.person_spawned.connect(func(_u: int) -> void: _sim_dirty = true)
	sim.person_removed.connect(func(_u: int) -> void: _sim_dirty = true)
	set_process(true)
	_refresh_sim()


## Shows the inspector line for a placement in the status label (no-op until bound).
## Connect BuildController.selection_changed to this; pass null to clear.
func inspect_placement(p: TowerModel.Placement) -> void:
	facility_selected.emit(-1 if p == null else p.uid)
	if p == null:
		set_status("")
		return
	set_status(facility_text(p))


## Inspector text for a placement, or "" when the sim has no state for it yet.
func facility_text(p: TowerModel.Placement) -> String:
	if _sim == null:
		return ""
	var fs: FacilityState = _sim.facility_state(p.uid)
	if fs == null:
		return ""
	var avg: float = _avg_stress(fs)
	var scores := HudFormat.cause_scores(fs, _sim.config.wait_rate, _sim.config.unreachable_stress)
	var def := _catalog.get_def(p.def_id)
	return HudFormat.facility_line(tr(def.name) if def != null else p.def_id, fs, avg, scores,
			FacilitySim.from_def(def).has_tenants() if def != null else true, _sim.clock.minute)


func _avg_stress(fs: FacilityState) -> float:
	var total := 0.0
	var t: float = _sim.clock.time_minutes()
	for uid: int in fs.tenants:
		var person: Person = _sim.person(uid)
		if person != null:
			total += _sim.current_stress(person, t)
	return total / fs.tenants.size() if not fs.tenants.is_empty() else 0.0


## Info Dictionary for FacilityInspector.show_info(): only keys the model or sim really has (no invented
## numbers). Empty when the placement or its state is unknown.
func facility_info(p: TowerModel.Placement) -> Dictionary:
	var def := _catalog.get_def(p.def_id) if _catalog != null else null
	if def == null or _sim == null:
		return {}
	var fs: FacilityState = _sim.facility_state(p.uid)
	var fsim := FacilitySim.from_def(def)
	var info := {"name": tr(def.name), "grade": "grey",
			"location": "%s  |  %s" % [tr("Floor %s") % TowerGrid.floor_label(p.cell.y), HudFormat.size_text(p.width, p.floors_tall)]}
	if fsim.upkeep_per_quarter > 0:
		info["upkeep"] = fsim.upkeep_per_quarter
	if fsim.rent_per_quarter > 0 and _model.rent_level_applies(p.uid):
		info["income"] = roundi(float(fsim.rent_per_quarter) * _sim.rent_income(p.uid))
	_add_utility_info(info, p, def)
	if fs == null:
		return info
	info["grade"] = HudFormat.grade_name(fs.grade)
	info["detail"] = facility_text(p)
	if fsim.has_tenants():
		if fsim.occupants > 0:
			info["occupancy_now"] = fs.tenants.size()
			info["occupancy_max"] = fsim.occupants
		if not fs.tenants.is_empty():
			var avg := _avg_stress(fs)
			if avg >= 0.5:  # a flat 0 means nothing has accrued: omit rather than show a fake zero
				info["stress"] = avg
			info["people"] = fs.tenants.size()
		if fs.grade != FacilityState.Grade.GREY:
			info["service"] = fs.last_service
	else:
		info["visits_served"] = fs.served
		info["visits_total"] = fs.served + fs.turned_away
	if fs.grade in [FacilityState.Grade.AMBER, FacilityState.Grade.RED]:
		var cause := HudFormat.top_cause(HudFormat.cause_scores(fs, _sim.config.wait_rate, _sim.config.unreachable_stress))
		if cause != "":
			info["problem"] = "Main cause of stress: %s." % cause
		elif fs.status_text(_sim.clock.minute) != "":
			info["problem"] = fs.status_text(_sim.clock.minute)
	return info


## Adds the Power/Water rows of a room that draws them, or the load line of a plant, to `info` (04-ux s3.2).
## Only when utilities.enforce is on or the Lines overlay is armed, so enforce=false towers are unchanged.
func _add_utility_info(info: Dictionary, p: TowerModel.Placement, def: FacilityDef) -> void:
	var svc: UtilityService = _sim.utilities
	if not UtilityTags.should_show(svc.cfg.enforce, _utility_view or _active_tool == BuildController.Tool.LINES):
		return
	for u: String in svc.cfg.utilities:
		if svc.draws(p.uid, u):
			info["util_" + u] = str(UtilityTags.room_row(svc.state(p.uid, u), u)["value"])
	var use: Dictionary = svc.plant_usage(p.uid)
	if not use.is_empty():
		info["plant_load"] = UtilityTags.plant_text(tr(def.name), int(use["load"]), int(use["capacity"]))


func _process(_delta: float) -> void:
	poll_camera()
	if _sim_dirty:
		_sim_dirty = false
		_refresh_sim()


func _refresh_sim() -> void:
	if _sim == null:
		return
	var c: SimClock = _sim.clock
	_clock_label.text = HudFormat.clock_short(c.day(), c.minute_of_day(), c.is_weekend()) if _date_short \
			else HudFormat.clock_line(c.day(), c.minute_of_day(), c.is_weekend())
	_quarter_label.text = HudFormat.quarter_label(c.quarter())
	_pop_label.text = "%d" % _sim.population()
	var prog: Dictionary = _sim.tier_progress()
	_tier_label.text = _tier_text(_sim.tier())
	_refit_if_stats_changed()
	_tier_label.tooltip_text = tr(HudFormat.tier_tooltip(prog))
	_tier_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_tier_bar.value = HudFormat.tier_meter_fraction(prog)
	if _report.visible:
		_refresh_report(prog)
	if _fin.visible:
		_refresh_finance()
	_refresh_inspector()
	if _compact:
		_refresh_report_tooltip()
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).set_pressed_no_signal(s == _sim.speed())
	_refresh_speed_cycle()
	_note_speed(_sim.speed())


## Compact bar: steps to the next running speed (wrapping; from pause, the first one).
func _cycle_speed() -> void:
	if _sim == null:
		return
	var running: Array[int] = []
	for s: int in _speed_buttons:
		if s != 0:
			running.append(s)
	if running.is_empty():
		return
	var i: int = running.find(_sim.speed() if _sim.speed() != 0 else _last_run_speed)
	if _sim.speed() == 0:
		i = running.find(_last_run_speed)
	_choose_speed(running[(i + 1) % running.size()])


## Caption and highlight of the cycling button: the current speed, or the last one while paused.
func _refresh_speed_cycle() -> void:
	if _speed_cycle == null or _sim == null:
		return
	var rank := 0
	var cur := 0
	for s: int in _speed_buttons:
		if s == 0:
			continue
		rank += 1
		if s == _sim.speed():
			cur = rank
	if _sim.speed() != 0:
		_last_run_speed = _sim.speed()
	_speed_cycle.text = HudFormat.speed_label(_last_run_speed, _sim.config.default_speed)
	_speed_cycle.tooltip_text = tr("Tap to change speed")
	_speed_cycle.modulate = Color.WHITE if cur > 0 else Color(1, 1, 1, 0.6)


func _choose_speed(s: int) -> void:
	if _sim == null:
		return
	var act := &"toggle_pause" if s == 0 else &"set_speed"
	if not _allow(act, HudTargets.speed_id(s)):
		_refresh_sim()  # put the toggle highlight back
		return
	if s != 0:
		_speed_before_pause = s
	_sim.set_speed(s)
	_refresh_sim()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	# Esc: placing or a tool armed cancels that first (BuildController); otherwise it slides the tray down.
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE and is_tray_open() \
			and _active_item == "" and _active_tool == BuildController.Tool.INSPECT:
		close_tray()
		_release_tab_focus()
		get_viewport().set_input_as_handled()
		return
	if k != null and k.pressed and not k.echo and InputActions.pressed(event, &"show_help"):
		_request_help()
		get_viewport().set_input_as_handled()
		return
	if k != null and k.pressed and not k.echo and (k.shift_pressed != k.alt_pressed) and not k.ctrl_pressed \
			and not k.meta_pressed and k.keycode >= KEY_1 and k.keycode <= KEY_9:
		if _choose_by_digit(k.keycode - KEY_1, k.alt_pressed):
			get_viewport().set_input_as_handled()
			return
	if k != null and k.pressed and not k.echo and InputActions.pressed(event, &"toggle_report") \
			and _report_button != null:
		_report_button.button_pressed = not _report_button.button_pressed
		_on_report_pressed()
		get_viewport().set_input_as_handled()
		return
	if k != null and k.pressed and not k.echo and InputActions.pressed(event, &"toggle_finance") \
			and _fin_button != null:
		if _allow(&"toggle_finance_report", &"hud.top.finance"):
			set_finance_report(not _fin.visible)
		get_viewport().set_input_as_handled()
		return
	if k != null and k.pressed and not k.echo and InputActions.pressed(event, &"toggle_lift_overlay") \
			and _lift_button != null:
		_lift_button.button_pressed = not _lift_button.button_pressed
		_on_lift_overlay_pressed()
		get_viewport().set_input_as_handled()
		return
	if k != null and k.pressed and not k.echo and InputActions.pressed(event, &"toggle_lines"):
		var want: int = BuildController.Tool.INSPECT if (_utility_view or _active_tool == BuildController.Tool.LINES) else BuildController.Tool.LINES
		if _allow(&"choose_tool", &"hud.tools.lines"):
			tool_chosen.emit(want)
		get_viewport().set_input_as_handled()
		return
	if _sim == null or k == null or not k.pressed or k.echo:
		return
	var nonzero: Array[int] = []
	for s: int in _sim.config.speeds:
		if s != 0:
			nonzero.append(s)
	var idx: int = -1
	for i: int in 5:
		if InputActions.pressed(event, StringName("speed_%d" % (i + 1))):
			idx = i
	if InputActions.pressed(event, &"speed_pause"):
		_choose_speed(_speed_before_pause if _sim.speed() == 0 else 0)
	elif idx >= 0 and idx < mini(5, nonzero.size()):
		_choose_speed(nonzero[idx])
	else:
		return
	get_viewport().set_input_as_handled()


## A tap (press and release within TAP_SLOP, never a drag or pan) on the world outside the tray and strip
## slides an open tray down (spec 3.6). Events the HUD or the camera consumed never get here.
func _unhandled_input(event: InputEvent) -> void:
	if _tray == null or not _tray.is_open():
		_tap_down = false
		return
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT or InputModeService.is_emulated_mouse(event):
			return
		pos = mb.position
		pressed = mb.pressed
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.index != 0:
			return
		pos = st.position
		pressed = st.pressed
	else:
		return
	if pressed:
		_tap_start = pos
		_tap_down = not blocks_point(pos)
	elif _tap_down:
		_tap_down = false
		var placing := _active_item != "" and _active_tool == BuildController.Tool.PLACE
		if BuildTray.world_tap_closes(true, pos.distance_to(_tap_start) > TAP_SLOP, placing):
			close_tray()
			_release_tab_focus()


## Shift+N opens tab N, Alt+N picks card N of the open tab (same gates as a click). The plain
## digits stay with the speed keys. True when a tab or card was chosen.
func _choose_by_digit(idx: int, card: bool) -> bool:
	if card:
		var defs := _catalog.defs_in_tab(_tab)
		if idx >= defs.size() or defs[idx].tier > _model.tier:
			return false
		if _allow(&"choose_item", StringName(HudTargets.ITEM_PREFIX + String(defs[idx].id))):
			item_chosen.emit(defs[idx].id)
		return true
	if idx >= _catalog.tabs.size():
		return false
	_on_tab_pressed(String(_catalog.tabs[idx]["id"]), false)
	return true


func _build_toast() -> void:
	_toast_stack = VBoxContainer.new()
	_toast_stack.theme = _theme
	_toast_stack.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast_stack.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_stack.offset_top = 68.0  # below the top bar
	_toast_stack.offset_right = -8.0  # small margin from the window edge
	_toast_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_stack)
	_toast = PanelContainer.new()
	_toast.theme_type_variation = ThemeBuilder.HUD_TOAST
	_toast.mouse_filter = Control.MOUSE_FILTER_STOP
	_toast.visible = false
	_toast.mouse_entered.connect(_pointer_entered)
	_toast.mouse_exited.connect(_pointer_exited)
	var col := VBoxContainer.new()
	_toast.add_child(col)
	_toast_label = Label.new()
	_toast_label.theme_type_variation = ThemeBuilder.HUD_PAPER_LABEL
	col.add_child(_toast_label)
	var dismiss := Button.new()
	dismiss.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	dismiss.text = tr("Dismiss")
	dismiss.custom_minimum_size.y = LayoutMetrics.TOUCH_TARGET_PX
	dismiss.focus_mode = Control.FOCUS_ALL
	dismiss.pressed.connect(_dismiss_toast)
	col.add_child(dismiss)
	_toast_stack.add_child(_toast)


func _on_quarter_settled(quarter: int, ledger: Ledger) -> void:
	var lines := PackedStringArray([tr("Quarter %d settled") % (quarter + 1)])
	for l: String in HudFormat.ledger_lines(ledger):
		lines.append(l)
	_toast_label.text = HudFormat.JEWEL_OK + " " + "\n".join(lines)
	_toast.visible = true
	_sim_dirty = true
	if _fin != null and _fin.visible:
		_refresh_finance()


func _dismiss_toast() -> void:
	_toast.visible = false
	_pointer_exited()  # a hidden panel never fires mouse_exited


# --- Milestone 3: lifts --------------------------------------------------------------------

## Shows the lift editor for a shaft uid; -1 hides it. Connect BuildController.shaft_selected to this.
func show_shaft(shaft_uid: int) -> void:
	if _model == null:
		return
	if _lift_editor == null:
		_lift_editor = LiftEditor.new()
		_lift_editor.theme = _theme
		_lift_editor.mouse_filter = Control.MOUSE_FILTER_STOP
		_lift_editor.mouse_entered.connect(func() -> void:
			_editor_over = true
			_pointer_entered())
		_lift_editor.mouse_exited.connect(func() -> void:
			if _editor_over:
				_editor_over = false
				_pointer_exited())
		_lift_editor.visibility_changed.connect(func() -> void:
			if not _lift_editor.visible and _editor_over:  # a hidden panel never fires mouse_exited
				_editor_over = false
				_pointer_exited())
		add_child(_lift_editor)
		_lift_editor.setup(_model, _sim)
		_lift_editor.set_target_px(_touch_px)
		_lift_editor.set_touch_mode(_touch)
	if not _shaft_editor_hooked:
		_shaft_editor_hooked = true
		_lift_editor.visibility_changed.connect(func() -> void:
			if not _lift_editor.visible:
				window_closed.emit(&"hud.window.lift_editor"))
	_lift_editor.show_shaft(shaft_uid)


## Sets the overlay toggle (e.g. from a saved option) and emits lift_overlay_toggled when it changes.
func set_lift_overlay(on: bool) -> void:
	if _lift_button == null or _lift_button.button_pressed == on:
		return
	_lift_button.button_pressed = on
	_on_lift_overlay_pressed()


func _build_lift_overlay_ui() -> void:
	_lift_button = Button.new()
	_lift_button.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_lift_button.text = tr("Lift overlay")
	_lift_button.toggle_mode = true
	_lift_button.focus_mode = Control.FOCUS_NONE
	_lift_button.tooltip_text = tr("Show lift waits per floor (L)")
	_lift_button.pressed.connect(_on_lift_overlay_pressed)
	_zone_centre.add_child(_lift_button)
	_style_top_controls()
	_legend = PanelContainer.new()
	_legend.theme = _theme
	_legend.theme_type_variation = ThemeBuilder.HUD_BAR
	_legend.visible = false
	_legend.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_legend.offset_top = LayoutMetrics.TOP_BAR_MIN + LayoutMetrics.GAP
	_legend.offset_left = 8.0
	_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_row = HBoxContainer.new()
	_legend_row.add_theme_constant_override("separation", 8)
	_legend.add_child(_legend_row)
	add_child(_legend)
	_refresh_legend()


func _on_lift_overlay_pressed() -> void:
	if not _allow(&"toggle_lift_overlay", &"hud.lift.button"):
		_lift_button.set_pressed_no_signal(_legend.visible)  # also reverts the L hotkey's flip
		return
	_legend.visible = _lift_button.button_pressed
	lift_overlay_toggled.emit(_lift_button.button_pressed)


## Legend: one swatch per wait band with its letter and range (thresholds come from the sim data).
func _refresh_legend() -> void:
	if _legend_row == null:
		return
	for c in _legend_row.get_children():
		c.queue_free()
	var th: Array[float] = []
	if _sim != null and _sim.lifts != null:
		for w: float in _sim.lifts.cfg.wait_s:  # game s -> screen s at the default speed
			th.append(w / maxf(_sim.config.pace_g, 1.0) if _sim.config.pace_active else w)
	for level: int in range(WAIT_COLORS.size()):
		var item := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.color = WAIT_COLORS[level]
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(sw)
		var l := Label.new()
		l.text = tr(HudFormat.wait_band_text(level, th) if th.size() >= 3 else HudFormat.WAIT_LETTERS[level])
		item.add_child(l)
		_legend_row.add_child(item)


# --- Milestone 4: tier badge, Tower report, award banner ------------------------------------

## True while the Tower report window is open.
func is_tower_report_open() -> bool:
	return _report != null and _report.visible


## Opens or closes the Tower report (same as the button or T).
func set_tower_report(on: bool) -> void:
	if _report_button == null or _report_button.button_pressed == on:
		return
	_report_button.button_pressed = on
	_on_report_pressed()


## Opaque charcoal and brass window frame (HudWindow variation) so report text stays readable over the tower art.
func _opaque_window(panel: PanelContainer) -> void:
	panel.theme = _theme
	panel.theme_type_variation = ThemeBuilder.HUD_WINDOW


func _build_tier_ui() -> void:
	_tier_bar = ProgressBar.new()
	_tier_bar.max_value = 1.0
	_tier_bar.show_percentage = false
	_tier_bar.custom_minimum_size = Vector2(36, 5)  # meter folded into the tier plate's bottom edge
	_tier_bar.size_flags_vertical = Control.SIZE_SHRINK_END
	_tier_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tier_plate.get_child(0).add_child(_tier_bar)
	_report_button = Button.new()
	_report_button.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_report_button.text = tr("Tower report")
	_report_button.toggle_mode = true
	_set_chrome_icon(_report_button, "report")
	_report_button.focus_mode = Control.FOCUS_NONE
	_report_button.tooltip_text = tr("Population and tier progress (T)")
	_report_button.pressed.connect(_on_report_pressed)
	_zone_right.add_child(_report_button)
	_build_finance_ui()
	get_viewport().size_changed.connect(_fit_top_bar)
	_fit_top_bar.call_deferred()
	_report = PanelContainer.new()
	_report.visible = false
	_report.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_report.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_report.offset_top = 52.0
	_report.custom_minimum_size = Vector2(380, 0)
	_opaque_window(_report)
	_report.mouse_filter = Control.MOUSE_FILTER_STOP
	_report.mouse_entered.connect(_pointer_entered)
	_report.mouse_exited.connect(_pointer_exited)
	_report.visibility_changed.connect(func() -> void:
		if not _report.visible:
			_pointer_exited())
	var col := VBoxContainer.new()
	_report.add_child(col)
	var rtitle := Label.new()
	rtitle.text = tr("Tower report")
	rtitle.theme_type_variation = ThemeBuilder.VARIATION_TITLE
	col.add_child(rtitle)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	col.add_child(tabs)
	for tid: String in ["overview", "shortages"]:
		var tb := Button.new()
		tb.theme_type_variation = ThemeBuilder.HUD_BUTTON
		tb.text = tr("Overview") if tid == "overview" else tr("Shortages")
		tb.toggle_mode = true
		_set_chrome_icon(tb, tid)
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size.y = maxf(36.0, _touch_px if _touch else 0.0)
		tb.set_pressed_no_signal(tid == _report_tab)
		tb.pressed.connect(set_report_tab.bind(tid))
		tabs.add_child(tb)
		_report_tab_buttons[tid] = tb
	var rpaper := PanelContainer.new()
	rpaper.theme_type_variation = ThemeBuilder.HUD_PAPER
	col.add_child(rpaper)
	_shortage_scroll = ScrollContainer.new()
	_shortage_scroll.visible = false
	_shortage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shortage_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	rpaper.add_child(_shortage_scroll)
	_shortage_box = VBoxContainer.new()
	_shortage_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shortage_box.add_theme_constant_override("separation", 8)
	_shortage_scroll.add_child(_shortage_box)
	_report_label = RichTextLabel.new()
	_report_label.theme_type_variation = ThemeBuilder.HUD_PAPER_TEXT
	_report_label.bbcode_enabled = true
	_report_label.fit_content = true
	_report_label.mouse_filter = Control.MOUSE_FILTER_STOP  # section headers and requirement rows are [url] links
	_report_label.meta_clicked.connect(_on_report_meta)
	rpaper.add_child(_report_label)
	var close := Button.new()
	close.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	close.text = tr("Close")
	close.pressed.connect(func() -> void: set_tower_report(false))
	col.add_child(close)
	add_child(_report)
	_banner = PanelContainer.new()
	_banner.theme_type_variation = ThemeBuilder.HUD_TOAST
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner.mouse_entered.connect(_pointer_entered)
	_banner.mouse_exited.connect(_pointer_exited)
	var bcol := VBoxContainer.new()
	_banner.add_child(bcol)
	_banner_label = Label.new()
	_banner_label.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD
	bcol.add_child(_banner_label)
	var ok := Button.new()
	ok.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	ok.text = tr("Dismiss")
	ok.pressed.connect(_dismiss_banner)
	bcol.add_child(ok)
	_toast_stack.add_child(_banner)  # stacks with the quarter toast, never overlaps it
	_toast_stack.move_child(_banner, 0)


func _on_report_pressed() -> void:
	if not _allow(&"toggle_tower_report", &"hud.top.report"):
		_report_button.set_pressed_no_signal(_report.visible)  # also reverts the T hotkey's flip
		return
	var was_open := _report.visible
	_report.visible = _report_button.button_pressed
	if _report.visible:
		close_tray()  # a window never shares the screen with the open tray (spec 3.6)
		set_finance_report(false)  # the two windows share one spot
		_refresh_report(_sim.tier_progress())
	if _report.visible:
		_close_card_under_window.call_deferred()
	tower_report_toggled.emit(_report.visible)
	if was_open and not _report.visible:
		window_closed.emit(&"hud.window.tower_report")


## Switches the Tower report tab ("overview" or "shortages"); unknown ids are ignored.
func set_report_tab(tab_id: String) -> void:
	if not _report_tab_buttons.has(tab_id):
		return
	_report_tab = tab_id
	for id: String in _report_tab_buttons:
		(_report_tab_buttons[id] as Button).set_pressed_no_signal(id == tab_id)
	if _report != null and _report.visible and _sim != null:
		_refresh_report(_sim.tier_progress())


## Current Tower report tab id.
func report_tab() -> String:
	return _report_tab


## Rebuilds the Shortages tab rows from `rows` (Simulation.supply_report()); skips an unchanged list.
func _refresh_shortages(rows: Array[Dictionary]) -> void:
	var sig := var_to_str(rows) + ("t" if _touch else "d")
	if sig == _shortage_last_sig:
		return
	_shortage_last_sig = sig
	_shortage_builds += 1
	for c: Node in _shortage_box.get_children():
		_shortage_box.remove_child(c)
		c.queue_free()
	var layout: Array[Dictionary] = HudFormat.shortage_layout(rows, _sim.supply_config.report_rows_max if _sim.supply_config != null else 8)
	if layout.is_empty():
		var empty := HudFormat.shortage_empty_text()
		var title := Label.new()
		title.text = empty[0]
		title.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD
		_shortage_box.add_child(title)
		var body := Label.new()
		body.text = empty[1]
		body.theme_type_variation = ThemeBuilder.HUD_PAPER_LABEL
		_shortage_box.add_child(body)
	for item: Dictionary in layout:
		_shortage_box.add_child(_shortage_row(item["row"] as Dictionary, bool(item["indent"])))
	var vh: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	_shortage_scroll.custom_minimum_size = Vector2(340.0, clampf(maxf(layout.size(), 1) * 134.0, 90.0, maxf(vh - 280.0, 160.0)))


## One Shortages row: chip + need, amount line, affected and reach, fix hint, trend and since day.
func _shortage_row(row: Dictionary, indent: bool) -> Control:
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_left", 22 if indent else 0)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	wrap.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(ShortageChip.new(int(row.get("severity", 0))))
	var name_l := Label.new()
	name_l.text = HudFormat.shortage_need_name(String(row.get("need_id", "")))
	name_l.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD_SMALL
	head.add_child(name_l)
	box.add_child(head)
	var lines: Array[String] = [HudFormat.shortage_amount_line(row),
			"%s. %s" % [HudFormat.shortage_affected_line(row), HudFormat.shortage_reach_line(row)]]
	var cb: String = HudFormat.shortage_caused_by_line(row)
	if cb != "":
		lines.append(cb)
	var build_id: String = String((row.get("fix", {}) as Dictionary).get("build_id", ""))
	var def: FacilityDef = _catalog.get_def(build_id) if _catalog != null and build_id != "" else null
	lines.append(HudFormat.shortage_fix_line(row, tr(def.name) if def != null else ""))
	var trend: String = String(row.get("trend", "flat"))
	lines.append("%s %s. %s" % [HudFormat.shortage_trend_mark(trend), HudFormat.shortage_trend_text(trend),
			HudFormat.shortage_since_text(int(row.get("since_day", 0)))])
	for l: String in lines:
		var lab := Label.new()
		lab.text = l
		lab.theme_type_variation = ThemeBuilder.HUD_PAPER_LABEL
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.custom_minimum_size.x = 280.0
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lab)
	var need: String = String(row.get("need_id", ""))
	if need == "power" or need == "water":
		var show := Button.new()
		show.text = tr("Show")
		show.custom_minimum_size = Vector2(120.0, 48.0)
		show.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		show.pressed.connect(_on_shortage_show.bind(need))
		box.add_child(show)
	return wrap


## Show button: closes the Tower report and asks Main to enter the utility view for `utility`.
func _on_shortage_show(utility: String) -> void:
	set_tower_report(false)
	show_in_utility_view.emit(utility)


func _refresh_report(prog: Dictionary) -> void:
	_label_visibility()
	if _report_tab == "shortages":
		_refresh_shortages(_sim.supply_report())
		return
	var t := "[url=tab:population][b]%s[/b][/url]\n" % tr("Population by role")
	for l: String in HudFormat.population_lines(_sim.last_census()):
		t += l + "\n"
	t += HudFormat.hotel_line(int(_sim.last_census().get("guest", 0)), _sim.dirty_count(),
			_sim.unservable_rooms().size()) + "\n"
	if int(prog["next_tier"]) > 0:
		t += "\n[url=tab:requirements][b]%s -> %s[/b][/url]\n" % [tr(HudFormat.tier_badge(int(prog["tier"]))),
				tr(HudFormat.tier_badge(int(prog["next_tier"])))]
	else:  # Top tier: no "-> max" header, the status line follows directly.
		t += "\n[url=tab:requirements][b]%s[/b][/url]\n" % (tr(HudFormat.tier_badge(int(prog["tier"]))) + " - " + tr("Top tier reached"))
	for r: Dictionary in prog["rows"]:
		var line := tr(HudFormat.requirement_line(r, _sim.config.pace_g if _sim.config.pace_active else 1.0))
		if String(r["id"]) == String(prog["nearest_unmet"]):
			line = "> " + line
		t += "[url=row:%s][color=%s]%s[/color][/url]\n" % [String(r["id"]),
				PAPER_STATUS_COLORS.get(String(r["status"]), "#2E2A24"), line]
	if int(prog["next_tier"]) > 0:
		t += "%s\n" % tr(HudFormat.tier_tooltip(prog))
	t += _complaints_bbcode()
	if _sim.tier() >= 4:
		t += "\n[b]%s[/b]\n" % tr("Landmark")
		t += LandmarkUi.report_bbcode(LandmarkUi.rows_for(_sim), PAPER_STATUS_COLORS["green"], PAPER_STATUS_COLORS["red"])
	var hint := HudFormat.nearest_unmet_text(prog)
	if hint != "":
		t += tr(hint) + "\n"
	# Re-assigning identical text re-parses the label and can drop an in-flight press on a [url] link.
	if t == _report_last_bbcode:
		return
	_report_last_bbcode = t
	_report_text_assigns += 1
	_report_label.text = t


const REPORT_COMPLAINT_ROWS: int = 5  ## Complaint kinds listed in the Tower report before "+N more".


## "Why tenants are unhappy" section of the Tower report (heading included), from the live sim.
func _complaints_bbcode() -> String:
	return Hud.complaints_bbcode(_sim.content_complaints(), _any_room_rated(), PAPER_STATUS_COLORS)


## True when at least one facility has been rated (any grade but grey).
func _any_room_rated() -> bool:
	for p: TowerModel.Placement in _model.placements():
		var fs: FacilityState = _sim.facility_state(p.uid)
		if fs != null and fs.grade != FacilityState.Grade.GREY:
			return true
	return false


## Pure: report section for `rows` (Simulation.content_complaints()). Top REPORT_COMPLAINT_ROWS kinds,
## two lines each: severity marker (!, !!, !!!) + headline (a [url=cx:<first uid>] link) + "N rooms
## (floors a-b)", then "Wants: <hint>"; "+N more" for the rest. `rated` says whether any room is rated:
## without complaints the section reads "Tenants are content." (rated) or "No rooms rated yet.".
static func complaints_bbcode(rows: Array[Dictionary], rated: bool, colors: Dictionary) -> String:
	var t := "\n[b]%s[/b]\n" % TranslationServer.translate("Why tenants are unhappy")
	if rows.is_empty():
		return t + TranslationServer.translate("Tenants are content." if rated else "No rooms rated yet.") + "\n"
	var shown: int = mini(rows.size(), REPORT_COMPLAINT_ROWS)
	for i: int in range(shown):
		var r: Dictionary = rows[i]
		var sev: int = clampi(int(r.get("severity", 1)), 1, 3)
		var col: String = String(colors.get("red" if sev >= 3 else "amber", "#2E2A24"))
		var uids: Array = r.get("uids", []) as Array
		var floors: Array = r.get("floors", []) as Array
		var n: int = int(r.get("count", uids.size()))
		var where := ""
		if not floors.is_empty():
			var a: String = TowerGrid.floor_label(int(floors[0]))
			var b: String = TowerGrid.floor_label(int(floors[floors.size() - 1]))
			where = (TranslationServer.translate("floor %s") % a) if a == b else (TranslationServer.translate("floors %s-%s") % [a, b])
		var count_text: String = TranslationServer.translate("1 room")
		if n != 1:
			count_text = TranslationServer.translate("%d rooms") % n
		var head := "%s %s" % ["!".repeat(sev), String(r.get("headline", ""))]
		if uids.size() > 0:
			head = "[url=cx:%d]%s[/url]" % [int(uids[0]), head]
		t += "[color=%s]%s  %s%s[/color]\n" % [col, head, count_text, (" (%s)" % where) if where != "" else ""]
		t += "[color=%s]%s[/color]\n" % [col, TranslationServer.translate("Wants: %s") % String(r.get("what_they_want", ""))]
	if rows.size() > shown:
		t += TranslationServer.translate("+%d more") % (rows.size() - shown) + "\n"
	return t


func _label_visibility() -> void:
	var sh: bool = _report_tab == "shortages"
	_report_label.visible = not sh
	_shortage_scroll.visible = sh


## Tower report link clicked: "tab:<id>" (section header) or "row:<id>" (requirement row).
func _on_report_meta(meta: Variant) -> void:
	var m := String(meta)
	if m.begins_with("tab:"):
		tower_report_tab.emit(StringName(m.substr(4)))
	elif m.begins_with("row:"):
		requirement_row_inspected.emit(StringName(m.substr(4)))
	elif m.begins_with("cx:"):
		set_tower_report(false)  # the report would cover the jump destination
		focus_facility(int(m.substr(3)))


func _on_tier_changed(new_tier: int, grant: int) -> void:
	_sim.set_speed(0)  # auto-pause so the award is seen
	_banner_label.text = tr(HudFormat.tier_banner(new_tier, grant))
	_banner.visible = true
	_sim_dirty = true
	_refresh_sim()


func _dismiss_banner() -> void:
	_banner.visible = false
	_pointer_exited()


# --- Milestone 4: Finance report ------------------------------------------------------------

## True while the Finance report window is open.
func is_finance_report_open() -> bool:
	return _fin != null and _fin.visible


## Opens or closes the Finance report (same as the button or F). Opening closes the Tower report.
func set_finance_report(on: bool) -> void:
	if _fin == null or _fin.visible == on:
		return
	_fin.visible = on
	_fin_button.set_pressed_no_signal(on)
	if not on:
		window_closed.emit(&"hud.window.finance")
	if on:
		close_tray()  # a window never shares the screen with the open tray (spec 3.6)
		set_tower_report(false)
		_fin_index = -1
		_refresh_finance()
	if on:
		_close_card_under_window.call_deferred()
	finance_report_toggled.emit(on)


## Fits the top bar to the viewport. Narrow-width collapse order (design/ui/topbar-buildbar-redesign.md 2.4),
## each step only while the row's minimum width still exceeds the room: 1 brand hides, 2 date shortens,
## 3 tier plate keeps its numeral and the report buttons become icon discs, 4 population keeps icon and number.
## Funds and the four speed keys are never hidden. Everything is restored by the next call.
func _fit_top_bar() -> void:
	_fit_top_bar_zones()
	_center_speed_cluster()
	# Midline padding is a nicety: never let it push the row past the viewport.
	if _pad_l != null and _top_row != null and is_inside_tree() and _top_row.get_combined_minimum_size().x > get_viewport().get_visible_rect().size.x - TOP_BAR_PAD:
		_pad_l.visible = false
		_pad_r.visible = false


## Funds, population or tier text widened or narrowed the stat plates: re-run the top bar fit (deferred, once per
## frame) so a growing late-game funds value collapses low-priority items instead of pushing the plates off screen.
func _refit_if_stats_changed() -> void:
	if _funds_label == null or _pop_label == null or _tier_label == null:
		return
	var sig := "%s|%s|%s" % [_funds_label.text, _pop_label.text, _tier_label.text]
	if sig == _stats_sig:
		return
	_stats_sig = sig
	if is_inside_tree() and not _refit_queued:
		_refit_queued = true
		_refit_top_bar_now.call_deferred()


func _refit_top_bar_now() -> void:
	_refit_queued = false
	_fit_top_bar()


var _stats_sig: String = ""
var _refit_queued: bool = false


func _fit_top_bar_zones() -> void:
	if _report_button == null or _fin_button == null or not is_inside_tree():
		return
	_apply_compact_top_bar(LayoutMetrics.is_compact(get_viewport().get_visible_rect().size, _touch))
	_set_report_buttons_compact(false)
	_set_top_squeeze(0)
	# Midline padding from the previous fit is stale here and _fit_top_bar re-centres afterwards: measure without it,
	# or its leftover width can push a row that really fits into dropping a stat plate.
	if _pad_l != null and _pad_r != null:
		_pad_l.custom_minimum_size.x = 0.0
		_pad_r.custom_minimum_size.x = 0.0
		_pad_l.visible = false
		_pad_r.visible = false
	var avail := get_viewport().get_visible_rect().size.x - TOP_BAR_PAD
	if _compact:
		_fit_compact_top_bar(avail)
		return
	for step in range(1, TOP_SQUEEZE_STEPS + 2):  # the extra step is the letters-only report buttons
		if _top_row_min_width() <= avail:
			break
		_set_top_squeeze(step)
	# Landscape touch keeps ONE slim row (no two-row phone bar): if equal zones still do not fit, drop the tier
	# meter, then the tier plate, then population, so the centre cluster stays on the midline.
	if _touch:
		# Fold the speed row first, then drop the tier meter: the numeral tier and icon-only population plates stay.
		if _top_row_min_width() > avail:
			_fold_speeds(true)
		# Then the Funds plate drops its caption (value alone, as on the phone bar); _apply_compact_top_bar restores it.
		if _top_row_min_width() > avail and _funds_plate != null:
			_funds_plate.custom_minimum_size.x = LayoutMetrics.funds_plate_w(true)
			(_funds_plate.get_meta("caption") as Control).visible = false
		for extra: Control in [_pop_plate, _tier_plate]:  # the tier meter lives inside the plate and stays visible
			if _top_row_min_width() <= avail:
				break
			if extra != null:
				extra.visible = false
	if _top_row_min_width() > avail:
		_zone_left.custom_minimum_size.x = 0.0
		_zone_right.custom_minimum_size.x = 0.0
	_layout_rail()


const TOP_SQUEEZE_STEPS := 5


## Phone bar fit: measures the row at each collapse level (tier bar, tier plate, population, long date) and
## applies the first that fits (LayoutMetrics.collapse_level); only on real overflow does the centre drift.
func _fit_compact_top_bar(avail: float) -> void:
	var widths: Array = []
	for lv in range(0, TOP_SQUEEZE_STEPS + 1):
		_set_top_squeeze(lv)
		widths.append(_top_row_min_width())
	_set_top_squeeze(LayoutMetrics.collapse_level(avail, widths))
	if _top_row_min_width() > avail:
		_zone_left.custom_minimum_size.x = 0.0
		_zone_right.custom_minimum_size.x = 0.0
	_layout_rail()


## Pads the centre zone so the speed-button cluster itself sits on the zone's (and screen's) midline:
## the date sits left of it and the lift toggle right of it, so the lighter side is padded to match.
func _center_speed_cluster() -> void:
	if _pad_l == null or _speed_box == null or not is_instance_valid(_zone_centre):
		return
	var sep := float(_zone_centre.get_theme_constant("separation"))
	var before := 0.0
	var after := 0.0
	var seen := false
	for c in _zone_centre.get_children():
		if c == _pad_l or c == _pad_r:
			continue
		if c == _speed_box:
			seen = true
			continue
		var cc := c as Control
		if cc == null or not cc.visible:
			continue
		var w := cc.get_combined_minimum_size().x + sep
		if seen:
			after += w
		else:
			before += w
	if _speeds_folded and _speed_buttons.has(0):
		# Folded row = pause + one cycling button: bias by half a button so the pair and the cycling button
		# both stay near the midline.
		before += ((_speed_buttons[0] as Control).get_combined_minimum_size().x + sep) * 0.5
	_pad_l.custom_minimum_size.x = maxf(0.0, after - before - sep)
	_pad_r.custom_minimum_size.x = maxf(0.0, before - after - sep)
	_pad_l.visible = _pad_l.custom_minimum_size.x > 0.0
	_pad_r.visible = _pad_r.custom_minimum_size.x > 0.0



## Horizontal room the bar panel itself uses (12 px padding and 2 px border per side, plus slack).
const TOP_BAR_PAD := 32.0


## Minimum width of the whole row with the outer zones balanced.
func _top_row_min_width() -> float:
	_balance_zones()
	return _top_row.get_combined_minimum_size().x


## Applies collapse steps 1..`level` (0 restores the full bar). In the compact bar the phone path owns hiding.
func _set_top_squeeze(level: int) -> void:
	_brand_squeezed = level >= 1 and not _compact
	_date_short = level >= 2 or _compact
	_tier_short = level >= 3 or _compact
	var pop_cap: Control = _pop_plate.get_meta("caption") if _pop_plate != null else null
	if pop_cap != null:
		pop_cap.visible = not (level >= 4 or _compact)
	# Stat-plate icons are decoration next to the captions/values: they yield with the caption (step 4).
	for pl: Control in [_funds_plate, _pop_plate, _tier_plate]:
		if pl != null and pl.has_meta("plate_icon"):
			(pl.get_meta("plate_icon") as Control).visible = not (level >= 4 or _compact)
	if _pop_plate != null:
		_pop_plate.custom_minimum_size.x = 60.0 if (level >= 4 or _compact) else 72.0
	if not _compact:
		# Step 4 also drops the Funds caption (value alone, as on the phone bar): it frees ~60 px so the
		# report buttons keep their words ("Tower", "Finance") at 1280 wide instead of falling to "T"/"F".
		if _funds_plate != null:
			(_funds_plate.get_meta("caption") as Control).visible = level < 4
		_tighten_speed_buttons(level >= 5)
		if _brand != null:
			_brand.visible = not _brand_squeezed and not (_touch and _is_portrait())
		for d: Control in [_quarter_label]:
			if d != null:
				d.visible = not _date_short
		_set_report_buttons_compact(level >= 3, level > TOP_SQUEEZE_STEPS)
	else:
		# Phone bar: menu, clock (short form), speeds and funds always stay; drop tier bar, tier plate, population.
		_tier_bar.visible = level < 1
		_tier_plate.visible = level < 2
		_pop_plate.visible = level < 3
		_clock_label.visible = true
		_quarter_label.visible = false
		_set_report_buttons_compact(true)
	_refresh_date_tier_text()


## Squeeze step 5: trims the horizontal padding of the speed buttons (the speed row is the widest part of
## the centre cluster). Restored by the next call with `on` false.
func _tighten_speed_buttons(on: bool) -> void:
	var states: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]
	for s: int in _speed_buttons:
		var b := _speed_buttons[s] as Button
		# Tight bar: the speed icons go (the word stays) before the report words do.
		if b.has_meta("chrome_icon") and b.text != "":
			b.icon = null if on else b.get_meta("chrome_icon")
		for st: StringName in states:
			if on:
				var sb := b.get_theme_stylebox(st).duplicate() as StyleBox
				sb.content_margin_left = 6.0
				sb.content_margin_right = 6.0
				b.add_theme_stylebox_override(st, sb)
			else:
				b.remove_theme_stylebox_override(st)


## Last resort on landscape touch (48 px targets): folds the speed row into pause plus the one cycling
## button, as the phone bar does. Restored by the next call with `on` false.
func _fold_speeds(on: bool) -> void:
	_speeds_folded = on
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).visible = not (on and s != 0)
	if _speed_cycle != null:
		_speed_cycle.visible = on
		if on:
			_speed_cycle.custom_minimum_size = Vector2(maxf(_touch_px, 48.0), maxf(_touch_px, 48.0))
		_refresh_speed_cycle()


## Re-renders the labels whose short form depends on the squeeze level.
func _refresh_date_tier_text() -> void:
	if _sim != null and _clock_label != null:
		var c: SimClock = _sim.clock
		_clock_label.text = HudFormat.clock_short(c.day(), c.minute_of_day(), c.is_weekend()) if _date_short \
				else HudFormat.clock_line(c.day(), c.minute_of_day(), c.is_weekend())
	if _tier_label != null and _model != null:
		_tier_label.text = _tier_text(_sim.tier() if _sim != null else _model.tier)


## Tier plate text: "Tier II", or just the numeral when the bar is squeezed.
func _tier_text(tier: int) -> String:
	var full := tr(HudFormat.tier_badge(tier))
	return HudFormat.tier_badge(tier).trim_prefix("Tier ") if _tier_short else full


## Compact (phone) top bar: icon-only speed buttons, a narrower ellipsized Funds plate, and the secondary
## pills (population, tier, tier meter, date) collapsed into the report buttons' tooltips and windows.
func _apply_compact_top_bar(on: bool) -> void:
	_compact = on
	if _funds_plate != null:
		_funds_plate.custom_minimum_size.x = LayoutMetrics.funds_plate_w(on)
		(_funds_plate.get_meta("caption") as Control).visible = not on  # phone: the value alone, a $ amount needs no caption
	for c: Control in [_pop_plate, _tier_plate, _tier_bar, _quarter_label, _clock_label]:
		if c != null:
			c.visible = not on or c != _quarter_label  # phone bar keeps clock, population, tier; _set_top_squeeze may drop
	if on:
		_zone_left.custom_minimum_size.x = 0.0  # drop the equal-width balance: the phone bar has no left zone
		_zone_right.custom_minimum_size.x = 0.0
	_zone_left.visible = true  # phone bar: only the menu button stays here (help moves to row 2, brand hides)
	var rank := 0
	for s: int in _speed_buttons:
		var b := _speed_buttons[s] as Button
		if s != 0:
			rank += 1
		b.text = HudFormat.speed_glyph(s, rank) if on else HudFormat.speed_label(s, _sim.config.default_speed if _sim != null else 1)
	_fold_speeds(on)  # compact: pause plus the cycling button only
	if _brand != null:
		_brand.visible = not on and not _brand_squeezed and not (_touch and _is_portrait())
	_move_buttons_to_row2(on)
	_refresh_report_tooltip()
	_layout_rail()


func _is_portrait() -> bool:
	if not is_inside_tree():
		return false
	var vp := get_viewport().get_visible_rect().size
	return vp.y > vp.x


## Compact bar only: lift, report and finance buttons live on a second row so row one (help, speeds,
## funds) fits a phone width; the full bar restores them to their original slots in the single row.
func _move_buttons_to_row2(on: bool) -> void:
	if _top_row2 == null:
		return
	var btns: Array[Control] = []
	for b: Control in [_help_button, _lift_button, _report_button, _fin_button]:
		if b != null:
			btns.append(b)
	if on:
		for b in btns:
			var par := b.get_parent() as Control
			if par != null and par != _top_row2:
				_row2_home[b] = [par, b.get_index()]
				par.remove_child(b)
				_top_row2.add_child(b)
	else:
		var back: Array[Control] = []
		for b in btns:
			if b.get_parent() == _top_row2:
				back.append(b)
		back.sort_custom(func(x: Control, y: Control) -> bool: return int(_row2_home[x][1]) < int(_row2_home[y][1]))
		for b in back:
			var home: Array = _row2_home[b]
			_top_row2.remove_child(b)
			(home[0] as Control).add_child(b)
			(home[0] as Control).move_child(b, mini(int(home[1]), (home[0] as Control).get_child_count() - 1))
	_top_row2.visible = on


## Report button tooltip; in the compact bar it carries the population and tier the bar dropped.
func _refresh_report_tooltip() -> void:
	if _report_button == null:
		return
	var base := tr("Population and tier progress (T)")
	if _compact and _model != null:
		var pop := _sim.population() if _sim != null else _model.population()
		var tier := _sim.tier() if _sim != null else _model.tier
		base = "%s\n%s %d, %s" % [base, tr("Population"), pop, tr(HudFormat.tier_badge(tier))]
	_report_button.tooltip_text = base


## Puts the tool rail just below the top bar (LayoutMetrics.rail_top).
func _layout_rail() -> void:
	if _rail == null:
		return
	var bar_bottom: float = 0.0
	if _top_bar != null:
		bar_bottom = _top_bar.position.y + _top_bar.size.y
	_rail.position.y = LayoutMetrics.rail_top(bar_bottom)


func _set_report_buttons_compact(compact: bool, letters: bool = false) -> void:
	# Compact keeps a readable one-word label ("Tower", "Finance"); the old "T"/"F" letters were cryptic.
	# `letters` is the last-resort squeeze step, used only when the row cannot fit with the words.
	# The icon goes first: the word survives at 1280 and wider, letters only on tablet widths (< 1100).
	letters = letters and get_viewport().get_visible_rect().size.x < 1100.0
	var pairs: Array = [[_report_button, "Tower report", "T" if letters else "Tower"], [_fin_button, "Finance report", "F" if letters else "Finance"]]
	for p: Array in pairs:
		var b := p[0] as Button
		if b.has_meta("chrome_icon"):
			b.icon = null if compact else b.get_meta("chrome_icon")
		b.text = tr(p[2]) if compact else tr(p[1])
		b.theme_type_variation = ThemeBuilder.HUD_BUTTON
		var floor_px := maxf(_touch_px if _touch else 0.0, LayoutMetrics.TOP_CONTROL_H)
		b.custom_minimum_size = Vector2(0.0, floor_px)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_finance_ui() -> void:
	_fin_button = Button.new()
	_fin_button.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_fin_button.text = tr("Finance report")
	_fin_button.toggle_mode = true
	_fin_button.focus_mode = Control.FOCUS_NONE
	_fin_button.tooltip_text = tr("Income and costs per quarter (F)")
	_fin_button.pressed.connect(func() -> void:
		if _allow(&"toggle_finance_report", &"hud.top.finance"):
			set_finance_report(_fin_button.button_pressed)
		else:
			_fin_button.set_pressed_no_signal(_fin.visible))
	_zone_right.add_child(_fin_button)
	_style_top_controls()
	_fin = PanelContainer.new()
	_fin.visible = false
	_fin.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_fin.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fin.offset_top = 52.0
	_fin.custom_minimum_size = Vector2(440, 0)
	_opaque_window(_fin)
	_fin.mouse_filter = Control.MOUSE_FILTER_STOP
	_fin.mouse_entered.connect(_pointer_entered)
	_fin.mouse_exited.connect(_pointer_exited)
	_fin.visibility_changed.connect(func() -> void:
		if not _fin.visible:
			_pointer_exited())
	var col := VBoxContainer.new()
	_fin.add_child(col)
	var ftitle := Label.new()
	ftitle.text = tr("Finance report")
	ftitle.theme_type_variation = ThemeBuilder.VARIATION_TITLE
	col.add_child(ftitle)
	var fpaper := PanelContainer.new()
	fpaper.theme_type_variation = ThemeBuilder.HUD_PAPER
	col.add_child(fpaper)
	var fcol := VBoxContainer.new()
	fpaper.add_child(fcol)
	var nav := HBoxContainer.new()
	fcol.add_child(nav)
	_fin_prev = Button.new()
	_fin_prev.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_fin_prev.text = "<"
	_fin_prev.custom_minimum_size = Vector2(LayoutMetrics.TOUCH_TARGET_PX, LayoutMetrics.TOUCH_TARGET_PX)
	_fin_prev.focus_mode = Control.FOCUS_ALL
	_fin_prev.tooltip_text = tr("Earlier quarter")
	_fin_prev.pressed.connect(_fin_step.bind(-1))
	nav.add_child(_fin_prev)
	_fin_heading = Label.new()
	_fin_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fin_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fin_heading.theme_type_variation = ThemeBuilder.HUD_PAPER_HEAD
	nav.add_child(_fin_heading)
	_fin_next = Button.new()
	_fin_next.theme_type_variation = ThemeBuilder.HUD_BUTTON
	_fin_next.text = ">"
	_fin_next.custom_minimum_size = Vector2(LayoutMetrics.TOUCH_TARGET_PX, LayoutMetrics.TOUCH_TARGET_PX)
	_fin_next.focus_mode = Control.FOCUS_ALL
	_fin_next.tooltip_text = tr("Later quarter")
	_fin_next.pressed.connect(_fin_step.bind(1))
	nav.add_child(_fin_next)
	_fin_table = RichTextLabel.new()
	_fin_table.theme_type_variation = ThemeBuilder.HUD_PAPER_TEXT
	_fin_table.bbcode_enabled = true
	_fin_table.fit_content = true
	_fin_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fcol.add_child(_fin_table)
	_fin_staff = RichTextLabel.new()
	_fin_staff.theme_type_variation = ThemeBuilder.HUD_PAPER_TEXT
	_fin_staff.bbcode_enabled = true
	_fin_staff.fit_content = true
	_fin_staff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fcol.add_child(_fin_staff)
	_fin_graph = FinanceGraph.new()
	fcol.add_child(_fin_graph)
	_fin_todate = Label.new()
	_fin_todate.theme_type_variation = ThemeBuilder.VARIATION_INK
	fcol.add_child(_fin_todate)
	var close := Button.new()
	close.theme_type_variation = ThemeBuilder.HUD_GOLD_BUTTON
	close.text = tr("Close")
	close.pressed.connect(func() -> void: set_finance_report(false))
	col.add_child(close)
	add_child(_fin)


func _fin_step(delta: int) -> void:
	var n: int = _sim.ledgers().size()
	var cur: int = n - 1 if _fin_index < 0 else _fin_index
	_fin_index = clampi(cur + delta, 0, maxi(n - 1, 0))
	if _fin_index == n - 1:
		_fin_index = -1
	_refresh_finance()


func _refresh_finance() -> void:
	var all: Array = HudFormat.finance_window(_sim.ledgers(), _sim.prestige.finance_history_quarters)
	var n: int = all.size()
	var idx: int = n - 1 if _fin_index < 0 else clampi(_fin_index, 0, maxi(n - 1, 0))
	_fin_prev.disabled = idx <= 0
	_fin_next.disabled = idx >= n - 1
	_fin_heading.text = tr(HudFormat.finance_heading(all, idx, _sim.prestige.flat_band)) if n > 0 \
			else tr("No closed quarters yet")
	var t := ""
	if n > 0:
		t = "[table=2]"
		for r: Dictionary in HudFormat.finance_rows(all[idx]):
			var label := tr(String(r["label"]))
			match String(r["kind"]):
				"head":
					t += "[cell][b]%s[/b][/cell][cell][/cell]" % label
				"total":
					t += "[cell][b]%s[/b][/cell][cell][b]%s[/b][/cell]" % [label, r["text"]]
				_:
					t += "[cell]  %s[/cell][cell]%s[/cell]" % [label, r["text"]]
		t += "[/table]"
	_fin_table.text = t
	var st := "[table=2]"
	for r: Dictionary in HudFormat.staff_rows(Settlement.staff_split(Settlement.staff_rows(_sim.model))):
		var sl := tr(String(r["label"]))
		match String(r["kind"]):
			"total":
				st += "[cell][b]%s[/b][/cell][cell][b]%s[/b][/cell]" % [sl, r["text"]]
			_:
				st += "[cell]    %s[/cell][cell]%s[/cell]" % [sl, r["text"]]
	_fin_staff.text = st + "[/table]"
	var nets: Array[int] = []
	var labels := PackedStringArray()
	for l: Ledger in all:
		nets.append(l.total_net())
		labels.append(HudFormat.quarter_label(l.quarter))
	var cur_l: Ledger = _sim.current_ledger()
	_fin_graph.set_data(nets, labels, cur_l.total_net(), true)
	_fin_todate.text = HudFormat.to_date_line(_sim.clock.quarter(), cur_l)


# --- Tutorial / guide hooks (design/ui/tutorial-ux-spec.md section 13) ------------------------
# Additive only. The guide layer reads ids, rects and signals; it never touches HUD internals.

## Installs the input gate. The callable receives (action_id: StringName, target_id: StringName) and
## returns allow/deny: a bool, {"allow": bool, "reason": String}, [allow, reason], or a String
## (empty = allow, otherwise the deny reason); see HudTargets.normalize_reply(). It is consulted before
## the HUD applies a player input (buttons and hotkeys alike). A deny shows the reason in the status line.
## Action ids: choose_item, choose_tool, choose_tab, undo, set_speed, toggle_pause, toggle_lift_overlay,
## toggle_tower_report, toggle_finance_report, help. Pass an empty Callable to remove the gate.
func set_input_filter(filter: Callable) -> void:
	_input_filter = filter


## True when the input may proceed. On deny, shows the reason (if any) in the status line.
func _allow(action: StringName, target: StringName) -> bool:
	if not _input_filter.is_valid():
		return true
	var reply := HudTargets.normalize_reply(_input_filter.call(action, target))
	if not reply["allow"]:
		if String(reply["reason"]) != "":
			set_status(String(reply["reason"]))
		return false
	return true


func _tool_target_id(tool: int) -> StringName:
	match tool:
		BuildController.Tool.INSPECT: return &"hud.tools.inspect"
		BuildController.Tool.BULLDOZE: return &"hud.tools.bulldoze"
		BuildController.Tool.PAN: return &"hud.tools.pan"
		BuildController.Tool.MOVE: return &"hud.tools.move"
		BuildController.Tool.LINES: return &"hud.tools.lines"
	return &""


## Tab press (spec 3.6): closed opens the tray, the active tab again closes it, another tab crossfades.
## `toggle` false (Shift+N hotkeys) never closes: the key always means 'show this tab'.
func _on_tab_pressed(tab_id: String, toggle: bool = true) -> void:
	if not _allow(&"choose_tab", StringName(HudTargets.TAB_PREFIX + tab_id)):
		_refresh_highlights()
		return
	var action := BuildTray.tab_action(is_tray_open(), _tab, tab_id)
	if action == BuildTray.TabAction.CLOSE and toggle:
		close_tray()
	else:
		open_tray(tab_id)
	_refresh_highlights()
	tab_chosen.emit(tab_id)
	if toggle and _tab_buttons.has(tab_id) and not (Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_SPACE)):
		(_tab_buttons[tab_id] as Control).release_focus()  # pointer/touch press: keep the tab from holding focus


func _request_help() -> void:
	if _allow(&"help", &"hud.top.help"):
		help_requested.emit()


func _note_speed(speed: int) -> void:
	if speed == _last_speed:
		return
	var was_paused := _last_speed == 0
	_last_speed = speed
	speed_changed.emit(speed)
	if (speed == 0) != was_paused:
		pause_toggled.emit(speed == 0)


## Registers a Control under an id so a not-yet-built part of the HUD (docks, minimap, floor navigator)
## becomes resolvable by get_ui_target() without changing this file. Pass null to unregister.
func register_target(id: StringName, control: Control) -> void:
	if control == null:
		_extra_targets.erase(id)
	else:
		_extra_targets[id] = control


## Resolves a stable `hud.*` id to its Control, or null when it is unknown or not built (yet).
## Build items resolve only while their tab is open; use get_reveal_path() to open it first.
func get_ui_target(id: StringName) -> Control:
	var all := _target_controls(id)
	return null if all.is_empty() else all[0]


## All controls behind an id (e.g. date = clock plus quarter label); empty when not built.
func _target_controls(id: StringName) -> Array[Control]:
	var out: Array[Control] = []
	var c: Control = null
	if _extra_targets.has(id):
		c = _extra_targets[id] as Control
		if is_instance_valid(c):
			out.append(c)
		return out
	var tab := HudTargets.tab_id_of(id)
	var item := HudTargets.item_id_of(id)
	var speed := HudTargets.speed_of(id)
	if tab != "":
		c = _tab_buttons.get(tab) as Control
	elif item != "":
		c = _item_buttons.get(item) as Control
	elif speed >= 0:
		c = _speed_buttons.get(speed) as Control
		if _speeds_folded and speed != 0 and _speed_cycle != null:
			c = _speed_cycle  # the speed row is folded into the cycle button
	else:
		match String(id):
			"hud.top.menu": c = _menu_button
			"hud.top.help": c = _help_button
			"hud.top.date":
				for d: Control in [_clock_label, _quarter_label]:
					if d != null:
						out.append(d)
				return out
			"hud.top.speed": c = _speed_box
			"hud.top.funds": c = _funds_label
			"hud.top.population": c = _pop_label
			"hud.top.prestige":
				for d: Control in [_tier_plate, _tier_bar]:
					if d != null:
						out.append(d)
				return out
			"hud.top.report": c = _report_button
			"hud.top.finance": c = _fin_button
			"hud.tools.inspect": c = _tool_buttons.get(BuildController.Tool.INSPECT) as Control
			"hud.tools.bulldoze": c = _tool_buttons.get(BuildController.Tool.BULLDOZE) as Control
			"hud.tools.pan": c = _tool_buttons.get(BuildController.Tool.PAN) as Control
			"hud.tools.move": c = _tool_buttons.get(BuildController.Tool.MOVE) as Control
			"hud.tools.lines": c = _tool_buttons.get(BuildController.Tool.LINES) as Control
			"hud.tools.overlays", "hud.lift.button": c = _lift_button
			"hud.tools.undo": c = _undo_button
			"hud.window.tower_report": c = _report
			"hud.window.finance": c = _fin
			"hud.window.lift_editor": c = _lift_editor
			"hud.status": c = _status
			"hud.toast": c = _toast_stack
			_: c = null  # docks, redo: not built yet
	if c != null and is_instance_valid(c):
		out.append(c)
	return out


## Global (screen) rect of a target, the union for multi-node ids; Rect2() when not built.
## Computed on demand, so it is always current after a resize.
func get_target_rect(id: StringName) -> Rect2:
	var rect := Rect2()
	var first := true
	for c in _target_controls(id):
		rect = c.get_global_rect() if first else rect.merge(c.get_global_rect())
		first = false
	return rect


## True when the target exists, is visible in the tree and has a non-empty rect.
func is_target_visible(id: StringName) -> bool:
	var all := _target_controls(id)
	if all.is_empty():
		return false
	for c in all:
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or c.size.y <= 0.0:
			return false
	return true


## Ids to open first so the target becomes visible, outermost first: the build tab for an item or
## a tab other than the open one, the report button for its window, the dock handle for dock content.
## Empty when the target needs no reveal (or is unknown).
func get_reveal_path(id: StringName) -> Array[StringName]:
	var path: Array[StringName] = []
	var item := HudTargets.item_id_of(id)
	if item != "" and _catalog != null:
		var def := _catalog.get_def(item)
		# The card is only visible while the tray is open on its tab (closed: the tab press opens it).
		if def != null and (def.tab != _tab or not is_tray_open()):
			path.append(StringName(HudTargets.TAB_PREFIX + def.tab))
		return path
	match String(id):
		"hud.window.tower_report":
			if not is_tower_report_open():
				path.append(&"hud.top.report")
		"hud.window.finance":
			if not is_finance_report_open():
				path.append(&"hud.top.finance")
		"hud.minimap", "hud.floor_nav":
			if _extra_targets.has(&"hud.dock.right.handle") and not is_target_visible(id):
				path.append(&"hud.dock.right.handle")
	return path


## Screen position of the centre of a tower cell, via the same canvas transform the camera drives.
func world_to_screen(cell: Vector2i) -> Vector2:
	var centre := TowerGrid.cell_to_world(cell) + Vector2(TowerGrid.CELL_W, TowerGrid.FLOOR_H) * 0.5
	return get_viewport().get_canvas_transform() * centre


## Screen rect of the placement ghost: the active build item's footprint under the mouse, or Rect2()
## (zero size) when no item is armed, the pointer is over the HUD or the catalog is not set up.
## Recomputed from the hover cell with the controller's own rule (facilities centre on the cursor);
## it does not read TowerView's preview, so it also works before the first preview is drawn.
func placement_ghost_rect() -> Rect2:
	if _catalog == null or _active_item == "" or _active_tool != BuildController.Tool.PLACE or _over_count > 0:
		return Rect2()
	var def := _catalog.get_def(_active_item)
	if def == null:
		return Rect2()
	var ct := get_viewport().get_canvas_transform()
	var hover := TowerGrid.world_to_cell(ct.affine_inverse() * get_viewport().get_mouse_position())
	var cell := hover if def.is_structure() else Vector2i(hover.x - def.width / 2, hover.y)
	var w := 1 if def.is_structure() else def.width
	var h := 1 if def.is_structure() else def.floors_tall
	var top_left := ct * TowerGrid.cell_to_world(Vector2i(cell.x, cell.y + h - 1))
	return Rect2(top_left, ct.basis_xform(Vector2(w * TowerGrid.CELL_W, h * TowerGrid.FLOOR_H)))


## Emits camera_moved when the visible world rect changed since the last call. Runs every frame from
## _process; callable directly (tests, or after a programmatic camera jump).
func poll_camera() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var rect := vp.get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, vp.get_visible_rect().size)
	if not rect.is_equal_approx(_last_camera_rect):
		_last_camera_rect = rect
		camera_moved.emit(rect)
		var cam_floor: int = FloorRuler.centre_floor(rect)
		if cam_floor != _last_cam_floor:
			_last_cam_floor = cam_floor
			set_focus_floor(cam_floor)


## Call after the build controller placed a facility (main.gd owns that event; it is not visible to the HUD).
## Emits placement_committed. Not wired yet: main.gd (or the tower code) should call it.
func notify_placement_committed(def_id: String, cell: Vector2i, floor: int) -> void:
	placement_committed.emit(def_id, cell, floor)


## Call when a placement attempt failed; reason is the player-facing text (TowerModel.result_text).
func notify_placement_rejected(def_id: String, reason: String) -> void:
	placement_rejected.emit(def_id, reason)


## Call when a dock collapses or expands (docks are not built yet). side is &"left" or &"right".
func notify_dock_toggled(side: StringName, collapsed: bool) -> void:
	dock_toggled.emit(side, collapsed)


## Call when the player selects a person (the people view owns that input; the HUD cannot see it, so this is
## the hook). tint is StressModel.Tint; -1 looks it up from the bound simulation (calm when unknown).
func notify_person_selected(uid: int, tint: int = -1) -> void:
	if tint < 0:
		tint = StressModel.Tint.CALM
		if _sim != null:
			var p: Person = _sim.person(uid)
			if p != null:
				tint = int(_sim.stress.tint(_sim.current_stress(p, _sim.clock.time_minutes())))
	person_selected.emit(uid, tint)


## Call when the tutorial's Continue control is pressed (the coach panel has no Continue button yet).
func notify_continue_pressed() -> void:
	continue_pressed.emit()


var _view_uid: int = -1  ## Placement the inspector is timing, -1 when none.
var _view_def: String = ""
var _rent_panel: RentPanel
var _inspector: FacilityInspector
var _inspected_uid: int = -1
var _controller_bound: bool = false

## M5 inspector: builds the FacilityInspector (themed panel; the RentPanel is embedded in it) and shows it
## whenever a facility is selected through inspect_placement() or long-pressed in the world. Call once after
## bind_simulation(). Also hooks BuildController.inspect_card_requested when a BuildController is found
## among the Hud's siblings (see bind_build_controller).
func attach_rent_panel() -> RentPanel:
	if _rent_panel == null:
		_rent_panel = RentPanel.new()
		_inspector = FacilityInspector.new()
		_inspector.theme = _theme
		_inspector.mouse_entered.connect(_pointer_entered)
		_inspector.mouse_exited.connect(_pointer_exited)
		_inspector.closed.connect(_on_inspector_closed)
		add_child(_inspector)
		_inspector.embed_rent_panel(_rent_panel)
		_build_inspect_card()
		register_target(&"hud.inspector", _inspector)
		facility_selected.connect(_rent_panel.show_for)
		facility_selected.connect(_on_facility_selected)
		get_viewport().size_changed.connect(_layout_inspector)
		if _bottom_bar != null:
			_bottom_bar.resized.connect(_layout_inspector)
	_rent_panel.bind(_sim, _catalog)
	var parent := get_parent()
	if parent != null and not _controller_bound:
		for n: Node in parent.get_children():
			if n is BuildController:
				bind_build_controller(n as BuildController)
				break
	return _rent_panel


## Connects a controller's long-press request to the inspector (idempotent). Needs no controller edits:
## main.gd also routes the signal to show_cell_card, which defers to the inspector.
## Sets the floor in focus. The build bar re-lists its tab when that changes whether `below` items show.
func set_focus_floor(f: int) -> void:
	var was_below: bool = _focus_floor < 0
	_focus_floor = f
	if was_below != (f < 0) and _catalog != null and _tab != "" and _item_row != null:
		_show_tab(_tab)


func bind_build_controller(controller: BuildController) -> void:
	if not controller.hover_floor_changed.is_connected(set_focus_floor):
		controller.hover_floor_changed.connect(set_focus_floor)
	if not controller.inspect_card_requested.is_connected(show_inspector_at):
		controller.inspect_card_requested.connect(show_inspector_at)
	_controller_bound = true


## Opens the facility inspector for the placement at `cell`, Returns false
## (and does nothing) when no inspector is attached or the cell holds no placement.
func show_inspector_at(cell: Vector2i) -> bool:
	if _inspector == null or _model == null:
		return false
	var p := _model.placement_at(cell)
	if p == null:
		return _show_structure_inspector(cell)
	facility_selected.emit(p.uid)
	return true


## Pure: inspector info for a structure cell (lobby, floor slab, stairs), which has no placement uid.
static func structure_info(name: String, floor_text: String, refund_text: String) -> Dictionary:
	return {"name": name, "grade": "grey", "location": floor_text,
			"detail": refund_text}


## Pure: bottom space the SHEET must leave free so it does not cover the touch cluster / Confirm bar.
## `cluster_top` is the cluster's top edge (screen y), `bar_reserve` the build bar height already reserved.
static func sheet_reserve(vp_h: float, bottom_inset: float, cluster_top: float, cluster_visible: bool,
		bar_reserve: float) -> float:
	if not cluster_visible or cluster_top < vp_h * 0.5:
		return bar_reserve
	return maxf(bar_reserve, vp_h - bottom_inset - cluster_top + LayoutMetrics.GAP)


## Opens the inspector for a structure cell (no rent panel); false when the cell is empty.
func _show_structure_inspector(cell: Vector2i) -> bool:
	var kind := _model.structure_at(cell)
	var def := _catalog.get_def(kind) if kind != "" and _catalog != null else null
	if def == null:
		return false
	_end_inspector_view()
	_inspected_uid = -1
	_rent_panel.show_for(-1)
	_inspector.set_target_px(_touch_px)
	_inspector.show_info(structure_info(tr(def.name), tr("Floor %s") % TowerGrid.floor_label(cell.y),
			tr("Refund %s") % HudFormat.money(_catalog.refund_for(def))))
	_layout_inspector()
	return true


## The inspector panel, or null before attach_rent_panel().
func get_inspector() -> FacilityInspector:
	return _inspector


## Reports the finished viewing of the inspector (facility_panel_viewed) and stops timing.
func _end_inspector_view() -> void:
	if _view_uid >= 0 and _inspector != null:
		var secs := _inspector.visible_seconds()
		var uid := _view_uid
		_view_uid = -1
		facility_panel_viewed.emit(uid, _view_def, secs)
	_view_uid = -1


func _on_facility_selected(uid: int) -> void:
	if uid >= 0:
		hide_inspect_card()  # the full panel replaces the pop-up, never both
	if uid != _view_uid:
		_end_inspector_view()
	_inspected_uid = uid
	if _inspector == null:
		return
	if uid < 0 or _model.placement(uid) == null:
		_inspector.visible = false
		return
	if _view_uid < 0:
		_view_uid = uid
		_view_def = _model.placement(uid).def_id
		_inspector.restart_view_timer()
	_refresh_inspector()
	_layout_inspector()


func _on_inspector_closed() -> void:
	_end_inspector_view()
	_inspected_uid = -1
	facility_selected.emit(-1)
	set_status("")


func _refresh_inspector() -> void:
	_refresh_inspect_card()
	if _inspector == null or _inspected_uid < 0:
		return
	var p := _model.placement(_inspected_uid)
	if p == null:
		_inspector.visible = false
		_end_inspector_view()
		_inspected_uid = -1
		return
	var def := _catalog.get_def(p.def_id)
	_inspector.set_target_px(_touch_px)
	_inspector.show_info(facility_info(p), _item_icon(def.id, "normal") if def != null else null)
	_layout_inspector()


## Width the floor ruler takes from the right safe edge (0 when hidden).
func _ruler_reserve() -> float:
	if _ruler == null or not _ruler.visible:
		return 0.0
	var vp_w := get_viewport().get_visible_rect().size.x
	return maxf(0.0, vp_w - _ruler.position.x - float(LayoutMetrics.display_insets()["right"]) + LayoutMetrics.GAP)


func _layout_inspector() -> void:
	if _inspector == null or not _inspector.visible or not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var top_y := maxf(_top_bar_height(), LayoutMetrics.TOP_BAR_MIN)
	var reserve := _bottom_bar.size.y if _bottom_bar != null and _bottom_bar.visible else 0.0
	if _minimap != null and _minimap.visible and FacilityInspector.layout_mode(vp, _touch) != FacilityInspector.Mode.SHEET:
		reserve += _minimap.size.y + Minimap.DOCK_GAP  # keep the dock off the right-hand minimap
	if _touch and _cluster != null and not left_handed and FacilityInspector.layout_mode(vp, true) == FacilityInspector.Mode.SIDE:
		reserve += _cluster.size.y + LayoutMetrics.GAP
	elif _touch and _cluster != null and FacilityInspector.layout_mode(vp, true) == FacilityInspector.Mode.SHEET:
		reserve = Hud.sheet_reserve(vp.y, float(LayoutMetrics.display_insets()["bottom"]), _cluster.position.y,
				_cluster.visible, reserve)
	var r := FacilityInspector.panel_rect(vp, LayoutMetrics.display_insets(), top_y, reserve,
			_inspector.desired_height(), _touch, TOOL_RAIL_W + LayoutMetrics.GAP, _ruler_reserve())
	_inspector.position = r.position
	_inspector.size = r.size


# --- Inspect pop-up card (top right) --------------------------------------------------------------

## Emitted when the player closes the pop-up with its X (Main clears the controller selection).
signal inspect_card_closed

var _card: InspectCard
var _card_uid: int = -1
var _card_hovered: bool = false


func _build_inspect_card() -> void:
	_card = InspectCard.new()
	_card.theme = _theme
	_card.mouse_entered.connect(func() -> void:
		if not _card_hovered:
			_card_hovered = true
			_pointer_entered())
	_card.mouse_exited.connect(_card_pointer_left)
	_card.closed.connect(func() -> void:
		_card_uid = -1
		_card_pointer_left()  # a hidden panel never fires mouse_exited
		inspect_card_closed.emit())
	_card.details_requested.connect(func() -> void:
		var p := _model.placement(_card_uid)
		if p != null:
			hide_inspect_card()
			show_inspector_at(p.cell))
	add_child(_card)
	register_target(&"hud.inspect_card", _card)
	get_viewport().size_changed.connect(_layout_inspect_card)
	if _bottom_bar != null:
		_bottom_bar.resized.connect(_layout_inspect_card)


func _card_pointer_left() -> void:
	if _card_hovered:
		_card_hovered = false
		_pointer_exited()


## The pop-up card, or null before attach_rent_panel().
func get_inspect_card() -> InspectCard:
	return _card


## Shows the pop-up for a placement (null closes it). Connect BuildController.selection_changed to this.
func show_inspect_card(p: TowerModel.Placement) -> void:
	if _card == null:
		return
	if p == null:
		hide_inspect_card()
		return
	if _inspector != null and _inspector.visible:
		_inspector.close()
	_card_uid = p.uid
	_card.set_target_px(_touch_px)
	_refresh_inspect_card()
	_layout_inspect_card()
	_close_windows_under_card()


## Hides the pop-up without telling Main (selection already changed or another tool took over).
func hide_inspect_card() -> void:
	if _card == null or not _card.visible:
		return
	_card.visible = false
	_card_uid = -1
	_card_pointer_left()


## True while the pop-up is showing.
func is_inspect_card_open() -> bool:
	return _card != null and _card.visible


## Brings facility `uid` into view and shows its pop-up (Tower report complaint links).
func focus_facility(uid: int) -> void:
	var p := _model.placement(uid) if _model != null else null
	if p == null:
		return
	problem_jump_requested.emit(p.cell.y, p.cell.x)
	show_inspect_card(p)


func _refresh_inspect_card() -> void:
	if _card == null or _card_uid < 0 or _sim == null:
		return
	var p := _model.placement(_card_uid)
	if p == null:
		hide_inspect_card()
		return
	var facts := facility_info(p)
	_card.show_info(InspectCard.view_model(_sim.inspect_info(_card_uid),
			{"location": str(facts.get("location", "")), "rows": FacilityInspector.rows_for(facts)}))


func _layout_inspect_card() -> void:
	if _card == null or not _card.visible or not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var top_y := maxf(_top_bar_height(), LayoutMetrics.TOP_BAR_MIN)
	var reserve := _bottom_bar.size.y if _bottom_bar != null and _bottom_bar.visible else 0.0
	var r := InspectCard.card_rect(vp, LayoutMetrics.display_insets(), top_y, reserve,
			_card.desired_height(), _ruler_reserve(), _card_blocked_rects())
	_card.position = r.position
	_card.size = r.size


## Cluster moved or re-sorted: re-fit an open pop-up so it stays clear of the Zoom buttons.
func _on_cluster_layout_changed() -> void:
	if _card != null and _card.visible:
		_layout_inspect_card()


## Real rects of the floating touch Zoom buttons (empty when the cluster is hidden); the card stays clear of them.
func _card_blocked_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _cluster != null and _cluster.is_visible_in_tree():
		out.assign(_cluster.zoom_rects())
	return out


## The pop-up and a centred report window never overlap: when they would, the window closes.
func _close_windows_under_card() -> void:
	if _card == null or not _card.visible:
		return
	var rect := Rect2(_card.position, _card.size)
	for w: Control in [_report, _fin]:
		if w != null and w.visible and Rect2(w.global_position, w.size).intersects(rect):
			if w == _report:
				set_tower_report(false)
			else:
				set_finance_report(false)


## After a report window opened: drop the pop-up if the two would overlap (deferred so the window has its size).
func _close_card_under_window() -> void:
	if _card == null or not _card.visible:
		return
	for w: Control in [_report, _fin]:
		if w != null and w.visible and Rect2(w.global_position, w.size).intersects(Rect2(_card.position, _card.size)):
			_card.close()
			return


# --- Milestone 6: problem feed, event orders, Events log, auto-slow banner --------------------------

## Camera request from the problem feed or Events log; Main connects it to the camera.
signal problem_jump_requested(floor_index: int, x_cell: int)

var _events_ui: EventsUi


## Adds the left problem-feed dock, event order buttons, the Events log (key E) and the auto-slow banner.
## Needs bind_simulation() first. Idempotent; returns the node (null before a simulation is bound).
func attach_events_ui() -> EventsUi:
	if _sim == null:
		push_warning("Hud.attach_events_ui called before bind_simulation(); ignoring")
		return null
	if _events_ui == null:
		_events_ui = EventsUi.new()
		add_child(_events_ui)
		_events_ui.setup(_sim, _theme, _toast_stack)
		_layout_attention.call_deferred()
		_events_ui.problem_jump_requested.connect(problem_jump_requested.emit)
		_events_ui.dock_collapsed_changed.connect(func(c: bool) -> void:
			notify_dock_toggled(&"left", c)
			_layout_attention())
		_events_ui.pointer_over_changed.connect(
				func(over: bool) -> void: if over: _pointer_entered() else: _pointer_exited())
	return _events_ui
