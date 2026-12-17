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


func test_no_24_wide_gap_under_l2_express_column_at_zero() -> void:
	var s: BalanceSession = _session("L2")
	var widest: int = 0
	for g: Variant in (s.cfg["gaps"] as Array):
		var gx: int = int((g as Array)[0])
		var gw: int = int((g as Array)[1])
		for ex: int in s.express_xs():
			if ex >= gx and ex < gx + gw and ex - gx > 0:
				gw = ex - gx  # crude: gap shrinks to the part left of the column
			elif ex == gx:
				gx += int(s.cfg["express_w"])
				gw -= int(s.cfg["express_w"])
		widest = maxi(widest, gw)
	assert_int(widest).is_less(24)
