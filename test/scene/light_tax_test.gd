extends GdUnitTestSuite
## Slice 4 chunk 12 (plan sections 2, 4.6, 4.8 quest 7 and 4.9, chunk 12
## tests): *Light Tax* in small hand-built regions, so no test depends on
## the Citadel's layout. Covered: the lamps wear the seal and take no flare
## before the lamps stage; a flare lights a lamp then (saved); the stage
## brings 4 Lamp Wardens and a Monk, quest enemies counting nothing; a
## Warden makes for the nearest lit lamp and snuffs it in 1.5 s to the
## tick, attacks only players within 60 px, and starts over when scared;
## the lamps stay lit once every Warden is down; the eighth lamp lights the
## row (the formula, the stamp, the Wardens gone, the notice readable); the
## prototype flares on Baker's Row only in the bench and lamps stages, on
## their own 1.0 s cooldown, never running out, gone afterwards; the bench
## only from the pieces to the lamps, its talk an event only with the
## Gunslinger; the pieces handed over by night only (Old Hettie, a keeper
## through [LightTaxHandover]); Gus at camp only while he has a word, the
## shelf line opening his shop; the purchase ends the quest; Baker's Row's
## dark street lifts after, the alley stays dark.
##
## Every test uses its own GameState on a temporary save directory. Enemies
## and players have their own physics off; the test drives the ticks.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const RIG: String = "res://scenes/player_rig.tscn"
const DT: float = 1.0 / 60.0
const O := QuestStageDef.Objective
## The test row: 8 lamps 125 px apart along y 100 (beyond a burst's 120 px).
const LAMP_Y: float = 100.0
const FAR: Vector2 = Vector2(880, 460)

var _dir: String
var _gs: Node
var _region: Region
var _row: BakersRowLamps


