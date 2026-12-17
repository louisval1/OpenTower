extends GdUnitTestSuite
## TutorialText.resolve_key: touch variant preferred only when translated.


func test_touch_prefers_touch_key_when_translated() -> void:
	var has := func(k: String) -> bool: return k == "tut.a.touch"
	assert_str(TutorialText.resolve_key("tut.a", true, has)).is_equal("tut.a.touch")


func test_touch_falls_back_without_translation() -> void:
	var has := func(_k: String) -> bool: return false
	assert_str(TutorialText.resolve_key("tut.a", true, has)).is_equal("tut.a")


func test_mouse_ignores_touch_key() -> void:
	var has := func(_k: String) -> bool: return true
	assert_str(TutorialText.resolve_key("tut.a", false, has)).is_equal("tut.a")
