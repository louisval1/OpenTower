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
