extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10): the stand-in notaries are Slice 3
## only. This search lists every node tagged [code]temporary_stand_in[/code]
## (or running the StandInNotary script) in every scene, so none survives
## Slice 4 by accident: Slice 4 empties [constant EXPECTED_NODES] and
## [constant STAND_IN_FILES] and deletes those files.

const TAG: String = "temporary_stand_in"
const NOTARY_SCRIPT: String = "res://src/quests/stand_in_notary.gd"
const ROOTS: Array[String] = ["res://scenes", "res://src", "res://test/fixtures"]

## "scene path:node name" of every stand-in: the Lab's three and (chunk 16)
## the Citadel's three, at the area doc's notary spots.
const EXPECTED_NODES: Array[String] = [
	"res://scenes/regions/citadel/citadel.tscn:NotaryBakersRow",
	"res://scenes/regions/citadel/citadel.tscn:NotaryBureauTerrace",
	"res://scenes/regions/citadel/citadel.tscn:NotaryGildedHeights",
	"res://scenes/lab.tscn:NotaryBakersRow",
	"res://scenes/lab.tscn:NotaryBureauTerrace",
	"res://scenes/lab.tscn:NotaryGildedHeights",
]
## Everything that exists only for the stand-ins.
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


func test_the_search_lists_exactly_the_expected_stand_ins() -> void:
	var names: Array[String] = []
	for entry: Array in _found():
		names.append(String(entry[0]))
	names.sort()
	var expected: Array[String] = EXPECTED_NODES.duplicate()
	expected.sort()
	assert_array(names).is_equal(expected)


func test_every_stand_in_is_tagged_in_its_scene_and_runs_the_notary_script() -> void:
	for entry: Array in _found():
		assert_bool(entry[1]).override_failure_message("%s is not tagged" % entry[0]).is_true()
		assert_bool(entry[2]).override_failure_message("%s is not a notary" % entry[0]).is_true()


func test_the_notary_script_tags_itself_too() -> void:
	var n := StandInNotary.new()
	add_child(n)
	assert_bool(n.is_in_group(StringName(TAG))).is_true()
	n.queue_free()
	assert_str(String(StandInNotary.TAG)).is_equal(TAG)


func test_the_lab_loads_with_three_tagged_notaries() -> void:
	var lab: Node = auto_free((load("res://scenes/lab.tscn") as PackedScene).instantiate())
	var tagged: Array[String] = []
	for child: Node in lab.get_children():
		if child.is_in_group(StringName(TAG)):
			tagged.append(String(child.name))
	tagged.sort()
	assert_array(tagged).is_equal(["NotaryBakersRow", "NotaryBureauTerrace", "NotaryGildedHeights"])


func test_the_stand_in_files_are_listed_and_exist() -> void:
	for path: String in STAND_IN_FILES:
		assert_bool(FileAccess.file_exists(path)).override_failure_message(path).is_true()


func test_the_search_finds_a_planted_stand_in() -> void:
	var text: String = "[gd_scene format=3]\n\n[ext_resource type=\"Script\" path=\"%s\" id=\"9_x\"]\n\n" \
		% NOTARY_SCRIPT + "[node name=\"Root\" type=\"Node2D\"]\n\n" \
		+ "[node name=\"Sneaky\" type=\"Area2D\" parent=\".\"]\nscript = ExtResource(\"9_x\")\n\n" \
		+ "[node name=\"Tagged\" type=\"Node2D\" parent=\".\" groups=[\"temporary_stand_in\"]]\n"
	var found: Array = stand_ins_in(text)
	assert_array(found).is_equal([["Sneaky", false, true], ["Tagged", true, false]])