func before_test() -> void:
	_dir = create_temp_dir("light_tax_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---

## A 30 x 16 tile region with the lamp row (lamps at x 60 to 935, y 100;
## the Wardens at [param wardens]; a Monk at [param monk] unless (-1, -1);
## the prototypes armed in y 0 to 300) and a LootDirector.
func _build(region_id: StringName = &"citadel", wardens: Array[Vector2] = [],
		monk: Vector2 = Vector2(-1, -1)) -> Region:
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
	_row = BakersRowLamps.new()
	_row.name = "BakersRowLamps"
	var spots: Array[Vector2] = []
	for i: int in LampRow.COUNT:
		spots.append(Vector2(60 + 125 * i, LAMP_Y))
	_row.lamp_spots = spots
	var far: Array[Vector2] = [Vector2(5000, 5000)]
	_row.warden_spots = wardens if not wardens.is_empty() else far
	_row.monk_spot = monk
	_row.armed_rect = Rect2(0, 0, 960, 300)
	r.add_child(_row)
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


func _p() -> Player:
	return _region.player(1)


func _rules() -> QuestRules:
	return _gs.quests as QuestRules


func _stage() -> int:
	return _rules().state.stage(LightTax.QUEST)


## The quest at stage [param index] (0 to 4), straight in the save.
func _at(index: int) -> void:
	_gs.data.quests[LightTax.QUEST] = {"stage": index, "done": false}


## The lamps stage, with its Wardens and Monk placed (physics off).
func _lamps_stage() -> Array[Enemy]:
	_at(LightTax.LAMPS_STAGE)
	var out: Array[Enemy] = []
	for s: QuestEnemySpawner in _row.warden_spawners:
		var e: Enemy = s.refresh()
		if e != null:
			e.set_physics_process(false)
			out.append(e)
	if _row.monk_spawner != null:
		var m: Enemy = _row.monk_spawner.refresh()
		if m != null:
			m.set_physics_process(false)
			out.append(m)
	return out


func _lamp(i: int) -> RowLamp:
	return _row.lamps[i]


## A burst at lamp [param i], as a flare would.
func _flare_at(i: int) -> void:
	var b := FlareBurst.new()
	b.source = _p()
	b.auto_step = false
	_region.add_child(b)
	auto_free(b)
	b.global_position = _lamp(i).global_position
	b.explode()


## A rig with the Gunslinger active at [param at], frozen; owns nothing.
func _rig(at: Vector2) -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = at
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	(p.kits[1] as GunslingerKit).upgrades = UpgradeState.new(Tuning.upgrades.to_specs())
	return p


func _kit(p: Player) -> GunslingerKit:
	return p.kits[1] as GunslingerKit


## E held for [param ticks] ticks after a press tick, then released.
func _hold(p: Player, ticks: int) -> void:
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


# --- the lamps ---

func test_before_the_lamps_stage_the_lamps_wear_the_seal_and_take_no_flare() -> void:
	_build()
	await _settle()
	assert_int(_row.lamps.size()).is_equal(8)
	for stage: int in [-1, LightTax.OFFER_STAGE, LightTax.PIECES_STAGE, LightTax.BENCH_STAGE]:
		if stage >= 0:
			_at(stage)
		assert_bool(_row.shows_seal()).is_true()
		_flare_at(0)
		assert_bool(_lamp(0).is_lit()).override_failure_message("stage %d" % stage).is_false()
	assert_int(_gs.data.counter(LightTax.LAMPS)).is_equal(0)
	assert_array(_row.wardens()).is_empty()


func test_a_flare_lights_a_lamp_in_the_lamps_stage_and_it_is_saved() -> void:
	_build()
	await _settle()
	_lamps_stage()
	_flare_at(3)
	assert_bool(_lamp(3).is_lit()).is_true()
	assert_bool(_lamp(2).is_lit()).is_false()
	assert_int(_gs.data.counter(LightTax.LAMPS)).is_equal(1)
	var disk: SaveData = SaveStore.new(_dir).read().data
	assert_int(disk.counter(LightTax.LAMPS)).is_equal(1)
	assert_bool(LightTax.lamp_lit(disk, 3)).is_true()


func test_the_lamps_stage_brings_four_wardens_and_a_monk_counting_nothing() -> void:
	_build(&"citadel", [Vector2(100, 200), Vector2(200, 200), Vector2(300, 200), Vector2(400, 200)],
		Vector2(500, 250))
	await _settle()
	var enemies: Array[Enemy] = _lamps_stage()
	assert_int(enemies.size()).is_equal(5)
	var wardens: int = 0
	for e: Enemy in enemies:
		assert_bool(e.quest_enemy).is_true()
		assert_bool(e.counts_for_loot).is_false()
		assert_str(String(e.quest_id)).is_equal(String(LightTax.QUEST))
		if e is LampWarden:
			wardens += 1
			assert_str(String(e.enemy_id)).is_equal("walker")
		else:
			assert_bool(e is GarlicCenserMonk).is_true()
	assert_int(wardens).is_equal(4)
	assert_int(_row.wardens_left()).is_equal(4)
	# Out of the stage, they are taken away.
	_at(LightTax.SHELF_STAGE)
	for s: QuestEnemySpawner in _row.warden_spawners:
		assert_object(s.refresh()).is_null()
	assert_object(_row.monk_spawner.refresh()).is_null()


func test_a_warden_snuffs_the_nearest_lit_lamp_in_1_5_s() -> void:
	_build(&"citadel", [Vector2(700, 200)])
	await _settle()
	var w: LampWarden = _lamps_stage()[0] as LampWarden
	_flare_at(1)
	_flare_at(6)
	assert_int(w.goal_lamp()).is_equal(6)
	w.global_position = _lamp(1).global_position + Vector2(0, 10)
	assert_int(w.goal_lamp()).is_equal(1)
	for i: int in 89:
		w.step(DT)
	assert_bool(_lamp(1).is_lit()).is_true()
	w.step(DT)
	assert_bool(_lamp(1).is_lit()).is_false()
	assert_bool(_lamp(6).is_lit()).is_true()
	assert_int(_gs.data.counter(LightTax.LAMPS)).is_equal(1)
	# It walks on to the next lit lamp.
	assert_int(w.goal_lamp()).is_equal(6)
	var before: float = w.global_position.distance_to(_lamp(6).global_position)
	for i: int in 30:
		w.step(DT)
	assert_float(w.global_position.distance_to(_lamp(6).global_position)).is_less(before)


func test_a_warden_with_no_lamp_lit_stands() -> void:
	_build(&"citadel", [Vector2(400, 200)])
	await _settle()
	var w: LampWarden = _lamps_stage()[0] as LampWarden
	var at: Vector2 = w.global_position
	for i: int in 60:
		w.step(DT)
	assert_vector(w.global_position).is_equal(at)
	assert_int(w.goal_lamp()).is_equal(-1)


func test_a_warden_attacks_only_players_within_60_px() -> void:
	_build(&"citadel", [Vector2(400, 200)])
	await _settle()
	var w: LampWarden = _lamps_stage()[0] as LampWarden
	_p().global_position = w.global_position + Vector2(61, 0)
	w.step(DT)
	assert_object(w.target).is_null()
	_p().global_position = w.global_position + Vector2(59, 0)
	w.step(DT)
	assert_object(w.target).is_same(_p())
	# While it fights it snuffs nothing.
	_flare_at(4)
	w.global_position = _lamp(4).global_position
	_p().global_position = w.global_position + Vector2(30, 0)
	for i: int in 120:
		w.step(DT)
	assert_bool(_lamp(4).is_lit()).is_true()


func test_a_scare_starts_the_snuff_over() -> void:
	_build(&"citadel", [Vector2(400, 200)])
	await _settle()
	var w: LampWarden = _lamps_stage()[0] as LampWarden
	_flare_at(2)
	w.global_position = _lamp(2).global_position
	for i: int in 60:
		w.step(DT)
	assert_float(w.snuff_progress).is_greater(0.9)
	assert_bool(w.scare(w.global_position + Vector2(50, 0), 0.1)).is_true()
	assert_float(w.snuff_progress).is_equal(0.0)
	assert_int(w.snuff_lamp).is_equal(-1)


func test_the_lamps_stay_lit_once_every_warden_is_down() -> void:
	_build(&"citadel", [Vector2(400, 200), Vector2(460, 200)])
	await _settle()
	var ws: Array[Enemy] = _lamps_stage()
	_flare_at(0)
	_flare_at(1)
	assert_bool(_lamp(0).snuff()).is_true()
	_flare_at(0)
	for e: Enemy in ws:
		e.health.current = 0.0
		e.call(&"_die")
	assert_int(_row.wardens_left()).is_equal(0)
	assert_bool(_lamp(0).snuff()).is_false()
	assert_bool(_lamp(0).is_lit()).is_true()
	assert_bool(_lamp(1).is_lit()).is_true()


func test_the_eighth_lamp_lights_the_row() -> void:
	_build(&"citadel", [Vector2(400, 200)])
	await _settle()
	_lamps_stage()
	for i: int in LampRow.COUNT - 1:
		_flare_at(i)
	assert_int(_stage()).is_equal(LightTax.LAMPS_STAGE)
	assert_bool(_row.notice.is_readable()).is_false()
	assert_bool(_row.notice.is_in_group(&"interactables")).is_false()
	_flare_at(LampRow.COUNT - 1)
	assert_int(_stage()).is_equal(LightTax.SHELF_STAGE)
	assert_bool(_gs.has_key_item(LightTax.FORMULA)).is_true()
	assert_bool(_gs.data.flag(LightTax.ROW_LIT)).is_true()
	assert_object(_row.last_stamp).is_not_null()
	assert_str(_row.last_stamp.text).is_equal(BakersRowLamps.LIT_TEXT)
	assert_bool(_row.shows_seal()).is_false()
	for s: QuestEnemySpawner in _row.warden_spawners:
		s.refresh()
	assert_int(_row.wardens_left()).is_equal(0)
	await _settle()
	assert_bool(_row.notice.is_in_group(&"interactables")).is_true()
	for i: int in LampRow.COUNT:
		assert_bool(_lamp(i).is_lit()).is_true()
	# Saved.
	var disk: SaveData = SaveStore.new(_dir).read().data
	assert_bool(disk.flag(LightTax.ROW_LIT)).is_true()
	assert_bool(disk.key_items.has(LightTax.FORMULA)).is_true()


# --- the prototype flares ---

func test_the_prototypes_fire_on_the_row_in_the_bench_and_lamps_stages() -> void:
	_build()
	await _settle()
	for stage: int in [LightTax.BENCH_STAGE, LightTax.LAMPS_STAGE]:
		_at(stage)
		var p: Player = _rig(Vector2(300, 200))
		assert_bool(_kit(p).prototype_armed()).is_true()
		var flares: Array = _count(_kit(p).flare_fired)
		var volleys: Array = _count(_kit(p).volley_fired)
		_hold(p, 30)
		assert_int(flares.size()).override_failure_message("stage %d" % stage).is_equal(1)
		assert_int(volleys.size()).is_equal(0)
		# The signature cooldown is left alone; the prototypes' own runs.
		assert_bool(_kit(p).slot.skill_cd.is_ready()).is_true()
		assert_float(_kit(p).prototype_cd.remaining).is_equal_approx(1.0, 0.02)
		# A tap still fires Fan Volley.
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
		assert_int(volleys.size()).is_equal(1)
		for f: Variant in flares:
			(f as Node).queue_free()


func test_the_prototypes_never_run_out_on_their_own_cooldown() -> void:
	_build()
	await _settle()
	_at(LightTax.LAMPS_STAGE)
	var p: Player = _rig(Vector2(300, 200))
	var flares: Array = _count(_kit(p).flare_fired)
	# A second hold within the 1.0 s cooldown fires nothing.
	_hold(p, 30)
	_hold(p, 30)
	assert_int(flares.size()).is_equal(1)
	for n: int in 20:
		for i: int in 60:
			p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, false)
		_hold(p, 30)
	assert_int(flares.size()).is_equal(21)
	for f: Variant in flares:
		(f as Node).queue_free()


