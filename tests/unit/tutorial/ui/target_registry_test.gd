extends GdUnitTestSuite
## TutorialTargetRegistry: id resolution is null-safe (tutorial-ux-spec section 13 G).


func test_unknown_id_resolves_to_null_and_is_not_visible() -> void:
	var r := TutorialTargetRegistry.new()
	assert_object(r.get_target(&"hud.nope")).is_null()
	assert_bool(r.is_target_visible(&"hud.nope")).is_false()
	assert_bool(r.get_target_rect(&"hud.nope").has_area()).is_false()
	assert_array(r.get_reveal_path(&"hud.nope")).is_empty()
	assert_str(String(r.resolve_visible(&"hud.nope"))).is_empty()


func test_registered_visible_control_resolves() -> void:
	var r := TutorialTargetRegistry.new()
	var c := Control.new()
	c.size = Vector2(40, 20)
	add_child(c)
	auto_free(c)
	r.register(&"hud.top.funds", c)
	assert_object(r.get_target(&"hud.top.funds")).is_same(c)
	assert_bool(r.is_target_visible(&"hud.top.funds")).is_true()
	assert_vector(r.get_target_rect(&"hud.top.funds").size).is_equal(Vector2(40, 20))


func test_freed_control_is_dropped_safely() -> void:
	var r := TutorialTargetRegistry.new()
	var c := Control.new()
	r.register(&"hud.x", c)
	c.free()
	assert_object(r.get_target(&"hud.x")).is_null()
	assert_bool(r.is_target_visible(&"hud.x")).is_false()


func test_resolver_is_used_when_not_registered() -> void:
	var r := TutorialTargetRegistry.new()
	var c := Control.new()
	c.size = Vector2(10, 10)
	add_child(c)
	auto_free(c)
	r.set_resolver(func(id: StringName) -> Control: return c if id == &"hud.dock.left" else null)
	assert_object(r.get_target(&"hud.dock.left")).is_same(c)
	assert_object(r.get_target(&"hud.dock.right")).is_null()


func test_hidden_target_falls_back_to_visible_opener() -> void:
	var r := TutorialTargetRegistry.new()
	var tab := Control.new()
	tab.size = Vector2(10, 10)
	var item := Control.new()
	item.size = Vector2(10, 10)
	item.visible = false
	add_child(tab)
	add_child(item)
	auto_free(tab)
	auto_free(item)
	r.register(&"hud.build.tab.work", tab)
	r.register(&"hud.build.item.office", item)
	r.set_reveal_path(&"hud.build.item.office", [&"hud.build.tab.work"])
	assert_str(String(r.resolve_visible(&"hud.build.item.office"))).is_equal("hud.build.tab.work")
	item.visible = true
	assert_str(String(r.resolve_visible(&"hud.build.item.office"))).is_equal("hud.build.item.office")


func test_empty_id_resolves_to_empty() -> void:
	assert_str(String(TutorialTargetRegistry.new().resolve_visible(&""))).is_empty()
