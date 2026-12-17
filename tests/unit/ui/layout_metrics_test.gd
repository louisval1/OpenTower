extends GdUnitTestSuite
## LayoutMetrics: cluster, card and bars are disjoint and inside the safe rect (touch spec section 6).

const SIZES: Array[Vector2] = [Vector2(1024, 768), Vector2(768, 1024), Vector2(1180, 820), Vector2(820, 1180)]


func _params(vp: Vector2, left: bool) -> Dictionary:
	var portrait := vp.y > vp.x
	return {"top_h": 56.0, "bottom_h": 124.0 if portrait else 208.0, "cluster": Vector2(380, 200),
			"card": Vector2(320, 900), "left_handed": left, "rail_w": 60.0}


func test_rects_disjoint_and_inside_safe_rect() -> void:
	for vp in SIZES:
		for left in [false, true]:
			var m := LayoutMetrics.compute(vp, LayoutMetrics.insets_from(Rect2i(), Vector2i.ZERO, false), _params(vp, left))
			var safe: Rect2 = m["safe"]
			var rects: Array[Rect2] = [m["top_bar"], m["bottom_bar"], m["cluster"], m["card"]]
			for r in rects:
				assert_bool(safe.encloses(r)).is_true()
			for i in rects.size():
				for j in range(i + 1, rects.size()):
					assert_bool(rects[i].intersects(rects[j])).is_false()


func test_fallback_insets_are_16_and_24() -> void:
	var ins := LayoutMetrics.insets_from(Rect2i(), Vector2i(1024, 768), true)
	assert_float(ins["left"]).is_equal(16.0)
	assert_float(ins["bottom"]).is_equal(24.0)


func test_real_insets_win_when_larger_and_trusted() -> void:
	var ins := LayoutMetrics.insets_from(Rect2i(40, 30, 944, 700), Vector2i(1024, 768), true)
	assert_float(ins["left"]).is_equal(40.0)
	assert_float(ins["right"]).is_equal(40.0)
	assert_float(ins["bottom"]).is_equal(38.0)
	var untrusted := LayoutMetrics.insets_from(Rect2i(40, 30, 944, 700), Vector2i(1024, 768), false)
	assert_float(untrusted["left"]).is_equal(16.0)


func test_card_clamped_above_cluster() -> void:
	var m := LayoutMetrics.compute(Vector2(1180, 820), LayoutMetrics.insets_from(Rect2i(), Vector2i.ZERO, false),
			_params(Vector2(1180, 820), false))
	assert_float((m["card"] as Rect2).end.y).is_less_equal((m["cluster"] as Rect2).position.y)


func test_stretch_scale_and_min_touch_size() -> void:
	assert_float(LayoutMetrics.stretch_scale(Vector2(1080, 2340), Vector2(1280, 720))).is_equal_approx(0.84375, 0.001)
	assert_float(LayoutMetrics.stretch_scale(Vector2.ZERO, Vector2(1280, 720))).is_equal(1.0)
	assert_float(LayoutMetrics.min_touch_size(0.5)).is_equal_approx(96.0, 0.001)
	assert_float(LayoutMetrics.min_touch_size(2.0)).is_equal_approx(24.0, 0.001)
	for sc in [0.3, 0.84, 1.0, 1.7, 3.0]:
		assert_float(LayoutMetrics.min_touch_size(sc) * sc).is_greater_equal(47.99)


func test_bar_offsets_follow_insets() -> void:
	var off := LayoutMetrics.bar_offsets({"left": 16.0, "top": 16.0, "right": 40.0, "bottom": 24.0})
	assert_float(off["left"]).is_equal(16.0)
	assert_float(off["right"]).is_equal(-40.0)


func test_web_auto_factor_ignores_dpr_double_count() -> void:
	# iPad landscape 1194 CSS px at dpr 2: physical 2388 -> virtual width 1194 -> 1280/1194.
	assert_float(LayoutMetrics.web_auto_factor(Vector2(2388, 1668), 2.0)).is_equal_approx(1280.0 / 1194.0, 0.001)
	# Same CSS size at dpr 1 gives the same factor (independent of dpr).
	assert_float(LayoutMetrics.web_auto_factor(Vector2(1194, 834), 1.0)).is_equal_approx(1280.0 / 1194.0, 0.001)
	# Wide desktop clamps to 1280 wide -> 1.0; narrow portrait clamps to 960 -> 4/3.
	assert_float(LayoutMetrics.web_auto_factor(Vector2(3840, 2160), 1.0)).is_equal_approx(1.0, 0.001)
	assert_float(LayoutMetrics.web_auto_factor(Vector2(820, 1180), 1.0)).is_equal_approx(1280.0 / 960.0, 0.001)
	# Unknown input.
	assert_float(LayoutMetrics.web_auto_factor(Vector2.ZERO, 2.0)).is_equal(1.0)
	assert_float(LayoutMetrics.web_auto_factor(Vector2(800, 600), 0.0)).is_equal(1.0)


