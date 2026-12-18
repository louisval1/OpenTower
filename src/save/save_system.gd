class_name SaveSystem
extends RefCounted
## Versioned JSON tower saves in manual slots plus rotating autosaves.
##
## State is gathered from registered "sections": any object with `to_dict() -> Dictionary` and
## `load_dict(data: Dictionary) -> bool` (TowerModel today; people, lifts, ledger, tier state and
## sim clock register the same way when they exist). Files live in `base_dir` (default `user://saves`,
## IndexedDB-backed on the web build, which syncs by itself). Writes go to a temp file, then rename.
## Design: design/GDD.md section 14.
##
## Usage:
## [codeblock]
## var saves := SaveSystem.new()
## saves.register_section("tower", model)
## saves.tower_name = "Sunrise Tower"
## saves.save_to_slot("slot_1")
## for row: Dictionary in saves.list_saves():
##     print(row["slot_id"], row["name"], row["status"])
## saves.load_slot("slot_1")
## [/codeblock]

## Result codes. Use `result_text()` for player-facing wording.
enum Result {
	OK,
	SKIPPED,  ## autosave not due (interval Off or not a due quarter)
	NOT_FOUND,
	UNREADABLE,  ## cannot be read: corrupt, truncated or not a save file
	TOO_NEW,  ## written by a newer game version than this build understands
	INVALID_SLOT,
	WRITE_FAILED,
	STATE_REJECTED,  ## a section refused its data
	NO_SECTIONS,
	TOO_OLD,  ## written by an older, incompatible save format (pre real-time clock); refused, not migrated
}

const DEFAULT_DIR := "user://saves"
const EXT := ".json"
const AUTO_PREFIX := "auto_"
const MAX_AUTOSLOTS := 5
const HEADER_BYTES := 2048  ## Prefix scanned for `saved_at` when rotating autosave slots.
static var _SAVED_AT_RE: RegEx = _compile_saved_at()
const MIN_AUTOSLOTS := 1
const MAX_NAME_LEN := 40
const THUMB_MAX_WIDTH := 160

## Newest save_version this build writes and understands.
var current_version: int = 4
## Oldest save_version this build can load. Versions 1 and 2 predate the day-length update (one clock, motion derived
## from the pace block: speed ladder, clock acc, car board_progress, lift timing), so they are refused, not migrated. Version 3 (before utility lines, ADR-0001) is refused too.
var min_version: int = 4
## Shown in saves and list rows; defaults to the project's application/config/version.
var game_version: String = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
## Folder holding the slot files. Tests override this.
var base_dir: String = DEFAULT_DIR
## Name stored in saves and shown in lists.
var tower_name: String = "My Tower"
## Rotating autosave slot count, 1..5 (clamped). Wire to the `autosave_slots` setting.
var autosave_slots: int = 3:
	set(v):
		autosave_slots = clampi(v, MIN_AUTOSLOTS, MAX_AUTOSLOTS)
## 0 = Off, 1 = every quarter, 2 = every 2 quarters. Wire to the `autosave_interval` setting.
var autosave_interval: int = 1:
	set(v):
		autosave_interval = maxi(0, v)
## Returns {tier, population, funds, date} for list rows. Empty Callable = built from the "tower"
## section; set this once the sim clock exists to fill `date`.
var summary_provider: Callable = Callable()
## Optional hook returning a base64 PNG String (see `encode_thumbnail`); empty Callable = no thumbnail.
var thumbnail_provider: Callable = Callable()
## Returns unix seconds; tests replace it for determinism.
var time_provider: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Map from_version (int) -> Callable(data: Dictionary) -> Dictionary, upgrading by one version.
## Empty today: version 1 and 2 saves are refused (see min_version).
var migration_steps: Dictionary = {}

var _sections: Dictionary = {}  ## String -> Object
var _section_order: Array[String] = []


## Registers (or replaces) a state section by key, e.g. "tower", "people", "lifts", "ledger", "clock".
func register_section(key: String, section: Object) -> void:
	if not _sections.has(key):
		_section_order.append(key)
	_sections[key] = section


## Saves to a manual slot id (letters, digits, underscore; 1..32 chars; "auto_" is reserved).
## `slot_name` empty keeps the tower name. Returns an Result.
func save_to_slot(slot_id: String, slot_name: String = "") -> Result:
	if not is_manual_slot_id(slot_id):
		return Result.INVALID_SLOT
	return _write_slot(slot_id, slot_name if slot_name != "" else tower_name)


