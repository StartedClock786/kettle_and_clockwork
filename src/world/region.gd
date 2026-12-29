class_name Region
extends Node2D
## Root of a region scene (Camp Hub, Test Field). Slice 2 plan sections 3
## and 4.1. Builds its placeholder tiles, makes sure every player has a rig,
## sets camera limits, and wires its Campfires, gates and players:
##
## - a gate sends the party to another scene through SceneRouter;
## - a Campfire rest sweeps ground loot into the wallet, heals every player,
##   resets the region's clusters and tells GameState (which saves and
##   records the respawn Campfire);
## - leaving the region (gate) and a wipe also sweep ground loot;
## - a wipe sends the party back to the last rested Campfire (any scene),
##   where it rests;
## - a cleared cluster stays cleared (members gone, nothing to fight) when the
##   party leaves and comes back, until a rest in this region; the first
##   clear of each cluster ever pays its base material (plan section 4.5);
## - mini challenges ([AuditChallenge]) re-arm on a rest here, and a running
##   one fails when the party leaves;
## - the Loot Runner ([RunnerSpawner]) respawns on a rest here;
## - its [QuestDirector] turns talks, quest areas, cleared clusters and
##   bosses into quest events (Slice 3 plan section 4.8);
## - a player entering one of its [District]s marks it visited (saved), and
##   [method map_model] is what its map shows (Slice 3 section 4.10). A
##   region has a map when it has a district.
##
## SceneRouter injects [member router] and [member game_state] before the
## region enters the tree; without them (a region opened on its own, such as
## from the editor or a scene-runner test) it uses the autoloads.

const RIG_SCENE: String = "res://scenes/player_rig.tscn"
const TILE: int = PlaceholderTileset.TILE_SIZE

## Scene id from [WorldMap] (also the region id in the save).
@export var region_id: StringName = &""
## True for regions with kills and loot (Test Field): they get a saved
## RegionState and a ledger row. The Camp Hub is not one.
@export var is_combat_region: bool = false
@export var cols: int = 40
@export var rows: int = 24
## Interior wall tiles (tile coordinates).
@export var pillars: Array[Vector2i] = []
## Interior walls as blocks of tiles (tile coordinates; position and size),
## for long walls, moats and corridors.
@export var wall_rects: Array[Rect2i] = []
## Big regions (the Citadel, Slice 3 chunk 16): the floor as blocks of tiles.
## When set, only these blocks (minus [member pillars] and
## [member wall_rects]) are floor; a tile next to floor (8 neighbours) is
## wall, and everything else (cliff and sky) has no tile at all, so it costs
## no collision. Empty (every other region): floor everywhere inside the
## border, as before.
@export var walkable_rects: Array[Rect2i] = []

var router: Node = null
var game_state: Node = null
## Turns talks, areas, clusters and bosses here into quest events (Slice 3
## section 4.8); made in [method _ready].
var quest_director: QuestDirector = null

var _leaving: bool = false
## Its districts, collected once in [method _ready] (they never change).
var _districts: Array[District] = []
var _districts_ready: bool = false
var _camp_doors: Array[CampDoor] = []
## Visited districts without a GameState (a region opened on its own).
var _visited_local: Array[StringName] = []
## The phase without a GameState (a region opened on its own).
var _phase_local: StringName = DayPhase.DAY
## Its night tint (outdoor regions), made in [method _ready].
var night_look: NightLook = null
## Where a hero can walk here, made on the first press of the Guide.
var _guide_grid: GuideGrid = null
## The same for the Vampire, who keeps out of running water.
var _dry_grid: GuideGrid = null
## The last one found ([method loot_director]).
var _loot_director: LootDirector = null

@onready var ground: TileMapLayer = $Ground


## The Region a node belongs to, or null.
static func of(node: Node) -> Region:
	var n: Node = node
	while n != null:
		if n is Region:
			return n as Region
		n = n.get_parent()
	return null


