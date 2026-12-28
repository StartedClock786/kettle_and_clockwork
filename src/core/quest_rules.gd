class_name QuestRules
extends RefCounted
## Runs quests (Slice 3 plan section 4.8, section 3 rule 2). The only place
## that pays a quest reward: when a stage completes, its on-complete data
## from the [QuestDef] is applied to the save (flags, key items given and
## taken, Cores, Shards, a stamp, a recruited hero), exactly once, because a
## stage can only complete while it is current and completing it moves on.
##
## Events come in through [method notify] (an objective type and its target
## id). A stage completes when its objective matches. A quest that has not
## started starts when its first stage's objective happens, and that stage
## completes at once. A stage whose objective is FLAG or COLLECT also
## completes as soon as it becomes current if its flag is already set or
## its item already held. Flags set and items given by a completing stage
## are events too, so one stage can complete another quest's stage.
##
## Dialogue can only reach [method advance] (through DialogueContext): it
## starts a quest that has not started (at stage 0, paying nothing), or
## completes the current stage of an active one, paying what that stage's
## data says. Pure logic (src/core).
##
## Slice 4 (plan section 3 rules 2 and 3): a quest starts only while its
## start conditions hold ([member gate], a [QuestGate]), however the start
## is asked for. HAVE_ALL completes once every listed key item is held (a
## COLLECT of the last one, or at once when it becomes current); COUNT
## completes once its counter ([method add_count], saved in
## [member SaveData.counters]) reaches the target. A flavour choice is one
## saved flag per quest ([method choice_flag]); it never changes a reward.

## A stage completed (its on-complete applied).
signal stage_completed(quest_id: StringName, stage: int)
## The last stage of a quest completed.
signal quest_completed(quest_id: StringName)
## A stage paid Cores or Shards.
signal paid(cores: int, shards: int)
## A stage recruited a hero.
signal hero_recruited(hero_id: StringName)
## A stamp went on the Appointment Slip ([param count] stamps on it now).
signal stamped(source_id: StringName, count: int)

const Objective := QuestStageDef.Objective
const NO_ERRANDS: String = "No errands."
const KEY_ITEMS: String = "Key items:"

var data: SaveData
var state: QuestState
## Quest id -> QuestDef, in catalog order.
var defs: Dictionary = {}
## Start conditions (Slice 4), on the same save.
var gate: QuestGate

## Npc id -> the marked quests that npc gives (Array of [QuestDef]).
var _given: Dictionary = {}
## Events waiting to be handled ([objective, target]); a completion can raise
## more while one is being handled.
var _queue: Array = []
var _running: bool = false


func _init(p_data: SaveData = null, p_defs: Array[QuestDef] = []) -> void:
	data = p_data if p_data != null else SaveData.new()
	state = QuestState.new(data.quests)
	gate = QuestGate.new(data)
	for d: QuestDef in p_defs:
		if d != null and d.quest_id != &"" and not defs.has(d.quest_id):
			defs[d.quest_id] = d
			if not d.unmarked and d.giver() != &"":
				_given.get_or_add(d.giver(), []).append(d)
	_settle_followed()


func def(quest_id: StringName) -> QuestDef:
	return defs.get(quest_id) as QuestDef


## The stage to do next of an active quest, or null.
func current_stage(quest_id: StringName) -> QuestStageDef:
	var d: QuestDef = def(quest_id)
	if d == null or not state.is_active(quest_id):
		return null
	var i: int = state.stage(quest_id)
	return d.stages[i] if i >= 0 and i < d.stages.size() else null


## An objective of type [param objective] happened for [param target_id]
## (a TALK with an npc, a REACH of an area, a cluster CLEARed, an item
## COLLECTed, a boss DEFEATed, a FLAG set). Returns how many stages
## completed, counting stages completed in turn by those.
func notify(objective: Objective, target_id: StringName) -> int:
	_queue.append([objective, target_id])
	if _running:
		return 0
	_running = true
	var count: int = 0
	while not _queue.is_empty():
		var ev: Array = _queue.pop_front()
		count += _handle(ev[0], ev[1])
	_running = false
	return count


## Dialogue's advance_quest: starts the quest at stage 0 if it has not
## started (nothing is paid), or completes its current stage. Returns true
## if anything changed. Unknown and done quests are left alone.
func advance(quest_id: StringName) -> bool:
	var d: QuestDef = def(quest_id)
	if d == null or d.stages.is_empty() or state.is_done(quest_id):
		return false
	if not state.is_started(quest_id) and not gate.can_start(d):
		return false
	var outer: bool = _running
	_running = true
	if state.start(quest_id):
		_settle_followed()
		_settle(quest_id)
	else:
		_complete(quest_id)
	if not outer:
		_drain()
	return true


