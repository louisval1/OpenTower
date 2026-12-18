extends GdUnitTestSuite
## People audit fix 2: animation cadence derived from the displayed movement speed (production/polish/audit-people.md).

const SIM_JSON := "res://assets/data/simulation.json"


func before_test() -> void:
	PeopleView.apply_cadence(null)


func after_test() -> void:
	PeopleView.apply_cadence(null)


func test_no_cadence_keeps_legacy_constants() -> void:
	assert_float(PeopleView.anim_walk_cycle_px).is_equal(PeopleView.ANIM_WALK_CYCLE_PX_DEFAULT)
	assert_float(PeopleView.anim_flip_minutes).is_equal(0.4)


func test_live_config_gives_natural_leg_rate() -> void:
	var cfg := SimConfig.load_from_file(SIM_JSON)
	PeopleView.apply_cadence(cfg)
	var px_per_s := cfg.walk_speed * float(TowerGrid.CELL_W) * cfg.pace_g / 60.0
	var cycles_per_s := px_per_s / PeopleView.anim_walk_cycle_px
	assert_float(cycles_per_s).is_between(1.0, 3.0)


func test_live_config_flips_and_segments_in_screen_seconds() -> void:
	var cfg := SimConfig.load_from_file(SIM_JSON)
	PeopleView.apply_cadence(cfg)
	var min_per_s := cfg.pace_g / 60.0
	assert_float(PeopleView.anim_flip_minutes / min_per_s).is_between(0.3, 1.0)
	assert_float(PeopleView.home_segment_mean_min / min_per_s).is_between(4.0, 20.0)
	assert_float(PeopleView.home_segment_jitter_min).is_less(PeopleView.home_segment_mean_min)


func test_faster_walk_means_longer_cycle() -> void:
	var cfg := SimConfig.load_from_file(SIM_JSON)
	PeopleView.apply_cadence(cfg)
	var slow := PeopleView.anim_walk_cycle_px
	cfg.walk_speed *= 2.0
	PeopleView.apply_cadence(cfg)
	assert_float(PeopleView.anim_walk_cycle_px).is_greater(slow)
