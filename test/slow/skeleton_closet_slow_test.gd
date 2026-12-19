extends GdUnitTestSuite
## Slice 4 chunk 14 (plan sections 4.1, 4.5, 4.8 quest 9, chunk 14 tests):
## *The Skeleton in the Closet* in the real scenes, through the scene
## router (each test loads the Citadel, so they live in test/slow).
##
## - The generator's Gala nodes stand where [SkeletonCloset] says, by night
##   only (the wardrobe, the music stand, the set, the three pieces, which
##   show during the Gala stage), and
##   the music stand is the scene's hero_standin.
## - The Delivery through the real city: the Brute lifts the wardrobe at
##   the back gate and walks it to the front door (real collisions), the
##   footmen bounce off, and the door takes it before the Brute reaches the
##   door's gate.
## - The dressed Mortimer walks his leg to the door on the city's floor.
## - Into the manor: Mortimer is on the dance floor; the reunion ends the
##   quest with the bell; back outside, the wardrobe is gone.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("skeleton_slow_%d" % Time.get_ticks_usec())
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
	Tuning.load_all()


func _region() -> Region:
	return _router.current_region()


## A new game at night with the stand-in Necromancer, the quest at stage
## [param n] (-1 not started), in the Citadel.
func _citadel(n: int = -1, phase: StringName = DayPhase.NIGHT) -> Region:
	_gs.new_game()
	_gs.data.time_phase = phase
	_gs.data.set_flag(QuestGate.standin_flag(&"necromancer"), true)
	if n >= 0:
		_gs.data.quests[SkeletonCloset.QUEST] = {"stage": n, "done": n >= SkeletonCloset.STAGE_COUNT}
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	return _region()


func _m() -> MortimerWardrobe:
	return _region().get_node("MortimerWardrobe") as MortimerWardrobe


func _p() -> Player:
	return _region().player(1)


func _freeze() -> void:
	for p: Player in _region().players():
		p.set_physics_process(false)
	_m().auto_step = false
	(_region().get_node("GalaSet") as GalaSet).auto_step = false


func test_the_gala_nodes_stand_where_the_quest_says_by_night_only() -> void:
	# At the Gala stage, so the pieces show too.
	var r: Region = _citadel(SkeletonCloset.GALA_STAGE)
	await get_tree().process_frame
	var spots: Dictionary = {
		"MortimerWardrobe": SkeletonCloset.WARDROBE_AT, "GalaWaltz": SkeletonCloset.WALTZ_AT,
		"GalaWig": SkeletonCloset.WIG_FOOTMAN, "GalaMask": SkeletonCloset.CLOAKROOM,
		"GalaCravat": SkeletonCloset.DOWAGER, "GalaSet": Vector2.ZERO,
	}
	for n: String in spots:
		var node: Node2D = r.get_node(n) as Node2D
		assert_object(node).override_failure_message(n).is_not_null()
		assert_vector(node.global_position).override_failure_message(n).is_equal(spots[n])
		assert_object(PhaseOnly.of(node)).override_failure_message(n).is_not_null()
		assert_int(PhaseOnly.of(node).when).is_equal(DayPhase.Show.NIGHT)
		assert_bool(node.visible).override_failure_message(n).is_true()
	assert_bool(r.get_node("GalaWaltz").is_in_group(&"hero_standin")).is_true()
	assert_vector(_m().door_at).is_equal(SkeletonCloset.FRONT_DOOR)
	var door: RegionGate = r.get_node("Doors/PompingtonManorDoor") as RegionGate
	assert_vector(door.global_position).is_equal(SkeletonCloset.FRONT_DOOR)
	r.set_phase(DayPhase.DAY)
	await get_tree().process_frame
	for n: String in spots:
		assert_bool((r.get_node(n) as Node2D).visible).override_failure_message(n).is_false()


