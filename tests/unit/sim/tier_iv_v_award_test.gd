extends GdUnitTestSuite
## Tier IV and V award path from dictionary fixtures (spec m7-endgame 3.4, A4). Story type: Logic (BLOCKING).

const R := TowerModel.Result


## Real tier IV and V rows with empty build lists and no Wait gate (the Wait value needs a running lift system).
func _dict(build4: Array = [], build5: Array = []) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PrestigeConfig.DEFAULT_PATH)) as Dictionary
	for t: Dictionary in d["tiers"]:
		t["wait"] = null
		if int(t["tier"]) == 4:
			t["build"] = build4
		elif int(t["tier"]) == 5:
			t["build"] = build5
	return d


func _sim(tier: int, build4: Array = [], build5: Array = []) -> Simulation:
	var sim: Simulation = PrestigeFixtures.make_sim(SimFixtures.make_tower(2), _dict(build4, build5))
	sim.tier_state.current = tier
	sim.model.tier = tier
	return sim


## One quarter with `size` people of which `worker` are workers (rest residents) and `green` of 100 rated green.
func _quarter(sim: Simulation, q: int, size: int, worker: int, green: int) -> void:
	sim._census_days.clear()
	sim._census_days.append({"total": size, "worker": worker, "resident": size - worker, "guest": 0, "visitor": 0})
	sim._last_content = Vector2i(green, 100)
	sim._tier_check(q)


func test_tier_iv_needs_two_quarters_hold_and_pays_once() -> void:
	var sim: Simulation = _sim(3)
	var before: int = sim.model.funds
	_quarter(sim, 0, 4000, 2400, 70)
	assert_int(sim.tier()).is_equal(3)
	_quarter(sim, 1, 4000, 2400, 70)
	assert_int(sim.tier()).is_equal(4)
	assert_int(sim.tier_state.hold_count).is_equal(0)
	SimFixtures.run_to(sim, 1, 362)
	assert_int(sim.model.funds).is_equal(before + 1200000)
	SimFixtures.run_to(sim, 3, 362)
	assert_int(sim.model.funds).is_equal(before + 1200000)


func test_mix_cap_equality_passes_and_over_cap_fails() -> void:
	var sim: Simulation = _sim(3)
	_quarter(sim, 0, 4000, 2400, 70)  # largest share exactly 0.60
	assert_int(sim.tier_state.hold_count).is_equal(1)
	_quarter(sim, 1, 4000, 2401, 70)  # just above the cap
	assert_int(sim.tier_state.hold_count).is_equal(0)


func test_tier_iv_needs_content_and_size_gates() -> void:
	var sim: Simulation = _sim(3)
	_quarter(sim, 0, 3999, 2000, 70)
	assert_int(sim.tier_state.hold_count).is_equal(0)
	_quarter(sim, 1, 4000, 2000, 69)
	assert_int(sim.tier_state.hold_count).is_equal(0)


func test_critic_good_is_required_for_the_penthouse_build_row() -> void:
	var sim: Simulation = _sim(3, [CriticEvent.PSEUDO_ID])
	var m: TowerModel = sim.model
	m.tier = 4
	m.funds = 100000000
	# No Penthouse stands: unmet whatever the review says.
	sim.events.critic_good = true
	_quarter(sim, 0, 4000, 2000, 70)
	_quarter(sim, 1, 4000, 2000, 70)
	assert_int(sim.tier()).is_equal(3)
	assert_bool(bool(sim.tier_state.history.back()["build_met"])).is_false()


func test_tier_v_row_pays_2_500_000_once_and_one_tier_per_check() -> void:
	var sim: Simulation = _sim(3)
	var before: int = sim.model.funds
	_quarter(sim, 0, 9000, 4500, 80)
	_quarter(sim, 1, 9000, 4500, 80)
	assert_int(sim.tier()).is_equal(4)  # one tier per check even though the numbers fit V
	_quarter(sim, 2, 9000, 4500, 80)
	assert_int(sim.tier()).is_equal(4)  # the awarding quarter does not count towards the next hold
	_quarter(sim, 3, 9000, 4500, 80)
	assert_int(sim.tier()).is_equal(5)
	SimFixtures.run_to(sim, 1, 362)
	assert_int(sim.model.funds).is_equal(before + 1200000 + 2500000)


func test_tier_v_mix_cap_is_050() -> void:
	var sim: Simulation = _sim(4)
	_quarter(sim, 0, 9000, 4501, 80)
	assert_int(sim.tier_state.hold_count).is_equal(0)
	_quarter(sim, 1, 9000, 4500, 80)
	assert_int(sim.tier_state.hold_count).is_equal(1)


## Tier 4 world with the hub catalog entry, a basement slab and a lobby floor; `joined` adds the stairs to the lobby.
func _hub_world(joined: bool) -> Simulation:
	var d: Dictionary = SimFixtures.catalog_dict(100000000)
	(d["facilities"] as Array).append({"id": "transit_hub", "kind": "facility", "tab": "structure", "tier": 4,
			"width": 30, "floors_tall": 3, "cost": 250000, "floors": "below",
			"sim": {"group": "transit_hub", "hub": true, "top_floor": -1, "spaces": 120,
			"fee_per_visit": 8, "upkeep_per_quarter": 6000}})
	d["rules"]["start_lobby_x"] = 0
	d["rules"]["start_lobby_width"] = 90
	var m := TowerModel.new(FacilityCatalog.from_dict(d))
	m.tier = 4
	for f: int in range(-1, -4, -1):
		m.place_many("floor", TowerFixtures.row(0, f, 90))
	assert_int(m.place("transit_hub", Vector2i(0, -1))).is_equal(R.OK)
	if joined:
		assert_int(m.place("stairs", Vector2i(32, -1))).is_equal(R.OK)
	return SimFixtures.make_sim(m)


func test_tier_v_hub_gate_counts_only_a_reached_hub() -> void:
	var row := PrestigeConfig.Row.new()
	row.tier = 5
	row.build.append("transit_hub")
	assert_bool(bool(_hub_world(false)._build_met_map(row)["transit_hub"])).is_false()
	assert_bool(bool(_hub_world(true)._build_met_map(row)["transit_hub"])).is_true()