func _ready() -> void:
	if game_state == null:
		game_state = get_node_or_null(^"/root/GameState")
	if router == null:
		router = get_node_or_null(^"/root/SceneRouter")
	build_tiles()
	_ensure_rigs()
	_apply_lineups()
	_apply_camera_limits()
	if is_combat_region and game_state != null:
		game_state.region(region_id)  # visiting creates the saved RegionState
	if region_id == WorldMap.CAMP and game_state != null:
		for door: CampDoor in gates():
			CampDoor.aim(door, game_state.data as SaveData)
	for gate: RegionGate in gates():
		gate.entered_by.connect(_on_gate_entered.bind(gate))
	for p: Player in players():
		p.wiped.connect(_on_player_wiped)
	for c: EncounterCluster in clusters():
		if game_state != null and game_state.is_cluster_cleared(region_id, c.cluster_id()):
			c.clear_quietly()
		c.cluster_cleared.connect(_on_cluster_cleared)
	for ch: AuditChallenge in challenges():
		ch.wire_players(players())
	quest_director = QuestDirector.new()
	quest_director.name = "QuestDirector"
	add_child(quest_director)
	quest_director.wire(self, game_state)
	_camp_doors = camp_doors()
	_districts = districts()
	_districts_ready = true
	_setup_day_night()


func _physics_process(_delta: float) -> void:
	track_districts()


# --- layout ---

## Fills the tile layer: border walls, pillars, floor everywhere else (or,
## with [member walkable_rects], floor only there; see [method floor_grid]).
func build_tiles() -> void:
	ground.tile_set = PlaceholderTileset.build()
	ground.clear()
	if not walkable_rects.is_empty():
		_build_walkable_tiles()
		return
	for y: int in rows:
		for x: int in cols:
			var cell := Vector2i(x, y)
			var is_wall: bool = x == 0 or y == 0 or x == cols - 1 or y == rows - 1 \
					or is_interior_wall(cell)
			ground.set_cell(cell, PlaceholderTileset.SOURCE_ID,
				PlaceholderTileset.WALL if is_wall else PlaceholderTileset.FLOOR)


## With [member walkable_rects]: one byte per tile, row by row (index
## y * cols + x): 1 = floor, 0 = not floor. Clipped inside the border.
func floor_grid() -> PackedByteArray:
	var grid := PackedByteArray()
	grid.resize(cols * rows)
	var inner := Rect2i(1, 1, cols - 2, rows - 2)
	for r: Rect2i in walkable_rects:
		_fill(grid, r.intersection(inner), 1)
	for r: Rect2i in wall_rects:
		_fill(grid, r.intersection(inner), 0)
	for c: Vector2i in pillars:
		if inner.has_point(c):
			grid[c.y * cols + c.x] = 0
	return grid


## True when [param cell] is floor (any region).
func is_floor(cell: Vector2i) -> bool:
	return ground.get_cell_atlas_coords(cell) == PlaceholderTileset.FLOOR \
			and ground.get_cell_source_id(cell) == PlaceholderTileset.SOURCE_ID


func _fill(grid: PackedByteArray, r: Rect2i, value: int) -> void:
	for y: int in range(r.position.y, r.end.y):
		var row: int = y * cols
		for x: int in range(r.position.x, r.end.x):
			grid[row + x] = value


func _build_walkable_tiles() -> void:
	var grid: PackedByteArray = floor_grid()
	for y: int in rows:
		var row: int = y * cols
		for x: int in cols:
			if grid[row + x] == 1:
				ground.set_cell(Vector2i(x, y), PlaceholderTileset.SOURCE_ID, PlaceholderTileset.FLOOR)
				continue
			var near_floor: bool = false
			for dy: int in range(maxi(y - 1, 0), mini(y + 2, rows)):
				var nrow: int = dy * cols
				for dx: int in range(maxi(x - 1, 0), mini(x + 2, cols)):
					if grid[nrow + dx] == 1:
						near_floor = true
						break
				if near_floor:
					break
			if near_floor:
				ground.set_cell(Vector2i(x, y), PlaceholderTileset.SOURCE_ID, PlaceholderTileset.WALL)


