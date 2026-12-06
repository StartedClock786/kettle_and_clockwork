class_name StatResolver
extends RefCounted
## Upgradeable stat = base value + bonuses from owned upgrades.
## Slice 2 plan section 3, rule 3: upgrades never edit Tuning or the .tres
## files. The base is read through a Callable at every call, so a value
## changed on the F1 panel shows through at once, under the upgrades.[br]
## Result = (base + sum of adds) x product of mults.[br]
## Named [method value] because GDScript's Object already has a [code]get[/code].

## Callable(key: StringName) -> float giving the base value for a key.
var _base: Callable
var _upgrades: UpgradeState


func _init(base_provider: Callable, upgrades: UpgradeState) -> void:
	_base = base_provider
	_upgrades = upgrades


func value(key: StringName) -> float:
	var add: float = 0.0
	var mult: float = 1.0
	for mod: StatMod in _upgrades.owned_effects():
		if mod.key == key:
			add += mod.add
			mult *= mod.mult
	return (float(_base.call(key)) + add) * mult


## [method value] rounded to the nearest whole number, for counts such as
## bounces and bullets.
func int_value(key: StringName) -> int:
	return roundi(value(key))
