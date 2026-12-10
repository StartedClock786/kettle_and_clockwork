extends GdUnitTestSuite
## Slice 3 chunk 7: the dialogue box, Talkable and DialogueContext in play
## (plan section 4.7). Typing at 40 characters per second; Interact
## completes the typing, then advances; Dash shows the rest of the line and
## never advances; choices pick their branch; hero reactions show only for
## the active hero; set_flag and advance_quest work through the context; the
## box opens on the interacting rig only and holds it still; the "…" bubble
## shows over whoever speaks.
##
## Rigs have their own physics processing off; boxes are stepped by hand.

const RIG: String = "res://scenes/player_rig.tscn"
const LAB_NPC: String = "res://dialogue/lab_npc.dialogue"
const ORIGIN: Vector2 = Vector2(400, 400)

const SCRIPT: String = """~ start
Kettle: Twenty characters!!
Kettle: Second line.
=> END

~ choose
Kettle: Left or right?
- Left => left
- Right => right
- Secret [if flag("secret")] => right

~ left
Kettle: Went left.
=> END

~ right
Kettle: Went right.
=> END

~ mutate
do set_flag("talked_to_kettle")
do advance_quest("quest_test")
Kettle: Done.
=> END

~ heroes
Kettle: Who is it?
if active_hero == "brute"
	Brute: Me.
=> END
"""


func _rig(first: StringName = &"brute", second: StringName = &"gunslinger") -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	var ids: Array[StringName] = [first, second]
	p.setup_party(ids)
	return p


func _resource() -> DialogueResource:
	return DialogueBox.manager().create_resource_from_text(SCRIPT) as DialogueResource


## Opens [param title] for [param p] and waits for the first line.
func _open(p: Player, title: String, ctx: DialogueContext = null,
		res: DialogueResource = null) -> DialogueBox:
	if ctx == null:
		ctx = DialogueContext.for_player(p, null)
	if res == null:
		res = _resource()
	var box := DialogueBox.open_for(p, res, title, ctx)
	box.auto_step = false
	await _until_ready(box)
	return box


func _until_ready(box: DialogueBox) -> void:
	for i: int in 30:
		if not box.is_loading():
			return
		await get_tree().process_frame


## Interact, then wait for whatever comes next.
func _interact(box: DialogueBox) -> void:
	box.press_interact()
	await _until_ready(box)


## Every line of the conversation (typing finished each time), choosing
## nothing. Returns "Speaker: text" lines.
func _read_all(box: DialogueBox) -> Array[String]:
	var out: Array[String] = []
	var guard: int = 0
	while box.is_open() and guard < 50:
		guard += 1
		out.append("%s: %s" % [box.speaker(), box.full_text()])
		box.press_dash()
		await _interact(box)
	return out


func _npc(dialogue: String = LAB_NPC, speaker: String = "Lab Tester") -> Talkable:
	var t: Talkable = auto_free(Talkable.new()) as Talkable
	t.npc_id = &"tester"
	t.speaker_name = speaker
	t.dialogue_file = dialogue
	add_child(t)
	t.set_process(false)
	t.global_position = ORIGIN + Vector2(0, -30)
	return t


# --- typing and controls ---

func test_the_line_types_at_forty_characters_per_second() -> void:
	var box: DialogueBox = await _open(_rig(), "start")
	assert_str(box.speaker()).is_equal("Kettle")
	assert_str(box.full_text()).is_equal("Twenty characters!!")
	assert_str(box.shown_text()).is_equal("")
	box.step(0.25)
	assert_str(box.shown_text()).is_equal("Twenty cha")
	box.step(0.25)
	assert_str(box.shown_text()).is_equal("Twenty characters!!")
	assert_bool(box.is_typing()).is_false()


func test_interact_finishes_the_typing_then_advances() -> void:
	var box: DialogueBox = await _open(_rig(), "start")
	box.step(0.1)
	await _interact(box)
	assert_str(box.full_text()).is_equal("Twenty characters!!")
	assert_bool(box.is_typing()).is_false()
	await _interact(box)
	assert_str(box.full_text()).is_equal("Second line.")
	assert_bool(box.is_typing()).is_true()


func test_dash_shows_the_rest_of_the_line_and_never_advances() -> void:
	var box: DialogueBox = await _open(_rig(), "start")
	box.press_dash()
	assert_str(box.shown_text()).is_equal("Twenty characters!!")
	box.press_dash()
	await _until_ready(box)
	assert_str(box.full_text()).is_equal("Twenty characters!!")


