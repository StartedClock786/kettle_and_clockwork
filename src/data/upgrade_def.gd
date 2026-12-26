class_name UpgradeDef
extends Resource
## One merchant upgrade, as data. Slice 2 plan section 4.6. Converts to the
## pure [UpgradeSpec] with [method to_spec], so src/core stays free of
## resources.

@export var id: StringName = &""
## Merchant that sells it, such as gunsmith.
@export var merchant: StringName = &""
@export var display_name: String = ""
@export var effect_text: String = ""
## Resource id to amount, in [Wallet] cost form (cores, shards, or a material
## id such as brass_scrap).
@export var cost: Dictionary = {}
## Upgrade id that must be owned first, or empty.
@export var requires: StringName = &""
## More upgrade ids that must all be owned first (Slice 4: the Flare Round
## needs all four earlier Gunsmith upgrades).
@export var requires_also: Array[StringName] = []
## Key items that must all be held. Until they are, the upgrade is not on
## the merchant's shelf at all (Slice 4: the Lamplighter's Formula puts the
## Flare Round on Gus's shelf).
@export var requires_items: Array[StringName] = []
@export var optional: bool = false
## Which level of the hero's move this is (Slice 4.5: the stall level that
## sells it is [method StallRules.level_for]).
@export var tier: UpgradeSpec.Tier = UpgradeSpec.Tier.L2
@export var effects: Array[StatModDef] = []


## The spec shares this cost, not a copy, so a price moved on the F1 panel
## counts at once (Slice 4.5 plan section 4.8).
func to_spec() -> UpgradeSpec:
	var mods: Array[StatMod] = []
	for e: StatModDef in effects:
		mods.append(e.to_mod())
	var spec := UpgradeSpec.new(id, cost, mods, requires, optional)
	spec.merchant = merchant
	spec.display_name = display_name
	spec.requires_also = requires_also.duplicate()
	spec.requires_items = requires_items.duplicate()
	spec.effect_text = effect_text
	spec.tier = tier
	return spec
