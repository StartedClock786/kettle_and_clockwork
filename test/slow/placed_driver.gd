extends "res://test/slow/main_path_driver.gd"
## The placed driver (moved here from slice4_acceptance_test.gd in Slice 4.5
## chunk 8): what the acceptance runs do once the walking is proven, shared by
## slice4_acceptance_test.gd and slice4_5_acceptance_test.gd. It holds no test
## of its own.
##
## The party goes from place to place by the router and by placement, and ends
## its fights with single lethal hits (the quests' own tests fight them
## properly). Everything else is the real thing: Interact through the sensor,
## real talks, real flares from the Gunslinger's kit, real rests through the
## Campfire's menu, real purchases over the counter.

var _blow: Hitbox = null
var _blow_from: Node2D = null


func _ready_the_blow() -> void:
	_blow_from = auto_free(Node2D.new())
	add_child(_blow_from)
	_blow = auto_free(HeroKit.make_hitbox("Blow"))


# --- quests both slices' runs play ---

## Gus's four upgrades bought from the run's own wallet, then the quest, the
## lamps lit by real prototype flares, and the Flare Round over the counter.
func _all_light_tax() -> void:
	_party([&"gunslinger", &"brute"])
	await _camp()
	# Slice 4.5: Ricochet III waits for stall level 2, the Flare Round for 3.
	await _buy(GunsmithShop.STALL_ROW)
	for id: StringName in LightTax.GUNSMITH_UPGRADES:
		await _buy(id)
	await _physics(2)
	var word: Talkable = _region().gunsmith_stall().get_node("GusWord") as Talkable
	assert_bool(word.visible).is_true()
	await _speak(word)
	assert_int(_quest_stage(LightTax.QUEST)).is_equal(LightTax.PIECES_STAGE)
	await _rest(&"camp", DayPhase.NIGHT)
	await _city(&"wick_and_wax_door")
	await _speak(_node("OldHettie") as Talkable)
	await _enter(&"wick_and_wax")
	await _speak(_node("ShopKeeper") as Talkable)
	await _enter(&"customs_house")
	await _speak(_node("CustomsClerk") as Talkable)
	assert_int(_quest_stage(LightTax.QUEST)).is_equal(LightTax.BENCH_STAGE)
	await _city(&"wick_and_wax_door")
	await _speak(_node("GusBench") as Talkable)
	assert_bool(LightTax.lamps_run(_gs.data)).is_true()
	await _physics(3)
	var row: BakersRowLamps = _node("BakersRowLamps") as BakersRowLamps
	assert_int(row.wardens_left()).is_equal(LightTax.WARDEN_SPOTS.size())
	for w: Enemy in row.wardens():
		_strike(w)
	_strike(row.monk_spawner.enemy)
	await _physics(2)
	assert_int(row.wardens_left()).is_equal(0)
	for i: int in row.lamps.size():
		await _flare_at(row.lamps[i].global_position)
		assert_bool(row.lamps[i].is_lit()).override_failure_message("lamp %d" % i).is_true()
	assert_bool(LightTax.row_lit(_gs.data)).is_true()
	assert_bool(_gs.has_key_item(LightTax.FORMULA)).is_true()
	await _physics(3)
	await _speak(row.notice, LightTax.OPTIONS.find(LightTax.BURN))
	await _camp()
	word = _region().gunsmith_stall().get_node("GusWord") as Talkable
	assert_bool(word.visible).is_true()
	await _speak(word)
	await _physics(2)
	assert_bool(_p().modal is GunsmithShop).is_true()
	if _p().has_modal():
		_p().modal.call(&"close")
	await _buy(GunsmithShop.STALL_ROW)
	await _buy(LightTax.FLARE_UPGRADE)
	_assert_done(LightTax.QUEST)


