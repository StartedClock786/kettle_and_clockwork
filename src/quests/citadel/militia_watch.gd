class_name MilitiaWatch
extends Node
## The Citadel's Zealot Militia (Slice 4 plan section 4.8 quest 4, *Kill
## #34*). One per region that has militia, a child of the [Region].
##
## - **Tags the militia:** every enemy of the region that [MilitiaLog] calls
##   militia, judged by the district it stands in when it enters the tree
##   (where it was placed, or respawned on a rest), gets
##   [member Enemy.militia] (its scarf).
## - **Tobin:** each counted kill of a militia enemy ([signal
##   LootDirector.enemy_counted]) goes to [method GameState.record_militia_kill]
##   with the hero credited ([member Enemy.last_hit_hero]: a bleed kill is
##   the Vampire's), which tags Tobin when the rule holds.
## - **Mara Ashe:** once *Kill #34* ends with the truth, the first Walker of
##   patrol [constant Kill34.MARA_PATROL] wears the nameplate "M. ASHE". She
##   is that patrol's Walker as placed (same stats, counts and respawns like
##   any Walker), so the region's counted enemies are unchanged.

## Emitted when a militia kill tagged Tobin (kill number, hero).
signal tobin_tagged(kill_number: int, hero: StringName)

var region: Region = null
var game_state: Node = null
## Mara Ashe once she wears her nameplate (a respawn makes a new one).
var mara: Enemy = null
var _patrol: EncounterCluster = null
## Where Mara's Walker was placed ([member Enemy.placed_at]): the patrol's
## first Walker, noted the first time the patrol has members (on load, or
## its first respawn when it was cleared), when it is whole. A dead Mara
## never passes her nameplate to the other Walker.
var _mara_place: Variant = null


func _ready() -> void:
	region = Region.of(self)
	if region != null:
		game_state = region.game_state
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	get_tree().node_added.connect(_on_node_added)
	_connect_director.call_deferred()
	refresh.call_deferred()


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


## Tags every enemy of the region and puts Mara's nameplate on (safe to call
## any time).
func refresh() -> void:
	# The deferred first call can come after the scene has already been left
	# (a door taken in the frame the city loaded).
	if region == null or not is_instance_valid(region) or not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e != null and region.is_ancestor_of(e):
			tag(e)
	_note_mara_place()
	apply_mara()


## The district [param at] (global) lies in, or empty.
func district_at(at: Vector2) -> StringName:
	if region == null:
		return &""
	for d: District in region.districts():
		if d.contains(at):
			return d.district_id
	return &""


## Sets [member Enemy.militia] on [param enemy] when it is militia.
func tag(enemy: Enemy) -> bool:
	var m: bool = MilitiaLog.is_militia(enemy.enemy_id, int(enemy.garlic), enemy.quest_enemy,
			enemy.counts_for_loot, district_at(enemy.global_position))
	if m != enemy.militia:
		enemy.militia = m
		enemy.queue_redraw()
	return m


## The patrol Mara joins, or null.
func mara_patrol() -> EncounterCluster:
	if _patrol != null and is_instance_valid(_patrol):
		return _patrol
	if region == null:
		return null
	var found: Array[EncounterCluster] = []
	_collect(region, found)
	for c: EncounterCluster in found:
		if c.cluster_id() == Kill34.MARA_PATROL:
			_patrol = c
			return c
	return null


## Mara Ashe: the patrol's first Walker wears her nameplate once the truth
## was told. Returns her enemy, or null.
func apply_mara() -> Enemy:
	if game_state == null or not Kill34.mara_enlisted(game_state.get(&"data") as SaveData):
		return null
	var patrol: EncounterCluster = mara_patrol()
	if patrol == null or _mara_place == null:
		return null
	for e: Enemy in patrol.members:
		if is_instance_valid(e) and e.enemy_id == MilitiaLog.WALKER \
				and e.placed_at.is_equal_approx(_mara_place as Vector2):
			if e.nameplate != Kill34.MARA_NAMEPLATE:
				e.nameplate = Kill34.MARA_NAMEPLATE
				if e is Walker:
					(e as Walker).female = true
				e.queue_redraw()
			mara = e
			return e
	return null


## Notes where Mara stands from the patrol's first Walker, once. A patrol
## only loses members after it has had them all, so the first time it has
## any is a whole one.
func _note_mara_place() -> void:
	if _mara_place != null:
		return
	var patrol: EncounterCluster = mara_patrol()
	if patrol == null or patrol.members.is_empty():
		return
	for e: Enemy in patrol.members:
		if is_instance_valid(e) and e.enemy_id == MilitiaLog.WALKER:
			_mara_place = e.placed_at
			return


func _physics_process(_delta: float) -> void:
	# The truth is told at the gate while the city is loaded: put her on.
	if mara != null and is_instance_valid(mara) and mara.is_inside_tree():
		return
	if game_state != null and Kill34.mara_enlisted(game_state.get(&"data") as SaveData):
		apply_mara()


func _connect_director() -> void:
	var director: LootDirector = region.loot_director() if region != null else null
	if director != null and not director.enemy_counted.is_connected(_on_enemy_counted):
		director.enemy_counted.connect(_on_enemy_counted)


func _on_node_added(node: Node) -> void:
	var e: Enemy = node as Enemy
	if e == null or region == null or not region.is_ancestor_of(e):
		return
	# Its position and exports are set once it is in place.
	_retag.call_deferred(e)


func _retag(e: Enemy) -> void:
	if not is_instance_valid(e) or not e.is_inside_tree():
		return
	tag(e)
	_note_mara_place()
	apply_mara()


func _on_enemy_counted(enemy: Enemy, k: int, killer: Player) -> void:
	if enemy == null or not enemy.militia or game_state == null:
		return
	var hero: StringName = enemy.last_hit_hero
	if hero == &"" and killer != null:
		hero = killer.active_hero_id()
	var region_id: StringName = region.region_id if region != null else MilitiaLog.REGION
	if bool(game_state.call(&"record_militia_kill", region_id, k, hero)):
		tobin_tagged.emit(k, hero)


static func _collect(node: Node, out: Array[EncounterCluster]) -> void:
	for child: Node in node.get_children():
		if child is EncounterCluster:
			out.append(child as EncounterCluster)
		_collect(child, out)
