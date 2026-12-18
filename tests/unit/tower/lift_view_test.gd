extends GdUnitTestSuite
## LiftView placement maths (car rect, door fraction, segment rect).


func test_car_rect_climbs_with_floor_pos() -> void:
	var a := LiftView.car_rect(10, 4, 1.0)
	var b := LiftView.car_rect(10, 4, 1.5)
	assert_float(b.position.y).is_less(a.position.y)
	assert_float(a.position.y - b.position.y).is_equal(0.5 * TowerGrid.FLOOR_H)


func test_car_rect_inside_segment() -> void:
	var seg := LiftView.segment_rect(10, 4, 3)
	var car := LiftView.car_rect(10, 4, 3.0)
	assert_bool(seg.encloses(car)).is_true()


func test_segment_rect_spans_four_cells() -> void:
	var seg := LiftView.segment_rect(7, 4, 0)
	assert_float(seg.size.x).is_equal(4.0 * TowerGrid.CELL_W)
	assert_float(seg.position.x).is_equal(7.0 * TowerGrid.CELL_W)


func test_door_open_fraction_by_state() -> void:
	assert_float(LiftView.door_open_frac(LiftCar.State.IDLE, 0, 2)).is_equal(0.0)
	assert_float(LiftView.door_open_frac(LiftCar.State.LOADING, 5, 2)).is_equal(1.0)
	assert_float(LiftView.door_open_frac(LiftCar.State.DOORS_OPENING, 1, 2)).is_equal(0.5)
	assert_float(LiftView.door_open_frac(LiftCar.State.DOORS_CLOSING, 1, 2)).is_equal(0.5)


func test_view_redraws_every_frame_while_sim_runs() -> void:
	# Regression (R10): redrawing only on minute_ticked froze cars for a whole game minute at 1x.
	assert_bool(LiftView.wants_frame_redraw(1)).is_true()
	assert_bool(LiftView.wants_frame_redraw(240)).is_true()
	assert_bool(LiftView.wants_frame_redraw(0)).is_false()


func test_setup_enables_frame_processing() -> void:
	var model := TowerModel.new(FacilityCatalog.load_from_file("res://assets/data/facilities.json"))
	var sim := Simulation.new(model, SimConfig.load_from_file("res://assets/data/simulation.json"))
	var view: LiftView = auto_free(LiftView.new())
	view.set_process(false)
	view.setup(model, sim, null)
	assert_bool(view.is_processing()).is_true()
