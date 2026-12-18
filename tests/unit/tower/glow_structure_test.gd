extends GdUnitTestSuite
## GlowLayer structure runs and mask selection (pure). Story type: Logic (BLOCKING).
## Mirrors TowerView lobby tiling and RoomVariants.sky_segments.

func _variants() -> RoomVariants:
	return RoomVariants.load_from_file("res://assets/data/room_variants.json")


func test_runs_group_by_floor_and_kind() -> void:
	var cells := {}
	for x in range(0, 5):
		cells[Vector2i(x, 0)] = "lobby"
	for x in [10, 11, 12, 14]:
		cells[Vector2i(x, 5)] = "sky_lobby"
	cells[Vector2i(3, 2)] = "slab_unknown"  # no glow rule
	var runs := GlowLayer.structure_runs(cells)
	assert_int(runs.size()).is_equal(3)
	assert_str(runs[0]["kind"]).is_equal("lobby")
	assert_int(runs[0]["xb"]).is_equal(5)
	assert_int(runs[1]["xa"]).is_equal(10)
	assert_int(runs[1]["xb"]).is_equal(13)
	assert_int(runs[2]["xa"]).is_equal(14)


func test_lobby_tiles_anchor_to_absolute_columns() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/room_variants.json")) as Dictionary
	d.erase("lobby_run")  # old single-tile fallback path
	var v := RoomVariants.from_dict(d)
	var tc: int = int(v.tile_info("lobby")["width_px"]) / TowerGrid.CELL_W
	var segs := GlowLayer.structure_mask_segments(v, "lobby", tc - 2, tc + 3, 0)
	assert_int(segs.size()).is_equal(2)
	assert_int(segs[0]["n"]).is_equal(2)
	assert_int(segs[0]["src_x"]).is_equal((tc - 2) * TowerGrid.CELL_W)
	assert_int(segs[1]["src_x"]).is_equal(0)
	assert_str(segs[0]["path"]).ends_with("env_lobby_main_768_glow.png")


func test_sky_lobby_matches_sky_segments_and_variant() -> void:
	var v := _variants()
	var xa := 4
	var xb := 4 + v.sky_tile_cells() * 2 + v.sky_endcap_cells() * 2
	var segs := GlowLayer.structure_mask_segments(v, "sky_lobby", xa, xb, 7)
	var ref := RoomVariants.sky_segments(xa, xb, v.sky_tile_cells(), v.sky_endcap_cells())
	assert_int(segs.size()).is_equal(ref.size())
	var variant := RoomVariants.sky_variant(7, xa, v.sky_variant_count())
	for i in segs.size():
		assert_int(segs[i]["x"]).is_equal(ref[i]["x"])
		assert_int(segs[i]["n"]).is_equal(ref[i]["n"])
		assert_bool(segs[i]["mirror"]).is_equal(ref[i]["kind"] == "endcap_r")
		assert_str(segs[i]["path"]).contains("t%d" % (variant + 1))
		assert_str(segs[i]["path"]).ends_with("_glow.png")
		assert_bool(ResourceLoader.exists(segs[i]["path"])).is_true()


func test_lit_at_night_always() -> void:
	assert_float(GlowModel.glow_level(0, Vector2i(0, 0), "lobby", 1, 1260, 1.0)).is_greater(0.5)
	assert_float(GlowModel.glow_level(0, Vector2i(0, 5), "sky_lobby", 1, 720, 0.0)).is_equal(0.0)


func test_empty_floor_run_uses_floor_tile_mask() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/room_variants.json")) as Dictionary
	var v := RoomVariants.from_dict(d)
	var runs := GlowLayer.structure_runs({Vector2i(0, 3): "floor", Vector2i(1, 3): "floor"})
	assert_int(runs.size()).is_equal(1)
	var segs := GlowLayer.structure_mask_segments(v, "floor", 0, 2, 3)
	assert_int(segs.size()).is_greater(0)
	assert_str(str(segs[0]["path"])).ends_with("_glow.png")
	assert_str(str(segs[0]["path"])).contains("emptyfloor")
