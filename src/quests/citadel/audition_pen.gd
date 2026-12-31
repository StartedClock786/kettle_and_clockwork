class_name AuditionPen
extends Node2D
## One of *Over Quota*'s three auditions in the Citadel (Slice 4 plan
## section 4.8 quest 12): the candidate ([AuditionCandidate], a child) and
## the short quest fight guarding it. While the auditions stage runs and
## the candidate is not freed, the pen keeps one [QuestEnemySpawner] per
## guard (quest enemies of that stage: no kill count, no loot, never Tobin):
##
## - [constant OverQuota.SHEEP]: Woolsworth tied up in the Wharf's west
##   warehouses, three Walkers round him.
## - [constant OverQuota.MULE]: a Clockwork Sentry at its station on
##   Garrison Steps' west yard (dormant until a player comes close); the
##   mule is pried out of it.
## - [constant OverQuota.MOLE]: the Croquet Club's "mole", a Digger in the
##   lawn; beaten, it comes up and gives up.
##
## Once every guard placed in this scene has fallen, the candidate is free
## ([method OverQuota.release], saved) with a green "FREED" stamp, and no
## guard is placed again. Freed is saved; a fight in progress is not (a
## scene loaded before the last guard fell places them all again).

const WALKER: String = "res://scenes/walker.tscn"
const SENTRY: String = "res://scenes/clockwork_sentry.tscn"
const DIGGER: String = "res://scenes/digger.tscn"
const FREED_TEXT: String = "FREED"

@export var kind: int = OverQuota.SHEEP

var candidate: AuditionCandidate = null
## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null

var _spawners: Array[QuestEnemySpawner] = []


## The guards of [param p_kind]: [scene path, offset from the pen, properties].
static func guards(p_kind: int) -> Array:
	match p_kind:
		OverQuota.SHEEP:
			return [[WALKER, Vector2(-80, -50)], [WALKER, Vector2(80, -50)], [WALKER, Vector2(0, 80)]]
		OverQuota.MULE:
			return [[SENTRY, Vector2.ZERO]]
		OverQuota.MOLE:
			return [[DIGGER, Vector2.ZERO, {"rich": true}]]
	return []


func _ready() -> void:
	add_to_group(&"audition_pens")
	add_to_group(Guide.PLACES)
	candidate = get_node_or_null(^"Candidate") as AuditionCandidate
	if candidate == null:
		candidate = AuditionCandidate.new()
		candidate.name = "Candidate"
		candidate.kind = kind
		add_child(candidate)
	refresh()


func _physics_process(_delta: float) -> void:
	refresh()


## The Guide leads to the pen while its candidate still has to audition, also
## before it is freed.
func guide_place(id: StringName) -> Node2D:
	if id != OverQuota.CANDIDATE_IDS[kind] or not OverQuota.candidate_shows(_data(), kind):
		return null
	return self


## The spawners placed now (tests).
func spawners() -> Array[QuestEnemySpawner]:
	var out: Array[QuestEnemySpawner] = []
	for s: QuestEnemySpawner in _spawners:
		if is_instance_valid(s) and not s.is_queued_for_deletion():
			out.append(s)
	return out


## The guards standing now.
func guards_standing() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for s: QuestEnemySpawner in spawners():
		if s.enemy != null and is_instance_valid(s.enemy) and s.enemy.alive:
			out.append(s.enemy)
	return out


## Places the guards while the candidate is guarded, frees it once they
## have all fallen, and takes them away otherwise.
func refresh() -> void:
	var data: SaveData = _data()
	if OverQuota.guarded(data, kind):
		if _spawners.is_empty():
			_place_guards()
		elif _all_fallen():
			_release()
	elif not _spawners.is_empty():
		for s: QuestEnemySpawner in spawners():
			s.queue_free()
		_spawners.clear()


func _place_guards() -> void:
	var i: int = 0
	for g: Array in guards(kind):
		var s := QuestEnemySpawner.new()
		s.name = "Guard%d" % (i + 1)
		s.enemy_scene = String(g[0])
		s.quest_id = OverQuota.QUEST
		s.stage = OverQuota.AUDITIONS_STAGE
		s.position = g[1]
		if g.size() > 2:
			s.enemy_props = g[2]
		add_child(s)
		_spawners.append(s)
		i += 1


func _all_fallen() -> bool:
	for s: QuestEnemySpawner in spawners():
		if not s.fallen:
			return false
	return not spawners().is_empty()


func _release() -> void:
	var gs: Node = _game_state()
	if gs == null:
		return
	if OverQuota.release(gs.get(&"quests") as QuestRules, kind):
		gs.call(&"save")
		var region: Region = Region.of(self)
		if region != null:
			last_stamp = WorldStamp.create(FREED_TEXT, global_position + Vector2(0, -60), 1.6,
				WorldStamp.COLOR_GREEN)
			region.add_child(last_stamp)
	for s: QuestEnemySpawner in spawners():
		s.queue_free()
	_spawners.clear()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null