## Slice 4.5: the soldiers led in (each put on the doorstep), the posts
## broken by the soldiers' own attacks, and out through the door.
func _all_structurally_unsound() -> void:
	await _city(&"toll_house_door")
	await _speak(_node("Agnes") as Talkable)
	var site: TollHouseSite = _node("TollHouseSite") as TollHouseSite
	await _physics(3)
	for kind: int in ChaseRules.KIND_COUNT:
		_p().global_position = StructurallyUnsound.DOOR + Vector2(0, 90)
		site.soldiers[kind].global_position = StructurallyUnsound.DOOR + Vector2(-60, 60)
		site.soldiers[kind].dormant = false
		await _physics(3)
		assert_bool(StructurallyUnsound.is_delivered(_gs.data, kind)).is_true()
	await _enter(&"toll_house")
	var works: TollHouseWorks = _node("TollHouseWorks") as TollHouseWorks
	await _physics(3)
	for post: int in HousePosts.COUNT:
		for kind: int in ChaseRules.KIND_COUNT:
			for hit: int in 3:
				if works.posts.fallen == post and works.posts.needs(kind):
					works.strike(kind, TollHouseWorks.POST_SPOTS[post], 20.0, 0.0)
	assert_int(_quest_stage(StructurallyUnsound.QUEST)).is_equal(StructurallyUnsound.RETURN_STAGE)
	await _physics(3)
	assert_bool(works.is_collapsing()).is_true()
	await _city(&"toll_house_door")
	await _speak(_node("Agnes") as Talkable)
	_assert_done(StructurallyUnsound.QUEST)


# --- helpers ---

func _assert_done(id: StringName) -> void:
	assert_bool(_gs.quests.state.is_done(id)).override_failure_message("%s not done (stage %d)" % [
		id, _quest_stage(id)]).is_true()


## No quest on the Errands page (it goes on listing the keepsakes held).
func _assert_no_errands() -> void:
	for line: String in _gs.errand_lines():
		assert_bool(line == QuestRules.NO_ERRANDS or line.begins_with("Key items: ")) \
			.override_failure_message(line).is_true()


func _node(path: String) -> Node:
	var n: Node = _region().get_node_or_null(path)
	assert_object(n).override_failure_message("no %s in %s" % [path, _router.current_scene_id]).is_not_null()
	return n


func _go_to(scene: StringName, spawn: StringName) -> void:
	_router.go_to(scene, spawn)
	await _frames(2)
	await _physics(2)
	assert_str(String(_router.current_scene_id)).is_equal(String(scene))


func _city(spawn: StringName) -> void:
	await _go_to(WorldMap.CITADEL, spawn)


func _enter(interior: StringName) -> void:
	await _go_to(interior, &"door")


func _camp() -> void:
	await _go_to(WorldMap.CAMP, &"camp_fire")


func _party(ids: Array[StringName]) -> void:
	_p().change_party(ids)
	_gs.set_party(1, ids)
	assert_array(_p().party_ids()).is_equal(ids)


## F1 Pretend active, cycled until it reads [param hero].
func _pretend(hero: StringName) -> void:
	for i: int in 5:
		if _gs.pretend_hero == hero:
			return
		_gs.cycle_pretend_hero()
	assert_str(String(_gs.pretend_hero)).is_equal(String(hero))


## Stands player 1 [param offset] from [param target] and presses Interact
## through the sensor.
func _use(target: Area2D, offset: Vector2 = Vector2(0, 24)) -> void:
	_p().global_position = target.global_position + offset
	await _physics(3)
	assert_bool(_p().try_interact()).override_failure_message(
		"nothing to interact with at %s" % target.name).is_true()
	await _physics(1)


## Talks to [param npc] to the end, taking response [param pick] at a choice.
func _speak(npc: Talkable, pick: int = 0) -> void:
	if npc == null:
		return
	_p().global_position = npc.global_position + Vector2(0, 26)
	await _physics(3)
	_p().try_interact()
	assert_bool(npc.is_talking()).override_failure_message("%s does not talk" % npc.name).is_true()
	var box: DialogueBox = _p().modal as DialogueBox
	if box == null:
		return
	box.auto_step = false
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 240:
		if not ended.is_empty():
			break
		box.press_dash()
		if box.is_choosing():
			box.select(pick)
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).override_failure_message("%s never stopped talking" % npc.name).has_size(1)
	await _physics(1)


## Rests at the Campfire [param id] through its menu, waking at [param phase].
func _rest(id: StringName, phase: StringName) -> void:
	# The Citadel has no Campfire: rest in camp, then come back by the kettle.
	var kettle: bool = WorldMap.CAMP_DOORS.has(id)
	if kettle:
		_router.go_to(WorldMap.CAMP, &"camp_fire")
	var fire_id: StringName = WorldMap.CAMP_CAMPFIRE if kettle else id
	var fire: Campfire = _region().campfire(fire_id)
	_p().global_position = fire.global_position + Vector2(0, 24)
	await _physics(3)
	assert_bool(_p().try_interact()).is_true()
	var menu: CampfireMenu = _p().modal as CampfireMenu
	assert_object(menu).is_not_null()
	if menu == null:
		return
	menu.select_item("Rest")
	menu.choose()
	assert_bool(menu.select_item(DayPhase.label(phase))).is_true()
	menu.choose()
	if _p().has_modal():
		_p().modal.call(&"close")
	assert_str(String(_gs.phase())).is_equal(String(phase))
	assert_str(String(_gs.data.respawn_campfire)).is_equal(String(fire_id))
	if kettle:
		_router.go_to(WorldMap.camp_door_scene(id), WorldMap.camp_door_spawn(id))
	await _physics(3)


