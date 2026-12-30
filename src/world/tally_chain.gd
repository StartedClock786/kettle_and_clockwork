class_name TallyChain
extends Node2D
## The Great Tally's two chains, down beside the Grand Stair through every tier
## (area doc section 1) to the foot of the cliff on the Wharf. They lie on the
## ground: no collision, and everyone walks over them. Without the picture they are
## the plain lines of the greybox. The node stands on the brink, so that it sorts over
## the cliff.

const PICTURE: String = "res://assets/tiles/tally_chain.png"
## Picture px to a world px.
const DETAIL: float = 2.0
const LINE_COLOR := Color(0.5, 0.45, 0.35, 0.9)
const LINE_WIDTH: float = 6.0

## The chains' x, their upper and their lower end.
@export var chains: PackedFloat32Array = PackedFloat32Array()
@export var from_y: float = 0.0
@export var to_y: float = 0.0
## The same for the plain lines.
@export var line_chains: PackedFloat32Array = PackedFloat32Array()
@export var line_to_y: float = 0.0

var _seen: int = -1
var _picture: Texture2D


func _ready() -> void:
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		queue_redraw()


## True while the picture replaces the plain lines.
static func is_painted() -> bool:
	return not ArtCatalog.placeholders and not ArtCatalog.tiles.is_empty() \
		and ResourceLoader.exists(PICTURE, "Texture2D")


func _draw() -> void:
	if not is_painted():
		for x: float in line_chains:
			draw_line(Vector2(x, from_y - position.y), Vector2(x, line_to_y - position.y), LINE_COLOR, LINE_WIDTH)
		return
	if _picture == null:
		_picture = load(PICTURE) as Texture2D
	var wide: float = _picture.get_width() / DETAIL
	for x: float in chains:
		draw_texture_rect_region(_picture, Rect2(x - wide / 2.0, from_y - position.y, wide, to_y - from_y),
			Rect2(0, 0, _picture.get_width(), (to_y - from_y) * DETAIL))
