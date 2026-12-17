extends GdUnitTestSuite
## Ground lobby run art (AR-016): data block, tile order picker, segment layout, glow mask resolution.
## Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"


func _rv() -> RoomVariants:
	return RoomVariants.load_from_file(VARIANTS_PATH)


func test_lobby_run_block_parsed_and_files_exist() -> void:
	var rv: RoomVariants = _rv()
	assert_bool(rv.lobby_run_listed()).is_true()
	assert_int(rv.lobby_run_tile_count()).is_equal(8)
	assert_int(rv.lobby_run_tile_cells()).is_equal(8)
	assert_int(rv.lobby_run_endcap_cells()).is_equal(2)
	assert_int(rv.lobby_run_entrance_tile()).is_equal(0)
	assert_str(rv.lobby_run_tile_path(0)).is_equal("res://assets/sprites/glossy/rooms/env_lobby_run_t1_512.png")
	assert_str(rv.lobby_run_tile_path(8)).is_equal("")
	assert_str(rv.lobby_run_endcap_path(true)).is_equal("res://assets/sprites/glossy/rooms/env_lobby_run_cap_r_128.png")
	assert_str(rv.lobby_run_endcap_path(false)).is_not_equal(rv.lobby_run_endcap_path(true))
	for i: int in 8:
		assert_bool(FileAccess.file_exists(rv.lobby_run_tile_path(i))).override_failure_message(rv.lobby_run_tile_path(i)).is_true()
	assert_bool(FileAccess.file_exists(rv.lobby_run_endcap_path(false))).is_true()
	assert_bool(FileAccess.file_exists(rv.lobby_run_endcap_path(true))).is_true()


func test_missing_block_is_not_listed_and_old_tile_stays() -> void:
	var rv: RoomVariants = RoomVariants.from_dict({"tiles": {"lobby": {"sprite": "env_lobby_tile", "width_px": 256}}})
	assert_bool(rv.lobby_run_listed()).is_false()
	assert_int(rv.lobby_run_tile_count()).is_equal(0)
	assert_bool(rv.tile_info("lobby").is_empty()).is_false()


func test_order_never_repeats_in_a_row() -> void:
	for seed_value: int in 40:
		for slots: int in range(1, 30):
			var o: Array[int] = RoomVariants.lobby_tile_order(slots, seed_value)
			assert_int(o.size()).is_equal(slots)
			for i: int in range(1, slots):
				assert_int(o[i]).is_not_equal(o[i - 1])


func test_entrance_once_near_centre_when_five_or_more() -> void:
	for seed_value: int in 40:
		for slots: int in range(5, 30):
			var o: Array[int] = RoomVariants.lobby_tile_order(slots, seed_value)
			assert_int(o.count(0)).is_equal(1)
			assert_int(o.find(0)).is_equal(slots / 2)


func test_short_runs_leave_entrance_out() -> void:
	for slots: int in range(1, 5):
		assert_int(RoomVariants.lobby_tile_order(slots, 7).count(0)).is_equal(0)


func test_order_is_deterministic_and_seed_varies_it() -> void:
	assert_array(RoomVariants.lobby_tile_order(7, 123)).is_equal(RoomVariants.lobby_tile_order(7, 123))
	var distinct: Dictionary = {}
	for s: int in 20:
		distinct[str(RoomVariants.lobby_tile_order(7, s))] = true
	assert_int(distinct.size()).is_greater(5)
	assert_array(RoomVariants.lobby_tile_order(0, 1)).is_empty()


func test_order_uses_variety() -> void:
	var seen: Dictionary = {}
	for t: int in RoomVariants.lobby_tile_order(7, 99):
		seen[t] = true
	assert_int(seen.size()).is_greater_equal(4)


func test_segments_start_lobby_60_cells_centred_entrance() -> void:
	var segs: Array[Dictionary] = RoomVariants.lobby_run_segments(30, 90, 0, 8, 2, 8, 0)
	assert_int(segs.size()).is_equal(9)  # cap, 7 tiles, cap
	assert_str(str(segs[0]["kind"])).is_equal("endcap_l")
	assert_str(str(segs[8]["kind"])).is_equal("endcap_r")
	var covered: int = 0
	for seg: Dictionary in segs:
		assert_int(int(seg["x"])).is_equal(30 + covered)
		covered += int(seg["n"])
	assert_int(covered).is_equal(60)
	var ent: Dictionary = segs[4]  # slot 3 of 7
	assert_int(int(ent["tile"])).is_equal(0)
	assert_int(int(ent["x"]) + int(ent["n"]) / 2).is_equal(60)  # centred on the run
	assert_array(RoomVariants.lobby_run_segments(30, 90, 0, 8, 2, 8, 0)).is_equal(segs)


func test_segments_partial_last_tile_and_short_runs() -> void:
	var segs: Array[Dictionary] = RoomVariants.lobby_run_segments(0, 23, 0, 8, 2, 8, 0)  # 2 + 8 + 8 + 3 + 2
	assert_int(segs.size()).is_equal(5)
	assert_int(int(segs[3]["n"])).is_equal(3)
	assert_int(int(segs[3]["tile"])).is_not_equal(int(segs[2]["tile"]))
	var short: Array[Dictionary] = RoomVariants.lobby_run_segments(5, 8, 0, 8, 2, 8, 0)  # 3 cells, < two caps
	assert_int(short.size()).is_equal(1)
	assert_str(str(short[0]["kind"])).is_equal("tile")
	assert_int(RoomVariants.lobby_run_segments(5, 5, 0, 8, 2, 8, 0).size()).is_equal(0)


func test_glow_masks_follow_run_segments() -> void:
	var rv: RoomVariants = _rv()
	var masks: Array[Dictionary] = GlowLayer.structure_mask_segments(rv, "lobby", 30, 90, 0)
	assert_int(masks.size()).is_equal(9)
	assert_str(str(masks[4]["path"])).is_equal("res://assets/sprites/glossy/rooms/env_lobby_run_t1_512_glow.png")
	assert_str(str(masks[8]["path"])).is_equal("res://assets/sprites/glossy/rooms/env_lobby_run_cap_r_128_glow.png")
	assert_bool(bool(masks[8]["mirror"])).is_false()