func test_no_prototypes_off_the_row_before_the_bench_or_after_the_lamps() -> void:
	_build()
	await _settle()
	for row: Array in [[LightTax.LAMPS_STAGE, Vector2(300, 400)], [LightTax.PIECES_STAGE, Vector2(300, 200)],
			[LightTax.SHELF_STAGE, Vector2(300, 200)], [-1, Vector2(300, 200)]]:
		if row[0] >= 0:
			_at(row[0])
		else:
			_gs.data.quests[LightTax.QUEST] = {"stage": LightTax.STAGE_COUNT, "done": true}
		var p: Player = _rig(row[1])
		assert_bool(_kit(p).prototype_armed()).override_failure_message(str(row)).is_false()
		var flares: Array = _count(_kit(p).flare_fired)
		var volleys: Array = _count(_kit(p).volley_fired)
		_hold(p, 30)
		assert_int(flares.size()).override_failure_message(str(row)).is_equal(0)
		# Without the Flare Round, E fires Fan Volley on the press.
		assert_int(volleys.size()).is_equal(1)


# --- the bench and the pieces ---

func _bench() -> GusBench:
	var b := GusBench.new()
	b.name = "GusBench"
	b.position = Vector2(300, 300)
	_region.add_child(b)
	_region.quest_director.wire_node(b)
	return b


