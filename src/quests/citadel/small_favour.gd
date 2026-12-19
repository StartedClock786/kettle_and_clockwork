class_name SmallFavour
extends RefCounted
## *Just One Small Favour*, Part 1, "An Average Pebble" (Slice 4 plan
## section 4.8 quest 11; Side Quests doc, Cross-Region Quests). Ambrose
## Tuttle, a very polite gentleman in a tailcoat and a nightcap with a
## handless grandfather clock on his back, stands in the Baker's Row market
## by day. The quest itself is data ([code]quest_small_favour_1.tres[/code],
## run by QuestRules):
##
## - Stage 0, TALK Ambrose: he needs a pebble. "Not too round, not too
##   flat. Just... a pebble."
## - Stage 1, COUNT [constant SHOWN] = 4: four pebbles lie in Baker's Row
##   and on the Wharf (QuestProps, key items [constant PEBBLES], only while
##   this stage runs). A talk with him while one is held and not yet shown
##   shows it ([method show], [PebbleShow]): the first three are refused
##   ("Far too ambitious."), the fourth is accepted, and he takes the
##   **first** one shown. Which were shown, and which first, are saved
##   beside the count ([constant SHOWN_MASK], [constant FIRST_SHOWN]).
## - Stage 2, TALK Ambrose: he hands the pebble back as a keepsake
##   ([constant KEEPSAKE]; no Core: the Core is the chain's finale) and
##   sets [constant DONE_FLAG]. He leaves the Citadel and waits for the
##   Briar. The accepting talk is also this stage's TALK, so one
##   conversation ends the quest.
##
## Pure data and rules (no scene objects).

const QUEST: StringName = &"quest_small_favour_1"
const DIALOGUE: String = "res://dialogue/citadel/small_favour.dialogue"
const AMBROSE: StringName = &"ambrose"

## The COUNT stage's counter (pebbles shown), the mask of which, and the
## first one shown plus one (0: none yet).
const SHOWN: StringName = &"pebbles_shown"
const SHOWN_MASK: StringName = &"pebble_shown_mask"
const FIRST_SHOWN: StringName = &"pebble_first_shown"

## Stage indices.
const OFFER_STAGE: int = 0
const PEBBLES_STAGE: int = 1
const RETURN_STAGE: int = 2
const STAGE_COUNT: int = 3

## The four pebbles (key items; index = [PebbleShow] bit).
const PEBBLES: Array[StringName] = [&"pebble_1", &"pebble_2", &"pebble_3", &"pebble_4"]
## What he hands back.
const KEEPSAKE: StringName = &"average_pebble"
## Set when Part 1 is done: he waits for the Briar.
const DONE_FLAG: StringName = &"ambrose_part1_done"

## Where he stands (the Baker's Row market, by day) and where the pebbles
## lie (two in Baker's Row, two on the Wharf). make_citadel.py keeps the
## same points and checks they are on the floor.
const AMBROSE_SPOT: Vector2 = Vector2(7000, 5900)
const PEBBLE_SPOTS: Array[Vector2] = [Vector2(5200, 5560), Vector2(9900, 5500),
		Vector2(4600, 6900), Vector2(7600, 7500)]


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


static func has_started(data: SaveData) -> bool:
	return data != null and (is_done(data) or QuestState.new(data.quests).is_active(QUEST))


## True while [param index] is the current stage of the running quest.
static func stage_runs(data: SaveData, index: int) -> bool:
	if data == null or is_done(data):
		return false
	var qs := QuestState.new(data.quests)
	return qs.is_active(QUEST) and qs.stage(QUEST) == index


static func pebbles_run(data: SaveData) -> bool:
	return stage_runs(data, PEBBLES_STAGE)


## The saved show state.
static func show_state(data: SaveData) -> PebbleShow:
	if data == null:
		return PebbleShow.new()
	return PebbleShow.new(data.counter(SHOWN_MASK), data.counter(FIRST_SHOWN) - 1)


## One bool per pebble: held now.
static func held(data: SaveData) -> Array[bool]:
	var out: Array[bool] = []
	for id: StringName in PEBBLES:
		out.append(data != null and data.key_items.has(id))
	return out


## The pebble a talk with him would show now (the lowest held and not yet
## shown), or -1: none held, or not the pebbles stage.
static func next_pebble(data: SaveData) -> int:
	if not pebbles_run(data):
		return -1
	return show_state(data).next_to_show(held(data))


## Shows pebble [param which] (held, not shown yet, only while the pebbles
## stage runs). Saves the mask and the first shown, and sets the stage's
## COUNT to the number shown; at the fourth (accepted) the four pebbles
## are taken (the first goes in his pocket, the others back on the
## cobbles) and the count completes the stage. Returns what happened.
static func show(rules: QuestRules, which: int) -> PebbleShow.Result:
	if rules == null:
		return PebbleShow.Result.NONE
	var data: SaveData = rules.data
	if not pebbles_run(data) or which < 0 or which >= PEBBLES.size() \
			or not data.key_items.has(PEBBLES[which]):
		return PebbleShow.Result.NONE
	var s: PebbleShow = show_state(data)
	var result: PebbleShow.Result = s.show(which)
	if result != PebbleShow.Result.REFUSED and result != PebbleShow.Result.ACCEPTED:
		return result
	data.set_counter(SHOWN_MASK, s.mask)
	data.set_counter(FIRST_SHOWN, s.first + 1)
	if result == PebbleShow.Result.ACCEPTED:
		for id: StringName in PEBBLES:
			data.key_items.erase(id)
	rules.set_count(SHOWN, s.shown())
	return result


## The pebble he accepted (index into [constant PEBBLES]), or -1.
static func accepted(data: SaveData) -> int:
	return show_state(data).accepted()


## True while he is in the Citadel: until Part 1 is done.
static func in_citadel(data: SaveData) -> bool:
	return not is_done(data)
