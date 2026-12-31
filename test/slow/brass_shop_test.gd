extends GdUnitTestSuite
## Slice 4.5 chunk 5 (plan section 4.6) in play: the keepers' shops, the soup
## pot, the candle, the Smelling Salts and camp's Curiosities shelf. The
## rules themselves are in test/unit/brass_goods_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const C: StringName = &"citadel"
const HEROES: Array[StringName] = [&"brute", &"gunslinger", &"vampire"]

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("brass_shop_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _start(coins: int = 0, players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_gs.recruit_hero(&"vampire")
	_gs.add_coins(coins)
	return _router.start_game() as Region


func _go(scene: StringName, spawn: StringName = &"door") -> Region:
	return _router.go_to(scene, spawn) as Region


func _p(index: int = 1) -> Player:
	return _router.current_region().player(index)


func _hp(index: int = 1) -> Health:
	return _p(index).party.active_slot().health


func _tick(p: Player = null) -> void:
	(p if p != null else _p()).step(DT, Vector2.ZERO, Vector2.ZERO, false)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _continue() -> Region:
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	return _router.start_game() as Region


func _keeper() -> ShopKeeper:
	return _router.current_region().get_node("ShopKeeper") as ShopKeeper


## Talks to [param npc] to the end; returns its lines ("Speaker: text").
func _talk(npc: Talkable) -> Array[String]:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var lines: Array[String] = []
	var ended: Array[bool] = []
	var box: DialogueBox = npc.interact(_p())
	box.auto_step = false
	box.line_shown.connect(func(who: String, text: String) -> void: lines.append("%s: %s" % [who, text]))
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 200:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).override_failure_message("%s never ends" % npc.npc_id).has_size(1)
	return lines


## Opens the keeper's shop in [param interior] without the talk.
func _shop(interior: StringName) -> BrassShop:
	_go(interior)
	return _keeper().open_shop(_p())


func _buy(interior: StringName) -> bool:
	var shop: BrassShop = _shop(interior)
	var bought: bool = shop.choose()
	shop.close()
	return bought


func _pot() -> SoupPot:
	_go(WorldMap.CITADEL, &"mess_hall_door")
	return _router.current_region().get_node("SoupPot") as SoupPot


## A blow that takes the active hero down.
func _down(p: Player = null) -> void:
	var who: Player = p if p != null else _p()
	who.party.tick(10.0)  # past any swap-in or salts safety
	who.take_damage(9999.0)


# --- the talk and the shop ---

func test_every_selling_keepers_talk_ends_and_then_opens_his_shop() -> void:
	_start(1)
	var runs: int = 0
	for shop_id: StringName in _always_open():
		_go(shop_id)
		var goods: Array[StringName] = BrassGoods.for_shop(shop_id)
		for hero: StringName in HEROES:
			_p().change_party([hero])
			for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
				_gs.set_phase(phase)
				for beaten: bool in [false, true]:
					_gs.data.set_flag(QuestGate.BOSS_FLAG, beaten)
					for owned: bool in [false, true]:
						_own_everything(owned)
						var lines: Array[String] = await _talk(_keeper())
						var what: String = "%s %s %s %s %s: %s" % [shop_id, hero, phase, beaten, owned, lines]
						assert_int(lines.size()).override_failure_message(what).is_greater_equal(3)
						# He ends on what he sells, in his own words.
						assert_str(lines[-1]).override_failure_message(what) \
							.starts_with(_keeper().speaker_name + ": ")
						var shop: BrassShop = _p().modal as BrassShop
						assert_object(shop).override_failure_message(what).is_not_null()
						if shop == null:
							return
						assert_array(shop.row_ids()).is_equal(goods)
						assert_str(shop.title_text()).is_equal(WorldMap.scene_name(shop_id))
						assert_int(_gs.wallet().coins).override_failure_message(what).is_equal(1)
						shop.close()
						runs += 1
	assert_int(runs).is_equal(12 * 3 * 2 * 2 * 2)