func test_the_bench_stands_from_the_pieces_through_the_lamps() -> void:
	_build()
	var b: GusBench = _bench()
	await _settle()
	assert_bool(b.visible).is_false()
	assert_bool(b.is_in_group(&"interactables")).is_false()
	for stage: int in [LightTax.PIECES_STAGE, LightTax.BENCH_STAGE, LightTax.LAMPS_STAGE]:
		_at(stage)
		await _settle()
		assert_bool(b.visible).override_failure_message("stage %d" % stage).is_true()
		assert_bool(b.is_in_group(&"interactables")).is_true()
	_at(LightTax.SHELF_STAGE)
	await _settle()
	assert_bool(b.visible).is_false()
	assert_bool(b.is_in_group(&"interactables")).is_false()


func test_the_bench_talk_counts_only_with_the_gunslinger_in_the_party() -> void:
	_build()
	var b: GusBench = _bench()
	await _settle()
	_at(LightTax.BENCH_STAGE)
	_p().change_party([&"brute"])
	assert_str(String(b.talk_event_id(_p()))).is_empty()
	b.call(&"_on_finished", _p())
	assert_int(_stage()).is_equal(LightTax.BENCH_STAGE)
	_p().change_party([&"brute", &"gunslinger"])
	assert_str(String(b.talk_event_id(_p()))).is_equal("gus_bench")
	b.call(&"_on_finished", _p())
	assert_int(_stage()).is_equal(LightTax.LAMPS_STAGE)


