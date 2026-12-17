extends GdUnitTestSuite
## Headless benchmark of one frame's people query at ~10,000 people. No GPU: only the CPU query is
## timed, not drawing. Bounds are deliberately generous so shared CI machines do not flake.

const COUNT: int = 10000
const MAX_ROWS_MS: float = 250.0
const CAMERA := Rect2(30.0, 20.0, 60.0, 10.0)  # ~1900x1280 px of world at 32/128 px cells


func _time_ms(f: Callable, reps: int) -> float:
	var t0 := Time.get_ticks_usec()
	for i in reps:
		f.call()
	return float(Time.get_ticks_usec() - t0) / 1000.0 / float(reps)


func test_culled_rows_query_at_10k_people_is_cheap() -> void:
	var sim := PeopleSynth.make_sim()
	PeopleSynth.fill(sim, COUNT)
	assert_int(sim.population()).is_equal(COUNT)
	var rows := PackedFloat32Array()
	var culled_n := [0]
	var culled := _time_ms(func() -> void: culled_n[0] = sim.people_view_rows(CAMERA, rows), 5)
	var all_ms := _time_ms(func() -> void: sim.people_view_rows(Rect2(-10.0, -10.0, 500.0, 500.0), rows), 5)
	var scan := _time_ms(func() -> void: sim.people_view_rows_scan(CAMERA, rows), 5)
	var old := _time_ms(func() -> void: sim.people_views(), 3)
	print("PEOPLE_BENCH people=%d camera_rows=%d culled_ms=%.2f all_rows_ms=%.2f old_people_views_ms=%.2f scan_culled_ms=%.2f" % [
		COUNT, culled_n[0], culled, all_ms, old, scan])
	assert_int(culled_n[0]).is_greater(0)
	assert_int(culled_n[0]).is_less(COUNT / 2)
	assert_float(culled).is_less(MAX_ROWS_MS)
	assert_float(all_ms).is_less(MAX_ROWS_MS * 2.0)
