class_name SaveFixture
extends RefCounted
## Shared save fixtures for the Slice 2 save tests.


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
	d.discover_campfire(&"test_field")
	d.respawn_campfire = &"test_field"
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
	return d
