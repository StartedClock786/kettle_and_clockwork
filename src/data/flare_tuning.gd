class_name FlareTuning
extends Resource
## The Flare Round, the Gunslinger's Fan Volley master (hold E once owned).
## Slice 4 plan section 4.6. It shares the 7.0 s signature cooldown with Fan
## Volley; its price lives in the upgrade catalog (gs_flare_round).

@export_group("Input")
## Holding E at least this long fires the flare on release; a shorter tap
## fires Fan Volley on release (once the Flare Round is owned).
@export var flare_hold: float = 0.5

@export_group("Projectile")
@export var speed: float = 360.0
## Bursts on the first enemy, a wall, or at this range.
@export var max_range: float = 320.0

@export_group("Burst")
@export var burst_radius: float = 120.0
## Damage to every enemy inside the burst (matchups apply).
@export var burst_damage: float = 6.0
## Non-boss enemies in the burst move away and cannot attack for this long.
@export var scare_time: float = 1.5
## A Garlic-Censer Monk in the burst loses its cloud for this long.
@export var cloud_burn_time: float = 6.0

@export_group("Light")
## The burst lights a circle of this radius for light_time seconds.
@export var light_radius: float = 200.0
@export var light_time: float = 4.0
## Flammable props (lamp-posts, braziers) this close to the burst are lit.
@export var ignite_radius: float = 120.0

@export_group("Prototype (Light Tax)")
## Own cooldown of the unlimited prototype flares on Baker's Row.
@export var prototype_cooldown: float = 1.0
