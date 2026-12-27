extends GdUnitTestSuite
## Slice 2 plan section 3, rule 2, and sections 4.1 and 4.8: the GameState
## service. Each test uses its own GameState on a temporary save directory;
## the real autoload and user:// are never touched.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")

var _dir: String


func before_test() -> void:
	_dir = create_temp_dir("game_state_%d" % Time.get_ticks_usec())


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _gs() -> Node:
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	return gs


func _store() -> SaveStore:
	return SaveStore.new(_dir)


func _counter(sig: Signal) -> Array[int]:
	var count: Array[int] = [0]
	sig.connect(func() -> void: count[0] += 1)
	return count


# --- New Game ---

func test_starts_outside_a_game() -> void:
	var gs: Node = _gs()
	assert_bool(gs.in_game).is_false()
	assert_bool(gs.has_save()).is_false()


func test_new_game_writes_a_fresh_save() -> void:
	var gs: Node = _gs()
	assert_int(gs.new_game()).is_equal(OK)
	assert_bool(gs.in_game).is_true()
	assert_bool(_store().exists()).is_true()
	assert_dict(SaveCodec.to_dict(_store().read().data)).is_equal(
		SaveCodec.to_dict(SaveData.new()))


func test_new_game_resets_kill_counts_and_shard_tallies() -> void:
	_store().write(SaveFixture.full_save())
	var gs: Node = _gs()
	gs.new_game()
	assert_int(gs.region(&"test_field").kill_count).is_equal(0)
	assert_int(gs.region(&"test_field").shards_dropped).is_equal(0)
	assert_int(gs.wallet().cores).is_equal(0)
	assert_array(gs.data.upgrades_owned).is_empty()
	var on_disk: SaveData = _store().read().data
	assert_bool(on_disk.has_region(&"test_field")).is_false()
	assert_int(on_disk.wallet.cores).is_equal(0)


func test_new_game_after_continue_resets_the_loaded_progress() -> void:
	_store().write(SaveFixture.full_save())
	var gs: Node = _gs()
	gs.continue_game()
	assert_int(gs.region(&"test_field").kill_count).is_equal(93)
	gs.new_game()
	assert_int(gs.region(&"test_field").kill_count).is_equal(0)
	assert_int(gs.region(&"test_field").shards_dropped).is_equal(0)
	assert_int(gs.wallet().cores).is_equal(0)
	assert_array(gs.upgrades.owned).is_empty()


func test_new_game_deletes_the_old_save_even_if_the_new_one_cannot_be_written() -> void:
	_store().write(SaveFixture.full_save())
	# A directory where the temp file should go makes the write fail.
	DirAccess.make_dir_absolute(_store().temp_path())
	var gs: Node = _gs()
	assert_int(gs.new_game()).is_not_equal(OK)
	assert_bool(_store().exists()).is_false()
	assert_int(gs.region(&"test_field").kill_count).is_equal(0)


func test_new_game_replaces_a_too_new_save() -> void:
	var d: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	d["version"] = SaveData.VERSION + 1
	SaveStoreTestHelper.write_raw(_store().path(), JSON.stringify(d))
	var gs: Node = _gs()
	gs.new_game()
	assert_bool(_store().read().is_ok()).is_true()


func test_new_game_clears_the_session() -> void:
	var gs: Node = _gs()
	gs.party_hp[0] = {&"brute": 10.0}
	gs.clusters_cleared[&"test_field"] = [&"1"]
	gs.runner_escaped[&"test_field"] = true
	gs.challenges_failed.append(&"test_field_c4")
	gs.new_game()
	assert_dict(gs.party_hp).is_empty()
	assert_dict(gs.clusters_cleared).is_empty()
	assert_dict(gs.runner_escaped).is_empty()
	assert_array(gs.challenges_failed).is_empty()


# --- Continue ---

func test_continue_restores_every_saved_field() -> void:
	_store().write(SaveFixture.full_save())
	var gs: Node = _gs()
	assert_bool(gs.continue_game()).is_true()
	assert_bool(gs.in_game).is_true()
	assert_dict(SaveCodec.to_dict(gs.data)).is_equal(SaveCodec.to_dict(SaveFixture.full_save()))


