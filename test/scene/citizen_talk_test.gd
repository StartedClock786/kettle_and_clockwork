extends GdUnitTestSuite
## Talking to the citizens (user, 28 Dec 2026): a named [Citizen] has a Talk
## prompt, stands still and turns to the player until the talk is over, is not
## there to talk to while it runs or is indoors, and comes last when something
## else is in reach. Everybody says another line to each hero.

const RIG: String = "res://scenes/player_rig.tscn"
const DT: float = 1.0 / 60.0
const SELLER: StringName = &"citadel_citizen_03"
const HEROES: Dictionary = {"brute": "Brute", "gunslinger": "Gunslinger", "vampire": "Vampire"}


func after_test() -> void:
	Tuning.load_all()


func _citizen(points: Array[Vector2], indoors_first: bool = false) -> Citizen:
	var c: Citizen = auto_free(Citizen.new())
	c.citizen_id = SELLER
	c.speaker_name = "Eel-Monger"
	c.art_id = &"citizen_eel_seller"
	c.lines = PackedStringArray(["Morning."])
	for i: int in points.size():
		var stop := RoundStop.new()
		stop.position = points[i]
		stop.pause = 5.0
		stop.look = &"left"
		stop.indoors = indoors_first and i == 0
		c.add_child(stop)
	add_child(c)
	c.set_physics_process(false)
	c.set_process(false)
	return c


func _player(at: Vector2) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	# Placed before it enters: a citizen on the same spot would be pushed away.
	p.position = at
	add_child(p)
	p.set_physics_process(false)
	return p


