class_name SaveData
extends RefCounted
## Everything that must survive a quit. Slice 2 plan section 4.8.
##
## Session-only data (party HP, clusters cleared since the last rest, Runner
## escaped, failed challenges) is never here; GameState keeps it.
## [SaveCodec] converts this to and from the JSON file.

## The newest save format this build can read and the one it writes.
const VERSION: int = 1

const FLAG_GUNSMITH_RECRUITED: StringName = &"merchant_gunsmith_recruited"
const FLAG_FIRST_POOP_SEEN: StringName = &"first_poop_seen"
const FLAG_KETTLE_SPOT_SEEN: StringName = &"kettle_spot_seen"
## Every known flag and its New Game value. Slice 3's Gunsmith rescue quest
## will default the Gunsmith flag to false (plan section 2).
const DEFAULT_FLAGS: Dictionary = {
	FLAG_GUNSMITH_RECRUITED: true,
	FLAG_FIRST_POOP_SEEN: false,
	FLAG_KETTLE_SPOT_SEEN: false,
}
## Every material the wallet saves, in file order.
const MATERIAL_IDS: Array[StringName] = [Wallet.BRASS_SCRAP, Wallet.WAX_SEAL]
const CAMP_CAMPFIRE: StringName = &"camp"

var version: int = VERSION
var wallet: Wallet = Wallet.new()
var upgrades_owned: Array[StringName] = []
## Flag id (StringName) -> bool. Always holds every key of [constant DEFAULT_FLAGS].
var flags: Dictionary = DEFAULT_FLAGS.duplicate()
var campfires_discovered: Array[StringName] = [CAMP_CAMPFIRE]
var respawn_campfire: StringName = CAMP_CAMPFIRE
## Region id (StringName) -> RegionState, only regions the save has visited.
var regions: Dictionary = {}


## The region's saved state, created on first use (that is what makes a
## region "visited" for the ledger).
func region(region_id: StringName) -> RegionState:
	if not regions.has(region_id):
		regions[region_id] = RegionState.new(region_id)
	return regions[region_id] as RegionState


func has_region(region_id: StringName) -> bool:
	return regions.has(region_id)


## Region ids in the order they were first visited.
func region_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in regions:
		out.append(id)
	return out


func flag(id: StringName) -> bool:
	return bool(flags.get(id, DEFAULT_FLAGS.get(id, false)))


func set_flag(id: StringName, value: bool) -> void:
	flags[id] = value


## Records a Campfire as discovered. Returns true the first time.
func discover_campfire(campfire_id: StringName) -> bool:
	if campfires_discovered.has(campfire_id):
		return false
	campfires_discovered.append(campfire_id)
	return true
