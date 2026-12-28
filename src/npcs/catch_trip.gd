class_name CatchTrip
extends RefCounted
## Where the eel lady was when the party left the region she walks in, and what
## she had caught by then. Kept for the session in
## [member GameState.trips], never saved: [CitizenCatch] writes it when the
## party leaves and goes on from it when they come back; her shop reads it, to
## know that she is out ([CounterBell]).

var at: Vector2
var facing: StringName
## The catch itself, exactly as it was, the fish in her hands included.
var rules: FishCatch
## The stop she is at or walks to.
var target: int
var pausing: bool
var pause_left: float
