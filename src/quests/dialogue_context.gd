class_name DialogueContext
extends RefCounted
## The only object a .dialogue file sees (Slice 3 plan section 3, rule 3).
##
## Dialogue may read anything here and may set flags and advance a quest
## stage, but it never pays a reward (rule 2): rewards come only from
## QuestRules (chunk 8), from the QuestDef data. Nothing here touches the
## wallet, upgrades, key items, stamps or the roster except to read them.
##
## Hero reactions are conditions on [member active_hero]
## ([code]if active_hero == "brute"[/code]). Hero ids are plain Strings so
## comparisons in .dialogue files read naturally.

## A dialogue set a flag.
signal flag_set(id: StringName)
## A dialogue asked to advance [param quest_id] by one stage.
signal quest_advanced(quest_id: StringName)

## The active hero of the rig that is talking.
var active_hero: String = ""
## That rig's party, active hero first.
var party: Array[String] = []
## Every recruited hero.
var roster: Array[String] = []
## The live save (flags, quests, key items, stamps). Never null: a context
## without a game gets its own empty save.
var data: SaveData = SaveData.new()
## Optional: called with the quest id instead of the plain stage bump below.
## [method GameState.wire_dialogue] sets it, so stage completion and its
## rewards run through QuestRules.
var quest_handler: Callable = Callable()
## The game's QuestRules (Slice 4), set by [method GameState.wire_dialogue]:
## [method can_start] asks its [QuestGate]. Null without a game.
var quests: QuestRules = null


