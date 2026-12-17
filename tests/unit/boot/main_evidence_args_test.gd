extends GdUnitTestSuite
## Boot scene helpers.


func test_evidence_args_filters_non_evidence_flags() -> void:
	var args := PackedStringArray(["--foo", "--evidence-title", "bar"])
	assert_array(Array(Main.evidence_args(args))).contains_exactly(["--evidence-title"])


func test_evidence_args_keeps_tower_flag() -> void:
	var args := PackedStringArray(["--evidence-tower", "--evidence-title"])
	assert_array(Array(Main.evidence_args(args))).contains_exactly(["--evidence-tower", "--evidence-title"])


func test_evidence_args_empty_without_flags() -> void:
	assert_int(Main.evidence_args(PackedStringArray(["a", "b"])).size()).is_equal(0)
