extends GdUnitTestSuite
## Slice 5 chunk 6: the painted Bridge-Keeper, Miller, Agnes, Dossie and
## Woolsworth, in the real Citadel and at camp. Each has a picture of its own;
## each turns to either player who talks to them and back afterwards (plan
## section 2 row 29); walking and standing follow the movement; the river
## notices them; Agnes has her day at camp and a knock brings her to the door
## from anywhere in it (row 30).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const WAYS: Dictionary[String, Vector2] = {
	"down": Vector2.DOWN, "up": Vector2.UP, "right": Vector2.RIGHT, "left": Vector2.LEFT,
}
const PEOPLE: Dictionary[StringName, NodePath] = {
	&"bridge_keeper": ^"BridgeKeeper", &"miller": ^"Miller", &"agnes": ^"Agnes",
	&"dossie": ^"Dossie", &"woolsworth": ^"SheepPen/Candidate",
}

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("people_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _start(scene: StringName, players: int = 1) -> void:
	_gs.player_count = players
	_gs.new_game()
	_quest(OverQuota.QUEST, OverQuota.AUDITIONS_STAGE)
	_gs.data.set_flag(OverQuota.freed_flag(OverQuota.SHEEP), true)
	_router.start_game()
	if scene == WorldMap.CITADEL:
		_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)


func _quest(id: StringName, stage: int, done: bool = false) -> void:
	_gs.data.quests[id] = {"stage": stage, "done": done}


func _p(index: int = 1) -> Player:
	return _router.current_region().player(index)


## The person, driven by the test alone.
func _person(id: StringName) -> Talkable:
	var who: Talkable = _router.current_region().get_node(PEOPLE[id]) as Talkable
	who.set_process(false)
	who.set_physics_process(false)
	return who


func _still(p: Player, at: Vector2) -> Player:
	p.set_physics_process(false)
	p.global_position = at
	return p


func test_each_has_a_picture_of_its_own_and_the_placeholder_comes_back() -> void:
	_start(WorldMap.CITADEL)
	for id: StringName in PEOPLE:
		var who: Talkable = _person(id)
		assert_str(who.art_id).is_equal(id)
		assert_bool(who.body_sprite.is_shown()).override_failure_message(id).is_true()
		assert_float(who.mark_height(1.0, 0.0)).is_greater(40.0)
	# The other two candidates are not painted.
	for node: Node in get_tree().get_nodes_in_group(&"audition_pens"):
		var c: AuditionCandidate = (node as AuditionPen).candidate
		assert_bool(c.body_sprite.is_shown()).is_equal(c.kind == OverQuota.SHEEP)
	ArtCatalog.set_placeholders(true)
	await await_idle_frame()
	await await_idle_frame()
	for id: StringName in PEOPLE:
		assert_bool(_person(id).body_sprite.is_shown()).override_failure_message(id).is_false()


func test_each_turns_to_either_player_from_every_side_and_back() -> void:
	_start(WorldMap.CITADEL, 2)
	for id: StringName in PEOPLE:
		for way: String in WAYS:
			for index: int in [1, 2]:
				var who: Talkable = _person(id)
				# A talk may start a quest: what is tested is only where they look.
				_quest(StructurallyUnsound.QUEST, StructurallyUnsound.FETCH_STAGE)
				who.update_look()
				assert_str(who.body_sprite.facing).is_equal("down")
				_still(_p(3 - index), who.global_position + WAYS[way] * -40.0)
				var p: Player = _still(_p(index), who.global_position + WAYS[way] * 40.0)
				var box: DialogueBox = who.interact(p)
				assert_object(box).override_failure_message(id).is_not_null()
				box.auto_step = false
				who.update_look()
				assert_str(who.body_sprite.facing).override_failure_message("%s, %s" % [id, way]) \
						.is_equal(way)
				who.box = null  # over, but nothing it would lead to happens
				box.close()
				if id != &"woolsworth":
					who.update_look()
					assert_str(who.body_sprite.facing).is_equal("down")
				else:
					# Its one talk is its audition: it trots off, and does not look back.
					who.body_sprite.look_along(Vector2.DOWN)
					who._looked = &""
					_gs.data.set_flag(OverQuota.auditioned_flag(OverQuota.SHEEP), false)
					(who as AuditionCandidate).trotting = false
					_quest(OverQuota.QUEST, OverQuota.AUDITIONS_STAGE)


