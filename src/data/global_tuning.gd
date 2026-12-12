class_name GlobalTuning
extends Resource
## Values shared across heroes and enemies. Plan sections 4.1 to 4.4.

@export_group("Shield")
## Fraction of damage absorbed by an intact shield front.
@export var shield_absorb: float = 0.6
@export var shield_break_duration: float = 6.0
@export var shield_arc_half_angle_deg: float = 60.0
## Shield cover against shockwaves: a shield whose centre is within this many
## px of the line from the Brute to a target shelters that target.
@export var shield_block_half_width: float = 24.0

@export_group("Ricochet")
@export var bounce_range: float = 140.0
@export var bounce_damage_mult: float = 0.8
@export var max_bounces: int = 1

@export_group("Swap")
@export var swap_cooldown: float = 2.0
@export var swap_invulnerability: float = 0.15

@export_group("Aim assist")
@export var aim_cone_half_angle: float = 30.0
@export var aim_assist_range: float = 320.0

@export_group("Basic attack")
## A basic-attack press made while at most this many seconds of the gap
## between attacks are left is remembered and fires when the gap ends
## (Slice 2 section 4.10). Earlier presses are ignored.
@export var attack_buffer: float = 0.10

@export_group("Hits")
## How long a knockback push lasts. A hit's knockback value is the push speed
## in px/s, so the Brute's 120 moves an enemy about 24 px.
@export var knockback_duration: float = 0.2

@export_group("Encounters")
@export var cluster_aggro_radius: float = 200.0
@export var opportunity_cue_range: float = 400.0

@export_group("Slice 3 world")
## Damage multiplier for an enemy bullet that hits a dashing hero (Slice 3
## section 4.3). Every other hit is still fully dodged by the dash.
@export var dash_bullet_mult: float = 0.5
## An awake enemy this far from home gives up and walks back (section 4.6).
@export var leash_radius: float = 900.0
## Speed multiplier while a leashed enemy walks home (section 2).
@export var leash_return_speed_mult: float = 1.5
## Patrols walk their path at this fraction of their speed (section 4.6).
@export var patrol_speed_mult: float = 0.7
## Enemies and citizens farther than this from every player do not process
## (section 2).
@export var sim_radius: float = 1600.0
## A linked sub-group wakes when the sub-group it is linked to has lost this
## fraction of its members (section 2 "Linked wake", the gatehouse siege).
@export var link_wake_fraction: float = 0.5
## How long a ride on the grand funicular takes, top to bottom or back
## (Slice 3 section 4.9: about 8 s).
@export var funicular_ride_time: float = 8.0
## How long a ride on a small lift takes (section 4.9: about 3 s).
@export var lift_ride_time: float = 3.0
