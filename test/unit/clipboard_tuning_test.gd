extends GdUnitTestSuite
## Slice 4 chunk 8 (plan section 4.11: "the clipboard cycle"): the F1 panel's
## sliders for Crackwell's clipboard. Each look down is its own slider
## ("quest_minigames/clip_down:0" to ":3", one entry of the float array),
## plus the look up; they read and write the live
## quest_minigame_tuning.tres copy, and Print values writes the block once.

const DOWNS: Array[float] = [3.0, 2.5, 3.5, 2.8]

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func _extra() -> Dictionary:
	return TuningParams.extra_from(_tuning)


func _param(key: String) -> TuningParam:
	var p: TuningParam = TuningParams.find(key)
	assert_object(p).override_failure_message(key).is_not_null()
	return p


func test_the_clipboard_sliders_are_slice4_values_under_their_own_heading() -> void:
	var keys: Array[String] = []
	for p: TuningParam in TuningParams.slice4():
		keys.append(p.key)
	for k: String in ["quest_minigames/clip_down:0", "quest_minigames/clip_down:1",
			"quest_minigames/clip_down:2", "quest_minigames/clip_down:3", "quest_minigames/clip_up"]:
		assert_array(keys).contains([k])
		assert_str(_param(k).group).is_equal("Off With His Head")
		assert_str(_param(k).source).is_equal("quest_minigames")


func test_each_look_down_reads_its_own_entry() -> void:
	for i: int in 4:
		var v: float = TuningParams.read(_param("quest_minigames/clip_down:%d" % i),
			_tuning.globals, _tuning.matchups, {}, _extra())
		assert_float(v).is_equal_approx(DOWNS[i], 0.0001)
	assert_float(TuningParams.read(_param("quest_minigames/clip_up"), _tuning.globals,
		_tuning.matchups, {}, _extra())).is_equal_approx(1.6, 0.0001)


func test_a_write_changes_only_its_entry_of_the_live_copy() -> void:
	TuningParams.write(_param("quest_minigames/clip_down:2"), _tuning.globals, _tuning.matchups,
		4.25, {}, _extra())
	var downs: PackedFloat32Array = (_tuning.quest_minigames as QuestMinigameTuning).clip_down
	assert_float(downs[2]).is_equal_approx(4.25, 0.0001)
	for i: int in [0, 1, 3]:
		assert_float(downs[i]).is_equal_approx(DOWNS[i], 0.0001)
	TuningParams.write(_param("quest_minigames/clip_up"), _tuning.globals, _tuning.matchups,
		0.9, {}, _extra())
	assert_float((_tuning.quest_minigames as QuestMinigameTuning).clip_up).is_equal_approx(0.9, 0.0001)
	# Clamped to the slider's range.
	TuningParams.write(_param("quest_minigames/clip_down:0"), _tuning.globals, _tuning.matchups,
		99.0, {}, _extra())
	assert_float((_tuning.quest_minigames as QuestMinigameTuning).clip_down[0]).is_equal_approx(10.0, 0.0001)
	# The file on disk is untouched.
	var saved: QuestMinigameTuning = load("res://src/data/quest_minigame_tuning.tres")
	assert_float(saved.clip_down[2]).is_equal_approx(3.5, 0.0001)


func test_print_values_writes_the_block_once() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _tuning.matchups, {}, _extra())
	assert_str(text).contains("[quest_minigame_tuning.tres]")
	var block: String = text.get_slice("[quest_minigame_tuning.tres]", 1)
	assert_int(block.count("clip_down = ")).is_equal(1)
	assert_int(block.count("clip_up = ")).is_equal(1)
