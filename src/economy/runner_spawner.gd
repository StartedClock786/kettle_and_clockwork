class_name RunnerSpawner
extends Node2D
## Puts the Loot Runner (the Panicked Tax Auditor) into a region and pays
## for catching him. Slice 2 plan section 4.7.
##
## - Spawn points are this node's [Marker2D] children (the Test Field has
##   three, each at least 400 px from every cluster member). He spawns at
##   one of them, picked by the loot RNG, when the region loads (unless he
##   escaped since the last rest) and again on every rest here
##   ([method after_rest]), replacing any Runner still about.
## - Caught: the first catch in the region ever (saved,
##   [method GameState.catch_runner]) drops 1 Core pickup; every later catch
##   drops 1 Health and 1 Poop. Drops go through the region's
##   [LootDirector], so they hop, magnetise and are swept like kill drops,
##   but they never touch the kill count or the Shard tally.
## - Escaped: a puff of paperwork; he is gone until the next rest in the
##   region ([method GameState.escape_runner], session only).
##
## Time is injected through [method step]; [member auto_step] lets play feed
## it from [method Node._physics_process].

signal runner_spawned(runner: LootRunner)
## He was caught; [param first] is true for the first catch in the region.
signal runner_caught(runner: LootRunner, first: bool)
signal runner_escaped(runner: LootRunner)

const RUNNER_SCENE: String = "res://scenes/loot_runner.tscn"
const PUFF_TEXT: String = "*poof*"
const PUFF_COLOR := Color(0.93, 0.89, 0.76)

## Region id in the save. Empty = the id of the [Region] this is in.
@export var region_id: StringName = &""

var game_state: Node = null
## The Runner in play, or null (caught, escaped or not spawned).
var runner: LootRunner = null
## False makes the Runner and the puff wait for [method step].
var auto_step: bool = true

var _region: Region = null
var _stamps: Array[WorldStamp] = []


func _ready() -> void:
	_region = Region.of(self)
	if region_id == &"" and _region != null:
		region_id = _region.region_id
	if game_state == null and _region != null:
		game_state = _region.game_state
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	if game_state != null and not game_state.is_runner_escaped(region_id):
		spawn()


## The spawn points (global positions), in scene order.
func spawn_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for child: Node in get_children():
		if child is Marker2D:
			out.append((child as Marker2D).global_position)
	return out


## Spawns the Runner at spawn point [param index], or at one picked by the
## loot RNG when [param index] is -1. Any Runner still about is removed
## first. Returns the new Runner, or null if there are no spawn points.
func spawn(index: int = -1) -> LootRunner:
	despawn()
	var points: Array[Vector2] = spawn_points()
	if points.is_empty():
		return null
	if index < 0 or index >= points.size():
		index = _pick(points.size())
	var r: LootRunner = (load(RUNNER_SCENE) as PackedScene).instantiate() as LootRunner
	r.name = "LootRunner"
	r.auto_step = false
	r.glint = not _caught_before()
	add_child(r, true)
	r.place_at(points[index])
	r.died.connect(_on_runner_died)
	r.escaped.connect(_on_runner_escaped)
	runner = r
	runner_spawned.emit(r)
	return r


## Removes the Runner in play, if any (no drop, no escape).
func despawn() -> void:
	if runner != null and is_instance_valid(runner):
		_remove(runner)
	runner = null


## The index of the spawn point the current Runner started at, or -1.
func spawn_index() -> int:
	if runner == null:
		return -1
	return spawn_points().find(runner.brain.home)


## After a rest in the region: a fresh Runner at a random spawn point.
func after_rest() -> void:
	spawn()


func step(delta: float) -> void:
	if runner != null and is_instance_valid(runner):
		runner.step(delta)
	for s: WorldStamp in _stamps.duplicate():
		if is_instance_valid(s) and not s.done:
			s.step(delta)
	_stamps = _stamps.filter(func(s: WorldStamp) -> bool: return is_instance_valid(s) and not s.done)


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


## The puffs of paperwork still on screen.
func stamps() -> Array[WorldStamp]:
	var out: Array[WorldStamp] = []
	for s: WorldStamp in _stamps:
		if is_instance_valid(s) and not s.done:
			out.append(s)
	return out


# --- internals ---

func _pick(count: int) -> int:
	if game_state == null or count <= 1:
		return 0
	var rng: RandomNumberGenerator = game_state.rng
	return rng.randi_range(0, count - 1)


func _caught_before() -> bool:
	return game_state != null and game_state.is_runner_caught(region_id)


func _director() -> LootDirector:
	return _region.loot_director() if _region != null else null


func _on_runner_died(enemy: Enemy) -> void:
	var r: LootRunner = enemy as LootRunner
	var at: Vector2 = r.global_position
	var first: bool = game_state != null and game_state.catch_runner(region_id)
	var director: LootDirector = _director()
	if director != null:
		var hop: float = director.rules.hop_distance
		if first:
			director.spawn(PickupRules.Kind.CORE, at, Vector2.UP * hop)
		else:
			director.spawn(PickupRules.Kind.HEALTH, at, Vector2.LEFT * hop)
			director.spawn(PickupRules.Kind.POOP, at, Vector2.RIGHT * hop)
	if runner == r:
		runner = null
	runner_caught.emit(r, first)
	r.queue_free()


func _on_runner_escaped(r: LootRunner) -> void:
	if game_state != null:
		game_state.escape_runner(region_id)
	var stamp_time: float = 1.2
	var director: LootDirector = _director()
	if director != null:
		stamp_time = director.loot_tuning().stamp_time
	var puff: WorldStamp = WorldStamp.create(PUFF_TEXT, r.global_position, stamp_time, PUFF_COLOR)
	puff.auto_step = false
	add_child(puff)
	_stamps.append(puff)
	if runner == r:
		runner = null
	runner_escaped.emit(r)
	r.queue_free()


func _remove(r: LootRunner) -> void:
	if not is_instance_valid(r):
		return
	if r.get_parent() != null:
		r.get_parent().remove_child(r)
	r.queue_free()
