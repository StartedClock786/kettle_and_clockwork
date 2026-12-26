extends "res://test/slow/main_path_driver.gd"
## Slice 4 chunk 19 (plan section 6, chunk 19): the acceptance runs.
##
## - **Main path** (scripted input only, see main_path_driver.gd): New Game,
##   the three stamp quests, the clerk, the boss, the bridge; with the
##   starters, and with the Vampire freed first.
## - **Persistence:** the starters' main path again, quitting and continuing
##   after every step and at every quest stage, ends in the identical state.
## - **100%:** the Vampire's run goes on in the same save: a real first poop
##   and a real Tobin, every quest open to the party, all 24 caches, the
##   Flare Round bought from the run's own wallet and both Flare spots; then
##   the stand-in heroes, the three hero-locked quests and the six later-hero
##   spots; the Refund plays and every resident is at camp.
##
## The 100% part goes from place to place by the router and by placement
## (the main path does the walking), and ends its fights with single lethal
## hits (the quests' own tests fight them properly). Everything else is the
## real thing: Interact through the sensor, real talks, real flares from the
## Gunslinger's kit, real rests through the Campfire's menu.
##
## The fast half (migration, 2P-readiness, source scans) is
## slice4_two_player_slow_test.gd.

const STARTER_QUESTS: Array[StringName] = [
	&"quest_kill_34", &"quest_death_and_taxes", &"quest_heritage_tour", &"quest_light_tax",
	&"quest_small_favour_1", &"quest_over_quota",
	&"quest_structurally_unsound",
]
const LOCKED_QUESTS: Dictionary = {
	&"quest_en_garde": &"duelist", &"quest_skeleton_closet": &"necromancer",
	&"quest_overtime": &"engineer",
}
const FLARE_SPOTS: Array[StringName] = [&"flare_bakers_alley", &"flare_hedge_gate"]
const CAMP_RESIDENTS: Array[StringName] = [
	&"ivy", &"hero_34", &"mortimer", &"florian", &"ame1_intern", &"horace", &"gus_lantern",
	&"bell_hammer", &"the_refund", &"agnes",
]
## Quests that belong to the Lab, not to the Citadel.
const LAB_QUESTS: Array[StringName] = [&"quest_lab_errand", &"quest_lab_stance"]

var _blow: Hitbox = null
var _blow_from: Node2D = null
## Cores paid by quests since the 100% part began.
var _quest_cores: int = 0


# --- the runs ---

func test_the_main_path_with_the_starters(timeout: int = RUN_TIMEOUT) -> void:
	var start: int = Time.get_ticks_msec()
	await _main_path(false)
	_report("starters", start)
	if not is_failure():
		_assert_end_state(false)
		_reference = _progress(_gs.data)


func test_quitting_and_continuing_at_every_quest_stage_ends_in_the_same_state(timeout: int = RUN_TIMEOUT) -> void:
	var start: int = Time.get_ticks_msec()
	_quit_between_steps = true
	await _main_path(false)
	_report("persistence", start)
	if is_failure():
		return
	_assert_end_state(false)
	if not _reference.is_empty():
		assert_object(_progress(_gs.data)).is_equal(_reference)
	# Every stage of the main path's quests was quit at. (Stage 0 of a quest
	# is never on disk: whatever starts it also completes it.)
	for id: StringName in MAIN_QUESTS:
		for n: int in range(1, _gs.quests.def(id).stages.size() + 1):
			assert_bool(_stages_seen.has("%s:%d" % [id, n])).override_failure_message(
				"never quit at %s stage %d (%s)" % [id, n, _stages_seen.keys()]).is_true()


func test_the_main_path_with_the_vampire_then_everything_else(timeout: int = RUN_TIMEOUT) -> void:
	var start: int = Time.get_ticks_msec()
	await _main_path(true)
	_report("vampire", start)
	if is_failure():
		return
	_assert_end_state(true)
	if is_failure():
		return
	start = Time.get_ticks_msec()
	await _hundred_percent()
	prints("slice 4 100%% after the main path: real %.1f s" % ((Time.get_ticks_msec() - start) / 1000.0))