## Writes the oldest autosave slot (a missing one first). Returns an Result.
func autosave() -> Result:
	_prune_autosaves()
	return _write_slot(_pick_autosave_slot(), tower_name)


## Slot id of the oldest autosave (a missing one first).
func _pick_autosave_slot() -> String:
	var pick: String = AUTO_PREFIX + "1"
	var oldest: int = 1 << 62
	for i: int in range(1, autosave_slots + 1):
		var id: String = AUTO_PREFIX + str(i)
		var t: int = _saved_at_of(id)
		if t < 0:
			return id
		if t < oldest:
			oldest = t
			pick = id
	return pick


static func _compile_saved_at() -> RegEx:
	var re := RegEx.new()
	re.compile("\"saved_at\":\\s*(-?\\d+)")
	return re


## `saved_at` of a slot for autosave rotation, or -1 when the slot is missing or unreadable.
## Reads only the file header (keys are written sorted, so `saved_at` precedes the large "state" and
## "thumbnail" values) instead of parsing the whole multi-megabyte save; falls back to the full parse
## when the header does not carry it.
func _saved_at_of(id: String) -> int:
	var path: String = _path(id)
	if not FileAccess.file_exists(path):
		return -1
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f != null:
		var head: String = f.get_buffer(HEADER_BYTES).get_string_from_utf8()
		f.close()
		var m: RegExMatch = _SAVED_AT_RE.search(head)
		if m != null:
			return int(m.get_string(1))
	var meta: Dictionary = _read_meta(id)
	return int(meta.get("saved_at", 0)) if not meta.is_empty() else -1


## Call when a quarterly settlement completes with its running quarter number (1-based);
## saves when the interval says it is due. Returns OK, SKIPPED or a write error.
func on_quarter_settled(quarter_index: int) -> Result:
	if not is_autosave_due(quarter_index):
		return Result.SKIPPED
	return autosave()


## True when the interval setting says an autosave is due after the 1-based quarter `quarter_index`.
func is_autosave_due(quarter_index: int) -> bool:
	return autosave_interval > 0 and quarter_index % autosave_interval == 0


## Metadata for every readable-or-not file, newest first, without applying any state.
## Row keys: slot_id, kind ("manual"/"auto"), status (Result), name, tower_name, saved_at,
## save_version, game_version, summary (Dictionary), thumbnail (base64 String or "").
## Rows with status UNREADABLE or TOO_NEW carry only slot_id and kind.
func list_saves() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return rows
	for f: String in dir.get_files():
		if f.ends_with(EXT):
			var id: String = f.trim_suffix(EXT)
			if _valid_id(id):
				rows.append(_read_meta_row(id))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: int = int(a.get("saved_at", 0))
		var tb: int = int(b.get("saved_at", 0))
		return ta > tb or (ta == tb and str(a["slot_id"]) < str(b["slot_id"])))
	return rows


## Loads a slot into the registered sections. Returns a Result; on UNREADABLE/TOO_NEW nothing
## is applied. STATE_REJECTED may follow partial application, so reload a known-good save.
func load_slot(slot_id: String) -> Result:
	if not _valid_id(slot_id):
		return Result.INVALID_SLOT
	var read: Dictionary = _read_file(slot_id)
	if read["error"] != Result.OK:
		return read["error"]
	var data: Dictionary = read["data"]
	data = _migrate(data, int(data["save_version"]))
	var state: Dictionary = data["state"]
	for key: String in _section_order:
		if not state.has(key) or not (state[key] is Dictionary):
			return Result.STATE_REJECTED
	for key: String in _section_order:
		if not bool(_sections[key].load_dict(state[key])):
			return Result.STATE_REJECTED
	tower_name = str(data.get("tower_name", tower_name))
	return Result.OK


## Deletes a slot file. Returns OK or NOT_FOUND.
func delete_slot(slot_id: String) -> Result:
	if not _valid_id(slot_id):
		return Result.INVALID_SLOT
	if not FileAccess.file_exists(_path(slot_id)):
		return Result.NOT_FOUND
	return Result.OK if DirAccess.remove_absolute(_path(slot_id)) == OK else Result.WRITE_FAILED


