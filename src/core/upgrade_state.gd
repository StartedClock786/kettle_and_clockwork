class_name UpgradeState
extends RefCounted
## Which upgrades exist and which are owned. Slice 2 plan section 4.6.

var _catalog: Dictionary = {}  # StringName id -> UpgradeSpec, in catalog order
var owned: Array[StringName] = []


func _init(catalog: Array[UpgradeSpec] = []) -> void:
	for spec: UpgradeSpec in catalog:
		_catalog[spec.id] = spec


func spec(id: StringName) -> UpgradeSpec:
	return _catalog.get(id) as UpgradeSpec


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _catalog:
		out.append(id)
	return out


func is_owned(id: StringName) -> bool:
	return owned.has(id)


## True if [param id]'s requirement is met (or it has none).
func is_unlocked(id: StringName) -> bool:
	var s: UpgradeSpec = spec(id)
	if s == null:
		return false
	return s.requires == &"" or is_owned(s.requires)


## Known, not yet owned, requirement owned, and affordable.
func can_buy(id: StringName, wallet: Wallet) -> bool:
	var s: UpgradeSpec = spec(id)
	return s != null and not is_owned(id) and is_unlocked(id) \
			and wallet.can_afford(s.cost)


## Spends the cost and marks the upgrade owned. Returns false and changes
## nothing if [method can_buy] is false.
func buy(id: StringName, wallet: Wallet) -> bool:
	if not can_buy(id, wallet):
		return false
	if not wallet.spend(spec(id).cost):
		return false
	owned.append(id)
	return true


## Every effect of every owned upgrade, in purchase order.
func owned_effects() -> Array[StatMod]:
	var out: Array[StatMod] = []
	for id: StringName in owned:
		var s: UpgradeSpec = spec(id)
		if s != null:
			out.append_array(s.effects)
	return out
