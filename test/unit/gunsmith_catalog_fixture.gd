extends RefCounted
## The four Gunsmith upgrades from Slice 2 plan section 4.6 (at Slice 4.5's
## prices; no tiers, so the stall level gates none of them), built in code for
## the pure tests. Chunk 0's UpgradeCatalog.tres holds the same data.

const RICOCHET_2: StringName = &"gs_ricochet_2"
const RICOCHET_3: StringName = &"gs_ricochet_3"
const HEAVY_ROUNDS: StringName = &"gs_heavy_rounds"
const WIDE_VOLLEY: StringName = &"gs_wide_volley"

const MAX_BOUNCES: StringName = &"gunslinger.max_bounces"
const SHOT_DAMAGE: StringName = &"gunslinger.shot_damage"
const VOLLEY_COUNT: StringName = &"gunslinger.volley_count"
const VOLLEY_FAN: StringName = &"gunslinger.volley_fan_deg"
## Slice 4: the Flare Round's stat (0 until owned).
const FLARE_ROUND: StringName = &"gunslinger.flare_round"


static func catalog() -> Array[UpgradeSpec]:
	var list: Array[UpgradeSpec] = []
	list.append(UpgradeSpec.new(RICOCHET_2,
			{&"cores": 1, &"brass_scrap": 2, &"coins": 8},
			[StatMod.new(MAX_BOUNCES, 1.0)] as Array[StatMod]))
	list.append(UpgradeSpec.new(RICOCHET_3,
			{&"cores": 1, &"brass_scrap": 3, &"coins": 12},
			[StatMod.new(MAX_BOUNCES, 1.0)] as Array[StatMod], RICOCHET_2))
	list.append(UpgradeSpec.new(HEAVY_ROUNDS,
			{&"cores": 1, &"brass_scrap": 2, &"coins": 8},
			[StatMod.new(SHOT_DAMAGE, 0.0, 1.2)] as Array[StatMod]))
	list.append(UpgradeSpec.new(WIDE_VOLLEY,
			{&"cores": 1, &"wax_seal": 1, &"coins": 8},
			[StatMod.new(VOLLEY_COUNT, 2.0), StatMod.new(VOLLEY_FAN, 20.0)] as Array[StatMod],
			&"", true))
	return list


## Slice 1 base values for the upgradeable Gunslinger stats.
static func base_values() -> Dictionary:
	return {MAX_BOUNCES: 1.0, SHOT_DAMAGE: 10.0, VOLLEY_COUNT: 5.0, VOLLEY_FAN: 60.0,
		FLARE_ROUND: 0.0}


## A wallet that can afford everything in the catalog several times over.
static func rich_wallet() -> Wallet:
	var w := Wallet.new()
	w.add_cores(10)
	w.add_material(&"brass_scrap", 20)
	w.add_material(&"wax_seal", 5)
	w.add_coins(200)
	return w