## A keeper and its handover helper, as the generator writes them.
func _keeper(npc_id: StringName) -> Talkable:
	var k := ShopKeeper.new()
	k.name = "ShopKeeper"
	k.npc_id = npc_id
	k.speaker_name = "Chandler"
	k.start_title = "wick_and_wax"
	k.position = Vector2(200, 300)
	_region.add_child(k)
	var h := LightTaxHandover.new()
	h.name = "LightTaxHandover"
	h.npc_id = npc_id
	_region.add_child(h)
	return k


func test_a_keeper_hands_over_the_casings_by_night_only() -> void:
	_build()
	var k: Talkable = _keeper(LightTax.CHANDLER)
	await _settle()
	var h: LightTaxHandover = _region.get_node("LightTaxHandover") as LightTaxHandover
	assert_object(k.talk_override).is_same(h)
	var ctx := DialogueContext.make("brute", _gs.data)
	assert_array(h.override_talk(ctx)).is_empty()
	_at(LightTax.PIECES_STAGE)
	assert_array(h.override_talk(ctx)).is_empty()  # by day
	k.call(&"_on_finished", _p())
	assert_bool(_gs.has_key_item(LightTax.CASINGS)).is_false()
	_gs.set_phase(DayPhase.NIGHT)
	assert_array(h.override_talk(ctx)).contains_exactly([LightTax.DIALOGUE, "chandler_light_tax"])
	k.call(&"_on_finished", _p())
	assert_bool(_gs.has_key_item(LightTax.CASINGS)).is_true()
	# Once held, the keeper's own lines again.
	assert_array(h.override_talk(ctx)).is_empty()


func test_old_hettie_gives_her_flint_by_night_and_the_three_pieces_complete_the_stage() -> void:
	_build()
	var hettie := OldHettie.new()
	hettie.name = "OldHettie"
	hettie.position = Vector2(150, 300)
	_region.add_child(hettie)
	var k: Talkable = _keeper(LightTax.CHANDLER)
	await _settle()
	_at(LightTax.PIECES_STAGE)
	hettie.call(&"_on_finished", _p())
	assert_bool(_gs.has_key_item(LightTax.FLINT)).is_false()
	_gs.set_phase(DayPhase.NIGHT)
	hettie.call(&"_on_finished", _p())
	assert_bool(_gs.has_key_item(LightTax.FLINT)).is_true()
	k.call(&"_on_finished", _p())
	assert_int(_stage()).is_equal(LightTax.PIECES_STAGE)
	_gs.give_key_item(LightTax.CONFISCATED)
	assert_int(_stage()).is_equal(LightTax.BENCH_STAGE)


# --- Gus at camp, the purchase ---

