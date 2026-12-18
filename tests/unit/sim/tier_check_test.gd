extends GdUnitTestSuite
## End-of-quarter tier check, grants, progress rows. Story type: Logic (BLOCKING).


func _sim() -> Simulation:
	return PrestigeFixtures.make_sim(SimFixtures.make_tower(2))


func test_size_gate_19_vs_20_with_real_data() -> void:
	var p: PrestigeConfig = PrestigeConfig.load_from_file()
	var r: PrestigeConfig.Row = p.row_for(2)
	assert_bool(PrestigeConfig.qualifies(r, 19.0, 0.9, -1.0, -1.0)).is_false()
	assert_bool(PrestigeConfig.qualifies(r, 20.0, 0.9, -1.0, -1.0)).is_true()
	assert_bool(PrestigeConfig.qualifies(r, 20.0, 0.4999, -1.0, -1.0)).is_false()
	assert_bool(PrestigeConfig.qualifies(r, 20.0, 0.50, -1.0, -1.0)).is_true()


func test_hold_then_miss_resets_and_two_award() -> void:
	var sim: Simulation = _sim()
	PrestigeFixtures.check(sim, 0, 12, 5, 10)
	assert_int(sim.tier_state.hold_count).is_equal(1)
	assert_int(sim.tier_state.current).is_equal(1)
	PrestigeFixtures.check(sim, 1, 9, 5, 10)
	assert_int(sim.tier_state.hold_count).is_equal(0)
	PrestigeFixtures.check(sim, 2, 12, 5, 10)
	PrestigeFixtures.check(sim, 3, 12, 5, 10)
	assert_int(sim.tier_state.current).is_equal(2)
	assert_int(sim.tier_state.hold_count).is_equal(0)
	assert_int(sim.tier_state.awarded_quarter[2]).is_equal(3)
	assert_int(sim.model.tier).is_equal(2)


func test_na_content_fails() -> void:
	var sim: Simulation = _sim()
	PrestigeFixtures.check(sim, 0, 50, 0, 0)
	assert_int(sim.tier_state.hold_count).is_equal(0)


func test_one_tier_per_check_and_awarding_quarter_does_not_count() -> void:
	var sim: Simulation = _sim()
	for q: int in range(3):
		PrestigeFixtures.check(sim, q, 1000, 9, 10)
	assert_int(sim.tier_state.current).is_equal(2)  # one tier although size also meets III
	assert_bool(sim.tier_state.history[1]["awarded"]).is_true()
	assert_int(sim.tier_state.history[1]["target_tier"]).is_equal(2)
	assert_int(sim.tier_state.history[2]["target_tier"]).is_equal(3)
	assert_int(sim.tier_state.hold_count).is_equal(0)  # III needs wait data: n/a fails


func test_build_unmet_keeps_pending_then_award_when_built() -> void:
	var d: Dictionary = SimFixtures.catalog_dict()
	(d["facilities"] as Array).append({"id": "security_post", "kind": "facility", "tab": "structure",
			"width": 4, "cost": 100, "floors": "above"})
	var m := TowerModel.new(FacilityCatalog.from_dict(d))
	m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, 1, SimFixtures.LOBBY_W))
	SimFixtures.add_stairs_chain(m, 1)  # security_active needs a public route from the lobby
	var dd: Dictionary = PrestigeFixtures.small_dict()
	(dd["tiers"] as Array)[1]["wait"] = null
	var sim2: Simulation = PrestigeFixtures.make_sim(m, dd)
	sim2.tier_state.current = 2
	PrestigeFixtures.check(sim2, 0, 1000, 9, 10)
	PrestigeFixtures.check(sim2, 1, 1000, 9, 10)
	assert_int(sim2.tier_state.current).is_equal(2)
	assert_int(sim2.tier_state.hold_count).is_equal(2)
	m.place("security_post", Vector2i(20, 1))
	PrestigeFixtures.check(sim2, 2, 1000, 9, 10)
	assert_int(sim2.tier_state.current).is_equal(3)
	assert_int(sim2.tier_state.hold_count).is_equal(0)


func test_no_demotion_and_iv_unmet_without_error() -> void:
	var sim: Simulation = _sim()
	sim.tier_state.current = 3
	PrestigeFixtures.check(sim, 0, 1000, 9, 10)
	PrestigeFixtures.check(sim, 1, 1000, 9, 10)
	assert_int(sim.tier_state.current).is_equal(3)  # row IV build is unmet
	PrestigeFixtures.check(sim, 2, 0, 0, 0)
	assert_int(sim.tier_state.current).is_equal(3)
	assert_int(sim.model.tier).is_equal(1)  # untouched: only awards write it