func test_the_miller_walks_looks_at_the_falls_and_ends_at_the_lever() -> void:
	_start(WorldMap.CITADEL)
	var m: Miller = _person(&"miller") as Miller
	_quest(Miller.QUEST, Miller.WALK_STAGE)
	var seen: Dictionary[StringName, bool] = {}
	var ticks: int = 0
	while not _gs.data.flag(Miller.STOPPED_FLAG) and ticks < 6000:
		ticks += 1
		var from: Vector2 = m.global_position
		m.tick(DT)
		m.update_look()
		var moved: Vector2 = m.global_position - from
		if not moved.is_zero_approx():
			seen[m.body_sprite.animation] = true
			assert_str(m.body_sprite.animation).starts_with("walk_")
			assert_bool(m.body_sprite.is_playing()).is_true()
			assert_str(m.body_sprite.facing).is_equal(ActorSprite.facing_for(moved))
		elif m.walk == Miller.Walk.LISTEN:
			assert_bool(m.body_sprite.is_playing()).is_false()
			assert_str(m.body_sprite.facing).is_equal("right")
	assert_array(seen.keys()).contains_exactly_in_any_order(
		[&"walk_left", &"walk_down", &"walk_right", &"walk_up"])
	assert_vector(m.global_position).is_equal(m.home)
	m.tick(DT)
	m.update_look()
	assert_bool(m.body_sprite.is_playing()).is_false()
	assert_str(m.body_sprite.facing).is_equal("left")
	for i: int in 120:
		m.tick(DT)
	m.update_look()
	assert_str(m.body_sprite.facing).is_equal("down")


func test_dossie_rolls_waits_for_the_party_and_shows_how_the_tour_ended() -> void:
	_start(WorldMap.CITADEL, 2)
	var d: Dossie = _person(&"dossie") as Dossie
	_quest(HeritageTour.QUEST, HeritageTour.TOUR_STAGE)
	_still(_p(1), d.global_position + Vector2(0, 60))
	_still(_p(2), d.global_position + Vector2(0, 60))
	d.tick(DT)
	d.tick(DT)
	d.update_look()
	assert_str(d.body_sprite.animation).is_equal("walk_up")
	assert_bool(d.body_sprite.is_playing()).is_true()
	_still(_p(1), d.global_position + Vector2(-3000, 0))
	_still(_p(2), d.global_position + Vector2(900, 0))
	d.tick(DT)
	d.update_look()
	assert_bool(d.is_waiting()).is_true()
	assert_str(d.body_sprite.animation).is_equal("idle_right")
	for choice: StringName in HeritageTour.OPTIONS:
		for o: StringName in HeritageTour.OPTIONS:
			_gs.data.set_flag(QuestRules.choice_flag(HeritageTour.QUEST, o), o == choice)
		_quest(HeritageTour.QUEST, HeritageTour.STAGE_COUNT, true)
		d.tick(DT)
		d.update_look()
		assert_str(d.body_sprite.art_id).is_equal(Dossie.END_ART[choice])
		assert_str(d.body_sprite.animation).is_equal("idle_down")


func test_woolsworth_trots_off_to_the_left() -> void:
	_start(WorldMap.CITADEL)
	var sheep: AuditionCandidate = _person(&"woolsworth") as AuditionCandidate
	sheep.trotting = true
	sheep._process(DT)
	assert_str(sheep.body_sprite.animation).is_equal("walk_left")
	assert_bool(sheep.body_sprite.is_playing()).is_true()
	for i: int in 120:
		sheep._process(DT)
	assert_bool(sheep.trotting).is_false()


func test_agnes_walks_off_once_her_quest_is_done_and_only_then() -> void:
	_start(WorldMap.CITADEL)
	var region: Region = _router.current_region()
	var agnes: Agnes = _person(&"agnes") as Agnes
	_quest(StructurallyUnsound.QUEST, StructurallyUnsound.STAGE_COUNT, true)
	agnes._process(DT)
	assert_bool(agnes.visible).is_false()
	var leaving: AgnesLeaving = region.get_node(^"AgnesLeaving") as AgnesLeaving
	leaving.set_process(false)
	leaving.step(DT)
	assert_str(leaving.sprite.animation).is_equal("walk_left")
	while not leaving.is_queued_for_deletion():
		leaving.step(DT)
	assert_float(agnes.position.x - leaving.position.x).is_equal_approx(AgnesLeaving.DISTANCE, 2.0)
	# Whoever comes back later sees nobody leave.
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	_person(&"agnes")._process(DT)
	assert_object(_router.current_region().get_node_or_null(^"AgnesLeaving")).is_null()


func test_who_walks_through_the_river_stirs_it() -> void:
	_start(WorldMap.CITADEL)
	var rivers: RiverArt = _router.current_region().get_node(^"Rivers") as RiverArt
	_still(_p(), Vector2(4600, 6900))
	for id: StringName in [&"miller", &"dossie", &"woolsworth"]:
		var who: Talkable = _person(id)
		who.global_position = Vector2(4700, 6750)
		await await_idle_frame()
		await await_idle_frame()
		assert_bool(rivers.wakes.waders.has(who.get_instance_id())).override_failure_message(id).is_true()
		who.global_position = Vector2(4700, 6900)
		await await_idle_frame()
		await await_idle_frame()
		assert_bool(rivers.wakes.waders.has(who.get_instance_id())).is_false()


