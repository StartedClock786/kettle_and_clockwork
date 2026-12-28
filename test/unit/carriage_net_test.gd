extends GdUnitTestSuite
## Slice 3 chunk 10 (plan section 4.9): CarriageNet, the pure carriage
## network. Unlocks are kept in the save's own array; the travel menu lists
## only unlocked stops, grouped by region with the current stop marked
## "(here)"; a trip only goes to another unlocked stop.

const STOPS: Dictionary = {
	&"camp": [&"camp", &"camp_stop", "Camp"],
	&"wharf": [&"citadel", &"wharf_stop", "Floodgate Wharf"],
	&"bakers": [&"citadel", &"bakers_stop", "Baker's Row"],
	&"keep": [&"citadel", &"keep_stop", "The Keep"],
}
const NAMES: Dictionary = {&"camp": "Camp", &"citadel": "Gilded Citadel"}


func _net(unlocked: Array[StringName]) -> CarriageNet:
	return CarriageNet.new(STOPS, unlocked, NAMES)


static func _texts(rows: Array[CarriageNet.Row]) -> Array[String]:
	var out: Array[String] = []
	for r: CarriageNet.Row in rows:
		out.append(("# " if r.header else "") + r.text)
	return out


func test_a_known_stop_unlocks_once() -> void:
	var net: CarriageNet = _net([&"camp"])
	assert_bool(net.is_unlocked(&"wharf")).is_false()
	assert_bool(net.unlock(&"wharf")).is_true()
	assert_bool(net.is_unlocked(&"wharf")).is_true()
	assert_bool(net.unlock(&"wharf")).is_false()
	assert_array(net.unlocked).is_equal([&"camp", &"wharf"])


func test_an_unknown_stop_never_unlocks() -> void:
	var net: CarriageNet = _net([&"camp"])
	assert_bool(net.unlock(&"atlantis")).is_false()
	assert_bool(net.is_unlocked(&"atlantis")).is_false()
	assert_array(net.unlocked).is_equal([&"camp"])


func test_unlocking_writes_the_shared_save_array() -> void:
	var data := SaveData.new()
	var net := CarriageNet.new(STOPS, data.carriage_stops_unlocked, NAMES)
	net.unlock(&"bakers")
	assert_array(data.carriage_stops_unlocked).is_equal([&"camp", &"bakers"])


func test_unlock_all_counts_only_new_stops() -> void:
	var net: CarriageNet = _net([&"camp", &"keep"])
	assert_int(net.unlock_all()).is_equal(2)
	assert_int(net.unlock_all()).is_equal(0)
	for id: StringName in STOPS:
		assert_bool(net.is_unlocked(id)).is_true()


func test_the_menu_lists_only_unlocked_stops_grouped_by_region() -> void:
	var net: CarriageNet = _net([&"camp", &"keep", &"wharf"])
	assert_array(_texts(net.menu_rows(&"wharf"))).is_equal([
		"# Camp", "Camp",
		"# Gilded Citadel", "The Keep", "Floodgate Wharf (here)",
	])


func test_the_menu_marks_only_the_current_stop_here() -> void:
	var net: CarriageNet = _net([&"camp", &"wharf"])
	var heres: Array[StringName] = []
	for r: CarriageNet.Row in net.menu_rows(&"camp"):
		if r.here:
			heres.append(r.stop_id)
	assert_array(heres).is_equal([&"camp"])


func test_a_region_with_no_unlocked_stop_has_no_heading() -> void:
	assert_array(_texts(_net([&"camp"]).menu_rows(&"camp"))).is_equal(["# Camp", "Camp (here)"])


func test_headings_carry_no_stop_and_stops_carry_their_id() -> void:
	var rows: Array[CarriageNet.Row] = _net([&"camp", &"bakers"]).menu_rows(&"camp")
	assert_bool(rows[0].header).is_true()
	assert_str(String(rows[0].stop_id)).is_empty()
	assert_str(String(rows[3].stop_id)).is_equal("bakers")


