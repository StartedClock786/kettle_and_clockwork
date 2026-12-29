class_name WallFall
extends Node2D
## A canal's little waterfall where it drops over a retaining wall (Slice 5 plan
## 4.6). This node is at its foot. Looks only: no collision. Without its picture,
## or with the F1 Placeholders switch on, it is the greybox strip of water.

const PICTURE: String = "res://assets/tiles/falls_small.png"
const GROUND: String = "res://assets/tiles/falls_small_ground.png"
const SHADER: Shader = preload("res://src/world/trickle.gdshader")
const WATER := Color(0.45, 0.65, 0.9, 0.8)
## The placeholder, in world px.
const STRIP := Rect2(-11, -90, 22, 90)
const DETAIL: float = 2.0

var _picture: Texture2D
var _ground: Sprite2D
var _seen: int = -1


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_refresh()


func _ready() -> void:
	_ground = Sprite2D.new()
	_ground.name = "Ground"
	_ground.z_index = -1
	_ground.scale = Vector2.ONE / DETAIL
	if ResourceLoader.exists(GROUND, "Texture2D"):
		_ground.texture = load(GROUND) as Texture2D
	add_child(_ground)
	_refresh()


func is_painted() -> bool:
	return _picture != null


func _refresh() -> void:
	_seen = ArtCatalog.revision
	_picture = null
	if not ArtCatalog.placeholders and not ArtCatalog.tiles.is_empty() \
			and ResourceLoader.exists(PICTURE, "Texture2D"):
		_picture = load(PICTURE) as Texture2D
	_ground.visible = _picture != null
	material = null
	if _picture != null:
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter(&"size", _picture.get_size() / DETAIL)
		mat.set_shader_parameter(&"splash", 8.0)
		material = mat
	queue_redraw()


func _draw() -> void:
	if _picture == null:
		draw_rect(STRIP, WATER)
		return
	var size: Vector2 = _picture.get_size() / DETAIL
	draw_texture_rect(_picture, Rect2(Vector2(-size.x / 2.0, -size.y), size), false)
