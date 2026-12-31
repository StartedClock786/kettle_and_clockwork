class_name Minnow
extends Node2D
## The mud kid's little sister, sitting in front of the upturned boat (Mud Kid
## Plan, part 2): from his stage 2 on beside the opening, ill, and from stage 3 on
## outside, in a blanket. A child of [MudlarkBoat], which says when she coughs and
## when she waves. Heroes walk round her; she never moves, and nothing can hurt
## her. For looks only.

const ART: StringName = &"minnow_sick"
## Where she sits, from the middle of the boat's ground line, ill and in her
## blanket: never where her brother walks.
const BESIDE := Vector2(-29, 8)
const OUTSIDE := Vector2(-52, 22)
const COUGH_TIME: float = 1.6
## After a cough she rests her head this long.
const DROOP_TIME: float = 2.4
const WAVE_TIME: float = 2.6
const WAVES_PER_SECOND: float = 3.0

## She sits in her blanket and feels better.
var better: bool = false
var sprite: ActorSprite
## Seconds since she began to cough or to wave; below 0: she only sits there.
var _since: float = -1.0


static func create(p_better: bool) -> Minnow:
	var out := Minnow.new()
	out.name = "Minnow"
	out.better = p_better
	out.position = OUTSIDE if p_better else BESIDE
	return out


func _ready() -> void:
	sprite = ActorSprite.new()
	sprite.name = "BodySprite"
	add_child(sprite)
	sprite.art_changed.connect(queue_redraw)
	sprite.set_art(ART)
	PersonBody.attach(self, func() -> Vector2: return Vector2.ZERO)
	_show()


## Coughs, or, once she is better, waves.
func act() -> void:
	_since = 0.0
	_show()


func tick(delta: float) -> void:
	if _since < 0.0:
		return
	_since += delta
	if _since >= (WAVE_TIME if better else COUGH_TIME + DROOP_TIME):
		_since = -1.0
	_show()


func pose() -> StringName:
	if better:
		if _since < 0.0:
			return &"calm"
		return &"wave_1" if int(_since * WAVES_PER_SECOND * 2.0) % 2 == 0 else &"wave_2"
	if _since < 0.0:
		return &"look"
	return &"cough" if _since < COUGH_TIME else &"droop"


func _show() -> void:
	if sprite.is_shown():
		sprite.show_pose(pose(), Vector2.ZERO)


func _draw() -> void:
	var radii: Vector2 = ArtCatalog.shadow(ART) if sprite.is_shown() else Vector2(10, 4)
	if better:
		radii.x *= 1.3
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, radii.y / radii.x))
	draw_circle(Vector2.ZERO, radii.x, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if not sprite.is_shown():
		draw_circle(Vector2(0, -8), 8.0, Color(0.36, 0.5, 0.66) if better else Color(0.6, 0.55, 0.45))
