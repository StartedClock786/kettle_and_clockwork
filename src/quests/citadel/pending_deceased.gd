class_name PendingDeceased
extends RefCounted
## *Pending Deceased*, the second stamp quest (Slice 4 plan section 4.8
## quest 2; Side Quests doc, Side Quest 1). The quest itself is data
## ([code]quest_pending_deceased.tres[/code], run by QuestRules): TALK
## Pendleworth, COUNT [constant WINDOWS_STAMPED] = 6, TALK Pendleworth at
## Window 1. The places are in the Hall of Windows (Bureau Terrace, both
## phases): [Pendleworth] on his bench, the six [HallWindow]s, the clues
## ([HallClue]) and the [PendingHall] itself (the display, the ghosts on
## the benches, the Stamp Card HUD, the montage).
##
## - Stage 0, Pendleworth: ticket #9,812 and a blank Stamp Card.
## - Stage 1, the windows ([StampChain]): the card is saved as the counter
##   [constant CARD] (a bit mask), the ticket as [constant TICKET] (0 reads
##   as the first ticket) and the boxes as [constant WINDOWS_STAMPED], the
##   stage's COUNT. Window 1 is the last box: it needs 2 and 5, which need
##   all the others.
## - Stage 2, Pendleworth at Window 1: the montage; the slip's
##   [constant STAMP] stamp (through StampBook, only while it has room) and
##   1 Core. The display shows the ticket held from then on.
##
## Pure data and rules (no Node).

const QUEST: StringName = &"quest_pending_deceased"
const DIALOGUE: String = "res://dialogue/citadel/pending_deceased.dialogue"
const PENDLEWORTH: StringName = &"pendleworth"
const HIGGLE: StringName = &"mrs_higgle"
const STAMP: StringName = StampBook.PENDING_DECEASED
## The Hall of Windows' scene id.
const HALL: StringName = &"hall_of_windows"

## The stage's COUNT counter: boxes on the Stamp Card.
const WINDOWS_STAMPED: StringName = &"windows_stamped"
## The Stamp Card (bit n = window n).
const CARD: StringName = &"pending_card"
## The ticket held (plan section 4.12's [code]pending_ticket[/code]).
const TICKET: StringName = &"pending_ticket"

## Stage indices.
const TICKET_STAGE: int = 0
const CHAIN_STAGE: int = 1
const FINAL_STAGE: int = 2
const STAGE_COUNT: int = 3

## What the display read for forty years.
const STUCK_NUMBER: int = 1


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


## True while the windows are open for the card (stage 1 runs).
static func card_runs(data: SaveData) -> bool:
	return not is_done(data) and stage(data) == CHAIN_STAGE


## True while Pendleworth waits at Window 1 (stage 2 runs).
static func at_window_one(data: SaveData) -> bool:
	return not is_done(data) and stage(data) == FINAL_STAGE


## The saved Stamp Card and ticket.
static func chain(data: SaveData) -> StampChain:
	if data == null:
		return StampChain.new()
	return StampChain.new(data.counter(CARD), ticket(data))


## The ticket held (the first one until a rejection).
static func ticket(data: SaveData) -> int:
	if data == null:
		return StampChain.FIRST_TICKET
	return maxi(data.counter(TICKET), StampChain.FIRST_TICKET)


## The number on the display: 1 until the quest is done, then the ticket
## held (9,812 on a flawless run).
static func display_number(data: SaveData) -> int:
	return ticket(data) if is_done(data) else STUCK_NUMBER


## Hands the card in at [param window] through [param rules] (the live
## QuestRules): only while stage 1 runs. A stamp or a rejection is saved in
## the counters, and the box count goes in last, so the sixth box completes
## the stage. Returns the result (UNKNOWN when the windows are not open).
static func hand_in(rules: QuestRules, window: int) -> StampChain.Result:
	if rules == null or not card_runs(rules.data):
		return StampChain.Result.UNKNOWN
	var c: StampChain = chain(rules.data)
	var result: StampChain.Result = c.hand_in(window)
	if result == StampChain.Result.STAMPED or result == StampChain.Result.REJECTED:
		rules.data.set_counter(CARD, c.card)
		rules.data.set_counter(TICKET, c.ticket)
		rules.set_count(WINDOWS_STAMPED, c.count())
	return result