## Renames a slot's display name (the state is untouched).
func rename_slot(slot_id: String, new_name: String) -> Result:
	if not _valid_id(slot_id):
		return Result.INVALID_SLOT
	var read: Dictionary = _read_file(slot_id)
	if read["error"] != Result.OK:
		return read["error"]
	var data: Dictionary = read["data"]
	data["name"] = _clean_name(new_name)
	return _write_file(slot_id, data)


## True for a manual slot id such as "slot_1".
static func is_manual_slot_id(id: String) -> bool:
	return _valid_id(id) and not id.begins_with(AUTO_PREFIX)


## Player-facing text for an Result.
static func result_text(e: Result) -> String:
	match e:
		Result.OK: return "OK."
		Result.SKIPPED: return "Autosave not due."
		Result.NOT_FOUND: return "Save not found."
		Result.UNREADABLE: return "This save cannot be read."
		Result.TOO_NEW: return "This save was made by a newer version of the game."
		Result.TOO_OLD: return "This save was made before the day-length update and cannot be loaded. Please start a new tower."
		Result.INVALID_SLOT: return "Invalid save slot."
		Result.WRITE_FAILED: return "The save could not be written."
		Result.STATE_REJECTED: return "The save data does not match this game."
		Result.NO_SECTIONS: return "Nothing to save."
	return ""


## Scales an Image to a small PNG and returns it base64-encoded, for `thumbnail_provider`.
static func encode_thumbnail(img: Image) -> String:
	var copy: Image = img.duplicate()
	if copy.get_width() > THUMB_MAX_WIDTH:
		var h: int = maxi(1, copy.get_height() * THUMB_MAX_WIDTH / copy.get_width())
		copy.resize(THUMB_MAX_WIDTH, h, Image.INTERPOLATE_BILINEAR)
	return Marshalls.raw_to_base64(copy.save_png_to_buffer())


## Runs the migration chain from `from_version` to `current_version`; unknown steps leave data as is.
func _migrate(data: Dictionary, from_version: int) -> Dictionary:
	var v: int = from_version
	while v < current_version:
		if migration_steps.has(v):
			data = (migration_steps[v] as Callable).call(data)
		v += 1
		data["save_version"] = v
	return data


static func _valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > 32:
		return false
	for i: int in id.length():
		var c: String = id[i]
		if not (c == "_" or (c >= "a" and c <= "z") or (c >= "0" and c <= "9")):
			return false
	return true


func _path(id: String) -> String:
	return base_dir.path_join(id + EXT)


func _clean_name(n: String) -> String:
	return n.strip_edges().left(MAX_NAME_LEN)


func _write_slot(id: String, display_name: String) -> Result:
	if _sections.is_empty():
		return Result.NO_SECTIONS
	return _write_file(id, _snapshot(display_name))


## Builds the full save document (calls every section's to_dict).
func _snapshot(display_name: String) -> Dictionary:
	var state: Dictionary = {}
	for key: String in _section_order:
		state[key] = _sections[key].to_dict()
	var summary: Dictionary = _summary()
	return {
		"save_version": current_version,
		"game_version": game_version,
		"saved_at": int(time_provider.call()),
		"name": _clean_name(display_name),
		"tower_name": tower_name,
		"summary": summary,
		"thumbnail": str(thumbnail_provider.call()) if thumbnail_provider.is_valid() else "",
		"state": state,
	}


## Starts an autosave that is written in time slices: the state is captured now, then call
## `step(budget_usec)` on the returned job every frame until it returns true; `job.result` holds the
## Result. Same slot choice and file contents as `autosave()`. Null when there are no sections.
func begin_autosave_job() -> SaveJob:
	if _sections.is_empty():
		return null
	_prune_autosaves()
	var pick: String = _pick_autosave_slot()
	var job := SaveJob.new()
	job.system = self
	job.slot_id = pick
	job.start(_snapshot(tower_name))
	return job


