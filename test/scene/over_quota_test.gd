extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 12, chunk 16 tests): *Over
## Quota* in a small region built in code, with a real GameState. Covered:
## Horace waits beside the Campfire only after a rest in the first poop's
## region (any region); he is there again when the region loads; the
## invoice's TALK starts the quest; the piglets from the return stage; he
## waddles off once the quest is done and a region loaded after has no
## Horace. Each audition pen places its guards (three Walkers, a Clockwork
## Sentry, a Digger) only while the auditions stage runs, as quest enemies
## of that stage; each guard fight happens once: all down frees the
## candidate (saved, "FREED") and no guard is placed again, also after a
## reload; the sheep shows tied up while guarded, the mule and the mole
## only once freed; a candidate talks only once freed, and its talk is its
## audition (counted, stamped) before it trots off.
##
## Nodes' own processing is off where it matters; the test drives ticks.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const O := QuestStageDef.Objective
const FIRE: StringName = &"field"
const FAR: Vector2 = Vector2(900, 460)

var _dir: String
var _gs: Node
var _region: Region
var _fire: Campfire
var _pen: AuditionPen


func before_test() -> void:
	_dir = create_temp_dir("over_quota_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## A region [param region_id] with a Campfire [constant FIRE] and, with
## [param pen_kind] 0 to 2, an audition pen of that kind.
func _build(region_id: StringName = &"test_field", pen_kind: int = -1) -> Region:
	var r := Region.new()
	r.name = "Region"
	r.region_id = region_id
	r.is_combat_region = true
	r.cols = 30
	r.rows = 16
	r.game_state = _gs
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	r.add_child(ground)
	var director := LootDirector.new()
	director.name = "LootDirector"
	director.auto_step = false
	r.add_child(director)
	_fire = Campfire.new()
	_fire.name = "Campfire"
	_fire.campfire_id = FIRE
	_fire.position = Vector2(200, 200)
	r.add_child(_fire)
	_pen = null
	if pen_kind >= 0:
		_pen = AuditionPen.new()
		_pen.name = "Pen"
		_pen.kind = pen_kind
		_pen.position = Vector2(600, 240)
		_pen.set_physics_process(false)
		r.add_child(_pen)
	add_child(r)
	auto_free(r)
	_region = r
	for p: Player in r.players():
		p.position = FAR
		p.set_physics_process(false)
	return r


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _horace() -> HoraceGiver:
	return _fire.get_node_or_null(HoraceGiver.NODE_NAME) as HoraceGiver


func _at(stage: int) -> void:
	_gs.data.quests[OverQuota.QUEST] = {"stage": stage, "done": stage >= OverQuota.STAGE_COUNT}


func _p() -> Player:
	return _region.player(1)


func _guards() -> Array[Enemy]:
	for s: QuestEnemySpawner in _pen.spawners():
		s.refresh()
		if s.enemy != null:
			s.enemy.set_physics_process(false)
	return _pen.guards_standing()


func _kill_all() -> void:
	for e: Enemy in _guards():
		e.call(&"_die")
	await _settle()
	_pen.refresh()


# --- Horace by the fire ---

func test_horace_is_not_by_the_fire_before_his_poop() -> void:
	_build()
	await _settle()
	assert_object(_horace()).is_null()
	_region.rest_at(_fire)
	assert_object(_horace()).is_null()


func test_after_the_first_poop_here_the_next_rest_has_him_by_the_fire() -> void:
	_build()
	await _settle()
	assert_bool(bool(_gs.record_poop(&"test_field"))).is_true()
	assert_bool(_gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_true()
	assert_object(_horace()).is_null()
	_region.rest_at(_fire)
	var h: HoraceGiver = _horace()
	assert_object(h).is_not_null()
	assert_vector(h.position).is_equal(HoraceGiver.OFFSET)
	assert_str(String(h.npc_id)).is_equal("horace")
	assert_bool(h.is_in_group(&"interactables")).is_true()
	# A second rest does not make another.
	_region.rest_at(_fire)
	assert_int(_fire.get_children().filter(func(n: Node) -> bool: return n is HoraceGiver).size()).is_equal(1)


func test_a_poop_in_another_region_brings_him_nowhere_here() -> void:
	_build(&"test_field")
	await _settle()
	_gs.record_poop(&"citadel")
	_region.rest_at(_fire)
	assert_object(_horace()).is_null()
	assert_str(String(OverQuota.waiting_campfire(_gs.data))).is_empty()


func test_only_the_first_poop_counts_as_first() -> void:
	assert_bool(bool(_gs.record_poop(&"test_field"))).is_true()
	assert_bool(bool(_gs.record_poop(&"test_field"))).is_false()
	assert_bool(bool(_gs.record_poop(&"citadel"))).is_false()
	assert_int(_gs.data.poops_dropped).is_equal(3)


func test_he_is_there_when_the_region_loads_and_a_continue_keeps_him() -> void:
	_gs.record_poop(&"test_field")
	OverQuota.arrive(_gs.data, &"test_field", FIRE)
	_gs.save()
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_build()
	await _settle()
	assert_object(_horace()).is_not_null()
	assert_int(_gs.data.poops_dropped).is_equal(1)


func test_the_invoice_starts_the_quest_and_the_piglets_come_at_the_return() -> void:
	_gs.record_poop(&"test_field")
	OverQuota.arrive(_gs.data, &"test_field", FIRE)
	_build()
	await _settle()
	var h: HoraceGiver = _horace()
	assert_bool(h.piglets_here()).is_false()
	h.talked.emit(h.talk_event_id(_p()), _p())
	assert_int(OverQuota.stage(_gs.data)).is_equal(OverQuota.AUDITIONS_STAGE)
	assert_bool(h.piglets_here()).is_false()
	_at(OverQuota.RETURN_STAGE)
	assert_bool(h.piglets_here()).is_true()


func test_once_done_he_waddles_off_and_a_later_load_has_no_horace() -> void:
	_gs.record_poop(&"test_field")
	OverQuota.arrive(_gs.data, &"test_field", FIRE)
	_build()
	await _settle()
	var h: HoraceGiver = _horace()
	h.set_process(false)
	_at(OverQuota.STAGE_COUNT)
	h.step(0.1)
	assert_bool(h.leaving).is_true()
	assert_bool(h.is_in_group(&"interactables")).is_false()
	for i: int in 200:
		if not is_instance_valid(h) or h.is_queued_for_deletion():
			break
		h.step(0.05)
	assert_bool(not is_instance_valid(h) or h.is_queued_for_deletion()).is_true()
	_region.free()
	_build()
	await _settle()
	assert_object(_horace()).is_null()


# --- the audition pens ---

func test_no_guards_and_no_candidate_outside_the_auditions_stage() -> void:
	for stage: int in [-1, OverQuota.OFFER_STAGE, OverQuota.RETURN_STAGE, OverQuota.STAGE_COUNT]:
		if stage < 0:
			_gs.data.quests.erase(OverQuota.QUEST)
		else:
			_at(stage)
		_build(&"citadel", OverQuota.SHEEP)
		await _settle()
		assert_array(_pen.spawners()).is_empty()
		assert_bool(_pen.candidate.visible).is_false()
		assert_bool(_pen.candidate.is_in_group(&"interactables")).is_false()
		_region.free()


func test_each_pen_places_its_guards_as_quest_enemies_of_the_stage() -> void:
	var expect: Array = [["Walker", 3], ["ClockworkSentry", 1], ["Digger", 1]]
	for kind: int in 3:
		_at(OverQuota.AUDITIONS_STAGE)
		_build(&"citadel", kind)
		await _settle()
		var guards: Array[Enemy] = _guards()
		assert_int(guards.size()).is_equal(expect[kind][1])
		for e: Enemy in guards:
			assert_bool(e.quest_enemy).is_true()
			assert_bool(e is Digger and (e as Digger).rich).is_equal(kind == OverQuota.MOLE)
			assert_bool(e.counts_for_loot).is_false()
			assert_str(String(e.quest_id)).is_equal(String(OverQuota.QUEST))
			assert_int(e.quest_stage).is_equal(OverQuota.AUDITIONS_STAGE)
			assert_bool(e.get_script().get_global_name() == expect[kind][0]
				or e.is_class(expect[kind][0])).is_true()
		_region.free()


func test_all_guards_down_frees_the_candidate_once() -> void:
	_at(OverQuota.AUDITIONS_STAGE)
	_build(&"citadel", OverQuota.SHEEP)
	await _settle()
	var guards: Array[Enemy] = _guards()
	guards[0].call(&"_die")
	guards[1].call(&"_die")
	await _settle()
	_pen.refresh()
	assert_bool(OverQuota.is_freed(_gs.data, OverQuota.SHEEP)).is_false()
	await _kill_all()
	assert_bool(OverQuota.is_freed(_gs.data, OverQuota.SHEEP)).is_true()
	assert_str(_pen.last_stamp.text).is_equal("FREED")
	assert_array(_pen.spawners()).is_empty()
	_pen.refresh()
	assert_array(_pen.spawners()).is_empty()
	# Saved: a reload places no guard.
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_region.free()
	_build(&"citadel", OverQuota.SHEEP)
	await _settle()
	assert_array(_pen.spawners()).is_empty()
	assert_bool(_pen.candidate.is_free()).is_true()


func test_a_fight_left_half_done_starts_over_on_a_reload() -> void:
	_at(OverQuota.AUDITIONS_STAGE)
	_build(&"citadel", OverQuota.SHEEP)
	await _settle()
	_guards()[0].call(&"_die")
	await _settle()
	_region.free()
	_build(&"citadel", OverQuota.SHEEP)
	await _settle()
	assert_int(_guards().size()).is_equal(3)


func test_the_sheep_shows_tied_up_the_mule_and_mole_only_once_freed() -> void:
	for kind: int in 3:
		_at(OverQuota.AUDITIONS_STAGE)
		_build(&"citadel", kind)
		await _settle()
		_pen.candidate.refresh()
		assert_bool(_pen.candidate.visible).is_equal(kind == OverQuota.SHEEP)
		assert_bool(_pen.candidate.is_in_group(&"interactables")).is_false()
		assert_object(_pen.candidate.interact(_p())).is_null()
		await _kill_all()
		_pen.candidate.refresh()
		assert_bool(_pen.candidate.visible).is_true()
		assert_bool(_pen.candidate.is_in_group(&"interactables")).is_true()
		_region.free()


func test_a_freed_candidates_talk_is_its_audition_then_it_trots_off() -> void:
	_at(OverQuota.AUDITIONS_STAGE)
	_build(&"citadel", OverQuota.MOLE)
	await _settle()
	await _kill_all()
	var c: AuditionCandidate = _pen.candidate
	c.set_process(false)
	c.call(&"_on_finished", _p())
	assert_bool(OverQuota.is_auditioned(_gs.data, OverQuota.MOLE)).is_true()
	assert_int(_gs.data.counter(OverQuota.AUDITIONS)).is_equal(1)
	assert_str(c.last_stamp.text).is_equal("BURIED")
	assert_bool(c.trotting).is_true()
	assert_bool(c.is_in_group(&"interactables")).is_false()
	# A second talk counts nothing.
	c.call(&"_on_finished", _p())
	assert_int(_gs.data.counter(OverQuota.AUDITIONS)).is_equal(1)
	for i: int in 120:
		c._process(0.05)
	assert_bool(c.trotting).is_false()
	assert_bool(c.visible).is_false()


# --- F1 ---

func test_f1_first_poop_drops_the_saves_first_poop_in_this_region() -> void:
	_build(&"test_field")
	await _settle()
	var panel := TuningPanel.new()
	panel.game_state = _gs
	_region.add_child(panel)
	assert_str(panel.first_poop_button.text).is_equal("First poop")
	assert_bool(panel.first_poop()).is_true()
	assert_bool(_gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_true()
	assert_int(_gs.data.poops_dropped).is_equal(1)
	assert_bool(_gs.data.flag(OverQuota.due_flag(&"test_field"))).is_true()
	assert_bool(panel.first_poop()).is_false()
	assert_int(_gs.data.poops_dropped).is_equal(1)
	_region.rest_at(_fire)
	assert_object(_horace()).is_not_null()
