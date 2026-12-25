extends GdUnitTestSuite
## Slice 4 chunk 12, the slow half of light_tax_test.gd (test/scene): *Light
## Tax* in the real camp, Citadel and interiors, through real talks, with a
## quit and continue at every stage (the identical state comes back each
## time). The row's lamps, Old Hettie, Gus's bench, the dark street and the
## alley are where the generator put them; Gus offers the quest at camp
## once the four upgrades are owned; by night Old Hettie, the Chandler at
## Wick & Wax and the Customs Clerk hand over the pieces; the bench builds
## the crate only with the Gunslinger; a prototype flare from the
## Gunslinger's kit lights a lamp and the stage brings its Wardens and Monk;
## the eighth lamp lights the row; the notice's choice; Gus's shelf line
## opens his shop and the purchase ends the quest. Afterwards Baker's Row
## is lit at night, the alley is still dark, and the bought Flare Round
## lights the alley's brazier for its Core.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = LightTax.QUEST
const DT: float = 1.0 / 60.0

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("light_tax_slow_%d" % Time.get_ticks_usec())
	_dirs.append(_dir)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


func after() -> void:
	for dir: String in _dirs:
		SaveStoreTestHelper.remove_tree(dir)


func _region() -> Region:
	return _router.current_region() as Region


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _stage() -> int:
	return _gs.quests.state.stage(QUEST)


func _citadel(spawn: StringName = &"wick_and_wax_door") -> Region:
	_router.go_to(WorldMap.CITADEL, spawn)
	return _region()


func _camp() -> Region:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	return _region()


func _node(path: String) -> Node:
	return _region().get_node_or_null(path)


## Talks to [param npc] as player 1 to the end, taking choice [param pick].
func _talk(npc: Talkable, pick: int = 0) -> Array[String]:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).override_failure_message("no box from %s" % npc.name).is_not_null()
	if box == null:
		return []
	box.auto_step = false
	var lines: Array[String] = []
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 200:
		if not ended.is_empty():
			break
		box.press_dash()
		if box.is_choosing():
			box.select(pick)
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


## Quits and continues: the live save must equal the file, and stays equal
## after the reload.
func _quit_and_continue() -> void:
	var before: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(before)
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(before)


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


func test_the_city_has_the_row_hettie_the_bench_the_dark_street_and_the_alley() -> void:
	_citadel()
	var row: BakersRowLamps = _node("BakersRowLamps") as BakersRowLamps
	assert_object(row).is_not_null()
	assert_int(row.lamps.size()).is_equal(8)
	for i: int in 8:
		assert_vector(row.lamps[i].global_position).is_equal(LightTax.LAMP_SPOTS[i])
		assert_bool(LightTax.on_bakers_row(row.lamps[i].global_position)).is_true()
	assert_vector(row.notice.global_position).is_equal(LightTax.LAMP_SPOTS[7] + LightTax.NOTICE_OFFSET)
	var hettie: OldHettie = _node("OldHettie") as OldHettie
	var bench: GusBench = _node("GusBench") as GusBench
	assert_vector(hettie.global_position).is_equal(LightTax.HETTIE_SPOT)
	assert_vector(bench.global_position).is_equal(LightTax.BENCH_SPOT)
	assert_int(PhaseOnly.of(hettie).when).is_equal(DayPhase.Show.NIGHT)
	assert_int(PhaseOnly.of(bench).when).is_equal(DayPhase.Show.NIGHT)
	var street: DarkZone = _node("BakersRowDark") as DarkZone
	assert_object(Rect2(street.global_position, street.size)).is_equal(LightTax.BAKERS_ROW)
	assert_bool(street.night_only).is_true()
	assert_str(String(street.lit_flag)).is_equal("bakers_row_lit")
	var alley: DarkZone = _node("BakersAlley") as DarkZone
	var spot: HeroSpot = _node("FlareBakersAlley") as HeroSpot
	assert_bool(alley.night_only).is_false()
	assert_bool(alley.contains(spot.global_position)).is_true()
	assert_str(String(spot.spot_id)).is_equal("flare_bakers_alley")
	assert_bool(spot.is_flare_spot()).is_true()
	# By day the street is not dark, and the alley is.
	street.refresh()
	alley.refresh()
	assert_bool(street.is_dark()).is_false()
	assert_bool(alley.is_dark()).is_true()
	# The interiors' handovers found their NPCs.
	_router.go_to(&"wick_and_wax", &"door")
	await get_tree().process_frame
	var h: LightTaxHandover = _node("LightTaxHandover") as LightTaxHandover
	assert_object(h.talkable).is_same(_node("ShopKeeper"))
	_router.go_to(&"customs_house", &"door")
	await get_tree().process_frame
	h = _node("LightTaxHandover") as LightTaxHandover
	assert_object(h.talkable).is_same(_node("CustomsClerk"))