## Every selling keeper but the Barber-Dentist, who has only the mud kid's IOU.
func _always_open() -> Array:
	return (BrassGoods.SHOPS[C] as Dictionary).keys().filter(
		func(id: StringName) -> bool: return id != &"teeth_pulled")


## Mud Kid Plan, part 2: his talk ends in the shop only while the IOU is open.
func test_the_barber_dentist_opens_only_for_an_open_iou() -> void:
	_start(100)
	_go(&"teeth_pulled")
	for hero: StringName in HEROES:
		_p().change_party([hero])
		for state: Array in [[2, false], [3, false], [3, true]]:
			_gs.data.mud_kid.stage = state[0]
			_gs.data.mud_kid.iou_paid = state[1]
			var lines: Array[String] = await _talk(_keeper())
			var open: bool = _gs.data.mud_kid.owes()
			assert_bool(lines[-1].contains("mud boy's paper")).is_equal(open)
			assert_bool(_p().modal is BrassShop).is_equal(open)
			if open:
				assert_array((_p().modal as BrassShop).row_ids()).is_equal([BrassGoods.MUD_IOU])
				_p().modal.call(&"close")


func _own_everything(on: bool) -> void:
	for list: Array[StringName] in [_gs.data.health_certificates, _gs.data.purse_extensions,
			_gs.data.soup_pots, _gs.data.gags_owned]:
		list.clear()
	if on:
		_gs.data.health_certificates.append(C)
		_gs.data.purse_extensions.append(C)
		_gs.data.soup_pots.append(C)
		_gs.data.gags_owned.append_array(GagItems.IDS)


func test_a_one_offs_sales_line_changes_once_it_is_bought() -> void:
	_start()
	for shop_id: StringName in _always_open():
		var good: StringName = BrassGoods.for_shop(shop_id)[0]
		_go(shop_id)
		_own_everything(false)
		var before: String = (await _talk(_keeper()))[-1]
		_p().modal.call(&"close")
		_own_everything(true)
		var after: String = (await _talk(_keeper()))[-1]
		var one_off: bool = BrassGoods.LASTING.has(good) or GagItems.IDS.has(good)
		assert_bool(before != after).override_failure_message(String(shop_id)).is_equal(one_off)


func test_a_keeper_with_nothing_to_sell_opens_nothing() -> void:
	_start(100)
	_go(&"madame_fortuna")
	await _talk(_keeper())
	assert_bool(_p().has_modal()).is_false()


func test_a_talk_cut_short_opens_no_shop() -> void:
	_start(100)
	_go(&"leaky_ledger")
	var box: DialogueBox = _keeper().interact(_p())
	await get_tree().process_frame
	box.close()
	assert_bool(_p().has_modal()).is_false()


func test_light_tax_comes_first_and_the_next_talk_sells() -> void:
	_start(100)
	_gs.data.quests[LightTax.QUEST] = {"stage": LightTax.PIECES_STAGE, "done": false}
	_gs.set_phase(DayPhase.NIGHT)
	_go(&"wick_and_wax")
	await get_tree().process_frame
	await _talk(_keeper())
	assert_bool(_gs.has_key_item(LightTax.CASINGS)).is_true()
	assert_bool(_p().has_modal()).is_false()
	await _talk(_keeper())
	assert_object(_p().modal as BrassShop).is_not_null()


func test_the_press_that_ended_the_talk_never_buys() -> void:
	_start(100)
	var shop: BrassShop = _shop(&"leaky_ledger")
	Input.action_press("p1_interact")
	shop.handle_input("p1")
	assert_int(_gs.data.tonics).is_equal(0)
	Input.action_release("p1_interact")


func test_the_panel_is_on_the_screen() -> void:
	_start(100)
	_gs.data.mud_kid.stage = MudKid.MEDICINE
	for shop_id: StringName in BrassGoods.SHOPS[C]:
		var shop: BrassShop = _shop(shop_id)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_bool(Rect2(0, 0, 960, 540).encloses(shop.get_global_rect())) \
			.override_failure_message("%s %s" % [shop_id, shop.get_global_rect()]).is_true()
		shop.close()