func test_the_last_interact_closes_the_box_and_frees_the_player() -> void:
	var p: Player = _rig()
	var box: DialogueBox = await _open(p, "start")
	assert_object(p.modal).is_same(box)
	var finished: Array[bool] = []
	box.finished.connect(func() -> void: finished.append(true))
	await _read_all(box)
	assert_bool(box.is_open()).is_false()
	assert_bool(p.has_modal()).is_false()
	assert_array(finished).has_size(1)


# --- choices ---

func test_choices_show_once_the_line_is_typed() -> void:
	var box: DialogueBox = await _open(_rig(), "choose")
	assert_array(box.choice_texts()).is_empty()
	box.press_dash()
	assert_array(box.choice_texts()).contains_exactly(["Left", "Right"])


func test_interact_picks_the_selected_choice() -> void:
	var box: DialogueBox = await _open(_rig(), "choose")
	box.press_dash()
	box.move(1)
	await _interact(box)
	assert_str(box.full_text()).is_equal("Went right.")


func test_the_first_choice_is_selected_and_moving_wraps() -> void:
	var box: DialogueBox = await _open(_rig(), "choose")
	box.press_dash()
	box.move(-1)
	assert_int(box.selected).is_equal(1)
	box.move(1)
	await _interact(box)
	assert_str(box.full_text()).is_equal("Went left.")


func test_a_choice_whose_condition_fails_is_hidden() -> void:
	var data := SaveData.new()
	data.set_flag(&"secret", true)
	var p: Player = _rig()
	var box: DialogueBox = await _open(p, "choose", DialogueContext.for_player(p, data))
	box.press_dash()
	assert_array(box.choice_texts()).contains_exactly(["Left", "Right", "Secret"])


# --- context ---

func test_set_flag_and_advance_quest_work_through_the_context() -> void:
	var data := SaveData.new()
	var p: Player = _rig()
	var box: DialogueBox = await _open(p, "mutate", DialogueContext.for_player(p, data))
	assert_str(box.full_text()).is_equal("Done.")
	assert_bool(data.flag(&"talked_to_kettle")).is_true()
	assert_int((data.quests[&"quest_test"] as Dictionary).stage).is_equal(0)


func test_the_context_reads_the_rigs_active_hero_and_party() -> void:
	var p: Player = _rig(&"vampire", &"brute")
	var ctx := DialogueContext.for_player(p, null)
	assert_str(ctx.active_hero).is_equal("vampire")
	assert_array(ctx.party).contains_exactly(["vampire", "brute"])


func test_hero_reaction_lines_show_only_for_the_active_hero() -> void:
	var brute_lines: Array[String] = await _read_all(await _open(_rig(&"brute"), "heroes"))
	assert_array(brute_lines).contains_exactly(["Kettle: Who is it?", "Brute: Me."])
	var gun_lines: Array[String] = await _read_all(await _open(_rig(&"gunslinger"), "heroes"))
	assert_array(gun_lines).contains_exactly(["Kettle: Who is it?"])


func test_the_lab_tester_answers_each_hero() -> void:
	var res: DialogueResource = load(LAB_NPC) as DialogueResource
	var expected: Dictionary = {
		&"brute": "Brute: I do not hold still.",
		&"gunslinger": "Gunslinger: Make it quick, I have bullets to bounce.",
		&"vampire": "Vampire: Do you have anything... thicker than tea?",
	}
	for hero: StringName in expected:
		var other: StringName = &"brute" if hero != &"brute" else &"gunslinger"
		var box: DialogueBox = await _open(_rig(hero, other), "start", null, res)
		var lines: Array[String] = await _read_all(box)
		assert_array(lines).contains([expected[hero]])
		for other_hero: StringName in expected:
			if other_hero != hero:
				assert_array(lines).not_contains([expected[other_hero]])


func test_the_lab_tester_remembers_you() -> void:
	var res: DialogueResource = load(LAB_NPC) as DialogueResource
	var data := SaveData.new()
	var p: Player = _rig()
	await _read_all(await _open(p, "start", DialogueContext.for_player(p, data), res))
	assert_bool(data.flag(&"lab_npc_met")).is_true()
	var again: Array[String] = await _read_all(
		await _open(p, "start", DialogueContext.for_player(p, data), res))
	assert_array(again).contains_exactly(["Lab Tester: Back again. The kettle still is not here."])


# --- rigs and Talkable ---

