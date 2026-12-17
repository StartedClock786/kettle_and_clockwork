extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10): the stand-in notaries were Slice 3
## only. This search lists every node tagged [code]temporary_stand_in[/code]
## (or running the old StandInNotary script) in every scene. Slice 4 chunk 8
## (plan section 5, "Search tests") removed them, their dialogue and their
## quests: the search now finds none, and the files are gone.

const TAG: String = "temporary_stand_in"
const NOTARY_SCRIPT: String = "res://src/quests/stand_in_notary.gd"
const ROOTS: Array[String] = ["res://scenes", "res://src", "res://test/fixtures"]

## Everything that existed only for the stand-ins (removed in Slice 4 chunk 8).
const STAND_IN_FILES: Array[String] = [
	"res://src/quests/stand_in_notary.gd",
	"res://dialogue/stand_in_notaries.dialogue",
	"res://src/data/quest_notary_bakers_row.tres",
	"res://src/data/quest_notary_bureau_terrace.tres",
	"res://src/data/quest_notary_gilded_heights.tres",
]


static func scene_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".tscn"):
			out.append(dir_path.path_join(f))
	for sub: String in dir.get_directories():
		out.append_array(scene_files(dir_path.path_join(sub)))
	return out


## The stand-in nodes in a .tscn text, as [name, tagged, runs the script].
static func stand_ins_in(text: String) -> Array:
	# The script's ext_resource id, if the scene uses it.
	var script_id: String = ""
	var ext := RegEx.create_from_string(
		"\\[ext_resource [^\\]]*path=\"" + NOTARY_SCRIPT + "\"[^\\]]*id=\"([^\"]+)\"")
	var m: RegExMatch = ext.search(text)
	if m != null:
		script_id = m.get_string(1)
	var out: Array = []
	var blocks: PackedStringArray = text.split("\n[node ")
	for i: int in range(1, blocks.size()):
		var block: String = blocks[i]
		var header: String = block.get_slice("\n", 0)
		var node_name: String = RegEx.create_from_string("name=\"([^\"]+)\"").search(header).get_string(1)
		var tagged: bool = header.contains(TAG)
		var runs: bool = script_id != "" and block.contains("script = ExtResource(\"%s\")" % script_id)
		if tagged or runs:
			out.append([node_name, tagged, runs])
	return out


func _found() -> Array:
	var out: Array = []
	for root: String in ROOTS:
		for path: String in scene_files(root):
			for entry: Array in stand_ins_in(FileAccess.get_file_as_string(path)):
				out.append([path + ":" + String(entry[0]), entry[1], entry[2]])
	return out


func test_no_stand_in_survives_chunk_8() -> void:
	var names: Array[String] = []
	for entry: Array in _found():
		names.append(String(entry[0]))
	assert_array(names).is_empty()


func test_the_lab_loads_with_no_tagged_node() -> void:
	# (The Citadel is searched as text above; it is too big to load here.)
	for path: String in ["res://scenes/lab.tscn"]:
		var scene: Node = auto_free((load(path) as PackedScene).instantiate())
		var tagged: Array[String] = []
		for child: Node in scene.get_children():
			if child.is_in_group(StringName(TAG)):
				tagged.append(String(child.name))
		assert_array(tagged).override_failure_message(path).is_empty()


func test_the_stand_in_files_are_gone() -> void:
	for path: String in STAND_IN_FILES:
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_false()
		assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_false()
	for name: String in ["NotaryBakersRow", "NotaryBureauTerrace", "NotaryGildedHeights"]:
		for path: String in ["res://scenes/lab.tscn", "res://scenes/regions/citadel/citadel.tscn"]:
			assert_bool(FileAccess.get_file_as_string(path).contains("name=\"%s\"" % name)) \
				.override_failure_message("%s in %s" % [name, path]).is_false()


func test_the_search_finds_a_planted_stand_in() -> void:
	var text: String = "[gd_scene format=3]\n\n[ext_resource type=\"Script\" path=\"%s\" id=\"9_x\"]\n\n" \
		% NOTARY_SCRIPT + "[node name=\"Root\" type=\"Node2D\"]\n\n" \
		+ "[node name=\"Sneaky\" type=\"Area2D\" parent=\".\"]\nscript = ExtResource(\"9_x\")\n\n" \
		+ "[node name=\"Tagged\" type=\"Node2D\" parent=\".\" groups=[\"temporary_stand_in\"]]\n"
	var found: Array = stand_ins_in(text)
	assert_array(found).is_equal([["Sneaky", false, true], ["Tagged", true, false]])
