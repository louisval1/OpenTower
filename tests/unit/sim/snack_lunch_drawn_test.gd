extends GdUnitTestSuite
## BUG-F (playtest4): snack bar lunch diners are drawn inside the bar (USING rows at the bar's floor, x inside its
## footprint), seated on distinct seat anchors, extra people beyond the chairs stand (RoomVariants.seat_plan), none are teleported.
## Story type: Logic (BLOCKING).

const VARIANTS_PATH := "res://assets/data/room_variants.json"


func test_lunch_diners_are_drawn_inside_the_snack_bar() -> void:
	var m: TowerModel = SimFixtures.make_tower(4)
	SimFixtures.add_stairs_chain(m, 4)
	m.place("snack_bar", Vector2i(20, 2))
	for x: int in [32, 40, 48, 56]:
		m.place("office", Vector2i(x, 2))
		m.place("office", Vector2i(x, 4))
	var sim: Simulation = PrestigeFixtures.make_sim(m, PrestigeFixtures.small_dict())
	sim.sync_with_model()
	var bar: TowerModel.Placement = m.placement_at(Vector2i(20, 2))
	var best: int = 0
	var rows := PackedFloat32Array()
	for _i in sim.config.minutes_per_day:
		sim.step_minute()
		var mod: int = sim.clock.minute_of_day()
		if mod < 11 * 60 + 30 or mod > 14 * 60:
			continue
		var n: int = sim.people_view_rows(Rect2(0, -2, 200, 12), rows)
		var inside: int = 0
		for i in n:
			var ro: int = i * Simulation.VIEW_ROW_STRIDE
			if int(rows[ro + 4]) == Person.State.USING and roundi(rows[ro + 1]) == bar.cell.y \
					and rows[ro] >= bar.cell.x and rows[ro] < bar.cell.x + bar.width:
				inside += 1
		best = maxi(best, inside)
	assert_int(best).is_greater(0)  # diners exist inside the bar and are in the drawn rows


func test_snack_bar_variants_seat_plan_never_sits_off_anchor() -> void:
	var rv: RoomVariants = RoomVariants.load_from_file(VARIANTS_PATH)
	for v: int in rv.count("snack_bar"):
		var anchors: PackedFloat32Array = rv.seat_anchors("snack_bar", v)
		for rank: int in 8:
			var plan: Dictionary = RoomVariants.seat_plan(rank, 5, 20, 12, anchors)
			if not bool(plan["standing"]):
				var x_px: float = (float(plan["x"]) - 20.0) * float(TowerGrid.CELL_W)
				assert_float(x_px).is_equal_approx(anchors[int(plan["index"])], 0.01)
