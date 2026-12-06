extends GdUnitTestSuite
## Architecture rule 1: src/core is pure logic. No scene objects, RefCounted only.

const CORE_DIR: String = "res://src/core"


func _core_files() -> Array[String]:
	var files: Array[String] = []
	for f: String in DirAccess.get_files_at(CORE_DIR):
		if f.ends_with(".gd"):
			files.append("%s/%s" % [CORE_DIR, f])
	return files


func test_core_has_files() -> void:
	assert_int(_core_files().size()).is_greater_equal(8)


func test_no_core_file_mentions_node() -> void:
	var regex := RegEx.new()
	regex.compile("\\bNode\\w*")
	for path: String in _core_files():
		var text: String = FileAccess.get_file_as_string(path)
		assert_bool(regex.search(text) == null).override_failure_message(
			"%s references a Node type" % path).is_true()


func test_every_core_class_extends_ref_counted() -> void:
	for path: String in _core_files():
		var text: String = FileAccess.get_file_as_string(path)
		assert_bool(text.contains("extends RefCounted")).override_failure_message(
			"%s does not extend RefCounted" % path).is_true()
