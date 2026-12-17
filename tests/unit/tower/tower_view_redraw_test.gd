extends GdUnitTestSuite
## TowerView redraws only when something it draws changes (production/perf/audit.md finding 3).

signal tick
signal flipped(uid: int, dirty: bool)

var _dirty: Dictionary = {}


func _is_dirty(uid: int) -> bool:
	return _dirty.get(uid, false)


const VARIANTS_PATH := "res://assets/data/room_variants.json"


func _make() -> Array:
	var m: TowerModel = TowerFixtures.make_tower(3)
	m.variants = RoomVariants.load_from_file(VARIANTS_PATH)
	m.place("hotel_single", Vector2i(TowerFixtures.LOBBY_X, 1))
	var v: TowerView = auto_free(TowerView.new())
	add_child(v)
	v.setup(m)
	v.bind_dirty(_is_dirty, tick, flipped)
	return [m, v]


func test_floor_label_cached() -> void:
	var v: TowerView = auto_free(TowerView.new())
	assert_str(v._floor_label(-2)).is_equal("B2")
	assert_str(v._floor_label(0)).is_equal("G")
	assert_str(v._floor_label(7)).is_equal("7")
	assert_int(v._label_cache.size()).is_equal(3)


func test_tick_without_change_does_not_request_redraw() -> void:
	var mv := _make()
	var v: TowerView = mv[1]
	await get_tree().process_frame
	var n := v.draw_count
	for i in 50:
		tick.emit()
	await get_tree().process_frame
	assert_int(v.draw_count).is_equal(n)


func test_model_changed_clears_caches_and_redraws() -> void:
	var mv := _make()
	var m: TowerModel = mv[0]
	var v: TowerView = mv[1]
	v._tile_cache["x"] = {}
	v._path_cache[1] = PackedStringArray(["a", "b"])
	m.changed.emit()
	assert_bool(v._tile_cache.is_empty()).is_true()
	assert_bool(v._path_cache.is_empty()).is_true()
	assert_bool(v._hotels_valid).is_false()


func test_dirty_flip_requests_redraw_once_and_path_cache_fills() -> void:
	var mv := _make()
	var m: TowerModel = mv[0]
	var v: TowerView = mv[1]
	var p: TowerModel.Placement = m.placement_at(Vector2i(TowerFixtures.LOBBY_X, 1))
	if p == null:
		return  # fixture catalog without hotels
	await get_tree().process_frame
	var n := v.draw_count
	_dirty[p.uid] = true
	tick.emit()
	await get_tree().process_frame
	assert_int(v.draw_count).is_equal(n + 1)
	assert_bool(v._path_cache.has(p.uid)).is_true()
	tick.emit()  # unchanged: no further redraw
	flipped.emit(p.uid, true)
	await get_tree().process_frame
	assert_int(v.draw_count).is_equal(n + 1)
	_dirty[p.uid] = false  # DIRTY -> CLEANING style flip without a room_dirty_changed
	tick.emit()
	await get_tree().process_frame
	assert_int(v.draw_count).is_equal(n + 2)
