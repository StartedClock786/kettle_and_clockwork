class_name StructurallyUnsound
extends RefCounted
## *Structurally Unsound* (Slice 4.5 plan chunk 6; Side Quests doc, Citadel
## Side Quest 11). The quest itself is data
## ([code]quest_structurally_unsound.tres[/code], run by QuestRules):
##
## - Stage 0, TALK Agnes Tenon outside the Toll House ([Agnes]).
## - Stage 1, COUNT [constant DELIVERED] = 3: lead the Digger, the Shooter
##   and the Heavy from their posts on the Wharf to the house
##   ([TollHouseSite], [ChaseRules]). Who is in is saved beside the count
##   ([constant DELIVERED_MASK]), so losing one never loses the others.
## - Stage 2, COUNT [constant POSTS_DOWN] = 4: bait them into the posts
##   inside ([TollHouseWorks], [HousePosts]).
## - Stage 3, TALK Agnes at the door that is left: the form's cause of
##   demolition ([constant CHOICES], flavour only). No Core: Agnes joining
##   the camp ([AgnesResident]) is the whole reward.
##
## Positions are the Citadel's (the outdoor scene's pixels); the generator,
## tools/citadel/make_citadel.py, keeps the same points and checks them.
## Pure data and rules (no scene objects).

const QUEST: StringName = &"quest_structurally_unsound"
const DIALOGUE: String = "res://dialogue/citadel/structurally_unsound.dialogue"
const AGNES: StringName = &"agnes"

const DELIVERED: StringName = &"crown_delivered"
const DELIVERED_MASK: StringName = &"crown_delivered_mask"
const POSTS_DOWN: StringName = &"toll_posts_down"
## Which soldiers have hit the last post ([member HousePosts.last_mask]).
const LAST_POST_MASK: StringName = &"toll_last_post_mask"
## The house has folded up in front of the party once.
const FOLDED_FLAG: StringName = &"toll_house_folded"

## Stage indices.
const OFFER_STAGE: int = 0
const FETCH_STAGE: int = 1
const POSTS_STAGE: int = 2
const RETURN_STAGE: int = 3
const STAGE_COUNT: int = 4

## The form's cause of demolition.
const ACT_OF_CROWN: StringName = &"act_of_crown"
const DRAUGHT: StringName = &"draught"
const CHOICES: Array[StringName] = [ACT_OF_CROWN, DRAUGHT]

const VANDALISM: String = "VANDALISM: NOT PERMITTED"

## The Toll House's door, and where the soldiers stand (by kind,
## [constant ChaseRules.DIGGER] and so on).
const DOOR: Vector2 = Vector2(10450, 7250)
const SOLDIER_SPOTS: Array[Vector2] = [Vector2(9560, 7400), Vector2(9900, 7700),
	Vector2(10200, 7640)]
## Agnes's timber, the cover on the Shooter's way.
const TIMBER_SPOTS: Array[Vector2] = [Vector2(10010, 7590), Vector2(10110, 7480),
	Vector2(10240, 7420), Vector2(9960, 7440)]

## Said once per hero while a soldier follows.
const BARKS: Dictionary = {
	&"brute": "Come on! Slow man! House is this way!",
	&"gunslinger": "That's it, friend. Keep missing just like that.",
	&"vampire": "I have been chased by better mobs. They had torches. There was a song.",
}


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


## True while [param index] is the current stage of the running quest.
static func stage_runs(data: SaveData, index: int) -> bool:
	if data == null or is_done(data):
		return false
	var qs := QuestState.new(data.quests)
	return qs.is_active(QUEST) and qs.stage(QUEST) == index


## True until the last post falls.
static func house_stands(data: SaveData) -> bool:
	return not is_done(data) and stage(data) < RETURN_STAGE


## True once soldier [param kind] is in the house.
static func is_delivered(data: SaveData, kind: int) -> bool:
	if data == null or kind < 0 or kind >= ChaseRules.KIND_COUNT:
		return false
	return is_done(data) or stage(data) >= POSTS_STAGE \
			or data.counter(DELIVERED_MASK) & (1 << kind) != 0


## Soldier [param kind] reached the house: once each, only while they are
## being fetched. True when he went in now.
static func deliver(rules: QuestRules, kind: int) -> bool:
	if rules == null or kind < 0 or kind >= ChaseRules.KIND_COUNT:
		return false
	var data: SaveData = rules.data
	if not stage_runs(data, FETCH_STAGE) or is_delivered(data, kind):
		return false
	var mask: int = data.counter(DELIVERED_MASK) | (1 << kind)
	data.set_counter(DELIVERED_MASK, mask)
	var count: int = 0
	for i: int in ChaseRules.KIND_COUNT:
		if mask & (1 << i) != 0:
			count += 1
	rules.set_count(DELIVERED, count)
	return true


## The posts as saved.
static func posts(data: SaveData) -> HousePosts:
	if data == null:
		return HousePosts.new()
	if not house_stands(data):
		return HousePosts.new(HousePosts.COUNT, HousePosts.ALL_KINDS)
	return HousePosts.new(data.counter(POSTS_DOWN), data.counter(LAST_POST_MASK))


## Saves what [param p] says after a hit; the fourth post completes the
## stage.
static func record_posts(rules: QuestRules, p: HousePosts) -> void:
	if rules == null or not stage_runs(rules.data, POSTS_STAGE):
		return
	rules.data.set_counter(LAST_POST_MASK, p.last_mask)
	rules.set_count(POSTS_DOWN, p.fallen)


## The flag that hero [param hero] has said his line on the way.
static func bark_flag(hero: StringName) -> StringName:
	return StringName("unsound_bark_%s" % hero)


## How far ahead of soldier [param kind] a hero may get.
static func lose_distance(kind: int, t: QuestMinigameTuning) -> float:
	match kind:
		ChaseRules.DIGGER:
			return t.digger_lose_distance
		ChaseRules.SHOOTER:
			return t.shooter_lose_distance
	return t.heavy_lose_distance
