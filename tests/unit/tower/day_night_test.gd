extends GdUnitTestSuite
## DayNight pure curve. Story type: Logic (BLOCKING). Spec: design/quick-specs/day-night-lighting.md.

const REAL_PATH := "res://assets/data/day_night.json"
const EPS := 0.002


func _hour(h: float) -> float:
	return h * 60.0


func _real() -> DayNight:
	return DayNight.load_from_file(REAL_PATH)


func test_real_file_loads_valid() -> void:
	assert_bool(_real().is_valid()).is_true()


func test_keyframe_hours_return_exact_key_values() -> void:
	var dn := _real()
	var dawn := dn.sample(_hour(6.5))
	assert_bool(dawn.sky_top.is_equal_approx(Color("#5E7DB5"))).is_true()
	assert_bool(dawn.sky_horizon.is_equal_approx(Color("#F2A27A"))).is_true()
	assert_float(dawn.ambient_strength).is_equal_approx(0.25, EPS)
	assert_float(dawn.darkness).is_equal_approx(0.40, 1.0 / 32.0)
	assert_float(dawn.star_alpha).is_equal_approx(0.0, EPS)
	var day := dn.sample(_hour(12.0))
	assert_bool(day.sky_horizon.is_equal_approx(Color("#9CC9E8"))).is_true()
	assert_bool(day.ambient.is_equal_approx(Color.WHITE)).is_true()
	assert_float(day.darkness).is_equal_approx(0.0, EPS)
	var night := dn.sample(_hour(0.0))
	assert_bool(night.sky_top.is_equal_approx(Color("#0F1632"))).is_true()
	assert_float(night.darkness).is_equal_approx(1.0, EPS)
	assert_float(night.star_alpha).is_equal_approx(1.0, EPS)
	var expected := Color.WHITE.lerp(Color("#55608E"), 0.90)
	assert_bool(night.ambient.is_equal_approx(expected)).is_true()


func test_midnight_wraps_night_holds_21_to_24() -> void:
	var dn := _real()
	var a := dn.sample(_hour(21.0))
	var b := dn.sample(_hour(23.0))
	var c := dn.sample(_hour(24.0))  # same instant as 00:00
	var d := dn.sample(_hour(0.0))
	assert_bool(a.sky_top.is_equal_approx(b.sky_top)).is_true()
	assert_bool(b.sky_top.is_equal_approx(c.sky_top)).is_true()
	assert_bool(c.sky_horizon.is_equal_approx(d.sky_horizon)).is_true()
	assert_float(c.darkness).is_equal(d.darkness)


func test_multi_day_and_negative_minutes_wrap_to_same_sample() -> void:
	var dn := _real()
	var base := dn.sample(_hour(17.0))
	var later := dn.sample(_hour(17.0) + 3.0 * 1440.0)
	var earlier := dn.sample(_hour(17.0) - 1440.0)
	assert_bool(base.ambient.is_equal_approx(later.ambient)).is_true()
	assert_bool(base.sky_top.is_equal_approx(earlier.sky_top)).is_true()
	assert_float(base.darkness).is_equal(later.darkness)


func test_darkness_never_decreases_across_dusk() -> void:
	var dn := _real()
	var prev := -1.0
	var m := _hour(16.5)
	while m <= _hour(21.0):
		var d := dn.sample(m).darkness
		assert_float(d).is_greater_equal(prev)
		prev = d
		m += 5.0
	assert_float(prev).is_equal_approx(1.0, EPS)


func test_darkness_is_quantised_to_one_thirty_second() -> void:
	var dn := _real()
	var m := 0.0
	while m < 1440.0:
		var d := dn.sample(m).darkness
		var steps := d * 32.0
		assert_float(steps).is_equal_approx(roundf(steps), 0.0001)
		m += 7.0


func test_quantize_helpers() -> void:
	assert_float(DayNight.quantize_darkness(0.51, 32)).is_equal_approx(16.0 / 32.0, 0.00001)
	assert_float(DayNight.quantize_darkness(1.7, 32)).is_equal(1.0)
	assert_float(DayNight.quantize_minute(12.0 * 60.0 + 4.9, 5)).is_equal(720.0)


