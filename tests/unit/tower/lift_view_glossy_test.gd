extends GdUnitTestSuite
## LiftView glossy art selection: cab variant by load, door frame by progress, strip index.


func test_cab_variant_empty_is_zero() -> void:
	assert_int(LiftView.cab_variant(0, 6)).is_equal(0)


func test_cab_variant_thirds_of_capacity() -> void:
	assert_int(LiftView.cab_variant(1, 6)).is_equal(1)
	assert_int(LiftView.cab_variant(2, 6)).is_equal(1)
	assert_int(LiftView.cab_variant(3, 6)).is_equal(2)
	assert_int(LiftView.cab_variant(4, 6)).is_equal(2)
	assert_int(LiftView.cab_variant(5, 6)).is_equal(3)
	assert_int(LiftView.cab_variant(6, 6)).is_equal(3)


func test_cab_variant_scales_with_capacity() -> void:
	assert_int(LiftView.cab_variant(4, 12)).is_equal(1)
	assert_int(LiftView.cab_variant(12, 12)).is_equal(3)
	assert_int(LiftView.cab_variant(1, 0)).is_equal(3)


func test_door_frame_by_progress() -> void:
	assert_int(LiftView.door_frame(0.0)).is_equal(0)
	assert_int(LiftView.door_frame(0.1)).is_equal(1)
	assert_int(LiftView.door_frame(0.25)).is_equal(1)
	assert_int(LiftView.door_frame(0.5)).is_equal(2)
	assert_int(LiftView.door_frame(0.75)).is_equal(3)
	assert_int(LiftView.door_frame(1.0)).is_equal(4)
	assert_int(LiftView.door_frame(2.0)).is_equal(4)


func test_strip_index_by_load() -> void:
	assert_int(LiftView.strip_index(0, 8)).is_equal(0)
	assert_int(LiftView.strip_index(1, 8)).is_equal(1)
	assert_int(LiftView.strip_index(8, 8)).is_equal(4)


func test_cab_origin_docks_at_anchor() -> void:
	var o := LiftView.cab_origin(10, 0.0)
	assert_float(o.x).is_equal(10.0 * TowerGrid.CELL_W + 16.0)
	assert_float(o.y).is_equal(-float(TowerGrid.FLOOR_H) + 64.0)


func test_door_alpha_translucent_only_when_passing() -> void:
	assert_float(LiftView.door_alpha(false)).is_equal(1.0)
	assert_float(LiftView.door_alpha(true)).is_equal(LiftView.PASSING_DOOR_ALPHA)
	assert_float(LiftView.door_alpha(true)).is_between(0.05, 0.95)


func test_queue_font_size_small_at_1x_and_clamped() -> void:
	assert_int(LiftView.queue_font_size(1.0)).is_equal(13)
	assert_int(LiftView.queue_font_size(0.01)).is_equal(LiftView.QUEUE_FONT_MAX)
	assert_int(LiftView.queue_font_size(8.0)).is_equal(LiftView.QUEUE_FONT_MIN)
	assert_int(LiftView.queue_font_size(0.0)).is_equal(LiftView.QUEUE_FONT_MAX)


func test_queue_text_plain_or_plus_when_capped() -> void:
	assert_str(LiftView.queue_text(5, 12)).is_equal("5")
	assert_str(LiftView.queue_text(205, 12)).is_equal("205+")
	assert_str(LiftView.queue_text(205, 0)).is_equal("205")


func test_service_cab_variant_cart_when_loaded() -> void:
	assert_int(LiftView.service_cab_variant(0)).is_equal(0)
	assert_int(LiftView.service_cab_variant(1)).is_equal(1)
	assert_int(LiftView.service_cab_variant(4)).is_equal(1)


func test_service_lift_art_files_exist() -> void:
	for f in [LiftView.TEX_SERVICE_SHAFT, LiftView.TEX_SERVICE_DOOR_CLOSED] + LiftView.TEX_SERVICE_CABS:
		assert_bool(ResourceLoader.exists(LiftView.SPRITE_DIR + f)).is_true()
	for i in range(1, LiftView.DOOR_FRAMES + 1):
		assert_bool(ResourceLoader.exists(LiftView.SPRITE_DIR + LiftView.TEX_SERVICE_DOOR_OPEN % i)).is_true()


func test_express_cab_variant_thirds_of_16() -> void:
	assert_int(LiftView.express_cab_variant(0, 16)).is_equal(0)
	assert_int(LiftView.express_cab_variant(1, 16)).is_equal(1)
	assert_int(LiftView.express_cab_variant(5, 16)).is_equal(1)
	assert_int(LiftView.express_cab_variant(6, 16)).is_equal(2)
	assert_int(LiftView.express_cab_variant(10, 16)).is_equal(2)
	assert_int(LiftView.express_cab_variant(11, 16)).is_equal(3)
	assert_int(LiftView.express_cab_variant(16, 16)).is_equal(3)


func test_is_express_def_only_for_express_lift() -> void:
	assert_bool(LiftView.is_express_def("express_lift")).is_true()
	assert_bool(LiftView.is_express_def("lift")).is_false()
	assert_bool(LiftView.is_express_def("service_lift")).is_false()


func test_express_cab_docks_centred_in_384_module() -> void:
	assert_float(LiftView.CAB_OFFSET.x).is_equal(float(384 - 352) / 2.0)
	assert_float(LiftView.EXPRESS_RIGHT_SHIFT).is_equal(128.0)


func test_express_lift_art_files_exist() -> void:
	var files: Array[String] = [LiftView.TEX_EXPRESS_SHAFT, LiftView.TEX_EXPRESS_CAP_TOP, LiftView.TEX_EXPRESS_CAP_PIT,
			LiftView.TEX_EXPRESS_DOOR_CLOSED]
	files.append_array(LiftView.TEX_EXPRESS_CABS)
	for f in files:
		assert_bool(ResourceLoader.exists(LiftView.SPRITE_DIR + f)).is_true()
	for i in range(1, LiftView.DOOR_FRAMES + 1):
		assert_bool(ResourceLoader.exists(LiftView.SPRITE_DIR + LiftView.TEX_EXPRESS_DOOR_OPEN % i)).is_true()
