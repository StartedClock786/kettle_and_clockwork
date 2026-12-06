class_name SpawnMarker
extends Marker2D
## A named place where SceneRouter puts the players when they arrive in a
## region (through a gate, by Travel, on Continue or after a wipe).
## Player 1 stands on the marker; each further player stands
## [constant PLAYER_SPACING] below the one before (2P-readiness).

const PLAYER_SPACING: Vector2 = Vector2(0, 32)

@export var spawn_id: StringName = &""


## Where the player with this 1-based index arrives.
func position_for(player_index: int) -> Vector2:
	return global_position + PLAYER_SPACING * float(maxi(player_index - 1, 0))
