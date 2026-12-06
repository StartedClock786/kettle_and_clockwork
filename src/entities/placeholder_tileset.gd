class_name PlaceholderTileset
extends RefCounted
## Builds the arena TileSet in code from the generated placeholder PNG
## (see tools/make_placeholder_tiles.gd). One physics layer on "world".

const TEXTURE_PATH: String = "res://assets/tiles/placeholder_tiles.png"
const TILE_SIZE: int = 32
const SOURCE_ID: int = 0
const FLOOR: Vector2i = Vector2i(0, 0)
const WALL: Vector2i = Vector2i(1, 0)


static func build() -> TileSet:
	var texture: Texture2D = load(TEXTURE_PATH) as Texture2D
	assert(texture != null, "Missing %s. Run tools/make_placeholder_tiles.gd, then import." % TEXTURE_PATH)
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, CollisionLayers.WORLD)
	tile_set.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	source.create_tile(FLOOR)
	source.create_tile(WALL)
	tile_set.add_source(source, SOURCE_ID)

	# Collision shapes can only be set once the source belongs to the TileSet.
	var half: float = TILE_SIZE / 2.0
	var data: TileData = source.get_tile_data(WALL, 0)
	data.add_collision_polygon(0)
	data.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
	]))
	return tile_set