# --- buying ---

func test_tonics_fill_the_belt_and_no_more() -> void:
	_start(100)
	var shop: BrassShop = _shop(&"leaky_ledger")
	assert_str(shop.rows()[0]).contains("Tonic  [10 Brass]  0/3 carried")
	for i: int in 3:
		assert_bool(shop.choose()).is_true()
	assert_bool(shop.choose()).is_false()
	assert_str(shop.rows()[0]).contains("3/3 carried, belt full")
	assert_int(_gs.data.tonics).is_equal(3)
	assert_int(_gs.wallet().coins).is_equal(70)
	assert_int(_on_disk().tonics).is_equal(3)


func test_too_little_brass_buys_nothing() -> void:
	_start(9)
	assert_bool(_buy(&"leaky_ledger")).is_false()
	assert_int(_gs.wallet().coins).is_equal(9)
	assert_int(_gs.data.tonics).is_equal(0)


func test_each_lasting_one_sells_once_and_is_kept() -> void:
	_start(350)
	var before: Dictionary = {}
	for id: StringName in HEROES:
		before[id] = _p().slot_for(id).health.max_hp
	for shop_id: StringName in [&"notary_of_notaries", &"knot_exactly", &"mess_hall"]:
		assert_bool(_buy(shop_id)).override_failure_message(String(shop_id)).is_true()
		assert_bool(_buy(shop_id)).override_failure_message(String(shop_id)).is_false()
	assert_int(_gs.wallet().coins).is_equal(350 - 60 - 30 - 30)
	assert_int(_gs.wallet().coin_limit).is_equal(450)
	_continue()
	assert_array(_gs.data.health_certificates).is_equal([C])
	assert_array(_gs.data.purse_extensions).is_equal([C])
	assert_array(_gs.data.soup_pots).is_equal([C])
	assert_int(_gs.wallet().coin_limit).is_equal(450)
	assert_float(_p().slot_for(&"brute").health.max_hp).is_equal(147.0)
	assert_float(_p().slot_for(&"gunslinger").health.max_hp).is_equal(84.0)
	assert_float(_p().slot_for(&"vampire").health.max_hp).is_equal(105.0)


func test_the_leaky_ledgers_cache_still_opens_after_the_shop() -> void:
	_start(100)
	assert_bool(_buy(&"leaky_ledger")).is_true()
	var spot: CacheSpot = _router.current_region().get_node("Cache") as CacheSpot
	_gs.set_phase(DayPhase.NIGHT if spot.cache_phase() == CacheDef.Phase.NIGHT else DayPhase.DAY)
	spot.hatch.interact(_p())
	assert_bool(_gs.is_cache_opened(spot.cache_id)).is_true()


# --- soup ---

func test_no_pot_and_no_soup_before_it_is_paid_for() -> void:
	_start(100)
	var pot: SoupPot = _pot()
	assert_bool(pot.is_set_up()).is_false()
	assert_bool(pot.is_in_group(&"interactables")).is_false()
	assert_bool((pot.get_node("Sign") as Label).visible).is_true()
	assert_object(pot.interact(_p())).is_null()
	assert_bool(_gs.buy_good(BrassGoods.SOUP, C)).is_false()
	assert_int(_gs.wallet().coins).is_equal(100)


func test_the_pot_hangs_outside_once_paid_for_and_after_a_reload() -> void:
	_start(100)
	assert_bool(_buy(&"mess_hall")).is_true()
	for reload: bool in [false, true]:
		if reload:
			_continue()
		var pot: SoupPot = _pot()
		assert_bool(pot.is_set_up()).is_true()
		assert_bool((pot.get_node("Sign") as Label).visible).is_false()
		# Reached on foot, through the interact sensor.
		_p().global_position = pot.global_position + Vector2(0, 24)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().process_frame
		assert_bool((pot.get_node("Prompt") as Label).visible).is_true()
		assert_bool(_p().try_interact()).is_true()
		var shop: BrassShop = _p().modal as BrassShop
		assert_object(shop).is_not_null()
		assert_array(shop.row_ids()).is_equal([BrassGoods.SOUP])
		shop.close()


