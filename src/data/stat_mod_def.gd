class_name StatModDef
extends Resource
## One upgrade effect, as data. Converts to the pure [StatMod].

## Stat key read through [StatResolver], such as gunslinger.max_bounces.
@export var key: StringName = &""
@export var add: float = 0.0
@export var mult: float = 1.0


func to_mod() -> StatMod:
	return StatMod.new(key, add, mult)
