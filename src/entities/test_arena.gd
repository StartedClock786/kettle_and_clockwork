class_name TestArena
extends Node2D
## The Slice 1 test arena shell: a walled room built from a placeholder
## tileset. Chunk 9 adds the clusters and the final layout on top of this.

const TILE: int = PlaceholderTileset.TILE_SIZE
const COLS: int = 64
const ROWS: int = 22
## Interior pillars (tile coordinates) so there is something to slide around.
const PILLARS: Array[Vector2i] = [Vector2i(14, 6), Vector2i(14, 15), Vector2i(30, 10)]

@onready var ground: TileMapLayer = $Ground


func _ready() -> void:
	build_tiles()
	_apply_camera_limits()
	# Placeholder until the encounter clusters (chunk 9) own their enemies.
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		(enemy as Enemy).died.connect(_on_enemy_died)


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


func _on_enemy_died(enemy: Enemy) -> void:
	enemy.queue_free()
