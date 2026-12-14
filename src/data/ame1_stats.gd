class_name Ame1Stats
extends Resource
## AME-1, the Automated Mortality Engine (Death and Taxes' mini-boss).
## Slice 4 plan section 4.9. Matchups are 1.00 both ways (boss rule).

@export var max_hp: float = 420.0
## Chases the DUE holder.
@export var move_speed: float = 70.0

@export_group("Scythe sweep")
@export var sweep_arc_deg: float = 150.0
@export var sweep_radius: float = 90.0
@export var sweep_telegraph: float = 0.7
@export var sweep_damage: float = 20.0

@export_group("DUE tag")
## After a quick-swap leaves the tag on the benched hero, AME-1 stands
## "re-filing" this long, then stamps the new active hero.
@export var refile_time: float = 2.0

@export_group("Guards")
## Pending Militia guards kept alive (a new one every guard_interval s).
@export var guard_count: int = 2
@export var guard_interval: float = 12.0

@export_group("Paperwork")
## After reaping a tagged guard: stands still this long, taking more damage.
@export var file_time: float = 3.0
@export var file_damage_taken_mult: float = 1.5
