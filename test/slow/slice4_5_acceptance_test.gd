extends "res://test/slow/placed_driver.gd"
## Slice 4.5 chunk 8 (plan section 6, chunk 8): the acceptance.
##
## - **No farming:** a New Game clears each cluster of the Citadel once,
##   through every enemy's real death and real drops, does one stamp quest,
##   *Light Tax* and *Structurally Unsound*, and then buys the whole of
##   section 4.3's Citadel table over the real counters from the run's own
##   wallet, quitting and continuing after every purchase.
## - **Persistence:** everything brass can buy, bought twice over: once in one
##   go and once quitting after every purchase, ends in the identical save.
## - **Migration:** a real finished Slice 4 save (the 100% run's, written by
##   Slice 4's own build at e17604e) continues with every move working.
## - **2P:** two rigs share coins, levels, lasting upgrades and tonics.
##
## The Slice 4 main-path and 100% runs, at the new prices, are
## slice4_acceptance_test.gd; the 1,000-seed check of the same budget is
## citadel_affordability_test.gd.

const SLICE4_V3_SAVE: String = "res://test/fixtures/slice4_save_v3.json"
const C: StringName = WorldMap.CITADEL
const GUS: StringName = &"gunsmith"
## Section 4.3: the Citadel's list, in brass.
const NEEDED: int = 316
const COUNTED: int = 91
## Gus's shelf in an order it sells in: the stall's row is the next level.
const GUS_ORDER: Array[StringName] = [GunsmithShop.STALL_ROW, &"gs_ricochet_2",
	&"gs_ricochet_3", &"gs_heavy_rounds", &"gs_wide_volley", GunsmithShop.STALL_ROW,
	&"gs_flare_round"]

## Quit and continue after every purchase.
var _quit_after_buying: bool = false
var _purchases: int = 0
var _spent: int = 0


func before_test() -> void:
	super()
	_ready_the_blow()
	_quit_after_buying = false
	_purchases = 0
	_spent = 0


# --- no farming ---

func test_one_clear_buys_the_whole_citadel_list_from_its_own_wallet(timeout: int = RUN_TIMEOUT) -> void:
	_gs.new_game()
	_router.start_game()
	# The Garlic Keepers, six of the 91, come with the Vampire's rescue.
	_gs.data.set_flag(VampireRescue.ARRIVED_FLAG, true)
	await _city(WorldMap.CITADEL_ENTRY_SPAWN)
	var dropped: int = await _clear_every_cluster_once()
	if is_failure():
		return
	# A purse is never more than full, and a full one covers the list.
	await _camp()
	assert_int(_gs.wallet().coins).is_equal(mini(dropped, _gs.wallet().coin_limit))
	assert_int(_gs.wallet().coins).is_greater_equal(NEEDED)
	await _collateral()
	prints("one clear: %d brass dropped, %d in the purse; %d Cores, %s" % [dropped,
		_gs.wallet().coins, _gs.wallet().cores, _gs.wallet().materials])

	var purse: int = _gs.wallet().coins
	_quit_after_buying = true
	await _all_light_tax()  # Gus's five moves and both stall levels
	if is_failure():
		return
	assert_int(_spent).is_equal(156)
	for id: StringName in [&"notary_of_notaries", &"knot_exactly", &"mess_hall"]:
		await _buy_from(id, BrassGoods.for_shop(id)[0])
	await _all_structurally_unsound()
	await _buy_campfire_level()
	if is_failure():
		return

	assert_int(_purchases).is_equal(11)
	assert_int(_spent).is_equal(NEEDED)
	# Every coin spent came from the one clear, and nothing was killed again.
	assert_int(_gs.wallet().coins).is_equal(purse - NEEDED)
	assert_int(_gs.region(C).kill_count).is_equal(COUNTED)
	var d: SaveData = _on_disk()
	assert_array(d.upgrades_owned).contains_exactly_in_any_order(
		LightTax.GUNSMITH_UPGRADES + ([LightTax.FLARE_UPGRADE] as Array[StringName]))
	assert_int(d.stall_level(GUS)).is_equal(StallRules.LAST)
	assert_int(d.campfire_level).is_equal(2)
	for list: Array[StringName] in [d.health_certificates, d.purse_extensions, d.soup_pots]:
		assert_array(list).is_equal([C])


