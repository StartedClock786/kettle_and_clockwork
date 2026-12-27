class_name QuestLogModel
extends RefCounted
## What the Quest Log shows (Slice 5.5 plan sections 3 rule 3 and 4.1): one
## [Row] per active quest, main quests first, then in the order they started,
## and the key items held. The log window only draws it. Which quest is
## followed is kept by [method QuestRules.followed]. Pure logic (src/core).

const EMPTY: String = "No errands. Enjoy it while it lasts."


## A thing to find, ticked once held.
class Item:
	var name: String
	var held: bool

	func _init(p_name: String, p_held: bool) -> void:
		name = p_name
		held = p_held


class Row:
	var quest_id: StringName = &""
	var title: String = ""
	## The current step.
	var text: String = ""
	var main: bool = false
	var followed: bool = false
	## The step's things to find, or none.
	var items: Array[Item] = []
	## "2 / 4" for a counted step, else empty.
	var count: String = ""
	## "Only at night.", "Bring the Gunslinger."; empty when nothing is missing.
	var missing: Array[String] = []
	## Where the open goals are ("Baker's Row", "Camp"), each once.
	var places: Array[String] = []


var rows: Array[Row] = []
var key_items: Array[String] = []


## The log of [param rules] for a player whose heroes are [param party].
static func build(rules: QuestRules, party: Array[StringName]) -> QuestLogModel:
	var out := QuestLogModel.new()
	var side: Array[Row] = []
	for id: StringName in rules.state.active_ids():
		var stage: QuestStageDef = rules.current_stage(id)
		if stage == null:
			continue
		var row: Row = _row(rules, id, stage, party)
		if row.main:
			out.rows.append(row)
		else:
			side.append(row)
	out.rows.append_array(side)
	for item: StringName in rules.data.key_items:
		out.key_items.append(QuestRules.item_name(item))
	return out


## The followed quest's row index, or -1.
func followed_index() -> int:
	for i: int in rows.size():
		if rows[i].followed:
			return i
	return -1


static func _row(rules: QuestRules, id: StringName, stage: QuestStageDef,
		party: Array[StringName]) -> Row:
	var row := Row.new()
	row.quest_id = id
	row.title = rules.title(id)
	row.text = stage.short_text
	row.main = rules.def(id).main
	row.followed = rules.followed() == id
	row.missing = GuideRules.missing(rules, stage, party)
	match stage.objective:
		QuestStageDef.Objective.HAVE_ALL:
			for item: StringName in stage.target_items:
				row.items.append(Item.new(QuestRules.item_name(item),
						rules.data.key_items.has(item)))
		QuestStageDef.Objective.COUNT:
			row.count = _of(rules.data.counter(stage.target_id), stage.target_count)
	_count_stamps(row, rules.data, stage)
	for t: GuideRules.Target in GuideRules.open_targets(rules, id):
		var place: String = place_name(t.goal)
		if place != "" and not row.places.has(place):
			row.places.append(place)
	return row


## The Appointment's three stamps are goals, not a counter.
static func _count_stamps(row: Row, data: SaveData, stage: QuestStageDef) -> void:
	var total: int = 0
	var done: int = 0
	for goal: GuideGoal in stage.guide_goals:
		if goal != null and goal.done_stamp != &"":
			total += 1
			done += int(goal.is_done(data))
	if total > 0:
		row.count = _of(done, total)


static func _of(n: int, total: int) -> String:
	return "%d / %d" % [mini(n, total), total]


## The district a goal is in, or its scene's name where there is none.
static func place_name(goal: GuideGoal) -> String:
	if goal.district != &"":
		return String(CacheCatalog.DISTRICT_NAMES.get(goal.district,
				String(goal.district).capitalize()))
	return WorldMap.scene_name(goal.scene)
