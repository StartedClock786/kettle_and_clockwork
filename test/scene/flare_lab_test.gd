extends GdUnitTestSuite
## Slice 4 chunk 5 (plan sections 4.6, 4.7 and 4.11) in the real Camp Hub
## and Lab: Gus's shelf with the Lamplighter's Formula, the Flare Round
## bought and fired from the kit, the Lab's alley brazier and its flare spot,
## the Lab's lamp row, the three stand-in hero spots, and the F1 buttons.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("flare_lab_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _camp() -> Region:
	_gs.new_game()
	return _router.start_game()


func _lab() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _panel() -> TuningPanel:
	return _region().get_node("TuningPanel") as TuningPanel


func _p1() -> Player:
	return _region().player(1)


func _own_flare() -> void:
	_gs.data.upgrades_owned.append(&"gs_flare_round")


func _burst_at(at: Vector2) -> FlareBurst:
	var b := FlareBurst.new()
	b.source = _p1()
	b.auto_step = false
	_region().add_child(b)
	b.global_position = at
	b.explode()
	return b


func _node(path: String) -> Node:
	return _region().get_node(path)


# --- Gus's shelf ---

func test_the_flare_round_is_on_gus_shelf_only_with_the_formula_and_four_upgrades() -> void:
	_camp()
	var stall: GunsmithStall = _region().gunsmith_stall()
	var shop: GunsmithShop = stall.interact(_p1())
	assert_array(shop.ids()).not_contains([&"gs_flare_round"])
	shop.close()
	assert_int(_panel().buy_all_gunsmith()).is_equal(4)
	shop = stall.interact(_p1())
	assert_array(shop.ids()).not_contains([&"gs_flare_round"])
	shop.close()
	assert_bool(_panel().give_formula()).is_true()
	assert_bool(_panel().give_formula()).is_false()
	shop = stall.interact(_p1())
	assert_array(shop.ids()).contains([&"gs_flare_round"])
	# Three Cores buy it.
	_gs.add_cores(3)
	assert_bool(shop.select_id(&"gs_flare_round")).is_true()
	assert_bool(shop.choose()).is_true()
	assert_bool(_gs.data.upgrades_owned.has(&"gs_flare_round")).is_true()
	assert_int(_gs.wallet().cores).is_equal(0)
	assert_bool(SaveStore.new(_dir).read().data.upgrades_owned.has(&"gs_flare_round")).is_true()
	shop.close()


func test_f1_buttons_exist() -> void:
	_camp()
	assert_str(_panel().give_formula_button.text).is_equal("Give Lamplighter's Formula")
	assert_str(_panel().buy_gunsmith_button.text).is_equal("Buy all Gunsmith upgrades")
	assert_bool(_gs.has_key_item(GameState.LAMPLIGHTERS_FORMULA)).is_false()
	_panel().give_formula()
	assert_bool(SaveStore.new(_dir).read().data.key_items.has(&"lamplighters_formula")).is_true()
	assert_int(_panel().buy_all_gunsmith()).is_equal(4)
	assert_int(_panel().buy_all_gunsmith()).is_equal(0)
	assert_bool(_gs.data.upgrades_owned.has(&"gs_flare_round")).is_false()


func test_the_kit_reads_the_purchase_from_the_save() -> void:
	_lab()
	var p: Player = _p1()
	p.set_lineup([&"brute", &"gunslinger"] as Array[StringName],
		[&"gunslinger", &"brute"] as Array[StringName])
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	assert_bool(kit.owns_flare()).is_false()
	_own_flare()
	assert_bool(kit.owns_flare()).is_true()


# --- the Lab's alley and flare spot ---

