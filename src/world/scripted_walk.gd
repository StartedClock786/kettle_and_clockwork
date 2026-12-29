class_name ScriptedWalk
extends Node
## A short scripted walk (Slice 3 chunk 18: the Vampire walking out onto the
## quay, Vampire Rescue Quest doc 4.9). It is the rig's modal while it runs
## ([member Player.modal]): the player stands still and nothing it presses
## does anything; the rig walks in a straight line to [member target] at
## [member speed], through anything in the way, and is let go there. A walk
## that has not arrived after [constant MAX_TIME] s puts the rig there.
## HP is kept; nothing rests; the respawn point does not move.
##
## Time is injected through [method advance] (the node calls it every
## physics tick); tests may call it directly.

## The rig arrived (or was put there).
signal arrived(player: Player)

const MAX_TIME: float = 6.0

var player: Player
var target: Vector2
## Points to pass on the way to [member target] (round a river).
var way := PackedVector2Array()
var speed: float = 120.0
var elapsed: float = 0.0
var done: bool = false


static func start(p_player: Player, p_target: Vector2, p_speed: float, parent: Node) -> ScriptedWalk:
	var w := ScriptedWalk.new()
	w.name = "ScriptedWalk"
	w.player = p_player
	w.target = p_target
	w.speed = p_speed
	parent.add_child(w)
	p_player.open_modal(w)
	p_player.velocity = Vector2.ZERO
	return w


func is_open() -> bool:
	return not done


func advance(delta: float) -> void:
	if done or not is_instance_valid(player):
		return
	elapsed += delta
	var stride: float = speed * delta
	while not way.is_empty() and player.global_position.distance_to(way[0]) <= stride:
		way.remove_at(0)
	var to: Vector2 = (target if way.is_empty() else way[0]) - player.global_position
	if (way.is_empty() and to.length() <= stride) or elapsed >= MAX_TIME:
		player.global_position = target
		_finish()
		return
	player.global_position += to.normalized() * stride
	player.velocity = Vector2.ZERO


## Nothing a walking rig presses does anything.
func handle_input(_prefix: String) -> void:
	pass


## Ends the walk at once at its target (another menu taking over the rig).
func close() -> void:
	if done:
		return
	if is_instance_valid(player):
		player.global_position = target
	_finish()


func _physics_process(delta: float) -> void:
	advance(delta)


func _finish() -> void:
	done = true
	if is_instance_valid(player):
		player.close_modal(self)
	arrived.emit(player)
	queue_free()
