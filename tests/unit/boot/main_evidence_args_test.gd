extends GdUnitTestSuite
## Boot scene helpers.


func test_evidence_args_filters_non_evidence_flags() -> void:
	var args := PackedStringArray(["--foo", "--evidence-title", "bar"])
	assert_array(Array(Main.evidence_args(args))).contains_exactly(["--evidence-title"])


func test_main_scene_shows_title() -> void:
	var runner := scene_runner("res://src/main.tscn")
	var label: Label = runner.find_child("TitleLabel")
	assert_str(label.text).is_equal("OpenTower")
