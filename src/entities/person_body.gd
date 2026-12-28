class_name PersonBody
extends StaticBody2D
## Makes a person solid for heroes (user, 28 Dec 2026): a hero can neither walk
## nor dash through them, and slides round them. A child of whoever draws the
## person, on the [code]npcs[/code] layer, which only heroes mask: enemies,
## shots and routes ignore it.
##
## The owner says where the person stands now through a [Callable] that returns
## a spot relative to it, or [constant NOWHERE] while nobody is there.
##
## Nobody can be trapped: a person who comes to stand on a hero (one who walks,
## or appears) stays open for that hero until they have come apart
## ([method let_out]).

const NOWHERE := Vector2.INF
const RADIUS: float = 8.0
## A hero's own radius ([code]player_rig.tscn[/code]).
const HERO_RADIUS: float = 10.0
## Closer than touching by this much is standing on each other, not a push.
const OVERLAP: float = 3.0

var _spot: Callable
var _shape: CollisionShape2D


## Gives [param person] a body wherever [param spot] says.
static func attach(person: Node2D, spot: Callable) -> PersonBody:
	var body := PersonBody.new()
	body._spot = spot
	person.add_child(body)
	return body


## Lets every hero who stands on [param body] walk out of it, and stops them
## again once they have.
static func let_out(body: PhysicsBody2D) -> void:
	var open_for: Array[PhysicsBody2D] = body.get_collision_exceptions()
	var touch: float = RADIUS + HERO_RADIUS
	for node: Node in body.get_tree().get_nodes_in_group(&"players"):
		var hero: PhysicsBody2D = node as PhysicsBody2D
		if hero == null:
			continue
		var dist: float = hero.global_position.distance_to(body.global_position)
		if dist < touch - OVERLAP and not open_for.has(hero):
			body.add_collision_exception_with(hero)
			hero.add_collision_exception_with(body)
		elif dist >= touch and open_for.has(hero):
			body.remove_collision_exception_with(hero)
			hero.remove_collision_exception_with(body)


func _ready() -> void:
	collision_layer = CollisionLayers.NPCS
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	_shape.shape = circle
	_shape.disabled = true
	add_child(_shape)


func _physics_process(_delta: float) -> void:
	var at: Vector2 = _spot.call() as Vector2
	var here: bool = at.is_finite()
	if here:
		if position != at:
			position = at
		let_out(self)
	if _shape.disabled == here:
		_shape.disabled = not here
