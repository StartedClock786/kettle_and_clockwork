class_name CliffFace
extends Node2D
## The cliff that is the edge of the upper city (user, 29 Dec 2026): stretches of
## painted rock side by side, and the stairs of the gates in it. Looks only: what
## is solid is decided by the region's Ground (make_citadel.py, raise_cliff). It
## lies under everyone, because nobody can stand behind it: the brink is where the
## upper district's floor ends. The gates' own stonework are [ArtProp]s.
##
## This node stands at the brink. Without its pictures, or with the F1
## Placeholders switch on, the greybox walls show.

const TILES: String = "res://assets/tiles/%s.png"
const DETAIL: float = 2.0
## One stretch, in world px; its left edge is soft over [constant SOFT].
const STRETCH := Vector2(96.0, 204.0)
const SOFT: float = 6.0
## How far under the brink line the gates' stairs end.
const STAIRS_FOOT: float = 207.0
## The plain stretches follow each other in this order; now and then one of
## [constant RARE] takes the place of the next.
const ORDER: PackedStringArray = ["plain", "tall", "ledge", "tall", "plain", "ledge", "plain", "tall"]
const RARE: PackedStringArray = ["wet", "plain", "timber", "tall", "wet", "ledge"]
const EVERY: int = 7

## From x to x, in the world: the unbroken parts of the cliff.
@export var runs: PackedVector2Array = PackedVector2Array()
## The middle of each gate, and its kind (&"great", &"small").
@export var gates: PackedFloat32Array = PackedFloat32Array()
@export var gate_kinds: PackedStringArray = PackedStringArray()

var _seen: int = -1
var _pictures: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	refresh()


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		refresh()


## True while the pictures replace the greybox.
func is_painted() -> bool:
	return not _pictures.is_empty()


func refresh() -> void:
	_seen = ArtCatalog.revision
	_pictures = _load_pictures()
	queue_redraw()


static func _load_pictures() -> Dictionary:
	var out: Dictionary = {}
	if ArtCatalog.placeholders or ArtCatalog.tiles.is_empty():
		return out
	for part: String in ["cliff_plain", "cliff_tall", "cliff_ledge", "cliff_wet", "cliff_timber",
			"cliff_right", "steps_great", "steps_small"]:
		if not ResourceLoader.exists(TILES % part, "Texture2D"):
			return {}
		out[part] = load(TILES % part) as Texture2D
	return out


func _draw() -> void:
	if not is_painted():
		return
	var count: int = 0
	for run: Vector2 in runs:
		var many: int = maxi(1, roundi((run.y - run.x) / STRETCH.x))
		var wide: float = (run.y - run.x) / many
		_shade(run)
		for i: int in many:
			count += 1
			var kind: String = ORDER[count % ORDER.size()]
			if count % EVERY == 0:
				kind = RARE[(count / EVERY) % RARE.size()]
			if i == many - 1 and is_equal_approx(run.y, runs[runs.size() - 1].y):
				kind = "right"
			var soft: float = SOFT if i > 0 else 0.0
			draw_texture_rect(_pictures["cliff_" + kind],
				Rect2(run.x + i * wide - soft - position.x, 0.0, wide + soft, STRETCH.y), false)
	for i: int in gates.size():
		var steps: Texture2D = _pictures["steps_" + gate_kinds[i]]
		var size: Vector2 = steps.get_size() / DETAIL
		draw_texture_rect(steps, Rect2(Vector2(gates[i] - position.x - size.x / 2.0, STAIRS_FOOT - size.y), size), false)


## The shadow at the cliff's foot, on the quay.
func _shade(run: Vector2) -> void:
	for step: int in 7:
		draw_rect(Rect2(run.x - position.x, STRETCH.y - 12.0, run.y - run.x, 10.0 + step * 2.6),
			Color(0.05, 0.045, 0.05, 0.13))
