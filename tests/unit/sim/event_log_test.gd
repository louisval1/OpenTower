extends GdUnitTestSuite
## EventLog (spec m6 3.8). Story type: Logic (BLOCKING).


func test_record_fields_and_outcome() -> void:
	var l := EventLog.new()
	l.start(1, "fire", 500, 12, "site")
	var r: Dictionary = l.row(1)
	assert_str(r["outcome"]).is_equal("pending")
	assert_int(r["ended_min"]).is_equal(-1)
	assert_int(r["floor"]).is_equal(12)
	l.add_cost(1, 20000, 15000)
	l.add_cost(1, 5000, 5000, true)
	assert_bool(l.finish(1, 700, "lost", 1, "burned")).is_true()
	r = l.row(1)
	assert_str(r["outcome"]).is_equal("lost")
	assert_int(r["cost_full"]).is_equal(25000)
	assert_int(r["cost_charged"]).is_equal(20000)
	assert_int(r["loss"]).is_equal(5000)
	assert_int(r["destroyed"]).is_equal(1)
	assert_str(r["note_key"]).is_equal("burned")
	assert_bool(l.finish(99, 1, "lost")).is_false()


func test_capacity_drops_oldest() -> void:
	var l := EventLog.new()
	for i: int in range(205):
		l.start(i, "fire", i, 0)
	assert_int(l.size()).is_equal(200)
	assert_dict(l.row(4)).is_empty()
	assert_int(l.row(5)["event_uid"]).is_equal(5)


func test_filter_by_type() -> void:
	var l := EventLog.new()
	l.start(1, "fire", 0, 0)
	l.start(2, "pests", 0, 0)
	l.start(3, "fire", 0, 0)
	assert_int(l.rows("fire").size()).is_equal(2)
	assert_int(l.rows().size()).is_equal(3)


func test_save_load_round_trip_through_json() -> void:
	var l := EventLog.new()
	l.start(1, "security_scare", 100, 3, "k")
	l.add_cost(1, 5000, 4000)
	l.finish(1, 160, "found")
	var m := EventLog.new()
	assert_bool(m.load_dict(JSON.parse_string(JSON.stringify(l.to_dict())))).is_true()
	assert_dict(m.to_dict()).is_equal(l.to_dict())
	assert_bool(m.load_dict({"rows": [{"type": 1}]})).is_false()
	assert_int(m.size()).is_equal(1)
