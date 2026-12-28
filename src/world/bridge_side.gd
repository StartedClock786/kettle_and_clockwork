class_name BridgeSide
extends Node2D
## One side of the Stair Bridge: a heavy timber railing from post to post. The
## posts are [ArtProp]s of their own; this makes the whole side solid, posts and
## railing, with or without art, and a little wider than the picture, so nobody
## seems to stand in the wood.
##
## It is a low rail ([constant CollisionLayers.LOW_RAIL]): it stops everyone on
## foot, but bullets and Flyers pass over it.
##
## This node stands on the first post's ground line and the side runs down the
## screen from there. The railing is drawn in short pieces, each a node of its
## own, so a figure beside the bridge sorts between them.

const RAIL: StringName = &"bridge_rail"
## The railing's top, over the ground.
const HEIGHT: float = 26.0
const PIECE: float = 9.0
## The picture ends behind the last post, this far before its line.
const TUCKED: float = 17.0
const HALF_WIDTH: float = 19.0
## Solid ground behind the first post's line and before the last one's.
const BEHIND: float = 20.0
const BEFORE: float = 4.0
const SHADE: Color = Color(0.0, 0.0, 0.0, 0.16)

## From the first post's ground line to the last one's.
@export var length: float = 126.0
## Which way the water is: -1 west, 1 east.
@export var outward: float = -1.0

var body: StaticBody2D
var pieces: Array[Node2D] = []

var _shade: Node2D
var _seen: int = -1


func _ready() -> void:
	y_sort_enabled = true
	_make_solid()
	_shade = Node2D.new()
	_shade.name = "Shade"
	_shade.z_index = -1  # on the ground, under everyone's feet
	_shade.draw.connect(_draw_shade)
	add_child(_shade)
	for i: int in ceili((length - TUCKED) / PIECE):
		_add_piece(i * PIECE, minf((i + 1) * PIECE, length - TUCKED))


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		_shade.queue_redraw()
		for piece: Node2D in pieces:
			piece.queue_redraw()


## The solid ground, from this node.
func footprint() -> Rect2:
	return Rect2(-HALF_WIDTH, -BEHIND, HALF_WIDTH * 2.0, length + BEHIND + BEFORE)


## The stretch of railing over the ground from [param from] to [param to].
func _add_piece(from: float, to: float) -> void:
	var piece := Node2D.new()
	piece.position = Vector2(0.0, to)
	piece.draw.connect(func() -> void:
		if not ArtCatalog.shown(RAIL):
			return
		var picture: Texture2D = ArtCatalog.frames_for(RAIL).get_frame_texture(&"idle", 0)
		var zoom: float = ArtCatalog.draw_scale(RAIL)
		var wide: float = picture.get_width() * zoom
		piece.draw_texture_rect_region(picture,
			Rect2(-wide / 2.0, from - to - HEIGHT, wide, to - from),
			Rect2(0.0, from / zoom, picture.get_width(), (to - from) / zoom)))
	add_child(piece)
	pieces.append(piece)


func _draw_shade() -> void:
	if not ArtCatalog.shown(RAIL):
		_shade.draw_rect(footprint(), ArtProp.BLOCK_COLOR)
		_shade.draw_rect(footprint(), ArtProp.BLOCK_EDGE, false, 2.0)
		return
	# On the deck, softer further out.
	for wide: float in [14.0, 19.0, 24.0]:
		_shade.draw_rect(Rect2(minf(0.0, -outward * wide), -4.0, wide, length + 2.0), SHADE)


func _make_solid() -> void:
	var area: Rect2 = footprint()
	body = StaticBody2D.new()
	body.name = "Footprint"
	body.collision_layer = CollisionLayers.LOW_RAIL
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = area.size
	shape.shape = rect
	shape.position = area.get_center()
	body.add_child(shape)
	add_child(body)
