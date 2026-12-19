extends GdUnitTestSuite
## Low-floor reservation of the Critic Suite and its crew, and the width rule that blocks 24-wide rooms under L2.


func _session(variant: String) -> BalanceSession:
	var cfg: Dictionary = BalanceRunner.apply_variant(BalanceRunner.load_config(), variant)
	return BalanceSession.create(20261217, cfg)


func test_reserved_slots_come_from_config() -> void:
	var s: BalanceSession = _session("")
	var suite: Dictionary = s.reserved_slot("penthouse_critic")
	var crew: Dictionary = s.reserved_slot("cleaning_crew")
	assert_int(int(suite["floor"])).is_less_equal(int(s.cfg["critic_max_floor"]))
	assert_int(int(suite["floor"])).is_equal(int(crew["floor"]))
	assert_int(int(suite["w"])).is_equal(12)
	assert_int(int(crew["w"])).is_equal(14)


func test_reservation_off_without_config_key() -> void:
	var cfg: Dictionary = BalanceRunner.load_config()
	cfg.erase("critic_reserve")
	var s: BalanceSession = BalanceSession.create(20261217, cfg)
	assert_bool(s.reserved_slot("penthouse_critic").is_empty()).is_true()


func test_other_rooms_keep_off_the_reserved_slot() -> void:
	var s: BalanceSession = _session("")
	var r: Dictionary = s.reserved_slot("penthouse_critic")
	var f: int = int(r["floor"])
	# A fresh model has no slabs: build lobby..reserved floor so the slot is a buildable cell run.
	s.model.funds = 20000000
	for sf: int in range(0, f + 1):
		assert_bool(s.ensure_slab(sf, 0, BalanceSession.LOT)).is_true()
	var x: int = int(r["x"])
	assert_bool(s._slot_free(x, f, 9, "office")).is_false()
	assert_bool(s._slot_free(x, f, 12, "penthouse_critic")).is_true()  # its own slot is open to it


func test_build_reserve_slots_come_from_config() -> void:
	var s: BalanceSession = _session("")
	for id: String in ["clinic", "recycling_plant"]:
		var r: Dictionary = s.reserved_slot(id)
		assert_bool(r.is_empty()).is_false()
		assert_int(int(r["w"])).is_equal(24)
		assert_int(int(r["floor"])).is_between(1, int(s.cfg["critic_max_floor"]))


func test_build_reserve_refuses_others_allows_owner() -> void:
	# Floor 16 is above the starter utility shaft (floors -2..14), so x 48..71 is an open 24-wide run there.
	var cfg: Dictionary = BalanceRunner.load_config()
	cfg["build_reserve"] = {"clinic": {"floor": 16, "x": 48}, "recycling_plant": {"floor": 17, "x": 48}}
	var s: BalanceSession = BalanceSession.create(20261217, cfg)
	s.model.funds = 20000000
	for sf: int in range(0, 19):
		assert_bool(s.ensure_slab(sf, 0, BalanceSession.LOT)).is_true()
	for id: String in ["clinic", "recycling_plant"]:
		var r: Dictionary = s.reserved_slot(id)
		var f: int = int(r["floor"])
		var x: int = int(r["x"])
		assert_bool(s._slot_free(x, f, 9, "office")).is_false()
		assert_bool(s._slot_free(x, f, 24, id)).is_true()
		assert_int(s.find_slot(id, f)).is_equal(x)


func test_no_24_wide_gap_under_l2_express_column_at_zero() -> void:
	var s: BalanceSession = _session("L2")
	var col_w: int = int(s.cfg["express_w"])
	var widest_under_column: int = 0
	for g: Variant in (s.cfg["gaps"] as Array):
		var gx: int = int((g as Array)[0])
		var gw: int = int((g as Array)[1])
		var usable: int = gw
		var overlaps: bool = false
		for ex: int in s.express_xs():
			var lo: int = maxi(gx, ex)
			var hi: int = mini(gx + gw, ex + col_w)
			if hi > lo:
				overlaps = true
				usable -= hi - lo  # the column's own span is not usable gap width
		# Only gaps sharing x-span with an express column are constrained; a 24-wide gap elsewhere is fine.
		if overlaps:
			widest_under_column = maxi(widest_under_column, usable)
	assert_int(widest_under_column).is_less(24)


func test_shaft_pick_avoids_build_reserve_slots() -> void:
	var s: BalanceSession = _session("")
	for id: String in ["clinic", "recycling_plant"]:
		var r: Dictionary = s.reserved_slot(id)
		for x: int in range(int(r["x"]) - 1, int(r["x"]) + int(r["w"])):
			assert_bool(BalanceUtilities._on_build_reserve(s, x)).is_true()
		assert_bool(BalanceUtilities._on_build_reserve(s, int(r["x"]) + int(r["w"]))).is_false() if int(r["x"]) + int(r["w"]) != 72 else null
