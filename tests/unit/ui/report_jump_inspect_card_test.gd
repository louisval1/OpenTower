extends GdUnitTestSuite
## QA-PLAYTEST4: complaint jump closes the tower report; unrated inspect card has no empty paper cards.

var _hud: Hud


func before_test() -> void:
	var catalog := FacilityCatalog.load_from_file("res://assets/data/facilities.json")
	var model := TowerModel.new(catalog)
	_hud = Hud.new()
	add_child(_hud)
	_hud.setup(model, catalog)
	_hud.bind_simulation(Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"), PrestigeConfig.load_from_file()))


func after_test() -> void:
	_hud.queue_free()


func test_complaint_link_closes_report() -> void:
	_hud.set_tower_report(true)
	assert_bool(_hud.is_tower_report_open()).is_true()
	_hud._on_report_meta("cx:99999")
	assert_bool(_hud.is_tower_report_open()).is_false()


func test_card_hides_empty_paper_sections() -> void:
	var card := InspectCard.new()
	add_child(card)
	var vm := InspectCard.view_model({"occupied": true, "grade": "grey", "happiness": -1}, {"location": "", "rows": []})
	card.show_info(vm)
	assert_bool(card._people_box.get_parent().visible).is_false()
	assert_bool(card._complaints_head.get_parent().get_parent().visible).is_false()
	card.queue_free()


func test_identical_report_refresh_does_not_reassign_label_text() -> void:
	_hud.set_tower_report(true)
	_hud._refresh_sim()
	var before: int = _hud._report_text_assigns
	assert_int(before).is_greater(0)
	_hud._refresh_sim()
	_hud._refresh_sim()
	assert_int(_hud._report_text_assigns).is_equal(before)
	# The link handler still fires after the no-op refreshes.
	var got: Array[StringName] = []
	_hud.tower_report_tab.connect(func(id: StringName) -> void: got.append(id))
	_hud._on_report_meta("tab:population")
	assert_int(got.size()).is_equal(1)
	assert_str(String(got[0])).is_equal("population")


func test_set_touch_mode_unchanged_is_noop() -> void:
	_hud.set_touch_mode(true)
	_hud._cluster.visible = false  # sentinel: a real re-apply would set it back to true
	_hud.set_touch_mode(true)
	assert_bool(_hud._cluster.visible).is_false()
	_hud.set_touch_mode(false)
	assert_bool(_hud._cluster.visible).is_false()
	_hud.set_touch_mode(true)
	assert_bool(_hud._cluster.visible).is_true()