func test_the_box_opens_in_the_interacting_rigs_hud_only() -> void:
	var p1: Player = _rig()
	var p2: Player = auto_free(load(RIG).instantiate()) as Player
	p2.player_index = 2
	add_child(p2)
	p2.set_physics_process(false)
	var npc: Talkable = _npc()
	var box: DialogueBox = npc.interact(p2)
	box.auto_step = false
	await _until_ready(box)
	assert_object(box.get_parent()).is_same(p2.get_node("HUD"))
	assert_object(p2.modal).is_same(box)
	assert_bool(p1.has_modal()).is_false()


func test_talking_to_a_busy_npc_does_nothing() -> void:
	var p: Player = _rig()
	var npc: Talkable = _npc()
	var box: DialogueBox = npc.interact(p)
	await _until_ready(box)
	assert_object(npc.interact(p)).is_null()
	assert_bool(npc.is_talking()).is_true()


func test_the_talkable_reports_the_talk_when_it_ends() -> void:
	var p: Player = _rig()
	var npc: Talkable = _npc()
	var talked: Array[StringName] = []
	npc.talked.connect(func(id: StringName, _who: Player) -> void: talked.append(id))
	var box: DialogueBox = npc.interact(p)
	box.auto_step = false
	await _until_ready(box)
	assert_array(talked).is_empty()
	await _read_all(box)
	assert_array(talked).contains_exactly([&"tester"])
	assert_bool(npc.is_talking()).is_false()


func test_the_bubble_shows_over_whoever_speaks() -> void:
	var p: Player = _rig(&"brute")
	var npc: Talkable = _npc(LAB_NPC, "Lab Tester")
	var box: DialogueBox = npc.interact(p)
	box.auto_step = false
	await _until_ready(box)
	assert_str(box.speaker()).is_equal("Lab Tester")
	assert_bool(npc.talk_bubble.visible).is_true()
	assert_bool(p.talk_bubble.visible).is_false()
	await _interact(box)  # finish typing
	await _interact(box)  # the Brute answers
	assert_str(box.speaker()).is_equal("Brute")
	assert_bool(npc.talk_bubble.visible).is_false()
	assert_bool(p.talk_bubble.visible).is_true()
	await _read_all(box)
	assert_bool(npc.talk_bubble.visible).is_false()
	assert_bool(p.talk_bubble.visible).is_false()


func test_the_box_sits_at_the_bottom_of_the_screen() -> void:
	var box: DialogueBox = await _open(_rig(), "start")
	assert_float(box.anchor_top).is_equal(1.0)
	assert_float(box.anchor_bottom).is_equal(1.0)
	assert_float(box.offset_bottom).is_less(0.0)


func test_the_talkable_is_an_interactable_on_the_npcs_layer() -> void:
	var npc: Talkable = _npc()
	assert_int(npc.collision_layer).is_equal(CollisionLayers.NPCS)
	assert_bool(npc.is_in_group(&"interactables")).is_true()
	assert_bool(npc.is_in_group(&"poi")).is_true()


func test_the_prompt_shows_only_while_a_free_player_is_near() -> void:
	var p: Player = _rig()
	var npc: Talkable = _npc()
	npc.global_position = ORIGIN + Vector2(200, 0)
	npc.update_prompt()
	assert_bool(npc.is_prompt_showing()).is_false()
	npc.global_position = ORIGIN + Vector2(40, 0)
	npc.update_prompt()
	assert_bool(npc.is_prompt_showing()).is_true()
	var box: DialogueBox = npc.interact(p)
	await _until_ready(box)
	npc.update_prompt()
	assert_bool(npc.is_prompt_showing()).is_false()


func test_no_prompt_for_a_player_busy_in_a_menu() -> void:
	var p: Player = _rig()
	var other: Talkable = _npc()
	await _open(p, "start")
	var npc: Talkable = _npc()
	npc.global_position = ORIGIN + Vector2(40, 0)
	npc.update_prompt()
	assert_bool(npc.is_prompt_showing()).is_false()
	assert_bool(other.is_talking()).is_false()


func test_a_new_box_closes_the_one_already_open() -> void:
	var p: Player = _rig()
	var first: DialogueBox = await _open(p, "start")
	var closed: Array[bool] = []
	first.finished.connect(func() -> void: closed.append(true))
	var second: DialogueBox = await _open(p, "choose")
	assert_array(closed).has_size(1)
	assert_object(p.modal).is_same(second)
	assert_str(second.full_text()).is_equal("Left or right?")
