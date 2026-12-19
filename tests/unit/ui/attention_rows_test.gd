extends GdUnitTestSuite
## Attention dock rows: severity ordering, jewel tag colour and shape, 48 px buttons, dock rim tokens, folding intact.
## Story type: UI (BLOCKING). Audit item 5 (production/polish/audit-ui.md).


func _ui() -> Array:
	var w: Dictionary = FireTestKit.world(12)
	var sim: Simulation = w["sim"]
	var ui: EventsUi = auto_free(EventsUi.new())
	add_child(ui)
	ui.setup(sim, ThemeBuilder.build_hud(), null)
	ui.set_dock_rect(Rect2(76.0, 68.0, 320.0, LayoutMetrics.ATTENTION_H), false)
	return [ui, sim]


func _row(sev: int, key: String) -> Dictionary:
	return {"key": key, "severity": sev}


func test_ordered_puts_urgent_first_and_is_stable() -> void:
	var rows: Array[Dictionary] = [_row(1, "a"), _row(3, "b"), _row(2, "c"), _row(3, "d"), _row(1, "e")]
	var keys: Array = EventsUi.ordered(rows).map(func(r: Dictionary) -> String: return r["key"])
	assert_array(keys).is_equal(["b", "d", "c", "a", "e"])


func test_rows_are_listed_most_severe_first() -> void:
	var built := _ui()
	var ui: EventsUi = built[0]
	var sim: Simulation = built[1]
	var now: int = int(sim.clock.time_minutes())
	sim.problem_feed.push("k:info", "note", ProblemFeed.INFO, "info row", now)
	sim.problem_feed.push("k:warn", "note", ProblemFeed.WARNING, "warn row", now)
	sim.problem_feed.push("k:urg", "note", ProblemFeed.URGENT, "urgent row", now)
	ui.refresh_feed()
	await get_tree().process_frame
	var tags: Array = []
	for r: Node in ui._rows.get_children():
		if not r.is_queued_for_deletion():
			tags.append((r.find_child("Tag", true, false) as Label).text)
	assert_int(tags.size()).is_equal(3)
	assert_str(tags[0]).contains("URGENT")
	assert_str(tags[1]).contains("WARNING")
	assert_str(tags[2]).contains("INFO")


func test_tag_has_shaped_jewel_and_severity_colour() -> void:
	var built := _ui()
	var ui: EventsUi = built[0]
	var sim: Simulation = built[1]
	sim.problem_feed.push("k:urg", "note", ProblemFeed.URGENT, "urgent row", 0)
	ui.refresh_feed()
	await get_tree().process_frame
	var tag := ui._rows.get_child(ui._rows.get_child_count() - 1).find_child("Tag", true, false) as Label
	assert_str(tag.text).contains(HudFormat.JEWEL_NO)
	assert_that(tag.get_theme_color("font_color")).is_equal(ThemeTokens.SEVERITY_URGENT)


func test_severity_colours_readable_on_row_plate() -> void:
	for sev in [1, 2, 3]:
		assert_float(ThemeTokens.contrast(ThemeTokens.severity_color(sev), ThemeTokens.CHARCOAL_LO)).is_greater_equal(3.0)
	assert_float(ThemeTokens.contrast(ThemeTokens.TEXT_ON_CHARCOAL, ThemeTokens.CHARCOAL_LO)).is_greater_equal(ThemeTokens.MIN_TEXT_CONTRAST)


func test_row_text_has_no_ascii_tag_and_buttons_are_48() -> void:
	var built := _ui()
	var ui: EventsUi = built[0]
	var sim: Simulation = built[1]
	sim.problem_feed.push("k:warn", "note", ProblemFeed.WARNING, "warn row", 0, {"floor": 2, "x": 3.0})
	ui.refresh_feed()
	await get_tree().process_frame
	var plate: Node = ui._rows.get_child(ui._rows.get_child_count() - 1)
	var line: Label = plate.get_meta("feed_label")
	assert_str(line.text).not_contains("WARNING")
	var buttons: Array[Node] = plate.find_children("*", "Button", true, false)
	assert_int(buttons.size()).is_greater_equal(2)
	for b: Node in buttons:
		assert_float((b as Button).custom_minimum_size.y).is_greater_equal(LayoutMetrics.TOUCH_TARGET_PX)


func test_dock_uses_shared_elevation_tokens() -> void:
	var ui: EventsUi = _ui()[0]
	assert_str(str(ui._dock.theme_type_variation)).is_equal(str(ThemeBuilder.HUD_DOCK))
	var box := ui._dock.get_theme_stylebox("panel") as StyleBoxFlat
	assert_int(box.border_width_top).is_equal(ThemeTokens.ELEVATION_RIM_W)
	assert_int(box.shadow_size).is_equal(ThemeTokens.ELEVATION_SHADOW)
	var win := ThemeBuilder.build_hud().get_stylebox("panel", ThemeBuilder.HUD_WINDOW) as StyleBoxFlat
	assert_int(box.border_width_top).is_equal(win.border_width_top)
	assert_int(box.shadow_size).is_equal(win.shadow_size)
	assert_that(box.border_color).is_equal(win.border_color)
	assert_object(ui._dock.find_child("Sheen", true, false)).is_not_null()


func test_fold_still_toggles() -> void:
	var ui: EventsUi = _ui()[0]
	assert_bool(ui.is_user_collapsed()).is_true()
	ui.set_user_collapsed(false)
	assert_bool(ui._dock.visible).is_true()
	ui._fold_btn.pressed.emit()
	assert_bool(ui._dock.visible).is_false()


func test_countdown_refresh_updates_text_in_place() -> void:
	var built := _ui()
	var ui: EventsUi = built[0]
	var sim: Simulation = built[1]
	var now: int = int(sim.clock.time_minutes())
	sim.problem_feed.push("k:cd", "note", ProblemFeed.URGENT, "cd row", now, {}, {}, now + 30)
	ui.refresh_feed()
	await get_tree().process_frame
	var plate: Node = ui._rows.get_child(ui._rows.get_child_count() - 1)
	assert_str((plate.get_meta("feed_label") as Label).text).contains("in 30m")
	ui.refresh_countdowns()
	assert_str((plate.get_meta("feed_label") as Label).text).contains("in 30m")
