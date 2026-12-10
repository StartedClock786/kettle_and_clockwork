class_name EncounterCluster
extends Node2D
## An encounter cluster (plan section 4.4): owns its child enemies. They start
## dormant (standing still, not attacking). When any living member is within
## the aggro radius ([member GlobalTuning.cluster_aggro_radius], 200 px) of a
## player, or any member takes damage, the whole cluster wakes up. When all
## members are dead it emits [signal cluster_cleared] once.
##
## [method reset] (Campfire rest or party wipe) removes whatever is left and
## respawns every member as it was placed in the scene, dormant again. The
## counting and aggro rules live in the pure [ClusterState].
##
## Slice 3 section 4.6:
## - A cluster with a [Line2D] child is a **patrol group**: its 1 to 3
##   members walk that path ([PatrolPath]: a closed line loops, an open one
##   goes back and forth) while dormant, at
##   [member GlobalTuning.patrol_speed_mult] of their speed. It aggros,
##   clears and resets like any cluster, but pays no first-clear base
##   material and carries no Audit Notice (the Region and [AuditChallenge]
##   check [method is_patrol]).
## - Every member gets a home ([method Enemy.set_home]) and leashes past
##   [member GlobalTuning.leash_radius]. A member back home stands dormant
##   (or patrols) and wakes again on its own by aggro range or damage; when
##   every living member is home the whole cluster goes dormant again
##   ([signal cluster_slept]), which fails a running Audit Notice.

## Emitted once when the whole cluster wakes up.
signal cluster_aggroed(cluster: EncounterCluster)
## Emitted once when the last member dies.
signal cluster_cleared(cluster: EncounterCluster)
## Emitted when an awake cluster goes dormant again because every living
## member leashed home.
signal cluster_slept(cluster: EncounterCluster)

## A readable name for debugging and later content ("A", "B", "C").
@export var cluster_name: StringName = &""

var state: ClusterState
## The living-or-dead members currently spawned (dead ones are freed).
var members: Array[Enemy] = []
## The patrol route (world space) when this is a patrol group, else null.
var patrol: PatrolPath = null

## How to respawn each member: scene path, position and exported values.
var _specs: Array[Dictionary] = []


func _ready() -> void:
	y_sort_enabled = true
	add_to_group(&"clusters")
	patrol = _read_patrol_path()
	for child: Node in get_children():
		var enemy: Enemy = child as Enemy
		if enemy == null:
			continue
		_specs.append(_spec_of(enemy))
		_adopt(enemy)
	state = ClusterState.new(members.size())
	state.aggroed.connect(_on_state_aggroed)
	state.cleared.connect(_on_state_cleared)
	state.slept.connect(_on_state_slept)


func _physics_process(_delta: float) -> void:
	step()


## Checks whether a player has come close enough to wake the cluster.
## While awake, a member back home after a leash wakes again on its own
## when a player comes within the aggro radius of it.
func step() -> void:
	if state.is_cleared:
		return
	var players: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player: Node2D = node as Node2D
		if player != null:
			players.append(player.global_position)
	var radius: float = Tuning.globals.cluster_aggro_radius
	if state.is_aggroed:
		for enemy: Enemy in living_members():
			if enemy.dormant and not enemy.is_returning() \
					and ClusterState.nearest_distance(players, enemy.global_position) <= radius:
				enemy.dormant = false
		return
	state.notice(living_positions(), players, radius)


## True for a patrol group (it has a path).
func is_patrol() -> bool:
	return patrol != null


func is_aggroed() -> bool:
	return state.is_aggroed


func is_cleared() -> bool:
	return state.is_cleared


## Members that are still alive.
func living_members() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for enemy: Enemy in members:
		if is_instance_valid(enemy) and enemy.alive:
			out.append(enemy)
	return out


## Global positions of the living members, the points every per-member
## distance check uses (aggro, Audit Notice, spacing).
func living_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for enemy: Enemy in living_members():
		out.append(enemy.global_position)
	return out


