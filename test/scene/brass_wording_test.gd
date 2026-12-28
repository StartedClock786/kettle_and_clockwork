extends GdUnitTestSuite
## Slice 4.5 chunk 7, the wording pass (plan section 4.7): shopkeepers and
## citizens price things in brass. Story quests keep their coppers (section 2
## row 15), so the search lists the only files that may still say the word.
## (The Gear Scrap half of the pass is test/unit/gear_scrap_wording_test.gd.)

const ROOTS: Array[String] = ["res://src", "res://scenes", "res://dialogue", "res://tools"]
const EXTENSIONS: Array[String] = ["gd", "tscn", "tres", "dialogue", "py"]
const KEEPERS: String = "res://dialogue/citadel_interiors.dialogue"
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## Row 15: the story quests, the kettle spot's line and the Refund's cheque.
## The art script paints a copper kettle on the pad: the metal, not a price.
const KEEP_COPPER: Array[String] = [
	"res://dialogue/citadel/collateral.dialogue",
	"res://dialogue/citadel/death_and_taxes.dialogue",
	"res://dialogue/citadel/en_garde.dialogue",
	"res://dialogue/citadel/heritage_tour.dialogue",
	"res://dialogue/citadel/light_tax.dialogue",
	"res://dialogue/vampire_rescue.dialogue",
	"res://src/camp/refund_clerk.gd",
	"res://src/data/camp_residents.tres",
	"res://src/quests/citadel/en_garde_arena.gd",
	"res://src/quests/citadel/light_tax.gd",
	"res://src/world/kettle_spot.gd",
	"res://tools/sprites/camp_art.py",
]
## Every keeper line the pass changed, by dialogue title.
const KEEPER_LINES: Dictionary = {
	"eel_mongers_shack": [
		"Eel-Monger: Eels! Three for two brass!",
		"Eel-Monger: Eel licence, three brass. Can't hold an eel without one. Can't hold one with one, either. Slippery.",
	],
	"one_shoe_cobbler": [
		"Cobbler: The right one's two brass. The left one is taxed as a luxury.",
	],
	"madame_fortuna": [
		"Madame Fortuna: Sit, sit. Cross my palm with brass and I shall read your future.",
		"Madame Fortuna: I see... a fine. Late filing. Ninety brass. The spirits are never wrong.",
	],
	"dents_in_and_out": ["Armourer: Dents knocked out, two brass."],
}


func _files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() in EXTENSIONS:
			out.append(dir.path_join(file))
	return out


func _files_saying(word: String) -> Array[String]:
	var out: Array[String] = []
	var seen: int = 0
	for root: String in ROOTS:
		for path: String in _files(root):
			seen += 1
			if FileAccess.get_file_as_string(path).to_lower().contains(word):
				out.append(path)
	assert_int(seen).is_greater(100)
	out.sort()
	return out


func _run(res: DialogueResource, title: String, ctx: DialogueContext) -> Array[String]:
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	assert_int(out.size()).override_failure_message("%s never ends" % title).is_less(200)
	return out


# --- the search ---

func test_only_the_story_quests_still_say_copper() -> void:
	# Equal, not a subset: a quest that loses its coppers fails too.
	assert_array(_files_saying("copper")).is_equal(KEEP_COPPER)


func test_nobody_says_brasses() -> void:
	assert_array(_files_saying("brasses")).is_empty()


# --- the changed lines ---

func test_the_changed_keepers_ask_for_brass_and_run_to_their_end() -> void:
	var res: DialogueResource = load(KEEPERS) as DialogueResource
	for title: String in KEEPER_LINES:
		for hero: String in HEROES:
			for beaten: bool in [false, true]:
				for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
					var data := SaveData.new()
					data.time_phase = phase
					data.set_flag(&"boss_tax_collector_defeated", beaten)
					var lines: Array[String] = await _run(res, title, DialogueContext.make(hero, data))
					for expected: String in KEEPER_LINES[title]:
						assert_bool(lines.has(expected)) \
							.override_failure_message("%s, %s: %s" % [title, hero, lines]).is_true()
					if title == "eel_mongers_shack":
						assert_bool(lines.has("Eel-Monger: Collector's beaten, they say. Eel licence is still three brass. Tradition.")) \
							.is_equal(beaten)


func test_the_blown_out_candles_tag_and_stamp_are_in_brass() -> void:
	var res: DialogueResource = load(ShopSecrets.DIALOGUE) as DialogueResource
	var data := SaveData.new()
	data.set_flag(ShopSecrets.flag(&"wick_and_wax"), true)
	for hero: String in HEROES:
		var lines: Array[String] = await _run(res, ShopSecrets.title(&"wick_and_wax"),
			DialogueContext.make(hero, data))
		assert_array(lines).is_equal(["Candle: *A cold candle, wick still smoking faintly. Its tag reads: DARKNESS DUE: 1 BRASS. OVERDUE.*"])
	assert_str(ShopSecrets.stamp_text(&"wick_and_wax")).is_equal("DARKNESS TAX: 1 BRASS")


func test_the_citizens_in_the_built_citadel_price_in_brass() -> void:
	# The scene, not the generator: it must have been regenerated.
	var scene: String = FileAccess.get_file_as_string("res://scenes/regions/citadel/citadel.tscn")
	for line: String in ["Flour's up one brass again.", "Flour's down one brass! First time ever.",
			"Candles cost one brass. Dark's free."]:
		assert_bool(scene.contains(line)).override_failure_message(line).is_true()
