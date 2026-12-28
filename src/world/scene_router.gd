extends Node
## Changes scenes. Slice 2 plan section 3, rule 2.
##
## [method go_to] writes the session (party HP) to GameState before the old
## scene goes, loads the new scene, puts every PlayerRig at the named spawn
## marker, restores party HP and saves. Callers inside physics or input
## callbacks (gates, menus, wipes) call it deferred.
##
## The autoload swaps the tree's current scene. Tests make their own instance
## with [method configure], giving a host node to load scenes under and their
## own GameState, so the gdUnit runner's scene is never replaced.
## No class_name: Godot forbids one equal to the autoload name.

const TITLE_SCENE: String = "res://scenes/ui/title.tscn"

## Emitted after a new scene is in the tree and the players are placed.
signal scene_changed(scene: Node)

## The GameState to use (defaults to the autoload).
var game_state: Node = null
## Where scenes are loaded. Null = the tree root, swapping current_scene.
var host: Node = null
## The scene this router loaded last (with a host), or null.
var current: Node = null
## Scene id of the current region, or &"" (title screen, test arena).
var current_scene_id: StringName = &""


func _ready() -> void:
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")


func configure(p_game_state: Node, p_host: Node) -> void:
	game_state = p_game_state
	host = p_host


## The scene now shown: the host's scene, or the tree's current scene.
func current_scene() -> Node:
	if host != null:
		return current if is_instance_valid(current) else null
	return get_tree().current_scene if is_inside_tree() else null


## The current scene if it is a Region, else null.
func current_region() -> Region:
	return current_scene() as Region


## Loads [param scene_id] and puts the party at [param spawn_id]. Returns the
## new scene, or null if the scene id is unknown (nothing changes then).
## [param carry] false drops the old scene's party instead of carrying it
## (starting a game: the session was just reset).
func go_to(scene_id: StringName, spawn_id: StringName, carry: bool = true) -> Node:
	if not WorldMap.has_scene(scene_id):
		push_error("SceneRouter: unknown scene id '%s'." % scene_id)
		return null
	var packed: PackedScene = load(WorldMap.scene_path(scene_id)) as PackedScene
	if packed == null:
		push_error("SceneRouter: could not load scene '%s'." % scene_id)
		return null
	var old: Node = current_scene()
	if old is Region and carry:
		(old as Region).before_exit()
	var scene: Node = packed.instantiate()
	var region: Region = scene as Region
	if region != null:
		region.router = self
		region.game_state = game_state
	_detach(old)
	_attach(scene)
	current_scene_id = scene_id
	if region != null:
		region.place_players(spawn_id)
		region.restore_session()
	if game_state != null:
		game_state.save()
	scene_changed.emit(scene)
	return scene


## Moves the party to a Campfire: within the scene if it is already shown,
## otherwise through [method go_to]. Returns the region it ends in.
func travel_to_campfire(campfire_id: StringName) -> Region:
	return _to_campfire(campfire_id, true)


## A carriage trip (Slice 3 section 4.9) to [param stop_id]'s spawn marker:
## within the scene if it is already shown, otherwise through [method go_to]
## (HP carries, nothing rests, the respawn point stays). Every arriving
## player's screen fades in from black. Returns the region it ends in, or
## null for an unknown stop.
func travel_to_stop(stop_id: StringName) -> Region:
	if not WorldMap.has_carriage_stop(stop_id):
		push_error("SceneRouter: unknown carriage stop '%s'." % stop_id)
		return null
	var info: Array = WorldMap.CARRIAGE_STOPS[stop_id] as Array
	var region: Region = _to_spawn(info[0] as StringName, info[1] as StringName, true)
	if region != null:
		for p: Player in region.players():
			if p.wipe_fade != null:
				p.wipe_fade.play()
	return region


func _to_campfire(campfire_id: StringName, carry: bool) -> Region:
	if not WorldMap.has_campfire(campfire_id):
		push_error("SceneRouter: unknown Campfire '%s'." % campfire_id)
		return null
	return _to_spawn(WorldMap.campfire_scene(campfire_id),
		WorldMap.campfire_spawn(campfire_id), carry)


func _to_spawn(scene_id: StringName, spawn_id: StringName, carry: bool) -> Region:
	var region: Region = current_region()
	if region != null and current_scene_id == scene_id and carry:
		region.place_players(spawn_id)
		region.clear_leaving()
		if game_state != null:
			game_state.save()
		return region
	return go_to(scene_id, spawn_id, carry) as Region


## New Game and Continue: into the world at the save's respawn Campfire, as a
## fresh scene (nothing carried from whatever was shown before).
func start_game() -> Region:
	return _to_campfire(_respawn_id(), false)


## Back to the title screen (the F1 panel's Reset save). The old region is
## dropped without carrying anything; GameState is told to stop saving.
## Returns the title screen.
func go_to_title() -> Node:
	var packed: PackedScene = load(TITLE_SCENE) as PackedScene
	var title: Node = packed.instantiate()
	title.set(&"game_state", game_state)
	title.set(&"router", self)
	if game_state != null:
		game_state.end_game()
	_detach(current_scene())
	_attach(title)
	current_scene_id = &""
	scene_changed.emit(title)
	return title


## After a wipe: back to the last rested Campfire (in another scene if
## needed) and rest there. Slice 2 plan section 4.1.
func respawn_after_wipe() -> Region:
	var region: Region = travel_to_campfire(_respawn_id())
	if region == null:
		return null
	var fire: Campfire = region.campfire(game_state.data.respawn_campfire) \
			if game_state != null else null
	if fire != null:
		region.rest_at(fire, &"", true)
	for p: Player in region.players():
		if p.wipe_fade != null and not p.wipe_fade.is_playing():
			p.wipe_fade.play()
	return region


func _respawn_id() -> StringName:
	var id: StringName = game_state.data.respawn_campfire if game_state != null \
			else WorldMap.CAMP_CAMPFIRE
	return id if WorldMap.has_campfire(id) else WorldMap.CAMP_CAMPFIRE


func _detach(old: Node) -> void:
	if old == null:
		return
	var parent: Node = old.get_parent()
	if parent != null:
		parent.remove_child(old)
	old.queue_free()


func _attach(scene: Node) -> void:
	if host != null:
		host.add_child(scene)
		current = scene
		return
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	current = scene
