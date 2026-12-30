class_name DrawbridgeArt
extends Node2D
## The Citadel drawbridge's pictures (Slice 5 plan section 4.6), made by its
## [Drawbridge], which holds the state; this only shows it. No collision.
##
## The bridge is two halves, one hinged at each bank (user, 30 Dec 2026), so the
## raised one is seen from the Wharf. Coming down they meet in the middle. Deck:
## the quay's planks laid across, with a beam along both edges. The gate posts
## stand in the water beside the way, where it is solid already.

const LEAF: StringName = &"drawbridge_leaf"
const POST: StringName = &"drawbridge_post"
const NOTICE: StringName = &"drawbridge_notice"
const TILES: String = "res://assets/tiles/%s.png"
## Picture px to a world px.
const DETAIL: float = 2.0
## From a bank to where a raised half stands, and the ground lines of the two
## panels that are its width.
const HINGE: float = 26.0
const PANELS: Array[float] = [4.0, 58.0]
## A gate post, from its corner of the way: into the river, and up or down it.
const POST_IN: float = 44.0
const POST_NORTH: float = -6.0
const POST_SOUTH: float = 104.0
## Where a post holds its chain, over its ground line.
const PULLEY := Vector2(14, -108)
## The top of a raised panel over its ground line.
const LEAF_HEIGHT: float = 158.0
## On the lowered deck the chains are fastened this share of a half out.
const CHAIN_OUT: float = 0.62
const NOTICE_AT := Vector2(-52, -10)
## The middle of the notice's paper, over its ground line.
const PAPER: float = 62.0
const BEAM_HIGH: float = 21.0
const EDGE_HIGH: float = 9.0
const DECK_LIGHT := Color(1.22, 1.16, 1.08)
const SHADE := Color(0.02, 0.05, 0.06, 0.4)

var bridge: Drawbridge
var deck: Node2D
var chains: Node2D
var notice: ArtProp
var posts: Array[ArtProp] = []
## The raised halves' panels, the near bank's first.
var leaves: Array[ArtProp] = []

var _seen: int = -1
var _drawn: float = -1.0
var _pictures: Dictionary[String, Texture2D] = {}


func _ready() -> void:
	name = "Art"
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var half: Vector2 = bridge.size / 2.0
	deck = _layer("Deck", -1, _draw_deck)
	for side: float in [-1.0, 1.0]:
		for y: float in [-half.y + POST_NORTH, half.y + POST_SOUTH]:
			var post: ArtProp = _prop(POST, Vector2(side * (half.x - POST_IN), y))
			post.picture.flip_h = side < 0.0
			posts.append(post)
		for y: float in PANELS:
			var leaf: ArtProp = _prop(LEAF, Vector2(side * (half.x - HINGE), y))
			leaf.picture.flip_h = side > 0.0
			leaves.append(leaf)
	notice = _prop(NOTICE, Vector2(-half.x, -half.y) + NOTICE_AT)
	var writing := Node2D.new()
	writing.name = "Writing"
	writing.draw.connect(_draw_writing.bind(writing))
	notice.add_child(writing)
	chains = _layer("Chains", 1, _draw_chains)
	refresh()


func _process(_delta: float) -> void:
	refresh()


static func available() -> bool:
	if not ArtCatalog.shown(LEAF) or not ArtCatalog.shown(POST) or ArtCatalog.tiles.is_empty():
		return false
	return ["drawbridge_deck", "drawbridge_beam", "iron_chain"].all(func(part: String) -> bool:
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
	for leaf: ArtProp in leaves:
		leaf.visible = down < 1.0
		leaf.scale.y = maxf(standing(), 0.02)
	deck.queue_redraw()
	chains.queue_redraw()
	notice.get_node(^"Writing").queue_redraw()


## How much of a half still stands up, 1 raised to 0 down.
func standing() -> float:
	return cos(bridge.progress() * PI / 2.0)


## How far a half reaches over the water, in world px.
func reach() -> float:
	return bridge.size.x / 2.0 * sin(bridge.progress() * PI / 2.0)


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


func _draw_deck() -> void:
	var far: float = reach()
	if not visible or far < 1.0:
		return
	var half: Vector2 = bridge.size / 2.0
	for x: float in [-half.x, half.x - far]:
		var area := Rect2(x, -half.y, far, bridge.size.y)
		deck.draw_rect(Rect2(x, half.y, far, BEAM_HIGH + 12.0), SHADE)
		# The same boards whatever length of it is down.
		deck.draw_texture_rect_region(_tile("drawbridge_deck"), area,
			Rect2(area.position * DETAIL, area.size * DETAIL), DECK_LIGHT)
		var beam: Texture2D = _tile("drawbridge_beam")
		for edge: Rect2 in [Rect2(x, -half.y - EDGE_HIGH, far, EDGE_HIGH), Rect2(x, half.y - 3.0, far, BEAM_HIGH)]:
			deck.draw_texture_rect_region(beam, edge, Rect2(x * DETAIL, 0, far * DETAIL, beam.get_height()))
	if bridge.is_lowered():
		deck.draw_line(Vector2(0, -half.y), Vector2(0, half.y + BEAM_HIGH - 4.0), Color(0.05, 0.03, 0.03, 0.8), 2.0)


## From each post to the end of its half, once it comes down. Raised, the painted
## panels hold chains of their own.
func _draw_chains() -> void:
	if not visible or bridge.progress() <= 0.0:
		return
	var half: Vector2 = bridge.size / 2.0
	var up: float = standing()
	for post: ArtProp in posts:
		var side: float = signf(post.position.x)
		var north: bool = post.position.y < 0.0
		var from: Vector2 = post.position + Vector2(-side * PULLEY.x, PULLEY.y)
		var y: float = -half.y + 4.0 if north else half.y - 4.0
		var raised := Vector2(side * (half.x - HINGE - 8.0), (PANELS[0] if north else PANELS[1]) - LEAF_HEIGHT * up)
		var lying := Vector2(side * (half.x - reach() * CHAIN_OUT), y)
		_draw_chain(from, lying.lerp(raised, up))


func _draw_chain(from: Vector2, to: Vector2) -> void:
	var chain: Texture2D = _tile("iron_chain")
	var wide: float = chain.get_width() / DETAIL
	var long: float = from.distance_to(to)
	chains.draw_set_transform(from, (to - from).angle() - PI / 2.0)
	chains.draw_texture_rect_region(chain, Rect2(-wide / 2.0, 0, wide, long),
		Rect2(0, 0, chain.get_width(), long * DETAIL))
	chains.draw_set_transform(Vector2.ZERO)


func _draw_writing(on: Node2D) -> void:
	if not notice.picture.is_shown():
		return
	var font: Font = ThemeDB.fallback_font
	on.draw_string(font, Vector2(-30, -PAPER - 6.0), Drawbridge.NOTICE_TEXT, HORIZONTAL_ALIGNMENT_CENTER,
		60, 8, Color(0.2, 0.15, 0.1))
	if bridge.notice_void():
		on.draw_string(font, Vector2(-30, -PAPER + 10.0), Drawbridge.VOID_TEXT, HORIZONTAL_ALIGNMENT_CENTER,
			60, 18, WorldStamp.COLOR_RED)