func test_shipped_sky_step_is_one_game_minute_so_sky_trails_clock_by_at_most_a_minute() -> void:
	var dn := DayNight.load_from_file("res://assets/data/day_night.json")
	assert_int(dn.sky_minute_step).is_equal(1)
	var t := 23.0 * 60.0 + 0.97
	assert_float(t - DayNight.quantize_minute(t, dn.sky_minute_step)).is_less(1.0)
	assert_float(dn.sample(23.0 * 60.0).darkness).is_equal(1.0)


func test_between_keys_smoothstep_midpoint_is_halfway() -> void:
	var dn := DayNight.from_dict({
		"keyframes": [
			{"hour": 0.0, "sky_top": "#000000", "sky_horizon": "#000000", "tint": "#FFFFFF", "tint_strength": 0.0, "darkness": 0.0, "star_alpha": 0.0},
			{"hour": 12.0, "sky_top": "#FFFFFF", "sky_horizon": "#FFFFFF", "tint": "#FFFFFF", "tint_strength": 1.0, "darkness": 1.0, "star_alpha": 1.0},
		],
	})
	var s := dn.sample(_hour(6.0))
	assert_float(s.sky_top.r).is_equal_approx(0.5, 0.001)
	assert_float(s.ambient_strength).is_equal_approx(0.5, 0.001)
	assert_float(s.darkness).is_equal_approx(0.5, 0.001)
	# smoothstep eases: a quarter of the way is below a quarter.
	assert_float(dn.sample(_hour(3.0)).sky_top.r).is_less(0.25)


func test_invalid_data_is_not_valid_and_samples_default_day() -> void:
	var dn := DayNight.from_dict({"keyframes": [{"hour": 1.0}]})
	assert_bool(dn.is_valid()).is_false()
	assert_float(dn.sample(0.0).darkness).is_equal(0.0)


func test_sun_and_moon_rise_arc_and_hand_over() -> void:
	var dn := _real()
	var noon := dn.sample(_hour(12.25))  # apex of the sun arc
	assert_bool(noon.sun_up).is_true()
	assert_bool(noon.moon_up).is_false()
	assert_float(noon.sun_pos.x).is_equal_approx(0.5, 0.001)
	assert_float(noon.sun_pos.y).is_equal_approx(0.18, 0.001)
	assert_float(noon.sun_glow_scale).is_equal_approx(0.7, 0.001)
	var sunrise := dn.sample(_hour(6.0))
	assert_bool(sunrise.sun_up).is_true()
	assert_float(sunrise.sun_pos.x).is_equal_approx(0.10, 0.001)
	assert_float(sunrise.sun_pos.y).is_equal_approx(0.68, 0.001)
	assert_float(sunrise.sun_glow_scale).is_equal_approx(1.0, 0.001)
	var evening := dn.sample(_hour(18.5))  # sun gone, moon rising at the left
	assert_bool(evening.sun_up).is_false()
	assert_bool(evening.moon_up).is_true()
	assert_float(evening.moon_pos.x).is_equal_approx(0.10, 0.001)
	var midnight_apex := dn.sample(_hour(0.25))
	assert_float(midnight_apex.moon_pos.x).is_equal_approx(0.5, 0.001)
	assert_float(midnight_apex.moon_pos.y).is_equal_approx(0.18, 0.001)
	assert_bool(dn.sample(_hour(7.0)).moon_up).is_false()


func test_lit_alpha_thresholds_and_star_weights() -> void:
	var dn := _real()
	assert_float(dn.lit_alpha("lit_a", 0.2)).is_equal(0.0)
	assert_float(dn.lit_alpha("lit_a", 0.75)).is_equal(1.0)
	assert_float(dn.lit_alpha("lit_b", 0.5)).is_equal(0.0)
	assert_float(dn.lit_alpha("lit_b", 0.95)).is_equal(1.0)
	assert_float(dn.lit_alpha("missing", 1.0)).is_equal(0.0)
	var w := dn.star_weights(0.0)
	assert_float(w.x + w.y).is_equal_approx(2.0 - 0.4, 0.001)
