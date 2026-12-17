extends GdUnitTestSuite
## Pure throttle helpers of GlowLayer and PeopleView. Story type: Logic (BLOCKING).

func test_glow_pass_due() -> void:
	assert_bool(GlowLayer.pass_due(10.2, 10.0, 1.0)).is_false()
	assert_bool(GlowLayer.pass_due(10.0, 10.0, 1.0)).is_false()
	assert_bool(GlowLayer.pass_due(11.0, 10.0, 1.0)).is_true()
	assert_bool(GlowLayer.pass_due(5.0, 10.0, 1.0)).is_true()  # clock moved back


func test_people_redraw_due() -> void:
	assert_bool(PeopleView.redraw_due(1020, 1000, 33)).is_false()
	assert_bool(PeopleView.redraw_due(1033, 1000, 33)).is_true()
	assert_bool(PeopleView.redraw_due(10, 1000, 33)).is_true()  # counter wrapped
