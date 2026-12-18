extends GdUnitTestSuite
## Lift queue presentation helpers of PeopleView (presentation only, no sim effect).

func test_slots_distinct_for_waiters() -> void:
	var slots := PeopleView.queue_slot_count(2000.0, 0)
	var seen := {}
	for r in slots:
		seen[PeopleView.queue_slot_px(PeopleView.queue_slot(r, slots), slots) * 100.0 + float(PeopleView.queue_lane(PeopleView.queue_slot(r, slots), slots, 6))] = true
	assert_int(seen.size()).is_equal(slots)

func test_deterministic() -> void:
	for r in 20:
		assert_float(PeopleView.queue_slot_px(PeopleView.queue_slot(r, 24), 24)).is_equal(PeopleView.queue_slot_px(PeopleView.queue_slot(r, 24), 24))

func test_front_is_closest_to_door_and_spacing() -> void:
	assert_float(PeopleView.queue_slot_px(0, 24)).is_equal(PeopleView.QUEUE_START_PX)
	assert_float(PeopleView.queue_slot_px(1, 24) - PeopleView.queue_slot_px(0, 24)).is_equal(PeopleView.QUEUE_SPACING_PX)

func test_serpentine_rows_connect() -> void:
	var per_row := 12
	var d := absf(PeopleView.queue_slot_px(per_row, 24) - PeopleView.queue_slot_px(per_row - 1, 24))
	assert_float(d).is_equal(0.0)

func test_leaving_ahead_moves_each_one_slot() -> void:
	# Rank r becomes r-1: target moves by at most one spacing; a step never exceeds the allowed distance.
	for r in range(1, 23):
		var a := PeopleView.queue_slot_px(PeopleView.queue_slot(r, 24), 24)
		var b := PeopleView.queue_slot_px(PeopleView.queue_slot(r - 1, 24), 24)
		assert_float(absf(a - b)).is_less_equal(PeopleView.QUEUE_SPACING_PX)
	var cur := 100.0
	for i in 20:
		var nxt := PeopleView.queue_step(cur, 40.0, 3.0)
		assert_float(absf(nxt - cur)).is_less_equal(3.0)
		cur = nxt
	assert_float(cur).is_equal(40.0)

func test_cap_stacks_in_last_slot() -> void:
	var slots := PeopleView.queue_slot_count(2000.0, 10)
	assert_int(slots).is_equal(10)
	assert_int(PeopleView.queue_slot(169, slots)).is_equal(9)
	assert_int(PeopleView.queue_slot(9, slots)).is_equal(9)
	assert_str(LiftView.queue_text(169, 10)).is_equal("169+")

func test_room_limits_slots() -> void:
	assert_int(PeopleView.queue_slot_count(0.0, 0)).is_equal(PeopleView.QUEUE_ROWS)
	assert_int(PeopleView.queue_slot_count(100000.0, 0)).is_equal(PeopleView.QUEUE_ROWS * PeopleView.QUEUE_MAX_PER_ROW)

func test_direction_toward_more_room() -> void:
	assert_float(PeopleView.queue_direction(10.0, 12.0)).is_equal(1.0)
	assert_float(PeopleView.queue_direction(108.0, 110.0)).is_equal(-1.0)


# --- People audit fix 1: seat/home easing constants (design: production/polish/audit-people.md) ---

func test_ease_is_faster_than_walking_so_it_catches_a_departing_walker() -> void:
	assert_float(PeopleView.EASE_SPEED_MULT).is_greater(1.0)


func test_ease_step_never_overshoots() -> void:
	assert_float(PeopleView.queue_step(0.0, 100.0, 30.0)).is_equal(30.0)
	assert_float(PeopleView.queue_step(90.0, 100.0, 30.0)).is_equal(100.0)
