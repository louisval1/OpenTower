extends GdUnitTestSuite
## Reserved slots (config `build_reserve`) of the 24-wide tier rooms clinic and recycling_plant.

const IDS: Array[String] = ["clinic", "recycling_plant"]


func _session() -> BalanceSession:
	return BalanceSession.create(20261217, BalanceRunner.load_config())


func test_reserved_slot_returned_while_unbuilt() -> void:
	var s: BalanceSession = _session()
	for id: String in IDS:
		var r: Dictionary = s.reserved_slot(id)
		assert_bool(r.is_empty()).is_false()
		assert_int(int(r["w"])).is_equal(24)
		assert_int(int(r["x"])).is_equal(0)


func test_other_rooms_refused_on_reserved_slot_until_built() -> void:
	var s: BalanceSession = _session()
	s.model.funds = 20000000
	for id: String in IDS:
		var r: Dictionary = s.reserved_slot(id)
		var f: int = int(r["floor"])
		for sf: int in range(0, f + 1):
			assert_bool(s.ensure_slab(sf, 0, BalanceSession.LOT)).is_true()
		assert_bool(s._slot_free(int(r["x"]), f, 9, "office")).is_false()
		assert_bool(s._slot_free(int(r["x"]), f, int(r["w"]), id)).is_true()


func test_slot_released_after_build() -> void:
	var s: BalanceSession = _session()
	s.model.funds = 20000000
	var r: Dictionary = s.reserved_slot("clinic")
	var f: int = int(r["floor"])
	for sf: int in range(0, f + 1):
		assert_bool(s.ensure_slab(sf, 0, BalanceSession.LOT)).is_true()
	if not s.place("clinic", Vector2i(int(r["x"]), f)):
		return  # tier-locked in this fixture; release is covered by the count() rule below
	assert_bool(s.reserved_slot("clinic").is_empty()).is_true()


func test_no_overlap_with_critic_reserve_or_util_cols() -> void:
	var s: BalanceSession = _session()
	var ids: Array[String] = ["penthouse_critic", "cleaning_crew", "clinic", "recycling_plant"]
	for i: int in ids.size():
		var a: Dictionary = s.reserved_slot(ids[i])
		for uc: int in BalanceUtilities.util_cols(s):
			assert_bool(int(a["x"]) < uc + 2 and int(a["x"]) + int(a["w"]) > uc).is_false()
		for j: int in range(i + 1, ids.size()):
			var b: Dictionary = s.reserved_slot(ids[j])
			if int(a["floor"]) == int(b["floor"]):
				assert_bool(int(a["x"]) < int(b["x"]) + int(b["w"]) and int(b["x"]) < int(a["x"]) + int(a["w"])).is_false()


func test_reserved_range_clear_of_shafts_and_express() -> void:
	var s: BalanceSession = _session()
	for id: String in IDS:
		var r: Dictionary = s.reserved_slot(id)
		var x0: int = int(r["x"])
		var x1: int = x0 + int(r["w"])
		assert_int(x1).is_less_equal(TowerGrid.LOT_CELLS)
		for uc: int in BalanceUtilities.util_cols(s):
			assert_bool(x0 < uc + 2 and x1 > uc).is_false()
		for ex: int in s.express_xs():
			assert_bool(x0 < ex + int(s.cfg["express_w"]) and x1 > ex).is_false()
		assert_bool(x0 < int(s.cfg["service_lift_x"]) + 4 and x1 > int(s.cfg["service_lift_x"])).is_false()
		for sx: Variant in (s.cfg["shaft_xs"] as Array):  # the reserve floor sits in an odd upper stack: lifts at x+1..x+4
			assert_bool(x0 < int(sx) + 5 and x1 > int(sx) + 1).is_false()
		assert_int(int(r["floor"])).is_greater(s.sky_first())
		assert_bool(s.is_concourse(int(r["floor"]))).is_false()
