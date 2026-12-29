class_name CatStop
extends Marker2D
## One stop on a [StreetCat]'s round.

## What it does here: &"rest", &"sleep", &"play" (with its ball of wool), &"hunt"
## (a mouse), &"fish" (waits to steal one), &"eat" (what it stole; without a
## fish it rests). Empty: it only walks past.
@export var does: StringName = &""
## 1 to the right, -1 to the left.
@export var look: float = 1.0
## For a hunt: where the mouse comes from and vanishes, from this stop.
@export var hole: Vector2 = Vector2.ZERO
