extends GdUnitTestSuite
## Slice 4 chunk 3 (plan section 2, section 3 rules 2 and 3) in play, in the
## Lab with a real GameState: a giver whose quest cannot start plays its
## "not now" title; F1's stand-in heroes open a hero-locked quest without
## joining the roster or the party; Pretend active changes the dialogue's
## hero and hero-only checks, not the body, the party or the save; the Lab
## Clerk's second errand runs end to end; a guarded prop waits for its
## cluster; a quest enemy counts for nothing and is gone after a rest
## unless its stage still runs; dialogue's choices set one flag.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const O := QuestStageDef.Objective
const H := preload("res://test/unit/quest_rules_test.gd")
const STANCE: StringName = &"quest_lab_stance"
const ERRAND: StringName = &"quest_lab_errand"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("quest_gate_%d" % Time.get_ticks_usec())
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


func _p1() -> Player:
	return _region().player(1)


func _lab(defs: Array = []) -> Region:
	_gs.new_game()
	if not defs.is_empty():
		var typed: Array[QuestDef] = []
		typed.assign(defs)
		_gs.set_quest_defs(typed)
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _panel() -> TuningPanel:
	return _region().get_node("TuningPanel") as TuningPanel


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


## Talks to [param npc] as player 1 to the end; returns every line shown.
func _talk(npc: Talkable) -> Array[String]:
	_p1().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p1())
	assert_object(box).is_not_null()
	box.auto_step = false
	var lines: Array[String] = []
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 80:
		if not ended.is_empty():
			break
		if box.line != null:
			var l: String = "%s: %s" % [box.line.character, box.line.text]
			if lines.is_empty() or lines[-1] != l:
				lines.append(l)
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


func _clerk() -> Talkable:
	return _region().get_node("LabClerk") as Talkable


func _dummy() -> Talkable:
	return _region().get_node("LabStanceDummy") as Talkable


## The Lab errand already done (as after its last stage).
func _errand_done() -> void:
	_gs.data.quests[ERRAND] = {"stage": 3, "done": true}
	_gs.data.set_flag(&"lab_errand_done", true)


# --- not now ---

func test_the_dummy_plays_not_now_until_its_quest_can_start() -> void:
	_lab()
	var ctx := DialogueContext.for_player(_p1(), _gs.data)
	_gs.wire_dialogue(ctx)
	assert_str(_dummy().title_for(ctx)).is_equal("not_now")
	_errand_done()
	assert_str(_dummy().title_for(ctx)).is_equal("not_now")
	_panel().recruit_standin(&"duelist")
	assert_str(_dummy().title_for(ctx)).is_equal("start")


func test_a_talkable_without_a_gated_quest_always_starts_at_its_title() -> void:
	_lab()
	var ctx := DialogueContext.for_player(_p1(), _gs.data)
	_gs.wire_dialogue(ctx)
	assert_str(_clerk().title_for(ctx)).is_equal("start")


func test_the_clerk_says_not_now_without_a_fencer() -> void:
	_lab()
	_errand_done()
	var lines: Array[String] = await _talk(_clerk())
	assert_bool(lines.any(func(l: String) -> bool: return l.contains("proper stance"))).is_true()
	assert_bool(_gs.quests.state.is_started(STANCE)).is_false()
	assert_array(_gs.errand_lines()).not_contains(["A Proper Stance: Show the fencing dummy a proper stance (the Duelist)."])


# --- the Lab Clerk's second errand ---

func test_the_second_errand_runs_with_a_stand_in_duelist() -> void:
	_lab()
	_errand_done()
	var party_before: Array[StringName] = _p1().party_ids()
	assert_bool(_panel().recruit_standin(&"duelist")).is_true()
	await _talk(_clerk())
	assert_int(_gs.quests.state.stage(STANCE)).is_equal(1)
	# The real hero cannot show the stance.
	await _talk(_dummy())
	assert_int(_gs.quests.state.stage(STANCE)).is_equal(1)
	# Pretend active: the Duelist.
	assert_str(String(_panel().cycle_pretend())).is_equal("duelist")
	await _talk(_dummy())
	assert_int(_gs.quests.state.stage(STANCE)).is_equal(2)
	var cores: int = _gs.wallet().cores
	await _talk(_clerk())
	assert_bool(_gs.quests.state.is_done(STANCE)).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	# The body, the party and the roster never changed.
	assert_array(_p1().party_ids()).is_equal(party_before)
	assert_array(_gs.data.roster).not_contains([&"duelist"])
	assert_bool(_on_disk().flag(&"standin_duelist")).is_true()
	assert_bool(_on_disk().flag(&"lab_stance_done")).is_true()


