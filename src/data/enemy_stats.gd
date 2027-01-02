class_name EnemyStats
extends Resource
## Per-enemy tuning. Plan section 4.4. Fields an enemy does not use stay 0.

@export var enemy_id: StringName = &""
@export var max_hp: float = 40.0
@export var move_speed: float = 70.0
@export var windup: float = 0.4
@export var damage: float = 10.0
@export var attack_interval: float = 1.2

@export_group("Shielded")
@export var shield_turn_rate_deg: float = 0.0

@export_group("Flyer")
## Sprite height above the ground shadow, in px.
@export var hover_height: float = 0.0

@export_group("Digger")
## Distance to target at which the Digger stops and telegraphs.
@export var surface_trigger_distance: float = 0.0
@export var telegraph_time: float = 0.0
@export var surfaced_time: float = 0.0

@export_group("Shooter")
## Slice 3 section 4.3. [member windup] is the glow before a shot,
## [member damage] the bullet's damage, [member attack_interval] shot to shot.
## It keeps the nearest player between these distances (px).
@export var keep_min: float = 0.0
@export var keep_max: float = 0.0
## Slow sideways drift while in its band (px/s). The plan says only
## "strafes slowly"; 30 is a placeholder.
@export var strafe_speed: float = 0.0
@export var bullet_speed: float = 0.0
@export var bullet_range: float = 0.0
## How long the rich one ([member Shooter.rich]) blames her gun after a miss (s).
@export var miss_time: float = 0.0

@export_group("Heavy")
## Slice 3 section 4.4. [member windup] is the slam wind-up, [member damage]
## the slam damage. The slam hits a circle of [member slam_radius] around a
## point [member slam_offset] px ahead of the Heavy.
@export var slam_radius: float = 0.0
@export var slam_offset: float = 0.0
## Ignores normal knockback.
@export var knockback_immune: bool = false
## Seconds the Brute's charged Shockwave staggers it.
@export var stagger_time: float = 0.0

@export_group("Melee")
## Distance to the target at which the attack starts.
@export var attack_range: float = 34.0
## How long the hitbox stays on during the strike.
@export var attack_active: float = 0.12
## The hitbox sits this far from the enemy toward where it was facing.
@export var hitbox_reach: float = 18.0
@export var hitbox_radius: float = 20.0