# --- 100% ---

func _hundred_percent() -> void:
	_blow_from = auto_free(Node2D.new())
	add_child(_blow_from)
	_blow = auto_free(HeroKit.make_hitbox("Blow"))
	_quest_cores = 0
	_gs.quests.paid.connect(func(cores: int, _s: int) -> void: _quest_cores += cores)
	for step: Callable in [
			_all_poop_tobin_and_a_challenge, _all_kill_34, _all_death_and_taxes,
			_all_heritage_tour, _all_light_tax, _all_small_favour, _all_over_quota,
			_all_structurally_unsound,
			_all_caches, _all_flare_spots, _all_open_is_done,
			_all_en_garde, _all_skeleton_closet, _all_overtime, _all_later_hero_spots,
			_all_at_camp, _all_end_state]:
		await step.call()
		_idle()
		if is_failure():
			fail("100%% stopped at %s" % step.get_method())
			return
		_note("%s done" % step.get_method())


## Kills on until the first poop drops by itself (and Tobin has fallen on
## the way), clearing one posted Audit challenge for its Wax Seal.
func _all_poop_tobin_and_a_challenge() -> void:
	await _city(&"citadel_garrison_fire")
	await _win_a_challenge()
	for rests: int in 4:
		for e: Enemy in _counted_enemies():
			if _gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN):
				break
			if is_instance_valid(e) and e.alive:
				_strike(e)
				await _physics(1)
		if _gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN):
			break
		await _rest(&"citadel_garrison", DayPhase.DAY)
	assert_bool(_gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_true()
	assert_int(_gs.data.poops_dropped).is_greater_equal(1)
	assert_bool(_gs.data.flag(OverQuota.due_flag(WorldMap.CITADEL))).is_true()
	var state: RegionState = _gs.region(WorldMap.CITADEL)
	assert_int(state.tobin_kill).is_greater_equal(34)
	assert_str(String(state.tobin_hero)).is_not_empty()


## Walks up to a posted notice and clears its cluster at one blow, unless
## the main path won one already.
func _win_a_challenge() -> void:
	if not _gs.region(WorldMap.CITADEL).challenges_completed.is_empty():
		return
	for ch: AuditChallenge in _region().challenges():
		if ch.def.template != ChallengeRules.Template.TIME_LIMIT or ch.is_failed() \
				or ch.cluster == null or ch.cluster.is_cleared():
			continue
		var members: Array[Enemy] = ch.cluster.living_members()
		_p().global_position = members[0].global_position + Vector2(0, 280)
		await _physics(3)
		for e: Enemy in members:
			if is_instance_valid(e) and e.alive:
				_strike(e)
		await _physics(3)
		if ch.is_completed():
			break
		# A cluster that comes in waves: strike each as it arrives.
		for i: int in 600:
			for e: Enemy in ch.cluster.living_members():
				_strike(e)
			await _physics(1)
			if ch.cluster.is_cleared():
				break
		if ch.is_completed():
			break
	assert_array(_gs.region(WorldMap.CITADEL).challenges_completed).is_not_empty()


func _all_kill_34() -> void:
	await _city(&"citadel_garrison_fire")
	await _rest(&"citadel_garrison", DayPhase.NIGHT)
	await _speak(_node("Nell") as Talkable)
	assert_int(_quest_stage(Kill34.QUEST)).is_equal(Kill34.ROSTER_STAGE)
	for row: Array in [[&"barracks", "Roster"], [&"infirmary", "Orderly"],
			[&"lost_and_found", "HelmetShelf"], [&"quartermasters", "Quartermaster"]]:
		await _enter(row[0])
		await _speak(_node(row[1]) as Talkable)
	assert_int(_quest_stage(Kill34.QUEST)).is_equal(Kill34.RETURN_STAGE)
	await _city(&"barracks_door")
	await _speak(_node("Nell") as Talkable)
	_assert_done(Kill34.QUEST)
	assert_bool(Kill34.mara_enlisted(_gs.data)).is_true()


func _all_death_and_taxes() -> void:
	await _city(&"citadel_outer_ward_fire")
	await _rest(&"citadel_outer_ward", DayPhase.DAY)
	await _speak(_node("Reaper") as Talkable)
	assert_bool(DeathAndTaxes.pending_runs(_gs.data)).is_true()
	# The squad: beaten, they slump; knocked into a coffin cart, they stay down.
	var squad: PendingSquad = _node("PendingSquad") as PendingSquad
	var zone: PendingZone = _node("PendingZone") as PendingZone
	_p().global_position = squad.global_position + Vector2(300, -200)
	await _physics(3)
	assert_int(squad.members.size()).is_equal(DeathAndTaxes.SQUAD_SIZE)
	for e: Enemy in squad.members.duplicate():
		_strike(e)
		assert_bool(e.alive and e.is_pending()).is_true()
		for i: int in 240:
			if not is_instance_valid(e) or not e.alive:
				break
			var cart: Vector2 = _nearest_point(e.global_position, zone.cart_points())
			_strike(e, (e.global_position - cart).normalized() * 40.0, 300.0)
			await _physics(4)
		assert_bool(is_instance_valid(e) and e.alive).is_false()
	await _physics(2)
	assert_bool(DeathAndTaxes.ame1_runs(_gs.data)).is_true()
	# AME-1 in the vault.
	await _enter(&"impound_vault")
	var arena: Ame1Arena = _node("Ame1Arena") as Ame1Arena
	_p().global_position = Vector2(200, 300)
	await _physics(3)
	assert_bool(arena.is_fighting()).is_true()
	assert_bool(arena.doors_locked()).is_true()
	_strike(arena.boss)
	await _physics(3)
	assert_bool(arena.doors_locked()).is_false()
	assert_bool(_gs.has_key_item(DeathAndTaxes.SCYTHE)).is_true()
	await _city(&"impound_vault_door")
	await _speak(_node("Reaper") as Talkable, DeathAndTaxes.OPTIONS.find(DeathAndTaxes.INTERN))
	_assert_done(DeathAndTaxes.QUEST)


func _all_heritage_tour() -> void:
	await _city(&"hall_of_windows_door")
	await _speak(_node("Dossie") as Talkable)
	assert_bool(HeritageTour.tour_runs(_gs.data)).is_true()
	for row: Array in [[&"", "FountainExhibit", "FountainPlaque"],
			[&"hall_of_smiles", "TourExhibit", "TourPlaque"],
			[&"guest_wing", "TourExhibit", "TourPlaque"],
			[&"", "FirstCoinExhibit", "FirstCoinPlaque"]]:
		if row[0] != &"":
			await _enter(row[0])
		elif _router.current_scene_id != WorldMap.CITADEL:
			await _city(&"guest_wing_door")
		var before: int = HeritageTour.plaques(_gs.data)
		await _speak(_node(row[1]) as Talkable)
		var plaque: TourProp = _node(row[2]) as TourProp
		await _speak(plaque)
		assert_int(HeritageTour.plaques(_gs.data)).is_equal(before + 1)
		assert_int(plaque.ambush.size()).is_equal(HeritageTour.AMBUSH_SIZE)
		for e: Enemy in plaque.ambush.duplicate():
			_strike(e)
		await _physics(2)
	# Dossie walks up to the last stop with the party beside her.
	var d: Dossie = _node("Dossie") as Dossie
	_fast(true)
	var there: bool = await _until(func() -> bool:
		_p().global_position = d.global_position + Vector2(40, 0)
		return d.has_arrived(), 60 * 120)
	_fast(false)
	assert_bool(there).is_true()
	await _speak(d, HeritageTour.OPTIONS.find(HeritageTour.TRUTH))
	_assert_done(HeritageTour.QUEST)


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


func _all_small_favour() -> void:
	await _camp()
	await _rest(&"camp", DayPhase.DAY)
	await _city(&"edmunds_bakery_door")
	await _speak(_node("Ambrose") as Talkable)
	for i: int in SmallFavour.PEBBLES.size():
		await _use(_node("Pebble%d" % (i + 1)) as Area2D)
		assert_bool(_gs.has_key_item(SmallFavour.PEBBLES[i])).is_true()
		await _speak(_node("Ambrose") as Talkable)
	_assert_done(SmallFavour.QUEST)
	assert_bool(_gs.has_key_item(SmallFavour.KEEPSAKE)).is_true()


## Horace came with the first Citadel rest after the first poop.
func _all_over_quota() -> void:
	var fire: StringName = OverQuota.waiting_campfire(_gs.data)
	assert_str(String(fire)).is_not_empty()
	await _city(WorldMap.campfire_spawn(fire))
	await _speak(_horace(fire))
	assert_bool(OverQuota.auditions_run(_gs.data)).is_true()
	for n: String in ["SheepPen", "MuleYard", "MoleLawn"]:
		var pen: AuditionPen = _node(n) as AuditionPen
		_p().global_position = pen.global_position + Vector2(0, 60)
		await _physics(2)
		for e: Enemy in pen.guards_standing():
			await _fell(e)
		await _physics(5)
		assert_bool(OverQuota.is_freed(_gs.data, pen.kind)).override_failure_message(n).is_true()
		await _speak(pen.candidate)
		assert_bool(OverQuota.is_auditioned(_gs.data, pen.kind)).override_failure_message(n).is_true()
	await _physics(2)
	await _speak(_horace(fire))
	_assert_done(OverQuota.QUEST)


func _all_caches() -> void:
	var cores: int = _gs.wallet().cores
	for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
		await _city(&"citadel_garrison_fire")
		await _rest(&"citadel_garrison", phase)
		for def: CacheDef in Tuning.caches.caches:
			if not CacheRules.is_in_phase(def.phase, phase) or _gs.is_cache_opened(def.cache_id):
				continue
			if def.interior != "":
				await _enter(def.cache_id)
			elif _router.current_scene_id != WorldMap.CITADEL:
				await _city(&"citadel_garrison_fire")
			await _use(_cache(def.cache_id).hatch, Vector2(0, 14))
			assert_bool(_gs.is_cache_opened(def.cache_id)).override_failure_message(
				String(def.cache_id)).is_true()
	assert_int(_gs.data.caches_opened.size()).is_equal(24)
	assert_int(_gs.wallet().cores).is_equal(cores + 3)
	assert_bool(_gs.receipts().is_complete()).is_true()
	assert_bool(_gs.data.flag(ReceiptSet.COMPLETE_FLAG)).is_true()


## By night, with the bought Flare Round (the shared 7 s cooldown).
func _all_flare_spots() -> void:
	await _city(&"citadel_garrison_fire")
	assert_str(String(_gs.phase())).is_equal(String(DayPhase.NIGHT))
	assert_str(String(_p().active_hero_id())).is_equal("gunslinger")
	assert_bool((_p().active_kit() as GunslingerKit).owns_flare()).is_true()
	await _flare_at((_node("AlleyBrazier") as Node2D).global_position)
	for n: String in ["HedgeBrazierWest", "HedgeBrazierEast"]:
		if not (_node(n) as Flammable).is_lit():
			await _flare_at((_node(n) as Node2D).global_position)
	var cores: int = _gs.wallet().cores
	for id: StringName in FLARE_SPOTS:
		await _use(_spot(id))
		assert_bool(_gs.is_hero_spot_claimed(id)).override_failure_message(String(id)).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	assert_bool(_gs.data.flag(&"shortcut_hedge_gate")).is_true()


## Everything open without the later heroes is done, and only that.
func _all_open_is_done() -> void:
	for id: StringName in MAIN_QUESTS + STARTER_QUESTS + [VAMPIRE_QUEST]:
		_assert_done(id)
	for id: StringName in LOCKED_QUESTS:
		assert_bool(_gs.quests.state.is_started(id)).override_failure_message(String(id)).is_false()
		assert_bool(_gs.can_start_quest(id)).override_failure_message(String(id)).is_false()
	_assert_no_errands()
	for def: HeroSpotDef in Tuning.hero_spots.spots:
		assert_bool(_gs.is_hero_spot_claimed(def.spot_id)).override_failure_message(
			String(def.spot_id)).is_equal(FLARE_SPOTS.has(def.spot_id))
	# Their givers say "not now", and nothing starts.
	await _city(&"citadel_garrison_fire")
	await _speak(_node("MortimerWardrobe") as Talkable)
	await _speak(_node("Pettibone") as Talkable)
	await _enter(&"tax_arena")
	await _speak(_node("Florian") as Talkable)
	for id: StringName in LOCKED_QUESTS:
		assert_bool(_gs.quests.state.is_started(id)).override_failure_message(String(id)).is_false()


# --- the stand-in heroes ---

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


func _all_en_garde() -> void:
	assert_bool(_gs.set_standin(&"duelist")).is_true()
	await _enter(&"tax_arena")
	await _speak(_node("Florian") as Talkable)
	assert_bool(EnGarde.bouts_run(_gs.data)).is_true()
	var arena: EnGardeArena = _node("EnGardeArena") as EnGardeArena
	for b: int in EnGarde.BOUT_COUNT:
		await _speak(_node("Herald") as Talkable)
		assert_bool(arena.is_fighting()).override_failure_message("bout %d" % b).is_true()
		assert_int(arena.bout).is_equal(b)
		assert_bool(arena.doors_locked()).is_true()
		await _physics(2)
		for e: Enemy in arena.foes.duplicate():
			_strike(e)
		await _physics(3)
		assert_bool(arena.is_fighting()).is_false()
	assert_str(String(EnGarde.route(_gs.data))).is_equal(String(EnGarde.FIGHT))
	await _physics(3)
	await _speak(_node("Florian") as Talkable)
	_assert_done(EnGarde.QUEST)


## The Makeover: three pieces, a talk, and Mortimer walks in by himself.
func _all_skeleton_closet() -> void:
	assert_bool(_gs.set_standin(&"necromancer")).is_true()
	assert_str(String(_gs.phase())).is_equal(String(DayPhase.NIGHT))
	await _city(&"pompington_manor_door")
	var m: MortimerWardrobe = _node("MortimerWardrobe") as MortimerWardrobe
	await _speak(m)
	assert_bool(SkeletonCloset.gala_runs(_gs.data)).is_true()
	await _physics(2)
	for n: String in ["GalaWig", "GalaMask", "GalaCravat"]:
		await _use(_node(n) as Area2D)
	assert_bool(SkeletonCloset.has_outfit(_gs.data)).is_true()
	await _speak(m)
	assert_bool(SkeletonCloset.dressed(_gs.data)).is_true()
	_p().global_position = SkeletonCloset.WARDROBE_AT + Vector2(100, 100)
	_fast(true)
	var gone: bool = await _until(func() -> bool: return m.is_gone(), 60 * 30)
	_fast(false)
	assert_bool(gone).is_true()
	assert_str(String(SkeletonCloset.route(_gs.data))).is_equal(String(SkeletonCloset.MAKEOVER))
	await _enter(&"pompington_manor")
	await _speak(_node("GalaMortimer") as Talkable)
	_assert_done(SkeletonCloset.QUEST)
	assert_bool(_gs.has_key_item(SkeletonCloset.DINNER_BELL)).is_true()


func _all_overtime() -> void:
	assert_bool(_gs.set_standin(&"engineer")).is_true()
	await _city(&"citadel_garrison_fire")
	await _speak(_node("Pettibone") as Talkable)
	assert_int(_quest_stage(Overtime.QUEST)).is_equal(Overtime.HATCH_STAGE)
	await _go_to(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	await _speak(_node("TallyHatch") as Talkable)
	await _physics(3)
	assert_bool((_node("BellTrainGate") as RegionGate).monitoring).is_true()
	await _go_to(WorldMap.BELL_TRAIN, WorldMap.BELL_TRAIN_DOOR_SPAWN)
	_pretend(&"engineer")
	for n: String in ["DriveWheel", "Escapement", "HammerLine"]:
		await _use(_node(n) as Area2D)
	_pretend(&"")
	assert_int(_quest_stage(Overtime.QUEST)).is_equal(Overtime.RETURN_STAGE)
	await _city(&"citadel_garrison_fire")
	await _speak(_node("Pettibone") as Talkable)
	_assert_done(Overtime.QUEST)


func _all_later_hero_spots() -> void:
	await _city(&"citadel_garrison_fire")
	var cores: int = _gs.wallet().cores
	for def: HeroSpotDef in Tuning.hero_spots.spots:
		if FLARE_SPOTS.has(def.spot_id):
			continue
		_pretend(def.hero)
		await _use(_spot(def.spot_id))
		assert_bool(_gs.is_hero_spot_claimed(def.spot_id)).override_failure_message(
			String(def.spot_id)).is_true()
	_pretend(&"")
	assert_int(_gs.wallet().cores).is_equal(cores + 3)
	assert_bool(_gs.data.flag(&"shortcut_postern")).is_true()


## The Refund plays once; every resident is there, each in its phase.
func _all_at_camp() -> void:
	await _camp()
	var camp: CampResidents = _region().find_child("CampResidents", true, false) as CampResidents
	var clerk: RefundClerk = camp.resident(&"the_refund") as RefundClerk
	assert_object(clerk).is_not_null()
	assert_bool(clerk.is_done()).is_false()
	clerk.auto_step = false
	for i: int in 60 * 30:
		if clerk.is_done():
			break
		clerk.step(DT)
	assert_bool(clerk.is_done()).is_true()
	assert_str(clerk.last_stamp.text).is_equal(RefundClerk.STAMP_TEXT)
	assert_bool(_gs.data.flag(RefundClerk.PAID_FLAG)).is_true()
	for phase: StringName in [DayPhase.NIGHT, DayPhase.DAY]:
		await _rest(&"camp", phase)
		await _physics(2)
		for id: StringName in CAMP_RESIDENTS:
			assert_object(camp.resident(id)).override_failure_message(String(id)).is_not_null()
			var def: CampResidentDef = Tuning.camp_residents.get_def(id)
			if id != &"ame1_intern":  # he follows the box off-screen
				assert_bool(_resident_here(camp.resident(id))).override_failure_message(
					"%s by %s" % [id, phase]).is_equal(ResidentRules.keeps_phase(def, phase))


## A resident's own presence (Florian's piste and shut stall stay at night).
func _resident_here(node: Node2D) -> bool:
	return (node as CampResident).present if node is CampResident else node.visible


func _all_end_state() -> void:
	for def: QuestDef in (load("res://src/data/quest_catalog.tres") as QuestCatalog).quests:
		if not LAB_QUESTS.has(def.quest_id):
			_assert_done(def.quest_id)
	_assert_no_errands()
	# Every quest of this part paid its Cores exactly once.
	var owed: int = 0
	for id: StringName in STARTER_QUESTS + LOCKED_QUESTS.keys():
		for s: QuestStageDef in _gs.quests.def(id).stages:
			owed += s.reward_cores
	assert_int(owed).is_greater_equal(6)
	assert_int(_quest_cores).is_equal(owed)
	for def: HeroSpotDef in Tuning.hero_spots.spots:
		assert_bool(_gs.is_hero_spot_claimed(def.spot_id)).is_true()
	assert_int(_gs.data.caches_opened.size()).is_equal(24)
	assert_array(_gs.data.stamps).has_size(3)
	# Nothing a quest only lent is still held.
	assert_array(_gs.data.key_items).contains_exactly_in_any_order(
		[LightTax.FORMULA, SmallFavour.KEEPSAKE, SkeletonCloset.DINNER_BELL])
	await _quit_and_continue()
	await _camp()
	# The clerk does not come back; the cheque hangs.
	var camp: CampResidents = _region().find_child("CampResidents", true, false) as CampResidents
	assert_bool((camp.resident(&"the_refund") as RefundClerk).is_done()).is_true()


# --- helpers of the 100% part ---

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
	var fire: Campfire = _region().campfire(id)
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
	assert_str(String(_gs.data.respawn_campfire)).is_equal(String(id))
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