func test_the_stand_in_buttons_never_touch_the_roster_or_party() -> void:
	_lab()
	for hero: StringName in QuestGate.STANDIN_HEROES:
		assert_bool(_panel().recruit_standin(hero)).is_true()
		assert_bool(_panel().recruit_standin(hero)).is_false()
		assert_bool(_gs.quest_gate().is_recruited(hero)).is_true()
	assert_array(_gs.data.roster).is_equal(SaveData.STARTER_HEROES)
	assert_array(_gs.data.party).is_equal(SaveData.STARTER_HEROES)
	assert_bool(_panel().recruit_standin(&"vampire")).is_false()
	assert_object(_panel().standin_buttons.get(&"engineer")).is_not_null()


func test_pretend_active_reads_in_dialogue_and_checks_not_in_the_body_or_save() -> void:
	_lab()
	var real: StringName = _p1().active_hero_id()
	_gs.save()
	var before: String = SaveCodec.encode(_on_disk())
	_panel().cycle_pretend()
	_panel().cycle_pretend()
	assert_str(String(_gs.pretend_hero)).is_equal("engineer")
	assert_str(_panel().pretend_button.text).is_equal("Pretend active: engineer")
	var ctx := DialogueContext.for_player(_p1(), _gs.data)
	_gs.wire_dialogue(ctx)
	assert_str(ctx.active_hero).is_equal("engineer")
	assert_str(String(_gs.active_hero_for(_p1()))).is_equal("engineer")
	assert_str(String(_p1().active_hero_id())).is_equal(String(real))
	_gs.save()
	assert_str(SaveCodec.encode(_on_disk())).is_equal(before)
	_panel().cycle_pretend()
	_panel().cycle_pretend()
	assert_str(String(_gs.active_hero_for(_p1()))).is_equal(String(real))
	assert_str(_panel().pretend_button.text).is_equal("Pretend active: none")


func test_pretend_active_survives_a_continue_but_is_never_saved() -> void:
	_lab()
	_panel().cycle_pretend()
	_gs.save()
	assert_bool(FileAccess.get_file_as_string(_dir.path_join(SaveStore.FILE_NAME)).contains("duelist")).is_false()
	_gs.continue_game()
	assert_str(String(_gs.quest_gate().pretend_hero)).is_equal("duelist")


# --- guarded props ---

func _prop_quest() -> QuestDef:
	var hunt := QuestStageDef.new()
	hunt.objective = O.HAVE_ALL
	hunt.target_items = [&"jam", &"cabbage"]
	hunt.short_text = "Find the jam and the cabbage."
	return H.quest(&"props", [H.stage(O.TALK, &"giver"), hunt, H.stage(O.TALK, &"giver", "Back.")])


func _prop(item: StringName, guard: StringName) -> QuestProp:
	var p := QuestProp.new()
	p.item_id = item
	p.quest_id = &"props"
	p.stage = 1
	p.guard_cluster = guard
	p.position = _p1().position + Vector2(40, 0)
	_region().add_child(p)
	return p


func test_a_guarded_prop_waits_for_its_cluster_and_a_free_one_does_not() -> void:
	_lab([_prop_quest()])
	var jam: QuestProp = _prop(&"jam", &"c3")
	var cabbage: QuestProp = _prop(&"cabbage", &"")
	assert_bool(jam.is_showing()).is_false()
	_gs.quest_event(O.TALK, &"giver")
	jam.refresh()
	assert_bool(jam.is_showing()).is_true()
	assert_bool(jam.is_in_group(&"interactables")).is_true()
	assert_int(jam.interact(_p1())).is_equal(PropRules.Pick.GUARDED)
	assert_str(jam.last_stamp.text).is_equal(QuestProp.GUARDED_TEXT)
	assert_bool(_gs.has_key_item(&"jam")).is_false()
	_gs.clear_cluster(&"lab", &"c3", false)
	assert_int(jam.interact(_p1())).is_equal(PropRules.Pick.TAKEN)
	assert_bool(_gs.has_key_item(&"jam")).is_true()
	assert_bool(jam.visible).is_false()
	assert_int(cabbage.interact(_p1())).is_equal(PropRules.Pick.TAKEN)
	assert_int(_gs.quests.state.stage(&"props")).is_equal(2)
	assert_array(_on_disk().key_items).contains([&"jam", &"cabbage"])


func test_a_prop_whose_guard_is_already_cleared_is_free_at_once() -> void:
	_lab([_prop_quest()])
	_gs.clear_cluster(&"lab", &"c3", false)
	_gs.quest_event(O.TALK, &"giver")
	var jam: QuestProp = _prop(&"jam", &"c3")
	assert_bool(jam.is_free()).is_true()
	assert_int(jam.interact(_p1())).is_equal(PropRules.Pick.TAKEN)


func test_a_rest_puts_the_guard_back() -> void:
	_lab([_prop_quest()])
	_gs.quest_event(O.TALK, &"giver")
	_gs.clear_cluster(&"lab", &"c3", false)
	var jam: QuestProp = _prop(&"jam", &"c3")
	assert_bool(jam.is_free()).is_true()
	_region().rest_at(_region().campfire(WorldMap.LAB_CAMPFIRE))
	assert_bool(jam.is_free()).is_false()


