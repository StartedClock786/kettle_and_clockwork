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

@export_group("Melee")
## Distance to the target at which the attack starts.
@export var attack_range: float = 34.0
## How long the hitbox stays on during the strike.
@export var attack_active: float = 0.12
## The hitbox sits this far from the enemy toward where it was facing.
@export var hitbox_reach: float = 18.0
@export var hitbox_radius: float = 20.0