## Buys [param id] over Gus's counter.
func _buy(id: StringName) -> void:
	var shop: GunsmithShop = _region().gunsmith_stall().interact(_p())
	assert_bool(shop.select_id(id)).override_failure_message("%s not on the shelf" % id).is_true()
	assert_bool(shop.choose()).override_failure_message("cannot buy %s: %s, wallet %d Cores, %d Brass, %s" % [
		id, shop.row_text(id), _gs.wallet().cores, _gs.wallet().coins,
		_gs.wallet().materials]).is_true()
	shop.close()
	await _physics(1)


## One lethal blow by player 1 (or, with [param from], a push of
## [param knockback] from that side).
func _strike(e: Enemy, from: Vector2 = Vector2(-30, 0), knockback: float = 0.0) -> void:
	if e == null:
		assert_object(e).is_not_null()
		return
	_blow.source = _p()
	if knockback > 0.0:
		_blow_from.global_position = e.global_position + from
		_blow.source = _blow_from
	_blow.source_id = _p().active_hero_id()
	_blow.damage = 99999.0
	_blow.knockback = knockback
	e.receive_hit(_blow)


## Fells [param e] as soon as it can be hit (a Digger only above ground).
func _fell(e: Enemy) -> void:
	for i: int in 60 * 15:
		if not is_instance_valid(e) or not e.alive:
			return
		if e.is_targetable():
			_strike(e)
		await _physics(1)
	assert_bool(is_instance_valid(e) and e.alive).is_false()


## The Citadel's living enemies that count toward the kill count.
func _counted_enemies() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for c: EncounterCluster in _region().clusters():
		out.append_array(c.living_members())
	return out


## Fires a real flare from the Gunslinger's kit (E held half a second) at
## [param at], once whichever cooldown applies is ready.
func _flare_at(at: Vector2) -> void:
	var p: Player = _p()
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	p.global_position = at + Vector2(-150, 0)
	await _physics(1)
	for i: int in 60 * 8:  # the signature cooldown is 7 s, the prototype's 1 s
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false)
	p.global_position = at + Vector2(-150, 0)
	var shots: Array[FlareShot] = []
	var note_shot := func(s: FlareShot) -> void: shots.append(s)
	kit.flare_fired.connect(note_shot)
	for i: int in 32:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
	kit.flare_fired.disconnect(note_shot)
	assert_int(shots.size()).override_failure_message("no flare at %s" % at).is_equal(1)
	if shots.is_empty():
		return
	var shot: FlareShot = shots[0]
	shot.auto_step = false
	for i: int in 60:
		if shot.done or shot.global_position.distance_to(at) < 20.0:
			break
		shot.step(DT)
	if not shot.done:
		shot.explode()
	await _physics(2)


func _horace(fire: StringName) -> Talkable:
	return _region().campfire(fire).get_node_or_null(HoraceGiver.NODE_NAME) as Talkable


func _cache(id: StringName) -> CacheSpot:
	for n: Node in get_tree().get_nodes_in_group(&"cache_spots"):
		if _region().is_ancestor_of(n) and (n as CacheSpot).cache_id == id:
			return n as CacheSpot
	assert_bool(false).override_failure_message("no cache %s" % id).is_true()
	return null


func _spot(id: StringName) -> HeroSpot:
	for n: Node in get_tree().get_nodes_in_group(&"hero_spots"):
		if _region().is_ancestor_of(n) and (n as HeroSpot).spot_id == id:
			return n as HeroSpot
	assert_bool(false).override_failure_message("no spot %s" % id).is_true()
	return null


static func _nearest_point(at: Vector2, points: Array[Vector2]) -> Vector2:
	var best: Vector2 = points[0]
	for q: Vector2 in points:
		if at.distance_squared_to(q) < at.distance_squared_to(best):
			best = q
	return best
