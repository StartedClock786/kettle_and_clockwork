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
## - A cluster whose enemies sit in [ClusterSubGroup] children has **linked
##   sub-groups** (section 2 "Linked wake", the gatehouse siege): each
##   sub-group wakes on its own by aggro range or a hit on one of its
##   members, or when its linked sub-group has lost
##   [member GlobalTuning.link_wake_fraction] of its members ([WakeLink]).
##   The first wake is the cluster's one [signal cluster_aggroed] (an Audit
##   Notice's timer starts there); a full leash or a reset puts every
##   sub-group back to dormant.
## - Every cluster and patrol is a point of interest (group [code]poi[/code],
##   section 3 rule 9).
##
## Slice 3 chunk 18 (Vampire Rescue Quest doc section 6): a cluster with a
## [member hidden_until_flag] is **withheld** while that saved flag is not
## set: it stays in the scene (its members are counted by layout tests) but
## is hidden, does not process (no aggro, no attacks; its bodies and boxes
## leave the physics space), and its members are out of the
## [code]enemies[/code] and garlic groups, so nothing targets them and no
## ring or cloud acts. [method release] (once the flag is set) brings it in;
## from then on it is a normal cluster. The Garlic Keepers arrive this way.

## Emitted once when the whole cluster wakes up.
signal cluster_aggroed(cluster: EncounterCluster)
## Emitted once when the last member dies.
signal cluster_cleared(cluster: EncounterCluster)
## Emitted when an awake cluster goes dormant again because every living
## member leashed home.
signal cluster_slept(cluster: EncounterCluster)

## A readable name for debugging and later content ("A", "B", "C").
@export var cluster_name: StringName = &""
## While this saved flag is not set the cluster is withheld (chunk 18).
@export var hidden_until_flag: StringName = &""

var state: ClusterState
## The living-or-dead members currently spawned (dead ones are freed).
var members: Array[Enemy] = []
## The patrol route (world space) when this is a patrol group, else null.
var patrol: PatrolPath = null
## The linked wake of the sub-groups, or null when there are none.
var link: WakeLink = null

## True while the cluster is withheld ([member hidden_until_flag]).
var withheld: bool = false

## How to respawn each member: scene path, position and exported values.
var _specs: Array[Dictionary] = []


func _ready() -> void:
	y_sort_enabled = true
	add_to_group(&"clusters")
	add_to_group(&"poi")
	patrol = _read_patrol_path()
	for child: Node in get_children():
		var group: ClusterSubGroup = child as ClusterSubGroup
		if group != null:
			if link == null:
				link = WakeLink.new()
			var n: int = 0
			for sub: Node in group.get_children():
				var e: Enemy = sub as Enemy
				if e != null:
					_specs.append(_spec_of(e))
					_adopt(e)
					n += 1
			link.add_group(group.sub_id(), n, group.wake_link)
			continue
		var enemy: Enemy = child as Enemy
		if enemy == null:
			continue
		_specs.append(_spec_of(enemy))
		_adopt(enemy)
	state = ClusterState.new(members.size())
	state.aggroed.connect(_on_state_aggroed)
	state.cleared.connect(_on_state_cleared)
	state.slept.connect(_on_state_slept)
	if hidden_until_flag != &"" and not _gate_flag_set():
		_withhold(true)


## Brings a withheld cluster in (its flag is set): shown, processing, its
## members targetable. Does nothing to a cluster that is not withheld.
func release() -> void:
	if withheld:
		_withhold(false)


func _withhold(on: bool) -> void:
	withheld = on
	visible = not on
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for enemy: Enemy in members:
		if is_instance_valid(enemy):
			_withhold_member(enemy, on)


func _withhold_member(enemy: Enemy, on: bool) -> void:
	if on:
		enemy.remove_from_group(&"enemies")
	else:
		enemy.add_to_group(&"enemies")
	var src: GarlicSource = enemy.garlic_source
	if src != null and is_instance_valid(src):
		if on:
			src.remove_from_group(GarlicSource.GROUP)
		else:
			src.add_to_group(GarlicSource.GROUP)


## True when [member hidden_until_flag] is set in the save (the region's
## GameState, else the autoload).
func _gate_flag_set() -> bool:
	var region: Region = Region.of(self)
	var gs: Node = region.game_state if region != null else null
	if gs == null and is_inside_tree():
		gs = get_node_or_null(^"/root/GameState")
	if gs == null:
		return false
	return (gs.get(&"data") as SaveData).flag(hidden_until_flag)


func _physics_process(_delta: float) -> void:
	step()


