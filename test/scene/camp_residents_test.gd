extends GdUnitTestSuite
## Slice 4 chunk 4 (plan section 4.3): camp's residents and gags in the real
## Camp Hub. Each appears exactly when its conditions and phase hold, without
## a scene reload; each does its one thing (a line once per visit, Ivy's
## stamp, the #34 hero's number, Florian's corrections and shut stall,
## AME-1's walk, Horace's DING, the bell hammer's BONG, the Refund at the
## notice post).
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/camp_residents_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("camp_residents_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	HoraceResident.seen_poops = -1


func after_test() -> void:
	Tuning.load_all()
	HoraceResident.seen_poops = -1
	SaveStoreTestHelper.remove_tree(_dir)


func _camp(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	return _router.start_game()


func _region() -> Region:
	return _router.current_region()


func _spawner() -> CampResidents:
	return _region().get_node("CampResidents") as CampResidents


func _done(quest: StringName) -> void:
	_gs.data.quests[quest] = {"stage": 9, "done": true}


func _satisfy(id: StringName) -> void:
	var def: CampResidentDef = Tuning.camp_residents.get_def(id)
	for q: StringName in def.requires_quests_done:
		_done(q)
	for f: StringName in def.requires_flags:
		_gs.data.set_flag(f, true)


func _p1() -> Player:
	return _region().player(1)


func _shown(id: StringName) -> bool:
	var node: Node2D = _spawner().resident(id)
	if node == null:
		return false
	var cr: CampResident = node as CampResident
	return cr.present if cr != null else node.visible


func _step(node: Node, seconds: float, tick: float = 1.0 / 60.0) -> void:
	var t: float = 0.0
	while t < seconds:
		node.call(&"step", tick)
		t += tick


# --- who is at camp ---

func test_camp_has_the_spawner_and_the_notice_post_and_nobody_on_a_new_game() -> void:
	_camp()
	assert_object(_spawner()).is_not_null()
	assert_object(_region().get_node_or_null("NoticePost")).is_instanceof(NoticePost)
	for id: StringName in Tuning.camp_residents.ids():
		assert_object(_spawner().resident(id)).override_failure_message(String(id)).is_null()