func test_a_region_without_a_name_shows_its_id() -> void:
	var net := CarriageNet.new(STOPS, [&"camp"] as Array[StringName], {})
	assert_str(net.menu_rows(&"camp")[0].text).is_equal("Camp")
	assert_str(net.region_name(&"briar_wood")).is_equal("Briar Wood")


func test_a_trip_goes_only_to_another_unlocked_stop() -> void:
	var net: CarriageNet = _net([&"camp", &"wharf"])
	assert_bool(net.can_travel(&"camp", &"wharf")).is_true()
	assert_bool(net.can_travel(&"wharf", &"wharf")).is_false()
	assert_bool(net.can_travel(&"camp", &"bakers")).is_false()
	assert_bool(net.can_travel(&"camp", &"atlantis")).is_false()


func test_a_stop_knows_its_scene_spawn_and_name() -> void:
	var net: CarriageNet = _net([])
	assert_str(String(net.region_of(&"bakers"))).is_equal("citadel")
	assert_str(String(net.spawn_of(&"bakers"))).is_equal("bakers_stop")
	assert_str(net.name_of(&"bakers")).is_equal("Baker's Row")


# --- in play: WorldMap and the save ---

func test_the_citadel_reads_from_the_keep_down_to_the_wharf() -> void:
	var net: CarriageNet = WorldMap.carriage_net([] as Array[StringName])
	net.unlock_all()
	var names: Array[String] = _texts(net.menu_rows(WorldMap.CAMP_STOP))
	assert_array(names.slice(names.find("# Gilded Citadel") + 1)).is_equal([
		"The Keep", "The Outer Ward", "Gilded Heights", "Bureau Terrace", "Garrison Steps",
		"Baker's Row", "Floodgate Wharf"])


func test_the_order_you_unlocked_stops_in_does_not_matter() -> void:
	assert_array(_texts(_net([&"keep", &"wharf", &"bakers"]).menu_rows(&"camp"))).is_equal(
		["# Gilded Citadel", "The Keep", "Baker's Row", "Floodgate Wharf"])


func test_a_new_save_has_only_camps_stop_unlocked() -> void:
	var net: CarriageNet = WorldMap.carriage_net(SaveData.new().carriage_stops_unlocked)
	assert_bool(net.is_unlocked(WorldMap.CAMP_STOP)).is_true()
	for id: StringName in WorldMap.CARRIAGE_STOPS:
		if id != WorldMap.CAMP_STOP:
			assert_bool(net.is_unlocked(id)).override_failure_message(String(id)).is_false()


func test_every_world_map_stop_is_in_a_known_scene() -> void:
	for id: StringName in WorldMap.CARRIAGE_STOPS:
		var info: Array = WorldMap.CARRIAGE_STOPS[id] as Array
		assert_bool(WorldMap.has_scene(info[0] as StringName)).override_failure_message(
			String(id)).is_true()


func test_world_map_groups_under_scene_names() -> void:
	var net: CarriageNet = WorldMap.carriage_net(
		[WorldMap.CAMP_STOP, WorldMap.LAB_EAST_STOP] as Array[StringName])
	assert_array(_texts(net.menu_rows(WorldMap.LAB_EAST_STOP))).is_equal(
		["# Camp", "Camp", "# Lab", "Lab East (here)"])


func test_every_shortcut_flag_is_listed_once() -> void:
	var seen: Dictionary = {}
	for id: StringName in WorldMap.SHORTCUT_FLAGS:
		assert_bool(seen.has(id)).is_false()
		seen[id] = true
	for id: StringName in [&"shortcut_funicular", &"shortcut_lift_a", &"shortcut_lift_b"]:
		assert_bool(seen.has(id)).override_failure_message(String(id)).is_true()


func test_every_real_stop_and_its_region_has_a_picture() -> void:
	for id: StringName in WorldMap.CARRIAGE_STOPS:
		var region: StringName = (WorldMap.CARRIAGE_STOPS[id] as Array)[0] as StringName
		if region == WorldMap.LAB:
			continue
		for path: String in [CarriageMenu.ART % ["stop", id], CarriageMenu.ART % ["region", region]]:
			assert_bool(ResourceLoader.exists(path, "Texture2D")).override_failure_message(path).is_true()