func test_soup_raises_everyone_once_per_rest_and_ends_exactly() -> void:
	_start(100)
	_gs.data.soup_pots.append(C)
	var shop: BrassShop = _pot().interact(_p())
	_hp().current = 100.0
	assert_bool(shop.choose()).is_true()
	assert_bool(shop.choose()).is_false()
	assert_str(shop.rows()[0]).contains("one bowl per rest")
	shop.close()
	_tick()
	assert_float(_hp().max_hp).is_equal(161.0)
	assert_float(_hp().current).is_equal(121.0)
	assert_float(_p().slot_for(&"vampire").health.max_hp).is_equal(115.0)
	# Quitting keeps it.
	_continue()
	assert_float(_hp().max_hp).is_equal(161.0)
	assert_bool(_gs.buy_good(BrassGoods.SOUP, C)).is_false()
	var camp: Region = _router.current_region()
	camp.rest_at(camp.campfire(&"camp"))
	assert_float(_hp().max_hp).is_equal(140.0)
	assert_float(_hp().current).is_equal(140.0)
	assert_float(_p().slot_for(&"gunslinger").health.max_hp).is_equal(80.0)
	assert_float(_p().slot_for(&"vampire").health.max_hp).is_equal(100.0)
	assert_bool(_gs.buy_good(BrassGoods.SOUP, C)).is_true()


func test_a_wipe_ends_soup_and_candle() -> void:
	_start(100)
	_gs.data.soup_pots.append(C)
	assert_bool(_gs.buy_good(BrassGoods.SOUP, C)).is_true()
	assert_bool(_gs.buy_good(BrassGoods.CANDLE, C)).is_true()
	_tick()
	_down()
	_down()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_array(_gs.data.until_rest).is_empty()
	assert_float(_hp().max_hp).is_equal(140.0)


# --- the candle ---

func test_the_candle_widens_the_light_until_a_rest() -> void:
	_start(100, 2)
	_gs.set_phase(DayPhase.NIGHT)
	assert_bool(_buy(&"wick_and_wax")).is_true()
	assert_bool(_buy(&"wick_and_wax")).is_false()
	_continue()
	for i: int in [1, 2]:
		var light: HeroLight = _router.current_region().hero_light(_p(i))
		light.refresh()
		assert_bool(light.enabled).is_true()
		assert_float(light.radius()).is_equal_approx(360.0, 0.01)
	var camp: Region = _router.current_region()
	camp.rest_at(camp.campfire(&"camp"))
	var after: HeroLight = camp.hero_light(_p())
	after.refresh()
	assert_float(after.radius()).is_equal_approx(220.0, 0.01)


func test_the_candle_does_not_light_a_dark_zone() -> void:
	_start(100)
	_gs.set_phase(DayPhase.NIGHT)
	_gs.buy_good(BrassGoods.CANDLE, C)
	_go(WorldMap.CITADEL, &"wick_and_wax_door")
	var street: DarkZone = _router.current_region().get_node("BakersRowDark") as DarkZone
	street.refresh()
	assert_bool(street.is_dark()).is_true()


# --- the Smelling Salts ---