# --- quest enemies ---

func _quest_walker(quest_id: StringName, stage: int) -> Enemy:
	var e: Enemy = (load("res://scenes/walker.tscn") as PackedScene).instantiate() as Enemy
	e.quest_enemy = quest_id != &""
	e.quest_id = quest_id
	e.quest_stage = stage
	e.position = _p1().position + Vector2(300, 0)
	_region().add_child(e)
	return e


## The Test Field (a combat region with a loot director).
func _field() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, WorldMap.TEST_FIELD_ENTRY_SPAWN)
	assert_object(_region().loot_director()).is_not_null()
	return _region()


func test_a_quest_enemy_adds_nothing_to_the_kill_count_or_loot() -> void:
	var r: Region = _field()
	var e: Enemy = _quest_walker(&"q", -1)
	assert_bool(e.counts_for_loot).is_false()
	assert_bool(e.is_in_group(Enemy.QUEST_ENEMY_GROUP)).is_true()
	var before: int = _gs.data.region(r.region_id).kill_count
	var fired: Array[int] = []
	r.loot_director().kill_recorded.connect(func(k: int, _d: Variant, _m: bool) -> void: fired.append(k))
	e.call(&"_die")
	assert_int(_gs.data.region(r.region_id).kill_count).is_equal(before)
	assert_array(fired).is_empty()


func test_a_counted_enemy_still_counts() -> void:
	var r: Region = _field()
	var e: Enemy = _quest_walker(&"", -1)
	assert_bool(e.counts_for_loot).is_true()
	var before: int = _gs.data.region(r.region_id).kill_count
	e.call(&"_die")
	assert_int(_gs.data.region(r.region_id).kill_count).is_equal(before + 1)


func test_a_rest_removes_quest_enemies_whose_stage_no_longer_runs() -> void:
	_lab([H.quest(&"q", [H.stage(O.TALK, &"giver"), H.stage(O.TALK, &"giver", "Fight."),
		H.stage(O.TALK, &"giver", "Back.")])])
	_gs.quest_event(O.TALK, &"giver")
	var running: Enemy = _quest_walker(&"q", 1)
	var any_stage: Enemy = _quest_walker(&"q", -1)
	var stale: Enemy = _quest_walker(&"q", 0)
	var orphan: Enemy = _quest_walker(&"other", -1)
	_region().rest_at(_region().campfire(WorldMap.LAB_CAMPFIRE))
	assert_bool(running.is_queued_for_deletion()).is_false()
	assert_bool(any_stage.is_queued_for_deletion()).is_false()
	assert_bool(stale.is_queued_for_deletion()).is_true()
	assert_bool(orphan.is_queued_for_deletion()).is_true()


# --- choices and counters in dialogue ---

func test_a_choice_sets_one_flag_per_quest() -> void:
	_lab()
	var ctx := DialogueContext.for_player(_p1(), _gs.data)
	_gs.wire_dialogue(ctx)
	ctx.choose("quest_death_and_taxes", "scrap", ["scrap", "intern"])
	assert_bool(ctx.chose("quest_death_and_taxes", "scrap")).is_true()
	ctx.choose("quest_death_and_taxes", "intern", ["scrap", "intern"])
	assert_bool(ctx.chose("quest_death_and_taxes", "scrap")).is_false()
	assert_bool(_gs.data.flag(&"choice_death_and_taxes_intern")).is_true()


func test_add_count_runs_a_count_stage_and_saves() -> void:
	var s := QuestStageDef.new()
	s.objective = O.COUNT
	s.target_id = &"lamps_lit"
	s.target_count = 2
	s.short_text = "Light."
	s.reward_cores = 1
	_lab([H.quest(&"lamps", [H.stage(O.TALK, &"giver"), s])])
	_gs.quest_event(O.TALK, &"giver")
	var cores: int = _gs.wallet().cores
	_gs.add_count(&"lamps_lit")
	assert_int(_on_disk().counter(&"lamps_lit")).is_equal(1)
	_gs.add_count(&"lamps_lit")
	assert_bool(_gs.quests.state.is_done(&"lamps")).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	var ctx := DialogueContext.for_player(_p1(), _gs.data)
	assert_int(ctx.counter("lamps_lit")).is_equal(2)


func test_the_context_reads_the_boss_and_stand_ins() -> void:
	_lab()
	var ctx := DialogueContext.for_player(_p1(), _gs.data)
	_gs.wire_dialogue(ctx)
	assert_bool(ctx.boss_beaten()).is_false()
	assert_bool(ctx.recruited("necromancer")).is_false()
	_gs.set_standin(&"necromancer")
	assert_bool(ctx.recruited("necromancer")).is_true()
	_gs.set_flag(&"boss_tax_collector_defeated")
	assert_bool(ctx.boss_beaten()).is_true()