## Ends every counted enemy of the Citadel once, cluster by cluster. Returns
## the brass they dropped.
func _clear_every_cluster_once() -> int:
	var dropped: Array[int] = [0]
	_region().loot_director().pickup_spawned.connect(func(p: Pickup) -> void:
		if p.kind == PickupRules.Kind.COIN:
			dropped[0] += p.amount)
	for c: EncounterCluster in _region().clusters():
		if c.cluster_id() == &"gilded_c1" and _p().active_hero_id() != &"gunslinger":
			_party([&"gunslinger", &"brute"])  # its Audit Notice asks for her
		for tick: int in 60 * 15:
			for e: Enemy in c.living_members():
				_strike(e)
			if c.is_cleared():
				break
			# What is left is under ground: a Digger comes up for a hero.
			var mound: Vector2 = c.living_members()[0].global_position
			if _p().global_position.distance_to(mound) > 200.0:
				_p().global_position = mound + Vector2(80, 0)
			await _physics(1)
		assert_bool(c.is_cleared()).override_failure_message(String(c.cluster_id())).is_true()
	assert_int(_gs.region(C).kill_count).is_equal(COUNTED)
	return dropped[0]


## *Collateral*, the first stamp quest: one Core.
func _collateral() -> void:
	await _city(&"edmunds_bakery_door")
	await _speak(_node("Edmund") as Talkable)
	await _enter(Collateral.WARD)
	await _speak(_node("WardMatron") as Talkable)
	await _speak(_node("WardIvy") as Talkable)
	await _city(&"edmunds_bakery_door")
	await _speak(_node("Edmund") as Talkable)
	_assert_done(Collateral.QUEST)


# --- persistence ---

func test_quitting_after_every_purchase_ends_in_the_identical_save(timeout: int = RUN_TIMEOUT) -> void:
	await _buy_everything()
	if is_failure():
		return
	var reference: Dictionary = SaveCodec.to_dict(_on_disk())
	var bought: int = _purchases
	# 7 at Gus's, 2 Campfire levels, 3 tonics, 3 lasting upgrades, the
	# candle, the salts, 6 gags, a bowl of soup, the eel lady's eels and
	# licence, and the mud kid's IOU.
	assert_int(bought).is_equal(27)
	assert_int(_quits).is_equal(0)
	_purchases = 0
	_quit_after_buying = true
	await _buy_everything()
	assert_int(_purchases).is_equal(bought)
	assert_int(_quits).is_equal(bought)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(reference)


## A New Game that buys all there is for brass, over the counters. (The money
## is not the point here: the purse is topped up before each purchase.)
func _buy_everything() -> void:
	_gs.new_game()
	_router.start_game()
	_gs.add_cores(7)
	_gs.add_material(Wallet.BRASS_SCRAP, 10)
	_gs.add_material(Wallet.WAX_SEAL, 1)
	_gs.give_key_item(LightTax.FORMULA)
	_gs.data.quests[StructurallyUnsound.QUEST] = {
		"stage": StructurallyUnsound.STAGE_COUNT, "done": true}
	_gs.data.mud_kid.stage = MudKid.MEDICINE  # his IOU is there to be paid
	for id: StringName in GUS_ORDER:
		_fill_purse()
		await _buy(id)
	for level: int in 2:
		_fill_purse()
		await _buy_campfire_level()
	for shop: StringName in BrassGoods.SHOPS[C]:
		for good: StringName in BrassGoods.for_shop(shop):
			for i: int in Tuning.economy.tonic_max if good == BrassGoods.TONIC else 1:
				_fill_purse()
				await _buy_from(shop, good)
	_fill_purse()
	await _city(&"mess_hall_door")
	await _use(_node("SoupPot") as Area2D)
	await _choose(_p().modal as ShopPanel, BrassGoods.SOUP)
	for list: Array in [_gs.data.upgrades_owned, _gs.data.gags_owned, _gs.data.until_rest]:
		assert_array(list).is_not_empty()
	assert_int(_gs.data.gags_owned.size()).is_equal(GagItems.IDS.size())
	assert_int(_gs.data.until_rest.size()).is_equal(2)


func _fill_purse() -> void:
	_gs.add_coins(_gs.wallet().coin_limit)


# --- migration ---

