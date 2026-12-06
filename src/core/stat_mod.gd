class_name StatMod
extends RefCounted
## One upgrade effect on one stat key, such as [code]gunslinger.max_bounces[/code].
## [StatResolver] adds every [member add] to the base, then applies every
## [member mult].

var key: StringName = &""
var add: float = 0.0
var mult: float = 1.0


func _init(p_key: StringName = &"", p_add: float = 0.0, p_mult: float = 1.0) -> void:
	key = p_key
	add = p_add
	mult = p_mult
