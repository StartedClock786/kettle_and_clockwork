class_name SaveData
extends RefCounted
## Everything that must survive a quit. Slice 2 plan section 4.8, version 2
## from Slice 3 plan section 4.14 (roster, party, quests, key items, stamps,
## carriage stops, districts, open flags), version 3 from Slice 4 plan
## section 4.12 (the phase, caches opened, poops dropped, quest counters,
## and Tobin's kill per region), version 4 from Slice 4.5 plan section 4.9
## (coins, stall and Campfire levels, tonics, salts, what lasts until the
## next rest, the lasting upgrades per region, gag items), version 5 from the
## Eel Lady Plan (how far she has come, [EelLady]), version 6 from the Mud Kid
## Plan (how far he has come, his glint and his IOU, [MudKid]).
##
## Session-only data (party HP, clusters cleared since the last rest, Runner
## escaped, failed challenges) is never here; GameState keeps it.
## [SaveCodec] converts this to and from the JSON file.

## The newest save format this build can read and the one it writes.
## Older saves load with the newer keys at their defaults (and the Slice 4
## migration, [SaveCodec]) and are written back as this version on the next
## save.
const VERSION: int = 6

## The two phases (Slice 4 plan section 4.1). New Game starts at day.
const PHASE_DAY: StringName = &"day"
const PHASE_NIGHT: StringName = &"night"
const PHASES: Array[StringName] = [PHASE_DAY, PHASE_NIGHT]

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
## The merchants with a stall level (Slice 4.5).
const MERCHANTS: Array[StringName] = [&"gunsmith"]
## The regions that sell the lasting upgrades (Certificate of Health, Purse
## Extension, soup pot), one of each. Later regions join as they are built.
const UPGRADE_REGIONS: Array[StringName] = [&"citadel"]
## The most tonics a save holds.
const TONICS_MAX: int = 3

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
## Version 3 (Slice 4). The phase, save-wide: changed only by a Rest.
var time_phase: StringName = PHASE_DAY
## Cache ids opened, in the order opened (CacheCatalog).
var caches_opened: Array[StringName] = []
## Poops dropped this save, every region (Over Quota's invoice).
var poops_dropped: int = 0
## Counter id (StringName) -> whole number, for COUNT quest objectives and
## quest state such as Pending Deceased's ticket number.
var counters: Dictionary = {}
## Version 4 (Slice 4.5). Merchant id (StringName) -> stall level, 1 to 3;
## a merchant not listed is at level 1.
var stall_levels: Dictionary = {}
## The level every Campfire shares, 1 to 3.
var campfire_level: int = CampLevels.FIRST
## Tonics and Smelling Salts carried, save-wide.
var tonics: int = 0
var salts: int = 0
## What was used since the last rest ([ConsumableRules]: soup, candle).
var until_rest: Array[StringName] = []
## Region ids whose Certificate of Health, Purse Extension and soup pot are
## bought. Lists, so none ever counts twice.
var health_certificates: Array[StringName] = []
var purse_extensions: Array[StringName] = []
var soup_pots: Array[StringName] = []
## Gag items bought ([GagItems]).
var gags_owned: Array[StringName] = []
## Version 5 (Eel Lady Plan). Where she is on her trip is never saved.
var eel_lady: EelLady = EelLady.new()
## Version 6 (Mud Kid Plan). Where he is on his round is never saved.
var mud_kid: MudKid = MudKid.new()
## Slice 5.5: the quest the player follows, or empty. An added key, so the
## version stays 4: a save without it reads as "nothing chosen", and
## [QuestRules] then picks one.
var quest_followed: StringName = &""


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


## A quest counter's value; 0 when never set.
func counter(id: StringName) -> int:
	return int(counters.get(id, 0))


func set_counter(id: StringName, value: int) -> void:
	counters[id] = maxi(value, 0)


## The stall level of [param merchant] at camp.
func stall_level(merchant: StringName) -> int:
	return StallRules.clamped(int(stall_levels.get(merchant, StallRules.FIRST)))


func set_stall_level(merchant: StringName, level: int) -> void:
	stall_levels[merchant] = StallRules.clamped(level)


## Records a Campfire as discovered. Returns true the first time.
func discover_campfire(campfire_id: StringName) -> bool:
	if campfires_discovered.has(campfire_id):
		return false
	campfires_discovered.append(campfire_id)
	return true