func _camp() -> GunsmithStall:
	_build(&"camp")
	var stall := GunsmithStall.new()
	stall.name = "GunsmithStall"
	stall.position = Vector2(400, 300)
	_region.add_child(stall)
	_region.quest_director.wire_node(stall)
	return stall


func test_gus_has_a_word_only_once_the_four_upgrades_are_owned() -> void:
	var stall: GunsmithStall = _camp()
	await _settle()
	var word: GusWord = stall.get_node("GusWord") as GusWord
	assert_bool(word.visible).is_false()
	assert_bool(word.is_in_group(&"interactables")).is_false()
	assert_bool(word.is_in_group(&"poi")).is_false()
	_gs.own_all_gunsmith_upgrades()
	await _settle()
	assert_bool(word.visible).is_true()
	assert_bool(word.is_in_group(&"interactables")).is_true()
	# The stall is still the shop.
	assert_object(stall.interact(_p())).is_not_null()
	_p().modal.call(&"close")
	word.call(&"_on_finished", _p())
	assert_int(_stage()).is_equal(LightTax.PIECES_STAGE)
	await _settle()
	assert_bool(word.visible).is_false()


func test_the_shelf_line_opens_the_shop_and_the_purchase_ends_the_quest() -> void:
	var stall: GunsmithStall = _camp()
	await _settle()
	var word: GusWord = stall.get_node("GusWord") as GusWord
	_gs.own_all_gunsmith_upgrades()
	_at(LightTax.SHELF_STAGE)
	_gs.data.set_flag(LightTax.ROW_LIT, true)
	_gs.data.key_items.append(LightTax.FORMULA)
	await _settle()
	assert_bool(word.visible).is_true()
	word.call(&"_on_finished", _p())
	assert_bool(_p().has_modal()).is_true()
	assert_bool(_p().modal is GunsmithShop).is_true()
	_p().modal.call(&"close")
	assert_bool(LightTax.is_done(_gs.data)).is_false()
	_gs.add_cores(3)
	_gs.add_material(Wallet.BRASS_SCRAP, 3)
	_gs.add_coins(20)
	# Slice 4.5: the quest's last purchase waits for stall level 3.
	assert_bool(_gs.buy_upgrade(LightTax.FLARE_UPGRADE)).is_false()
	assert_bool(LightTax.is_done(_gs.data)).is_false()
	_gs.add_coins(60)
	assert_bool(_gs.buy_stall_level(&"gunsmith")).is_true()
	assert_bool(_gs.buy_upgrade(LightTax.FLARE_UPGRADE)).is_true()
	assert_bool(LightTax.is_done(_gs.data)).is_true()
	assert_bool(_gs.data.flag(LightTax.BOUGHT)).is_true()
	await _settle()
	assert_bool(word.visible).is_false()
	# Other purchases raise no flag.
	assert_bool(_gs.data.flag(&"upgrade_gs_ricochet_2")).is_false()


# --- the dark street ---

func test_bakers_row_lifts_its_dark_after_the_quest_the_alley_stays_dark() -> void:
	_build()
	var street := DarkZone.new()
	street.name = "Street"
	street.size = Vector2(600, 300)
	street.lit_flag = LightTax.ROW_LIT
	street.night_only = true
	_region.add_child(street)
	var alley := DarkZone.new()
	alley.name = "Alley"
	alley.size = Vector2(100, 100)
	alley.lit_flag = &"bakers_alley_lit"
	alley.position = Vector2(700, 100)
	_region.add_child(alley)
	await _settle()
	street.refresh()
	assert_bool(street.is_dark()).is_false()
	_gs.set_phase(DayPhase.NIGHT)
	street.refresh()
	alley.refresh()
	assert_bool(street.is_dark()).is_true()
	assert_bool(alley.is_dark()).is_true()
	_gs.set_flag(LightTax.ROW_LIT)
	street.refresh()
	alley.refresh()
	assert_bool(street.is_dark()).is_false()
	assert_bool(alley.is_dark()).is_true()
