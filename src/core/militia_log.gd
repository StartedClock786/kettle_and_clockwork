class_name MilitiaLog
extends RefCounted
## *Kill #34*'s rule (Slice 4 plan section 4.8 quest 4; Side Quests doc,
## Side Quest 2). Pure logic (src/core).
##
## **The Zealot Militia** is every non-garlic Walker placed in Garrison
## Steps, Bureau Terrace, Gilded Heights or the Outer Ward (tiers 3 to 6,
## locked). They wear a scarf. A quest enemy is never militia (it never
## counts, plan section 2), nor is anything that does not count for loot.
##
## **Tobin** is the first militia kill whose region kill count, after the
## kill, is [constant TOBIN_FROM] or more. The region saves that kill number
## and the hero credited with it ([member RegionState.tobin_kill],
## [member RegionState.tobin_hero]; a bleed kill is the Vampire's, Slice 3
## rule). Once tagged, he stays tagged: later kills change nothing. F1 *Tag
## Tobin now* forces the next militia kill, whatever its number.
##
## The quest's name is "Kill #N", N his kill number.

const QUEST: StringName = &"quest_kill_34"
## The region whose militia the quest is about.
const REGION: StringName = &"citadel"
## The first kill number that can be Tobin.
const TOBIN_FROM: int = 34
## The militia's districts (tiers 3 to 6).
const DISTRICTS: Array[StringName] = [&"garrison_steps", &"bureau_terrace",
	&"gilded_heights", &"outer_ward"]
const WALKER: StringName = &"walker"


## True when an enemy is Zealot Militia: a counted, non-garlic Walker that
## is no quest enemy, placed in one of [constant DISTRICTS].
## [param garlic] is its [enum GarlicRules.Kind] (0 = none).
static func is_militia(enemy_id: StringName, garlic: int, quest_enemy: bool,
		counts_for_loot: bool, district_id: StringName) -> bool:
	return enemy_id == WALKER and garlic == 0 and PropRules.counts(quest_enemy, counts_for_loot) \
			and DISTRICTS.has(district_id)


## True when a militia kill with kill number [param kill_number] is Tobin:
## nobody is tagged yet ([param tagged]) and the number has reached
## [constant TOBIN_FROM], or [param forced] (F1).
static func is_tobin(kill_number: int, tagged: bool, forced: bool = false) -> bool:
	if tagged or kill_number < 1:
		return false
	return forced or kill_number >= TOBIN_FROM


## Records a militia kill on [param state]: tags Tobin when
## [method is_tobin] holds. Returns true when this kill tagged him.
static func record(state: RegionState, kill_number: int, hero: StringName,
		forced: bool = false) -> bool:
	if state == null or not is_tobin(kill_number, state.tobin_kill > 0, forced):
		return false
	state.tobin_kill = kill_number
	state.tobin_hero = hero
	return true


## Tobin's kill number on [param data] (0 while untagged).
static func tobin_kill(data: SaveData) -> int:
	if data == null or not data.has_region(REGION):
		return 0
	return data.region(REGION).tobin_kill


## The hero credited with Tobin on [param data] (empty while untagged).
static func tobin_hero(data: SaveData) -> StringName:
	if tobin_kill(data) <= 0:
		return &""
	return data.region(REGION).tobin_hero


## The quest's name: "Kill #N" with Tobin's real number, or "Kill #34"
## before he is tagged.
static func title(kill_number: int) -> String:
	return "Kill #%d" % (kill_number if kill_number > 0 else TOBIN_FROM)
