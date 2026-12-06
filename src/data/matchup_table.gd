class_name MatchupTable
extends Resource
## "Different, never bad" multipliers. Plan section 4.5.
## Keys look like "brute/walker". Missing keys mean 1.0.

## Multiplier on damage the hero deals to the enemy.
@export var dealt: Dictionary = {}
## Multiplier on damage the hero takes from the enemy.
@export var taken: Dictionary = {}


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
