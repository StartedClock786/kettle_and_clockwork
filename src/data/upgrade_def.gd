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
@export var optional: bool = false
@export var effects: Array[StatModDef] = []


func to_spec() -> UpgradeSpec:
	var mods: Array[StatMod] = []
	for e: StatModDef in effects:
		mods.append(e.to_mod())
	var spec := UpgradeSpec.new(id, cost.duplicate(), mods, requires, optional)
	spec.display_name = display_name
	spec.effect_text = effect_text
	return spec