func test_a_flare_fired_from_the_kit_lights_the_lab_alley() -> void:
	_lab()
	_own_flare()
	var p: Player = _p1()
	p.set_physics_process(false)
	p.set_lineup([&"brute", &"gunslinger"] as Array[StringName],
		[&"gunslinger", &"brute"] as Array[StringName])
	var brazier: Flammable = _node("NightCorner/AlleyBrazier") as Flammable
	var alley: DarkZone = _node("NightCorner/DarkAlley") as DarkZone
	alley.refresh()
	assert_bool(alley.is_dark()).is_true()
	assert_bool(brazier.is_lit()).is_false()
	p.global_position = brazier.global_position + Vector2(-200, 0)
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	var shots: Array = []
	kit.flare_fired.connect(func(s: FlareShot) -> void: s.auto_step = false; shots.append(s))
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	for i: int in 30:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
	assert_int(shots.size()).is_equal(1)
	var shot: FlareShot = shots[0]
	for i: int in 120:
		shot.step(DT)
	assert_bool(shot.done).is_true()
	assert_bool(brazier.is_lit()).is_true()
	assert_bool(_gs.data.flag(&"lab_alley_lit")).is_true()
	alley.refresh()
	assert_bool(alley.is_dark()).is_false()
	assert_bool(SaveStore.new(_dir).read().data.flag(&"lab_alley_lit")).is_true()


func test_the_lab_flare_spot_pays_its_core_once_after_the_brazier_is_lit() -> void:
	_lab()
	var spot: HeroSpot = _node("NightCorner/FlareSpot") as HeroSpot
	var brazier: Flammable = _node("NightCorner/AlleyBrazier") as Flammable
	assert_bool(spot.is_flare_spot()).is_true()
	assert_bool(spot.is_in_group(&"poi")).is_true()
	assert_bool(spot.interact(_p1())).is_false()
	assert_str(spot.last_stamp.text).is_equal(HeroSpot.NOT_YET_TEXT)
	# Lit, but without the Flare Round (no move): still shut.
	brazier.ignite()
	assert_bool(spot.is_cleared()).is_true()
	assert_bool(spot.interact(_p1())).is_false()
	_own_flare()
	var cores: int = _gs.wallet().cores
	assert_bool(spot.interact(_p1())).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	assert_bool(_gs.data.flag(&"spot_lab_flare_alley")).is_true()
	assert_bool(spot.is_in_group(&"interactables")).is_false()
	assert_bool(spot.interact(_p1())).is_false()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	# Claimed for good: a reload keeps it.
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var again: HeroSpot = _node("NightCorner/FlareSpot") as HeroSpot
	assert_bool(again.is_claimed()).is_true()
	assert_bool(again.interact(_p1())).is_false()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)


func test_the_lab_lamp_row_lights_from_a_burst_within_120_px_only() -> void:
	_lab()
	var lamps: Array[Flammable] = []
	for n: String in ["Lamp1", "Lamp2", "Lamp3", "Lamp4"]:
		lamps.append(_node("FlareCorner/" + n) as Flammable)
	# Between lamps 2 and 3: 32 px to each, 96 to 1 and 4.
	var b: FlareBurst = _burst_at((lamps[1].global_position + lamps[2].global_position) / 2.0)
	assert_int(b.lit.size()).is_equal(4)
	for l: Flammable in lamps:
		assert_bool(l.is_lit()).is_true()
	var b2: FlareBurst = _burst_at(lamps[3].global_position + Vector2(121, 0))
	assert_array(b2.lit).is_empty()


# --- stand-in spots ---

func test_a_stand_in_spot_opens_only_with_its_hero_and_pays_once() -> void:
	_lab()
	var spot: HeroSpot = _node("FlareCorner/DuelistSpot") as HeroSpot
	assert_bool(spot.is_in_group(&"hero_standin")).is_true()
	# Nobody recruited.
	assert_bool(spot.interact(_p1())).is_false()
	# The stand-in recruited, but the Brute is active.
	_panel().recruit_standin(&"duelist")
	assert_bool(spot.is_open()).is_true()
	assert_bool(spot.interact(_p1())).is_false()
	# Pretend the Duelist is active.
	while _gs.pretend_hero != &"duelist":
		_panel().cycle_pretend()
	assert_bool(spot.interact(_p1())).is_true()
	assert_str(spot.last_stamp.text).is_equal("Rank: General (the Lab cat's commission)")
	assert_bool(_gs.data.flag(&"spot_lab_duelist_dummy")).is_true()
	assert_bool(spot.interact(_p1())).is_false()
	while _gs.pretend_hero != &"":
		_panel().cycle_pretend()


