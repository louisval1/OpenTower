class_name EndgameCard
extends PanelContainer
## Info card for the two M7 facilities (spec m7-endgame 11 B1): the Transit Hub (reach state, arrival share,
## throughput from Simulation) and the Sky Garden (floor 50 rule, stop state, neighbour hints). Display only:
## it reads the model, simulation and config and never changes them. Rows come from EndgameUi.

const HUB_GROUP: String = "transit_hub"
const GARDEN_GROUP: String = "sky_garden"

var _model: TowerModel
var _sim: Simulation
var _title: Label
var _body: Label
var _kind: String = ""

## Rows last shown (tests and screenshots read this).
var rows: Array[Dictionary] = []


## Binds the data sources. `sim` may be null (catalog-only worlds): the card then shows the static rules.
func setup(model: TowerModel, sim: Simulation) -> void:
	_model = model
	_sim = sim
	var col := VBoxContainer.new()
	add_child(col)
	_title = Label.new()
	col.add_child(_title)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_body)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Late-binds the simulation (the HUD gets it after setup).
func setup_sim(sim: Simulation) -> void:
	_sim = sim


## Shows the card for facility `def_id` (hover floor `floor_hint` for the garden rule), or hides it for any other id.
func show_for(def_id: String, floor_hint: int = -2147483648) -> void:
	if _model == null:
		return
	var def: FacilityDef = _model.catalog.get_def(def_id) if def_id != "" else null
	_kind = ""
	if def != null and bool(def.sim.get("hub", false)):
		_kind = HUB_GROUP
	elif def != null and def.id == GARDEN_GROUP:
		_kind = GARDEN_GROUP
	visible = _kind != ""
	if not visible:
		return
	_title.text = tr(def.name)
	rows = _hub_rows() if _kind == HUB_GROUP else _garden_rows(def, floor_hint)
	var lines: PackedStringArray = PackedStringArray()
	for r: Dictionary in rows:
		lines.append("%s: %s" % [tr(str(r["label"])), tr(str(r["value"]))])
	if _kind == GARDEN_GROUP:
		lines.append(_hint_line())
	_body.text = "\n".join(lines)


func _hub_rows() -> Array[Dictionary]:
	var eg: EndgameConfig = _model.endgame
	var reached: int = _sim.reached_hubs().size() if _sim != null else 0
	return EndgameUi.hub_rows(_model.hub_count(), reached, eg.max_hubs, eg.hub_share(reached), eg.hub_throughput)


func _garden_rows(def: FacilityDef, floor_hint: int) -> Array[Dictionary]:
	var has_stop: Variant = null
	for pl: TowerModel.Placement in _model.placements_cached():
		if pl.def_id == def.id:
			has_stop = _model.garden_has_express_stop(pl)
			break
	return EndgameUi.garden_rows(def.min_floor, floor_hint, has_stop)


func _hint_line() -> String:
	var nm: NeighbourModel = _sim.neighbours if _sim != null else NeighbourModel.load_default()
	var hints: Dictionary = EndgameUi.neighbour_hints(nm.matrix.get(GARDEN_GROUP, {}) as Dictionary)
	return "%s: %s. %s: %s" % [tr("Likes"), ", ".join(PackedStringArray(hints["likes"] as Array[String])),
		tr("Dislikes"), ", ".join(PackedStringArray(hints["dislikes"] as Array[String]))]