## True when [param quest_id] has started, or could start now (a known
## quest whose start conditions all hold).
func can_start(quest_id: StringName) -> bool:
	if state.is_started(quest_id):
		return true
	return gate.can_start(def(quest_id))


## True when talking to [param npc_id] would start a quest now, so a "?"
## belongs over them. Never for an [member QuestDef.unmarked] quest.
func offers(npc_id: StringName) -> bool:
	for d: QuestDef in _given.get(npc_id, []):
		if not state.is_started(d.quest_id) and gate.can_start(d):
			return true
	return false


## Adds [param amount] to the saved counter [param counter_id] (a COUNT
## objective's counter: lamps lit, windows stamped) and completes every
## current COUNT stage it now meets. Returns the counter's new value.
func add_count(counter_id: StringName, amount: int = 1) -> int:
	if counter_id == &"":
		return 0
	data.set_counter(counter_id, data.counter(counter_id) + amount)
	notify(Objective.COUNT, counter_id)
	return data.counter(counter_id)


## Sets the saved counter [param counter_id] to [param value] (at least 0)
## and completes every current COUNT stage it now meets (a counter that can
## go back down: the Stamp Card's boxes after a rejection). Returns the
## counter's new value.
func set_count(counter_id: StringName, value: int) -> int:
	if counter_id == &"":
		return 0
	data.set_counter(counter_id, value)
	notify(Objective.COUNT, counter_id)
	return data.counter(counter_id)


# --- the followed quest (Slice 5.5 plan section 2 row 8) ---

## The quest the player follows, or empty while no quest is active.
func followed() -> StringName:
	return data.quest_followed if current_stage(data.quest_followed) != null else &""


## The player chooses [param quest_id]. False when it is not an active quest.
func follow(quest_id: StringName) -> bool:
	if current_stage(quest_id) == null:
		return false
	data.quest_followed = quest_id
	return true


## Keeps the followed quest while it is active, so starting another never
## changes the player's choice. Otherwise the first active main quest is
## followed, else the one started last, else none.
func _settle_followed() -> void:
	if followed() != &"":
		return
	data.quest_followed = &""
	for id: StringName in state.active_ids():
		if current_stage(id) == null:
			continue
		data.quest_followed = id
		if def(id).main:
			return


## The flag a flavour choice sets: [code]choice_<quest>_<option>[/code],
## the quest id without its "quest_" prefix ("quest_death_and_taxes",
## "intern" -> "choice_death_and_taxes_intern").
static func choice_flag(quest_id: StringName, option: StringName) -> StringName:
	var q: String = String(quest_id).trim_prefix("quest_")
	return StringName("choice_%s_%s" % [q, option])


## The quest's saved choice: the option whose flag is set, or empty.
## [param options] are the quest's options.
func choice(quest_id: StringName, options: Array[StringName]) -> StringName:
	for o: StringName in options:
		if data.flag(choice_flag(quest_id, o)):
			return o
	return &""


## The Errands page (Campfire Ledger): one line per active quest, its name
## and current stage's text, in the order they started; then the key items
## held. [constant NO_ERRANDS] when there is nothing to show.
func errand_lines() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in state.active_ids():
		var s: QuestStageDef = current_stage(id)
		if s == null:
			continue
		out.append("%s: %s" % [title(id), s.short_text])
	if not data.key_items.is_empty():
		var names: PackedStringArray = []
		for item: StringName in data.key_items:
			names.append(item_name(item))
		out.append("%s %s" % [KEY_ITEMS, ", ".join(names)])
	if out.is_empty():
		out.append(NO_ERRANDS)
	return out


## A quest's name as the player sees it: its data's
## [member QuestDef.display_name], except *Kill #34*, which carries Tobin's
## real kill number ("Kill #37", [method MilitiaLog.title]).
func title(quest_id: StringName) -> String:
	if quest_id == MilitiaLog.QUEST:
		return MilitiaLog.title(MilitiaLog.tobin_kill(data))
	var d: QuestDef = def(quest_id)
	return d.display_name if d != null else String(quest_id)


## A key item's display name ("appointment_slip" -> "Appointment Slip").
static func item_name(item_id: StringName) -> String:
	return String(item_id).capitalize()


# --- internals ---

func _drain() -> void:
	while not _queue.is_empty():
		var ev: Array = _queue.pop_front()
		_handle(ev[0], ev[1])
	_running = false


