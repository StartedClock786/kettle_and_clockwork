class_name UpgradeState
extends RefCounted
## Which upgrades exist and which are owned. Slice 2 plan section 4.6.

var _catalog: Dictionary = {}  # StringName id -> UpgradeSpec, in catalog order
var owned: Array[StringName] = []
## Key items held (GameState shares the save's own list). Slice 4: an
## upgrade with requires_items is on the shelf only while all are held.
var held_items: Array[StringName] = []
## Merchant id to stall level (GameState shares the save's own dictionary).
## Slice 4.5: a move above its merchant's stall level is locked. A merchant
## without an entry is at level 1.
var stall_levels: Dictionary = {}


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


## True if [param id]'s requirements are met (or it has none): the upgrade
## it requires and every one in requires_also are owned, it is on the shelf,
## and its merchant's stall is grand enough to sell it.
func is_unlocked(id: StringName) -> bool:
	var s: UpgradeSpec = spec(id)
	if s == null:
		return false
	if s.requires != &"" and not is_owned(s.requires):
		return false
	for other: StringName in s.requires_also:
		if not is_owned(other):
			return false
	return is_on_shelf(id) and missing_stall_level(id) == 0


## The stall level [param id] still waits for, or 0 when its merchant's
## stall sells it already (or it is owned: a move once bought is never
## locked again).
func missing_stall_level(id: StringName) -> int:
	var s: UpgradeSpec = spec(id)
	if s == null or is_owned(id):
		return 0
	var level: int = int(stall_levels.get(s.merchant, StallRules.FIRST))
	return 0 if StallRules.sells(level, s.tier) else StallRules.level_for(s.tier)


## True if the merchant shows [param id] at all: every key item it requires
## is held (Slice 4). An upgrade without requires_items is always shown.
func is_on_shelf(id: StringName) -> bool:
	var s: UpgradeSpec = spec(id)
	if s == null:
		return false
	for item: StringName in s.requires_items:
		if not held_items.has(item):
			return false
	return true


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