func _run_whole_quest(pick: int) -> void:
	# Stage 0: Gus at camp, once the four upgrades are owned.
	_camp()
	var word: GusWord = _region().gunsmith_stall().get_node("GusWord") as GusWord
	await get_tree().process_frame
	assert_bool(word.visible).is_false()
	_gs.own_all_gunsmith_upgrades()
	await get_tree().process_frame
	assert_bool(word.visible).is_true()
	var lines: Array[String] = await _talk(word)
	assert_bool(_has(lines, "Four upgrades. You've bought everything I make.")) \
		.override_failure_message(str(lines)).is_true()
	assert_int(_stage()).is_equal(LightTax.PIECES_STAGE)
	_quit_and_continue()
	# Stage 1, by night: the three pieces.
	_gs.set_phase(DayPhase.NIGHT)
	_citadel()
	lines = await _talk(_node("OldHettie") as Talkable)
	assert_bool(_has(lines, "Phosphor from the river reeds")).override_failure_message(str(lines)).is_true()
	assert_bool(_gs.has_key_item(LightTax.FLINT)).is_true()
	_router.go_to(&"wick_and_wax", &"door")
	await get_tree().process_frame
	lines = await _talk(_node("ShopKeeper") as Talkable)
	assert_bool(_has(lines, "receipt tax")).override_failure_message(str(lines)).is_true()
	assert_bool(_gs.has_key_item(LightTax.CASINGS)).is_true()
	_quit_and_continue()
	_router.go_to(&"customs_house", &"door")
	await get_tree().process_frame
	lines = await _talk(_node("CustomsClerk") as Talkable)
	assert_bool(_has(lines, "HAZARDOUS OPTIMISM")).override_failure_message(str(lines)).is_true()
	assert_int(_stage()).is_equal(LightTax.BENCH_STAGE)
	_quit_and_continue()
	# Stage 2: the bench, only with the Gunslinger.
	_citadel(&"customs_house_door")
	var bench: GusBench = _node("GusBench") as GusBench
	await get_tree().process_frame
	assert_bool(bench.visible).is_true()
	_p().change_party([&"brute"])
	lines = await _talk(bench)
	assert_bool(_has(lines, "Bring the lad with my pistol.")).is_true()
	assert_int(_stage()).is_equal(LightTax.BENCH_STAGE)
	_p().change_party([&"gunslinger", &"brute"])
	lines = await _talk(bench)
	assert_bool(_has(lines, "PROTOTYPE")).is_true()
	assert_int(_stage()).is_equal(LightTax.LAMPS_STAGE)
	for item: StringName in LightTax.PIECES:
		assert_bool(_gs.has_key_item(item)).is_false()
	_quit_and_continue()
	# Stage 3: a prototype flare from the kit lights the first lamp; the
	# stage's Wardens and Monk are out.
	var party: Array[StringName] = [&"gunslinger", &"brute"]
	_gs.set_party(1, party)
	_citadel()
	await get_tree().process_frame
	await get_tree().process_frame
	var row: BakersRowLamps = _node("BakersRowLamps") as BakersRowLamps
	assert_int(row.wardens_left()).is_equal(4)
	assert_object(row.monk_spawner.enemy).is_not_null()
	assert_bool(row.monk_spawner.enemy.quest_enemy).is_true()
	var p: Player = _p()
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	p.global_position = row.lamps[0].global_position + Vector2(-150, 0)
	assert_bool(kit.prototype_armed()).is_true()
	var shots: Array = []
	kit.flare_fired.connect(func(s: FlareShot) -> void: shots.append(s))
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	for i: int in 30:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
	assert_int(shots.size()).is_equal(1)
	var shot: FlareShot = shots[0] as FlareShot
	shot.auto_step = false
	for i: int in 60:
		if shot.global_position.distance_to(row.lamps[0].global_position) < 20.0:
			break
		shot.step(DT)
	shot.explode()
	assert_bool(row.lamps[0].is_lit()).is_true()
	assert_int(_gs.data.counter(LightTax.LAMPS)).is_equal(1)
	_quit_and_continue()
	# The other seven (lit at once: the test is not about the fight).
	_citadel()
	row = _node("BakersRowLamps") as BakersRowLamps
	assert_bool(row.lamps[0].is_lit()).is_true()
	for i: int in range(1, 8):
		assert_bool(row.lamps[i].ignite()).is_true()
	assert_int(_stage()).is_equal(LightTax.SHELF_STAGE)
	assert_bool(_gs.has_key_item(LightTax.FORMULA)).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(0)
	_quit_and_continue()
	# The notice's choice.
	_citadel()
	row = _node("BakersRowLamps") as BakersRowLamps
	await get_tree().process_frame
	lines = await _talk(row.notice, pick)
	assert_str(String(LightTax.choice(_gs.data))).is_equal(String(LightTax.OPTIONS[pick]))
	assert_int(_gs.data.wallet.cores).is_equal(0)
	_quit_and_continue()
	# Stage 4: Gus's shelf line opens his shop; the purchase ends the quest.
	_camp()
	word = _region().gunsmith_stall().get_node("GusWord") as GusWord
	await get_tree().process_frame
	assert_bool(word.visible).is_true()
	lines = await _talk(word)
	assert_bool(_has(lines, "The real thing's on the shelf")).override_failure_message(str(lines)).is_true()
	await get_tree().process_frame
	assert_bool(_p().modal is GunsmithShop).is_true()
	_p().modal.call(&"close")
	_gs.add_cores(3)
	_gs.add_material(Wallet.BRASS_SCRAP, 3)
	_gs.add_coins(20)
	# Slice 4.5: the quest's last purchase waits for stall level 3.
	assert_bool(_gs.buy_upgrade(LightTax.FLARE_UPGRADE)).is_false()
	assert_bool(LightTax.is_done(_gs.data)).is_false()
	_gs.add_coins(60)
	assert_bool(_gs.buy_stall_level(&"gunsmith")).is_true()
	assert_bool(_gs.buy_upgrade(LightTax.FLARE_UPGRADE)).is_true()
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	_quit_and_continue()
	# Afterwards, at night: the row lit, the alley still dark; the bought
	# Flare Round lights its brazier and the spot pays its Core.
	_citadel()
	await get_tree().process_frame
	var street: DarkZone = _node("BakersRowDark") as DarkZone
	var alley: DarkZone = _node("BakersAlley") as DarkZone
	street.refresh()
	alley.refresh()
	assert_bool(street.is_dark()).is_false()
	assert_bool(alley.is_dark()).is_true()
	row = _node("BakersRowLamps") as BakersRowLamps
	for i: int in 8:
		assert_bool(row.lamps[i].is_lit()).is_true()
	assert_bool(_node("BakersRowLamps/Notice").is_in_group(&"interactables")).is_true()
	var brazier: Flammable = _node("AlleyBrazier") as Flammable
	assert_bool(brazier.ignite()).is_true()
	alley.refresh()
	assert_bool(alley.is_dark()).is_false()
	var spot: HeroSpot = _node("FlareBakersAlley") as HeroSpot
	assert_bool(spot.interact(_p())).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(1)
	_quit_and_continue()


func test_the_whole_quest_settling_the_notice() -> void:
	await _run_whole_quest(0)


func test_the_whole_quest_burning_the_notice_pays_the_same() -> void:
	await _run_whole_quest(1)
