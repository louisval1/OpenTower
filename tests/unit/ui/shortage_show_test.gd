extends GdUnitTestSuite
## Shortage Report Show button for power and water rows. Story type: UI.


func _row(need: String) -> Dictionary:
	return {"need_id": need, "class": "office", "severity": 3, "trend": "worse",
		"amount": {"demand": 4, "capacity": 0, "unmet": 4, "unreach": 0},
		"affected": {"kind": "office", "floors": [1]}, "reach_floors": [], "fix": {}, "caused_by": ""}


func _button(n: Node) -> Button:
	if n is Button:
		return n as Button
	for c: Node in n.get_children():
		var b: Button = _button(c)
		if b != null:
			return b
	return null


func test_power_and_water_rows_have_48px_show_button() -> void:
	var hud: Hud = auto_free(Hud.new())
	for need: String in ["power", "water"]:
		var row: Control = auto_free(hud._shortage_row(_row(need), false))
		var b: Button = _button(row)
		assert_object(b).is_not_null()
		assert_float(b.custom_minimum_size.y).is_greater_equal(48.0)


func test_other_rows_have_no_show_button() -> void:
	var hud: Hud = auto_free(Hud.new())
	var row: Control = auto_free(hud._shortage_row(_row("meals"), false))
	assert_object(_button(row)).is_null()


func test_show_button_emits_utility() -> void:
	var hud: Hud = auto_free(Hud.new())
	var got: Array[String] = []
	hud.show_in_utility_view.connect(func(u: String) -> void: got.append(u))
	var row: Control = auto_free(hud._shortage_row(_row("water"), false))
	_button(row).pressed.emit()
	assert_array(got).contains_exactly(["water"])
