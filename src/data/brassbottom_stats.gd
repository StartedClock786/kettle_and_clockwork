class_name BrassbottomStats
extends Resource
## Sir Brassbottom, the Tax Arena's champion (En Garde, En Gaol, bout 3).
## Slice 4 plan section 4.9. Immune to normal knockback (Heavy rule).
## Rhythm: chop, cleave, cleave, repeat.

@export var max_hp: float = 600.0
@export var move_speed: float = 40.0

@export_group("Overhead chop")
## A red line this long ahead of him during the telegraph.
@export var chop_telegraph: float = 1.0
@export var chop_length: float = 140.0
@export var chop_damage: float = 30.0
## Afterwards the blade is stuck in the sand: still, takes more damage.
@export var stuck_time: float = 1.5
@export var stuck_damage_taken_mult: float = 1.5

@export_group("Cleave")
@export var cleave_arc_deg: float = 180.0
@export var cleave_radius: float = 100.0
@export var cleave_telegraph: float = 0.8
@export var cleave_damage: float = 20.0

@export_group("Stagger and duel")
## The Brute's charged Shockwave staggers him this long.
@export var stagger_time: float = 1.5
## Duel route: he salutes before every attack, adding this to the telegraph.
@export var salute_time: float = 0.6
