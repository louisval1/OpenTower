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