func _handle(objective: Objective, target_id: StringName) -> int:
	var count: int = 0
	for id: StringName in defs:
		if state.is_done(id):
			continue
		var d: QuestDef = defs[id]
		var i: int = maxi(state.stage(id), 0)
		if i >= d.stages.size():
			continue
		var s: QuestStageDef = d.stages[i]
		if s == null or not _matches(s, objective, target_id):
			continue
		if not state.is_started(id) and not gate.can_start(d):
			continue
		state.start(id)
		count += _complete(id)
	return count


## True when the event ([param objective], [param target_id]) completes
## [param s]: the same type and target; a COUNT only once its counter is at
## the target; a HAVE_ALL on the COLLECT of one of its items once all are
## held.
func _matches(s: QuestStageDef, objective: Objective, target_id: StringName) -> bool:
	if s.objective == Objective.HAVE_ALL:
		return objective == Objective.COLLECT and s.target_items.has(target_id) \
				and _holds_all(s)
	if s.objective != objective or s.target_id != target_id:
		return false
	if s.objective == Objective.COUNT:
		return data.counter(s.target_id) >= s.target_count
	return true


func _holds_all(s: QuestStageDef) -> bool:
	if s.target_items.is_empty():
		return false
	for item: StringName in s.target_items:
		if not data.key_items.has(item):
			return false
	return true


## Completes the current stage of [param quest_id] and applies its data,
## then any stage that is already satisfied. Returns the stages completed.
func _complete(quest_id: StringName) -> int:
	var d: QuestDef = def(quest_id)
	var i: int = state.stage(quest_id)
	if d == null or i < 0 or i >= d.stages.size():
		return 0
	var s: QuestStageDef = d.stages[i]
	if state.complete_stage(quest_id, d.stages.size()) != i:
		return 0
	_settle_followed()
	_apply(s)
	stage_completed.emit(quest_id, i)
	if state.is_done(quest_id):
		quest_completed.emit(quest_id)
		return 1
	return 1 + _settle(quest_id)


## Completes the current stage while it is a FLAG whose flag is set, a
## COLLECT whose item is held, a HAVE_ALL whose items are all held or a
## COUNT whose counter is at its target.
func _settle(quest_id: StringName) -> int:
	var s: QuestStageDef = current_stage(quest_id)
	if s == null:
		return 0
	var met: bool = false
	match s.objective:
		Objective.FLAG:
			met = data.flag(s.target_id)
		Objective.COLLECT:
			met = data.key_items.has(s.target_id)
		Objective.HAVE_ALL:
			met = _holds_all(s)
		Objective.COUNT:
			met = data.counter(s.target_id) >= s.target_count
	return _complete(quest_id) if met else 0


func _apply(s: QuestStageDef) -> void:
	for f: StringName in s.set_flags:
		data.set_flag(f, true)
		_queue.append([Objective.FLAG, f])
	for f: StringName in s.clear_flags:
		data.set_flag(f, false)
	for item: StringName in s.take_items:
		data.key_items.erase(item)
	for item: StringName in s.give_items:
		if item != &"" and not data.key_items.has(item):
			data.key_items.append(item)
			_queue.append([Objective.COLLECT, item])
	var cores: int = maxi(s.reward_cores, 0)
	var shards: int = maxi(s.reward_shards, 0)
	if cores > 0:
		data.wallet.add_cores(cores)
	if shards > 0:
		data.wallet.add_shards(shards)
	if cores > 0 or shards > 0:
		paid.emit(cores, shards)
	if s.reward_stamp != &"":
		give_stamp(s.reward_stamp)
	if s.recruit_hero != &"" and SaveData.HERO_IDS.has(s.recruit_hero) \
			and not data.roster.has(s.recruit_hero):
		data.roster.append(s.recruit_hero)
		hero_recruited.emit(s.recruit_hero)


## Puts [param source_id]'s stamp on the Appointment Slip through
## [StampBook] (only while it has fewer than three and that source has not
## stamped yet, section 4.10). The flags the stamp raises (the slip issued,
## the slip full) are FLAG events, so the Appointment quest moves on. A stage
## with a [member QuestStageDef.reward_stamp] calls this; so does F1's
## +1 Stamp (through GameState). Returns false when the stamp was refused.
func give_stamp(source_id: StringName) -> bool:
	var book := StampBook.new(data)
	if not book.give_stamp(source_id):
		return false
	stamped.emit(source_id, book.count())
	for f: StringName in book.raised:
		_queue.append([Objective.FLAG, f])
	if not _running:
		_running = true
		_drain()
	return true
