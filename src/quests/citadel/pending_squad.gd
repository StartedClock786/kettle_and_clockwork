class_name PendingSquad
extends Node2D
## Stage 2 of *Death and Taxes* (Slice 4 plan section 4.8 quest 5): its own
## squad of Pending Militia, four scarfed Walkers ([member Enemy.scarf]) in
## the Impound Vault Yard. They are quest enemies (plan section 2: no kill
## count, no loot, never Tobin, gone after a rest once the stage is over).
## Inside the yard's [PendingZone] they go pending at 0 HP like anything
## else, so each must be knocked into a coffin cart or over the ledge. When
## the last of the four is finished, the squad is a CLEAR quest event for
## [constant DeathAndTaxes.SQUAD]. The counted C3 cluster in the same yard
## is not needed.
##
## They are placed whenever the stage runs and none stand (the scene
## loaded), around this node, and taken away when the stage is over. Once
## the four fell, none are placed again in this scene.

## The squad stands in a square this wide around the node.
const SPACING: float = 48.0
const WALKER_SCENE: String = "res://scenes/walker.tscn"

## The squad standing now (the living and the pending).
var members: Array[Enemy] = []
## How many of this squad have fallen for good.
var fallen: int = 0
## True once the four fell (the CLEAR was sent).
var cleared: bool = false


func _ready() -> void:
	add_to_group(&"pending_squads")
	add_to_group(Guide.PLACES)


func _physics_process(_delta: float) -> void:
	refresh()


## The Guide leads to where the squad stands in the yard.
func guide_place(id: StringName) -> Node2D:
	return self if id == DeathAndTaxes.SQUAD else null


## True while the stage runs and this squad has not been cleared.
func wants_squad() -> bool:
	return not cleared and DeathAndTaxes.pending_runs(_data())


## Places the squad when it is wanted and missing; takes it away when the
## stage is over. Returns the members standing now.
func refresh() -> Array[Enemy]:
	_prune()
	var want: bool = wants_squad()
	if want and members.is_empty() and fallen == 0 and is_inside_tree():
		_spawn()
	elif not want and not members.is_empty():
		for e: Enemy in members:
			if is_instance_valid(e) and e.alive:
				e.queue_free()
		members.clear()
	return members


func _spawn() -> void:
	var scene: PackedScene = load(WALKER_SCENE) as PackedScene
	for i: int in DeathAndTaxes.SQUAD_SIZE:
		var e: Enemy = scene.instantiate() as Enemy
		e.name = "PendingMilitia%d" % (i + 1)
		e.quest_enemy = true
		e.quest_id = DeathAndTaxes.QUEST
		e.quest_stage = DeathAndTaxes.PENDING_STAGE
		e.scarf = true
		e.died.connect(_on_died)
		add_child(e)
		var col: float = float(i % 2) - 0.5
		var row: float = float(i / 2) - 0.5
		e.global_position = global_position + Vector2(col, row) * SPACING
		members.append(e)


func _on_died(e: Enemy) -> void:
	members.erase(e)
	fallen += 1
	if fallen < DeathAndTaxes.SQUAD_SIZE or cleared:
		return
	cleared = true
	var gs: Node = _game_state()
	if gs != null:
		gs.call(&"quest_event", QuestStageDef.Objective.CLEAR, DeathAndTaxes.SQUAD)


func _prune() -> void:
	var kept: Array[Enemy] = []
	for e: Enemy in members:
		if is_instance_valid(e) and not e.is_queued_for_deletion() and e.alive:
			kept.append(e)
	members = kept


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null
