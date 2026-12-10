extends GdUnitTestSuite
## Slice 3 chunk 7, plan section 3 rule 2: dialogue never decides rewards.
## No .dialogue file in the project calls a wallet, upgrade, key-item, stamp
## or recruit function, or reaches an autoload (where those live). Rewards
## are paid only by QuestRules from the QuestDef data.

## Searched recursively; the addon's own examples are not game dialogue.
const ROOTS: Array[String] = ["res://dialogue", "res://test/fixtures", "res://scenes", "res://src"]
## Matched case-insensitively against every line (comments included, so a
## commented-out call is caught too).
const BANNED: Array[String] = [
	"wallet", "add_cores", "add_shards", "add_material", "spend", "\\bbuy\\b",
	"upgrade", "key_item", "give_item", "take_item", "give_stamp", "add_stamp",
	"recruit", "\\breward", "\\bpay\\b", "GameState", "Tuning\\.", "\\busing\\b",
]


static func dialogue_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".dialogue"):
			out.append(dir_path.path_join(f))
	for sub: String in dir.get_directories():
		out.append_array(dialogue_files(dir_path.path_join(sub)))
	return out


## The banned calls found in [param text], as "line N: pattern".
static func violations(text: String) -> Array[String]:
	var out: Array[String] = []
	var lines: PackedStringArray = text.split("\n")
	for pattern: String in BANNED:
		var re := RegEx.create_from_string("(?i)" + pattern)
		for i: int in lines.size():
			if re.search(lines[i]) != null:
				out.append("line %d: %s" % [i + 1, pattern])
	return out


func _all_files() -> Array[String]:
	var files: Array[String] = []
	for root: String in ROOTS:
		files.append_array(dialogue_files(root))
	return files


func test_there_are_dialogue_files_to_check() -> void:
	var files: Array[String] = _all_files()
	assert_array(files).contains(["res://dialogue/lab_npc.dialogue", "res://test/fixtures/probe.dialogue"])


func test_no_dialogue_file_calls_a_reward_function() -> void:
	for path: String in _all_files():
		var found: Array[String] = violations(FileAccess.get_file_as_string(path))
		assert_array(found).override_failure_message("%s: %s" % [path, found]).is_empty()


func test_the_search_catches_a_reward_call() -> void:
	assert_array(violations("Kettle: Here.\ndo GameState.add_cores(5)")).is_not_empty()
	assert_array(violations("do recruit_hero(\"vampire\")")).is_not_empty()
	assert_array(violations("do give_stamp(\"notary\")")).is_not_empty()
	assert_array(violations("using GameState")).is_not_empty()
	assert_array(violations("do set_flag(\"x\")\ndo advance_quest(\"q\")")).is_empty()