func test_the_other_stand_in_spots_pay_a_shortcut_and_a_core() -> void:
	_lab()
	var eng: HeroSpot = _node("FlareCorner/EngineerSpot") as HeroSpot
	var necro: HeroSpot = _node("FlareCorner/NecromancerSpot") as HeroSpot
	_panel().recruit_standin(&"engineer")
	while _gs.pretend_hero != &"engineer":
		_panel().cycle_pretend()
	# The Engineer's spot needs Power Coupling, a learned move: a stand-in owns it.
	assert_bool(necro.interact(_p1())).is_false()
	assert_bool(eng.interact(_p1())).is_true()
	assert_bool(_gs.data.flag(&"shortcut_lab_sluice")).is_true()
	assert_int(_gs.wallet().cores).is_equal(0)
	_panel().recruit_standin(&"necromancer")
	while _gs.pretend_hero != &"necromancer":
		_panel().cycle_pretend()
	assert_bool(necro.interact(_p1())).is_true()
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_bool(necro.interact(_p1())).is_false()
	assert_int(_gs.wallet().cores).is_equal(1)
	while _gs.pretend_hero != &"":
		_panel().cycle_pretend()


func test_game_state_pays_a_spot_once_whatever_calls_it() -> void:
	_lab()
	assert_bool(_gs.claim_hero_spot(&"duelist_arena_gate", HeroSpotDef.Reward.CORE)).is_true()
	assert_bool(_gs.claim_hero_spot(&"duelist_arena_gate", HeroSpotDef.Reward.CORE)).is_false()
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_bool(_gs.claim_hero_spot(&"engineer_battlement_switch", HeroSpotDef.Reward.SHORTCUT,
		&"shortcut_postern")).is_true()
	assert_bool(_gs.data.flag(&"shortcut_postern")).is_true()
	assert_bool(_gs.claim_hero_spot(&"", HeroSpotDef.Reward.CORE)).is_false()


func test_a_catalogued_spot_reads_its_row_from_the_catalog() -> void:
	_lab()
	var spot := HeroSpot.new()
	spot.spot_id = &"engineer_battlement_switch"
	_region().add_child(spot)
	assert_str(String(spot.hero)).is_equal("engineer")
	assert_str(String(spot.move)).is_equal("turret")
	assert_bool(spot.base_move).is_true()
	assert_int(spot.reward).is_equal(HeroSpotDef.Reward.SHORTCUT)
	assert_str(String(spot.shortcut_flag)).is_equal("shortcut_postern")
	spot.queue_free()


# --- tuning ---

func test_every_flare_value_has_a_slider() -> void:
	var keys: Array[String] = []
	for p: TuningParam in TuningParams.slice4():
		keys.append(p.key)
	for field: String in ["flare_hold", "speed", "max_range", "burst_radius", "burst_damage",
			"scare_time", "cloud_burn_time", "light_radius", "light_time", "ignite_radius",
			"prototype_cooldown"]:
		assert_array(keys).contains(["flare/" + field])
	var text: String = TuningParams.print_text(Tuning.globals, Tuning.matchups, Tuning.heroes,
		TuningParams.extra_from(Tuning))
	assert_str(text).contains("[flare_tuning.tres]")
	assert_str(text).contains("burst_radius = 120.0")


func test_the_flare_sliders_write_through() -> void:
	_lab()
	var panel: TuningPanel = _panel()
	assert_bool(panel.set_value("flare/burst_radius", 150.0)).is_true()
	assert_float(Tuning.flare.burst_radius).is_equal(150.0)
	assert_bool(panel.set_value("flare/flare_hold", 0.4)).is_true()
	assert_float(Tuning.flare.flare_hold).is_equal_approx(0.4, 0.0001)
