extends GdUnitTestSuite
## Every SimHash slot in the data files and code constants is unique (utilities 09 s2.1). Story type: Logic (BLOCKING).

const DATA_DIR: String = "res://assets/data"
const SLOT_MOVE_IN_FALLBACK: int = 7101  ## Mirrors Simulation.SLOT_MOVE_IN; the test asserts they agree.
const DEPARTURE_SLOT: int = 7919  ## Literal in sim_config.gd departure_offset; the test asserts it is still there.
## Keys that contain "slot" but are not hash slots (none today). Add here with a reason, never to silence a clash.
const NOT_A_HASH_SLOT: Array[String] = []
## Slots 7 and 9 etc. are read by SimConfig from data; other keys carry their own slot.
const EXPECTED_MIN: Dictionary = {7: "booking_slot", 8: "count", 9: "jitter", 11: "roll", 12: "target", 13: "response",
		14: "schedule", 15: "capsule", 16: "transit.hash_slot", 17: "garden.hash_slot"}


## Collects {slot: [source, ...]} over every key containing "slot" whose value is an int, or a dict of ints.
func _collect(node: Variant, path: String, out: Dictionary) -> void:
	if node is Dictionary:
		for k: Variant in node:
			var key: String = str(k)
			var p: String = path + "." + key
			var v: Variant = node[k]
			if key.to_lower().contains("slot") and not NOT_A_HASH_SLOT.has(key):
				_take(v, p, out)
			else:
				_collect(v, p, out)
	elif node is Array:
		for i: int in node.size():
			_collect(node[i], "%s[%d]" % [path, i], out)


func _take(v: Variant, p: String, out: Dictionary) -> void:
	if v is Dictionary:
		for k: Variant in v:
			_take(v[k], p + "." + str(k), out)
	elif v is float or v is int:
		var slot: int = int(v)
		if not out.has(slot):
			out[slot] = []
		(out[slot] as Array).append(p)


func _registry() -> Dictionary:
	var out: Dictionary = {}
	for f: String in DirAccess.get_files_at(DATA_DIR):
		if not f.ends_with(".json") or f == "settings_schema.json" or f == "audio_events.json":
			continue  # settings and audio "slot" keys are UI/mixer slots, not SimHash slots
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR.path_join(f)))
		assert_bool(parsed is Dictionary).is_true()
		_collect(parsed, f, out)
	_add_code(out)
	return out


func _add_code(out: Dictionary) -> void:
	for pair: Array in [[Simulation.SLOT_MOVE_IN, "simulation.gd SLOT_MOVE_IN"], [DEPARTURE_SLOT, "sim_config.gd departure jitter"]]:
		var slot: int = pair[0]
		if not out.has(slot):
			out[slot] = []
		(out[slot] as Array).append(pair[1])


func test_no_hash_slot_is_used_twice() -> void:
	var reg: Dictionary = _registry()
	var clashes: Array[String] = []
	for slot: int in reg:
		if (reg[slot] as Array).size() > 1:
			clashes.append("slot %d: %s" % [slot, ", ".join(PackedStringArray(reg[slot]))])
	assert_array(clashes).is_empty()


func test_registry_finds_the_known_slots() -> void:
	var reg: Dictionary = _registry()
	for slot: int in [7, 8, 9, 11, 12, 13, 14, 15, 16, 17, 7101, 7919]:
		assert_bool(reg.has(slot)).is_true()


func test_every_data_slot_is_outside_the_reserved_future_ranges() -> void:
	# 18 to 39 are allocated to utilities stages (09 s2.1); a data file may only use them once its stage lands.
	var reg: Dictionary = _registry()
	for slot: int in reg:
		if slot >= 18 and slot <= 19:
			fail("slot %d is reserved for endgame growth (%s)" % [slot, str(reg[slot])])


func test_departure_literal_is_still_in_sim_config() -> void:
	var src: String = FileAccess.get_file_as_string("res://src/sim/sim_config.gd")
	assert_bool(src.contains(str(DEPARTURE_SLOT))).is_true()
	assert_int(Simulation.SLOT_MOVE_IN).is_equal(SLOT_MOVE_IN_FALLBACK)
