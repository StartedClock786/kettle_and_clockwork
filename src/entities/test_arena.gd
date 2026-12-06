class_name TestArena
extends Node2D
## The Slice 1 test arena (plan chunk 9), left to right: the start area with
## the Campfire stub and a training dummy, then Cluster A (3 Walkers +
## 1 Shielded), Cluster B (2 Walkers + 2 Flyers) and Cluster C (1 Shielded +
## 2 Diggers + 1 Walker). Clusters are far enough apart that no spot is inside
## the aggro radius of two clusters, and the start area is outside all of
## them. A Campfire rest or a party wipe resets every cluster.

const TILE: int = PlaceholderTileset.TILE_SIZE
const COLS: int = 80
const ROWS: int = 22
## Interior pillars (tile coordinates): cover in the gaps between areas.
const PILLARS: Array[Vector2i] = [
	Vector2i(17, 6), Vector2i(17, 15),
	Vector2i(35, 7), Vector2i(35, 14),
	Vector2i(55, 10),
]

@onready var ground: TileMapLayer = $Ground


func _ready() -> void:
	build_tiles()
	_apply_camera_limits()
	for fire: Node in get_tree().get_nodes_in_group(&"interactables"):
		if fire is Campfire:
			(fire as Campfire).rested.connect(_on_rested)
	for player: Node in get_tree().get_nodes_in_group(&"players"):
		if player is Player:
			(player as Player).wiped.connect(reset_encounters)


## Fills the tile layer: border walls, pillars, floor everywhere else.
func build_tiles() -> void:
	ground.tile_set = PlaceholderTileset.build()
	ground.clear()
	for y: int in ROWS:
		for x: int in COLS:
			var cell := Vector2i(x, y)
			var is_wall: bool = x == 0 or y == 0 or x == COLS - 1 or y == ROWS - 1 or PILLARS.has(cell)
			ground.set_cell(cell, PlaceholderTileset.SOURCE_ID,
				PlaceholderTileset.WALL if is_wall else PlaceholderTileset.FLOOR)


func world_size() -> Vector2:
	return Vector2(COLS * TILE, ROWS * TILE)


## World position of the center of a tile.
func tile_center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0


## Every encounter cluster in the arena, left to right as placed.
func clusters() -> Array[EncounterCluster]:
	var out: Array[EncounterCluster] = []
	for child: Node in get_children():
		if child is EncounterCluster:
			out.append(child as EncounterCluster)
	return out


func cluster(cluster_name: StringName) -> EncounterCluster:
	for c: EncounterCluster in clusters():
		if c.cluster_name == cluster_name:
			return c
	return null


## Respawns and re-arms every cluster (Campfire rest, party wipe).
func reset_encounters() -> void:
	for c: EncounterCluster in clusters():
		c.reset()


func _on_rested(_player: Player) -> void:
	reset_encounters()


func _apply_camera_limits() -> void:
	var size: Vector2 = world_size()
	for player: Node in get_tree().get_nodes_in_group(&"players"):
		var camera: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
		if camera == null:
			continue
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(size.x)
		camera.limit_bottom = int(size.y)
