extends GdUnitTestSuite
## TutorialConfig.text resolves `<key>.touch` in touch mode and falls back to the base key.


func _cfg(touch: bool) -> TutorialConfig:
	var c := TutorialConfig.from_dict({"copy": {"a": "click", "a.touch": "tap", "b": "plain"}})
	c.touch_mode = touch
	return c


func test_mouse_mode_uses_base_key() -> void:
	assert_str(_cfg(false).text("a")).is_equal("click")


func test_touch_mode_prefers_touch_key() -> void:
	assert_str(_cfg(true).text("a")).is_equal("tap")


func test_touch_mode_falls_back_without_touch_key() -> void:
	assert_str(_cfg(true).text("b")).is_equal("plain")


func test_missing_key_still_returns_key_in_touch_mode() -> void:
	assert_str(_cfg(true).text("zzz")).is_equal("zzz")


func test_mode_switch_reresolves() -> void:
	var c := _cfg(false)
	assert_str(c.text("a")).is_equal("click")
	c.touch_mode = true
	assert_str(c.text("a")).is_equal("tap")


func test_every_touch_key_in_data_has_base_key() -> void:
	var c := TutorialConfig.load_from_file()
	var n := 0
	for k: String in c.copy:
		if k.ends_with(".touch"):
			n += 1
			assert_bool(c.copy.has(k.trim_suffix(".touch"))).override_failure_message("no base for " + k).is_true()
	assert_int(n).is_greater(0)


func test_layer_rerenders_on_mode_change_mid_step() -> void:
	var cfg := TutorialConfig.load_from_file()
	var ctrl := TutorialController.new(cfg, TutorialProbe.new(), TutorialCapabilities.fixed([], []))
	var layer := (load("res://src/tutorial/ui/tutorial_layer.tscn") as PackedScene).instantiate() as TutorialLayer
	add_child(layer)
	auto_free(layer)
	layer.bind(ctrl, cfg, TutorialTargetRegistry.new())
	ctrl.start()
	assert_str(layer.shown_step()).is_not_empty()
	layer.set_touch_mode(true)
	assert_bool(cfg.touch_mode).is_true()
	layer.set_touch_mode(false)
	assert_bool(cfg.touch_mode).is_false()
