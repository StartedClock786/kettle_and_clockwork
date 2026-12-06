class_name UpgradeSpec
extends RefCounted
## The pure description of one merchant upgrade. Slice 2 plan section 4.6.
## Chunk 0's UpgradeCatalog resource is turned into these for [UpgradeState].

var id: StringName = &""
var display_name: String = ""
var effect_text: String = ""
## Resource id to amount, in [Wallet] cost form.
var cost: Dictionary = {}
## Upgrade id that must be owned first, or empty.
var requires: StringName = &""
var optional: bool = false
var effects: Array[StatMod] = []


func _init(p_id: StringName = &"", p_cost: Dictionary = {},
		p_effects: Array[StatMod] = [], p_requires: StringName = &"",
		p_optional: bool = false) -> void:
	id = p_id
	cost = p_cost
	effects = p_effects
	requires = p_requires
	optional = p_optional
