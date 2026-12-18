extends GdUnitTestSuite
## SaveSystem: round trip, migration chain, version refusal, corrupt files, slots, autosave rotation.
## Story type: Logic (BLOCKING). Uses a per-test temp directory, never the real user://.

const SS := preload("res://src/save/save_system.gd")
const E := SaveSystem.Result

## Minimal stand-in for a sim section (people, lifts, clock...).
class FakeSection extends RefCounted:
	var value: int = 0
	var accept: bool = true

	func to_dict() -> Dictionary:
		return {"value": value}

	func load_dict(d: Dictionary) -> bool:
		if not accept:
			return false
		value = int(d.get("value", 0))
		return true


var _dir: String = ""
var _clock: int = 0


func before_test() -> void:
	_dir = "user://test_saves_%d" % Time.get_ticks_usec()
	_clock = 1000


func after_test() -> void:
	var d := DirAccess.open(_dir)
	if d != null:
		for f: String in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(_dir)


func _make(model: TowerModel = null) -> SaveSystem:
	var s := SaveSystem.new()
	s.base_dir = _dir
	s.time_provider = func() -> int:
		_clock += 10
		return _clock
	s.register_section("tower", model if model != null else TowerFixtures.make_model())
	return s


func _canon(d: Dictionary) -> String:
	return JSON.stringify(d, "", true)


