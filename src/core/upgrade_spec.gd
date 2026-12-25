class_name UpgradeSpec
extends RefCounted
## The pure description of one merchant upgrade. Slice 2 plan section 4.6.
## Chunk 0's UpgradeCatalog resource is turned into these for [UpgradeState].

## A move's level (Hero Moves doc): bought levels 2 and 3, and the master
## that a quest unlocks. The merchant's stall level gates it ([StallRules]).
enum Tier { L2, L3, MASTER }

var id: StringName = &""
## Merchant that sells it, such as gunsmith.
var merchant: StringName = &""
var display_name: String = ""
var effect_text: String = ""
## Resource id to amount, in [Wallet] cost form.
var cost: Dictionary = {}
## Upgrade id that must be owned first, or empty.
var requires: StringName = &""
## More upgrade ids that must all be owned first (Slice 4).
var requires_also: Array[StringName] = []
## Key items that must all be held; until then it is not on the shelf.
var requires_items: Array[StringName] = []
var optional: bool = false
var tier: Tier = Tier.L2
var effects: Array[StatMod] = []


func _init(p_id: StringName = &"", p_cost: Dictionary = {},
		p_effects: Array[StatMod] = [], p_requires: StringName = &"",
		p_optional: bool = false) -> void:
	id = p_id
	cost = p_cost
	effects = p_effects
	requires = p_requires
	optional = p_optional
