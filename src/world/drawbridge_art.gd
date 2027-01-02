class_name DrawbridgeArt
extends Node2D
## The Citadel drawbridge's pictures (Slice 5 plan section 4.6), made by its
## [Drawbridge], which holds the state; this only shows it. No collision.
##
## The bridge is two halves, one hinged at each bank (user, 30 Dec 2026), so the
## raised one is seen from the Wharf. Coming down they meet in the middle. The
## floor and its front side are made of blocks (quay_art.py), one picture each for
## the whole bridge. A tower stands at each corner, on a stone pier in the water
## beside the way, where it is solid already. All four are level with their edge of
## the floor, so the four chains hang alike.

const POST: StringName = &"drawbridge_post"
const NOTICE: StringName = &"drawbridge_notice"
const TILES: String = "res://assets/tiles/%s.png"
## Picture px to a world px.
const DETAIL: float = 2.0
## How steep a raised half stands (90 would show nothing of its floor), and how
## much of its height one sees from up here.
const RAISED: float = deg_to_rad(70.0)
const TALL: float = 0.5
## A tower, from its corner of the way: into the river, and up or down it.
const POST_IN: float = 52.0
const POST_NORTH: float = -9.0
const POST_SOUTH: float = 17.0
## The upper edge of its pier, over its ground line.
const PIER_UP: float = 15.0
## Where its wheel lets go of the chain, over its ground line.
const PULLEY := Vector2(17, -94)
## Where the chains are fastened: this far out on a half (the ring painted on the
## front side), and under the front edge, or on the floor at the back one.
const CHAIN_OUT: float = 224.0
const RING_FRONT: float = 20.0
const RING_BACK: float = 8.0
const NOTICE_AT := Vector2(-52, -10)
## The middle of the notice's paper, over its ground line.
const PAPER: float = 62.0
## The stone end of the way lies this wide before the hinge, and the mud on it.
const LANDING_WIDE: float = 79.0
const MUD_AT := Vector2(-104, -62)
## The shadow on the water under the front side: how far down, and how soft.
const SHADE_LONG: float = 30.0
const SHADE := Color(0.02, 0.05, 0.06, 0.55)
const PARTS: Array[String] = ["drawbridge_deck", "drawbridge_front", "drawbridge_pier", "drawbridge_landing",
	"drawbridge_mud", "drawbridge_ring", "iron_chain"]

var bridge: Drawbridge
var deck: Node2D
## One for each of [member posts], in the same order. A hero walks between the back
## ones and the front ones; those go see-through like the towers.
var chains: Array[Node2D] = []
var notice: ArtProp
var posts: Array[ArtProp] = []
## The two halves, the near (west) bank's first.
var leaves: Array[Node2D] = []
## The front towers' piers, which hide the hinges.
var piers: Node2D

var _seen: int = -1
var _drawn: float = -1.0
var _pictures: Dictionary[String, Texture2D] = {}


func _ready() -> void:
	name = "Art"
	# Heroes are sorted between its parts, not before or behind the whole bridge.
	bridge.y_sort_enabled = true
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var half: Vector2 = bridge.size / 2.0
	deck = _layer("Deck", -1, _draw_deck)
	for side: float in [-1.0, 1.0]:
		for front: bool in [false, true]:
			var post: ArtProp = _prop(POST, Vector2(side * (half.x - POST_IN), _post_y(front)))
			post.picture.flip_h = side < 0.0
			posts.append(post)
		var leaf: Node2D = _layer("LeafWest" if side < 0.0 else "LeafEast", 0, func() -> void: pass)
		leaf.draw.connect(_draw_leaf.bind(leaf, side))
		leaf.position = Vector2(side * half.x, 1)
		# Standing up its boards are drawn very narrow.
		leaf.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		leaves.append(leaf)
	piers = _layer("Piers", 0, func() -> void: _draw_piers(piers, true))
	piers.position.y = _post_y(true) - 1.0
	notice = _prop(NOTICE, Vector2(-half.x, -half.y) + NOTICE_AT)
	var writing := Node2D.new()
	writing.name = "Writing"
	writing.draw.connect(_draw_writing.bind(writing))
	notice.add_child(writing)
	for post: ArtProp in posts:
		var hung: Node2D = _layer("Chain%d" % chains.size(), 0, func() -> void: pass)
		hung.draw.connect(_draw_chain_of.bind(post, hung))
		hung.position = post.position + Vector2(0, 1)
		chains.append(hung)
	refresh()