func test_signals_fire_once_and_grant_posts_next_0600_once() -> void:
	var m: TowerModel = SimFixtures.make_tower(2)
	var sim: Simulation = PrestigeFixtures.make_sim(m)
	var tiers: Array[int] = []
	sim.tier_changed.connect(func(t: int, _g: int) -> void: tiers.append(t))
	PrestigeFixtures.check(sim, 0, 12, 5, 10)
	PrestigeFixtures.check(sim, 1, 12, 5, 10)
	assert_array(tiers).contains_exactly([2])
	var before: int = m.funds
	SimFixtures.run_to(sim, 1, 359)
	assert_int(m.funds).is_equal(before)
	SimFixtures.run_to(sim, 1, 362)
	assert_int(m.funds).is_equal(before + 150000)
	assert_int(sim.current_ledger().grants).is_equal(150000)
	SimFixtures.run_to(sim, 2, 362)
	assert_int(m.funds).is_equal(before + 150000)


func test_quarter_end_runs_check_after_settlement() -> void:
	var m: TowerModel = SimFixtures.make_tower(2)
	SimFixtures.add_stairs_chain(m, 2)
	for x: int in [14, 18, 22]:
		m.place("office", Vector2i(x, 2))
	var sim: Simulation = PrestigeFixtures.make_sim(m)
	var seen: Array[Dictionary] = []
	sim.tier_checked.connect(func(q: int, ok: bool, hold: int) -> void: seen.append({"q": q, "ok": ok, "hold": hold}))
	SimFixtures.run_to(sim, 4, 1)
	assert_int(seen.size()).is_equal(1)
	assert_int(seen[0]["q"]).is_equal(0)
	var days: Array[Dictionary] = sim.census_days()
	assert_int(days.size()).is_equal(0)  # cleared after the check
	assert_float(sim.tier_state.history[0]["size"]).is_greater(0.0)
	assert_bool(seen[0]["ok"]).is_true()  # tenants arrive on day 0, so the quarter has enough rated samples


func test_tier_progress_rows() -> void:
	var sim: Simulation = PrestigeFixtures.make_sim(SimFixtures.make_tower(2))
	sim.tier_state.current = 2
	sim._census_days.append({"total": 18, "worker": 18, "resident": 0, "guest": 0, "visitor": 0})
	var pr: Dictionary = sim.tier_progress()
	assert_int(pr["next_tier"]).is_equal(3)
	assert_int(pr["hold_needed"]).is_equal(2)
	var rows: Dictionary = {}
	for r: Dictionary in pr["rows"]:
		rows[r["id"]] = r
	assert_str(rows["size"]["status"]).is_equal("amber")  # 18 of 20, 85 % band is 17
	assert_float(rows["size"]["current"]).is_equal(18.0)
	assert_float(rows["size"]["target"]).is_equal(20.0)
	assert_str(rows["content"]["status"]).is_equal("red")
	assert_bool(rows["content"]["na"]).is_true()
	assert_bool(rows["wait"]["na"]).is_true()
	assert_str(rows["build:security_post"]["status"]).is_equal("red")
	assert_bool(rows.has("mix")).is_false()
	assert_str(pr["nearest_unmet"]).is_equal("size")
	sim.tier_state.current = 5
	assert_int(sim.tier_progress()["next_tier"]).is_equal(0)


func test_requirement_row_band_edges() -> void:
	var p: PrestigeConfig = PrestigeConfig.load_from_file()
	var r: PrestigeConfig.Row = p.row_for(4)
	var rows: Array[Dictionary] = p.requirement_rows(r, 4000.0, 0.61, 2400.0, 0.66, {})
	var by: Dictionary = {}
	for x: Dictionary in rows:
		by[x["id"]] = x
	assert_str(by["size"]["status"]).is_equal("green")
	assert_str(by["content"]["status"]).is_equal("amber")
	assert_str(by["wait"]["status"]).is_equal("amber")  # 2400 = 1920 * 1.25, edge inclusive
	assert_str(by["mix"]["status"]).is_equal("red")
	assert_str(p.requirement_rows(r, 4000.0, 0.7, 2400.1, 0.6, {})[2]["status"]).is_equal("red")
