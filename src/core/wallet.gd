class_name Wallet
extends RefCounted
## Shards, Cores and materials. Slice 2 plan sections 4.2 and 4.6.
##
## Every Shard from any source goes into one count; at 10 it becomes a Core
## at once and the remainder carries over, so [member shards] is always 0..9.
## A cost is a Dictionary of resource id to amount, for example
## [code]{&"cores": 1, &"brass_scrap": 2}[/code]. The ids [constant CORES]
## and [constant SHARDS] mean the wallet's own counts; any other id is a
## material.

const SHARDS_PER_CORE: int = 10
const CORES: StringName = &"cores"
const SHARDS: StringName = &"shards"
const BRASS_SCRAP: StringName = &"brass_scrap"
const WAX_SEAL: StringName = &"wax_seal"

var shards: int = 0
var cores: int = 0
## Material id (StringName) to count. Missing ids count as 0.
var materials: Dictionary = {}


## Adds Shards and converts every full 10 into a Core. Returns the number of
## Cores this call created (useful for the wallet flash).
func add_shards(amount: int) -> int:
	if amount <= 0:
		return 0
	shards += amount
	@warning_ignore("integer_division")
	var made: int = shards / SHARDS_PER_CORE
	shards -= made * SHARDS_PER_CORE
	cores += made
	return made


func add_cores(amount: int) -> void:
	if amount > 0:
		cores += amount


func add_material(id: StringName, amount: int) -> void:
	if amount > 0:
		materials[id] = material(id) + amount


func material(id: StringName) -> int:
	return int(materials.get(id, 0))


## How many of [param id] the wallet holds (Cores, Shards or a material).
func amount_of(id: StringName) -> int:
	match id:
		CORES:
			return cores
		SHARDS:
			return shards
		_:
			return material(id)


func can_afford(cost: Dictionary) -> bool:
	for id: StringName in cost:
		if amount_of(id) < int(cost[id]):
			return false
	return true


## Spends [param cost] in full, or nothing at all if any part is short.
## Returns true if it was spent.
func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for id: StringName in cost:
		var amount: int = int(cost[id])
		match id:
			CORES:
				cores -= amount
			SHARDS:
				shards -= amount
			_:
				materials[id] = material(id) - amount
	return true
