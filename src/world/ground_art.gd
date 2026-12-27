class_name GroundArt
extends TileMapLayer
## The painted ground of a district (Slice 5 plan section 3 item 7), lying over
## the region's [code]Ground[/code]. It has no collision: what is floor and
## what is wall is decided by Ground alone.
##
## It is a list of areas in tiles, each of one material; a later area covers an
## earlier one. A material without tiles in [ArtCatalog] is left out, so the
## greybox shows through. One painted picture covers several cells; which
## variant lies where depends only on the place, so the ground is the same every
## time. Water glints by a shader; its pictures stand still.


@export var areas: Array[Rect2i] = []
## The material of each area (same length).
@export var materials: PackedStringArray = PackedStringArray()

const WATER_SHADER: Shader = preload("res://src/world/water.gdshader")

var _seen: int = 0
var _water_material: ShaderMaterial = null


func _ready() -> void:
	collision_enabled = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	scale = Vector2.ONE * (float(Region.TILE) / ArtCatalog.CELL_PX)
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
	var cell_px: Vector2i = Vector2i.ONE * ArtCatalog.CELL_PX
	tiles.tile_size = cell_px
	# Atlas path -> source id.
	var sources: Dictionary = {}
	for material_id: StringName in ArtCatalog.tiles:
		var spec: Dictionary = ArtCatalog.tiles[material_id]
		var path: String = spec["atlas"]
		if not sources.has(path):
			if not spec.has("texture") and not ResourceLoader.exists(path, "Texture2D"):
				continue
			var source := TileSetAtlasSource.new()
			source.texture = spec.get("texture", null) as Texture2D
			if source.texture == null:
				source.texture = load(path) as Texture2D
			source.texture_region_size = cell_px
			sources[path] = tiles.add_source(source)
		var atlas: TileSetAtlasSource = tiles.get_source(sources[path]) as TileSetAtlasSource
		var size: Vector2i = ArtCatalog.tile_size(spec)
		for y: int in size.y:
			for x: int in int(spec["variants"]) * size.x:
				var at := Vector2i(x, int(spec["row"]) + y)
				if not atlas.has_tile(at):
					atlas.create_tile(at)
					if spec.get("water", false):
						atlas.get_tile_data(at, 0).material = _water()
	tile_set = tiles
	for i: int in areas.size():
		_lay(areas[i], StringName(materials[i]), sources)


func _lay(area: Rect2i, material_id: StringName, sources: Dictionary) -> void:
	var spec: Dictionary = ArtCatalog.tiles.get(material_id, {}) as Dictionary
	if spec.is_empty() or not sources.has(spec["atlas"]):
		return
	var source: int = sources[spec["atlas"]]
	var size: Vector2i = ArtCatalog.tile_size(spec)
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			var inside := Vector2i(posmod(x, size.x), posmod(y, size.y))
			var variant: int = variant_at((cell - inside) / size, int(spec["variants"]))
			set_cell(cell, source, Vector2i(variant * size.x, int(spec["row"])) + inside)


## One material for all water, so it is drawn together.
func _water() -> ShaderMaterial:
	if _water_material == null:
		_water_material = ShaderMaterial.new()
		_water_material.shader = WATER_SHADER
	return _water_material


## Which of [param count] variants lies at [param cell]: scattered, but always
## the same.
static func variant_at(cell: Vector2i, count: int) -> int:
	var h: int = (cell.x * 374761393 + cell.y * 668265263) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	return (h ^ (h >> 16)) % maxi(count, 1)
