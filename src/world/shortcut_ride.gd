class_name ShortcutRide
extends Node
## One rig riding a [TravelShortcut] (Slice 3 plan section 4.9). It is the rig's
## modal while it runs ([member Player.modal]): the player stands still and
## nothing it presses does anything; the rig moves along the path from one end
## to the other over [member duration] seconds, then is let go at the far
## end. While riding the rig cannot be hurt ([method Player.is_invulnerable]).
## HP is kept; nothing rests; the respawn point does not move.
##
## Time is injected through [method advance] (the node calls it every physics
## tick); tests may call it directly.

var shortcut: TravelShortcut
var player: Player
var from_top: bool = true
var duration: float = 3.0
var elapsed: float = 0.0
var done: bool = false


## Makes the ride the rig's modal and puts it at the start end.
func begin() -> void:
	player.open_modal(self)
	player.velocity = Vector2.ZERO
	_place()


func is_open() -> bool:
	return not done


## Time summed from ticks falls a hair short of the ride time (60 ticks of
## 1/60 s add up to just under 1 s); a ride this close to the end is done.
const END_EPSILON: float = 0.0001


## The part of the ride done, 0 to 1.
func progress() -> float:
	if duration <= 0.0 or elapsed >= duration - END_EPSILON:
		return 1.0
	return clampf(elapsed / duration, 0.0, 1.0)


func advance(delta: float) -> void:
	if done:
		return
	elapsed += delta
	_place()
	player.velocity = Vector2.ZERO
	if progress() >= 1.0:
		_finish()


## Nothing a rider presses does anything.
func handle_input(_prefix: String) -> void:
	pass


## Ends the ride at once at the far end (another menu taking over the rig).
func close() -> void:
	if done:
		return
	elapsed = duration
	_place()
	_finish()


func _physics_process(delta: float) -> void:
	advance(delta)


## Where the rig is now, and the car or the crate with it.
func _place() -> void:
	player.global_position = shortcut.point_at(_t())
	if shortcut.art != null:
		shortcut.art.show_ride(self)


func _t() -> float:
	return progress() if from_top else 1.0 - progress()


func _finish() -> void:
	done = true
	if is_instance_valid(player):
		player.close_modal(self)
	if shortcut != null:
		if shortcut.art != null:
			shortcut.art.end_ride(self)
		shortcut.ride_done(self)
	queue_free()
