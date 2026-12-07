class_name MatchupTable
extends Resource
## "Different, never bad" multipliers. Plan section 4.5.
## Keys look like "brute/walker". Missing keys mean 1.0.

## Multiplier on damage the hero deals to the enemy.
@export var dealt: Dictionary = {}
## Multiplier on damage the hero takes from the enemy.
@export var taken: Dictionary = {}
## Multiplier on bleed damage the hero's bleed deals to the enemy, on top of
## [member dealt] (Slice 3 section 4.2: the Heavy takes bleed x1.5).
@export var bleed: Dictionary = {}


static func key(hero_id: StringName, enemy_id: StringName) -> String:
	return "%s/%s" % [hero_id, enemy_id]


func get_dealt(hero_id: StringName, enemy_id: StringName) -> float:
	return float(dealt.get(key(hero_id, enemy_id), 1.0))


func get_taken(hero_id: StringName, enemy_id: StringName) -> float:
	return float(taken.get(key(hero_id, enemy_id), 1.0))


func set_dealt(hero_id: StringName, enemy_id: StringName, value: float) -> void:
	dealt[key(hero_id, enemy_id)] = value


func set_taken(hero_id: StringName, enemy_id: StringName, value: float) -> void:
	taken[key(hero_id, enemy_id)] = value


func get_bleed(hero_id: StringName, enemy_id: StringName) -> float:
	return float(bleed.get(key(hero_id, enemy_id), 1.0))


func set_bleed(hero_id: StringName, enemy_id: StringName, value: float) -> void:
	bleed[key(hero_id, enemy_id)] = value
