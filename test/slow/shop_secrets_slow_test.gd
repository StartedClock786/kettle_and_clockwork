extends GdUnitTestSuite
## Slice 4 chunk 18 (plan section 4.10): each gag shop's secret works once,
## in play. In every one of the nine gag shops a real talk with its gag
## (through the interact sensor) plays it: a green stamp, its flag saved,
## a TALK event for <shop>_gag, nothing paid; a second talk shows only what
## it left and no stamp; quitting and continuing keeps it spent. The Head
## Cook stands in the Castle Kitchens. The dialogue is checked in
## test/scene/shop_secrets_dialogue_test.gd; the six shop caches in
## caches_test and citadel_placement_test.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("shop_secrets_%d" % Time.get_ticks_usec())
	_make()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _make() -> void:
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func _region() -> Region:
	return _router.current_region()


func _p() -> Player:
	return _region().player(1)


func _gag() -> ShopGag:
	return _region().get_node("ShopGag") as ShopGag


func _stamps() -> int:
	var n: int = 0
	for s: Node in get_tree().get_nodes_in_group(&"world_stamps"):
		if not (s as WorldStamp).done:
			n += 1
	return n


## Talks to [param t] through the interact sensor until the box closes.
func _talk(t: Talkable) -> void:
	_p().global_position = t.global_position + Vector2(0, 40)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(t.is_prompt_showing()).override_failure_message(String(t.npc_id)).is_true()
	assert_bool(_p().try_interact()).is_true()
	var box: DialogueBox = _p().modal as DialogueBox
	assert_object(box).is_not_null()
	box.auto_step = false
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 80:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).override_failure_message(String(t.npc_id)).has_size(1)
	assert_bool(_p().has_modal()).is_false()


func test_every_gag_plays_once_and_stays_spent() -> void:
	_gs.new_game()
	_router.start_game()
	var cores: int = _gs.wallet().cores
	var shards: int = _gs.wallet().shards
	for i: int in ShopSecrets.GAG_SHOPS.size():
		var shop: StringName = ShopSecrets.GAG_SHOPS[i]
		_router.go_to(shop, &"door")
		var g: ShopGag = _gag()
		assert_object(g).override_failure_message(String(shop)).is_not_null()
		assert_bool(g.is_used()).is_false()
		assert_str(g.prompt_text()).is_equal(ShopSecrets.PROMPTS[i])
		var talked: Array[StringName] = []
		g.talked.connect(func(npc: StringName, _pl: Player) -> void: talked.append(npc))
		await _talk(g)
		assert_array(talked).is_equal([StringName("%s_gag" % shop)])
		assert_bool(_gs.data.flag(ShopSecrets.flag(shop))).override_failure_message(String(shop)).is_true()
		assert_object(g.last_stamp).is_not_null()
		assert_str(g.last_stamp.text).is_equal(ShopSecrets.STAMPS[i])
		assert_that(g.last_stamp.color).is_equal(WorldStamp.COLOR_GREEN)
		assert_str(g.prompt_text()).is_equal(ShopSecrets.DONE_PROMPT)
		# Again: the talk runs, nothing plays.
		var first: WorldStamp = g.last_stamp
		var stamps: int = _stamps()
		await _talk(g)
		assert_array(talked).has_size(2)
		assert_object(g.last_stamp).is_same(first)
		assert_int(_stamps()).is_less_equal(stamps)
		assert_bool(g.use()).is_false()
	# Nothing paid, and only the nine flags (and nothing else) are new.
	assert_int(_gs.wallet().cores).is_equal(cores)
	assert_int(_gs.wallet().shards).is_equal(shards)
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		assert_bool(_gs.data.flag(ShopSecrets.flag(shop))).is_true()


func test_a_spent_gag_stays_spent_after_quit_and_continue() -> void:
	_gs.new_game()
	_router.start_game()
	_router.go_to(&"smile_studio", &"door")
	await _talk(_gag())
	assert_bool(_gag().is_used()).is_true()
	_gs.save()
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_router.go_to(&"smile_studio", &"door")
	assert_bool(_gag().is_used()).is_true()
	assert_str(_gag().prompt_text()).is_equal(ShopSecrets.DONE_PROMPT)
	assert_bool(_gag().use()).is_false()
	# Another shop's is still fresh.
	_router.go_to(&"office_of_forms", &"door")
	assert_bool(_gag().is_used()).is_false()


func test_a_gag_plays_for_whoever_reads_it_first_by_night_too() -> void:
	_gs.new_game()
	_gs.set_phase(DayPhase.NIGHT)
	_router.start_game()
	_router.go_to(&"parfumerie_exquise", &"door")
	await _talk(_gag())
	assert_bool(_gs.data.flag(ShopSecrets.flag(&"parfumerie_exquise"))).is_true()


func test_the_head_cook_stands_in_the_castle_kitchens() -> void:
	_gs.new_game()
	_router.start_game()
	_router.go_to(&"castle_kitchens", &"door")
	var cook: KitchenCook = _region().get_node("KitchenCook") as KitchenCook
	assert_object(cook).is_not_null()
	var talked: Array[StringName] = []
	cook.talked.connect(func(npc: StringName, _pl: Player) -> void: talked.append(npc))
	var cores: int = _gs.wallet().cores
	await _talk(cook)
	assert_array(talked).is_equal([KitchenCook.COOK])
	assert_int(_gs.wallet().cores).is_equal(cores)