# --- Agnes at camp ---

func _at_camp(players: int = 1) -> AgnesResident:
	_start(WorldMap.CAMP, players)
	_quest(StructurallyUnsound.QUEST, StructurallyUnsound.STAGE_COUNT, true)
	var camp: CampResidents = _router.current_region().find_child("CampResidents", true, false)
	camp.refresh()
	var agnes: AgnesResident = camp.resident(&"agnes") as AgnesResident
	agnes.auto_step = false
	return agnes


func _run_until(agnes: AgnesResident, doing: AgnesResident.Doing) -> void:
	for i: int in 1200:
		if agnes.doing == doing:
			return
		agnes.step(DT)
	fail("she never does %s" % AgnesResident.Doing.find_key(doing))


func test_agnes_walks_straightens_rests_and_starts_again() -> void:
	var agnes: AgnesResident = _at_camp()
	assert_bool(agnes.sprite.is_shown()).is_true()
	for round_: int in 2:
		_run_until(agnes, AgnesResident.Doing.TO_SHELF)
		agnes.step(DT)
		assert_str(agnes.sprite.animation).is_equal("walk_right")
		_run_until(agnes, AgnesResident.Doing.STRAIGHTEN)
		agnes.step(DT)
		assert_vector(agnes.body_spot()).is_equal(AgnesResident.SHELF_SPOT)
		assert_str(agnes.sprite.animation).is_equal("straighten_right")
		_run_until(agnes, AgnesResident.Doing.TO_DOOR)
		agnes.step(DT)
		assert_str(agnes.sprite.animation).is_equal("walk_left")
		_run_until(agnes, AgnesResident.Doing.REST)
		agnes.step(DT)
		assert_vector(agnes.body_spot()).is_equal(AgnesResident.DOOR_SPOT)
		assert_str(agnes.sprite.animation).is_equal("rest_down")
		assert_vector(agnes.sprite.position).is_equal(agnes.body_spot())


func test_a_knock_brings_her_to_the_door_at_any_moment() -> void:
	var agnes: AgnesResident = _at_camp(2)
	for index: int in [1, 2]:
		for doing: AgnesResident.Doing in [AgnesResident.Doing.TO_SHELF, AgnesResident.Doing.STRAIGHTEN,
				AgnesResident.Doing.TO_DOOR, AgnesResident.Doing.REST]:
			_run_until(agnes, doing)
			for i: int in 20:
				agnes.step(DT)
			var p: Player = _still(_p(index), agnes.door.global_position + Vector2(-30, 10))
			_still(_p(3 - index), agnes.door.global_position + Vector2(200, 0))
			agnes.door.interact(p).auto_step = false
			for i: int in 60:
				agnes.step(DT)
			assert_vector(agnes.body_spot()).is_equal(AgnesResident.DOOR_SPOT)
			assert_str(agnes.sprite.facing).is_equal("left")
			assert_bool(agnes.sprite.is_playing()).is_false()
			# Her shop is open: she stays.
			agnes.door.box.close()
			var shop: CampShop = agnes.door.open_shop(p)
			for i: int in 300:
				agnes.step(DT)
			assert_int(agnes.doing).is_equal(AgnesResident.Doing.ANSWER)
			assert_str(agnes.sprite.facing).is_equal("left")
			shop.close()
			agnes.step(DT)
			agnes.step(DT)
			assert_int(agnes.doing).is_equal(AgnesResident.Doing.REST)
			assert_str(agnes.sprite.facing).is_equal("down")


func test_she_looks_at_who_knocked_from_every_side() -> void:
	var agnes: AgnesResident = _at_camp()
	_run_until(agnes, AgnesResident.Doing.REST)
	for way: String in WAYS:
		var p: Player = _still(_p(), agnes.to_global(AgnesResident.DOOR_SPOT) + WAYS[way] * 40.0)
		agnes.door.interact(p).auto_step = false
		agnes.step(DT)
		assert_str(agnes.sprite.facing).is_equal(way)
		agnes.door.box.close()
		agnes.step(DT)


func test_without_art_she_does_the_same_as_a_placeholder() -> void:
	var spots: Array[Vector2] = []
	for painted: bool in [true, false]:
		ArtCatalog.set_placeholders(not painted)
		var agnes: AgnesResident = _at_camp()
		assert_bool(agnes.sprite.is_shown()).is_equal(painted)
		for i: int in 400:
			agnes.step(DT)
			if i % 40 == 0:
				spots.append(agnes.body_spot())
	assert_array(spots.slice(0, 10)).is_equal(spots.slice(10))