func test_the_salts_wait_for_the_last_hero_and_work_once() -> void:
	_start(100)
	assert_bool(_buy(&"parfumerie_exquise")).is_true()
	assert_bool(_buy(&"parfumerie_exquise")).is_false()
	_go(WorldMap.TEST_FIELD, &"field_fire").process_mode = Node.PROCESS_MODE_DISABLED
	var wipes: Array[bool] = []
	_p().wiped.connect(func() -> void: wipes.append(true))
	# The partner steps in: no salts.
	_down()
	assert_int(_gs.data.salts).is_equal(1)
	assert_str(String(_p().active_hero_id())).is_equal("gunslinger")
	var at := Vector2(300, 300)
	_p().global_position = at
	# The last one: up again at 30%, where they stood, safe for 1.5 s.
	_down()
	assert_int(_gs.data.salts).is_equal(0)
	assert_int(_on_disk().salts).is_equal(0)
	assert_array(wipes).is_empty()
	assert_float(_hp().current).is_equal_approx(24.0, 0.001)
	assert_vector(_p().global_position).is_equal(at)
	assert_bool(_p().party.slots[0].is_dead()).is_true()
	assert_float(_p().take_damage(5.0)).is_equal(0.0)
	var stamps: Array[String] = []
	for n: Node in _router.current_region().get_children():
		if n is WorldStamp:
			stamps.append((n as WorldStamp).text)
	assert_array(stamps).is_equal(["REVIVED. FEE PENDING."])
	for i: int in 88:
		_tick()
	assert_bool(_p().is_invulnerable()).is_true()
	for i: int in 4:
		_tick()
	assert_bool(_p().is_invulnerable()).is_false()
	# None left: a wipe.
	_down()
	assert_array(wipes).has_size(1)


func test_the_salts_save_a_party_of_one() -> void:
	_start()
	_gs.data.salts = 1
	_p().change_party([&"vampire"])
	_down()
	assert_float(_hp().current).is_equal_approx(30.0, 0.001)
	assert_int(_gs.data.salts).is_equal(0)