func _process(_delta: float) -> void:
	refresh()
	for i: int in chains.size():
		chains[i].modulate.a = Tuning.art.behind_alpha if _chain_hides_a_hero(posts[i]) else 1.0


static func available() -> bool:
	if not ArtCatalog.shown(POST) or ArtCatalog.tiles.is_empty():
		return false
	return PARTS.all(func(part: String) -> bool:
		return ResourceLoader.exists(TILES % part, "Texture2D"))


## Shows the bridge as it is now (every frame; tests call it).
func refresh() -> void:
	var down: float = bridge.progress()
	if _seen == ArtCatalog.revision and _drawn == down:
		return
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		visible = available()
		bridge.queue_redraw()
	_drawn = down
	for leaf: Node2D in leaves:
		# Lying it is ground to walk on, standing it can hide someone.
		leaf.z_index = -1 if down >= 1.0 else 0
		leaf.queue_redraw()
	piers.queue_redraw()
	deck.queue_redraw()
	for hung: Node2D in chains:
		hung.queue_redraw()
	notice.get_node(^"Writing").queue_redraw()


## How far a half reaches over the water, in world px.
func reach() -> float:
	return bridge.size.x / 2.0 * sin(bridge.progress() * PI / 2.0)


func _post_y(front: bool) -> float:
	return bridge.size.y / 2.0 + POST_SOUTH if front else -bridge.size.y / 2.0 + POST_NORTH


