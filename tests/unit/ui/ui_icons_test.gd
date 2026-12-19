extends GdUnitTestSuite
## UiIcons: 32 vs 64 px variant choice, all 33 ids resolve to files, missing files fall back.

func test_variant_32_at_or_below_32px() -> void:
	for px in [16.0, 24.0, 32.0]:
		assert_int(UiIcons.variant_for(px)).is_equal(32)


func test_variant_64_above_32px() -> void:
	for px in [33.0, 48.0, 64.0]:
		assert_int(UiIcons.variant_for(px)).is_equal(64)


func test_path_uses_variant_suffix() -> void:
	assert_str(UiIcons.path_for("play", 24.0)).is_equal("res://assets/sprites/glossy/ui/icon_play_32.png")
	assert_str(UiIcons.path_for("play", 48.0)).is_equal("res://assets/sprites/glossy/ui/icon_play_64.png")


func test_set_has_33_ids() -> void:
	assert_int(UiIcons.IDS.size()).is_equal(33)


func test_every_id_has_both_files() -> void:
	for id: String in UiIcons.IDS:
		for px in [24.0, 64.0]:
			assert_bool(FileAccess.file_exists(UiIcons.path_for(id, px))).override_failure_message("missing %s @%d" % [id, int(px)]).is_true()


func test_every_id_loads_at_expected_size() -> void:
	UiIcons.clear_cache()
	for id: String in UiIcons.IDS:
		var small := UiIcons.texture(id, 24.0)
		var big := UiIcons.texture(id, 64.0)
		assert_object(small).is_not_null()
		assert_object(big).is_not_null()
		assert_int(small.get_width()).is_equal(32)
		assert_int(big.get_width()).is_equal(64)


func test_unknown_id_returns_fallback_or_null() -> void:
	var fb := PlaceholderTexture2D.new()
	assert_object(UiIcons.texture("nope", 24.0)).is_null()
	assert_object(UiIcons.texture("nope", 24.0, fb)).is_same(fb)


func test_cache_returns_same_instance() -> void:
	assert_object(UiIcons.texture("funds", 24.0)).is_same(UiIcons.texture("funds", 24.0))


func test_severity_icon_ids() -> void:
	assert_str(EventsUi.severity_icon_id(1)).is_equal("info")
	assert_str(EventsUi.severity_icon_id(2)).is_equal("warning")
	assert_str(EventsUi.severity_icon_id(3)).is_equal("alert")


func test_speed_icon_ids() -> void:
	assert_str(Hud._speed_icon_id(0, 4)).is_equal("pause")
	assert_str(Hud._speed_icon_id(1, 4)).is_equal("")
	assert_str(Hud._speed_icon_id(4, 4)).is_equal("play")
	assert_str(Hud._speed_icon_id(8, 4)).is_equal("fast")
	assert_str(Hud._speed_icon_id(16, 4)).is_equal("faster")
