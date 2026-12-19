extends GdUnitTestSuite
## Problem-feed countdown stays live during a power-cut outage (m6 report, evidence-power-cut capture: the dock kept
## "in 1h 00m" from the moment the outage began). Story type: UI/Logic (BLOCKING).


func _feed_text(ui: EventsUi) -> String:
	var rows: VBoxContainer = ui._rows
	assert_int(rows.get_child_count()).is_greater(0)
	# Row layout: severity tag, then the body line (kept as the plate's feed_label meta); the tag carries no countdown.
	return (rows.get_child(0).get_meta("feed_label") as Label).text


func test_feed_countdown_ticks_down_each_minute_during_outage() -> void:
	var w: Dictionary = FireTestKit.world(12)
	var sim: Simulation = w["sim"]
	sim.model.credit(1000000)
	var ui: EventsUi = auto_free(EventsUi.new())
	add_child(ui)
	ui.setup(sim, Theme.new(), null)
	sim.events.force(sim, "power_cut")
	SimFixtures.run(sim, 30)
	assert_bool(sim.power_out()).is_true()
	var at_start: String = _feed_text(ui)
	assert_str(at_start).contains("in 1h 00m")
	SimFixtures.run(sim, 15)
	assert_bool(sim.power_out()).is_true()
	var later: String = _feed_text(ui)
	assert_str(later).contains("in 45m")
	assert_str(later).not_contains("1h 00m")
