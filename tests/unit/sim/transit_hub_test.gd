extends GdUnitTestSuite
## Transit Hub placement, reach, FT1 arrival share and throughput (spec m7-endgame 3.2, A2).
## Story type: Logic (BLOCKING).

const R := TowerModel.Result
const SLAB_X: int = 0
const SLAB_W: int = 90
const HUB_A: int = 0
const HUB_B: int = 40
const STAIRS_X: int = 32


## Tier 4 model with a 90-wide basement slab on -1..-3, the hub catalog entry, and an office floor.
func _model() -> TowerModel:
	var d: Dictionary = SimFixtures.catalog_dict(100000000)
	(d["facilities"] as Array).append({"id": "transit_hub", "kind": "facility", "tab": "structure", "tier": 4,
			"width": 30, "floors_tall": 3, "cost": 250000, "floors": "below",
			"sim": {"group": "transit_hub", "hub": true, "top_floor": -1, "spaces": 120,
			"fee_per_visit": 8, "upkeep_per_quarter": 6000}})
	d["rules"]["start_lobby_x"] = SLAB_X
	d["rules"]["start_lobby_width"] = SLAB_W
	var m := TowerModel.new(FacilityCatalog.from_dict(d))
	m.tier = 4
	for f: int in range(-1, -4, -1):
		m.place_many("floor", TowerFixtures.row(SLAB_X, f, SLAB_W))
	for f: int in range(1, 3):
		m.place_many("floor", TowerFixtures.row(SimFixtures.LOBBY_X, f, SimFixtures.LOBBY_W))
	return m


func _joined(m: TowerModel) -> void:
	assert_int(m.place("stairs", Vector2i(STAIRS_X, -1))).is_equal(R.OK)  # -1 to 0


func _full_share() -> EndgameConfig:
	return EndgameConfig.from_dict({"transit": {"hub_share_max": 1.0, "throughput": 2}})


