extends GdUnitTestSuite
## Slice 4.5 chunk 0: Brass Coins and the camp levels on the live save
## (GameState), and the new F1 buttons (plan section 4.8). Nothing here is
## visible in play yet: no kill drops a coin and no shop asks for one.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const PANEL: GDScript = preload("res://src/ui/tuning_panel.gd")

var _dir: String


func before_test() -> void:
	_dir = create_temp_dir("economy_state_%d" % Time.get_ticks_usec())
	Tuning.load_all()


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _gs(new_game: bool = true) -> Node:
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	if new_game:
		gs.new_game()
	return gs


func _panel(gs: Node) -> Node:
	var panel: Node = auto_free(PANEL.new())
	panel.game_state = gs
	add_child(panel)
	return panel


func _continued() -> SaveData:
	var gs: Node = _gs(false)
	assert_bool(gs.continue_game()).is_true()
	return gs.data


func test_coins_stop_at_the_purse_and_tell_the_screens() -> void:
	var gs: Node = _gs()
	var changes: Array[int] = [0]
	gs.wallet_changed.connect(func() -> void: changes[0] += 1)
	assert_int(gs.add_coins(340)).is_equal(340)
	assert_int(gs.add_coins(20)).is_equal(10)
	assert_int(gs.add_coins(20)).is_equal(0)
	assert_int(gs.wallet().coins).is_equal(350)
	assert_int(changes[0]).is_equal(2)


func test_a_purse_extension_and_the_tuning_move_the_limit() -> void:
	var gs: Node = _gs()
	gs.data.purse_extensions.append(&"citadel")
	assert_int(gs.add_coins(1000)).is_equal(450)
	Tuning.economy.purse_step = 150
	assert_int(gs.add_coins(1000)).is_equal(50)


func test_a_started_game_has_the_tuned_limit_before_any_coin() -> void:
	Tuning.economy.purse_base = 500
	assert_int(_gs().wallet().coin_limit).is_equal(500)


func test_continue_restores_the_purse_with_its_limit() -> void:
	var gs: Node = _gs()
	gs.data.purse_extensions.append(&"citadel")
	gs.add_coins(420)
	gs.save()
	var data: SaveData = _continued()
	assert_int(data.wallet.coins).is_equal(420)
	assert_int(data.wallet.coin_limit).is_equal(450)


func test_new_game_empties_everything_new() -> void:
	var gs: Node = _gs()
	gs.add_coins(100)
	gs.raise_stall(&"gunsmith")
	gs.raise_campfire()
	gs.add_tonic()
	gs.own_all_gags()
	gs.new_game()
	assert_dict(SaveCodec.to_dict(gs.data)).is_equal(SaveCodec.to_dict(SaveData.new()))


func test_the_stall_level_locks_no_move_yet() -> void:
	# Chunk 2 wires the gate. Until then the shop is exactly Slice 4's.
	var gs: Node = _gs()
	gs.add_cores(2)
	gs.add_material(Wallet.BRASS_SCRAP, 5)
	assert_int(gs.data.stall_level(&"gunsmith")).is_equal(1)
	assert_bool(gs.buy_upgrade(&"gs_ricochet_2")).is_true()
	assert_bool(gs.buy_upgrade(&"gs_ricochet_3")).is_true()


# --- F1 ---

func test_the_brass_button_adds_50_and_saves() -> void:
	var gs: Node = _gs()
	var panel: Node = _panel(gs)
	panel.add_coins_button.pressed.emit()
	assert_int(gs.wallet().coins).is_equal(50)
	assert_int(_continued().wallet.coins).is_equal(50)
	assert_str(panel.add_coins_button.text).is_equal("+50 Brass")


func test_the_level_buttons_stop_at_the_last_level_and_save() -> void:
	var gs: Node = _gs()
	var panel: Node = _panel(gs)
	for i: int in 2:
		assert_bool(panel.raise_stall()).is_true()
		assert_bool(panel.raise_campfire()).is_true()
	assert_bool(panel.raise_stall()).is_false()
	assert_bool(panel.raise_campfire()).is_false()
	var data: SaveData = _continued()
	assert_int(data.stall_level(&"gunsmith")).is_equal(3)
	assert_int(data.campfire_level).is_equal(3)


func test_the_tonic_and_gag_buttons() -> void:
	var gs: Node = _gs()
	var panel: Node = _panel(gs)
	for i: int in 5:
		panel.add_tonic_button.pressed.emit()
	assert_bool(panel.add_tonic()).is_false()
	assert_int(panel.own_all_gags()).is_equal(6)
	assert_int(panel.own_all_gags()).is_equal(0)
	var data: SaveData = _continued()
	assert_int(data.tonics).is_equal(3)
	assert_array(data.gags_owned).is_equal(GagItems.IDS)


func test_buying_all_gunsmith_upgrades_raises_his_stall_to_2_and_never_lowers_it() -> void:
	var gs: Node = _gs()
	var panel: Node = _panel(gs)
	assert_int(panel.buy_all_gunsmith()).is_equal(4)
	assert_int(gs.data.stall_level(&"gunsmith")).is_equal(2)
	gs.raise_stall(&"gunsmith")
	panel.buy_all_gunsmith()
	assert_int(gs.data.stall_level(&"gunsmith")).is_equal(3)