## True for a pillar or a tile inside one of [member wall_rects].
func is_interior_wall(cell: Vector2i) -> bool:
	if pillars.has(cell):
		return true
	for r: Rect2i in wall_rects:
		if r.has_point(cell):
			return true
	return false


func world_size() -> Vector2:
	return Vector2(cols * TILE, rows * TILE)


func display_name() -> String:
	return WorldMap.scene_name(region_id)


# --- lookups ---

## Every player rig, ordered by player index.
func players() -> Array[Player]:
	var out: Array[Player] = []
	for child: Node in get_children():
		if child is Player:
			out.append(child as Player)
	out.sort_custom(func(a: Player, b: Player) -> bool: return a.player_index < b.player_index)
	return out


func player(index: int) -> Player:
	for p: Player in players():
		if p.player_index == index:
			return p
	return null


func spawn_markers() -> Array[SpawnMarker]:
	var out: Array[SpawnMarker] = []
	_collect(self, out, SpawnMarker)
	return out


func spawn_marker(spawn_id: StringName) -> SpawnMarker:
	for m: SpawnMarker in spawn_markers():
		if m.spawn_id == spawn_id:
			return m
	return null


func campfires() -> Array[Campfire]:
	var out: Array[Campfire] = []
	_collect(self, out, Campfire)
	return out


func campfire(campfire_id: StringName) -> Campfire:
	for c: Campfire in campfires():
		if c.campfire_id == campfire_id:
			return c
	return null


## The Gunsmith's stall (the Camp Hub), or null.
func gunsmith_stall() -> GunsmithStall:
	var out: Array[GunsmithStall] = []
	_collect(self, out, GunsmithStall)
	return out[0] if not out.is_empty() else null


func gates() -> Array[RegionGate]:
	var out: Array[RegionGate] = []
	_collect(self, out, RegionGate)
	return out


## The kettles that lead to camp, in scene order (camp's own is not one).
func camp_doors() -> Array[CampDoor]:
	var out: Array[CampDoor] = []
	for g: RegionGate in gates():
		if g is CampDoor and (g as CampDoor).door_id != &"":
			out.append(g as CampDoor)
	return out


## The kettle in [param district] nearest to [param at], or null.
func nearest_camp_door(at: Vector2, district: District) -> CampDoor:
	var best: CampDoor = null
	for door: CampDoor in _camp_doors:
		if district.contains(door.global_position) and (best == null
				or at.distance_squared_to(door.global_position)
				< at.distance_squared_to(best.global_position)):
			best = door
	return best


## Carriage stops placed here (Slice 3 section 4.9), in scene order.
func carriage_stops() -> Array[CarriageStop]:
	var out: Array[CarriageStop] = []
	_collect(self, out, CarriageStop)
	return out


func carriage_stop(stop_id: StringName) -> CarriageStop:
	for s: CarriageStop in carriage_stops():
		if s.stop_id == stop_id:
			return s
	return null


## In-scene shortcuts (the funicular and lifts, section 4.9).
func shortcuts() -> Array[TravelShortcut]:
	var out: Array[TravelShortcut] = []
	_collect(self, out, TravelShortcut)
	return out


## Its districts (Slice 3 section 3 rule 6), in scene order.
func districts() -> Array[District]:
	if _districts_ready:
		return _districts.duplicate()
	var out: Array[District] = []
	_collect(self, out, District)
	return out


## The district [param at] is in, or null.
func district_at(at: Vector2) -> District:
	for d: District in districts():
		if d.contains(at):
			return d
	return null


## Where a hero can walk here now (Slice 5.5 plan section 3 rule 6).
## [param dry]: for the Vampire, round the rivers ([RunningWater]).
func guide_grid(dry: bool = false) -> GuideGrid:
	if dry:
		if _dry_grid == null:
			_dry_grid = GuideGrid.new(self, true)
		_dry_grid.refresh()
		return _dry_grid
	if _guide_grid == null:
		_guide_grid = GuideGrid.new(self)
	_guide_grid.refresh()
	return _guide_grid


