extends GdUnitTestSuite
## MenuModel entries, shortcuts and save state (pure data).


func test_entry_order() -> void:
	var ids: Array = MenuModel.ENTRIES.map(func(e: Dictionary) -> StringName: return e["id"])
	assert_array(ids).contains_exactly([&"continue", &"new_tower", &"load_tower", &"options", &"how_to_play", &"quit"])


func test_continue_disabled_without_save() -> void:
	var m := MenuModel.new()
	assert_bool(m.has_save()).is_false()
	assert_bool(m.is_enabled(MenuModel.CONTINUE)).is_false()
	assert_bool(m.is_enabled(MenuModel.NEW_TOWER)).is_true()
	assert_str(String(m.entry_for_key(KEY_ENTER))).is_equal("")


func test_continue_enabled_with_save() -> void:
	var m := MenuModel.new()
	m.save = {"name": "T", "population": 5, "funds": 1000}
	assert_bool(m.is_enabled(MenuModel.CONTINUE)).is_true()
	assert_str(String(m.entry_for_key(KEY_ENTER))).is_equal("continue")


func test_shortcuts_unique_and_mapped() -> void:
	var m := MenuModel.new()
	assert_str(String(m.entry_for_key(KEY_N))).is_equal("new_tower")
	assert_str(String(m.entry_for_key(KEY_Q))).is_equal("quit")
	var seen := {}
	for e in MenuModel.ENTRIES:
		assert_bool(seen.has(e["shortcut"])).is_false()
		seen[e["shortcut"]] = true


func test_coming_soon_entries() -> void:
	var m := MenuModel.new()
	assert_bool(m.is_coming_soon(MenuModel.HOW_TO_PLAY)).is_true()
	assert_bool(m.is_coming_soon(MenuModel.OPTIONS)).is_false()
	assert_bool(m.is_coming_soon(MenuModel.NEW_TOWER)).is_false()


func test_format_money_and_tier() -> void:
	assert_str(MenuModel.format_money(24300)).is_equal("$24,300")
	assert_str(MenuModel.format_money(-5)).is_equal("-$5")
	assert_str(MenuModel.tier_numeral(2)).is_equal("II")
	assert_str(MenuModel.tier_numeral(99)).is_equal("V")


func test_save_rows() -> void:
	var m := MenuModel.new()
	assert_array(m.save_rows()).is_empty()
	m.save = {"population": 126, "funds": 24300, "in_game": "Day 3", "saved_ago": "now"}
	assert_array(m.save_rows()).has_size(4)


func test_saved_ago() -> void:
	assert_str(MenuModel.saved_ago(1000, 0)).is_equal("")
	assert_str(MenuModel.saved_ago(1000, 990)).is_equal("just now")
	assert_str(MenuModel.saved_ago(1000 + 720, 1000)).is_equal("12 min ago")
	assert_str(MenuModel.saved_ago(1000 + 7200, 1000)).is_equal("2 h ago")
	assert_str(MenuModel.saved_ago(1000 + 3 * 86400, 1000)).is_equal("3 days ago")
