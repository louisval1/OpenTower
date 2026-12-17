class_name FacilityCatalog
extends RefCounted
## All facility definitions plus global rules, loaded from assets/data/facilities.json.

var start_funds: int = 0
var refund_ratio: float = 0.5
var start_lobby_x: int = 0
var start_lobby_width: int = 0
var tabs: Array[Dictionary] = []
var _defs: Array[FacilityDef] = []
var _by_id: Dictionary = {}


## Loads a catalog from a JSON file; returns an empty catalog (and logs) on failure.
static func load_from_file(path: String) -> FacilityCatalog:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("FacilityCatalog: cannot read %s" % path)
		return FacilityCatalog.new()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("FacilityCatalog: invalid JSON in %s" % path)
		return FacilityCatalog.new()
	return from_dict(parsed as Dictionary)


## Builds a catalog from a parsed dictionary.
static func from_dict(d: Dictionary) -> FacilityCatalog:
	var cat := FacilityCatalog.new()
	var rules: Dictionary = d.get("rules", {})
	cat.start_funds = int(rules.get("start_funds", 0))
	cat.refund_ratio = float(rules.get("refund_ratio", 0.5))
	cat.start_lobby_x = int(rules.get("start_lobby_x", 0))
	cat.start_lobby_width = int(rules.get("start_lobby_width", 0))
	for t: Variant in d.get("tabs", []):
		if t is Dictionary:
			cat.tabs.append(t as Dictionary)
	for f: Variant in d.get("facilities", []):
		if f is Dictionary:
			var def: FacilityDef = FacilityDef.from_dict(f as Dictionary)
			cat._defs.append(def)
			cat._by_id[def.id] = def
	return cat


## Definition for an id, or null if unknown.
func get_def(id: String) -> FacilityDef:
	return _by_id.get(id, null) as FacilityDef


## All definitions in file order.
func all_defs() -> Array[FacilityDef]:
	return _defs.duplicate()


## Definitions belonging to one tab, in file order.
func defs_in_tab(tab_id: String) -> Array[FacilityDef]:
	var out: Array[FacilityDef] = []
	for def: FacilityDef in _defs:
		if def.tab == tab_id:
			out.append(def)
	return out


## Money returned when a def is bulldozed.
func refund_for(def: FacilityDef) -> int:
	return floori(def.cost * refund_ratio)