## True when the region has a map (Slice 3 section 4.1: the Campfire's Map
## row and the carriage posts' maps): it has at least one district.
func has_map() -> bool:
	return not districts().is_empty()


## The Tax Office and other landmarks the map always shows.
func map_landmarks() -> Array[MapLandmark]:
	var out: Array[MapLandmark] = []
	_collect(self, out, MapLandmark)
	return out


## Signposts placed here (section 4.10).
func signposts() -> Array[Signpost]:
	var out: Array[Signpost] = []
	_collect(self, out, Signpost)
	return out


func is_district_visited(id: StringName) -> bool:
	if game_state != null:
		return bool(game_state.call(&"is_district_visited", id))
	return _visited_local.has(id)


## Marks a district visited (saved through GameState). True the first time.
func visit_district(id: StringName) -> bool:
	if game_state != null:
		return bool(game_state.call(&"visit_district", id))
	if id == &"" or _visited_local.has(id):
		return false
	_visited_local.append(id)
	return true


## Every player standing in a district marks it visited (every physics tick).
func track_districts() -> void:
	if _districts.is_empty():
		return
	for p: Player in players():
		for d: District in _districts:
			if not d.contains(p.global_position):
				continue
			if not is_district_visited(d.district_id):
				visit_district(d.district_id)
			var door: CampDoor = nearest_camp_door(p.global_position, d)
			if door != null and game_state != null:
				game_state.near_camp_door = WorldMap.camp_door_spawn(door.door_id)


## What this region's map shows now (Slice 3 section 4.10): its districts
## (named once visited), discovered Campfires, unlocked carriage stops and
## shortcuts, and its landmarks. The visited list is the save's own.
func map_model() -> MapModel:
	var visited: Array[StringName] = _visited_local
	var discovered: Array[StringName] = []
	if game_state != null:
		visited = (game_state.get(&"data") as SaveData).districts_visited
		discovered = (game_state.get(&"data") as SaveData).campfires_discovered
	var m := MapModel.new(Rect2(Vector2.ZERO, world_size()), visited, display_name())
	for d: District in districts():
		m.add_district(d.district_id, d.display_name, d.world_rect())
	for c: Campfire in campfires():
		if c.campfire_id != &"":
			m.add_campfire(c.campfire_id, c.display_name(), c.global_position,
				discovered.has(c.campfire_id))
	for door: CampDoor in camp_doors():
		m.add_campfire(door.door_id, "To Camp", door.global_position, true)
	for s: CarriageStop in carriage_stops():
		m.add_stop(s.stop_id, s.display_name(), s.global_position, s.is_unlocked())
	for sc: TravelShortcut in shortcuts():
		m.add_shortcut(sc.flag_id, sc.label, sc.top_position(), sc.bottom_position(),
			sc.is_unlocked())
	for l: MapLandmark in map_landmarks():
		m.add_landmark(l.map_kind(), l.landmark_id, l.label, l.global_position)
	return m


## The region's LootDirector (combat regions), or null. Remembered: the audit
## posts ask every tick, and searching the whole Citadel each time made the
## game miss pictures.
func loot_director() -> LootDirector:
	if is_instance_valid(_loot_director) and is_ancestor_of(_loot_director):
		return _loot_director
	var out: Array[LootDirector] = []
	_collect(self, out, LootDirector)
	_loot_director = out[0] if not out.is_empty() else null
	return _loot_director


## Puts every Shard, Core, material and coin still on the ground into the
## wallet and clears the ground (plan section 2: dropped loot is never lost).
func sweep_loot() -> void:
	var director: LootDirector = loot_director()
	if director != null:
		director.sweep()


## The mini challenges (Audit Notice posts) of this region, in scene order.
func challenges() -> Array[AuditChallenge]:
	var out: Array[AuditChallenge] = []
	_collect(self, out, AuditChallenge)
	return out