func test_hub_top_floor_must_be_minus_one() -> void:
	var m: TowerModel = _model()
	assert_int(m.check_place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
	assert_int(m.check_place("transit_hub", Vector2i(HUB_A, -2))).is_equal(R.WRONG_FLOOR)
	assert_int(m.check_place("transit_hub", Vector2i(HUB_A, 1))).is_equal(R.WRONG_FLOOR)


func test_at_most_max_hubs_per_tower() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
	assert_int(m.place("transit_hub", Vector2i(HUB_B, -1))).is_equal(R.OK)
	assert_int(m.hub_count()).is_equal(2)
	assert_int(m.check_place("transit_hub", Vector2i(70, -1))).is_equal(R.TOO_MANY)


func test_hub_is_reached_only_with_a_route_to_the_lobby() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
	var sim: Simulation = SimFixtures.make_sim(m)
	assert_int(sim.reached_hubs().size()).is_equal(0)
	_joined(m)
	assert_int(sim.reached_hubs().size()).is_equal(1)


func test_ft1_threshold_example_212_hub_590_lobby() -> void:
	var eg := EndgameConfig.new()
	assert_int(roundi(eg.hub_share(1) * 1000.0)).is_equal(350)
	assert_bool(212 < roundi(eg.hub_share(1) * 1000.0)).is_true()
	assert_bool(590 < roundi(eg.hub_share(1) * 1000.0)).is_false()
	assert_float(eg.hub_share(0)).is_equal(0.0)
	assert_float(eg.hub_share(2)).is_equal(0.35)  # capped at hub_share_max


func test_pick_hub_follows_the_hash_draw() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
	_joined(m)
	var sim: Simulation = SimFixtures.make_sim(m)
	var seed_v: int = sim.config.rng_seed
	var slot: int = m.endgame.hub_hash_slot
	var seen_hub: bool = false
	var seen_lobby: bool = false
	for uid: int in range(1, 60):
		var p := Person.new()
		p.uid = uid
		p.role = "office_worker"
		var h: int = SimHash.hash_range(seed_v, uid, 0, slot, 1000)
		sim._hub_minute = -1
		var pick: TowerModel.Placement = sim._pick_hub(p, 0, 0)
		assert_bool(pick != null).is_equal(h < 350)
		seen_hub = seen_hub or pick != null
		seen_lobby = seen_lobby or pick == null
	assert_bool(seen_hub and seen_lobby).is_true()


func test_residents_and_guests_never_use_a_hub() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
	_joined(m)
	m.endgame = _full_share()
	var sim: Simulation = SimFixtures.make_sim(m)
	for role: String in ["resident", "guest", "staff", "critic"]:
		var p := Person.new()
		p.uid = 5
		p.role = role
		assert_object(sim._pick_hub(p, 0, 0)).is_null()
	var w := Person.new()
	w.uid = 5
	w.role = "visitor"
	assert_object(sim._pick_hub(w, 0, 0)).is_not_null()


func test_throughput_cap_sends_the_overflow_through_the_lobby() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
	_joined(m)
	m.endgame = _full_share()  # share 1.0, throughput 2 per minute
	var sim: Simulation = SimFixtures.make_sim(m)
	var got: Array[bool] = []
	for uid: int in range(1, 5):
		var p := Person.new()
		p.uid = uid
		p.role = "office_worker"
		got.append(sim._pick_hub(p, 0, 100) != null)
	assert_array(got).is_equal([true, true, false, false])
	var q := Person.new()
	q.uid = 9
	q.role = "office_worker"
	assert_object(sim._pick_hub(q, 0, 101)).is_not_null()  # counters reset next minute


func test_zero_hubs_changes_nothing() -> void:
	var m: TowerModel = _model()
	m.endgame = _full_share()
	var sim: Simulation = SimFixtures.make_sim(m)
	var p := Person.new()
	p.uid = 1
	p.role = "office_worker"
	assert_object(sim._pick_hub(p, 0, 0)).is_null()
	assert_float(m.endgame.hub_share(0)).is_equal(0.0)


func test_hub_arrivals_keep_their_role_so_mix_is_unchanged() -> void:
	var roles: Array[Dictionary] = []
	for with_hub: bool in [false, true]:
		var m: TowerModel = _model()
		assert_int(m.place("office", Vector2i(20, 1))).is_equal(R.OK)
		assert_int(m.place("stairs", Vector2i(14, 0))).is_equal(R.OK)
		if with_hub:
			assert_int(m.place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
			assert_int(m.place("stairs", Vector2i(STAIRS_X, -1))).is_equal(R.OK)
			m.endgame = _full_share()
		var sim: Simulation = SimFixtures.make_sim(m)
		SimFixtures.run(sim, 600)
		var c: Dictionary = {}
		for uid: int in sim.person_ids():
			var r: String = sim.person(uid).role
			c[r] = int(c.get(r, 0)) + 1
		roles.append(c)
	assert_dict(roles[1]).is_equal(roles[0])


func test_unreached_hub_raises_a_feed_entry_and_clears_when_reached() -> void:
	var m: TowerModel = _model()
	assert_int(m.place("transit_hub", Vector2i(HUB_A, -1))).is_equal(R.OK)
	var sim: Simulation = SimFixtures.make_sim(m)
	sim.refresh_reachability()
	var uid: int = m.placement_at(Vector2i(HUB_A, -1)).uid
	var key: String = "hub_unreached:%d" % uid
	assert_bool(sim.problem_feed.has_key(key)).is_true()
	assert_int(int(sim.problem_feed.entry(key)["severity"])).is_equal(ProblemFeed.WARNING)
	assert_int(int((sim.problem_feed.entry(key)["source"] as Dictionary)["uid"])).is_equal(uid)
	_joined(m)
	sim.refresh_reachability()
	assert_bool(sim.problem_feed.has_key(key)).is_false()
