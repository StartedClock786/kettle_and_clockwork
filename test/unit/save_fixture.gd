class_name SaveFixture
extends RefCounted
## Shared save fixtures for the save tests (Slice 2, and the Slice 3
## version 2 keys).

## A version 1 save as Slice 2 wrote it, with every Slice 2 field away from
## its default (the same values as [method full_save]).
const SLICE2_V1_SAVE: String = "res://test/fixtures/slice2_save_v1.json"


## A save with every field away from its New Game default.
static func full_save() -> SaveData:
	var d := SaveData.new()
	d.wallet.add_shards(7)
	d.wallet.add_cores(3)
	d.wallet.add_material(Wallet.BRASS_SCRAP, 5)
	d.wallet.add_material(Wallet.WAX_SEAL, 2)
	d.upgrades_owned = [&"gs_ricochet_2", &"gs_heavy_rounds"]
	d.set_flag(SaveData.FLAG_GUNSMITH_RECRUITED, false)
	d.set_flag(SaveData.FLAG_FIRST_POOP_SEEN, true)
	d.set_flag(SaveData.FLAG_KETTLE_SPOT_SEEN, true)
	d.discover_campfire(&"field")
	d.respawn_campfire = &"field"
	var r: RegionState = d.region(&"test_field")
	r.kill_count = 93
	r.shards_dropped = 51
	r.bark_fired = true
	r.runner_caught = true
	r.clusters_first_cleared = [&"1", &"4", &"8"]
	r.challenges_completed = [&"test_field_c4"]
	var r2: RegionState = d.region(&"castle_outskirts")
	r2.kill_count = 4
	r2.shards_dropped = 3
	add_slice3(d)
	return d


## Sets every version 2 (Slice 3) field away from its New Game default.
static func add_slice3(d: SaveData) -> void:
	d.set_flag(&"hero_vampire_recruited", true)
	d.set_flag(&"appointment_kept", false)
	d.roster = [&"brute", &"gunslinger", &"vampire"]
	d.party = [&"vampire", &"brute"]
	d.quests = {
		&"quest_vampire_rescue": {"stage": 4, "done": true},
		&"quest_notary_test": {"stage": 1, "done": false},
	}
	d.key_items = [&"appointment_slip"]
	d.stamps = [&"notary_market", &"notary_docks"]
	d.carriage_stops_unlocked = [&"camp", &"outskirts_gate", &"market"]
	d.districts_visited = [&"gate_ward", &"market"]


## [param d] as loading it from an older file leaves it (Slice 4 plan
## section 4.12, SaveMigration): stand-in stamps swapped, notary quests
## dropped, and, after a first poop, one poop counted and Horace due.
static func migrated_to_v3(d: SaveData) -> SaveData:
	SaveMigration.migrate(d, 2)
	return d


## The Slice 2 part of [method full_save] only, as a Slice 2 save held it.
static func slice2_save() -> SaveData:
	var d: SaveData = full_save()
	var fresh := SaveData.new()
	for id: Variant in d.flags.keys():
		if not SaveData.DEFAULT_FLAGS.has(id):
			d.flags.erase(id)
	d.roster = fresh.roster
	d.party = fresh.party
	d.quests = {}
	d.key_items = []
	d.stamps = []
	d.carriage_stops_unlocked = fresh.carriage_stops_unlocked
	d.districts_visited = []
	return d
