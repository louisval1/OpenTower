extends GdUnitTestSuite
## ProblemFeed model, FP2 ranking (spec m6 3.8, 4). Story type: Logic (BLOCKING).


func _feed() -> ProblemFeed:
	return ProblemFeed.new()


func _keys(rows: Array[Dictionary]) -> Array:
	var out: Array = []
	for r: Dictionary in rows:
		out.append(r["key"])
	return out


func test_fp2_scare_ranks_above_fire_then_queue_then_info() -> void:
	var f: ProblemFeed = _feed()
	f.push("info", "capsule", 1, "t", 10)
	f.push("queue", "lifts", 2, "t", 5)
	f.push("fire", "fire", 3, "t", 1, {}, {}, 180, "", true)
	f.push("scare", "scare", 3, "t", 2, {}, {}, 120, "", true)
	assert_array(_keys(f.ranked(20))).is_equal(["scare", "fire", "queue", "info"])


func test_ties_by_created_then_key_deterministic() -> void:
	var f: ProblemFeed = _feed()
	f.push("b", "x", 2, "t", 5)
	f.push("a", "x", 2, "t", 5)
	f.push("c", "x", 2, "t", 1)
	assert_array(_keys(f.ranked(0))).is_equal(["c", "a", "b"])
	var g: ProblemFeed = _feed()
	g.push("c", "x", 2, "t", 1)
	g.push("a", "x", 2, "t", 5)
	g.push("b", "x", 2, "t", 5)
	assert_array(_keys(g.ranked(0))).is_equal(["c", "a", "b"])


func test_sooner_deadline_first_and_none_last() -> void:
	var f: ProblemFeed = _feed()
	f.push("none", "x", 2, "t", 0)
	f.push("late", "x", 2, "t", 0, {}, {}, 500)
	f.push("soon", "x", 2, "t", 9, {}, {}, 100)
	assert_array(_keys(f.ranked(0))).is_equal(["soon", "late", "none"])


func test_merge_by_key_counts_members() -> void:
	var f: ProblemFeed = _feed()
	for i: int in range(6):
		f.push("room:%d" % i, "dirty", 2, "rooms_dirty", i, {"floor": i}, {}, -1, "rooms_dirty")
	f.push("other", "x", 1, "t", 0)
	var rows: Array[Dictionary] = f.ranked(10)
	assert_int(rows.size()).is_equal(2)
	assert_int(rows[0]["count"]).is_equal(6)
	assert_int(rows[1]["count"]).is_equal(1)


func test_capacity_drops_lowest_rank_but_never_urgent() -> void:
	var f: ProblemFeed = _feed()
	f.capacity = 50
	for i: int in range(60):
		f.push("u%d" % i, "x", 3, "t", i)
	assert_int(f.size()).is_equal(60)  # urgent never dropped
	for i: int in range(10):
		f.push("w%d" % i, "x", 2, "t", i)
	assert_int(f.size()).is_equal(60)
	assert_bool(f.has_key("w0")).is_false()
	var g: ProblemFeed = _feed()
	g.capacity = 3
	g.push("a", "x", 1, "t", 0)
	g.push("b", "x", 2, "t", 0)
	g.push("c", "x", 2, "t", 1)
	g.push("d", "x", 3, "t", 2)
	assert_int(g.size()).is_equal(3)
	assert_bool(g.has_key("a")).is_false()
	assert_bool(g.has_key("d")).is_true()


func test_snooze_hides_non_urgent_for_24h_but_not_urgent() -> void:
	var f: ProblemFeed = _feed()
	f.push("w", "x", 2, "t", 0)
	f.push("u", "x", 3, "t", 0)
	assert_bool(f.snooze("w", 100)).is_true()
	assert_bool(f.snooze("u", 100)).is_false()
	assert_array(_keys(f.ranked(101))).is_equal(["u"])
	assert_array(_keys(f.ranked(100 + 1439))).is_equal(["u"])
	assert_array(_keys(f.ranked(100 + 1440))).is_equal(["u", "w"])


func test_resolve_removes_and_signals() -> void:
	var f: ProblemFeed = _feed()
	var n: Array[int] = [0]
	f.changed.connect(func() -> void: n[0] += 1)
	f.push("a", "x", 2, "t", 0)
	assert_bool(f.resolve("a")).is_true()
	assert_bool(f.resolve("a")).is_false()
	assert_int(f.size()).is_equal(0)
	assert_int(n[0]).is_equal(2)


func test_jump_returns_source() -> void:
	var f: ProblemFeed = _feed()
	f.push("a", "x", 2, "t", 0, {"floor": 12, "x": 40.0, "uid": 7})
	var s: Dictionary = f.jump("a")
	assert_int(s["floor"]).is_equal(12)
	assert_int(s["uid"]).is_equal(7)
	assert_dict(f.jump("zz")).is_empty()


func test_push_same_key_replaces_and_keeps_created() -> void:
	var f: ProblemFeed = _feed()
	f.push("a", "x", 2, "t1", 5)
	f.push("a", "x", 2, "t2", 99)
	assert_int(f.size()).is_equal(1)
	assert_int(f.entry("a")["created_min"]).is_equal(5)
	assert_str(f.entry("a")["text_key"]).is_equal("t2")


func test_m3_to_m5_style_pushes_accepted_and_round_trip() -> void:
	var f: ProblemFeed = _feed()
	f.push("sky_unserved:3", "sky_lobby", 2, "sky_lobby_unserved", 30, {"floor": 20})
	f.push("tier_req:size", "tier", 1, "tier_requirement_met", 31)
	f.snooze("tier_req:size", 40)
	var g: ProblemFeed = _feed()
	assert_bool(g.load_dict(JSON.parse_string(JSON.stringify(f.to_dict())))).is_true()
	assert_dict(g.to_dict()).is_equal(f.to_dict())
	assert_array(_keys(g.ranked(50))).is_equal(["sky_unserved:3"])
	assert_bool(g.load_dict({"entries": 5})).is_false()