## The challenge with [param challenge_id], or null.
func challenge(challenge_id: StringName) -> AuditChallenge:
	for ch: AuditChallenge in challenges():
		if ch.challenge_id == challenge_id:
			return ch
	return null


## The region's Loot Runner spawner, or null.
func runner_spawner() -> RunnerSpawner:
	var out: Array[RunnerSpawner] = []
	_collect(self, out, RunnerSpawner)
	return out[0] if not out.is_empty() else null


## The Loot Runner in play here, or null.
func loot_runner() -> LootRunner:
	var spawner: RunnerSpawner = runner_spawner()
	return spawner.runner if spawner != null else null


## Encounter clusters, in scene order (the Test Field: "1" to "8", left to
## right).
func clusters() -> Array[EncounterCluster]:
	var out: Array[EncounterCluster] = []
	_collect(self, out, EncounterCluster)
	return out


## The cluster with [param cluster_id] ([method EncounterCluster.cluster_id]),
## or null.
func cluster(cluster_id: StringName) -> EncounterCluster:
	for c: EncounterCluster in clusters():
		if c.cluster_id() == cluster_id:
			return c
	return null


# --- arriving ---

## Puts every player at [param spawn_id] (player 2 just below player 1) and
## makes that their wipe fallback. False if there is no such marker.
func place_players(spawn_id: StringName) -> bool:
	var marker: SpawnMarker = spawn_marker(spawn_id)
	if marker == null:
		push_error("Region %s has no spawn marker '%s'." % [region_id, spawn_id])
		return false
	for p: Player in players():
		p.global_position = marker.position_for(p.player_index)
		p.spawn_position = p.global_position
		p.velocity = Vector2.ZERO
		var camera: Camera2D = p.get_node_or_null(^"Camera2D") as Camera2D
		if camera != null:
			camera.reset_smoothing()
	return true


# --- day and night (Slice 4 plan section 4.1) ---

## The phase now: the save's, save-wide.
func phase() -> StringName:
	if game_state != null:
		return game_state.data.time_phase
	return _phase_local


## Sets the phase (a rest's wake choice, or F1). Without a GameState it is
## this region's own. Shows the change at once. False when nothing changed.
func set_phase(p_phase: StringName) -> bool:
	if not DayPhase.is_valid(p_phase):
		return false
	if game_state != null:
		# GameState emits phase_changed, which calls apply_phase.
		return bool(game_state.set_phase(p_phase))
	if _phase_local == p_phase:
		return false
	_phase_local = p_phase
	apply_phase()
	return true


## A save flag (false without a GameState).
func flag(id: StringName) -> bool:
	return game_state != null and (game_state.data as SaveData).flag(id)


## True outdoors (night tints it); false in an interior.
func is_outdoor() -> bool:
	return not WorldMap.is_interior(region_id)


## The colour the whole region is multiplied by now.
func ambient() -> Color:
	return DayPhase.ambient(phase(), is_outdoor(), _day_night().night_tint)


## Shows or hides every [PhaseOnly] node and shuts or opens every cache for
## the current phase, and gives every player a [HeroLight].
func apply_phase() -> void:
	var p: StringName = phase()
	var only: Array[PhaseOnly] = []
	_collect(self, only, PhaseOnly)
	for node: PhaseOnly in only:
		node.apply(p)
	var spots: Array[CacheSpot] = []
	_collect(self, spots, CacheSpot)
	for spot: CacheSpot in spots:
		spot.apply_phase(p)
	for pl: Player in players():
		hero_light(pl)


## The [HeroLight] of [param p] (made on first use).
func hero_light(p: Player) -> HeroLight:
	var light: HeroLight = p.get_node_or_null(^"HeroLight") as HeroLight
	if light == null:
		light = HeroLight.new()
		light.name = "HeroLight"
		p.add_child(light)
	return light


