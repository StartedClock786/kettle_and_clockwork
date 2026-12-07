class_name SaveData
extends RefCounted
## Everything that must survive a quit. Slice 2 plan section 4.8, version 2
## from Slice 3 plan section 4.14 (roster, party, quests, key items, stamps,
## carriage stops, districts, open flags).
##
## Session-only data (party HP, clusters cleared since the last rest, Runner
## escaped, failed challenges) is never here; GameState keeps it.
## [SaveCodec] converts this to and from the JSON file.

## The newest save format this build can read and the one it writes.
## Version 1 (Slice 2) saves load with the version 2 keys at their defaults
## and are written back as version 2 on the next save.
const VERSION: int = 2

const FLAG_GUNSMITH_RECRUITED: StringName = &"merchant_gunsmith_recruited"
const FLAG_FIRST_POOP_SEEN: StringName = &"first_poop_seen"
const FLAG_KETTLE_SPOT_SEEN: StringName = &"kettle_spot_seen"
## Flags with a New Game value other than "absent means false". Since
## Slice 3, [member flags] is an open dictionary: quest and world flags not
## listed here are kept too (Slice 3 plan section 2).
const DEFAULT_FLAGS: Dictionary = {
	FLAG_GUNSMITH_RECRUITED: true,
	FLAG_FIRST_POOP_SEEN: false,
	FLAG_KETTLE_SPOT_SEEN: false,
}
## Every material the wallet saves, in file order.
const MATERIAL_IDS: Array[StringName] = [Wallet.BRASS_SCRAP, Wallet.WAX_SEAL]
const CAMP_CAMPFIRE: StringName = &"camp"
## Camp's carriage stop, unlocked from New Game (Slice 3 section 4.9).
const CAMP_STOP: StringName = &"camp"
## The heroes every save has recruited (Slice 3 section 4.1).
const STARTER_HEROES: Array[StringName] = [&"brute", &"gunslinger"]
## Every hero a save may hold in its roster or party.
const HERO_IDS: Array[StringName] = [&"brute", &"gunslinger", &"vampire"]
## A party holds 1 or 2 heroes (1P, Slice 3 section 4.1).
const PARTY_MAX: int = 2
## The Appointment Slip's slots (Slice 3 section 4.10).
const STAMP_SLOTS: int = 3

var version: int = VERSION
var wallet: Wallet = Wallet.new()
var upgrades_owned: Array[StringName] = []
## Flag id (StringName) -> bool. Always holds every key of
## [constant DEFAULT_FLAGS], plus any other flag that has been set.
var flags: Dictionary = DEFAULT_FLAGS.duplicate()
var campfires_discovered: Array[StringName] = [CAMP_CAMPFIRE]
var respawn_campfire: StringName = CAMP_CAMPFIRE
## Region id (StringName) -> RegionState, only regions the save has visited.
var regions: Dictionary = {}
## Recruited heroes, starters first.
var roster: Array[StringName] = STARTER_HEROES.duplicate()
## The 1P party chosen at a Campfire, active hero first; always in the roster.
var party: Array[StringName] = STARTER_HEROES.duplicate()
## Quest id (StringName) -> {"stage": int, "done": bool}. QuestState
## (chunk 8) reads and writes it; only quests that have started are here.
var quests: Dictionary = {}
## Key items held (Appointment Slip, Foreclosure Seal).
var key_items: Array[StringName] = []
## Stamp source ids on the Appointment Slip, at most [constant STAMP_SLOTS].
var stamps: Array[StringName] = []
var carriage_stops_unlocked: Array[StringName] = [CAMP_STOP]
## Districts a player has entered, in the order first entered.
var districts_visited: Array[StringName] = []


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
