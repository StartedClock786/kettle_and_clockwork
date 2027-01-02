extends GdUnitTestSuite
## Slice 4 chunk 4 (plan section 4.4): the city after the boss. Crier
## Pettibone appears only after the boss, walks the Grand Stair, calls each
## phase change once and moves to his bench after *Overtime*, when the bells
## take over. Every citizen, keeper and story NPC has an after-boss line that
## only shows after the boss (dialogue run per hero). The Whipple reveal
## plays once, and the coachmen admit to being seven from then on. F1 Beat
## the boss.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
const KEEPERS: String = "res://dialogue/citadel_interiors.dialogue"
const RESCUE: String = "res://dialogue/vampire_rescue.dialogue"
const CLERK: String = "res://dialogue/tax_clerk.dialogue"
const PETTIBONE: String = "res://dialogue/pettibone.dialogue"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("after_boss_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _citadel() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	return _region()


func _crier() -> Crier:
	return _region().get_node("Pettibone") as Crier


func _beat_boss() -> void:
	(_region().get_node("TuningPanel") as TuningPanel).beat_boss()


func _step(node: Node, seconds: float, tick: float = 1.0 / 30.0) -> void:
	var t: float = 0.0
	while t < seconds:
		node.call(&"step", tick)
		t += tick


## Every line of [param title] in [param file] for [param ctx].
func _run(file: String, title: String, ctx: DialogueContext) -> Array[String]:
	var res: DialogueResource = load(file) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	return out


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


func _boss(data: SaveData) -> SaveData:
	data.set_flag(QuestGate.BOSS_FLAG, true)
	return data


## The lines [param after] has that [param before] has not.
func _new_lines(before: Array[String], after: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for l: String in after:
		if not before.has(l):
			out.append(l)
	return out


# --- Crier Pettibone ---

func test_pettibone_is_not_in_the_city_before_the_boss() -> void:
	_citadel()
	var c: Crier = _crier()
	assert_bool(c.shown).is_false()
	assert_bool(c.visible).is_false()
	assert_bool(c.is_in_group(&"interactables")).is_false()
	assert_bool(c.is_in_group(&"poi")).is_false()
	# He calls nothing either.
	_gs.set_phase(DayPhase.NIGHT)
	assert_int(c.calls).is_equal(0)
	assert_int(c.bongs).is_equal(0)


func test_pettibone_appears_after_the_boss_and_walks_the_grand_stair() -> void:
	_citadel()
	var c: Crier = _crier()
	c.auto_step = false
	_beat_boss()
	c.step(0.0)
	assert_bool(c.shown).is_true()
	assert_bool(c.visible).is_true()
	assert_bool(c.is_in_group(&"interactables")).is_true()
	assert_vector(c.walk_from).is_equal(Vector2(5700, 4700))
	assert_vector(c.walk_to).is_equal(Vector2(5700, 2500))
	var seen_top: bool = false
	var seen_bottom: bool = false
	var stair := Rect2(5632, 720, 256, 7380)
	for i: int in 600:
		c.step(0.5)
		assert_bool(stair.has_point(c.global_position)) \
				.override_failure_message("off the stair at %s" % c.global_position).is_true()
		assert_float(c.global_position.y).is_between(2500.0, 4700.0)
		seen_top = seen_top or c.global_position.is_equal_approx(c.walk_to)
		seen_bottom = seen_bottom or (seen_top and c.global_position.is_equal_approx(c.walk_from))
	assert_bool(seen_top).is_true()
	assert_bool(seen_bottom).is_true()


func test_pettibone_is_there_when_the_city_loads_after_the_boss() -> void:
	_gs.new_game()
	_gs.data.set_flag(QuestGate.BOSS_FLAG, true)
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var c: Crier = _crier()
	assert_bool(c.shown).is_true()
	assert_bool(c.is_in_group(&"interactables")).is_true()
	assert_vector(c.global_position).is_equal(c.walk_from)


func test_pettibone_calls_each_phase_change_once_for_players_within_400() -> void:
	_citadel()
	var c: Crier = _crier()
	c.auto_step = false
	_beat_boss()
	c.step(0.0)
	var p: Player = _region().player(1)
	p.global_position = c.global_position + Vector2(390, 0)
	_gs.set_phase(DayPhase.NIGHT)
	assert_int(c.calls).is_equal(1)
	assert_str(c.bubble.text).is_equal("NIGHT!")
	_gs.set_phase(DayPhase.NIGHT)  # no change, no call
	assert_int(c.calls).is_equal(1)
	_gs.set_phase(DayPhase.DAY)
	assert_int(c.calls).is_equal(2)
	assert_str(c.bubble.text).is_equal("DAY!")
	# Nobody within 400 px: nobody hears it.
	c.bubble.clear()
	p.global_position = c.global_position + Vector2(420, 0)
	_gs.set_phase(DayPhase.NIGHT)
	assert_int(c.calls).is_equal(2)
	assert_bool(c.bubble.is_showing()).is_false()
	assert_int(c.bongs).is_equal(0)


func test_after_overtime_he_sleeps_on_his_bench_and_the_bells_ring() -> void:
	_citadel()
	var c: Crier = _crier()
	c.auto_step = false
	_beat_boss()
	c.step(1.0)
	_gs.data.quests[ResidentRules.OVERTIME_QUEST] = {"stage": 4, "done": true}
	c.step(1.0)
	assert_bool(c.asleep).is_true()
	assert_vector(c.global_position).is_equal(c.bench)
	assert_bool(Rect2(5200, 3440, 1120, 320).has_point(c.bench)).is_true()
	_step(c, 20.0)
	assert_vector(c.global_position).is_equal(c.bench)
	var p: Player = _region().player(1)
	p.global_position = c.global_position
	_gs.set_phase(DayPhase.NIGHT)
	assert_int(c.calls).is_equal(0)
	assert_int(c.bongs).is_equal(1)
	assert_str(c.last_call).is_equal(Crier.BONG)
	var bong: WorldStamp = null
	for node: Node in _region().get_children():
		if node is WorldStamp and (node as WorldStamp).text == Crier.BONG:
			bong = node as WorldStamp
	assert_object(bong).is_not_null()
	var tally: Node2D = _region().get_node("GreatTally") as Node2D
	assert_float(absf(bong.global_position.x - tally.global_position.x)).is_less(1.0)
	_gs.set_phase(DayPhase.DAY)
	assert_int(c.bongs).is_equal(2)


func test_pettibones_dialogue_runs_for_every_hero_before_and_after_overtime() -> void:
	for hero: String in HEROES:
		for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
			var data: SaveData = _boss(SaveData.new())
			data.time_phase = phase
			var lines: Array[String] = await _run(PETTIBONE, "start", _ctx(hero, data))
			assert_str(lines[0]).starts_with("Pettibone: " + ("Niiight" if phase == DayPhase.NIGHT else "Daaay"))
			var own: Array = lines.filter(func(l: String) -> bool:
				return l.begins_with(hero.capitalize() + ":"))
			assert_array(own).has_size(1)
		var done: SaveData = _boss(SaveData.new())
		done.quests[ResidentRules.OVERTIME_QUEST] = {"stage": 4, "done": true}
		var asleep: Array[String] = await _run(PETTIBONE, "start", _ctx(hero, done))
		assert_array(asleep).has_size(1)
		assert_str(asleep[0]).contains("Zzz")


# --- after-boss lines ---

func test_every_citizen_has_one_after_boss_line_that_only_shows_after_the_boss() -> void:
	_citadel()
	var citizens: Array[Node] = get_tree().get_nodes_in_group(&"citizens")
	var count: int = 0
	var lines_seen: Dictionary = {}
	for node: Node in citizens:
		var c: Citizen = node as Citizen
		if c == null or not _region().is_ancestor_of(c):
			continue
		count += 1
		assert_int(c.after_boss_lines.size()).override_failure_message(String(c.citizen_id)).is_equal(1)
		var after: String = c.after_boss_lines[0]
		assert_bool(c.lines.has(after)).is_false()
		assert_bool(c.current_lines().has(after)).override_failure_message(String(c.citizen_id)).is_false()
		lines_seen[after] = true
	# 39 by day and Minnow; chunk 17's six night citizens have their own lines too.
	assert_int(count).is_equal(46)
	assert_int(lines_seen.size()).is_equal(46)
	_beat_boss()
	for node: Node in citizens:
		var c: Citizen = node as Citizen
		if c == null or not _region().is_ancestor_of(c):
			continue
		assert_str(c.current_lines()[0]).is_equal(c.after_boss_lines[0])
		for l: String in c.lines:
			assert_bool(c.current_lines().has(l)).is_true()


func test_a_citizen_says_its_after_boss_line_to_a_passing_player() -> void:
	_citadel()
	_beat_boss()
	var c: Citizen = null
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		# Not one whose day begins behind a door.
		if _region().is_ancestor_of(node) and not (node as Citizen).is_indoors():
			c = node as Citizen
			break
	var said: Array[String] = []
	c.line_said.connect(func(t: String) -> void: said.append(t))
	_region().player(1).global_position = c.global_position + Vector2(10, 0)
	for i: int in 30:
		c.process_tick(1.0 / 30.0)
	assert_array(said).is_not_empty()
	assert_str(said[0]).is_equal(c.after_boss_lines[0])


func test_every_keeper_has_an_after_boss_line_only_after_the_boss() -> void:
	var res: DialogueResource = load(KEEPERS) as DialogueResource
	assert_int(res.titles.size()).is_equal(24)
	for title: String in res.titles:
		var first: Dictionary = {}
		for hero: String in HEROES:
			var before: Array[String] = await _run(KEEPERS, title, _ctx(hero, SaveData.new()))
			var after: Array[String] = await _run(KEEPERS, title, _ctx(hero, _boss(SaveData.new())))
			var extra: Array[String] = _new_lines(before, after)
			assert_array(extra).override_failure_message("%s %s" % [title, hero]).has_size(1)
			assert_str(after[0]).override_failure_message(title).is_equal(extra[0])
			# The keeper says it (the same speaker as the shop's first line).
			assert_str(extra[0].get_slice(":", 0)).is_equal(before[0].get_slice(":", 0))
			first[extra[0]] = true
		# The same line whoever is active.
		assert_int(first.size()).override_failure_message(title).is_equal(1)


## Story NPCs (and the quest givers whose quest has not started): file,
## title, the save state their talk happens in, the speaker.
const STORY: Array = [
	["res://dialogue/tax_clerk.dialogue", "start", "kept", "Gate Clerk"],
	["res://dialogue/vampire_rescue.dialogue", "miller", "none", "Miller"],
	["res://dialogue/vampire_rescue.dialogue", "miller", "mid", "Miller"],
	["res://dialogue/vampire_rescue.dialogue", "miller", "done", "Miller"],
	["res://dialogue/vampire_rescue.dialogue", "customs_clerk", "none", "Customs Clerk"],
	["res://dialogue/vampire_rescue.dialogue", "customs_clerk", "done", "Customs Clerk"],
	["res://dialogue/vampire_rescue.dialogue", "falls", "none", "Voice"],
	["res://dialogue/vampire_rescue.dialogue", "cell", "cell", "Countess"],
	# Slice 4 chunk 6: Collateral's people (Edmund is a giver: his line comes
	# first before his quest starts as well).
	["res://dialogue/citadel/collateral.dialogue", "edmund", "none", "Edmund"],
	["res://dialogue/citadel/collateral.dialogue", "edmund", "c_ward", "Edmund"],
	["res://dialogue/citadel/collateral.dialogue", "edmund", "c_done", "Edmund"],
	["res://dialogue/citadel/collateral.dialogue", "matron", "none", "Matron"],
	["res://dialogue/citadel/collateral.dialogue", "matron", "c_ward", "Matron"],
	["res://dialogue/citadel/collateral.dialogue", "matron", "c_done", "Matron"],
	["res://dialogue/citadel/collateral.dialogue", "ivy", "none", "Ivy"],
	["res://dialogue/citadel/collateral.dialogue", "ivy", "c_window", "Ivy"],
	# Chunk 7: Pending Deceased's people (Pendleworth is a giver: his line
	# comes only before his quest starts; Mrs. Higgle has one always).
	["res://dialogue/citadel/pending_deceased.dialogue", "pendleworth", "none", "Pendleworth"],
	["res://dialogue/citadel/pending_deceased.dialogue", "higgle", "none", "Mrs. Higgle"],
	["res://dialogue/citadel/pending_deceased.dialogue", "higgle", "p_chain", "Mrs. Higgle"],
	["res://dialogue/citadel/pending_deceased.dialogue", "higgle", "p_done", "Mrs. Higgle"],
	# Chunk 8: Off With His Head's giver (Dimble: his line comes only before
	# his quest starts, as Pendleworth's).
	["res://dialogue/citadel/off_with_his_head.dialogue", "dimble", "none", "Dimble"],
	# Chunk 9: Kill #34's people (Nell is a giver: her line comes only before
	# her quest starts, waiting or offering it; the orderly and the
	# Quartermaster have one always).
	["res://dialogue/citadel/kill_34.dialogue", "nell_waiting", "none", "Nell"],
	["res://dialogue/citadel/kill_34.dialogue", "nell", "none", "Nell"],
	["res://dialogue/citadel/kill_34.dialogue", "orderly", "none", "Orderly"],
	["res://dialogue/citadel/kill_34.dialogue", "quartermaster", "none", "Quartermaster"],
	# Chunk 10: Death and Taxes' giver (the Reaper: his line comes only
	# before his quest starts, as Dimble's).
	["res://dialogue/citadel/death_and_taxes.dialogue", "reaper", "none", "Reaper"],
	# Chunk 11: The Glorious Heritage Tour's giver (Dossie: her line comes
	# only before her quest starts, as the Reaper's).
	["res://dialogue/citadel/heritage_tour.dialogue", "dossie", "none", "Dossie"],
	# Chunk 12: Light Tax's Old Hettie (not a giver: hers comes always).
	["res://dialogue/citadel/light_tax.dialogue", "hettie", "none", "Old Hettie"],
	["res://dialogue/citadel/light_tax.dialogue", "hettie", "l_pieces", "Old Hettie"],
	["res://dialogue/citadel/light_tax.dialogue", "hettie", "l_done", "Old Hettie"],
	# Chunk 13: En Garde, En Gaol's giver (Florian: his line comes only
	# before his quest starts, in his offer and in his "not now") and Herald
	# Trumpington (always).
	["res://dialogue/citadel/en_garde.dialogue", "florian_waiting", "none", "Florian"],
	["res://dialogue/citadel/en_garde.dialogue", "florian", "none", "Florian"],
	["res://dialogue/citadel/en_garde.dialogue", "herald", "none", "Herald"],
	["res://dialogue/citadel/en_garde.dialogue", "herald", "e_bouts", "Herald"],
	["res://dialogue/citadel/en_garde.dialogue", "herald", "e_done", "Herald"],
	# Chunk 14: The Skeleton in the Closet's giver (Mortimer: his line comes
	# only before his quest starts, in his offer and in his "not now"; in
	# the ballroom once the quest is done), Lord Pompington and the Duchess
	# (always).
	["res://dialogue/citadel/skeleton_closet.dialogue", "mortimer_waiting", "none", "Mortimer"],
	["res://dialogue/citadel/skeleton_closet.dialogue", "mortimer", "none", "Mortimer"],
	["res://dialogue/citadel/skeleton_closet.dialogue", "mortimer_gala", "s_done", "Mortimer"],
	["res://dialogue/citadel/skeleton_closet.dialogue", "lord_pompington", "none", "Lord Pompington"],
	["res://dialogue/citadel/skeleton_closet.dialogue", "lord_pompington", "s_reunion", "Lord Pompington"],
	["res://dialogue/citadel/skeleton_closet.dialogue", "lord_pompington", "s_done", "Lord Pompington"],
	["res://dialogue/citadel/skeleton_closet.dialogue", "duchess", "none", "Duchess Velveteen"],
	["res://dialogue/citadel/skeleton_closet.dialogue", "duchess", "s_done", "Duchess Velveteen"],
	# Chunk 18: the Head Cook in the Castle Kitchens (always).
	["res://dialogue/citadel/off_with_his_head.dialogue", "kitchen_cook", "none", "Head Cook"],
	["res://dialogue/citadel/off_with_his_head.dialogue", "kitchen_cook", "h_props", "Head Cook"],
	["res://dialogue/citadel/off_with_his_head.dialogue", "kitchen_cook", "h_done", "Head Cook"],
]


## A fresh save in state [param kind] ([constant STORY]).
func _state(kind: String) -> SaveData:
	var data := SaveData.new()
	match kind:
		"kept":
			data.set_flag(&"appointment_kept", true)
		"mid":
			data.quests[&"quest_vampire_rescue"] = {"stage": 2, "done": false}
		"done":
			data.quests[&"quest_vampire_rescue"] = {"stage": 9, "done": true}
		"cell":
			data.quests[&"quest_vampire_rescue"] = {"stage": 6, "done": false}
		"started":
			data.quests[&"quest_vampire_rescue"] = {"stage": 1, "done": false}
		"c_ward":
			data.quests[Collateral.QUEST] = {"stage": Collateral.WARD_STAGE, "done": false}
		"c_window":
			data.quests[Collateral.QUEST] = {"stage": Collateral.WINDOW_STAGE, "done": false}
		"c_done":
			data.quests[Collateral.QUEST] = {"stage": Collateral.STAGE_COUNT, "done": true}
			data.set_flag(Collateral.LEFT_FLAG, true)
			data.set_flag(&"choice_collateral_tell", true)
		"p_chain":
			data.quests[PendingDeceased.QUEST] = {"stage": PendingDeceased.CHAIN_STAGE, "done": false}
		"p_done":
			data.quests[PendingDeceased.QUEST] = {"stage": PendingDeceased.STAGE_COUNT, "done": true}
		"h_props":
			data.quests[OffWithHisHead.QUEST] = {"stage": OffWithHisHead.PROPS_STAGE, "done": false}
		"h_done":
			data.quests[OffWithHisHead.QUEST] = {"stage": OffWithHisHead.STAGE_COUNT, "done": true}
			data.set_flag(&"choice_off_with_his_head_paperwork", true)
		"l_pieces":
			data.quests[LightTax.QUEST] = {"stage": LightTax.PIECES_STAGE, "done": false}
		"l_done":
			data.quests[LightTax.QUEST] = {"stage": LightTax.STAGE_COUNT, "done": true}
			data.set_flag(LightTax.ROW_LIT, true)
		"e_bouts":
			data.quests[EnGarde.QUEST] = {"stage": EnGarde.BOUTS_STAGE, "done": false}
			data.set_counter(EnGarde.BOUTS, 2)
		"e_done":
			data.quests[EnGarde.QUEST] = {"stage": EnGarde.STAGE_COUNT, "done": true}
			data.set_flag(EnGarde.route_flag(EnGarde.CROWD), true)
		"s_reunion":
			data.quests[SkeletonCloset.QUEST] = {"stage": SkeletonCloset.REUNION_STAGE, "done": false}
			data.set_flag(SkeletonCloset.route_flag(SkeletonCloset.MAKEOVER), true)
		"s_done":
			data.quests[SkeletonCloset.QUEST] = {"stage": SkeletonCloset.STAGE_COUNT, "done": true}
			data.set_flag(SkeletonCloset.route_flag(SkeletonCloset.DELIVERY), true)
	return data


func test_every_story_npc_has_an_after_boss_line_only_after_the_boss() -> void:
	for row: Array in STORY:
		var file: String = row[0]
		var title: String = row[1]
		var kind: String = row[2]
		var speaker: String = row[3]
		for hero: String in HEROES:
			var before: Array[String] = await _run(file, title, _ctx(hero, _state(kind)))
			var after: Array[String] = await _run(file, title, _ctx(hero, _boss(_state(kind))))
			var extra: Array[String] = _new_lines(before, after)
			assert_array(extra).override_failure_message("%s %s %s" % [title, kind, hero]).has_size(1)
			assert_str(extra[0]).starts_with(speaker + ": ")


func test_edmunds_after_boss_line_comes_first_before_his_quest_starts() -> void:
	for hero: String in HEROES:
		var after: Array[String] = await _run("res://dialogue/citadel/collateral.dialogue", "edmund",
			_ctx(hero, _boss(_state("none"))))
		assert_str(after[0]).starts_with("Edmund: The Collector's beaten")
		assert_str(after[1]).starts_with("Edmund: Morning.")


func test_pendleworths_after_boss_line_comes_first_only_before_his_quest_starts() -> void:
	for hero: String in HEROES:
		var after: Array[String] = await _run("res://dialogue/citadel/pending_deceased.dialogue",
			"pendleworth", _ctx(hero, _boss(_state("none"))))
		assert_str(after[0]).starts_with("Pendleworth: The Collector's beaten")
		var later: Array[String] = await _run("res://dialogue/citadel/pending_deceased.dialogue",
			"pendleworth", _ctx(hero, _boss(_state("p_chain"))))
		assert_bool(later.any(func(l: String) -> bool: return l.contains("Collector's beaten"))).is_false()


func test_dimbles_after_boss_line_comes_first_only_before_his_quest_starts() -> void:
	for hero: String in HEROES:
		var after: Array[String] = await _run("res://dialogue/citadel/off_with_his_head.dialogue",
			"dimble", _ctx(hero, _boss(_state("none"))))
		assert_str(after[0]).starts_with("Dimble: The Collector's beaten")
		assert_str(after[1]).starts_with("Dimble: *A huge man")
		for kind: String in ["h_props", "h_done"]:
			var later: Array[String] = await _run("res://dialogue/citadel/off_with_his_head.dialogue",
				"dimble", _ctx(hero, _boss(_state(kind))))
			assert_bool(later.any(func(l: String) -> bool: return l.contains("Collector's beaten"))) \
				.override_failure_message(kind).is_false()


func test_the_falls_voice_gets_an_after_boss_first_line_only_before_his_quest_starts() -> void:
	for hero: String in ["brute", "gunslinger"]:
		var after: Array[String] = await _run(RESCUE, "falls", _ctx(hero, _boss(_state("none"))))
		assert_str(after[0]).contains("audited the Tax Lord")
		var later: Array[String] = await _run(RESCUE, "falls", _ctx(hero, _boss(_state("started"))))
		assert_bool(later.any(func(l: String) -> bool: return l.contains("audited the Tax Lord"))).is_false()


# --- the Whipple reveal ---

func _lower_bridge() -> Drawbridge:
	var bridge: Drawbridge = _region().get_node("Drawbridge") as Drawbridge
	_gs.set_flag(Drawbridge.CITADEL_FLAG)
	bridge.refresh()
	return bridge


func test_the_whipples_line_up_and_wave_once_when_the_bridge_lowers() -> void:
	_citadel()
	var reveal: WhippleReveal = _region().get_node("WhippleReveal") as WhippleReveal
	reveal.auto_step = false
	assert_bool(reveal.playing).is_false()
	assert_bool(reveal.visible).is_false()
	var bridge: Drawbridge = _lower_bridge()
	assert_bool(bridge.is_lowering()).is_true()
	assert_bool(reveal.playing).is_true()
	assert_int(reveal.plays).is_equal(1)
	assert_int(WhippleReveal.NAMES.size()).is_equal(7)
	var keeper: Node2D = _region().get_node("BridgeKeeper") as Node2D
	assert_float(reveal.global_position.distance_to(keeper.global_position)).is_less(400.0)
	assert_bool(_gs.data.flag(ResidentRules.WHIPPLE_REVEAL_FLAG)).is_true()
	assert_bool(SaveStore.new(_dir).read().data.flag(ResidentRules.WHIPPLE_REVEAL_FLAG)).is_true()
	# It lasts the lowering scene, then they are gone.
	_step(reveal, Drawbridge.LOWER_TIME)
	assert_bool(reveal.playing).is_true()
	_step(reveal, reveal.show_time - Drawbridge.LOWER_TIME + 0.1)
	assert_bool(reveal.playing).is_false()
	assert_bool(reveal.visible).is_false()
	# Once only.
	reveal.on_lowering_started()
	assert_int(reveal.plays).is_equal(1)


func test_no_reveal_when_the_city_loads_with_the_bridge_down() -> void:
	_gs.new_game()
	_gs.data.set_flag(Drawbridge.CITADEL_FLAG, true)
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var reveal: WhippleReveal = _region().get_node("WhippleReveal") as WhippleReveal
	assert_bool((_region().get_node("Drawbridge") as Drawbridge).is_lowered()).is_true()
	assert_bool(reveal.playing).is_false()
	assert_int(reveal.plays).is_equal(0)


func test_coachmen_admit_there_are_seven_once_the_bridge_is_down() -> void:
	_citadel()
	var coachmen: Array[Coachman] = []
	for node: Node in get_tree().get_nodes_in_group(&"coachmen"):
		if _region().is_ancestor_of(node):
			coachmen.append(node as Coachman)
	assert_int(coachmen.size()).is_equal(7)
	for c: Coachman in coachmen:
		assert_bool(c.admits_seven()).is_false()
		assert_str(c.greeting_text()).not_contains("seven of us")
	_lower_bridge()
	for c: Coachman in coachmen:
		assert_bool(c.admits_seven()).is_true()
		assert_str(c.greeting_text()).contains("seven of us")
		var lines: Array[String] = await _run_text(c.greeting_text(), c.first_name)
		assert_str(lines[-1]).is_equal("%s: Yes, there are seven of us. Mother liked a matching set." % c.first_name)
	# The travel menu still opens, with his admission in a bubble.
	var c0: Coachman = coachmen[0]
	c0.stop().unlock()
	var p: Player = _region().player(1)
	c0.interact(p)
	assert_object(p.modal).is_instanceof(CarriageMenu)
	assert_str(c0.seven_bubble().text).is_equal("%s, one of seven. At your service." % c0.first_name)


func _run_text(text: String, _first: String) -> Array[String]:
	var res: DialogueResource = DialogueBox.manager().create_resource_from_text(text) as DialogueResource
	var out: Array[String] = []
	var ctx := DialogueContext.make("brute")
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, "start", [ctx])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	return out


# --- F1 ---

func test_f1_beat_the_boss_sets_the_flag_and_gives_the_seal_once() -> void:
	_citadel()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_str(panel.beat_boss_button.text).is_equal("Beat the boss")
	assert_bool(panel.beat_boss()).is_true()
	assert_bool(_gs.data.flag(BossArena.DEFEATED_FLAG)).is_true()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()
	assert_bool(SaveStore.new(_dir).read().data.flag(BossArena.DEFEATED_FLAG)).is_true()
	assert_bool(panel.beat_boss()).is_false()
	# The Tally stops as it does when he falls.
	var tally: GreatTally = _region().get_node("GreatTally") as GreatTally
	tally.refresh()
	assert_bool(tally.stopped).is_true()


func test_f1_beat_the_boss_gives_no_seal_once_the_bridge_is_down() -> void:
	_gs.new_game()
	_gs.data.set_flag(Drawbridge.CITADEL_FLAG, true)
	_router.start_game()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_bool(panel.beat_boss()).is_true()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_false()
