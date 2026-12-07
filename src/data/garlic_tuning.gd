class_name GarlicTuning
extends Resource
## Garlic, the enemy attribute that counters the Vampire. Slice 3 plan
## section 4.5. Every effect applies to the Vampire only.

@export_group("Ring")
## Floor ring around a garlic chaser or Heavy, moving with it.
@export var ring_radius: float = 72.0
## Life-steal multiplier while the Vampire stands inside any ring.
@export var ring_lifesteal_mult: float = 0.0

@export_group("Bullets")
## After a garlic bullet hits him, his bleed cannot be applied for this long
## (stacks already on enemies keep ticking).
@export var bullet_bleed_block_time: float = 3.0

@export_group("Censer")
## Yellow cloud around a Garlic-Censer Monk.
@export var censer_radius: float = 96.0
## Damage taken multiplier inside a cloud (several clouds do not stack).
@export var censer_damage_taken_mult: float = 1.2