func test_continue_restores_owned_upgrades_into_the_upgrade_state() -> void:
	_store().write(SaveFixture.full_save())
	var gs: Node = _gs()
	gs.continue_game()
	assert_bool(gs.upgrades.is_owned(&"gs_ricochet_2")).is_true()
	assert_bool(gs.upgrades.is_owned(&"gs_heavy_rounds")).is_true()
	# Ricochet II is there; only the stall (level 1 in this save) is short.
	assert_int(gs.upgrades.missing_stall_level(&"gs_ricochet_3")).is_equal(2)
	gs.raise_stall(&"gunsmith")
	assert_bool(gs.upgrades.is_unlocked(&"gs_ricochet_3")).is_true()
	# Four Gunsmith upgrades, plus the Flare Round (Slice 4).
	assert_int(gs.upgrades.ids().size()).is_equal(5)


func test_unknown_upgrade_ids_are_dropped_on_load() -> void:
	var d: SaveData = SaveData.new()
	d.upgrades_owned = [&"gs_ricochet_2", &"no_such_upgrade"]
	_store().write(d)
	var gs: Node = _gs()
	gs.continue_game()
	assert_array(gs.data.upgrades_owned).is_equal([&"gs_ricochet_2"])


func test_continue_fails_without_a_save() -> void:
	var gs: Node = _gs()
	assert_bool(gs.continue_game()).is_false()
	assert_bool(gs.in_game).is_false()
	assert_int(gs.last_status).is_equal(SaveDecodeResult.Status.MISSING)


func test_continue_fails_on_a_corrupt_save_and_renames_it() -> void:
	SaveStoreTestHelper.write_raw(_store().path(), "garbage")
	var gs: Node = _gs()
	assert_bool(gs.continue_game()).is_false()
	assert_bool(gs.in_game).is_false()
	assert_int(gs.last_status).is_equal(SaveDecodeResult.Status.CORRUPT)
	assert_bool(FileAccess.file_exists(_store().corrupt_path())).is_true()


func test_too_new_save_is_refused_and_never_overwritten() -> void:
	var d: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	d["version"] = SaveData.VERSION + 3
	var text: String = JSON.stringify(d)
	SaveStoreTestHelper.write_raw(_store().path(), text)
	var gs: Node = _gs()
	assert_bool(gs.continue_game()).is_false()
	assert_int(gs.last_status).is_equal(SaveDecodeResult.Status.TOO_NEW)
	assert_int(gs.refused_version).is_equal(SaveData.VERSION + 3)
	# Neither a save call nor quitting writes over it.
	assert_int(gs.save()).is_equal(ERR_UNCONFIGURED)
	gs.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_str(FileAccess.get_file_as_string(_store().path())).is_equal(text)


func test_continue_clears_the_session() -> void:
	_store().write(SaveData.new())
	var gs: Node = _gs()
	gs.clusters_cleared[&"test_field"] = [&"3"]
	gs.continue_game()
	assert_dict(gs.clusters_cleared).is_empty()


func test_probe_reports_without_starting_a_game() -> void:
	var gs: Node = _gs()
	assert_int(gs.probe()).is_equal(SaveDecodeResult.Status.MISSING)
	assert_bool(gs.can_continue()).is_false()
	_store().write(SaveData.new())
	assert_int(gs.probe()).is_equal(SaveDecodeResult.Status.OK)
	assert_bool(gs.can_continue()).is_true()
	assert_bool(gs.in_game).is_false()


# --- saving ---

func test_save_writes_the_live_data() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.region(&"test_field").kill_count = 17
	gs.region(&"test_field").shards_dropped = 12
	gs.add_shards(4)
	assert_int(gs.save()).is_equal(OK)
	var back: SaveData = _store().read().data
	assert_int(back.region(&"test_field").kill_count).is_equal(17)
	assert_int(back.region(&"test_field").shards_dropped).is_equal(12)
	assert_int(back.wallet.shards).is_equal(4)


func test_save_outside_a_game_writes_nothing() -> void:
	var gs: Node = _gs()
	assert_int(gs.save()).is_equal(ERR_UNCONFIGURED)
	assert_bool(_store().exists()).is_false()


func test_quit_saves_during_a_game() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.add_cores(2)
	gs.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_int(_store().read().data.wallet.cores).is_equal(2)


func test_quit_outside_a_game_writes_nothing() -> void:
	var gs: Node = _gs()
	gs.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_bool(_store().exists()).is_false()