func _setup_day_night() -> void:
	night_look = NightLook.new()
	night_look.name = "NightLook"
	add_child(night_look)
	if game_state != null and game_state.has_signal(&"phase_changed"):
		game_state.phase_changed.connect(_on_phase_changed)
	apply_phase()


func _on_phase_changed(_phase: StringName) -> void:
	apply_phase()


func _day_night() -> DayNightTuning:
	var tuning: Node = get_node_or_null(^"/root/Tuning") if is_inside_tree() else null
	var t: DayNightTuning = tuning.get(&"day_night") as DayNightTuning if tuning != null else null
	return t if t != null else DayNightTuning.new()


# --- Campfire ---

## Rest at [param fire]: heals and revives every player and resets their
## cooldowns, resets every cluster here, respawns the Loot Runner, and lets GameState record the
## respawn Campfire, clear this region's session state and save. With
## [param wake] (the Rest menu's "Wake at" choice, Slice 4 section 2) the
## phase becomes that first; without it (a wipe's rest) the phase stays.
## [param after_wipe]: the router's rest after a wipe.
func rest_at(fire: Campfire, wake: StringName = &"", after_wipe: bool = false) -> void:
	if wake != &"":
		set_phase(wake)
	sweep_loot()
	for p: Player in players():
		p.rest()
	reset_encounters()
	clear_quest_enemies()
	if game_state != null:
		game_state.rest_at(fire.campfire_id, region_id, after_wipe)
		for p: Player in players():
			p.sync_max_hp()  # soup ends with a rest
			p.refresh_hud()
	HoraceGiver.sync(fire)  # Over Quota: he may have arrived with this rest
	for ch: AuditChallenge in challenges():
		ch.after_rest()
	var spawner: RunnerSpawner = runner_spawner()
	if spawner != null:
		spawner.after_rest()


## Records [param fire] as discovered (saved the first time).
func discover(fire: Campfire) -> void:
	if game_state != null and fire.campfire_id != &"":
		game_state.discover_campfire(fire.campfire_id)


## Slice 4 (plan section 2): after a rest, removes every quest enemy here
## whose stage no longer runs. Returns how many were removed.
func clear_quest_enemies() -> int:
	var removed: int = 0
	if not is_inside_tree():
		return 0
	var qs: QuestState = null
	if game_state != null:
		qs = QuestState.new((game_state.get(&"data") as SaveData).quests)
	for node: Node in get_tree().get_nodes_in_group(Enemy.QUEST_ENEMY_GROUP):
		var e: Enemy = node as Enemy
		if e == null or not is_ancestor_of(e) or e.is_queued_for_deletion():
			continue
		var active: bool = qs != null and qs.is_active(e.quest_id)
		var stage: int = qs.stage(e.quest_id) if qs != null else -1
		if not PropRules.stays_after_rest(active, stage, e.quest_stage):
			e.queue_free()
			removed += 1
	return removed


func reset_encounters() -> void:
	for c: EncounterCluster in clusters():
		c.reset()


# --- party state carried between scenes ---

## Writes every player's party HP into the session (before a scene change).
func capture_session() -> void:
	if game_state == null:
		return
	for p: Player in players():
		game_state.store_party(p.player_index, p.party_snapshot())


## Restores every player's party HP from the session (after arriving).
func restore_session() -> void:
	if game_state == null:
		return
	for p: Player in players():
		var snapshot: Dictionary = game_state.party_snapshot(p.player_index)
		if not snapshot.is_empty():
			p.apply_party_snapshot(snapshot)
		RunningWater.settle(p)


## Called by the router just before this scene is removed: sweeps the
## ground loot into the wallet, keeps the party HP, and where a citizen out
## catching fish was.
func before_exit() -> void:
	for ch: AuditChallenge in challenges():
		ch.abandon()
	sweep_loot()
	capture_session()
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		var citizen: Citizen = node as Citizen
		if citizen != null and citizen.catching != null and is_ancestor_of(citizen):
			citizen.catching.remember(game_state)


# --- internals ---