func test_the_salts_keep_the_boss_fight_going() -> void:
	_start()
	_gs.data.salts = 1
	var r: Region = _go(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	r.process_mode = Node.PROCESS_MODE_DISABLED
	var arena: BossArena = r.get_node("BossArena") as BossArena
	arena._setup()  # deferred in play; without it no wipe would reset him
	arena.start_fight()
	var boss_hp: Health = arena.boss.health
	boss_hp.damage(50.0)
	var left: float = boss_hp.current
	_down()
	_down()
	assert_int(_gs.data.salts).is_equal(0)
	assert_bool(arena.is_fighting()).is_true()
	assert_float(boss_hp.current).is_equal(left)
	_down()
	assert_bool(arena.is_fighting()).is_false()


func test_in_two_player_the_salts_save_whoever_would_wipe_first() -> void:
	_start(0, 2)
	_gs.data.salts = 1
	_router.current_region().process_mode = Node.PROCESS_MODE_DISABLED
	_down(_p(2))
	_down(_p(2))
	assert_int(_gs.data.salts).is_equal(0)
	assert_bool(_p(2).party.is_wiped()).is_false()
	assert_bool(_p(1).party.active_slot().is_dead()).is_false()


# --- the gags and the shelf ---

func _shelf() -> CuriositiesShelf:
	return _router.current_region().get_node("CuriositiesShelf") as CuriositiesShelf


func test_each_gag_is_bought_once_and_the_shelf_shows_exactly_those() -> void:
	_start(350)
	assert_dict(_shelf().items).is_empty()
	var owned: Array[StringName] = []
	var spent: int = 0
	for shop_id: StringName in _always_open():
		var good: StringName = BrassGoods.for_shop(shop_id)[0]
		if not GagItems.IDS.has(good):
			continue
		assert_bool(_buy(shop_id)).override_failure_message(String(good)).is_true()
		assert_bool(_buy(shop_id)).override_failure_message(String(good)).is_false()
		owned.append(good)
		spent += Tuning.economy.gag_price(good)
		_go(WorldMap.CAMP, &"camp_fire")
		assert_array(_shelf().items.keys()).contains_exactly_in_any_order(owned)
		for id: StringName in owned:
			assert_vector((_shelf().items[id] as Node2D).position).is_equal(CuriositiesShelf.spot(id))
	assert_int(owned.size()).is_equal(6)
	assert_int(_gs.wallet().coins).is_equal(350 - spent)
	_continue()
	assert_array(_shelf().items.keys()).contains_exactly_in_any_order(GagItems.IDS)


func test_every_item_is_reached_on_foot_and_plays() -> void:
	_start()
	_gs.own_all_gags()
	await get_tree().process_frame
	for id: StringName in GagItems.IDS:
		var item: Curiosity = _shelf().items[id] as Curiosity
		_p().global_position = item.global_position + Vector2(0, 26)
		for i: int in 3:
			await get_tree().physics_frame
		await get_tree().process_frame
		assert_bool((item.get_node("Prompt") as Label).visible).override_failure_message(String(id)).is_true()
		assert_bool(_p().try_interact()).is_true()
		assert_bool(item.playing > 0.0 or item.bubble.is_showing()) \
			.override_failure_message("%s did not play" % id).is_true()


func test_the_hats_tag_gains_a_line_each_time_and_remembers() -> void:
	_start()
	_gs.own_all_gags()
	_shelf().refresh()
	for i: int in 3:
		(_shelf().items[GagItems.HAT] as Curiosity).interact(_p())
		assert_str((_shelf().items[GagItems.HAT] as Curiosity).bubble.text).is_equal(GagItems.tag_text(i + 1))
	_continue()
	for i: int in 9:
		(_shelf().items[GagItems.HAT] as Curiosity).interact(_p())
	assert_str((_shelf().items[GagItems.HAT] as Curiosity).bubble.text).is_equal(GagItems.tag_text(8))
	assert_int(_gs.data.counter(GagItems.TAG_COUNTER)).is_equal(8)


func test_the_stamp_rejects_a_random_camp_object_for_a_few_seconds() -> void:
	_start()
	_gs.own_all_gags()
	_shelf().refresh()
	var item: Curiosity = _shelf().items[GagItems.STAMP] as Curiosity
	assert_int(item.stamp_targets().size()).is_greater_equal(5)
	var hit: Dictionary = {}
	item.rng.seed = 7
	for i: int in 20:
		assert_bool(item.interact(_p())).is_true()
		assert_bool(item.interact(_p())).is_false()  # still coming down
		assert_str(item.last_stamp.text).is_equal("REJECTED")
		hit[item.last_target] = true
		item.last_stamp.auto_step = false
		item.last_stamp.step(2.9)
		assert_bool(item.last_stamp.done).is_false()
		item.last_stamp.step(0.2)
		assert_bool(item.last_stamp.done).is_true()
		item.step(1.0)
	assert_int(hit.size()).is_greater(2)
	assert_int(item.stamp_targets().find(_shelf())).is_equal(-1)


func test_the_shelf_stands_clear_of_camps_other_things() -> void:
	var camp: Region = _start()
	for id: StringName in GagItems.IDS:
		var at: Vector2 = _shelf().global_position + CuriositiesShelf.spot(id)
		assert_bool(Rect2(64, 64, camp.world_size().x - 128, camp.world_size().y - 128).has_point(at)).is_true()
		for spot: Vector2 in CampResidents.SPOTS.values():
			assert_float(at.distance_to(spot)).is_greater(80.0)
		assert_float(at.distance_to(camp.gunsmith_stall().global_position)).is_greater(80.0)


# --- the Ledger ---

func test_the_ledger_page_lists_it_all_and_fits_the_screen() -> void:
	_start()
	_go(WorldMap.CITADEL, &"citadel_wharf_fire")  # the page lists visited regions
	_go(WorldMap.CAMP, &"camp_fire")
	_gs.data.tonics = 1
	_gs.data.until_rest.append(BrassGoods.CANDLE)
	var fire: Campfire = _router.current_region().campfires()[0]
	var menu: CampfireMenu = CampfireMenu.open_for(_p(), fire)
	menu.select_item("Ledger")
	menu.choose()
	var text: String = "\n".join(menu.info_lines())
	assert_str(text).contains("[ ] Soup Pot").contains("Carried: Tonic 1").contains("Untaxed Candle")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(Rect2(0, 0, 960, 540).encloses(menu.get_global_rect())) \
		.override_failure_message(str(menu.get_global_rect())).is_true()
