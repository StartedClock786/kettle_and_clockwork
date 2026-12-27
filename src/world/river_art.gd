class_name RiverArt
extends Node2D
## The Wharf's rivers, drawn in one piece by [code]river.gdshader[/code] over
## the painted ground (Slice 5 chunk 4), with driftwood, lilies and weed
## floating on them. Looks only: no collision, no say in what is floor.
## Without its pictures, or with the F1 Placeholders switch on, it is hidden
## and the greybox water shows.

const SHADER: Shader = preload("res://src/world/river.gdshader")
const BED: String = "res://assets/tiles/river_bed.png"
const DEEP: String = "res://assets/tiles/river_deep.png"
const BANK: String = "res://assets/tiles/river_bank.png"
const THINGS: String = "res://assets/tiles/river_things.png"
## One floating thing on the sheet, in picture px (2 to a world px).
const THING_PX: Vector2 = Vector2(192, 112)
const BOB: float = 1.5

## The parts of the world it may draw on, in px. They must not overlap.
@export var areas: Array[Rect2] = []
## Where things float, and which one (same length).
@export var thing_places: PackedVector2Array = PackedVector2Array()
@export var thing_kinds: PackedInt32Array = PackedInt32Array()

var _seen: int = -1
var _things: Node2D
var _sheet: Texture2D


## True when the painted rivers replace the greybox water.
static func painted() -> bool:
	return not ArtCatalog.placeholders and not ArtCatalog.tiles.is_empty() \
		and ResourceLoader.exists(BED, "Texture2D") and ResourceLoader.exists(DEEP, "Texture2D") \
		and ResourceLoader.exists(BANK, "Texture2D")


func _ready() -> void:
	z_index = -1
	_things = Node2D.new()
	_things.name = "Things"
	_things.draw.connect(_draw_things)
	add_child(_things)
	_refresh()


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_refresh()
	if visible and _sheet != null:
		_things.position.y = BOB * sin(Time.get_ticks_msec() / 900.0)


func _refresh() -> void:
	_seen = ArtCatalog.revision
	visible = painted()
	if not visible:
		return
	if material == null:
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter(&"bed", load(BED))
		mat.set_shader_parameter(&"deep", load(DEEP))
		mat.set_shader_parameter(&"bank", load(BANK))
		material = mat
		if ResourceLoader.exists(THINGS, "Texture2D"):
			_sheet = load(THINGS) as Texture2D
	queue_redraw()
	_things.queue_redraw()


func _draw() -> void:
	for area: Rect2 in areas:
		draw_rect(area, Color.WHITE)


func _draw_things() -> void:
	if _sheet == null:
		return
	for i: int in mini(thing_places.size(), thing_kinds.size()):
		_things.draw_texture_rect_region(_sheet,
			Rect2(thing_places[i] - THING_PX / 4.0, THING_PX / 2.0),
			Rect2(Vector2(THING_PX.x * thing_kinds[i], 0), THING_PX), Color(0.86, 0.9, 0.9))