func test_end_game_stops_saving() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.end_game()
	gs.add_cores(5)
	gs.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_int(_store().read().data.wallet.cores).is_equal(0)


func test_session_data_is_never_saved() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.party_hp[0] = {&"brute": 1.0}
	gs.clusters_cleared[&"test_field"] = [&"1"]
	gs.runner_escaped[&"test_field"] = true
	gs.challenges_failed.append(&"test_field_c4")
	gs.save()
	var text: String = FileAccess.get_file_as_string(_store().path())
	assert_str(text).not_contains("party_hp")
	assert_str(text).not_contains("escaped")
	assert_str(text).not_contains("failed")
	var fresh: Node = _gs()
	fresh.continue_game()
	assert_dict(fresh.clusters_cleared).is_empty()
	assert_array(fresh.data.region(&"test_field").clusters_first_cleared).is_empty()


func test_new_game_then_continue_in_a_new_instance_lands_on_the_same_save() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.region(&"test_field").kill_count = 5
	gs.add_material(Wallet.BRASS_SCRAP, 2)
	gs.save()
	var later: Node = _gs()
	assert_bool(later.continue_game()).is_true()
	assert_str(String(later.data.respawn_campfire)).is_equal("camp")
	assert_int(later.region(&"test_field").kill_count).is_equal(5)
	assert_int(later.wallet().material(Wallet.BRASS_SCRAP)).is_equal(2)


# --- wallet, upgrades and signals ---

func test_wallet_changes_emit_wallet_changed() -> void:
	var gs: Node = _gs()
	gs.new_game()
	var count: Array[int] = _counter(gs.wallet_changed)
	assert_int(gs.add_shards(12)).is_equal(1)
	gs.add_cores(1)
	gs.add_material(Wallet.WAX_SEAL, 1)
	assert_int(count[0]).is_equal(3)
	assert_int(gs.wallet().cores).is_equal(2)
	assert_int(gs.wallet().shards).is_equal(2)
	gs.add_shards(0)
	gs.add_cores(0)
	assert_int(count[0]).is_equal(3)