## A context for [param player]'s active hero and party, reading and writing
## [param p_data] (the game's save; null gives an empty one).
static func for_player(player: Player, p_data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.new()
	if p_data != null:
		ctx.data = p_data
	if player != null and player.party != null:
		ctx.active_hero = String(player.active_hero_id())
		for id: StringName in player.party_ids():
			ctx.party.append(String(id))
	for id: StringName in ctx.data.roster:
		ctx.roster.append(String(id))
	return ctx


## A context with no player (tests and tools).
static func make(p_active_hero: String, p_data: SaveData = null) -> DialogueContext:
	var ctx := DialogueContext.new()
	if p_data != null:
		ctx.data = p_data
	ctx.active_hero = p_active_hero
	ctx.party = [p_active_hero]
	for id: StringName in ctx.data.roster:
		ctx.roster.append(String(id))
	return ctx


func flag(id: String) -> bool:
	return data.flag(StringName(id))


func set_flag(id: String) -> void:
	data.set_flag(StringName(id), true)
	flag_set.emit(StringName(id))


## The quest's current stage index, or -1 if it has not started.
func quest_stage(quest_id: String) -> int:
	var entry: Variant = data.quests.get(StringName(quest_id))
	if not (entry is Dictionary):
		return -1
	return int((entry as Dictionary).get("stage", 0))


## True once the quest is done.
func quest_done(quest_id: String) -> bool:
	var entry: Variant = data.quests.get(StringName(quest_id))
	return entry is Dictionary and bool((entry as Dictionary).get("done", false))


## Advances [param quest_id] by one stage: through [member quest_handler]
## (QuestRules, which starts the quest or completes its current stage and
## pays what the QuestDef says) when set; otherwise (a context without a
## game) it only bumps the saved stage and never pays anything.
func advance_quest(quest_id: String) -> void:
	var id := StringName(quest_id)
	if quest_handler.is_valid():
		quest_handler.call(id)
	else:
		var entry: Dictionary = data.quests.get(id, {"stage": -1, "done": false}) as Dictionary
		data.quests[id] = {"stage": int(entry.get("stage", -1)) + 1, "done": bool(entry.get("done", false))}
	quest_advanced.emit(id)


## The day/night phase, "day" or "night" (Slice 4 plan section 3 rule 4):
## [code]if phase() == "night"[/code].
func phase() -> String:
	return String(data.time_phase)


func has_item(item_id: String) -> bool:
	return data.key_items.has(StringName(item_id))


## The level of a merchant's stall at camp, 1 to 3 (Slice 4.5):
## [code]if stall_level("gunsmith") < 3[/code].
func stall_level(merchant: String) -> int:
	return data.stall_level(StringName(merchant))


## The level every Campfire shares, 1 to 3 (Slice 4.5).
func campfire_level() -> int:
	return data.campfire_level


## True once a shop's one-off is bought (Slice 4.5, [BrassGoods]): a gag item,
## or the lasting upgrade [param region_id] sells. A keeper's sales line asks
## this: [code]if owns("eel_licensed")[/code].
func owns(good_id: String, region_id: String = "citadel") -> bool:
	var id := StringName(good_id)
	return (BrassGoods.LASTING.has(id) or GagItems.IDS.has(id)) \
			and BrassGoods.is_sold_out(data, id, StringName(region_id), 0)


## News of the eel lady's ([EelLady]) that she has not told yet: "net" (she has
## one now), "house" (it is mended), "market" (her stall is open), "boss" (the house
## is properly nice) or "licence" (it was paid for her). Her line raises the flag
## that goes with it, so she says it once. Of all but the licence she tells only the
## newest.
func eel_news(what: String) -> bool:
	match what:
		"net":
			return data.eel_lady.has_net() and not data.eel_lady.is_known() \
					and not data.flag(EelLady.NET_TOLD)
		"house":
			return data.eel_lady.is_known() and not data.eel_lady.has_market() \
					and not data.flag(EelLady.HOUSE_TOLD)
		"market":
			return data.eel_lady.has_market() and not data.eel_lady.is_boss() \
					and not data.flag(EelLady.MARKET_TOLD)
		"boss":
			return data.eel_lady.is_boss() and not data.flag(EelLady.BOSS_TOLD)
		"licence":
			return data.eel_lady.licence and not data.flag(EelLady.LICENCE_TOLD)
	return false


## True when a player ever bought her eels or paid her licence.
func eel_helped() -> bool:
	return data.eel_lady.was_helped()


## News of the mud kid's ([MudKid]) that he has not told yet: "tonic" (he bought
## the Leaky Ledger's), "medicine" (the real one, on an IOU), "iou" (it was paid
## for him), "early" (he works at the stall before his time) or "job" (he works, and
## has a house). His line raises the flag that goes with it, so he says it once. Of
## the tonic, the medicine and the job he tells only the newest.
func mud_news(what: String) -> bool:
	match what:
		"tonic":
			return data.mud_kid.has_tonic() and not data.mud_kid.has_medicine() \
					and not data.flag(MudKid.TONIC_TOLD)
		"medicine":
			return data.mud_kid.has_medicine() and not data.mud_kid.has_house() \
					and not data.flag(MudKid.MEDICINE_TOLD)
		"iou":
			return data.mud_kid.iou_paid and not data.flag(MudKid.IOU_TOLD)
		"early":
			return data.eel_lady.has_market() and not data.mud_kid.has_house() \
					and not data.flag(MudKid.EARLY_TOLD)
		"job":
			return data.mud_kid.has_house() and not data.flag(MudKid.JOB_TOLD)
	return false


## True when he paid his IOU himself, because no player did.
func mud_paid_himself() -> bool:
	return data.mud_kid.paid_himself()


## True once the eel lady's stall on Baker's Row is there.
func market_open() -> bool:
	return data.eel_lady.has_market()


## How far the mud kid is, 1 to 5.
func mud_stage() -> int:
	return data.mud_kid.stage


## True while his IOU waits to be paid.
func mud_owes() -> bool:
	return data.mud_kid.owes()


## True when a player ever gave him a glint or paid his IOU.
func mud_helped() -> bool:
	return data.mud_kid.was_helped()


## Stamps on the Appointment Slip.
func stamps() -> int:
	return data.stamps.size()


## True once [param source_id] has stamped the Appointment Slip (a stamp
## quest's giver asks this about his quest). Slice 4: a Slice 3 notary and
## the quest that replaced him count as one source
## ([method StampBook.canonical]).
func stamped(source_id: String) -> bool:
	return StampBook.new(data).has_stamp(StringName(source_id))


## True when the quest has started or its start conditions hold now
## (Slice 4 section 3 rule 2): a giver's "not now" branch is
## [code]if not can_start("quest_x")[/code]. Without a game, only a quest
## that has started.
func can_start(quest_id: String) -> bool:
	if quests != null:
		return quests.can_start(StringName(quest_id))
	return quest_stage(quest_id) >= 0


## True once the region boss is beaten (Slice 4 section 3 rule 4).
func boss_beaten() -> bool:
	return data.flag(QuestGate.BOSS_FLAG)


## *Kill #34* (Slice 4): Tobin's kill number, 0 while untagged
## ([MilitiaLog]). A line can show it: [code]{{tobin_kill()}}[/code].
func tobin_kill() -> int:
	return MilitiaLog.tobin_kill(data)


## *Kill #34*: the hero credited with Tobin ("brute", ...), empty while
## untagged.
func tobin_hero() -> String:
	return String(MilitiaLog.tobin_hero(data))


## *Over Quota* (Slice 4): the poops dropped this save
## ([member SaveData.poops_dropped]), Horace's invoice:
## [code]{{poops()}}[/code].
func poops() -> int:
	return data.poops_dropped


## A COUNT objective's counter, 0 when never counted.
func counter(counter_id: String) -> int:
	return data.counter(StringName(counter_id))


## A flavour choice (Slice 4 section 2): sets the quest's one choice flag
## ([method QuestRules.choice_flag]) and clears the quest's other options
## listed in [param others], so one choice flag stays per quest. It changes
## no reward; it is a flag set like any other (a FLAG event).
func choose(quest_id: String, option: String, others: Array = []) -> void:
	for o: Variant in others:
		if String(o) != option:
			data.set_flag(QuestRules.choice_flag(StringName(quest_id), StringName(String(o))), false)
	set_flag(String(QuestRules.choice_flag(StringName(quest_id), StringName(option))))


## True when [param option] is the quest's saved choice.
func chose(quest_id: String, option: String) -> bool:
	return data.flag(QuestRules.choice_flag(StringName(quest_id), StringName(option)))


func in_party(hero_id: String) -> bool:
	return party.has(hero_id)


## In the roster, or (Slice 4) an F1 stand-in, through [QuestGate].
func recruited(hero_id: String) -> bool:
	return roster.has(hero_id) or QuestGate.new(data).is_recruited(StringName(hero_id))