func _write_raw(id: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var f := FileAccess.open("%s/%s.json" % [_dir, id], FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_round_trip_tower_state_is_identical() -> void:
	var model: TowerModel = TowerFixtures.make_tower(3)
	model.place("office", Vector2i(TowerFixtures.LOBBY_X, 1))
	model.place("stairs", Vector2i(TowerFixtures.LOBBY_X + 10, 0))
	var before: String = _canon(model.to_dict())
	var s: SaveSystem = _make(model)
	assert_int(s.save_to_slot("slot_1")).is_equal(E.OK)

	var fresh: TowerModel = TowerFixtures.make_model()
	var s2: SaveSystem = _make(fresh)
	assert_int(s2.load_slot("slot_1")).is_equal(E.OK)
	assert_str(_canon(fresh.to_dict())).is_equal(before)
	assert_int(fresh.funds).is_equal(model.funds)
	assert_int(fresh.placements().size()).is_equal(2)
	assert_bool(fresh.can_undo()).is_false()


func test_loaded_model_continues_uid_sequence() -> void:
	var model: TowerModel = TowerFixtures.make_tower(1)
	model.place("kiosk", Vector2i(TowerFixtures.LOBBY_X, 1))
	var fresh: TowerModel = TowerFixtures.make_model()
	assert_bool(fresh.load_dict(model.to_dict())).is_true()
	fresh.place("kiosk", Vector2i(TowerFixtures.LOBBY_X + 4, 1))
	assert_int(fresh.placements()[1].uid).is_equal(2)


func test_model_load_rejects_unknown_item_and_stays_unchanged() -> void:
	var m: TowerModel = TowerFixtures.make_tower(1)
	var before: String = _canon(m.to_dict())
	var bad: Dictionary = m.to_dict()
	bad["structures"].append([1, 1, "no_such_thing"])
	assert_bool(m.load_dict(bad)).is_false()
	assert_str(_canon(m.to_dict())).is_equal(before)


func test_multiple_sections_round_trip() -> void:
	var s: SaveSystem = _make()
	var a := FakeSection.new()
	a.value = 42
	s.register_section("people", a)
	assert_int(s.save_to_slot("slot_1")).is_equal(E.OK)
	a.value = 0
	assert_int(s.load_slot("slot_1")).is_equal(E.OK)
	assert_int(a.value).is_equal(42)


func test_section_rejecting_data_reports_state_rejected() -> void:
	var s: SaveSystem = _make()
	var a := FakeSection.new()
	s.register_section("people", a)
	s.save_to_slot("slot_1")
	a.accept = false
	assert_int(s.load_slot("slot_1")).is_equal(E.STATE_REJECTED)


func test_missing_section_in_file_is_rejected() -> void:
	var s: SaveSystem = _make()
	s.save_to_slot("slot_1")
	s.register_section("lifts", FakeSection.new())
	assert_int(s.load_slot("slot_1")).is_equal(E.STATE_REJECTED)


func test_metadata_has_header_and_summary() -> void:
	var s: SaveSystem = _make()
	s.game_version = "9.9.9"
	s.tower_name = "Sunrise"
	s.save_to_slot("slot_1", "  My save ")
	var rows: Array[Dictionary] = s.list_saves()
	assert_int(rows.size()).is_equal(1)
	var r: Dictionary = rows[0]
	assert_int(r["status"]).is_equal(E.OK)
	assert_str(r["name"]).is_equal("My save")
	assert_str(r["tower_name"]).is_equal("Sunrise")
	assert_str(r["game_version"]).is_equal("9.9.9")
	assert_int(r["save_version"]).is_equal(4)
	assert_int(r["saved_at"]).is_equal(1010)
	assert_int(int(r["summary"]["funds"])).is_equal(TowerFixtures.START_FUNDS)
	assert_int(int(r["summary"]["tier"])).is_equal(1)
	assert_str(r["kind"]).is_equal("manual")


func test_custom_summary_and_thumbnail_hooks() -> void:
	var s: SaveSystem = _make()
	s.summary_provider = func() -> Dictionary: return {"tier": 3, "population": 77, "funds": 5, "date": "Y2 Q3"}
	s.thumbnail_provider = func() -> String: return "QUJD"
	s.save_to_slot("slot_1")
	var r: Dictionary = s.list_saves()[0]
	assert_str(r["summary"]["date"]).is_equal("Y2 Q3")
	assert_str(r["thumbnail"]).is_equal("QUJD")


func test_encode_thumbnail_downsizes_to_png() -> void:
	var img := Image.create(640, 360, false, Image.FORMAT_RGBA8)
	var b64: String = SS.encode_thumbnail(img)
	var out := Image.new()
	assert_int(out.load_png_from_buffer(Marshalls.base64_to_raw(b64))).is_equal(OK)
	assert_int(out.get_width()).is_equal(SS.THUMB_MAX_WIDTH)


# --- versions and migration --------------------------------------------------------------

func test_newer_version_is_refused_and_listed_as_too_new() -> void:
	_write_raw("slot_9", JSON.stringify({"save_version": 99, "state": {}}))
	var model: TowerModel = TowerFixtures.make_tower(1)
	var before: String = _canon(model.to_dict())
	var s: SaveSystem = _make(model)
	assert_int(s.load_slot("slot_9")).is_equal(E.TOO_NEW)
	assert_str(_canon(model.to_dict())).is_equal(before)
	assert_int(s.list_saves()[0]["status"]).is_equal(E.TOO_NEW)


func test_v1_to_v3_saves_are_refused_as_too_old() -> void:
	var model: TowerModel = TowerFixtures.make_tower(1)
	var before: String = _canon(model.to_dict())
	var s: SaveSystem = _make(model)
	for v: int in [1, 2, 3]:
		_write_raw("slot_%d" % v, JSON.stringify({"save_version": v, "state": {}}))
		assert_int(s.load_slot("slot_%d" % v)).is_equal(E.TOO_OLD)
	assert_str(_canon(model.to_dict())).is_equal(before)
	assert_str(SaveSystem.result_text(E.TOO_OLD)).contains("day-length update")
	assert_int(s.current_version).is_equal(4)


func test_migration_chain_runs_steps_in_order() -> void:
	var s: SaveSystem = _make()
	s.min_version = 3
	s.current_version = 3
	s.save_to_slot("slot_1")
	# The file is v3 while the build is v5 with two upgrade steps.
	s.current_version = 5
	var order: Array[int] = []
	s.migration_steps = {
		3: func(d: Dictionary) -> Dictionary:
			order.append(3)
			d["state"]["people"] = {"value": 7}
			return d,
		4: func(d: Dictionary) -> Dictionary:
			order.append(4)
			d["state"]["people"]["value"] = int(d["state"]["people"]["value"]) * 2
			return d,
	}
	var p := FakeSection.new()
	s.register_section("people", p)
	assert_int(s.load_slot("slot_1")).is_equal(E.OK)
	assert_array(order).contains_exactly([3, 4])
	assert_int(p.value).is_equal(14)


func test_migrate_with_empty_table_only_bumps_version() -> void:
	var s: SaveSystem = _make()
	var out: Dictionary = s._migrate({"save_version": 1, "state": {}}, 1)
	assert_int(out["save_version"]).is_equal(4)
	assert_dict(s.migration_steps).is_empty()


# --- corrupt files -----------------------------------------------------------------------

func test_corrupt_files_report_unreadable_without_crashing() -> void:
	var s: SaveSystem = _make()
	_write_raw("slot_1", "{ not json")
	_write_raw("slot_2", "")
	_write_raw("slot_3", "[1, 2, 3]")
	_write_raw("slot_4", JSON.stringify({"save_version": "x"}))
	_write_raw("slot_5", JSON.stringify({"save_version": 4, "state": 5}))
	for id: String in ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]:
		assert_int(s.load_slot(id)).is_equal(E.UNREADABLE)
	var rows: Array[Dictionary] = s.list_saves()
	assert_int(rows.size()).is_equal(5)
	for r: Dictionary in rows:
		assert_int(r["status"]).is_equal(E.UNREADABLE)
	assert_str(SS.result_text(E.UNREADABLE)).contains("cannot be read")


func test_missing_slot_and_invalid_ids() -> void:
	var s: SaveSystem = _make()
	assert_int(s.load_slot("slot_1")).is_equal(E.NOT_FOUND)
	assert_int(s.delete_slot("slot_1")).is_equal(E.NOT_FOUND)
	assert_int(s.save_to_slot("../evil")).is_equal(E.INVALID_SLOT)
	assert_int(s.save_to_slot("auto_1")).is_equal(E.INVALID_SLOT)
	assert_int(s.load_slot("")).is_equal(E.INVALID_SLOT)


func test_save_without_sections_fails() -> void:
	var s := SaveSystem.new()
	s.base_dir = _dir
	assert_int(s.save_to_slot("slot_1")).is_equal(E.NO_SECTIONS)


# --- slots -------------------------------------------------------------------------------

func test_list_is_newest_first_and_delete_removes() -> void:
	var s: SaveSystem = _make()
	s.save_to_slot("slot_1")
	s.save_to_slot("slot_2")
	var rows: Array[Dictionary] = s.list_saves()
	assert_str(rows[0]["slot_id"]).is_equal("slot_2")
	assert_int(s.delete_slot("slot_2")).is_equal(E.OK)
	assert_int(s.list_saves().size()).is_equal(1)


func test_rename_keeps_state_and_saved_at() -> void:
	var model: TowerModel = TowerFixtures.make_tower(2)
	var s: SaveSystem = _make(model)
	s.save_to_slot("slot_1")
	var stamp: int = s.list_saves()[0]["saved_at"]
	assert_int(s.rename_slot("slot_1", "Renamed")).is_equal(E.OK)
	var r: Dictionary = s.list_saves()[0]
	assert_str(r["name"]).is_equal("Renamed")
	assert_int(r["saved_at"]).is_equal(stamp)
	var fresh: TowerModel = TowerFixtures.make_model()
	assert_int(_make(fresh).load_slot("slot_1")).is_equal(E.OK)
	assert_str(_canon(fresh.to_dict())).is_equal(_canon(model.to_dict()))
	assert_int(s.rename_slot("slot_7", "x")).is_equal(E.NOT_FOUND)


func test_overwrite_leaves_no_temp_file() -> void:
	var s: SaveSystem = _make()
	s.save_to_slot("slot_1")
	s.save_to_slot("slot_1")
	var files: PackedStringArray = DirAccess.open(_dir).get_files()
	assert_array(Array(files)).contains_exactly(["slot_1.json"])


# --- autosave ----------------------------------------------------------------------------

func test_autosave_rotates_through_slots_oldest_first() -> void:
	var s: SaveSystem = _make()
	s.autosave_slots = 3
	for i: int in range(5):
		assert_int(s.autosave()).is_equal(E.OK)
	var rows: Array[Dictionary] = s.list_saves()
	assert_int(rows.size()).is_equal(3)
	# 5 saves into 3 slots: auto_1 and auto_2 were rewritten last (times 1040, 1050).
	var by_id: Dictionary = {}
	for r: Dictionary in rows:
		by_id[r["slot_id"]] = r["saved_at"]
	assert_int(by_id["auto_1"]).is_equal(1040)
	assert_int(by_id["auto_2"]).is_equal(1050)
	assert_int(by_id["auto_3"]).is_equal(1030)
	assert_str(rows[0]["kind"]).is_equal("auto")


func test_autosave_slot_count_is_clamped_and_extra_slots_pruned() -> void:
	var s: SaveSystem = _make()
	s.autosave_slots = 99
	assert_int(s.autosave_slots).is_equal(5)
	s.autosave_slots = 0
	assert_int(s.autosave_slots).is_equal(1)
	s.autosave_slots = 5
	for i: int in range(5):
		s.autosave()
	s.autosave_slots = 2
	s.autosave()
	assert_int(s.list_saves().size()).is_equal(2)


func test_quarter_trigger_respects_interval() -> void:
	var s: SaveSystem = _make()
	s.autosave_interval = 0
	assert_int(s.on_quarter_settled(1)).is_equal(E.SKIPPED)
	s.autosave_interval = 1
	assert_int(s.on_quarter_settled(1)).is_equal(E.OK)
	s.autosave_interval = 2
	assert_int(s.on_quarter_settled(3)).is_equal(E.SKIPPED)
	assert_int(s.on_quarter_settled(4)).is_equal(E.OK)
	assert_int(s.list_saves().size()).is_equal(2)


func test_autosave_overwrites_unreadable_slot() -> void:
	var s: SaveSystem = _make()
	_write_raw("auto_1", "garbage")
	assert_int(s.autosave()).is_equal(E.OK)
	assert_int(s.list_saves()[0]["status"]).is_equal(E.OK)


func test_autosave_pick_reads_saved_at_from_header_when_state_is_huge() -> void:
	var s := _make()
	s.autosave_slots = 2
	assert_int(s.autosave()).is_equal(E.OK)  # auto_1 at the oldest stamp
	assert_int(s.autosave()).is_equal(E.OK)  # auto_2
	assert_int(s._saved_at_of("auto_1")).is_less(s._saved_at_of("auto_2"))
	assert_int(s._saved_at_of("auto_9")).is_equal(-1)
	assert_str(s._pick_autosave_slot()).is_equal("auto_1")


func test_autosave_pick_falls_back_to_full_parse_when_header_lacks_saved_at() -> void:
	var s := _make()
	s.autosave_slots = 2
	DirAccess.make_dir_recursive_absolute(_dir)
	var pad: String = "x".repeat(SaveSystem.HEADER_BYTES + 10)
	var f := FileAccess.open(_dir.path_join("auto_1.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"a_pad": pad, "save_version": 4, "saved_at": 77, "state": {}, "summary": {}}, "", true))
	f.close()
	assert_int(s._saved_at_of("auto_1")).is_equal(77)
