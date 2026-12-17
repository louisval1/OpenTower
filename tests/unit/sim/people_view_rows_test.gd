extends GdUnitTestSuite
## Simulation.people_view_rows (culled packed rows) agrees with people_views() and culls by rect.

const FULL := Rect2(-1000.0, -1000.0, 4000.0, 4000.0)


func test_full_rect_matches_people_views() -> void:
	var sim := PeopleSynth.make_sim()
	PeopleSynth.fill(sim, 300)
	var rows := PackedFloat32Array()
	var n := sim.people_view_rows(FULL, rows)
	assert_int(n).is_equal(300)
	assert_int(rows.size()).is_equal(300 * Simulation.VIEW_ROW_STRIDE)
	var by_uid: Dictionary = {}
	for v: PersonView in sim.people_views():
		by_uid[v.uid] = v
	for i in n:
		var o := i * Simulation.VIEW_ROW_STRIDE
		var v: PersonView = by_uid[int(rows[o + 5])]
		assert_float(rows[o]).is_equal_approx(v.x, 0.001)
		assert_float(rows[o + 1]).is_equal_approx(v.floor_pos, 0.001)
		assert_int(int(rows[o + 2])).is_equal(v.lane)
		assert_int(int(rows[o + 3])).is_equal(int(v.tint))
		assert_int(int(rows[o + 4])).is_equal(int(v.state))


func test_rect_culls_other_floors_and_columns() -> void:
	var sim := PeopleSynth.make_sim()
	PeopleSynth.fill(sim, 600, 50, 120)
	var rows := PackedFloat32Array()
	var rect := Rect2(10.0, 10.0, 30.0, 5.0)  # x 10..40, floors 10..15
	var n := sim.people_view_rows(rect, rows)
	var expect := 0
	for v: PersonView in sim.people_views():
		if rect.has_point(Vector2(v.x, v.floor_pos)) or Rect2(rect.position, rect.size).grow(0.0).encloses(Rect2(v.x, v.floor_pos, 0, 0)):
			expect += 1
	assert_int(n).is_greater(0)
	assert_int(n).is_less(600)
	assert_int(n).is_equal(expect)
	for i in n:
		var o := i * Simulation.VIEW_ROW_STRIDE
		assert_bool(rows[o] >= 10.0 and rows[o] <= 40.0 and rows[o + 1] >= 10.0 and rows[o + 1] <= 15.0).is_true()


func test_buffer_is_cleared_and_offsite_skipped() -> void:
	var sim := PeopleSynth.make_sim()
	PeopleSynth.fill(sim, 10)
	(sim._persons[1] as Person).loc = Person.Loc.OFFSITE
	var rows := PackedFloat32Array([1.0, 2.0])
	assert_int(sim.people_view_rows(FULL, rows)).is_equal(9)
	assert_int(rows.size()).is_equal(9 * Simulation.VIEW_ROW_STRIDE)


func _sorted_rows(rows: PackedFloat32Array, n: int) -> Array:
	var out: Array = []
	for i in n:
		var o := i * Simulation.VIEW_ROW_STRIDE
		out.append(Array(rows.slice(o, o + Simulation.VIEW_ROW_STRIDE)))
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[5] < b[5])
	return out


func test_floor_bucketed_query_equals_full_scan() -> void:
	var sim := PeopleSynth.make_sim()
	PeopleSynth.fill(sim, 600, 50, 120)
	for rect: Rect2 in [FULL, Rect2(10.0, 10.0, 30.0, 5.0), Rect2(0.0, 0.0, 120.0, 1.0), Rect2(5.5, 20.5, 40.0, 3.0)]:
		var a := PackedFloat32Array()
		var b := PackedFloat32Array()
		var na := sim.people_view_rows(rect, a)
		var nb := sim.people_view_rows_scan(rect, b)
		assert_int(na).is_equal(nb)
		assert_array(_sorted_rows(a, na)).is_equal(_sorted_rows(b, nb))
