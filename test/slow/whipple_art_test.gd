extends GdUnitTestSuite
## Slice 5 chunk 6: the painted Coachman Whipple. All seven brothers in the
## Citadel share his picture and other families do not; a coachman turns to the
## player who talks to him or has his travel menu open, for either player, and
## back afterwards (plan section 2 row 29); at the bridge all seven wave.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const WAYS: Dictionary = {
	"down": Vector2.DOWN, "up": Vector2.UP, "right": Vector2.RIGHT, "left": Vector2.LEFT,
}

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("whipple_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _citadel() -> void:
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)


func _coachmen() -> Array[Coachman]:
	var out: Array[Coachman] = []
	for node: Node in get_tree().get_nodes_in_group(&"coachmen"):
		if _region().is_ancestor_of(node):
			out.append(node as Coachman)
	return out


## Puts [param p] on that side of [param c] and lets [param c] look.
func _stand(p: Player, c: Coachman, way: String) -> void:
	p.set_physics_process(false)
	p.global_position = c.global_position + WAYS[way] * 40.0


func test_all_seven_share_the_picture_and_the_camps_coachman_does_not() -> void:
	var hobb: Coachman = _coachmen()[0]
	assert_str(hobb.family).is_not_equal("Whipple")
	assert_bool(hobb.body_sprite.is_shown()).is_false()
	_citadel()
	var seven: Array[Coachman] = _coachmen()
	assert_int(seven.size()).is_equal(7)
	for c: Coachman in seven:
		assert_bool(c.body_sprite.is_shown()).override_failure_message(c.first_name).is_true()
		assert_str(c.art_id).is_equal("whipple")
		assert_str(c.body_sprite.animation).is_equal("idle_down")


func test_he_turns_to_whoever_talks_to_him_and_back() -> void:
	_citadel()
	var p: Player = _region().player(1)
	# The first talk unlocks his stop, so each side gets a brother of its own.
	var brothers: Array[Coachman] = _coachmen()
	for way: String in WAYS:
		var c: Coachman = brothers.pop_back()
		c.set_process(false)
		_stand(p, c, way)
		c.update_look()
		assert_str(c.body_sprite.facing).is_equal("down")
		var box: DialogueBox = c.interact(p)
		box.auto_step = false
		c.update_look()
		assert_str(c.body_sprite.animation).is_equal("idle_" + way)
		assert_bool(c.body_sprite.flip_h).is_false()
		box.close()
		c.update_look()
		assert_str(c.body_sprite.facing).is_equal("down")


func test_he_turns_to_either_player_in_his_travel_menu_and_to_nobody_elses() -> void:
	_gs.player_count = 2
	_citadel()
	var c: Coachman = _coachmen()[0]
	var other: Coachman = _coachmen()[1]
	c.set_process(false)
	other.set_process(false)
	c.stop().unlock()
	for index: int in [1, 2]:
		var p: Player = _region().player(index)
		_stand(p, c, "left")
		c.interact(p)
		assert_object(p.modal).is_instanceof(CarriageMenu)
		c.update_look()
		other.update_look()
		assert_str(c.body_sprite.facing).is_equal("left")
		assert_str(other.body_sprite.facing).is_equal("down")
		(p.modal as CarriageMenu).close()
		c.update_look()
		assert_str(c.body_sprite.facing).is_equal("down")


func test_prompt_and_bubble_are_over_the_hat_and_follow_the_placeholder_switch() -> void:
	_citadel()
	var c: Coachman = _coachmen()[0]
	var hat: float = 50.0 * ArtCatalog.ART_SCALE
	assert_float(-c.seven_bubble().position.y).is_equal(hat + 16.0)
	assert_float(-(c.get_node(^"Prompt") as Control).position.y).is_greater(hat)
	ArtCatalog.set_placeholders(true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(c.body_sprite.is_shown()).is_false()
	assert_float(-c.seven_bubble().position.y).is_equal(50.0)


func test_all_seven_wave_at_the_bridge_one_after_the_other() -> void:
	_citadel()
	var reveal: WhippleReveal = _region().get_node(^"WhippleReveal") as WhippleReveal
	reveal.auto_step = false
	var keeper: Node2D = _region().get_node(^"BridgeKeeper") as Node2D
	reveal.on_lowering_started()
	assert_int(reveal.sprites.size()).is_equal(7)
	var seen: Dictionary = {}
	for i: int in 60:
		for s: ActorSprite in reveal.sprites:
			assert_str(s.animation).is_equal("wave_down")
			# Nobody stands in the Bridge-Keeper.
			assert_float(keeper.global_position.x - s.global_position.x).is_greater(50.0)
		assert_int(reveal.sprites[0].frame).is_not_equal(reveal.sprites[1].frame)
		seen[reveal.sprites[0].frame] = true
		reveal.step(1.0 / 60.0)
	assert_int(seen.size()).is_equal(4)


func test_the_reveal_draws_its_placeholders_without_art() -> void:
	_citadel()
	ArtCatalog.set_placeholders(true)
	var reveal: WhippleReveal = _region().get_node(^"WhippleReveal") as WhippleReveal
	reveal.auto_step = false
	await get_tree().process_frame
	await get_tree().process_frame
	reveal.on_lowering_started()
	reveal.step(0.5)
	assert_bool(reveal.playing).is_true()
	assert_bool(reveal.sprites[0].is_shown()).is_false()
