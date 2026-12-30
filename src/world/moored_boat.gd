class_name MooredBoat
extends ArtProp
## A boat lying in the deep east river (Slice 5 plan section 4.6): it rises and
## falls a little, and a slack rope holds it to a mooring post on the bank. Looks
## only: the water there is solid already.

const BOB: float = 1.6
const BOB_TIME: float = 1.3
const ROPE := Color(0.62, 0.48, 0.3)
const ROPE_EDGE := Color(0.13, 0.09, 0.07)
const ROPE_STEPS: int = 12

## The rope's ends, from this node: on the boat and on its post. The same for none.
@export var rope_from: Vector2 = Vector2.ZERO
@export var rope_to: Vector2 = Vector2.ZERO
@export var sag: float = 14.0

var rope: Node2D
var _bob: float = 0.0


func _ready() -> void:
	super._ready()
	rope = Node2D.new()
	rope.name = "Rope"
	rope.draw.connect(_draw_rope)
	add_child(rope)


func _process(delta: float) -> void:
	super._process(delta)
	_bob = BOB * sin(Time.get_ticks_msec() / 1000.0 / BOB_TIME + global_position.x)
	picture.position.y = _bob
	rope.visible = picture.is_shown()
	rope.queue_redraw()


func _draw_rope() -> void:
	if rope_from == rope_to:
		return
	var line := PackedVector2Array()
	var from: Vector2 = rope_from + Vector2(0, _bob)
	for i: int in ROPE_STEPS + 1:
		var t: float = float(i) / ROPE_STEPS
		line.append(from.lerp(rope_to, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	rope.draw_polyline(line, ROPE_EDGE, 4.0, true)
	rope.draw_polyline(line, ROPE, 2.0, true)
