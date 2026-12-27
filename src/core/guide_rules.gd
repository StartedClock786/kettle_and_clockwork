class_name GuideRules
extends RefCounted
## Where the Guide leads (Slice 5.5 plan sections 3 rule 4, 4.3 and 4.4). From
## the followed quest's step, the save, the phase and the party it answers: one
## of these goals, through a door, to camp first, or "you are there". It only
## reads; it never moves a quest on. Pure logic (src/core).
##
## It does not know distances: when several goals or doors would do, it lists
## them all and the scene takes the nearest by its route.

enum Kind {
	## No quest is followed, or its step has no goal.
	NOTHING,
	## Go to one of [member Answer.targets], all in this scene.
	GOAL,
	## Go through a door to one of [member Answer.doors].
	DOOR,
	## In camp and something is missing: go to the bonfire.
	BONFIRE,
	## You are in the right place ([member Answer.text]).
	THERE,
}

const SOMEWHERE_HERE: String = "Somewhere around here."
const UP_TO_YOU: String = "The rest is up to you."
const REST_FOR_NIGHT: String = "Rest until night."
const REST_FOR_DAY: String = "Rest until day."
const ONLY_AT_NIGHT: String = "Only at night."
const ONLY_BY_DAY: String = "Only by day."
const BRING: String = "Bring the %s."


## One goal, with what its step asks for.
class Target:
	var goal: GuideGoal
	var stage: QuestStageDef
	## The step whose time of day and hero count: [member stage], or the first
	## step of a stamp quest that has not started (its giver must be there).
	var needs: QuestStageDef

	func _init(p_goal: GuideGoal, p_stage: QuestStageDef, p_needs: QuestStageDef = null) -> void:
		goal = p_goal
		stage = p_stage
		needs = p_needs if p_needs != null else p_stage


class Answer:
	var kind: Kind = Kind.NOTHING
	var targets: Array[Target] = []
	## The scenes whose door to take now (the first step of each way there).
	var doors: Array[StringName] = []
	## Why it leads to camp, or what to say on arrival; else empty.
	var text: String = ""


## The answer for the followed quest of [param rules], for a player whose
## heroes are [param party], standing in [param scene] and [param district]
## (empty outside any district).
static func answer(rules: QuestRules, party: Array[StringName], scene: StringName,
		district: StringName = &"") -> Answer:
	var out := Answer.new()
	var all: Array[Target] = open_targets(rules, rules.followed())
	if all.is_empty():
		return out
	var ready: Array[Target] = []
	for t: Target in all:
		if is_ready(rules, t.needs, party):
			ready.append(t)
	if ready.is_empty():
		out.text = _camp_reason(rules, all[0].needs, party)
		return _towards(out, [WorldMap.CAMP], scene, Kind.BONFIRE)
	for t: Target in ready:
		if _is_there(t, scene, district):
			out.kind = Kind.THERE
			out.targets = [t]
			out.text = arrival_text(t.stage)
			return out
	var scenes: Array[StringName] = []
	for t: Target in ready:
		if t.goal.scene == scene:
			out.targets.append(t)
		elif not scenes.has(t.goal.scene):
			scenes.append(t.goal.scene)
	if not out.targets.is_empty():
		out.kind = Kind.GOAL
		return out
	return _towards(out, scenes, scene, Kind.NOTHING)


## Every open goal ([method GuideGoal.is_open]) of [param quest_id]'s current
## step. A goal that names an active quest gives that quest's own open goals
## instead.
static func open_targets(rules: QuestRules, quest_id: StringName) -> Array[Target]:
	var out: Array[Target] = []
	var stage: QuestStageDef = rules.current_stage(quest_id)
	if stage == null:
		return out
	for goal: GuideGoal in stage.guide_goals:
		if goal == null or not goal.is_open(rules.data):
			continue
		if goal.quest != &"" and goal.quest != quest_id:
			var inner: QuestStageDef = rules.current_stage(goal.quest)
			if inner != null and not inner.guide_goals.is_empty():
				for g: GuideGoal in inner.guide_goals:
					if g != null and g.is_open(rules.data):
						out.append(Target.new(g, inner))
				continue
		out.append(Target.new(goal, stage, _first_step(rules, goal.quest)))
	return out


## The first step of [param quest_id] while that quest has not started, else null.
static func _first_step(rules: QuestRules, quest_id: StringName) -> QuestStageDef:
	var d: QuestDef = rules.def(quest_id)
	if d == null or d.stages.is_empty() or rules.state.is_started(quest_id):
		return null
	return d.stages[0]


## True when the phase and the party are what [param stage] needs.
static func is_ready(rules: QuestRules, stage: QuestStageDef, party: Array[StringName]) -> bool:
	return phase_ok(rules, stage) and hero_ok(rules, stage, party)


static func phase_ok(rules: QuestRules, stage: QuestStageDef) -> bool:
	return DayPhase.shows(stage.guide_phase, rules.data.time_phase)


static func hero_ok(rules: QuestRules, stage: QuestStageDef, party: Array[StringName]) -> bool:
	return stage.guide_hero == &"" or party.has(stage.guide_hero) \
			or rules.gate.pretend_hero == stage.guide_hero


## What [param stage] still needs, as the Quest Log says it.
static func missing(rules: QuestRules, stage: QuestStageDef,
		party: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	if not phase_ok(rules, stage):
		out.append(ONLY_AT_NIGHT if stage.guide_phase == DayPhase.Show.NIGHT else ONLY_BY_DAY)
	if not hero_ok(rules, stage, party):
		out.append(BRING % String(stage.guide_hero).capitalize())
	return out


## What to say once the player is there: nothing for a SPOT.
static func arrival_text(stage: QuestStageDef) -> String:
	match stage.guide_mode:
		QuestStageDef.GuideMode.AREA:
			return SOMEWHERE_HERE
		QuestStageDef.GuideMode.PLACE:
			return UP_TO_YOU
	return ""


static func _camp_reason(rules: QuestRules, stage: QuestStageDef,
		party: Array[StringName]) -> String:
	var parts: PackedStringArray = []
	if not phase_ok(rules, stage):
		parts.append(REST_FOR_NIGHT if stage.guide_phase == DayPhase.Show.NIGHT
				else REST_FOR_DAY)
	if not hero_ok(rules, stage, party):
		parts.append(BRING % String(stage.guide_hero).capitalize())
	return " ".join(parts)


## In the district of an AREA goal, or in the room a PLACE goal is.
static func _is_there(t: Target, scene: StringName, district: StringName) -> bool:
	if t.goal.scene != scene:
		return false
	match t.stage.guide_mode:
		QuestStageDef.GuideMode.AREA:
			return district != &"" and t.goal.district == district
		QuestStageDef.GuideMode.PLACE:
			return t.goal.node == &""
	return false


## Fills [param out] with the doors towards the nearest of [param goals] by
## number of doors. Already in one of them: [param arrived].
static func _towards(out: Answer, goals: Array[StringName], scene: StringName,
		arrived: Kind) -> Answer:
	var shortest: int = -1
	for goal: StringName in goals:
		if goal == scene:
			out.kind = arrived
			out.doors.clear()
			return out
		var way: Array[StringName] = SceneLinks.path(scene, goal)
		if way.is_empty() or (shortest >= 0 and way.size() > shortest):
			continue
		if way.size() < shortest or shortest < 0:
			shortest = way.size()
			out.doors.clear()
		if not out.doors.has(way[0]):
			out.doors.append(way[0])
	if not out.doors.is_empty():
		out.kind = Kind.DOOR
	return out
