extends GdUnitTestSuite
## QA BUG-1: a late arrival draws the shrunk evening chain; hotel guests never get bath/stretch/yoga poses away from the shower.

const MPD := 1440.0
const ORIGIN := 640.0
const WIDTH := 896.0
var ZONES := PackedFloat32Array([700.0, 400.0, 450.0])
var RHYTHM := PackedFloat32Array([MPD, 1365.0, 345.0, 20.0, 720.0])
var COUCH := PackedFloat32Array([200.0])


func _act(uid: int, t: float, arrive: float) -> int:
	var out := PackedFloat64Array()
	PeopleView.home_life(uid, t, ORIGIN, WIDTH, true, true, out, PeopleView.HOME_WALK_PX_PER_MIN, COUCH, PackedInt32Array(),
			true, true, ZONES, RHYTHM, true, arrive)
	return PeopleView.last_act


func test_late_arrival_shrinks_evening_chain() -> void:
	var shrunk := 0
	for uid in [1, 7, 42, 99, 1234]:
		var bed := MPD + PeopleView.sleep_bed_minute(uid, 1365.0, 20.0)
		var nominal := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true)
		var arrive := MPD + 1290.0
		var w := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true, true, 1290.0)
		assert_float(w.y).is_equal(nominal.y)
		if w.x <= nominal.x:
			continue
		shrunk += 1
		assert_float(w.x).is_greater(nominal.x)
		if bed - arrive >= PeopleView.EVENING_DISHES_MIN_REMAIN:
			continue
		var t := MPD + w.x
		while t < bed - 0.5:
			assert_int(_act(uid, t, arrive)).is_not_equal(PeopleView.HomeAct.DISHES)
			t += 1.0
	assert_int(shrunk).is_greater(0)


func test_early_arrival_keeps_nominal_chain() -> void:
	for uid in [1, 7, 42]:
		var nominal := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true)
		var w := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true, true, 1020.0)
		assert_float(w.x).is_equal(nominal.x)
		var t := MPD + nominal.x + 1.0
		assert_int(_act(uid, t, MPD + 1020.0)).is_equal(_act(uid, t, -1.0))


func test_hotel_guest_never_gets_bath_stretch_or_yoga() -> void:
	var bad := [PeopleView.HomeAct.TOWEL, PeopleView.HomeAct.FACE, PeopleView.HomeAct.TEETH,
			PeopleView.HomeAct.STRETCH, PeopleView.HomeAct.YOGA]
	for uid in range(1, 40):
		for k in 300:
			for anchors in [COUCH, PackedFloat32Array()]:
				for h2 in [true, false]:
					assert_bool(PeopleView.home_effective_act(uid, k, anchors, false, h2) in bad).is_false()


func _evening_for(uid: int, minutes_before_bed: float) -> Dictionary:
	var bed := PeopleView.sleep_bed_minute(uid, RHYTHM[1], RHYTHM[3])
	var arrive := bed - minutes_before_bed
	var nominal := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true)
	var w := PeopleView.home_chain_window(uid, PeopleView.Chain.EVENING, ZONES, RHYTHM, true, true, arrive)
	var acts := {}
	var t := MPD + arrive
	while t < MPD + bed - 0.5:
		acts[_act(uid, t, MPD + arrive)] = true
		t += 1.0
	return {"bed": bed, "arrive": arrive, "nominal": nominal, "w": w, "acts": acts}


func test_arrival_well_before_chain_is_nominal() -> void:
	for uid in [1, 7, 42, 99]:
		var r := _evening_for(uid, 400.0)
		assert_float((r["w"] as Vector2).x).is_equal_approx((r["nominal"] as Vector2).x, 0.01)
		assert_float((r["w"] as Vector2).y).is_equal_approx(r["bed"], 0.01)


func test_arrival_90_min_before_bed_fits_chain_before_bed() -> void:
	for uid in [1, 7, 42, 99]:
		var r := _evening_for(uid, 90.0)
		var w: Vector2 = r["w"]
		assert_float(w.y).is_equal_approx(r["bed"], 0.01)
		assert_float(w.x).is_greater_equal(r["arrive"] - 0.05)  # nothing drawn before the person is home
		assert_float(w.x).is_greater_equal((r["nominal"] as Vector2).x)
		assert_bool((r["acts"] as Dictionary).has(PeopleView.HomeAct.DISHES) or w.x == (r["nominal"] as Vector2).x).is_true()


func test_arrival_40_min_before_bed_drops_dishes_and_still_has_steps() -> void:
	for uid in [1, 7, 42, 99]:
		var r := _evening_for(uid, 40.0)
		var w: Vector2 = r["w"]
		assert_float(w.y).is_equal_approx(r["bed"], 0.01)
		# Spec floors (TV 30 min + cook + teeth) can exceed 40 min: the chain keeps its floor length, shrunk from nominal.
		assert_float(w.y - w.x).is_greater(0.0)  # not zero steps before bed
		assert_float(w.y - w.x).is_less((r["nominal"] as Vector2).y - (r["nominal"] as Vector2).x)
		assert_bool((r["acts"] as Dictionary).is_empty()).is_false()
		assert_bool((r["acts"] as Dictionary).has(PeopleView.HomeAct.DISHES)).is_false()


func test_arrival_after_bed_time_leaves_window_unshrunk() -> void:
	for uid in [1, 7, 42, 99]:
		var r := _evening_for(uid, -30.0)
		assert_float((r["w"] as Vector2).x).is_equal_approx((r["nominal"] as Vector2).x, 0.01)
		assert_float((r["w"] as Vector2).y).is_equal_approx((r["nominal"] as Vector2).y, 0.01)
