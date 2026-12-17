extends GdUnitTestSuite
## HudFormat M4 finance report and hotel line helpers. Story type: Logic (BLOCKING).


func _ledger(q: int, rent: int, upkeep: int, spent: int = 0, refunded: int = 0) -> Ledger:
	var l := Ledger.new()
	l.quarter = q
	l.rent = rent
	l.upkeep = upkeep
	l.construction_spent = spent
	l.construction_refunded = refunded
	l.closing_funds = 5000
	return l


func test_money_short() -> void:
	assert_str(HudFormat.money_short(0)).is_equal("$0")
	assert_str(HudFormat.money_short(500)).is_equal("$500")
	assert_str(HudFormat.money_short(12000)).is_equal("$12k")
	assert_str(HudFormat.money_short(1500)).is_equal("$1.5k")
	assert_str(HudFormat.money_short(-2500000)).is_equal("-$2.5M")


func test_nice_axis_includes_zero_and_round_steps() -> void:
	var a: Dictionary = HudFormat.nice_axis(-88000, 260000)
	assert_int(int(a["lo"]) % int(a["step"])).is_equal(0)
	assert_bool(int(a["lo"]) <= -88000 and int(a["hi"]) >= 260000).is_true()
	assert_int(int(a["step"])).is_equal(100000)
	var z: Dictionary = HudFormat.nice_axis(0, 0)
	assert_int(int(z["hi"])).is_greater(0)


func test_finance_window_keeps_last_n() -> void:
	var arr: Array = []
	for i in range(15):
		arr.append(_ledger(i, 1, 0))
	var w: Array = HudFormat.finance_window(arr, 12)
	assert_int(w.size()).is_equal(12)
	assert_int((w[0] as Ledger).quarter).is_equal(3)
	assert_int(HudFormat.finance_window(arr.slice(0, 2), 12).size()).is_equal(2)


func test_finance_lines_ff1_example() -> void:
	var l := _ledger(2, 195000, 38000, 310000)
	l.hotel_stays = 41000
	l.snack_sales = 24000
	var lines := HudFormat.finance_lines(l)
	assert_bool("Rent  +$195,000" in lines).is_true()
	assert_bool("Upkeep  -$38,000" in lines).is_true()
	assert_bool("Construction spent  -$310,000" in lines).is_true()
	assert_bool("Net  -$88,000" in lines).is_true()
	assert_bool("Closing funds  $5,000" in lines).is_true()


func test_trend_and_heading() -> void:
	var ls: Array = [_ledger(0, 1000, 0), _ledger(1, 2000, 0), _ledger(2, 2010, 0)]
	assert_int(HudFormat.finance_trend(ls, 0, 0.02)).is_equal(0)
	assert_int(HudFormat.finance_trend(ls, 1, 0.02)).is_equal(1)
	assert_int(HudFormat.finance_trend(ls, 2, 0.02)).is_equal(0)
	assert_str(HudFormat.trend_text(-1)).is_equal("v Down")
	assert_str(HudFormat.finance_heading(ls, 1, 0.02)).is_equal("Q2 net +$2,000   ^ Up (vs Q1)")
	assert_str(HudFormat.finance_heading([], -1, 0.02)).is_equal("No closed quarters yet")


func test_to_date_and_hotel_line() -> void:
	var l := _ledger(0, 300, 100)
	assert_str(HudFormat.to_date_line(3, l)).is_equal("Q4 to date: income $300, costs $100, net +$200")
	assert_str(HudFormat.hotel_line(1, 0, 2)).is_equal("Hotel: 1 guest, 0 dirty rooms, 2 unreachable")