func test_target_px_for_scales_by_dpr_and_floors_at_one() -> void:
	assert_float(LayoutMetrics.target_px_for(48.0, 2.0)).is_equal(96.0)
	assert_float(LayoutMetrics.target_px_for(48.0, 1.0)).is_equal(48.0)
	assert_float(LayoutMetrics.target_px_for(48.0, 0.5)).is_equal(48.0)
	assert_float(LayoutMetrics.target_px_for(48.0, 0.0)).is_equal(48.0)


func test_cluster_and_card_clear_ruler_and_minimap() -> void:
	for vp in [Vector2(1180, 820), Vector2(1194, 834), Vector2(820, 1180), Vector2(412, 839)]:
		var top_bottom := 16.0 + 56.0
		var rt := LayoutMetrics.ruler_top(top_bottom)
		var ruler := FloorRuler.layout_rect(vp, rt, 160.0, 8.0)
		var mini := Rect2(Vector2(vp.x - 8.0 - 150.0, vp.y - 24.0 - 120.0 - 8.0 - 110.0), Vector2(150, 110))
		var p := _params(vp, false)
		p["cluster"] = Vector2(minf(380.0, vp.x - 120.0), 200.0)
		p["reserved"] = [ruler, mini]
		var m := LayoutMetrics.compute(vp, LayoutMetrics.insets_from(Rect2i(), Vector2i.ZERO, false), p)
		var tb: Rect2 = m["top_bar"]
		assert_float(ruler.position.y).is_greater_equal(tb.end.y)
		for r in [m["cluster"], m["card"]]:
			assert_bool((r as Rect2).intersects(ruler)).is_false()
			assert_bool((r as Rect2).intersects(mini)).is_false()


const TABLETS: Array[Vector2] = [Vector2(1024, 768), Vector2(1180, 820), Vector2(1194, 834),
		Vector2(820, 1180), Vector2(768, 1024)]


func test_tablet_hud_rects_do_not_overlap() -> void:
	for vp in TABLETS:
		var portrait := vp.y > vp.x
		var ins := LayoutMetrics.insets_from(Rect2i(), Vector2i.ZERO, false)
		var bottom_h := 124.0 if portrait else 208.0
		var top_h := 56.0
		var p := {"top_h": top_h, "bottom_h": bottom_h, "cluster": Vector2(380, 200), "rail_w": 60.0,
				"card": Vector2(320, 900)}
		var bar_top := vp.y - float(ins["bottom"]) - bottom_h
		var top_bottom := float(ins["top"]) + top_h
		var ruler := FloorRuler.layout_rect(vp, LayoutMetrics.ruler_top(top_bottom), vp.y - (bar_top - 8.0 - Minimap.control_size(false).y) + 8.0, 8.0)
		var msize := Minimap.control_size(false)
		var mini := Minimap.dock_rect(vp, msize, bar_top, 8.0)
		p["reserved"] = [ruler, mini]
		var m := LayoutMetrics.compute(vp, ins, p)
		var rail := Rect2(8.0, LayoutMetrics.rail_top(top_bottom), 60.0, 300.0)
		var att := LayoutMetrics.attention_rect(vp, ins, top_bottom, 60.0, [ruler, mini, m["cluster"]])
		var sheet := FacilityInspector.layout_mode(vp, true) == FacilityInspector.Mode.SHEET
		var reserve := bottom_h + (200.0 + 8.0 if sheet else msize.y + 8.0 + 200.0 + 8.0)
		var insp := FacilityInspector.panel_rect(vp, ins, top_bottom, reserve, 4000.0, true, 68.0,
				vp.x - ruler.position.x - float(ins["right"]) + LayoutMetrics.GAP)
		var named := {"top": m["top_bar"], "bottom": m["bottom_bar"], "rail": rail, "attention": att["rect"],
				"ruler": ruler, "minimap": mini, "cluster": m["cluster"], "inspector": insp}
		var keys: Array = named.keys()
		for i in keys.size():
			for j in range(i + 1, keys.size()):
				var a: Rect2 = named[keys[i]]
				var b: Rect2 = named[keys[j]]
				# The inspector card sits left of the ruler by design only when it is not the right-edge dock.
				assert_bool(a.intersects(b)).override_failure_message(
						"%s overlaps %s at %s" % [keys[i], keys[j], vp]).is_false()
		assert_float((att["rect"] as Rect2).size.x).is_greater_equal(48.0)


func test_run_handle_clamped_left_of_limit() -> void:
	var c := RunHandles.center_for(Vector2(390, 100), RunHandles.Handle.RIGHT, 400.0)
	assert_float(c.x + RunHandles.HANDLE_PX * 0.5).is_less_equal(400.0)
	assert_float(RunHandles.center_for(Vector2(100, 100), RunHandles.Handle.RIGHT, 400.0).x).is_equal(124.0)
	assert_int(RunHandles.hit_test(c, Vector2(300, 100), Vector2(390, 100), 400.0)).is_equal(RunHandles.Handle.RIGHT)
