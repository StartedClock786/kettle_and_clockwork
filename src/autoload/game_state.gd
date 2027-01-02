extends Node
## Owns the live save and the session. Slice 2 plan section 3, rule 2.
##
## A data service, not an event bus: scenes read from it and call methods on
## it. It emits only [signal wallet_changed], [signal upgrades_changed] and
## (Slice 4) [signal phase_changed].
## Saved data lives in [member data] ([SaveData]); session-only data (party
## HP, clusters cleared since the last rest, Runner escaped, failed
## challenges) lives in the session fields below and is never saved.
## Tests make their own instance with [method configure] and a temporary
## [SaveStore]; the autoload itself saves to [code]user://[/code].

signal wallet_changed
signal upgrades_changed
## The day/night phase changed (a rest that picked the other phase, or F1).
## Regions listen to redraw the night look and show or hide phase-only nodes.
signal phase_changed(phase: StringName)

var store: SaveStore = SaveStore.new()
var data: SaveData = SaveData.new()
var upgrades: UpgradeState = UpgradeState.new()
## The quests (Slice 3 plan section 4.8), on [member data]'s quest
## dictionary; rebuilt on New Game and Continue. The only payer of quest
## rewards (section 3 rule 2).
var quests: QuestRules = QuestRules.new(data)
## The QuestDefs [member quests] runs; null = the catalog's.
var quest_defs_override: Variant = null
## The one loot RNG (plan section 3, rule 5). Seeded at launch, not saved;
## tests replace it with [method set_rng].
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The Brass Coins' own generator (Slice 4.5 plan section 2, row 1), so coin
## rolls never shift the loot's. Tests replace it with [method set_coin_rng].
var coin_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## True between New Game / Continue and returning to the title. Only then is
## the game saved (including on quit).
var in_game: bool = false
## What the last [method probe] or [method continue_game] found on disk.
var last_status: SaveDecodeResult.Status = SaveDecodeResult.Status.MISSING
## The version a refused (TOO_NEW) save declared, for the title message.
var refused_version: int = 0

# --- session only (never saved; reset by New Game, Continue and rests) ---
## Player index -> Dictionary of hero id -> current HP. Empty = full HP.
var party_hp: Dictionary = {}
## Region id -> Array[StringName] of clusters cleared since the last rest.
var clusters_cleared: Dictionary = {}
## Region id -> true once the Loot Runner escaped since the last rest.
var runner_escaped: Dictionary = {}
## Challenge ids failed since the last rest.
var challenges_failed: Array[StringName] = []
## Campfire id -> player index -> hero id -> HP its Banked Embers have given
## since the last rest (Slice 4.5 plan section 4.4).
var embers_given: Dictionary = {}
## Citizen id -> its [CatchTrip], while the party is in another scene than one
## who is out catching fish (the eel lady). Gone after a rest in camp.
var trips: Dictionary[StringName, CatchTrip] = {}
## Player index -> index of the active hero, carried with [member party_hp]
## across scene changes.
var party_active: Dictionary = {}
## The spawn marker of the kettle ([CampDoor]) in the district the party was in
## last: where a wipe, also one indoors, lets it out of camp again.
var near_camp_door: StringName = &""
## Player index -> Array[StringName], the party of players other than 1
## (Slice 3 section 3 rule 8: party selection is per player). Player 1's
## party is saved in [member SaveData.party]. Kept across rests; cleared by
## New Game and Continue.
var parties: Dictionary = {}
## F1 Pretend active (Slice 4 section 2): a later hero id every hero-only
## check reads instead of the real active hero, or empty. Debug only, never
## saved; kept across rests, scene changes, New Game and Continue.
var pretend_hero: StringName = &""
## F1 *Tag Tobin now* (Slice 4 section 4.11): the next militia kill is Tobin,
## whatever its number. Debug only, never saved; cleared once he is tagged.
var tag_tobin_next: bool = false
## How many players the regions give rigs to. Slice 2 renders 1P only; tests
## set 2 for the 2P-readiness checks.
var player_count: int = 1


func _init() -> void:
	rng.randomize()
	coin_rng.randomize()


## Points this instance at another save location (tests: a temp directory).
func configure(p_store: SaveStore) -> void:
	store = p_store


func set_rng(p_rng: RandomNumberGenerator) -> void:
	rng = p_rng


func set_coin_rng(p_rng: RandomNumberGenerator) -> void:
	coin_rng = p_rng


# --- title screen ---

## True if a save file is on disk (whether or not it can be loaded).
func has_save() -> bool:
	return store.exists()


## Looks at the save on disk without starting a game, for the title screen.
## A corrupt file is renamed aside by the store, so afterwards
## [method has_save] is false. Returns the status, also kept in
## [member last_status].
func probe() -> SaveDecodeResult.Status:
	var result: SaveDecodeResult = store.read()
	_note(result)
	return last_status


## True if the save on disk loads (the title shows Continue only then).
func can_continue() -> bool:
	return probe() == SaveDecodeResult.Status.OK


