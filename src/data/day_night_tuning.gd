class_name DayNightTuning
extends Resource
## Day and night. Slice 4 plan section 4.1. Two phases; time passes only
## when resting at a Campfire, where the player picks the phase.

@export_group("Night look")
## Outdoor regions at night: about 55% brightness, blue-shifted.
@export var night_tint: Color = Color(0.42, 0.45, 0.62)
## Baker's Row at night until Light Tax is done: about 25%.
@export var dark_street_tint: Color = Color(0.20, 0.22, 0.32)
## Dark rooms and the Baker's Row alley, day and night, until lit.
@export var dark_zone_tint: Color = Color(0.08, 0.08, 0.12)
## The soft light around each hero at night.
@export var hero_light_radius: float = 220.0

@export_group("Crier")
## Pettibone's phase call shows to any player within this distance.
@export var crier_call_radius: float = 400.0
