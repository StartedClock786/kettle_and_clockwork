extends GdUnitTestSuite
## Slice 4 chunk 9 (plan section 4.8 quest 4, chunk 9 tests): *Kill #34* in a
## small hand-built region (two districts, a Garrison patrol P1, a
## LootDirector and the region's [MilitiaWatch]), so no test depends on the
## Citadel's layout. Covered: the militia's scarf (non-garlic Walkers in
## tiers 3 to 6 only, never a quest enemy), Tobin as the first militia kill
## at or past 34 with the credited hero saved (a bleed kill is the
## Vampire's), F1 Tag Tobin now, Mara Ashe's nameplate on P1's Walker after
## the truth (also after a respawn) with the counted enemies unchanged, and
## Nell: by night only, in both phases after a lie, walking home after the
## truth and gone on the next load.
##
## Every test uses its own GameState on a temporary save directory.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"

var _dir: String
var _gs: Node
var _region: Region
var _watch: MilitiaWatch
var _patrol: EncounterCluster


func before_test() -> void:
	_dir = create_temp_dir("kill34_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	_gs.set_rng(rng)
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## A 20 x 12 tile region "citadel": the Wharf (x below 320) and Garrison
## Steps (x from 320); patrol garrison_p1 of a Walker, a Walker and a
## Shielded in the Garrison; a lone garlic Walker and a quest Walker in the
## Garrison; a Walker on the Wharf. With [param nell], Nell at the gate.
func _build(nell: bool = false) -> Region:
	var r := Region.new()
	r.name = "Citadel"
	r.region_id = &"citadel"
	r.is_combat_region = true
	r.cols = 20
	r.rows = 12
	r.game_state = _gs
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	r.add_child(ground)
	r.add_child(_district(&"wharf", Rect2(0, 0, 320, 384)))
	r.add_child(_district(&"garrison_steps", Rect2(320, 0, 320, 384)))
	var director := LootDirector.new()
	director.name = "LootDirector"
	director.auto_step = false
	r.add_child(director)
	_patrol = EncounterCluster.new()
	_patrol.name = "GarrisonP1"
	_patrol.cluster_name = &"garrison_p1"
	_patrol.position = Vector2(400, 300)
	var path := Line2D.new()
	path.points = PackedVector2Array([Vector2.ZERO, Vector2(160, 0)])
	_patrol.add_child(path)
	_patrol.add_child(_enemy(SHIELDED, Vector2(0, 0), "Shielded"))
	_patrol.add_child(_enemy(WALKER, Vector2(40, 0), "Walker"))
	_patrol.add_child(_enemy(WALKER, Vector2(80, 0), "Walker2"))
	r.add_child(_patrol)
	var garlic: Enemy = _enemy(WALKER, Vector2(560, 120), "GarlicWalker")
	garlic.garlic = GarlicRules.Kind.RING
	r.add_child(garlic)
	var quest: Enemy = _enemy(WALKER, Vector2(600, 200), "QuestWalker")
	quest.quest_enemy = true
	quest.quest_id = &"quest_off_with_his_head"
	r.add_child(quest)
	r.add_child(_enemy(WALKER, Vector2(160, 200), "WharfWalker"))
	_watch = MilitiaWatch.new()
	_watch.name = "MilitiaWatch"
	r.add_child(_watch)
	if nell:
		var n := Nell.new()
		n.name = "Nell"
		n.position = Vector2(500, 120)
		var po := PhaseOnly.new()
		po.name = "PhaseOnly"
		po.when = DayPhase.Show.NIGHT
		n.add_child(po)
		r.add_child(n)
	add_child(r)
	auto_free(r)
	_region = r
	for p: Player in r.players():
		p.position = Vector2(32, 32)
		p.set_physics_process(false)
	return r


func _district(id: StringName, rect: Rect2) -> District:
	var d := District.new()
	d.name = String(id).to_pascal_case()
	d.district_id = id
	d.rect = rect
	return d


func _enemy(scene: String, at: Vector2, n: String) -> Enemy:
	var e: Enemy = (load(scene) as PackedScene).instantiate() as Enemy
	e.name = n
	e.position = at
	return e


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _at(path: String) -> Enemy:
	return _region.get_node(path) as Enemy


func _walkers() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e: Enemy in _patrol.members:
		if e.enemy_id == &"walker":
			out.append(e)
	return out


## Kills [param e] as [param hero] did.
func _kill(e: Enemy, hero: StringName) -> void:
	e.last_hit_hero = hero
	e.health.damage(e.health.current)
	e._die()


func _state() -> RegionState:
	return _gs.region(&"citadel") as RegionState


func _counted() -> int:
	var n: int = 0
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e != null and _region.is_ancestor_of(e) and PropRules.counts(e.quest_enemy, e.counts_for_loot):
			n += 1
	return n


## The quest done with [param option].
func _finish(option: StringName) -> void:
	var data: SaveData = _gs.data
	data.quests[Kill34.QUEST] = {"stage": Kill34.STAGE_COUNT, "done": true}
	data.set_flag(QuestRules.choice_flag(Kill34.QUEST, option), true)


# --- the militia ---

func test_only_non_garlic_walkers_in_tiers_3_to_6_wear_the_scarf() -> void:
	_build()
	await _settle()
	for w: Enemy in _walkers():
		assert_bool(w.militia).override_failure_message(w.name).is_true()
	assert_bool(_at("GarrisonP1/Shielded").militia).is_false()
	assert_bool(_at("GarlicWalker").militia).is_false()
	assert_bool(_at("QuestWalker").militia).is_false()
	assert_bool(_at("WharfWalker").militia).is_false()


func test_tobin_is_the_first_militia_kill_at_or_past_34() -> void:
	_build()
	await _settle()
	_state().kill_count = 32
	var ws: Array[Enemy] = _walkers()
	# Kill 33: a militia kill below 34 is not Tobin.
	_kill(ws[0], &"brute")
	assert_int(_state().kill_count).is_equal(33)
	assert_int(_state().tobin_kill).is_equal(0)
	# Kill 34, but not militia (the Wharf): not Tobin.
	_kill(_at("WharfWalker"), &"brute")
	assert_int(_state().kill_count).is_equal(34)
	assert_int(_state().tobin_kill).is_equal(0)
	# Kill 35, garlic: not Tobin.
	_kill(_at("GarlicWalker"), &"brute")
	assert_int(_state().tobin_kill).is_equal(0)
	# A quest enemy counts nothing.
	_kill(_at("QuestWalker"), &"brute")
	assert_int(_state().kill_count).is_equal(35)
	assert_int(_state().tobin_kill).is_equal(0)
	# Kill 36, militia: Tobin.
	_kill(ws[1], &"gunslinger")
	assert_int(_state().tobin_kill).is_equal(36)
	assert_str(String(_state().tobin_hero)).is_equal("gunslinger")
	assert_str(_gs.quests.title(Kill34.QUEST)).is_equal("Kill #36")
	# Saved.
	var back: SaveData = SaveStore.new(_dir).read().data
	assert_int(back.region(&"citadel").tobin_kill).is_equal(36)
	assert_str(String(back.region(&"citadel").tobin_hero)).is_equal("gunslinger")


func test_later_militia_kills_change_nothing() -> void:
	_build()
	await _settle()
	_state().kill_count = 40
	var ws: Array[Enemy] = _walkers()
	_kill(ws[0], &"vampire")
	assert_int(_state().tobin_kill).is_equal(41)
	_kill(ws[1], &"brute")
	assert_int(_state().tobin_kill).is_equal(41)
	assert_str(String(_state().tobin_hero)).is_equal("vampire")


func test_a_bleed_kill_is_credited_to_the_vampire() -> void:
	_build()
	await _settle()
	_state().kill_count = 33
	var w: Enemy = _walkers()[0]
	var vampire: HeroStats = Tuning.hero(&"vampire")
	var rig: Player = _region.players()[0]
	w.add_bleed(1, vampire, rig, &"vampire")
	w.last_hit_hero = &"brute"
	# The bleed's tick lands the kill.
	w.health.damage(w.health.current - 0.1)
	for i: int in 240:
		if not w.alive:
			break
		w.tick_bleed(1.0 / 60.0)
	assert_bool(w.alive).is_false()
	assert_int(_state().tobin_kill).is_equal(34)
	assert_str(String(_state().tobin_hero)).is_equal("vampire")


func test_f1_tag_tobin_now_makes_the_next_militia_kill_tobin() -> void:
	_build()
	await _settle()
	assert_bool(_gs.tag_tobin_now()).is_true()
	# Not militia: nothing.
	_kill(_at("WharfWalker"), &"brute")
	assert_int(_state().tobin_kill).is_equal(0)
	_kill(_walkers()[0], &"brute")
	assert_int(_state().tobin_kill).is_equal(2)
	assert_str(String(_state().tobin_hero)).is_equal("brute")
	assert_bool(_gs.tag_tobin_next).is_false()
	# Once tagged, the button does nothing.
	assert_bool(_gs.tag_tobin_now()).is_false()


# --- Mara Ashe ---

func test_the_truth_puts_mara_ashe_in_patrol_p1_and_keeps_the_count() -> void:
	_build()
	await _settle()
	var before: int = _counted()
	assert_object(_watch.apply_mara()).is_null()
	for w: Enemy in _walkers():
		assert_str(w.nameplate).is_empty()
	_finish(Kill34.TRUTH)
	# The watch puts her on every physics tick while she is missing.
	_watch._physics_process(1.0 / 60.0)
	var mara: Enemy = _walkers()[0]
	assert_str(mara.nameplate).is_equal("M. ASHE")
	assert_str(mara.art_id()).is_equal("walker_f")
	assert_str(_walkers()[1].nameplate).is_empty()
	assert_bool(mara.militia).is_true()
	assert_int(_counted()).is_equal(before)
	# Killing her counts like any Walker and gives nobody else her nameplate.
	var other: Enemy = _walkers()[1]
	var k: int = _state().kill_count
	_kill(mara, &"brute")
	assert_int(_state().kill_count).is_equal(k + 1)
	await _settle()
	_watch._physics_process(1.0 / 60.0)
	assert_str(other.nameplate).is_empty()
	# A rest respawns the patrol: she is back, with her nameplate.
	_patrol.reset()
	await _settle()
	assert_str(_walkers()[0].nameplate).is_equal("M. ASHE")
	assert_str(_walkers()[0].art_id()).is_equal("walker_f")
	assert_bool(_walkers()[0].militia).is_true()
	assert_int(_counted()).is_equal(before)


func test_a_lie_leaves_the_patrol_alone() -> void:
	_build()
	_finish(Kill34.LIE)
	await _settle()
	for w: Enemy in _walkers():
		assert_str(w.nameplate).is_empty()


# --- Nell ---

func _nell() -> Nell:
	return _region.get_node(^"Nell") as Nell


func test_nell_waits_by_night_only() -> void:
	_build(true)
	await _settle()
	assert_bool(_nell().visible).is_false()
	_gs.set_phase(SaveData.PHASE_NIGHT)
	assert_bool(_nell().visible).is_true()
	assert_bool(_nell().is_waiting()).is_true()
	_gs.set_phase(SaveData.PHASE_DAY)
	assert_bool(_nell().visible).is_false()


func test_nell_plays_not_now_until_tobin_is_tagged() -> void:
	_build(true)
	_gs.set_phase(SaveData.PHASE_NIGHT)
	await _settle()
	var ctx := DialogueContext.make("brute", _gs.data)
	_gs.wire_dialogue(ctx)
	assert_str(_nell().title_for(ctx)).is_equal("nell_waiting")
	MilitiaLog.record(_state(), 34, &"brute")
	assert_str(_nell().title_for(ctx)).is_equal("nell")


func test_after_a_lie_nell_waits_in_both_phases() -> void:
	_finish(Kill34.LIE)
	_build(true)
	await _settle()
	assert_bool(_nell().visible).is_true()
	_gs.set_phase(SaveData.PHASE_NIGHT)
	assert_bool(_nell().visible).is_true()
	_gs.set_phase(SaveData.PHASE_DAY)
	assert_bool(_nell().visible).is_true()


func test_a_lie_told_at_the_gate_keeps_her_there_by_day() -> void:
	_build(true)
	_gs.set_phase(SaveData.PHASE_NIGHT)
	await _settle()
	_nell().auto_step = false
	_finish(Kill34.LIE)
	_nell().tick(1.0 / 60.0)
	_gs.set_phase(SaveData.PHASE_DAY)
	assert_bool(_nell().visible).is_true()
	assert_bool(_nell().is_waiting()).is_true()


func test_after_the_truth_nell_walks_home_and_is_gone() -> void:
	_build(true)
	_gs.set_phase(SaveData.PHASE_NIGHT)
	await _settle()
	var n: Nell = _nell()
	n.auto_step = false
	_finish(Kill34.TRUTH)
	n.tick(1.0 / 60.0)
	assert_int(n.state).is_equal(Nell.State.WALKING_HOME)
	assert_bool(n.is_in_group(&"interactables")).is_false()
	for i: int in 600:
		n.tick(1.0 / 60.0)
		if n.is_gone():
			break
	assert_bool(n.is_gone()).is_true()
	assert_bool(n.visible).is_false()
	# No phase brings her back.
	_gs.set_phase(SaveData.PHASE_DAY)
	_gs.set_phase(SaveData.PHASE_NIGHT)
	assert_bool(n.visible).is_false()


func test_a_gate_loaded_after_the_truth_is_empty() -> void:
	_finish(Kill34.TRUTH)
	_gs.set_phase(SaveData.PHASE_NIGHT)
	_build(true)
	await _settle()
	assert_bool(_nell().is_gone()).is_true()
	assert_bool(_nell().visible).is_false()
	assert_bool(_nell().is_in_group(&"interactables")).is_false()