func test_the_brute_carries_the_wardrobe_through_the_city_to_the_front_door() -> void:
	_citadel(SkeletonCloset.GALA_STAGE)
	await get_tree().process_frame
	_freeze()
	var gala: GalaSet = _region().get_node("GalaSet") as GalaSet
	var p: Player = _p()
	p.global_position = SkeletonCloset.WARDROBE_AT + Vector2(16, 12)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	assert_bool(_m().pick_up(p)).is_true()
	# Walk at the door the way a player would: toward the west footman's
	# side of the steps, then the door.
	var targets: Array[Vector2] = [Vector2(3480, 2650), SkeletonCloset.FRONT_DOOR]
	var ticks: int = 0
	for target: Vector2 in targets:
		while ticks < 60 * 20 and _m().is_carried() \
				and p.global_position.distance_to(target) > 8.0:
			p.step(DT, (target - p.global_position).normalized(), Vector2.ZERO, false)
			_m().tick(DT)
			gala.tick(DT)
			ticks += 1
			await get_tree().physics_frame
	assert_bool(_m().is_carried()).is_false()
	assert_int(SkeletonCloset.stage(_gs.data)).is_equal(SkeletonCloset.REUNION_STAGE)
	assert_str(String(SkeletonCloset.route(_gs.data))).is_equal("delivery")
	assert_int(gala.bounces).is_greater_equal(1)
	# The door took it before the Brute stepped on the door's gate.
	assert_str(String(_region().region_id)).is_equal(String(WorldMap.CITADEL))
	assert_float(p.global_position.distance_to(SkeletonCloset.FRONT_DOOR)) \
		.is_greater(SkeletonCloset.DOOR_REACH - 10.0)
	prints("chunk 14: the carry took", ticks, "ticks")


func test_the_dressed_mortimer_walks_his_leg_to_the_door() -> void:
	_gs.new_game()
	_gs.data.time_phase = DayPhase.NIGHT
	_gs.data.set_flag(QuestGate.standin_flag(&"necromancer"), true)
	_gs.data.quests[SkeletonCloset.QUEST] = {"stage": SkeletonCloset.GALA_STAGE, "done": false}
	for item: StringName in SkeletonCloset.OUTFIT:
		_gs.data.key_items.append(item)
	_gs.data.set_flag(SkeletonCloset.DRESSED, true)
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	await get_tree().process_frame
	_freeze()
	assert_bool(_m().is_walking()).is_true()
	_p().global_position = SkeletonCloset.WARDROBE_AT + Vector2(100, 100)
	for i: int in 60 * 12:
		_m().tick(DT)
	assert_bool(_m().is_gone()).is_true()
	assert_int(SkeletonCloset.stage(_gs.data)).is_equal(SkeletonCloset.REUNION_STAGE)
	assert_str(String(SkeletonCloset.route(_gs.data))).is_equal("makeover")


func test_the_reunion_in_the_ballroom_ends_the_quest() -> void:
	_citadel(SkeletonCloset.GALA_STAGE)
	assert_bool(SkeletonCloset.arrive(_gs.quests, SkeletonCloset.DANCE)).is_true()
	_router.go_to(&"pompington_manor", &"door")
	await get_tree().process_frame
	var r: Region = _region()
	var gm: GalaMortimer = r.get_node("GalaMortimer") as GalaMortimer
	assert_bool(gm.is_present()).is_true()
	assert_bool(r.get_node("LordPompington") is GalaGuest).is_true()
	assert_bool(r.get_node("DuchessVelveteen") is GalaGuest).is_true()
	gm.call(&"_on_finished", r.player(1))
	assert_bool(SkeletonCloset.is_done(_gs.data)).is_true()
	assert_bool(_gs.data.key_items.has(SkeletonCloset.DINNER_BELL)).is_true()
	# Back outside the wardrobe is gone; camp has him at night.
	_router.go_to(WorldMap.CITADEL, &"pompington_manor_door")
	await get_tree().process_frame
	assert_bool(_m().is_gone()).is_true()
	assert_bool(_m().visible).is_false()
	var cat: CampResidentCatalog = load("res://src/data/camp_residents.tres") as CampResidentCatalog
	assert_bool(ResidentRules.is_present(cat.get_def(&"mortimer"), _gs.data, DayPhase.NIGHT)).is_true()
	assert_bool(ResidentRules.is_present(cat.get_def(&"mortimer"), _gs.data, DayPhase.DAY)).is_false()
