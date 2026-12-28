class_name Flyer
extends Enemy
## The Flyer (plan section 4.4): hovers toward the nearest player and swoops.
## Its body, Hurtbox and collision sit at the ground shadow (the node's
## origin); only the sprite is drawn [member EnemyStats.hover_height] (14 px)
## above it, so melee aimed at the shadow hits it.
##
## The swoop uses the base class's MeleeCycle: during the red wind-up the
## sprite rises a little, and on the strike it dives down onto its shadow.


func _init() -> void:
	enemy_id = &"flyer"


func _ready() -> void:
	super()
	collision_mask &= ~CollisionLayers.LOW_RAIL  # it flies over


## How high the sprite is drawn above the shadow right now, in px.
func sprite_height() -> float:
	if cycle == null:
		return stats.hover_height if stats != null else 0.0
	match cycle.state:
		MeleeCycle.State.WINDUP:
			return stats.hover_height * (1.0 + 0.5 * cycle.windup_progress())
		MeleeCycle.State.STRIKE:
			return 0.0
	return stats.hover_height


func _body_offset() -> Vector2:
	return Vector2(0.0, -sprite_height())


func _shadow_scale() -> float:
	# The shadow tightens as the sprite drops onto it.
	var hover: float = maxf(stats.hover_height, 0.001)
	return 0.75 + 0.25 * (1.0 - clampf(sprite_height() / (hover * 1.5), 0.0, 1.0))


func _body_color() -> Color:
	return Color(0.75, 0.55, 0.85)
