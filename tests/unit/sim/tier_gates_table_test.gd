extends GdUnitTestSuite
## Tier gate boundaries (R3): for every shipped Size gate, population n-1 fails and n passes. Thresholds come
## from assets/data/prestige_tiers.json via PrestigeConfig. Story type: Logic (BLOCKING).

const EXPECTED_SIZES: Dictionary = {2: 60.0, 3: 250.0, 4: 800.0, 5: 1700.0}


## Simulation with the Landmark's other gates satisfiable; size/content set per quarter by the test.
class StubSim extends Simulation:
	func sky_lobby_count() -> int:
		return 99

	func garden_ok() -> bool:
		return true


## Passing values for every non-size gate of `r`.
func _passes_rest(r: PrestigeConfig.Row, size: float) -> bool:
	var wait: float = PrestigeConfig.NA if r.wait == PrestigeConfig.NA else r.wait
	var mix: float = PrestigeConfig.NA if r.mix == PrestigeConfig.NA else r.mix
	return PrestigeConfig.qualifies(r, size, maxf(r.content, 0.0), wait, mix)


func test_shipped_config_has_the_four_tier_rows() -> void:
	var p: PrestigeConfig = PrestigeConfig.load_from_file()
	for t: int in EXPECTED_SIZES:
		assert_float(p.row_for(t).size).is_equal(EXPECTED_SIZES[t])


func test_size_gate_n_minus_one_fails_and_n_passes_per_tier() -> void:
	var p: PrestigeConfig = PrestigeConfig.load_from_file()
	for t: int in [2, 3, 4, 5]:
		var r: PrestigeConfig.Row = p.row_for(t)
		assert_bool(r != null).is_true()
		assert_bool(_passes_rest(r, r.size - 1.0)).is_false()
		assert_bool(_passes_rest(r, r.size)).is_true()


func test_tier_sizes_increase_with_tier() -> void:
	var p: PrestigeConfig = PrestigeConfig.load_from_file()
	for t: int in [3, 4, 5]:
		assert_float(p.row_for(t).size).is_greater(p.row_for(t - 1).size)
	assert_float(p.landmark_size).is_greater(p.row_for(5).size)


func test_content_gate_n_minus_a_hair_fails_and_n_passes_per_tier() -> void:
	var p: PrestigeConfig = PrestigeConfig.load_from_file()
	for t: int in [2, 3, 4, 5]:
		var r: PrestigeConfig.Row = p.row_for(t)
		var wait: float = PrestigeConfig.NA if r.wait == PrestigeConfig.NA else r.wait
		var mix: float = PrestigeConfig.NA if r.mix == PrestigeConfig.NA else r.mix
		assert_bool(PrestigeConfig.qualifies(r, r.size, r.content - 0.001, wait, mix)).is_false()
		assert_bool(PrestigeConfig.qualifies(r, r.size, r.content, wait, mix)).is_true()


func test_landmark_population_n_minus_one_fails_and_n_passes() -> void:
	var p: PrestigeConfig = PrestigeConfig.load_from_file()
	var n: int = int(p.landmark_size)
	var green: int = int(ceil(p.landmark_content * 100.0))
	var sim := StubSim.new(SimFixtures.make_tower(2), SimFixtures.make_config(), p)
	sim.tier_state.current = 5
	sim._census_days.clear()
	sim._census_days.append({"total": n - 1, "worker": 0, "resident": n - 1, "guest": 0, "visitor": 0})
	sim._last_content = Vector2i(green, 100)
	sim._tier_check(0)
	assert_int(sim.tier_state.landmark_count).is_equal(0)
	sim._census_days.clear()
	sim._census_days.append({"total": n, "worker": 0, "resident": n, "guest": 0, "visitor": 0})
	sim._tier_check(1)
	assert_int(sim.tier_state.landmark_count).is_equal(1)