func _layer(p_name: String, z: int, draws: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = p_name
	node.z_index = z
	node.draw.connect(draws)
	add_child(node)
	return node


func _prop(id: StringName, at: Vector2) -> ArtProp:
	var prop := ArtProp.new()
	prop.art_id = id
	prop.draws_block = false
	prop.fades = true
	prop.position = at
	add_child(prop)
	return prop


func _tile(part: String) -> Texture2D:
	if not _pictures.has(part):
		_pictures[part] = load(TILES % part) as Texture2D
	return _pictures[part]


## A spot on a half in this node: [param out] from its hinge along it, and
## [param y] across, as when it lies.
func leaf_point(side: float, out: float, y: float) -> Vector2:
	return Vector2(side * bridge.size.x / 2.0, y) + _along(side) * -side * out


## Where one world px toward the east leads on the half at [param side].
func _along(side: float) -> Vector2:
	var steep: float = steepness()
	return Vector2(cos(steep), side * sin(steep) * TALL)


## The angle the halves stand at now.
func steepness() -> float:
	return RAISED * (1.0 - bridge.progress())


func _draw_deck() -> void:
	if not visible:
		return
	var half: Vector2 = bridge.size / 2.0
	for side: float in [-1.0, 1.0]:
		_lay(deck, "drawbridge_mud", Vector2(side * half.x, 0), MUD_AT, side > 0.0)
		_lay(deck, "drawbridge_landing", Vector2(side * half.x, 0), Vector2(-LANDING_WIDE, -half.y), side > 0.0)
	_draw_piers(deck, false)
	var down: float = bridge.progress()
	var shade := Color(SHADE, SHADE.a * down * down)
	var clear := Color(SHADE, 0.0)
	var top: float = half.y + _tile("drawbridge_front").get_height() / DETAIL - 14.0
	for side: float in [-1.0, 1.0]:
		var to: float = side * (half.x - reach())
		if reach() >= 1.0:
			deck.draw_polygon([Vector2(side * half.x, top), Vector2(to, top), Vector2(to, top + SHADE_LONG),
				Vector2(side * half.x, top + SHADE_LONG)], [shade, shade, clear, clear])


## One half: its front side turns with it, its floor gets narrower as it stands up.
func _draw_leaf(leaf: Node2D, side: float) -> void:
	if not visible:
		return
	var half: Vector2 = bridge.size / 2.0
	var floor_tile: Texture2D = _tile("drawbridge_deck")
	var front: Texture2D = _tile("drawbridge_front")
	var from: float = 0.0 if side < 0.0 else half.x * DETAIL
	var x: float = 0.0 if side < 0.0 else -half.x
	var along: Vector2 = _along(side)
	var steep: float = steepness()
	var light := Color.WHITE.darkened(0.25 * (1.0 - bridge.progress()))
	leaf.draw_set_transform_matrix(Transform2D(along, Vector2(-side * sin(steep), cos(steep)),
		Vector2(0, half.y - 3.0) - Vector2(0, leaf.position.y)))
	leaf.draw_texture_rect_region(front, Rect2(x, 0, half.x, front.get_height() / DETAIL),
		Rect2(from, 0, half.x * DETAIL, front.get_height()))
	leaf.draw_set_transform_matrix(Transform2D(along, Vector2.DOWN, Vector2(0, -leaf.position.y)))
	leaf.draw_texture_rect_region(floor_tile, Rect2(x, -half.y - 1.0, half.x, floor_tile.get_height() / DETAIL),
		Rect2(from, 0, half.x * DETAIL, floor_tile.get_height()), light)
	var ring: Texture2D = _tile("drawbridge_ring")
	var wide: Vector2 = ring.get_size() / DETAIL
	leaf.draw_texture_rect(ring, Rect2(Vector2(-side * CHAIN_OUT - wide.x / 2.0, -half.y + RING_BACK - 6.0), wide),
		false, light)
	leaf.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_piers(on: Node2D, front: bool) -> void:
	if not visible:
		return
	var wide: float = _tile("drawbridge_pier").get_width() / DETAIL
	for side: float in [-1.0, 1.0]:
		_lay(on, "drawbridge_pier", Vector2(side * (bridge.size.x / 2.0 - POST_IN), _post_y(front) - PIER_UP),
			Vector2(-wide / 2.0, 0), side > 0.0)


## A flat part with its corner at [param off] from [param at]; mirrored about
## [param at] on the far bank.
func _lay(on: Node2D, part: String, at: Vector2, off: Vector2, mirrored: bool) -> void:
	on.draw_set_transform(at - on.position, 0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
	on.draw_texture_rect(_tile(part), Rect2(off, _tile(part).get_size() / DETAIL), false)
	on.draw_set_transform(Vector2.ZERO)


## Where the chain of [param post] ends: at the ring on its half.
func _ring_of(post: ArtProp) -> Vector2:
	var side: float = signf(post.position.x)
	if post.position.y < 0.0:
		return leaf_point(side, CHAIN_OUT, -bridge.size.y / 2.0 + RING_BACK)
	return leaf_point(side, CHAIN_OUT, bridge.size.y / 2.0) \
		+ Vector2(-side * sin(steepness()), cos(steepness())) * RING_FRONT


## Where the chain of [param post] begins: at its wheel.
func _wheel_of(post: ArtProp) -> Vector2:
	return post.position + Vector2(-signf(post.position.x) * PULLEY.x, PULLEY.y)


func _draw_chain_of(post: ArtProp, on: Node2D) -> void:
	if visible:
		_draw_chain(on, _wheel_of(post) - on.position, _ring_of(post) - on.position)


## True while a hero stands behind the chain of [param post].
func _chain_hides_a_hero(post: ArtProp) -> bool:
	var from: Vector2 = to_global(_wheel_of(post))
	var to: Vector2 = to_global(_ring_of(post))
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p == null or not p.visible or p.global_position.y >= to_global(post.position).y:
			continue
		var hero := Rect2(p.global_position + Vector2(-ArtProp.HERO_HALF_WIDTH, -ArtProp.HERO_HEIGHT),
			Vector2(ArtProp.HERO_HALF_WIDTH * 2.0, ArtProp.HERO_HEIGHT))
		for i: int in 9:
			if hero.has_point(from.lerp(to, i / 8.0)):
				return true
	return false


func _draw_chain(on: Node2D, from: Vector2, to: Vector2) -> void:
	var chain: Texture2D = _tile("iron_chain")
	var wide: float = chain.get_width() / DETAIL
	var long: float = from.distance_to(to)
	on.draw_set_transform(from, (to - from).angle() - PI / 2.0)
	on.draw_texture_rect_region(chain, Rect2(-wide / 2.0, 0, wide, long),
		Rect2(0, 0, chain.get_width(), long * DETAIL))
	on.draw_set_transform(Vector2.ZERO)


func _draw_writing(on: Node2D) -> void:
	if not notice.picture.is_shown():
		return
	var font: Font = ThemeDB.fallback_font
	on.draw_string(font, Vector2(-30, -PAPER - 6.0), Drawbridge.NOTICE_TEXT, HORIZONTAL_ALIGNMENT_CENTER,
		60, 8, Color(0.2, 0.15, 0.1))
	if bridge.notice_void():
		on.draw_string(font, Vector2(-30, -PAPER + 10.0), Drawbridge.VOID_TEXT, HORIZONTAL_ALIGNMENT_CENTER,
			60, 18, WorldStamp.COLOR_RED)