func test_a_finished_slice4_save_continues_with_all_its_moves(timeout: int = RUN_TIMEOUT) -> void:
	var text: String = FileAccess.get_file_as_string(SLICE4_V3_SAVE)
	var old: Dictionary = JSON.parse_string(text)
	assert_int(int(old["version"])).is_equal(3)
	assert_array(old["upgrades_owned"]).has_size(5)
	SaveStoreTestHelper.write_raw(_dir.path_join("save_slot_1.json"), text)
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	await _physics(2)
	# What Slice 4.5 adds starts empty; the stall fits the moves owned.
	assert_int(_gs.data.stall_level(GUS)).is_equal(StallRules.LAST)
	assert_int(_gs.wallet().coins).is_equal(0)
	assert_int(_gs.data.campfire_level).is_equal(1)
	assert_int(_gs.data.tonics).is_equal(0)
	assert_array(_gs.data.gags_owned).is_empty()
	# Everything the old file holds is in the new one.
	assert_int(_gs.save()).is_equal(OK)
	var now: Dictionary = _file()
	assert_int(int(now["version"])).is_equal(SaveData.VERSION)
	for key: String in old:
		if key == "version":
			continue
		if old[key] is Dictionary:
			for sub: String in old[key]:
				assert_that(now[key][sub]).override_failure_message(
					"%s.%s" % [key, sub]).is_equal(old[key][sub])
		else:
			assert_that(now[key]).override_failure_message(key).is_equal(old[key])

	# All five moves work, in the shot, the fan and the flare themselves.
	_party([&"gunslinger", &"brute"])
	await _city(&"citadel_garrison_fire")
	var kit: GunslingerKit = _p().active_kit() as GunslingerKit
	var stats: HeroStats = Tuning.hero(&"gunslinger")
	var shot: Projectile = kit.fire_shot(Vector2.RIGHT)
	assert_float(shot.damage).is_equal_approx(stats.attack_damage * 1.2, 0.001)
	assert_int(shot.chain.max_bounces).is_equal(3)
	assert_int(kit.fire_volley(Vector2.RIGHT).size()).is_equal(7)
	assert_bool(kit.owns_flare()).is_true()
	await _flare_at(_p().global_position + Vector2(150, 0))
	# Gus has nothing left to sell, and the new things are open to it: kills
	# past its old count drop brass, which buys a Campfire level from Agnes.
	await _camp()
	var shop: GunsmithShop = _region().gunsmith_stall().interact(_p())
	for id: StringName in shop.row_ids():
		assert_int(shop.row_state(id)).override_failure_message(String(id)) \
			.is_equal(ShopRules.RowState.OWNED)
	shop.close()
	await _city(&"citadel_garrison_fire")
	var fallen: int = 0
	for e: Enemy in _counted_enemies().slice(0, 40):
		_strike(e)
		fallen += int(not e.alive)  # a Digger under ground is not hit
	assert_int(fallen).is_greater(20)
	assert_int(_gs.region(C).kill_count).is_equal(
		int(old["regions"]["citadel"]["kill_count"]) + fallen)
	await _all_structurally_unsound()
	await _buy_campfire_level()
	assert_int(_on_disk().campfire_level).is_equal(2)


# --- 2P ---

