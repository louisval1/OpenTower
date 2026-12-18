extends GdUnitTestSuite
## GlowBloom pure helpers. Story type: Logic (BLOCKING).

func test_box_blur_preserves_constant_and_spreads_impulse() -> void:
	var ch := PackedFloat32Array()
	ch.resize(9 * 9)
	ch[4 * 9 + 4] = 9.0
	var out := GlowBloom.box_blur(ch, 9, 9, 1)
	assert_float(out[4 * 9 + 4]).is_equal_approx(1.0, 0.0001)
	assert_float(out[3 * 9 + 3]).is_equal_approx(1.0, 0.0001)
	assert_float(out[0]).is_equal(0.0)
	var flat := PackedFloat32Array()
	flat.resize(25)
	flat.fill(0.5)
	assert_float(GlowBloom.box_blur(flat, 5, 5, 2)[12]).is_equal_approx(0.5, 0.0001)


func test_build_size_pad_and_softness() -> void:
	var src := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	src.fill(Color(0, 0, 0, 1))
	src.fill_rect(Rect2i(28, 12, 8, 8), Color(1, 1, 1, 1))
	var b := GlowBloom.build(src, 4, 2, 1, 4, 1.0)
	assert_int(b.get_width()).is_equal(16 + 8)
	assert_int(b.get_height()).is_equal(8 + 8)
	var centre := b.get_pixel(12, 8).r
	assert_float(centre).is_greater(0.1)
	assert_float(centre).is_less(1.0)  # softened
	assert_float(b.get_pixel(12, 8).r).is_greater(b.get_pixel(12, 5).r)
	assert_float(b.get_pixel(0, 0).r).is_equal(0.0)


func test_build_ignores_transparent_pixels() -> void:
	var src := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	src.fill(Color(1, 1, 1, 0))
	var b := GlowBloom.build(src, 4, 1, 1, 0, 2.0)
	assert_float(b.get_pixel(1, 1).r).is_equal(0.0)


func test_halo_alpha_scales_with_darkness() -> void:
	assert_float(GlowBloom.halo_alpha(1.0, 1.0, 0.5, 0.35)).is_equal_approx(0.5, 0.0001)
	assert_float(GlowBloom.halo_alpha(1.0, 0.0, 0.5, 0.35)).is_equal_approx(0.175, 0.0001)
	assert_float(GlowBloom.halo_alpha(0.0, 1.0, 0.5, 0.35)).is_equal(0.0)


func test_config_overrides_defaults() -> void:
	var cfg := GlowBloom.config_from({"bloom": {"strength": 0.9}})
	assert_float(cfg["strength"]).is_equal(0.9)
	assert_int(cfg["blur_passes"]).is_equal(3)


func test_norm_factor_limits_bold_masks() -> void:
	assert_float(GlowBloom.norm_factor(0.1, 0.2, 0.35)).is_equal(1.0)
	assert_float(GlowBloom.norm_factor(0.4, 0.2, 0.35)).is_equal_approx(0.5, 0.0001)
	assert_float(GlowBloom.norm_factor(0.9, 0.2, 0.35)).is_equal_approx(0.35, 0.0001)


func test_mean_luminance_of_flat_and_black_images() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	assert_float(GlowBloom.mean_luminance(img)).is_equal_approx(0.0, 0.001)
	img.fill(Color(1, 1, 1, 1))
	assert_float(GlowBloom.mean_luminance(img)).is_equal_approx(1.0, 0.01)


func test_night_mask_path() -> void:
	assert_str(GlowLayer.night_mask_path("res://a/env_x_glow.png")).is_equal("res://a/env_x_glow_night.png")
