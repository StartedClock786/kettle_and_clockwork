class_name BridgeSide
extends Node2D
## One side of the Stair Bridge: a timber beam along the deck's edge and an
## iron chain hung from post to post. The posts are [ArtProp]s of their own; this
## makes the whole side solid, posts and chain, with or without art.
##
## It is a low rail ([constant CollisionLayers.LOW_RAIL]): it stops everyone on
## foot, but bullets and Flyers pass over it.
##
## This node stands on the first post's ground line and the side runs down the
## screen from there. The links are nodes of their own, so a figure beside the
## bridge sorts between them.

const CHAIN: StringName = &"bridge_chain"
const BEAM: StringName = &"bridge_beam"
## Where the chain hangs on a post, over the ground.
const HANGS_AT: float = 38.0
## How far the middle of a chain hangs lower, and further out over the water.
const SAG: float = 16.0
const BOW: float = 13.0
## The chain starts on the post's outer face.
const HOOK: float = 5.0
## From one link to the next.
const LINK_STEP: float = 8.5
const HALF_WIDTH: float = 8.0
## Solid ground behind the first post's line and before the last one's.
const BEHIND: float = 14.0
const BEFORE: float = 2.0
const SHADE: Color = Color(0.0, 0.0, 0.0, 0.28)

## The posts' ground lines, from this node, in order (the first is 0).
@export var posts: PackedFloat32Array = PackedFloat32Array([0.0, 126.0])
## Which way the water is: -1 west, 1 east.
@export var outward: float = -1.0

var body: StaticBody2D
var links: Array[Node2D] = []

var _beam: Node2D
var _seen: int = -1


func _ready() -> void:
	y_sort_enabled = true
	_make_solid()
	_beam = Node2D.new()
	_beam.name = "Beam"
	_beam.z_index = -1  # on the ground, under everyone's feet
	_beam.draw.connect(_draw_beam)
	add_child(_beam)
	for i: int in posts.size() - 1:
		_hang(posts[i], posts[i + 1])


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		_beam.queue_redraw()
		for link: Node2D in links:
			link.queue_redraw()


## The solid ground, from this node.
func footprint() -> Rect2:
	return Rect2(-HALF_WIDTH, -BEHIND, HALF_WIDTH * 2.0,
		posts[posts.size() - 1] + BEHIND + BEFORE)


## Where the chain between two posts is at [param t] (0 to 1): x and y on the
## ground, z over it.
func chain_at(from: float, to: float, t: float) -> Vector3:
	var slack: float = 4.0 * t * (1.0 - t)
	return Vector3(outward * (HOOK + BOW * slack), lerpf(from, to, t), HANGS_AT - SAG * slack)


func _hang(from: float, to: float) -> void:
	var gone: float = LINK_STEP * 0.5
	var last: Vector2 = _seen_at(chain_at(from, to, 0.0))
	var n: int = 0
	for i: int in range(1, 129):
		var on_ground: Vector3 = chain_at(from, to, i / 128.0)
		var now: Vector2 = _seen_at(on_ground)
		gone += last.distance_to(now)
		if gone >= LINK_STEP:
			gone -= LINK_STEP
			_add_link(on_ground, last.angle_to_point(now) - PI / 2.0, n % 2)
			n += 1
		last = now


static func _seen_at(at: Vector3) -> Vector2:
	return Vector2(at.x, at.y - at.z)


func _add_link(at: Vector3, turn: float, frame: int) -> void:
	var link := Node2D.new()
	link.position = Vector2(at.x, at.y)
	link.draw.connect(func() -> void:
		link.draw_set_transform(Vector2(0.0, -at.z), turn)
		if ArtCatalog.shown(CHAIN):
			_draw_picture(link, CHAIN, frame)
		else:
			link.draw_line(Vector2(0, -LINK_STEP / 2.0), Vector2(0, LINK_STEP / 2.0),
				ArtProp.BLOCK_EDGE, 3.0))
	add_child(link)
	links.append(link)


## [param id]'s frame, its middle on [param on]'s origin.
static func _draw_picture(on: Node2D, id: StringName, frame: int) -> void:
	var frames: SpriteFrames = ArtCatalog.frames_for(id)
	var picture: Texture2D = frames.get_frame_texture(&"idle", frame)
	var size: Vector2 = picture.get_size() * ArtCatalog.draw_scale(id)
	on.draw_texture_rect(picture, Rect2(-size / 2.0, size), false)


func _draw_beam() -> void:
	var area: Rect2 = footprint()
	if not ArtCatalog.shown(BEAM):
		_beam.draw_rect(area, ArtProp.BLOCK_COLOR)
		return
	_beam.draw_set_transform(Vector2(0.0, posts[posts.size() - 1] / 2.0 - 7.0))
	_draw_picture(_beam, BEAM, 0)
	_beam.draw_set_transform(Vector2.ZERO)
	# The deck lies a little lower than the beam: its shade, on the inner side.
	_beam.draw_rect(Rect2(-outward * (HALF_WIDTH + 1.5) - 2.0, -4.0, 4.0,
		posts[posts.size() - 1] + 2.0), SHADE)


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
