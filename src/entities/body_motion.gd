class_name BodyMotion
extends RefCounted
## Shared movement helper for CharacterBody2D bodies.


## Moves [param body] by exactly [param motion], sliding along whatever it
## hits. Uses move_and_collide, so the distance moved depends only on the
## injected motion, never on the engine's own delta.
static func move(body: CharacterBody2D, motion: Vector2) -> void:
	if motion.is_zero_approx():
		return
	var collision: KinematicCollision2D = body.move_and_collide(motion)
	if collision != null:
		var remainder: Vector2 = collision.get_remainder().slide(collision.get_normal())
		if not remainder.is_zero_approx():
			body.move_and_collide(remainder)