func test_two_rigs_share_coins_levels_and_tonics() -> void:
	_gs.player_count = 2
	_gs.new_game()
	_gs.data.quests[StructurallyUnsound.QUEST] = {
		"stage": StructurallyUnsound.STAGE_COUNT, "done": true}
	_router.start_game()
	await _city(&"citadel_garrison_fire")
	assert_int(_region().players().size()).is_equal(2)
	var one: Player = _region().player(1)
	var two: Player = _region().player(2)
	# Each picks up a coin: one purse.
	two.global_position = one.global_position + Vector2(200, 0)
	_region().loot_director().spawn_coins(120, one.global_position)
	_region().loot_director().spawn_coins(100, two.global_position)
	assert_bool(await _until(func() -> bool: return _gs.wallet().coins == 220, 120)).is_true()

	# What one buys is there for the other: a stall level, tonics, health.
	await _camp()
	one = _region().player(1)
	two = _region().player(2)
	var gus: GunsmithShop = _region().gunsmith_stall().interact(two)
	assert_bool(gus.select_id(GunsmithShop.STALL_ROW)).is_true()
	assert_bool(gus.choose()).is_true()
	gus.close()
	gus = _region().gunsmith_stall().interact(one)
	assert_str(gus.row_text(GunsmithShop.STALL_ROW)).contains("Stall level 3")
	assert_str(gus.wallet_text()).contains("Brass 180/350")
	gus.close()
	var agnes: CampShop = _agnes_door().open_shop(two)
	assert_bool(agnes.choose()).is_true()
	agnes.close()
	await _enter(&"leaky_ledger")
	for i: int in [1, 2]:
		var ledger: BrassShop = (_node("ShopKeeper") as ShopKeeper).open_shop(_region().player(i))
		assert_bool(ledger.choose()).is_true()
		ledger.close()
	assert_int(_gs.data.tonics).is_equal(2)
	await _enter(&"notary_of_notaries")
	var notary: BrassShop = (_node("ShopKeeper") as ShopKeeper).open_shop(_region().player(1))
	assert_bool(notary.choose()).is_true()
	notary.close()
	assert_int(_gs.wallet().coins).is_equal(220 - 40 - 40 - 20 - 60)

	# Both are healthier; player 2 drinks, then player 1, from one belt.
	await _camp()
	for i: int in [2, 1]:
		var p: Player = _region().player(i)
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
		var hp: Health = p.party.active_slot().health
		assert_float(hp.max_hp).is_equal(roundf(Tuning.hero(p.active_hero_id()).max_hp * 1.05))
		p.global_position = _region().campfire(&"camp").global_position + Vector2(600, 0)
		hp.current = hp.max_hp * 0.2
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, false, true)
		assert_float(hp.fraction()).override_failure_message("player %d" % i) \
			.is_equal_approx(0.55, 0.001)
		assert_int(_gs.data.tonics).is_equal(i - 1)
	# The bought Campfire level warms both.
	for p: Player in _region().players():
		p.global_position = _region().campfire(&"camp").global_position + Vector2(0, 40)
	_fast(true)
	var warm: bool = await _until(func() -> bool:
		return _region().players().all(func(p: Player) -> bool:
			return p.party.active_slot().health.fraction() > 0.79), 60 * 8)
	_fast(false)
	assert_bool(warm).is_true()
	var d: SaveData = _on_disk()
	assert_array([d.wallet.coins, d.stall_level(GUS), d.campfire_level, d.tonics]) \
		.is_equal([60, 2, 2, 0])


# --- buying ---

## Over Gus's counter ([method _all_light_tax] buys through this too).
func _buy(id: StringName) -> void:
	var price: int = _gs.stall_price(GUS) if id == GunsmithShop.STALL_ROW \
			else int(_gs.upgrades.spec(id).cost[Wallet.COINS])
	var before: int = _gs.wallet().coins
	await super(id)
	await _bought(before, price)


## Talks to the keeper of [param interior] to the end and buys [param good].
func _buy_from(interior: StringName, good: StringName) -> void:
	await _enter(interior)
	await _speak(_node("ShopKeeper") as Talkable)
	await _choose(_p().modal as ShopPanel, good)


## Knocks at Agnes's door and buys the next Campfire level.
func _buy_campfire_level() -> void:
	await _camp()
	await _speak(_agnes_door())
	await _choose(_p().modal as ShopPanel, CampShop.CAMPFIRE_ROW)


func _agnes_door() -> AgnesDoor:
	var camp: CampResidents = _region().find_child("CampResidents", true, false) as CampResidents
	return (camp.resident(&"agnes") as AgnesResident).door


func _choose(shop: ShopPanel, id: StringName) -> void:
	assert_object(shop).override_failure_message("no shop for %s" % id).is_not_null()
	if shop == null:
		return
	var price: int = _gs.campfire_price() if id == CampShop.CAMPFIRE_ROW else _gs.good_price(id)
	var before: int = _gs.wallet().coins
	assert_bool(shop.select_id(id)).override_failure_message(String(id)).is_true()
	assert_bool(shop.choose()).override_failure_message("cannot buy %s: %s" % [
		id, shop.row_text(id)]).is_true()
	shop.close()
	await _bought(before, price)


## After every purchase: exactly its price is gone and the file already holds
## it, before any quit.
func _bought(before: int, price: int) -> void:
	assert_int(price).is_greater(0)
	assert_int(_gs.wallet().coins).is_equal(before - price)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(SaveCodec.to_dict(_gs.data))
	_purchases += 1
	_spent += price
	if _quit_after_buying:
		await _quit_and_continue()
