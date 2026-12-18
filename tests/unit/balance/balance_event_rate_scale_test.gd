extends GdUnitTestSuite
## BalanceSession.set_event_rate_scale: sets the sim event config scale; absent override leaves the default.
## Story type: Logic.


func test_default_scale_is_untouched() -> void:
	# Arrange
	var s: BalanceSession = BalanceSession.create(1, BalanceRunner.load_config())
	# Act / Assert
	assert_float(s.sim.events.config.event_rate_scale).is_equal(1.0)


func test_set_event_rate_scale_zero_reaches_event_config() -> void:
	# Arrange
	var s: BalanceSession = BalanceSession.create(1, BalanceRunner.load_config())
	# Act
	s.set_event_rate_scale(0.0)
	# Assert
	assert_float(s.sim.events.config.event_rate_scale).is_equal(0.0)


func test_zero_scale_makes_daily_probability_zero() -> void:
	# Arrange
	var s: BalanceSession = BalanceSession.create(1, BalanceRunner.load_config())
	s.set_event_rate_scale(0.0)
	# Act / Assert
	for type: String in s.sim.events.config.rolled:
		assert_float(s.sim.events.daily_chance(type, 1000.0, 5)).is_equal(0.0)