## Distance from [param point] (global) to the nearest living member, or INF
## when none is alive. Slice 2 never measures to a cluster centre; every
## "how close is a player to this cluster?" goes through here. Agrees with
## the aggro check: the cluster notices a player exactly when this is at
## most the aggro radius.
func distance_to_nearest_member(point: Vector2) -> float:
	return ClusterState.nearest_distance(living_positions(), point)


## The id the save and the challenges use for this cluster: its
## [member cluster_name], or the node name when that is empty. The Test Field
## names its clusters "1" to "8" (both), matching [member ChallengeDef.cluster_name].
func cluster_id() -> StringName:
	return cluster_name if cluster_name != &"" else StringName(name)


## Removes every member without killing it (no [signal Enemy.died], so no kill
## is counted and no loot drops) and marks the cluster cleared without
## emitting [signal cluster_cleared]. A region does this on load for clusters
## cleared since the last rest; [method reset] brings them back.
func clear_quietly() -> void:
	_free_members()
	state.set_cleared()


## Wakes the whole cluster at once (also used by tests and later content).
func aggro() -> void:
	state.aggro()


## Respawns every member where it was placed, dormant, and re-arms the
## cluster so it can aggro and be cleared again.
func reset() -> void:
	_free_members()
	for spec: Dictionary in _specs:
		var enemy: Enemy = (load(spec.scene) as PackedScene).instantiate() as Enemy
		for key: String in spec.props:
			enemy.set(key, spec.props[key])
		enemy.position = spec.position
		add_child(enemy)
		_adopt(enemy)
	state.reset(members.size())


func _free_members() -> void:
	for enemy: Enemy in members:
		if is_instance_valid(enemy):
			remove_child(enemy)
			enemy.queue_free()
	members.clear()


func _adopt(enemy: Enemy) -> void:
	enemy.dormant = true
	enemy.set_home(enemy.global_position, patrol)
	members.append(enemy)
	enemy.died.connect(_on_member_died)
	enemy.damaged.connect(_on_member_damaged.bind(enemy).unbind(1))
	enemy.returned_home.connect(_on_member_home)


## The first [Line2D] child as a [PatrolPath] in world space (hidden in
## play), or null.
func _read_patrol_path() -> PatrolPath:
	for child: Node in get_children():
		var line: Line2D = child as Line2D
		if line == null or line.get_point_count() == 0:
			continue
		line.visible = false
		var pts := PackedVector2Array()
		for i: int in line.get_point_count():
			pts.append(line.to_global(line.get_point_position(i)))
		return PatrolPath.new(pts, line.closed)
	return null


func _spec_of(enemy: Enemy) -> Dictionary:
	var props: Dictionary = {}
	for p: Dictionary in enemy.get_property_list():
		var usage: int = p.usage
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			var value: Variant = enemy.get(p.name)
			props[p.name] = value.duplicate() if value is Resource else value
	return {"scene": enemy.scene_file_path, "position": enemy.position, "props": props}


func _on_member_damaged(enemy: Enemy) -> void:
	if state.is_aggroed and is_instance_valid(enemy):
		enemy.dormant = false  # a member home after a leash, hit again
	state.on_member_damaged()


## A member got home after a leash: when every living member is home and
## dormant, the cluster is dormant again.
func _on_member_home(_enemy: Enemy) -> void:
	for e: Enemy in living_members():
		if not e.dormant or e.is_returning():
			return
	state.go_dormant()


func _on_member_died(enemy: Enemy) -> void:
	state.on_member_died()
	members.erase(enemy)
	enemy.queue_free()


func _on_state_aggroed() -> void:
	for enemy: Enemy in members:
		if is_instance_valid(enemy):
			enemy.dormant = false
	cluster_aggroed.emit(self)


func _on_state_cleared() -> void:
	cluster_cleared.emit(self)


func _on_state_slept() -> void:
	cluster_slept.emit(self)
