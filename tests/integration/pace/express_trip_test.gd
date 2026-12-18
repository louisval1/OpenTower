extends GdUnitTestSuite
## Express lift on the shipping data: ~0.8 s per floor between stops, and every requested stop is served.
## Spec: design/quick-specs/m5-tier3-facilities.md (express lift, FX1); regression plan batch R2.
## Story type: Integration (BLOCKING).

const CATALOG_PATH: String = "res://assets/data/facilities.json"
const SIM_PATH: String = "res://assets/data/simulation.json"
const TOP: int = 30
const SHAFT_X: int = 30
const SKY_X: int = 30
const SKY_W: int = 20
## The shipping express_floor_s is 0.8; allow rounding of the integer milli-floor step.
## Express floor time in game seconds: 0.8 s legacy x 28.8 (two-clock pace R3a, f = 1.5), read from data below.
const TOLERANCE_S: float = 1.0
const MAX_STEPS: int = 900  ## bound only: f = 1.5 trips take 1.5x longer

var _model: TowerModel
var _lifts: LiftSystem
var _shaft: LiftShaft
var _uid: int = 0


func before_test() -> void:
	_model = TowerModel.new(FacilityCatalog.load_from_file(CATALOG_PATH))
	_model.funds = 100000000
	_model.tier = 3
	for f: int in range(1, TOP + 1):
		_model.place_many("floor", TowerFixtures.row(30, f, 30))
	for f: int in [15, 30]:
		assert_int(_model.place_sky_run("sky_lobby", TowerFixtures.row(SKY_X, f, SKY_W))).is_equal(TowerModel.Result.OK)
	assert_int(_model.place_shaft("express_lift", Vector2i(SHAFT_X, 0), TOP + 1)).is_equal(TowerModel.Result.OK)
	_uid = _model.placement_at(Vector2i(SHAFT_X, 0)).uid
	_lifts = LiftSystem.new(_model, SimConfig.load_from_file(SIM_PATH))
	_shaft = _lifts.shaft(_uid)


## Steps until nobody is in flight; returns {moving_ticks, loading_floors, alighted}.
func _run_until_idle() -> Dictionary:
	var car: LiftCar = _shaft.cars[0]
	var moving: int = 0
	var loading: Array[int] = []
	var alighted: Dictionary = {}
	for i: int in range(MAX_STEPS):
		_lifts.step_once()
		if car.state == LiftCar.State.MOVING:
			moving += 1
		if car.state == LiftCar.State.LOADING and not loading.has(car.floor):
			loading.append(car.floor)
		for e: LiftEvent in _lifts.drain_events():
			if e.kind == LiftEvent.Kind.ALIGHTED:
				alighted[e.uid] = e.floor
		if _lifts.rides_in_flight() == 0:
			break
	return {"moving": moving, "loading": loading, "alighted": alighted}


func test_default_stops_are_lobby_and_sky_lobbies() -> void:
	assert_object(_shaft).is_not_null()
	assert_array(_shaft.stops).is_equal([0, 15, 30])


func test_nonstop_ride_takes_about_point_eight_seconds_per_floor() -> void:
	assert_bool(_lifts.request_ride(1, _uid, 0, TOP)).is_true()
	var r: Dictionary = _run_until_idle()
	assert_int(_lifts.rides_in_flight()).is_equal(0)
	var seconds: float = float(r["moving"]) * float(_lifts.cfg.step_seconds)
	assert_float(seconds / float(TOP)).is_equal_approx(_lifts.cfg.express_floor_seconds, TOLERANCE_S)


func test_shaft_floor_time_matches_data_value() -> void:
	assert_float(_shaft.floor_s()).is_equal_approx(_lifts.cfg.express_floor_seconds, 0.001)


func test_every_requested_stop_is_served() -> void:
	assert_bool(_lifts.request_ride(1, _uid, 0, 15)).is_true()
	assert_bool(_lifts.request_ride(2, _uid, 0, 30)).is_true()
	assert_bool(_lifts.request_ride(3, _uid, 15, 0)).is_true()
	var r: Dictionary = _run_until_idle()
	var alighted: Dictionary = r["alighted"]
	assert_int(_lifts.rides_in_flight()).is_equal(0)
	assert_int(alighted.size()).is_equal(3)
	assert_int(alighted[1] as int).is_equal(15)
	assert_int(alighted[2] as int).is_equal(30)
	assert_int(alighted[3] as int).is_equal(0)


func test_car_only_loads_on_valid_stop_floors() -> void:
	_lifts.request_ride(1, _uid, 0, 30)
	_lifts.request_ride(2, _uid, 15, 30)
	var r: Dictionary = _run_until_idle()
	for f: int in (r["loading"] as Array[int]):
		assert_bool(_shaft.stops.has(f)).is_true()


func test_non_stop_floor_request_is_refused() -> void:
	assert_bool(_lifts.request_ride(1, _uid, 0, 7)).is_false()
	assert_int(_lifts.rides_in_flight()).is_equal(0)
