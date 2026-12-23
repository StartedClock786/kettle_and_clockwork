class_name UpgradeCatalog
extends Resource
## Every merchant upgrade in the game. Slice 2 plan section 4.6 (the Gunsmith's
## four Gunslinger upgrades).

## Wallet ids a cost may use.
const COST_IDS: Array[StringName] = [&"cores", &"shards", &"brass_scrap", &"wax_seal",
		&"coins"]

@export var upgrades: Array[UpgradeDef] = []


## The upgrade with [param id], or null.
func get_def(id: StringName) -> UpgradeDef:
	for u: UpgradeDef in upgrades:
		if u.id == id:
			return u
	return null


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for u: UpgradeDef in upgrades:
		out.append(u.id)
	return out


## Upgrades sold by [param merchant], in catalog order.
func for_merchant(merchant: StringName) -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	for u: UpgradeDef in upgrades:
		if u.merchant == merchant:
			out.append(u)
	return out


## Every upgrade as a pure [UpgradeSpec], in catalog order.
func to_specs() -> Array[UpgradeSpec]:
	var out: Array[UpgradeSpec] = []
	for u: UpgradeDef in upgrades:
		out.append(u.to_spec())
	return out


## Problems with the catalog data, one line each. Empty when it is valid: ids
## non-empty and unique; every cost non-empty, with known ids and positive
## whole amounts; every requires names another upgrade in the catalog; every
## effect has a stat key.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen: Dictionary = {}
	for u: UpgradeDef in upgrades:
		if u == null:
			errors.append("null entry")
			continue
		if u.id == &"":
			errors.append("upgrade with an empty id")
		elif seen.has(u.id):
			errors.append("duplicate id %s" % u.id)
		seen[u.id] = true
		if u.cost.is_empty():
			errors.append("%s: empty cost" % u.id)
		for key: Variant in u.cost:
			if not (key is StringName and COST_IDS.has(key)):
				errors.append("%s: unknown cost id %s" % [u.id, key])
			var amount: Variant = u.cost[key]
			if not (amount is int and int(amount) > 0):
				errors.append("%s: bad amount %s for %s" % [u.id, amount, key])
		if u.effects.is_empty():
			errors.append("%s: no effects" % u.id)
		for e: StatModDef in u.effects:
			if e == null or e.key == &"":
				errors.append("%s: effect without a stat key" % u.id)
	for u: UpgradeDef in upgrades:
		if u == null:
			continue
		var needed: Array[StringName] = u.requires_also.duplicate()
		if u.requires != &"":
			needed.push_front(u.requires)
		for r: StringName in needed:
			if r == u.id:
				errors.append("%s requires itself" % u.id)
			elif not seen.has(r):
				errors.append("%s requires unknown %s" % [u.id, r])
		if u.requires_items.has(&""):
			errors.append("%s requires an empty item id" % u.id)
	return errors
