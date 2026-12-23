class_name ShopRules
extends RefCounted
## What a merchant's shop shows for each upgrade. Slice 2 plan section 4.6:
## each row shows name, effect text, cost and one state.

enum RowState { AVAILABLE, CANT_AFFORD, LOCKED, OWNED }

## Display names of the wallet ids a cost can use.
const COST_NAMES: Dictionary = {
	&"cores": "Core",
	&"shards": "Shard",
	&"brass_scrap": "Brass Scrap",
	&"wax_seal": "Wax Seal",
	&"coins": "Brass",
}
## Cost ids in display order (anything else follows, sorted).
const COST_ORDER: Array[StringName] = [&"cores", &"shards", &"brass_scrap", &"wax_seal",
		&"coins"]


## Owned beats locked beats affordability: an owned upgrade is never shown
## as locked or unaffordable, and a locked one never as affordable.
static func row_state(upgrades: UpgradeState, wallet: Wallet, id: StringName) -> RowState:
	if upgrades.is_owned(id):
		return RowState.OWNED
	if not upgrades.is_unlocked(id):
		return RowState.LOCKED
	if upgrades.can_buy(id, wallet):
		return RowState.AVAILABLE
	return RowState.CANT_AFFORD


## The state as the row shows it. [param requires_name] is the display name
## of the upgrade a locked row needs.
static func state_text(state: RowState, requires_name: String = "") -> String:
	match state:
		RowState.AVAILABLE:
			return "available"
		RowState.CANT_AFFORD:
			return "can't afford"
		RowState.LOCKED:
			return "locked: needs %s" % requires_name if requires_name != "" else "locked"
	return "owned"


## A cost such as {cores: 1, brass_scrap: 2} as "1 Core, 2 Brass Scrap".
static func cost_text(cost: Dictionary) -> String:
	var keys: Array[StringName] = []
	for id: StringName in COST_ORDER:
		if cost.has(id):
			keys.append(id)
	var rest: Array[StringName] = []
	for key: Variant in cost:
		var id := StringName(key)
		if not keys.has(id):
			rest.append(id)
	rest.sort()
	keys.append_array(rest)
	var parts: PackedStringArray = []
	for id: StringName in keys:
		var amount: int = int(cost.get(id, cost.get(String(id), 0)))
		var item: String = String(COST_NAMES.get(id, String(id)))
		if amount != 1 and id in [&"cores", &"shards"]:
			item += "s"
		parts.append("%d %s" % [amount, item])
	return ", ".join(parts)