## Deletes any save, starts fresh and writes the new save. New Game is the
## only thing that resets kill counts and Shard tallies (plan section 4.1).
func new_game() -> Error:
	store.delete()
	_start(SaveData.new())
	last_status = SaveDecodeResult.Status.OK
	return save()


## Loads the save and starts the game. Returns false (and starts nothing) if
## it is missing, corrupt or too new.
func continue_game() -> bool:
	var result: SaveDecodeResult = store.read()
	_note(result)
	if not result.is_ok():
		return false
	_start(result.data)
	return true


## Back to the title: stops saving until the next New Game or Continue.
func end_game() -> void:
	in_game = false


## Debug (F1 panel, plan section 4.9): deletes the save and leaves the game,
## so the title offers New Game only. Live data and the session start over.
func reset_save() -> void:
	store.delete()
	_start(SaveData.new())
	in_game = false
	last_status = SaveDecodeResult.Status.MISSING


# --- saving ---

## Writes the save. Does nothing outside a game (returns ERR_UNCONFIGURED).
func save() -> Error:
	if not in_game:
		return ERR_UNCONFIGURED
	return store.write(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


# --- wallet and upgrades ---

func wallet() -> Wallet:
	return data.wallet


## Adds Shards (auto-converting to Cores). Returns the Cores this made.
func add_shards(amount: int) -> int:
	var made: int = data.wallet.add_shards(amount)
	if amount > 0:
		wallet_changed.emit()
	return made


func add_cores(amount: int) -> void:
	data.wallet.add_cores(amount)
	if amount > 0:
		wallet_changed.emit()


func add_material(id: StringName, amount: int) -> void:
	data.wallet.add_material(id, amount)
	if amount > 0:
		wallet_changed.emit()


# --- Brass Coins and camp levels (Slice 4.5 plan sections 3 and 4) ---

## The live economy values; the defaults outside a tree.
func economy() -> EconomyTuning:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	if tuning != null:
		return tuning.get(&"economy") as EconomyTuning
	return EconomyTuning.new()


## Sets the purse's limit from the Purse Extensions bought and the live
## tuning. Coins already held are kept, even above a lowered limit.
func refresh_purse() -> void:
	var e: EconomyTuning = economy()
	data.wallet.coin_limit = Wallet.limit_for(data.purse_extensions.size(),
		e.purse_base, e.purse_step)


## Puts as many of [param amount] Brass Coins as fit into the purse. Returns
## how many were taken.
func add_coins(amount: int) -> int:
	refresh_purse()
	var taken: int = data.wallet.add_coins(amount)
	if taken > 0:
		wallet_changed.emit()
	return taken


## The Brass Coins the next level of [param merchant]'s stall costs, or 0 at
## the last level.
func stall_price(merchant: StringName) -> int:
	var e: EconomyTuning = economy()
	return StallRules.next_price(data.stall_level(merchant), e.stall_2_price,
		e.stall_3_price)


## Buys the next level of [param merchant]'s stall with Brass Coins, and
## saves. False, changing nothing, at the last level or when short.
func buy_stall_level(merchant: StringName) -> bool:
	var level: int = data.stall_level(merchant)
	if level >= StallRules.LAST or not data.wallet.spend({Wallet.COINS: stall_price(merchant)}):
		return false
	data.set_stall_level(merchant, level + 1)
	wallet_changed.emit()
	upgrades_changed.emit()
	save()
	return true


## Debug (F1 panel): one more level for [param merchant]'s stall, unpaid.
## Saves. False at the last level.
func raise_stall(merchant: StringName) -> bool:
	var level: int = data.stall_level(merchant)
	if level >= StallRules.LAST:
		return false
	data.set_stall_level(merchant, level + 1)
	upgrades_changed.emit()
	save()
	return true


## The Brass Coins the next Campfire level costs, or 0 at the last level.
func campfire_price() -> int:
	var e: EconomyTuning = economy()
	return CampLevels.next_price(data.campfire_level, e.campfire_2_price, e.campfire_3_price)


## Buys the next level of every Campfire with Brass Coins, and saves. False,
## changing nothing, at the last level or when short.
func buy_campfire_level() -> bool:
	if data.campfire_level >= CampLevels.LAST \
			or not data.wallet.spend({Wallet.COINS: campfire_price()}):
		return false
	data.campfire_level = CampLevels.clamped(data.campfire_level + 1)
	wallet_changed.emit()
	save()
	return true


## Debug (F1 panel): one more shared Campfire level, unpaid. Saves. False at
## the last level.
func raise_campfire() -> bool:
	if data.campfire_level >= CampLevels.LAST:
		return false
	data.campfire_level = CampLevels.clamped(data.campfire_level + 1)
	save()
	return true


## One more tonic on the belt. Saves. False when it is full.
func add_tonic() -> bool:
	if not economy().apply_to_belt().has_room(data.tonics):
		return false
	data.tonics += 1
	save()
	return true


## One tonic drunk by either player (one stack, save-wide). Saves. False when
## none is carried.
func take_tonic() -> bool:
	if data.tonics <= 0:
		return false
	data.tonics -= 1
	save()
	return true


## A hero's max HP on this save (Slice 4.5 plan section 4.6): [param base]
## plus a share per Certificate of Health and one while soup lasts.
func max_hp_for(base: float) -> float:
	var e: EconomyTuning = economy()
	return ConsumableRules.max_hp(base, data.health_certificates.size(), e.certificate_share,
		data.until_rest.has(ConsumableRules.SOUP), e.soup_share)


## Owns [param region_id]'s Certificate of Health, unpaid (F1; the shop goes
## through [method buy_good]). Saves. False for a region that sells none, or
## when it is owned already.
func give_certificate(region_id: StringName) -> bool:
	if not SaveData.UPGRADE_REGIONS.has(region_id) or data.health_certificates.has(region_id):
		return false
	data.health_certificates.append(region_id)
	save()
	return true


## Uses soup or the candle ([ConsumableRules]) until the next rest, unpaid.
## Saves. False when it was used since the last rest.
func use_until_rest(id: StringName) -> bool:
	if not ConsumableRules.use(data.until_rest, id):
		return false
	save()
	return true


## The Brass Coins [param id] costs ([BrassGoods]).
func good_price(id: StringName) -> int:
	return economy().good_price(id)


## The state of [param id]'s row in a shop of [param region_id].
func good_state(id: StringName, region_id: StringName) -> ShopRules.RowState:
	return BrassGoods.row_state(data, id, region_id, economy().tonic_max, good_price(id))


## Buys one [param id] in [param region_id] with Brass Coins, and saves.
## False, changing nothing, when it is not offered, sold out or too dear.
func buy_good(id: StringName, region_id: StringName) -> bool:
	if good_state(id, region_id) != ShopRules.RowState.AVAILABLE:
		return false
	data.wallet.spend({Wallet.COINS: good_price(id)})
	BrassGoods.give(data, id, region_id, economy().tonic_max, economy())
	refresh_purse()
	wallet_changed.emit()
	save()
	return true


## The Smelling Salts were used by either player. Saves. False when none are
## carried.
func take_salts() -> bool:
	if data.salts <= 0:
		return false
	data.salts -= 1
	save()
	return true


## Debug (F1 panel): owns every gag item, unpaid. Saves. Returns how many
## were new.
func own_all_gags() -> int:
	var count: int = 0
	for id: StringName in GagItems.IDS:
		if not data.gags_owned.has(id):
			data.gags_owned.append(id)
			count += 1
	save()
	return count


## Debug (F1 panel): sets [param region_id]'s kill count (see
## [method RegionState.set_kill_count]) and saves.
func set_kill_count(region_id: StringName, k: int, curve: LootCurve, bark_kill: int) -> void:
	region(region_id).set_kill_count(k, curve, bark_kill)
	save()


## Buys an upgrade: spends, records it and saves. False if it can't be bought.
## Slice 4 (*Light Tax*'s last stage): buying the Flare Round raises the
## saved flag [code]upgrade_gs_flare_round[/code] (a FLAG event), so the
## quest ends on the purchase, or at once if it is bought before that stage.
func buy_upgrade(id: StringName) -> bool:
	if not upgrades.buy(id, data.wallet):
		return false
	wallet_changed.emit()
	upgrades_changed.emit()
	if id == LightTax.FLARE_UPGRADE:
		set_flag(LightTax.BOUGHT)
	save()
	return true


func region(region_id: StringName) -> RegionState:
	return data.region(region_id)


# --- roster and party (Slice 3 plan section 4.1) ---

## The roster and [param player_index]'s party, cleaned (only recruited
## heroes, 1 or 2 of them).
func roster_state(player_index: int) -> RosterState:
	var ids: Array[StringName] = data.party
	if player_index != 1 and parties.has(player_index):
		ids = parties[player_index]
	return RosterState.new(data.roster, ids)


## [param player_index]'s party, active hero first.
func party_for(player_index: int) -> Array[StringName]:
	return roster_state(player_index).party


## Records [param player_index]'s party choice. Player 1's is saved.
func set_party(player_index: int, ids: Array[StringName]) -> void:
	var cleaned: Array[StringName] = RosterState.new(data.roster, ids).party
	if player_index == 1:
		data.party = cleaned
		save()
	else:
		parties[player_index] = cleaned


## Adds a hero to the roster and saves. False if already recruited or not
## a known hero.
func recruit_hero(id: StringName) -> bool:
	if not SaveData.HERO_IDS.has(id) or data.roster.has(id):
		return false
	data.roster.append(id)
	save()
	return true


# --- quests and key items (Slice 3 plan section 4.8) ---

## Tests: runs [param defs] instead of the catalog's quests (on the live
## save; kept across New Game and Continue).
func set_quest_defs(defs: Array[QuestDef]) -> void:
	quest_defs_override = defs.duplicate()
	_rebuild_quests()


## An objective happened ([QuestStageDef.Objective] and its target id).
## Completes every matching stage through QuestRules, which pays their
## rewards, and saves if anything completed. Returns the stages completed.
func quest_event(objective: QuestStageDef.Objective, target_id: StringName) -> int:
	var n: int = quests.notify(objective, target_id)
	if n > 0:
		save()
	return n


## Dialogue's advance_quest (DialogueContext.quest_handler): starts the quest
## or completes its current stage through QuestRules, and saves.
func advance_quest(quest_id: StringName) -> bool:
	if not quests.advance(quest_id):
		return false
	save()
	return true


## Sets a world or quest flag (a FLAG objective event) and saves.
func set_flag(id: StringName, value: bool = true) -> void:
	data.set_flag(id, value)
	if value:
		quest_event(QuestStageDef.Objective.FLAG, id)
	save()


func has_key_item(id: StringName) -> bool:
	return data.key_items.has(id)


## A key item picked up in the world (a COLLECT objective event); saved.
## False if already held.
func give_key_item(id: StringName) -> bool:
	if id == &"" or data.key_items.has(id):
		return false
	data.key_items.append(id)
	quest_event(QuestStageDef.Objective.COLLECT, id)
	save()
	return true


## Removes a key item and saves. False if it was not held.
func take_key_item(id: StringName) -> bool:
	if not data.key_items.has(id):
		return false
	data.key_items.erase(id)
	save()
	return true


## The Appointment Slip on the live save (Slice 3 section 4.10).
func stamp_book() -> StampBook:
	return StampBook.new(data)


## The prefix of F1's debug stamp sources ("debug_1", "debug_2", ...).
const DEBUG_STAMP_PREFIX: String = "debug_"


## F1's +1 Stamp (section 4.15): stamps the slip from the first debug source
## that has not stamped yet, through QuestRules (so the slip's flags move the
## Appointment quest as a stamp quest's stamp would), and saves. Returns the
## source used, or an empty id when the slip is full.
func add_debug_stamp() -> StringName:
	if stamp_book().is_full():
		return &""
	var i: int = 1
	while data.stamps.has(StringName(DEBUG_STAMP_PREFIX + str(i))):
		i += 1
	var source := StringName(DEBUG_STAMP_PREFIX + str(i))
	if not quests.give_stamp(source):
		return &""
	save()
	return source


## The carriage network on the live save (Slice 3 section 4.9): unlocking
## through it writes [member SaveData.carriage_stops_unlocked].
func carriages() -> CarriageNet:
	return WorldMap.carriage_net(data.carriage_stops_unlocked)


func is_stop_unlocked(stop_id: StringName) -> bool:
	return carriages().is_unlocked(stop_id)


## Unlocks a carriage stop (talking to its coachman the first time) and
## saves. False if unknown or already unlocked.
func unlock_carriage_stop(stop_id: StringName) -> bool:
	if not carriages().unlock(stop_id):
		return false
	save()
	return true


## F1: unlocks every carriage stop and saves. Returns how many were new.
func unlock_all_carriage_stops() -> int:
	var count: int = carriages().unlock_all()
	save()
	return count


## F1: sets every shortcut's flag ([constant WorldMap.SHORTCUT_FLAGS]) and
## saves.
func unlock_all_shortcuts() -> void:
	for id: StringName in WorldMap.SHORTCUT_FLAGS:
		data.set_flag(id, true)
	save()


## True once a player has entered the district (Slice 3 section 4.10).
func is_district_visited(id: StringName) -> bool:
	return data.districts_visited.has(id)


## A player entered district [param id] for the first time: recorded and
## saved. False if already visited (or no id).
func visit_district(id: StringName) -> bool:
	if id == &"" or data.districts_visited.has(id):
		return false
	data.districts_visited.append(id)
	save()
	return true


## F1: visits every district in [constant WorldMap.DISTRICTS] and saves.
## Returns how many were new.
func visit_all_districts() -> int:
	var count: int = 0
	for id: StringName in WorldMap.DISTRICTS:
		if not data.districts_visited.has(id):
			data.districts_visited.append(id)
			count += 1
	save()
	return count


# --- Slice 4 quest additions (plan section 3 rules 2 and 3, section 2) ---

## The start conditions and stand-in heroes, on the live save.
func quest_gate() -> QuestGate:
	return quests.gate


## True when [param quest_id] has started or can start now.
func can_start_quest(quest_id: StringName) -> bool:
	return quests.can_start(quest_id)


## Adds to a COUNT objective's counter (saved) and saves. Returns its value.
func add_count(counter_id: StringName, amount: int = 1) -> int:
	var v: int = quests.add_count(counter_id, amount)
	save()
	return v


## Sets a COUNT objective's counter (saved) and saves. Returns its value.
func set_count(counter_id: StringName, value: int) -> int:
	var v: int = quests.set_count(counter_id, value)
	save()
	return v


## F1 only (search test): recruits a later hero as a stand-in, a saved flag
## [QuestGate] reads as "recruited". The hero never joins the roster or the
## Party page. False for a hero that is not a later hero, or already one.
func set_standin(hero_id: StringName) -> bool:
	if not QuestGate.STANDIN_HEROES.has(hero_id):
		return false
	var f: StringName = QuestGate.standin_flag(hero_id)
	if data.flag(f):
		return false
	set_flag(f, true)
	return true


## F1 only: cycles Pretend active (none, duelist, engineer, necromancer).
func cycle_pretend_hero() -> StringName:
	pretend_hero = quests.gate.cycle_pretend()
	return pretend_hero


## The hero a hero-only check reads for [param player]: Pretend active's
## while set, else the rig's real active hero.
func active_hero_for(player: Player) -> StringName:
	var real: StringName = player.active_hero_id() if player != null else &""
	return quests.gate.active_hero(real)


## The Quest Log: the player follows [param quest_id] (saved). False when it is
## not an active quest.
func follow_quest(quest_id: StringName) -> bool:
	if not quests.follow(quest_id):
		return false
	save()
	return true


## The Campfire Ledger's Errands page lines.
func errand_lines() -> Array[String]:
	return quests.errand_lines()


## Hooks a dialogue's context into the quests: advance_quest runs through
## QuestRules and a flag it sets is a FLAG event (dialogue still pays
## nothing itself).
func wire_dialogue(ctx: DialogueContext) -> void:
	ctx.quests = quests
	if pretend_hero != &"":
		ctx.active_hero = String(pretend_hero)
	ctx.quest_handler = func(id: StringName) -> void: advance_quest(id)
	ctx.flag_set.connect(func(id: StringName) -> void:
		quest_event(QuestStageDef.Objective.FLAG, id))


# --- session ---

## Clears every session-only value (as after a rest or a fresh start).
func reset_session() -> void:
	parties.clear()
	near_camp_door = &""
	embers_given.clear()
	trips.clear()
	party_hp.clear()
	party_active.clear()
	clusters_cleared.clear()
	runner_escaped.clear()
	challenges_failed.clear()


## Keeps one player's party (HP per hero, active hero) for the next scene.
## [param snapshot] is [method Player.party_snapshot]'s Dictionary.
func store_party(player_index: int, snapshot: Dictionary) -> void:
	party_hp[player_index] = (snapshot.get("hp", {}) as Dictionary).duplicate()
	party_active[player_index] = int(snapshot.get("active", 0))


## The stored party of one player in [method store_party]'s form, or an
## empty Dictionary (meaning full HP, first hero active).
func party_snapshot(player_index: int) -> Dictionary:
	if not party_hp.has(player_index):
		return {}
	return {
		"hp": (party_hp[player_index] as Dictionary).duplicate(),
		"active": int(party_active.get(player_index, 0)),
	}


# --- clusters (Slice 2 plan section 4.5) ---

## The material every cluster pays the first time it is ever cleared.
const BASE_MATERIAL: StringName = Wallet.BRASS_SCRAP
const BASE_MATERIAL_AMOUNT: int = 1


## A cluster of [param region_id] was cleared: it stays cleared for the rest
## of the session until a rest there, and the first clear ever (saved per
## cluster) pays [constant BASE_MATERIAL_AMOUNT] [constant BASE_MATERIAL]
## and saves. Returns true when it paid. A patrol group (Slice 3 section
## 4.6, [param pays] false) is only kept cleared for the session: it never
## pays and is not recorded in the save.
func clear_cluster(region_id: StringName, cluster_id: StringName, pays: bool = true) -> bool:
	var cleared: Array = clusters_cleared.get(region_id, [])
	if not cleared.has(cluster_id):
		cleared.append(cluster_id)
	clusters_cleared[region_id] = cleared
	if not pays:
		return false
	if not data.region(region_id).mark_cluster_cleared(cluster_id):
		return false
	add_material(BASE_MATERIAL, BASE_MATERIAL_AMOUNT)
	save()
	return true


## True if the cluster was cleared since the last rest (session only).
func is_cluster_cleared(region_id: StringName, cluster_id: StringName) -> bool:
	return (clusters_cleared.get(region_id, []) as Array).has(cluster_id)


# --- mini challenges (Slice 2 plan section 4.5) ---

## The material a won challenge pays, besides its Shards.
const CHALLENGE_MATERIAL: StringName = Wallet.WAX_SEAL
const CHALLENGE_MATERIAL_AMOUNT: int = 1


## A challenge of [param region_id] was won. The first time ever (saved)
## pays [param shards] Shards (they auto-convert to Cores like any others,
## but do not count toward the region's [member RegionState.shards_dropped])
## plus [constant CHALLENGE_MATERIAL_AMOUNT] [constant CHALLENGE_MATERIAL],
## and saves. Returns true when it paid.
func complete_challenge(region_id: StringName, challenge_id: StringName, shards: int) -> bool:
	if not data.region(region_id).complete_challenge(challenge_id):
		return false
	challenges_failed.erase(challenge_id)
	data.wallet.add_shards(maxi(shards, 0))
	data.wallet.add_material(CHALLENGE_MATERIAL, CHALLENGE_MATERIAL_AMOUNT)
	wallet_changed.emit()
	save()
	return true


func is_challenge_completed(region_id: StringName, challenge_id: StringName) -> bool:
	return data.region(region_id).is_challenge_completed(challenge_id) \
			if data.regions.has(region_id) else false


## A challenge was lost: it stays failed (no notice, no retry) until a rest
## in its region. Session only.
func fail_challenge(challenge_id: StringName) -> void:
	if not challenges_failed.has(challenge_id):
		challenges_failed.append(challenge_id)


func is_challenge_failed(challenge_id: StringName) -> bool:
	return challenges_failed.has(challenge_id)


# --- Loot Runner (Slice 2 plan section 4.7) ---

## The Runner of [param region_id] was caught. The first catch ever (saved
## as [member RegionState.runner_caught], at once) returns true: that one
## drops a Core. Later catches return false.
func catch_runner(region_id: StringName) -> bool:
	var state: RegionState = data.region(region_id)
	if state.runner_caught:
		return false
	state.runner_caught = true
	save()
	return true


func is_runner_caught(region_id: StringName) -> bool:
	return data.regions.has(region_id) and data.region(region_id).runner_caught


## The Runner of [param region_id] escaped: he stays gone until a rest in
## that region. Session only.
func escape_runner(region_id: StringName) -> void:
	runner_escaped[region_id] = true


func is_runner_escaped(region_id: StringName) -> bool:
	return bool(runner_escaped.get(region_id, false))


# --- day and night (Slice 4 plan section 4.1) ---

## The phase, save-wide (2P share it).
func phase() -> StringName:
	return data.time_phase


## Sets the phase (a rest's "Wake at" choice, or F1 Set Day / Set Night).
## Emits [signal phase_changed] when it changes. Does not save: the rest
## saves, and the F1 buttons save. False for an unknown phase or no change.
func set_phase(p_phase: StringName) -> bool:
	if not DayPhase.is_valid(p_phase) or data.time_phase == p_phase:
		return false
	data.time_phase = p_phase
	phase_changed.emit(p_phase)
	return true


# --- hidden caches and the Lost Receipts (Slice 4 plan section 4.2) ---

## The cache rules on the live save ([member SaveData.caches_opened]).
func cache_rules() -> CacheRules:
	return CacheRules.new(data.caches_opened)


## The Lost Receipts on the live save.
func receipts() -> ReceiptSet:
	return ReceiptSet.new(_cache_catalog(), data.caches_opened)


func is_cache_opened(cache_id: StringName) -> bool:
	return data.caches_opened.has(cache_id)


## A player opened cache [param cache_id] holding [param contents], whose
## phase is [param cache_phase], in the current phase. Records it, pays a
## Core cache's Core, raises [constant ReceiptSet.COMPLETE_FLAG] with the
## last receipt, and saves. Returns what it held, or REFUSED (nothing
## changes) when it is opened already or out of its phase.
func open_cache(cache_id: StringName, contents: CacheDef.Contents,
		cache_phase: CacheDef.Phase) -> CacheRules.Outcome:
	var outcome: CacheRules.Outcome = cache_rules().open(cache_id, contents, cache_phase,
		data.time_phase)
	if outcome == CacheRules.Outcome.REFUSED:
		return outcome
	_after_cache_opened(outcome)
	save()
	return outcome


## F1's Open all caches (section 4.11): opens every catalogued cache not yet
## opened, whatever the phase, paying each Core cache as a player would, and
## raises the receipts flag. Saves. Returns how many were opened.
func open_all_caches() -> int:
	var catalog: CacheCatalog = _cache_catalog()
	if catalog == null:
		return 0
	var rules: CacheRules = cache_rules()
	var count: int = 0
	for def: CacheDef in catalog.caches:
		var outcome: CacheRules.Outcome = rules.force_open(def.cache_id, def.contents)
		if outcome != CacheRules.Outcome.REFUSED:
			count += 1
			_after_cache_opened(outcome)
	save()
	return count


func _after_cache_opened(outcome: CacheRules.Outcome) -> void:
	var cores: int = CacheRules.cores_paid(outcome)
	if cores > 0:
		add_cores(cores)
	if outcome == CacheRules.Outcome.RECEIPT and receipts().is_complete() \
			and not data.flag(ReceiptSet.COMPLETE_FLAG):
		set_flag(ReceiptSet.COMPLETE_FLAG)


func _cache_catalog() -> CacheCatalog:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	if tuning != null:
		return tuning.get(&"caches") as CacheCatalog
	return load("res://src/data/cache_catalog.tres") as CacheCatalog


# --- Kill #34 (Slice 4 plan section 4.8 quest 4) ---

## A Zealot Militia kill was counted in [param region_id] as kill number
## [param k], credited to [param hero]: tags Tobin through [MilitiaLog]
## (the first at or past 34, or the next one after F1 *Tag Tobin now*) and
## saves. Returns true when this kill tagged him.
func record_militia_kill(region_id: StringName, k: int, hero: StringName) -> bool:
	if not MilitiaLog.record(region(region_id), k, hero, tag_tobin_next):
		return false
	tag_tobin_next = false
	save()
	return true


## F1 *Tag Tobin now*: the next militia kill tags Tobin. False when he is
## tagged already (nothing to do).
func tag_tobin_now() -> bool:
	if MilitiaLog.tobin_kill(data) > 0:
		return false
	tag_tobin_next = true
	return true


# --- hero spots (Slice 4 plan section 4.7) ---

## A hero spot's reward was claimed: saves its flag
## ([method HeroSpotRules.spot_flag], a FLAG event) and pays it once: a Core,
## a shortcut's flag, or nothing (a gag: the spot shows it). False, paying
## nothing, when it was claimed before.
func claim_hero_spot(spot_id: StringName, reward: HeroSpotDef.Reward,
		shortcut_flag: StringName = &"") -> bool:
	var f: StringName = HeroSpotRules.spot_flag(spot_id)
	if spot_id == &"" or data.flag(f):
		return false
	match reward:
		HeroSpotDef.Reward.CORE:
			add_cores(1)
		HeroSpotDef.Reward.SHORTCUT:
			if shortcut_flag != &"":
				data.set_flag(shortcut_flag, true)
	set_flag(f)
	return true


func is_hero_spot_claimed(spot_id: StringName) -> bool:
	return data.flag(HeroSpotRules.spot_flag(spot_id))


## F1 (section 4.11): gives the Lamplighter's Formula (a key item, saved).
## False when it is held already.
func give_lamplighters_formula() -> bool:
	var had: bool = data.key_items.has(LAMPLIGHTERS_FORMULA)
	if had:
		return false
	give_key_item(LAMPLIGHTERS_FORMULA)
	upgrades_changed.emit()
	return true


## F1 (section 4.11): owns every Gunsmith upgrade that needs no key item, as
## if bought, without spending, and raises his stall to the level that sells
## them. Saves. Returns how many were new.
func own_all_gunsmith_upgrades() -> int:
	var count: int = 0
	var catalog: UpgradeCatalog = _catalog()
	if catalog == null:
		return 0
	for def: UpgradeDef in catalog.upgrades:
		if def.merchant == &"gunsmith" and def.requires_items.is_empty() \
				and not data.upgrades_owned.has(def.id):
			data.upgrades_owned.append(def.id)
			count += 1
		if def.merchant == &"gunsmith" and data.upgrades_owned.has(def.id):
			data.set_stall_level(&"gunsmith", maxi(data.stall_level(&"gunsmith"),
				StallRules.level_for(def.tier)))
	upgrades_changed.emit()
	save()
	return count


const LAMPLIGHTERS_FORMULA: StringName = &"lamplighters_formula"


## Debug (F1 panel): the eel lady's next stage at once. Saves. False at the
## last one that is built.
func raise_eel_lady() -> bool:
	if not data.eel_lady.raise_stage():
		return false
	trips.erase(EEL_LADY)
	save()
	return true


## Debug (F1 panel): the mud kid's next stage at once. Saves. False at the last
## one that is built.
func raise_mud_kid() -> bool:
	if not data.mud_kid.raise_stage():
		return false
	save()
	return true


## The shining spot in the mud was dug up. Saves. False when none shines.
func dig_glint() -> bool:
	if not data.mud_kid.dig_up():
		return false
	save()
	return true


## The mud kid gets the glint. Saves. False when none is carried.
func give_glint() -> bool:
	if not data.mud_kid.give_glint():
		return false
	save()
	return true


## The eel lady's citizen id.
const EEL_LADY: StringName = &"citadel_citizen_03"


# --- Campfires ---

## Records a Campfire as discovered and saves the first time. Returns true
## the first time.
func discover_campfire(campfire_id: StringName) -> bool:
	if not data.discover_campfire(campfire_id):
		return false
	save()
	return true


## A rest at [param campfire_id] in [param region_id]: discovers it, makes it
## the respawn point, clears the session state of that region (clusters
## cleared, Runner escaped, failed challenges) and every stored party HP
## (everyone is healed), then saves. Slice 2 plan section 4.1. Slice 4.5
## section 4.4: every Campfire's Banked Embers glow again, and at Campfire
## level 3 an empty tonic belt gets one. Soup and candle end (section 4.6).
## A rest in camp counts for every region: they have no Campfire of their own
## (user, 26 Dec 2026).
## The eel lady and the mud kid get on with their lives in every rest, but not in
## the one after a wipe ([param after_wipe]).
func rest_at(campfire_id: StringName, region_id: StringName, after_wipe: bool = false) -> void:
	if not after_wipe:
		# The day the stall opens he has not worked there yet.
		var market: bool = data.eel_lady.has_market()
		if data.eel_lady.rest(economy()):
			trips.erase(EEL_LADY)  # a new stage begins with a new day
		data.mud_kid.rest(economy(), market)
	data.discover_campfire(campfire_id)
	data.respawn_campfire = campfire_id
	party_hp.clear()
	party_active.clear()
	embers_given.clear()
	data.until_rest.clear()
	data.tonics = CampLevels.tonics_after_rest(data.campfire_level, data.tonics)
	if region_id == WorldMap.CAMP:
		trips.clear()
		clusters_cleared.clear()
		runner_escaped.clear()
		challenges_failed.clear()
	clusters_cleared.erase(region_id)
	runner_escaped.erase(region_id)
	var keep: Array[StringName] = []
	for id: StringName in challenges_failed:
		if _challenge_region(id) != region_id:
			keep.append(id)
	challenges_failed = keep
	if region_id == WorldMap.CAMP:
		for id: StringName in WorldMap.SCENES:
			OverQuota.arrive(data, id, campfire_id)
	else:
		OverQuota.arrive(data, region_id, campfire_id)
	save()


## The HP [param campfire_id]'s Banked Embers have given each hero of
## [param player_index] since the last rest: hero id -> HP, the live
## Dictionary (the Campfire adds to it).
func embers_for(campfire_id: StringName, player_index: int) -> Dictionary:
	var fire: Dictionary = embers_given.get_or_add(campfire_id, {})
	return fire.get_or_add(player_index, {})


# --- Over Quota (Slice 4 plan section 4.8 quest 12) ---

## A poop dropped in [param region_id]: counted on
## [member SaveData.poops_dropped] (save-wide, Horace's invoice). The save's
## first poop also sets [constant SaveData.FLAG_FIRST_POOP_SEEN] and makes
## Horace due at that region's next rest. Saves. True for the first poop.
func record_poop(region_id: StringName) -> bool:
	var first: bool = CapRules.over_quota_due(data.flag(SaveData.FLAG_FIRST_POOP_SEEN))
	if first:
		data.set_flag(SaveData.FLAG_FIRST_POOP_SEEN, true)
	OverQuota.record_poop(data, region_id, first)
	save()
	return first


func _challenge_region(challenge_id: StringName) -> StringName:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	if tuning != null:
		var def: ChallengeDef = tuning.call(&"challenge", challenge_id) as ChallengeDef
		if def != null:
			return def.region_id
	return &""


func _start(p_data: SaveData) -> void:
	var old_phase: StringName = data.time_phase
	data = p_data
	refresh_purse()
	_rebuild_upgrades()
	_rebuild_quests()
	reset_session()
	in_game = true
	wallet_changed.emit()
	upgrades_changed.emit()
	if data.time_phase != old_phase:
		phase_changed.emit(data.time_phase)


## Builds the UpgradeState from the catalog and the save. Ids the catalog no
## longer knows are dropped. UpgradeState and SaveData share one owned list,
## so a purchase is in the save at once.
func _rebuild_upgrades() -> void:
	var specs: Array[UpgradeSpec] = []
	var catalog: UpgradeCatalog = _catalog()
	if catalog != null:
		specs = catalog.to_specs()
	upgrades = UpgradeState.new(specs)
	var known: Array[StringName] = []
	for id: StringName in data.upgrades_owned:
		if upgrades.spec(id) != null:
			known.append(id)
	data.upgrades_owned = known
	upgrades.owned = data.upgrades_owned
	# Shared, not copied: an item given or taken shows on the shelf at once.
	upgrades.held_items = data.key_items
	upgrades.stall_levels = data.stall_levels


func _catalog() -> UpgradeCatalog:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	if tuning != null:
		return tuning.get(&"upgrades") as UpgradeCatalog
	return load("res://src/data/upgrade_catalog.tres") as UpgradeCatalog


const QUEST_CATALOG: String = "res://src/data/quest_catalog.tres"


## Builds [member quests] on the save's quest dictionary from the catalog (or
## [member quest_defs_override]).
func _rebuild_quests() -> void:
	var defs: Array[QuestDef] = []
	if quest_defs_override is Array:
		for d: Variant in quest_defs_override:
			if d is QuestDef:
				defs.append(d as QuestDef)
	else:
		var catalog: QuestCatalog = load(QUEST_CATALOG) as QuestCatalog
		if catalog != null:
			defs = catalog.quests
	quests = QuestRules.new(data, defs)
	quests.gate.pretend_hero = pretend_hero
	quests.paid.connect(func(_c: int, _s: int) -> void: wallet_changed.emit())


func _note(result: SaveDecodeResult) -> void:
	last_status = result.status
	refused_version = result.file_version \
			if result.status == SaveDecodeResult.Status.TOO_NEW else 0