func _on_gate_entered(_player: Player, gate: RegionGate) -> void:
	if router == null or _leaving:
		return
	_leaving = true
	if gate is CampDoor and (gate as CampDoor).door_id != &"":
		_remember_way_in(WorldMap.camp_door_spawn((gate as CampDoor).door_id))
	elif gate.target_scene == WorldMap.CAMP and region_id == WorldMap.CITADEL:
		_remember_way_in(WorldMap.CITADEL_ENTRY_SPAWN)
	router.go_to.call_deferred(gate.target_scene, gate.target_spawn)


## A carriage trip picked in a travel menu here (Slice 3 section 4.9): the
## router moves the whole party to the stop (deferred, because a menu calls
## this from input). False while the party is already leaving, without a
## router, or for a stop the network will not go to from [param from_id].
func travel_by_carriage(from_id: StringName, to_id: StringName) -> bool:
	if router == null or _leaving:
		return false
	var net: CarriageNet = game_state.carriages() if game_state != null \
			else WorldMap.carriage_net([] as Array[StringName])
	if not net.can_travel(from_id, to_id):
		return false
	_leaving = true
	if to_id == WorldMap.CAMP_STOP:
		_remember_way_in(WorldMap.CARRIAGE_STOPS[from_id][1])
	router.travel_to_stop.call_deferred(to_id)
	return true


## Records the clear for the session and pays the first-ever clear's base
## material, flashing the wallet on the player credited with the last kill
## (every rig if no one is). A patrol group pays nothing (Slice 3 section
## 4.6).
func _on_cluster_cleared(c: EncounterCluster) -> void:
	if game_state == null:
		return
	if not game_state.clear_cluster(region_id, c.cluster_id(), not c.is_patrol()):
		return
	var director: LootDirector = loot_director()
	var killer: Player = director.last_killer if director != null else null
	if killer != null and is_instance_valid(killer):
		killer.flash_wallet(game_state.wallet())
		return
	for p: Player in players():
		p.flash_wallet(game_state.wallet())


func _on_player_wiped() -> void:
	sweep_loot()
	if router == null or _leaving:
		return
	_leaving = true
	if game_state != null:
		_remember_way_in(game_state.near_camp_door)
	router.respawn_after_wipe.call_deferred()


func _remember_way_in(spawn: StringName) -> void:
	if game_state != null:
		CampDoor.remember(game_state.data as SaveData, spawn)


## Lets the region take gates and wipes again (the router calls this when it
## keeps the same scene, for example a same-scene Travel or wipe).
func clear_leaving() -> void:
	_leaving = false


func _ensure_rigs() -> void:
	var wanted: int = 1
	if game_state != null:
		wanted = maxi(int(game_state.player_count), 1)
	var have: Array[Player] = players()
	var index: int = have.size() + 1
	while players().size() < wanted:
		var rig: Player = (load(RIG_SCENE) as PackedScene).instantiate() as Player
		rig.player_index = index
		rig.name = "PlayerRig%d" % index
		var first: Player = player(1)
		if first != null:
			rig.position = first.position + SpawnMarker.PLAYER_SPACING * float(index - 1)
		add_child(rig)
		index += 1


## Gives every player the save's roster and its own party (Slice 3 section
## 4.1). Without a GameState the rigs keep their exported heroes.
func _apply_lineups() -> void:
	if game_state == null:
		return
	for p: Player in players():
		p.set_lineup(game_state.data.roster, game_state.party_for(p.player_index))


func _apply_camera_limits() -> void:
	var size: Vector2 = world_size()
	for p: Player in players():
		var camera: Camera2D = p.get_node_or_null(^"Camera2D") as Camera2D
		if camera == null:
			continue
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(size.x)
		camera.limit_bottom = int(size.y)


func _collect(node: Node, out: Array, type: Variant) -> void:
	for child: Node in node.get_children():
		if is_instance_of(child, type):
			out.append(child)
		if not child is Player:
			_collect(child, out, type)
