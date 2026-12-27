class_name QuestEnemySpawner
extends Node2D
## Places one quest enemy (Slice 4 plan section 2, "Quest enemies") while
## its quest stage runs: an instance of [member enemy_scene] at this node,
## marked [member Enemy.quest_enemy] for [member quest_id] at
## [member stage], so it counts toward nothing, drops nothing and is gone
## after a rest once its stage is over ([PropRules]). It is placed whenever
## the stage runs and there is none (the scene loaded), and taken away when
## the stage is over. Once it falls, none is placed again in this scene.
##
## [member unless_item]: none is placed while that key item is held (what
## the enemy carried is already taken). [member loot_item]: when the enemy
## falls, that key item goes to the save (a COLLECT event, saved) with a
## green [member loot_label] stamp where it fell: *Off With His Head*'s
## Clockwork Sentry gives the scaffold's trapdoor key this way.

@export_file("*.tscn") var enemy_scene: String = ""
@export var quest_id: StringName = &""
## The stage index it stands at; below 0 for any stage of the active quest.
@export var stage: int = -1
@export var unless_item: StringName = &""
@export var loot_item: StringName = &""
@export var loot_label: String = ""
## Properties set on the enemy before it enters the scene (property name ->
## value): *Overtime*'s bell train Sentries are placed with
## [code]wake_on_approach = false[/code].
@export var enemy_props: Dictionary = {}

## The enemy placed now, or null.
var enemy: Enemy = null
## True once the enemy placed in this scene fell: none is placed again until
## the scene loads again (and then only while it is still wanted).
var fallen: bool = false
## The last loot stamp shown (tests read its text).
var last_stamp: WorldStamp = null


func _ready() -> void:
	add_to_group(&"quest_enemy_spawners")
	add_to_group(Guide.PLACES)


func _physics_process(_delta: float) -> void:
	refresh()


## True while its stage runs and what the enemy carried is not held yet.
func wants_enemy() -> bool:
	var data: SaveData = _data()
	if data == null or quest_id == &"":
		return false
	if unless_item != &"" and data.key_items.has(unless_item):
		return false
	var qs := QuestState.new(data.quests)
	if not qs.is_active(quest_id):
		return false
	return stage < 0 or qs.stage(quest_id) == stage


## The Guide leads to whoever carries [member loot_item], wherever he is.
func guide_place(id: StringName) -> Node2D:
	if loot_item == &"" or id != loot_item or not wants_enemy():
		return null
	if enemy != null and is_instance_valid(enemy) and enemy.alive:
		return enemy
	return self


## Places the enemy when it is wanted and missing; takes it away when it
## is not wanted. Returns the enemy standing now (or null).
func refresh() -> Enemy:
	if enemy != null and (not is_instance_valid(enemy) or enemy.is_queued_for_deletion() \
			or not enemy.alive):
		enemy = null
	var want: bool = wants_enemy()
	if want and enemy == null and not fallen and is_inside_tree():
		_spawn()
	elif not want and enemy != null and enemy.alive:
		enemy.queue_free()
		enemy = null
	return enemy


func _spawn() -> void:
	var scene: PackedScene = load(enemy_scene) as PackedScene
	if scene == null:
		push_error("QuestEnemySpawner %s: no scene at %s" % [name, enemy_scene])
		return
	var e: Enemy = scene.instantiate() as Enemy
	e.quest_enemy = true
	e.quest_id = quest_id
	e.quest_stage = stage
	for key: Variant in enemy_props:
		e.set(StringName(str(key)), enemy_props[key])
	e.died.connect(_on_died)
	add_child(e)
	e.global_position = global_position
	enemy = e


func _on_died(e: Enemy) -> void:
	fallen = true
	if loot_item == &"":
		return
	var gs: Node = _game_state()
	if gs != null and bool(gs.call(&"give_key_item", loot_item)):
		var region: Region = Region.of(self)
		if region != null and loot_label != "":
			last_stamp = WorldStamp.create(loot_label, e.global_position + Vector2(0, -e.mark_height(40.0, 24.0)), 1.6,
				WorldStamp.COLOR_GREEN)
			region.add_child(last_stamp)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null
