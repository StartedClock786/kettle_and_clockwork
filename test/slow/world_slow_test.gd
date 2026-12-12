extends GdUnitTestSuite
## Split from test/scene/world_test.gd (Slice 3 chunk 16): the gate check
## loads every scene, the Citadel and its 41 interiors included, and takes
## about 6 s.
##
## Its own GameState on a temporary save directory and its own SceneRouter,
## as in world_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("world_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _store() -> SaveStore:
	return SaveStore.new(_dir)


func _on_disk() -> SaveData:
	return _store().read().data


func _start() -> Region:
	_gs.new_game()
	return _router.start_game()


func _region() -> Region:
	return _router.current_region()


func _p1() -> Player:
	return _region().player(1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Waits until the router shows a different scene than [param before] (or
## [param max_frames] pass).
func _wait_for_change(before: Node, max_frames: int = 20) -> void:
	for i: int in max_frames:
		if _router.current_scene() != before:
			return
		await get_tree().physics_frame


func _spawn_pos(spawn_id: StringName, index: int = 1) -> Vector2:
	return _region().spawn_marker(spawn_id).position_for(index)


func _open_menu(fire_id: StringName) -> CampfireMenu:
	var p: Player = _p1()
	var fire: Campfire = _region().campfire(fire_id)
	fire.interact(p)
	return p.modal as CampfireMenu


func _wipe(p: Player) -> void:
	p.take_damage(99999.0)
	p.party.tick(1.0)  # past the auto-tag invulnerability
	p.take_damage(99999.0)


# --- world map and scenes ---

## Every gate's target spawn exists and lies outside every gate there. Each
## scene is loaded once to read its gates and once as a target (the Citadel
## has 44 gates; chunk 16).
func test_every_gate_leads_to_an_existing_spawn_outside_any_gate() -> void:
	var targets: Dictionary = {}  # scene id -> spawn ids
	for scene_id: StringName in WorldMap.SCENES:
		_router.go_to(scene_id, _first_spawn(scene_id))
		for gate: RegionGate in _region().gates():
			if not targets.has(gate.target_scene):
				targets[gate.target_scene] = []
			(targets[gate.target_scene] as Array).append(gate.target_spawn)
	for scene_id: StringName in targets:
		assert_bool(WorldMap.has_scene(scene_id)).override_failure_message(String(scene_id)).is_true()
		var spawns: Array = targets[scene_id] as Array
		_router.go_to(scene_id, spawns[0] as StringName)
		for target: StringName in spawns:
			assert_object(_region().spawn_marker(target)) \
				.override_failure_message("%s has no spawn %s" % [scene_id, target]).is_not_null()
			var at: Vector2 = _spawn_pos(target)
			for other: RegionGate in _region().gates():
				var half: Vector2 = other.size / 2.0 + Vector2(10, 10)
				var d: Vector2 = (at - other.global_position).abs()
				assert_bool(d.x > half.x or d.y > half.y) \
					.override_failure_message("spawn %s lies inside a gate" % target).is_true()


## A Campfire's spawn in [param scene_id], else its first spawn marker.
func _first_spawn(scene_id: StringName) -> StringName:
	for fire_id: StringName in WorldMap.CAMPFIRES:
		if WorldMap.campfire_scene(fire_id) == scene_id:
			return WorldMap.campfire_spawn(fire_id)
	var node: Node = (load(WorldMap.scene_path(scene_id)) as PackedScene).instantiate()
	var found: StringName = &""
	for child: Node in node.find_children("*", "Marker2D", true, false):
		if child is SpawnMarker:
			found = (child as SpawnMarker).spawn_id
			break
	node.free()
	return found


