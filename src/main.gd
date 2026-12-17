class_name Main
extends Node
## Game root: builds the model, wires view, camera, build controller and HUD.
##
## Command-line evidence args (after `--`) let a cloud capture put the game in a known
## state deterministically, e.g. `-- --evidence-tower`. See production/qa/README.md.
## Implements milestone 1 (tower view + floor placement), design/GDD.md sections 2 and 11.

const CATALOG_PATH := "res://assets/data/facilities.json"
const SKY := Color("#9CC9E8")
const EVIDENCE_HOVER := Vector2i(36, 11)

var model: TowerModel
var catalog: FacilityCatalog

@onready var _view: TowerView = %TowerView
@onready var _camera: CameraRig = %CameraRig
@onready var _controller: BuildController = %BuildController
@onready var _hud: Hud = %Hud


func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY)
	catalog = FacilityCatalog.load_from_file(CATALOG_PATH)
	model = TowerModel.new(catalog)
	var args := evidence_args(OS.get_cmdline_user_args())

	_view.camera = _camera
	_view.setup(model)
	_controller.setup(model, _view, _camera, catalog)
	_hud.setup(model, catalog)

	_hud.item_chosen.connect(func(id: String) -> void: _controller.select_tool(BuildController.Tool.PLACE, id))
	_hud.tool_chosen.connect(func(t: int) -> void: _controller.select_tool(t))
	_hud.undo_pressed.connect(_controller.undo)
	_hud.pointer_over_ui_changed.connect(_controller.set_pointer_over_ui)
	_controller.status_changed.connect(_hud.set_status)
	_controller.tool_changed.connect(_hud.set_active)

	_frame_start()
	if args.has("--evidence-tower"):
		_camera.edge_scroll_enabled = false
		_build_evidence_tower()
		_camera.frame_rect(Rect2(
			float(catalog.start_lobby_x * TowerGrid.CELL_W) - 96.0, float(-12 * TowerGrid.FLOOR_H),
			float(catalog.start_lobby_width * TowerGrid.CELL_W) + 192.0, float(12 * TowerGrid.FLOOR_H)))
		# The tower is taller than the screen at the smallest zoom; bias towards the top so the
		# ghost on floor 11 stays visible above the HUD.
		_camera.center_on(Vector2(_camera.position.x, -800.0))
		_controller.select_tool(BuildController.Tool.PLACE, "floor")
		_controller.set_hover_cell(EVIDENCE_HOVER)
		print("[evidence] tower")
	elif args.has("--evidence-title"):
		print("[evidence] title screen")


## Returns the user args that start with `--evidence-`, for captures and tests.
static func evidence_args(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for a in args:
		if a.begins_with("--evidence-"):
			out.append(a)
	return out


func _frame_start() -> void:
	var cx := float(catalog.start_lobby_x * TowerGrid.CELL_W + catalog.start_lobby_width * TowerGrid.CELL_W / 2)
	_camera.set_zoom_index(1)
	_camera.center_on(Vector2(cx, -160.0))


## Deterministic 10-floor tower: lobby, floors 1..10, a stairs chain, greedy-filled rooms.
func _build_evidence_tower() -> void:
	var saved_funds := model.funds
	model.funds = saved_funds * 10  # enough to fill; restored below
	var x_lo := catalog.start_lobby_x
	var x_hi := x_lo + catalog.start_lobby_width - 1
	for f in range(1, 11):
		var cells: Array[Vector2i] = []
		for x in range(x_lo, x_hi + 1):
			cells.append(Vector2i(x, f))
		model.place_many("floor", cells)
	for f in range(0, 10):
		model.place("stairs", Vector2i(56 if f % 2 == 0 else 62, f))
	for f in range(1, 11):
		var mix: Array[String] = ["office", "office", "snack_bar"]
		if f > 4:
			mix = ["apartment", "apartment", "snack_bar"]
		var i := 0
		var x := x_lo
		while x <= x_hi:
			var existing := model.placement_at(Vector2i(x, f))
			if existing != null:
				x = existing.cell.x + existing.width
				continue
			var id := mix[i % mix.size()]
			if model.place(id, Vector2i(x, f)) == TowerModel.Result.OK:
				x += catalog.get_def(id).width
				i += 1
			else:
				x += 1
	model.funds = saved_funds
	model.funds_changed.emit(model.funds)
