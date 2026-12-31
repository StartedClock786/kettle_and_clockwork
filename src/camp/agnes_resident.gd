class_name AgnesResident
extends CampResident
## Agnes Tenon at camp after *Structurally Unsound* (Slice 4.5 plan section
## 4.4 and chunk 6): the Camp Builder. She works behind the door she brought
## ([AgnesDoor]), so the party has to knock.
##
## Her day (Slice 5 plan section 2 row 30): she walks to her shelf, straightens
## what was already straight, walks back to the door and rests there. A knock
## brings her to the door from wherever she is; she looks at who knocked until
## the talk and her shop are closed, and then rests. Looks only: the door does
## the talking and the selling.

enum Doing { TO_SHELF, STRAIGHTEN, TO_DOOR, REST, ANSWER }

## Where she stands, beside the door and at the shelf.
const DOOR_SPOT := Vector2(52, -12)
const SHELF_SPOT := Vector2(116, -12)
## The shelf (a placeholder), at the height of her hands.
const SHELF := Rect2(136, -78, 40, 5)
const BOX := Rect2(143, -86, 18, 7)
const WALK_SPEED: float = 45.0
## To a knock she hurries: there within a second from anywhere.
const HURRY_SPEED: float = 95.0
const STRAIGHTEN_TIME: float = 3.0
## Then she looks at it, pleased.
const PLEASED_TIME: float = 1.5
## Resting: hands on hips, then judging whether something is level, then a nod.
const REST_POSES: Dictionary[StringName, float] = {&"rest": 2.5, &"judge": 1.5, &"nod": 1.0}

var door: AgnesDoor
var sprite: ActorSprite
var doing: Doing = Doing.TO_SHELF
## Where she stands now, from this node.
var at: Vector2 = DOOR_SPOT
## Seconds in what she is doing.
var _t: float = 0.0


func body_spot() -> Vector2:
	return at


func _init() -> void:
	resident_id = StructurallyUnsound.AGNES


func _ready() -> void:
	super._ready()
	# A hero stands before or behind each of them, not the lot.
	y_sort_enabled = true
	sprite = ActorSprite.new()
	sprite.name = "BodySprite"
	sprite.position = at
	add_child(sprite)
	sprite.set_art(Agnes.ART)
	door = AgnesDoor.new()
	door.name = "AgnesDoor"
	add_child(door)


func _tick(delta: float) -> void:
	var knocked: Player = door.partner()
	if knocked != null:
		_do(Doing.ANSWER)
	elif doing == Doing.ANSWER:
		# Who knocks and leaves at once is not worth the rest of the way.
		_do(Doing.REST if at == DOOR_SPOT else Doing.TO_DOOR)
	_t += delta
	match doing:
		Doing.TO_SHELF:
			if _walk(SHELF_SPOT, WALK_SPEED, delta):
				_do(Doing.STRAIGHTEN)
		Doing.STRAIGHTEN:
			sprite.show_pose(&"straighten" if _t < STRAIGHTEN_TIME else &"pleased", Vector2.RIGHT)
			if _t >= STRAIGHTEN_TIME + PLEASED_TIME:
				_do(Doing.TO_DOOR)
		Doing.TO_DOOR:
			if _walk(DOOR_SPOT, WALK_SPEED, delta):
				_do(Doing.REST)
		Doing.REST:
			var pose: StringName = _rest_pose()
			if pose == &"":
				_do(Doing.TO_SHELF)
			else:
				sprite.show_pose(pose, Vector2.DOWN)
		Doing.ANSWER:
			if _walk(DOOR_SPOT, HURRY_SPEED, delta):
				sprite.look_along(knocked.global_position - to_global(at))
	sprite.position = at
	queue_redraw()


func _do(what: Doing) -> void:
	if doing != what:
		doing = what
		_t = 0.0


## Walks toward [param to]; true once she stands there.
func _walk(to: Vector2, speed: float, delta: float) -> bool:
	var from: Vector2 = at
	at = at.move_toward(to, speed * delta)
	if at == from:
		return true
	sprite.update_pose((at - from) / delta)
	return false


## The pose for this moment of her rest, or empty once it is over.
func _rest_pose() -> StringName:
	var left: float = _t
	for pose: StringName in REST_POSES:
		if left < REST_POSES[pose]:
			return pose
		left -= REST_POSES[pose]
	return &""


func _draw() -> void:
	if sprite.is_shown():
		draw_colored_polygon(Talkable._ellipse(at, ArtCatalog.shadow(Agnes.ART)), Color(0, 0, 0, 0.3))
	else:
		Agnes.draw_figure(self, at)
	draw_rect(SHELF, Color(0.55, 0.42, 0.27))
	# It moves no further than her hands do.
	var nudged: float = float(sprite.frame) if sprite.animation == &"straighten_right" else 0.0
	draw_rect(Rect2(BOX.position - Vector2(0, nudged), BOX.size), Color(0.75, 0.3, 0.2))