## One time-sliced save (see `begin_autosave_job`).
class SaveJob extends RefCounted:
	var system: SaveSystem
	var slot_id: String = ""
	var result: Result = Result.OK
	var _file: FileAccess
	var _tmp: String = ""
	var _json: IncrementalJson

	func start(data: Dictionary) -> void:
		if DirAccess.make_dir_recursive_absolute(system.base_dir) != OK:
			result = Result.WRITE_FAILED
			return
		_tmp = system._path(slot_id) + ".tmp"
		_file = FileAccess.open(_tmp, FileAccess.WRITE)
		if _file == null:
			result = Result.WRITE_FAILED
			return
		_json = IncrementalJson.new(data, _file.store_string)

	## Encodes and writes for about `budget_usec`. Returns true when the job is over (check `result`).
	func step(budget_usec: int) -> bool:
		if _json == null:
			return true
		if not _json.step(budget_usec):
			return false
		var ok: bool = _file.get_error() == OK
		_file.close()
		_json = null
		result = system._commit_tmp(slot_id, _tmp) if ok else Result.WRITE_FAILED
		if not ok:
			DirAccess.remove_absolute(_tmp)
		return true


func _summary() -> Dictionary:
	if summary_provider.is_valid():
		return summary_provider.call()
	var out: Dictionary = {"tier": 1, "population": 0, "funds": 0, "date": ""}
	var t: Object = _sections.get("tower", null)
	if t is TowerModel:
		out["tier"] = (t as TowerModel).tier
		out["population"] = (t as TowerModel).population()
		out["funds"] = (t as TowerModel).funds
	return out


func _write_file(id: String, data: Dictionary) -> Result:
	if DirAccess.make_dir_recursive_absolute(base_dir) != OK:
		return Result.WRITE_FAILED
	var tmp: String = _path(id) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return Result.WRITE_FAILED
	f.store_string(JSON.stringify(data, "", true, true))  # full precision: floats must round-trip exactly
	var ok: bool = f.get_error() == OK
	f.close()
	if not ok:
		DirAccess.remove_absolute(tmp)
		return Result.WRITE_FAILED
	return _commit_tmp(id, tmp)


## Moves a finished temp file over the slot file.
func _commit_tmp(id: String, tmp: String) -> Result:
	if DirAccess.rename_absolute(tmp, _path(id)) != OK:
		DirAccess.remove_absolute(_path(id))
		if DirAccess.rename_absolute(tmp, _path(id)) != OK:
			DirAccess.remove_absolute(tmp)
			return Result.WRITE_FAILED
	return Result.OK


## Returns {error, data}. data has save_version/state validated on OK.
func _read_file(id: String) -> Dictionary:
	if not FileAccess.file_exists(_path(id)):
		return {"error": Result.NOT_FOUND, "data": {}}
	var json := JSON.new()  # instance parse: no engine error spam for corrupt files
	var parsed: Variant = json.data if json.parse(FileAccess.get_file_as_string(_path(id))) == OK else null
	if not (parsed is Dictionary):
		return {"error": Result.UNREADABLE, "data": {}}
	var d: Dictionary = parsed
	if not (d.get("save_version") is float or d.get("save_version") is int):
		return {"error": Result.UNREADABLE, "data": {}}
	d["save_version"] = int(d["save_version"])
	if int(d["save_version"]) < 1:
		return {"error": Result.UNREADABLE, "data": {}}
	if int(d["save_version"]) > current_version:
		return {"error": Result.TOO_NEW, "data": d}
	if int(d["save_version"]) < min_version:
		return {"error": Result.TOO_OLD, "data": d}
	if not (d.get("state") is Dictionary) or not (d.get("summary", {}) is Dictionary):
		return {"error": Result.UNREADABLE, "data": {}}
	return {"error": Result.OK, "data": d}


func _read_meta(id: String) -> Dictionary:
	var row: Dictionary = _read_meta_row(id)
	return row if int(row["status"]) == Result.OK else {}


func _read_meta_row(id: String) -> Dictionary:
	var kind: String = "auto" if id.begins_with(AUTO_PREFIX) else "manual"
	var read: Dictionary = _read_file(id)
	var row: Dictionary = {"slot_id": id, "kind": kind, "status": read["error"]}
	if read["error"] != Result.OK:
		return row
	var d: Dictionary = read["data"]
	row["name"] = str(d.get("name", id))
	row["tower_name"] = str(d.get("tower_name", ""))
	row["saved_at"] = int(d.get("saved_at", 0))
	row["save_version"] = int(d["save_version"])
	row["game_version"] = str(d.get("game_version", ""))
	row["summary"] = d.get("summary", {})
	row["thumbnail"] = str(d.get("thumbnail", ""))
	return row


func _prune_autosaves() -> void:
	for i: int in range(autosave_slots + 1, MAX_AUTOSLOTS + 1):
		var p: String = _path(AUTO_PREFIX + str(i))
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
