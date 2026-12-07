extends GdUnitTestSuite
## Slice 3 chunk 0: proves Dialogue Manager 3 runs on the project's Godot
## headless under gdUnit4. A compiled .dialogue file runs a line chosen by a
## condition on game state, then a mutation that changes that state.
## Chunk 7 replaces the probe state with DialogueContext.

const PROBE: String = "res://test/fixtures/probe.dialogue"


## Stand-in for DialogueContext: what the dialogue reads and calls.
class ProbeState:
	extends RefCounted
	var active_hero: String = "brute"
	var flags: Dictionary = {}

	func set_flag(id: String) -> void:
		flags[id] = true

	func flag_count() -> int:
		return flags.size()


func _manager() -> Node:
	return Engine.get_main_loop().root.get_node_or_null(^"DialogueManager")


func _lines(state: ProbeState) -> Array[String]:
	var resource: DialogueResource = load(PROBE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await _manager().get_next_dialogue_line(resource, "start", [state])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		line = await _manager().get_next_dialogue_line(resource, line.next_id, [state])
	return out


func test_the_addon_is_enabled_and_its_autoload_runs() -> void:
	var enabled: PackedStringArray = ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray())
	assert_bool(enabled.has("res://addons/dialogue_manager/plugin.cfg")).is_true()
	assert_object(_manager()).is_not_null()


func test_the_dialogue_file_is_compiled_on_import() -> void:
	var resource: DialogueResource = load(PROBE) as DialogueResource
	assert_object(resource).is_not_null()
	assert_array(resource.titles.keys()).contains(["start"])


func test_a_condition_picks_the_line_and_a_mutation_changes_state() -> void:
	var state := ProbeState.new()
	var lines: Array[String] = await _lines(state)
	assert_array(lines).contains_exactly(["Kettle: Big lad.", "Kettle: Seen 1 flag."])
	assert_bool(state.flags.has("probe_seen")).is_true()


func test_the_other_branch_for_another_hero() -> void:
	var state := ProbeState.new()
	state.active_hero = "gunslinger"
	var lines: Array[String] = await _lines(state)
	assert_str(lines[0]).is_equal("Kettle: Small lad.")
	assert_bool(state.flags.has("probe_seen")).is_true()


func test_text_compiled_at_runtime_also_runs() -> void:
	var resource: DialogueResource = _manager().create_resource_from_text(
			"~ start\nKettle: Runtime line.\n=> END")
	var line: DialogueLine = await _manager().get_next_dialogue_line(resource, "start", [])
	assert_str(line.text).is_equal("Runtime line.")
