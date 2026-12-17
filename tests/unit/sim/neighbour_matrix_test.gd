extends GdUnitTestSuite
## Neighbour matrix, FN1 weights, caps, tier gate and read-only accessors (spec m5 3.8). Story type: Logic.


func _model() -> NeighbourModel:
	return NeighbourModel.load_default()


func test_matrix_loads_and_is_asymmetric() -> void:
	var n: NeighbourModel = _model()
	assert_int(n.active_from_tier).is_equal(3)
	assert_float(n.nuisance_rate).is_equal(0.015)
	assert_int(n.strength("office", "snack_bar")).is_equal(-1)
	assert_int(n.strength("snack_bar", "office")).is_equal(1)
	assert_int(n.strength("office", "recycling_plant")).is_equal(-2)
	assert_int(n.strength("car_park", "office")).is_equal(0)
	assert_str(n.group_of("hotel_double", "")).is_equal("hotel")
	assert_str(n.group_of("bistro", "bistro")).is_equal("bistro")
	assert_int(n.strength("office", "office")).is_equal(0)


func test_weights_same_floor_gap_bands() -> void:
	var n: NeighbourModel = _model()
	# a covers x 0..9; b starts after the gap.
	assert_float(n.weight(0, 10, 1, 1, 22, 5, 1, 1)).is_equal(1.0)   # gap 12
	assert_float(n.weight(0, 10, 1, 1, 23, 5, 1, 1)).is_equal(0.5)   # gap 13
	assert_float(n.weight(0, 10, 1, 1, 40, 5, 1, 1)).is_equal(0.5)   # gap 30
	assert_float(n.weight(0, 10, 1, 1, 41, 5, 1, 1)).is_equal(0.0)   # gap 31


func test_weights_adjacent_and_two_floors() -> void:
	var n: NeighbourModel = _model()
	assert_float(n.weight(0, 10, 1, 1, 5, 10, 2, 2)).is_equal(0.75)  # adjacent, overlap
	assert_float(n.weight(0, 10, 1, 1, 22, 5, 2, 2)).is_equal(0.35)  # adjacent, gap 12
	assert_float(n.weight(0, 10, 1, 1, 23, 5, 2, 2)).is_equal(0.0)   # adjacent, gap 13
	assert_float(n.weight(0, 10, 1, 1, 5, 10, 3, 3)).is_equal(0.25)  # two floors, overlap
	assert_float(n.weight(0, 10, 1, 1, 22, 5, 3, 3)).is_equal(0.0)   # two floors, no overlap
	assert_float(n.weight(0, 10, 1, 1, 5, 10, 4, 4)).is_equal(0.0)   # three floors


func test_two_floor_facility_uses_nearest_row() -> void:
	var n: NeighbourModel = _model()
	# cinema rows 2..3 against a floor 1 owner: nearest row is adjacent; against floor 4: adjacent too.
	assert_float(n.weight(0, 10, 1, 1, 5, 30, 2, 3)).is_equal(0.75)
	assert_float(n.weight(0, 10, 4, 4, 5, 30, 2, 3)).is_equal(0.75)
	assert_float(n.weight(0, 10, 2, 2, 40, 30, 2, 3)).is_equal(0.5)  # same row (cinema floor), gap 30


func test_caps_and_tier_gate_and_order() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var apt: int = NeighbourFixtures.put(m, "apartment", 30, 1)
	# plant above (w 0.75, s -2), office (w 1.0, s -1) and event hall (w 1.0, s -2) on the same floor.
	var plant: int = NeighbourFixtures.put(m, "recycling_plant", 30, 2)
	var office: int = NeighbourFixtures.put(m, "office", 45, 1)
	var event: int = NeighbourFixtures.put(m, "event_hall", 54, 1)
	m.tier = 2
	var sim: Simulation = NeighbourFixtures.sim(m)
	# Tier 2: everything off.
	assert_array(sim.neighbour_dislikes(apt)).is_empty()
	assert_vector(sim.neighbour_dl(apt)).is_equal(Vector2.ZERO)
	assert_float(sim.rent_mult_n(apt)).is_equal(1.0)
	m.tier = 3
	sim.tier_state.current = 3
	var dl: Vector2 = sim.neighbour_dl(apt)
	# plant 1.5 + office 1.0 + event hall 2.0 = 4.5, capped at 3
	assert_float(dl.x).is_equal(3.0)
	assert_float(dl.y).is_equal(0.0)
	var expect: Array[int] = [plant, office, event]
	expect.sort()
	assert_array(sim.neighbour_dislikes(apt)).is_equal(expect)
	assert_array(sim.neighbour_likes(apt)).is_empty()
	assert_float(sim.rent_mult_n(apt)).is_equal(clampf(1.0 - 0.04 * 3.0, 0.88, 1.06))


func test_like_cap_two() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var bistro: int = NeighbourFixtures.put(m, "bistro", 30, 1)
	var a: int = NeighbourFixtures.put(m, "office", 51, 1)
	NeighbourFixtures.put(m, "apartment", 60, 1)
	NeighbourFixtures.put(m, "office", 30, 2)
	var sim: Simulation = NeighbourFixtures.sim(m)
	assert_float(sim.neighbour_dl(bistro).y).is_equal(2.0)  # office, apartment, office above: 3.75 capped
	assert_int(sim.neighbour_likes(bistro).size()).is_equal(3)
	assert_bool(sim.neighbour_likes(bistro).has(a)).is_true()


func test_summary_lists_effects() -> void:
	var m: TowerModel = NeighbourFixtures.tower(3)
	var ids: Dictionary = NeighbourFixtures.worked_example(m)
	var sim: Simulation = NeighbourFixtures.sim(m)
	var sum: Dictionary = sim.neighbour_summary(ids["apt"] as int)
	assert_bool(sum["active"] as bool).is_true()
	assert_float(sum["d"] as float).is_equal_approx(2.5, 0.0001)
	assert_float(sum["l"] as float).is_equal_approx(0.5, 0.0001)
	assert_int((sum["dislikes"] as Array).size()).is_equal(2)
	assert_int((sum["likes"] as Array).size()).is_equal(1)
	var first: Dictionary = (sum["dislikes"] as Array)[0] as Dictionary
	assert_int(first["uid"] as int).is_equal(ids["office"] as int)
	assert_float(first["effect"] as float).is_equal_approx(1.0, 0.0001)
	var within: Array[int] = sim.facilities_within(ids["apt"] as int, 0, 12)
	assert_bool(within.has(ids["office"] as int)).is_true()
	assert_bool(within.has(ids["clinic"] as int)).is_false()
	assert_bool(within.has(ids["bistro"] as int)).is_false()
