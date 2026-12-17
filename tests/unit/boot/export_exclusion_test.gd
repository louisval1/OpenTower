extends GdUnitTestSuite
## Regression: shipping code under src/ must not depend on anything the export excludes
## (tests/ etc.). A compile-time reference makes the whole script fail to parse in the export.

const EXCLUDED_DIRS: Array[String] = ["res://tests"]


func _gd_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir_path):
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for d in DirAccess.get_directories_at(dir_path):
		out.append_array(_gd_files(dir_path.path_join(d)))
	return out


func _declared_class_names(dir_path: String) -> Dictionary:
	var names: Dictionary = {}
	var rx := RegEx.new()
	rx.compile("(?m)^class_name\\s+(\\w+)")
	for path in _gd_files(dir_path):
		var m := rx.search(FileAccess.get_file_as_string(path))
		if m != null:
			names[m.get_string(1)] = path
	return names


func test_src_does_not_reference_test_only_class_names() -> void:
	var src_names := _declared_class_names("res://src")
	var test_names := _declared_class_names("res://tests")
	var offenders: Array[String] = []
	for cls in test_names:
		if src_names.has(cls):
			continue
		var rx := RegEx.new()
		rx.compile("\\b%s\\b" % cls)
		for path in _gd_files("res://src"):
			if rx.search(FileAccess.get_file_as_string(path)) != null:
				offenders.append("%s uses %s (%s)" % [path, cls, test_names[cls]])
	assert_array(offenders).is_empty()


func test_src_does_not_preload_or_path_into_excluded_dirs() -> void:
	var offenders: Array[String] = []
	for path in _gd_files("res://src"):
		var text := FileAccess.get_file_as_string(path)
		for dir in EXCLUDED_DIRS:
			for kind in ["preload(\"", "extends \""]:
				if text.contains(kind + dir):
					offenders.append("%s: %s%s" % [path, kind, dir])
	assert_array(offenders).is_empty()