## Checks whether a player has come close enough to wake the cluster.
## While awake, a member back home after a leash wakes again on its own
## when a player comes within the aggro radius of it.
func step() -> void:
	if state.is_cleared or withheld:
		return
	var players: Array[Vector2] = []
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player: Node2D = node as Node2D
		if player != null:
			players.append(player.global_position)
	var radius: float = Tuning.globals.cluster_aggro_radius
	if link != null:
		_step_sub_groups(players, radius)
		return
	if state.is_aggroed:
		for enemy: Enemy in living_members():
			if enemy.dormant and not enemy.is_returning() \
					and ClusterState.nearest_distance(players, enemy.global_position) <= radius:
				enemy.dormant = false
		return
	state.notice(living_positions(), players, radius)


## With sub-groups: a dormant member near a player wakes its sub-group, or,
## when that sub-group is already awake (it got home after a leash), only
## itself.
func _step_sub_groups(players: Array[Vector2], radius: float) -> void:
	for enemy: Enemy in living_members():
		if not enemy.dormant or enemy.is_returning():
			continue
		if ClusterState.nearest_distance(players, enemy.global_position) > radius:
			continue
		var id: StringName = sub_group_of(enemy)
		if link.is_awake(id):
			if state.is_aggroed:
				enemy.dormant = false
		else:
			wake_sub_group(id)


## True when the cluster's enemies sit in linked sub-groups.
func has_sub_groups() -> bool:
	return link != null


## The sub-group id of [param enemy] (its [ClusterSubGroup] parent), or &"".
func sub_group_of(enemy: Enemy) -> StringName:
	if not is_instance_valid(enemy):
		return &""
	var group: ClusterSubGroup = enemy.get_parent() as ClusterSubGroup
	return group.sub_id() if group != null else &""


## The living members of sub-group [param id].
func sub_group_members(id: StringName) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e: Enemy in living_members():
		if sub_group_of(e) == id:
			out.append(e)
	return out


func is_sub_group_awake(id: StringName) -> bool:
	return link != null and link.is_awake(id)


## Wakes sub-group [param id] and every sub-group its link chain wakes with
## it; the first wake is the whole cluster's aggro.
func wake_sub_group(id: StringName) -> void:
	if link == null or state.is_cleared:
		return
	_wake_members(link.wake(id, Tuning.globals.link_wake_fraction))
	if not state.is_aggroed:
		state.aggro()


func _wake_members(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		for e: Enemy in sub_group_members(id):
			if not e.is_returning():
				e.dormant = false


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
## With sub-groups it wakes the lead sub-groups (those without a link); the
## linked ones follow by their links.
func aggro() -> void:
	if link != null and not state.is_cleared and not link.any_awake():
		for id: StringName in link.lead_ids():
			_wake_members(link.wake(id, Tuning.globals.link_wake_fraction))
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
		var parent: Node = spec.parent if is_instance_valid(spec.parent) else self
		parent.add_child(enemy)
		_adopt(enemy)
	if link != null:
		link.reset()
	state.reset(members.size())


func _free_members() -> void:
	for enemy: Enemy in members:
		if is_instance_valid(enemy):
			enemy.get_parent().remove_child(enemy)
			enemy.queue_free()
	members.clear()


func _adopt(enemy: Enemy) -> void:
	enemy.dormant = true
	enemy.placed_at = enemy.global_position
	enemy.set_home(enemy.global_position, patrol)
	members.append(enemy)
	if withheld:
		_withhold_member(enemy, true)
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
	return {"scene": enemy.scene_file_path, "position": enemy.position, "props": props,
		"parent": enemy.get_parent()}


func _on_member_damaged(enemy: Enemy) -> void:
	if link != null:
		var id: StringName = sub_group_of(enemy)
		if not link.is_awake(id):
			wake_sub_group(id)
		elif state.is_aggroed and is_instance_valid(enemy):
			enemy.dormant = false  # a member home after a leash, hit again
		return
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
	var id: StringName = sub_group_of(enemy)
	state.on_member_died()
	members.erase(enemy)
	enemy.queue_free()
	if link != null:
		var woken: Array[StringName] = link.on_member_died(id, Tuning.globals.link_wake_fraction)
		if not state.is_cleared:
			_wake_members(woken)


func _on_state_aggroed() -> void:
	if link != null:
		# Only the awake sub-groups' members (wake_sub_group / aggro).
		cluster_aggroed.emit(self)
		return
	for enemy: Enemy in members:
		if is_instance_valid(enemy):
			enemy.dormant = false
	cluster_aggroed.emit(self)


func _on_state_cleared() -> void:
	cluster_cleared.emit(self)


func _on_state_slept() -> void:
	if link != null:
		link.sleep()
	cluster_slept.emit(self)