func test_buy_upgrade_spends_records_saves_and_emits() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.add_cores(1)
	gs.add_material(Wallet.BRASS_SCRAP, 2)
	gs.add_coins(8)
	var wallet_count: Array[int] = _counter(gs.wallet_changed)
	var upgrade_count: Array[int] = _counter(gs.upgrades_changed)
	assert_bool(gs.buy_upgrade(&"gs_ricochet_2")).is_true()
	assert_int(gs.wallet().cores).is_equal(0)
	assert_int(gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(0)
	assert_array(gs.data.upgrades_owned).is_equal([&"gs_ricochet_2"])
	assert_int(wallet_count[0]).is_equal(1)
	assert_int(upgrade_count[0]).is_equal(1)
	assert_array(_store().read().data.upgrades_owned).is_equal([&"gs_ricochet_2"])


func test_failed_buy_changes_nothing() -> void:
	var gs: Node = _gs()
	gs.new_game()
	var upgrade_count: Array[int] = _counter(gs.upgrades_changed)
	assert_bool(gs.buy_upgrade(&"gs_ricochet_2")).is_false()
	assert_bool(gs.buy_upgrade(&"gs_ricochet_3")).is_false()
	assert_int(upgrade_count[0]).is_equal(0)
	assert_array(gs.data.upgrades_owned).is_empty()


func test_starting_a_game_emits_both_signals() -> void:
	var gs: Node = _gs()
	var wallet_count: Array[int] = _counter(gs.wallet_changed)
	var upgrade_count: Array[int] = _counter(gs.upgrades_changed)
	gs.new_game()
	assert_int(wallet_count[0]).is_equal(1)
	assert_int(upgrade_count[0]).is_equal(1)


func test_region_is_created_on_first_use_and_shared() -> void:
	var gs: Node = _gs()
	gs.new_game()
	assert_bool(gs.data.has_region(&"test_field")).is_false()
	gs.region(&"test_field").record_kill()
	assert_int(gs.data.region(&"test_field").kill_count).is_equal(1)


# --- rng ---

func test_rng_can_be_replaced() -> void:
	var gs: Node = _gs()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	gs.set_rng(rng)
	assert_object(gs.rng).is_same(rng)


func test_two_launches_get_different_seeds() -> void:
	assert_int(_gs().rng.seed).is_not_equal(_gs().rng.seed)


# --- the autoload ---

func test_game_state_is_an_autoload_after_tuning() -> void:
	var text: String = FileAccess.get_file_as_string("res://project.godot")
	var tuning_at: int = text.find("Tuning=\"*res://src/autoload/tuning.gd\"")
	var gs_at: int = text.find("GameState=\"*res://src/autoload/game_state.gd\"")
	assert_int(tuning_at).is_greater(-1)
	assert_int(gs_at).is_greater(tuning_at)
	assert_object(get_tree().root.get_node_or_null(^"GameState")).is_not_null()


func test_the_autoload_uses_the_real_slot_and_is_not_in_a_game() -> void:
	var gs: Node = get_tree().root.get_node(^"GameState")
	assert_str(gs.store.path()).is_equal("user://save_slot_1.json")
	assert_bool(gs.in_game).is_false()


# --- clusters (chunk 6) ---

func test_clear_cluster_pays_one_brass_scrap_the_first_time_and_saves() -> void:
	var gs: Node = _gs()
	gs.new_game()
	var changed: Array[int] = _counter(gs.wallet_changed)
	assert_bool(gs.clear_cluster(&"test_field", &"3")).is_true()
	assert_int(gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(1)
	assert_int(changed[0]).is_equal(1)
	var disk: SaveData = _store().read().data
	assert_int(disk.wallet.material(Wallet.BRASS_SCRAP)).is_equal(1)
	assert_array(disk.region(&"test_field").clusters_first_cleared).contains_exactly([&"3"])


func test_clear_cluster_never_pays_twice_in_one_save() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.clear_cluster(&"test_field", &"3")
	gs.rest_at(&"field", &"test_field")
	assert_bool(gs.clear_cluster(&"test_field", &"3")).is_false()
	gs.continue_game()
	assert_bool(gs.clear_cluster(&"test_field", &"3")).is_false()
	assert_int(gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_clear_cluster_keeps_the_cluster_cleared_for_the_session_only() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.clear_cluster(&"test_field", &"3")
	assert_bool(gs.is_cluster_cleared(&"test_field", &"3")).is_true()
	assert_bool(gs.is_cluster_cleared(&"test_field", &"4")).is_false()
	assert_bool(gs.is_cluster_cleared(&"camp", &"3")).is_false()
	# A rest in another region keeps it; a rest in its own region ends it.
	gs.rest_at(&"lab", &"lab")
	assert_bool(gs.is_cluster_cleared(&"test_field", &"3")).is_true()
	gs.rest_at(&"field", &"test_field")
	assert_bool(gs.is_cluster_cleared(&"test_field", &"3")).is_false()
	# A rest in camp ends it in every region (user, 26 Dec 2026).
	gs.clear_cluster(&"test_field", &"3")
	gs.rest_at(&"camp", &"camp")
	assert_bool(gs.is_cluster_cleared(&"test_field", &"3")).is_false()
	# Clearing it again after the rest keeps it cleared again (no second pay).
	gs.clear_cluster(&"test_field", &"3")
	assert_bool(gs.is_cluster_cleared(&"test_field", &"3")).is_true()
	gs.continue_game()
	assert_bool(gs.is_cluster_cleared(&"test_field", &"3")).is_false()


func test_clear_cluster_does_not_list_a_cluster_twice_in_the_session() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.clear_cluster(&"test_field", &"3")
	gs.clear_cluster(&"test_field", &"3")
	assert_array(gs.clusters_cleared[&"test_field"]).contains_exactly([&"3"])


# --- the followed quest (Slice 5.5 plan section 2 rows 8 and 14) ---

func test_following_a_quest_is_saved_at_once_and_survives_continue() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.quest_event(QuestStageDef.Objective.TALK, &"edmund")
	assert_str(String(gs.quests.followed())).is_equal("quest_collateral")
	gs.quest_event(QuestStageDef.Objective.TALK, &"pendleworth")
	assert_bool(gs.follow_quest(&"quest_pending_deceased")).is_true()
	assert_str(String(_store().read().data.quest_followed)).is_equal("quest_pending_deceased")
	assert_bool(gs.follow_quest(&"quest_light_tax")).is_false()
	var later: Node = _gs()
	later.continue_game()
	assert_str(String(later.quests.followed())).is_equal("quest_pending_deceased")
