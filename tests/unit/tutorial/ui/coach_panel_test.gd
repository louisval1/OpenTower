extends GdUnitTestSuite
## TutorialCoachPanel: sizing, placement and content (tutorial-ux-spec sections 3, 11, 12).


func test_panel_size_per_resolution() -> void:
	assert_vector(TutorialCoachPanel.panel_size(Vector2(1920, 1080))).is_equal(Vector2(440, 220))
	assert_float(TutorialCoachPanel.panel_size(Vector2(1280, 720)).x).is_equal(360.0)
	var small: Vector2 = TutorialCoachPanel.panel_size(Vector2(1024, 600))
	assert_float(small.x).is_equal(1024.0)
	assert_float(small.y).is_equal(96.0)


func test_panel_width_grows_with_text_scale_up_to_cap() -> void:
	assert_float(TutorialCoachPanel.panel_size(Vector2(1920, 1080), 1.25).x).is_equal(550.0)
	assert_float(TutorialCoachPanel.panel_size(Vector2(1920, 1080), 2.0).x).is_equal(560.0)


func test_default_spot_is_bottom_left() -> void:
	var r: Rect2 = TutorialCoachPanel.choose_rect(Vector2(1920, 1080), Vector2(440, 220), Rect2())
	assert_vector(r.position).is_equal(Vector2(16, 1080 - 220 - 16))


func test_relocates_when_target_is_in_left_dock() -> void:
	var target := Rect2(20, 900, 200, 80)
	var r: Rect2 = TutorialCoachPanel.choose_rect(Vector2(1920, 1080), Vector2(440, 220), target)
	assert_bool(r.intersects(target)).is_false()
	assert_float(r.position.x).is_equal(1920.0 - 440.0 - 16.0)
	assert_float(r.position.y).is_equal(72.0)


func test_never_overlaps_target_for_candidates_that_fit() -> void:
	var vp := Vector2(1920, 1080)
	for target: Rect2 in [Rect2(700, 1000, 120, 60), Rect2(1500, 100, 200, 100), Rect2(30, 100, 100, 60)]:
		var r: Rect2 = TutorialCoachPanel.choose_rect(vp, Vector2(440, 220), target)
		assert_bool(r.intersects(target)).is_false()


func test_bottom_inset_lifts_the_default_spot() -> void:
	var r: Rect2 = TutorialCoachPanel.choose_rect(Vector2(1920, 1080), Vector2(440, 220), Rect2(), 100.0)
	assert_float(r.end.y).is_equal(1080.0 - 16.0 - 100.0)


func test_compact_viewport_docks_full_width_at_top() -> void:
	var r: Rect2 = TutorialCoachPanel.choose_rect(Vector2(1024, 600), Vector2(1024, 96), Rect2(10, 10, 10, 10))
	assert_float(r.size.x).is_equal(1024.0)
	assert_float(r.position.x).is_equal(0.0)


func _panel() -> TutorialCoachPanel:
	var p := TutorialCoachPanel.new()
	add_child(p)
	auto_free(p)
	p.set_labels({"step_counter": "STEP {n} OF {total}", "region": "Guide, step {n} of {total}",
			"waiting": "Waiting for you...", "done": "Done", "next": "Next"})
	p.apply_layout(Vector2(1920, 1080), 1.0)
	return p


func test_live_state_disables_next_and_names_the_region() -> void:
	var p := _panel()
	p.show_content(3, 9, "Build", "Body", "Do it", "", TutorialCoachPanel.Mode.LIVE, [1, 1, 2, 0])
	assert_str(p.accessibility_name).is_equal("Guide, step 3 of 9")
	assert_bool((p.find_children("*", "Button", true, false).filter(
			func(b: Node) -> bool: return (b as Button).text == "Waiting for you...")).is_empty()).is_false()


func test_hide_collapses_to_tab_and_emits() -> void:
	var p := _panel()
	var seen: Array[bool] = []
	p.collapsed_changed.connect(func(h: bool) -> void: seen.append(h))
	p.show_content(1, 2, "T", "B", "A", "", TutorialCoachPanel.Mode.LIVE, [2, 0])
	p.set_hidden(true)
	p.set_hidden(true)
	assert_bool(p.is_collapsed).is_true()
	assert_vector(p.custom_minimum_size).is_equal(Vector2(56, 56))
	p.set_hidden(false)
	assert_array(seen).contains_exactly([true, false])


# --- choose_rect_avoiding: region-aware placement (pure rect math) ---

const VP_720 := Vector2(1280, 720)
const BAR_720 := Rect2(8, 512, 1264, 200)  ## Build bar at 1280x720, as captured in the HUD.


func test_avoiding_rests_above_the_build_bar() -> void:
	var size := Vector2(360, 240)
	var r: Rect2 = TutorialCoachPanel.choose_rect_avoiding(VP_720, size, Rect2(), [BAR_720], 60.0)
	assert_bool(r.intersects(BAR_720)).is_false()
	assert_float(r.end.y).is_equal(BAR_720.position.y - TutorialCoachPanel.MARGIN)
	assert_float(r.position.x).is_equal(TutorialCoachPanel.MARGIN)


func test_avoiding_without_blocked_uses_bottom_left() -> void:
	var r: Rect2 = TutorialCoachPanel.choose_rect_avoiding(VP_720, Vector2(360, 240), Rect2(), [], 60.0)
	assert_vector(r.position).is_equal(Vector2(16, 720 - 240 - 16))


func test_avoiding_moves_right_when_target_is_in_left_spot() -> void:
	var size := Vector2(360, 240)
	var target := Rect2(40, 300, 100, 60)
	var r: Rect2 = TutorialCoachPanel.choose_rect_avoiding(VP_720, size, target, [BAR_720], 60.0)
	assert_bool(r.intersects(target)).is_false()
	assert_bool(r.intersects(BAR_720)).is_false()
	assert_float(r.position.x).is_equal(1280.0 - 360.0 - 16.0)


func test_avoiding_skips_a_blocked_minimap_on_the_right() -> void:
	var size := Vector2(360, 240)
	var target := Rect2(40, 300, 100, 60)
	var minimap := Rect2(900, 250, 360, 250)
	var r: Rect2 = TutorialCoachPanel.choose_rect_avoiding(VP_720, size, target, [BAR_720, minimap], 60.0)
	for b: Rect2 in [BAR_720, minimap, target]:
		assert_bool(r.intersects(b)).is_false()


func test_avoiding_never_covers_target_inside_the_build_bar() -> void:
	var tab := Rect2(30, 520, 90, 40)
	var r: Rect2 = TutorialCoachPanel.choose_rect_avoiding(VP_720, Vector2(360, 240), tab, [BAR_720], 60.0)
	assert_bool(r.intersects(tab.grow(8.0))).is_false()
	assert_bool(r.intersects(BAR_720)).is_false()


func test_avoiding_falls_back_to_least_overlap() -> void:
	var everything := Rect2(0, 60, 1280, 660)
	var r: Rect2 = TutorialCoachPanel.choose_rect_avoiding(VP_720, Vector2(360, 240), Rect2(), [everything], 60.0)
	assert_bool(r.size == Vector2(360, 240)).is_true()
	assert_bool(everything.encloses(r)).is_true()


func test_avoiding_compact_viewport_uses_top_strip() -> void:
	var r: Rect2 = TutorialCoachPanel.choose_rect_avoiding(Vector2(1024, 600), Vector2(1024, 96), Rect2(), [Rect2(0, 420, 1024, 180)], 56.0)
	assert_vector(r.position).is_equal(Vector2(0, 56))
	assert_float(r.size.x).is_equal(1024.0)