func _tick(c: Citizen, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		c.process_tick(DT)


func test_in_a_talk_it_stands_still_and_turns_to_the_player() -> void:
	var p: Player = _player(Vector2(0, 40))
	var c: Citizen = _citizen([Vector2(400, 0), Vector2(0, 0)])
	_tick(c, 0.2)
	assert_bool(c.bubble.is_showing()).is_true()
	c.talk.update_prompt()
	assert_bool(c.talk.is_prompt_showing()).is_true()
	var box: DialogueBox = c.talk.interact(p)
	await await_idle_frame()
	assert_str(box.speaker()).is_equal("Eel-Monger")
	assert_bool(c.bubble.is_showing()).is_false()
	var at: Vector2 = c.global_position
	_tick(c, 2.0)
	c.update_sprite()
	assert_vector(c.global_position).is_equal(at)
	assert_str(c.body_sprite.facing).is_equal("down")
	box.close()
	_tick(c, 1.0)
	c.update_sprite()
	assert_float(c.global_position.x).is_greater(at.x + 40.0)
	assert_str(c.body_sprite.facing).is_equal("right")


func test_at_a_stop_it_looks_where_the_stop_says() -> void:
	_player(Vector2(0, 300))
	var c: Citizen = _citizen([Vector2.ZERO, Vector2(100, 0)])
	_tick(c, 0.1)
	c.update_sprite()
	assert_str(c.body_sprite.facing).is_equal("left")


func test_indoors_it_is_out_of_sight_and_cannot_be_talked_to() -> void:
	var p: Player = _player(Vector2(0, 40))
	var c: Citizen = _citizen([Vector2.ZERO, Vector2(200, 0)], true)
	var said: Array[String] = []
	c.line_said.connect(func(t: String) -> void: said.append(t))
	_tick(c, 1.0)
	assert_bool(c.is_indoors()).is_true()
	assert_float(c.modulate.a).is_equal(0.0)
	assert_object(c.talk.interact(p)).is_null()
	c.talk.update_prompt()
	assert_bool(c.talk.is_prompt_showing()).is_false()
	var before: int = said.size()
	_tick(c, 3.0)
	assert_int(said.size()).is_equal(before)
	_tick(c, 2.0)
	assert_bool(c.is_indoors()).is_false()
	assert_float(c.modulate.a).is_equal(1.0)
	assert_bool(c.talk.is_in_group(&"interactables")).is_true()


## A region just loaded (a hero leaving that very shop): whoever starts indoors
## is not seen fading out in front of the door.
func test_a_round_that_starts_indoors_is_out_of_sight_from_the_first_frame() -> void:
	_player(Vector2(0, 40))
	var c: Citizen = _citizen([Vector2.ZERO, Vector2(200, 0)], true)
	assert_bool(c.is_indoors()).is_true()
	assert_float(c.modulate.a).is_equal(0.0)
	assert_bool(c.talk.is_in_group(&"interactables")).is_false()
	for i: int in 60:
		c.process_tick(DT)
		assert_float(c.modulate.a).is_equal(0.0)
	assert_bool(c.bubble.is_showing()).is_false()


func test_talked_to_in_the_doorway_it_does_not_stay_see_through() -> void:
	var p: Player = _player(Vector2(0, 40))
	var c: Citizen = _citizen([Vector2.ZERO, Vector2(200, 0)], true)
	while c.is_indoors():
		c.process_tick(DT)
	_tick(c, 0.1)
	assert_float(c.modulate.a).is_between(0.1, 0.9)
	var box: DialogueBox = c.talk.interact(p)
	assert_bool(c.is_talking()).is_true()
	_tick(c, 0.5)
	assert_float(c.modulate.a).is_equal(1.0)
	box.close()


func test_while_it_runs_nobody_can_talk_to_it() -> void:
	var p: Player = _player(Vector2(0, 40))
	var c: Citizen = _citizen([Vector2.ZERO])
	_tick(c, 0.1)
	c.notice_hit(Vector2(50, 0))
	_tick(c, 0.1)
	assert_bool(c.is_scattering()).is_true()
	assert_object(c.talk.interact(p)).is_null()


func test_interact_picks_anything_else_in_reach_before_a_citizen() -> void:
	var p: Player = _player(Vector2.ZERO)
	var c: Citizen = _citizen([Vector2(5, 0)])
	c.global_position = Vector2(5, 0)
	var clerk: Talkable = auto_free(Talkable.new())
	clerk.dialogue_file = "res://dialogue/tax_clerk.dialogue"
	clerk.position = Vector2(25, 0)
	add_child(clerk)
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(p.try_interact()).is_true()
	assert_bool(clerk.is_talking()).is_true()
	assert_bool(c.is_talking()).is_false()
	clerk.box.close()
	clerk.remove_from_group(&"interactables")
	assert_bool(p.try_interact()).is_true()
	assert_bool(c.is_talking()).is_true()
	c.talk.box.close()


func test_it_can_be_talked_to_from_wherever_the_prompt_shows() -> void:
	var p: Player = _player(Vector2(0, 54))
	var c: Citizen = _citizen([Vector2.ZERO])
	for i: int in 3:
		await get_tree().physics_frame
	c.talk.update_prompt()
	assert_bool(c.talk.is_prompt_showing()).is_true()
	assert_bool(p.try_interact()).is_true()
	c.talk.box.close()


func test_everybody_says_another_line_to_each_hero() -> void:
	var res: DialogueResource = load(CitizenTalk.DIALOGUE) as DialogueResource
	var people: Array = res.titles.keys().filter(func(t: String) -> bool: return not t.ends_with(CitizenTalk.VISIT) and not t.ends_with(CitizenTalk.GLINT))
	assert_int(people.size()).is_equal(46)
	var greetings: Dictionary = {}
	for title: String in people:
		var seen: Array[String] = []
		for beaten: bool in [false, true]:
			for hero: String in HEROES:
				var data := SaveData.new()
				data.set_flag(QuestGate.BOSS_FLAG, beaten)
				var said: Array[DialogueLine] = await _run(res, title, DialogueContext.make(hero, data))
				var what: String = "%s %s" % [title, hero]
				assert_int(said.size()).override_failure_message(what).is_equal(3)
				assert_str(said[1].character).override_failure_message(what).is_equal(said[0].character)
				assert_str(said[2].character).override_failure_message(what).is_equal(HEROES[hero])
				if not beaten:
					assert_array(seen).override_failure_message(what).not_contains([said[1].text])
					seen.append(said[1].text)
				greetings[said[0].text] = true
	# Minnow's first words are the same before and after the Collector.
	assert_int(greetings.size()).is_equal(91)


## Beside the eel lady's door the two customers say one line, the same to every
## hero (Eel Lady Plan, part 3).
func test_the_eel_ladys_customers_have_a_line_for_her_door() -> void:
	var res: DialogueResource = load(CitizenTalk.DIALOGUE) as DialogueResource
	# The mud kid's, behind the stall's counter, has a test of its own.
	var visits: Array = res.titles.keys().filter(func(t: String) -> bool: return t.ends_with(CitizenTalk.VISIT) and not t.begins_with("citadel_citizen_01"))
	var lines: Dictionary = {
		"citadel_citizen_10_visit": "It's a real queue. I'm in it. I could cry.",
		"citadel_citizen_11_visit": "I came for eels. I have eels. I don't know what to do with my face."}
	assert_array(visits).contains_exactly_in_any_order(lines.keys())
	for title: String in lines:
		for hero: String in HEROES:
			var said: Array[DialogueLine] = await _run(res, title, DialogueContext.make(hero, SaveData.new()))
			assert_int(said.size()).is_equal(1)
			assert_str(said[0].text).is_equal(lines[title])


## The mud kid thanks for a glint in his own way at each stage (Mud Kid Plan, part
## 2), and tells his news before his usual lines.
func test_the_mud_kids_lines() -> void:
	var res: DialogueResource = load(CitizenTalk.DIALOGUE) as DialogueResource
	var data := SaveData.new()
	var thanks: Dictionary = {}
	for stage: int in [1, 2, 3]:
		data.mud_kid.stage = stage
		var ctx := DialogueContext.make("brute", data)
		var said: Array[DialogueLine] = await _run(res, "citadel_citizen_01" + CitizenTalk.GLINT, ctx)
		assert_int(said.size()).is_equal(1)
		thanks[said[0].text] = true
		assert_int((await _run(res, "citadel_citizen_01", ctx)).size()).is_equal([3, 5, 5][stage - 1])
		assert_int((await _run(res, "citadel_citizen_01", ctx)).size()).is_equal(3)
	assert_int(thanks.size()).is_equal(3)


## At work (part 3): thanks of their own, his news once, the line the user chose for
## stage 5 behind the counter, and who paid the IOU.
func test_the_mud_kids_lines_at_work() -> void:
	var res: DialogueResource = load(CitizenTalk.DIALOGUE) as DialogueResource
	var stall: String = "citadel_citizen_01" + CitizenTalk.VISIT
	var texts := func(title: String, data: SaveData) -> Array:
		return (await _run(res, title, DialogueContext.make("brute", data))).map(func(l: DialogueLine) -> String: return l.text)
	for paid: bool in [false, true]:
		var data := SaveData.new()
		data.eel_lady.stage = 4
		data.mud_kid.stage = 3
		assert_array(await texts.call(stall, data)).contains(["She asked if I can count. I can count eels."])
		assert_array(await texts.call("citadel_citizen_01" + CitizenTalk.GLINT, data)).has_size(1)
		data.mud_kid.iou_paid = paid
		data.mud_kid.stage = 4
		var said: Array = await texts.call(stall, data)
		assert_bool(said.has("Paid it. All of it. I kept the paper.")).is_equal(not paid)
		assert_bool(said.has("We've got a house. It's got a door. Minnow keeps opening it.")).is_true()
		assert_array(await texts.call(stall, data)).has_size(3)
		assert_array(await texts.call("citadel_citizen_01" + CitizenTalk.GLINT, data)) \
			.is_equal(["Brass! I don't dig any more. I still look, though."])
		data.mud_kid.stage = 5
		assert_str((await texts.call(stall, data))[0]).is_equal("I'm in charge up here. She checks twice a day.")


func _run(res: DialogueResource, title: String, ctx: DialogueContext) -> Array[DialogueLine]:
	var out: Array[DialogueLine] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 20:
		out.append(line)
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	return out
