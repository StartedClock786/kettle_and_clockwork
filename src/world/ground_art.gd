class_name GroundArt
extends TileMapLayer
## The painted ground of a district (Slice 5 plan section 3 item 7), lying over
## the region's [code]Ground[/code]. It has no collision: what is floor and
## what is wall is decided by Ground alone.
##
## It is a list of areas in tiles, each of one material; a later area covers an
## earlier one. A material without tiles in [ArtCatalog] is left out, so the
## greybox shows through. Which variant a tile gets depends only on where it
## is, so the ground is the same every time.

const ART_TILE: int = 16

@export var areas: Array[Rect2i] = []
## The material of each area (same length).
@export var materials: PackedStringArray = PackedStringArray()

var _seen: int = 0


func _ready() -> void:
	collision_enabled = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(ArtCatalog.ART_SCALE, ArtCatalog.ART_SCALE)
	rebuild()


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		rebuild()


## Lays every tile again.
func rebuild() -> void:
	_seen = ArtCatalog.revision
	clear()
	tile_set = null
	if ArtCatalog.placeholders or ArtCatalog.tiles.is_empty():
		return
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(ART_TILE, ART_TILE)
	# Atlas path -> source id.
	var sources: Dictionary = {}
	for material_id: StringName in ArtCatalog.tiles:
		var spec: Dictionary = ArtCatalog.tiles[material_id]
		var path: String = spec["atlas"]
		if not sources.has(path):
			if not ResourceLoader.exists(path, "Texture2D"):
				continue
			var source := TileSetAtlasSource.new()
			source.texture = load(path) as Texture2D
			source.texture_region_size = Vector2i(ART_TILE, ART_TILE)
			sources[path] = tiles.add_source(source)
		var atlas: TileSetAtlasSource = tiles.get_source(sources[path]) as TileSetAtlasSource
		for i: int in int(spec["variants"]):
			var at := Vector2i(i, int(spec["row"]))
			if not atlas.has_tile(at):
				atlas.create_tile(at)
	tile_set = tiles
	for i: int in areas.size():
		_lay(areas[i], StringName(materials[i]), sources)


func _lay(area: Rect2i, material_id: StringName, sources: Dictionary) -> void:
	var spec: Dictionary = ArtCatalog.tiles.get(material_id, {}) as Dictionary
	if spec.is_empty() or not sources.has(spec["atlas"]):
		return
	var source: int = sources[spec["atlas"]]
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			set_cell(cell, source, Vector2i(variant_at(cell, int(spec["variants"])),
				int(spec["row"])))


## Which of [param count] variants lies at [param cell]: scattered, but always
## the same.
static func variant_at(cell: Vector2i, count: int) -> int:
	var h: int = (cell.x * 374761393 + cell.y * 668265263) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	return (h ^ (h >> 16)) % maxi(count, 1)
