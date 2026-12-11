class_name WorldMap
extends RefCounted
## Where everything is: the scene of each scene id and the scene and spawn
## marker of each Campfire. Slice 2 plan sections 3 and 4.1.
##
## A Campfire id is what the save stores ([member SaveData.respawn_campfire],
## [member SaveData.campfires_discovered]); a scene id is what
## SceneRouter.go_to takes. A test checks that every entry here exists in its
## scene.

const CAMP: StringName = &"camp"
const TEST_FIELD: StringName = &"test_field"
## Slice 3 systems test bed (plan section 5), reached from the F1 panel.
const LAB: StringName = &"lab"
## Where F1's Go to Lab puts the party.
const LAB_START_SPAWN: StringName = &"lab_start"
## The Tax Collector's arena inside the Great Tally (Slice 3 section 4.11).
## Until the Citadel greybox (chunk 16) its door is in the Lab Keep.
const GREAT_TALLY_WORKS: StringName = &"great_tally_works"
const TALLY_WORKS_DOOR_SPAWN: StringName = &"tally_works_door"

const CAMP_CAMPFIRE: StringName = &"camp"
const FIELD_CAMPFIRE: StringName = &"field"
const LAB_CAMPFIRE: StringName = &"lab"

## Scene id -> scene file.
const SCENES: Dictionary = {
	CAMP: "res://scenes/regions/camp_hub.tscn",
	TEST_FIELD: "res://scenes/regions/test_field.tscn",
	LAB: "res://scenes/lab.tscn",
	GREAT_TALLY_WORKS: "res://scenes/regions/citadel/great_tally_works.tscn",
}

## Scene id -> name shown to the player (Travel list, ledger).
const SCENE_NAMES: Dictionary = {
	CAMP: "Camp",
	TEST_FIELD: "Test Field",
	LAB: "Lab",
	GREAT_TALLY_WORKS: "Great Tally Works",
}

## Campfire id -> [scene id, spawn marker id, display name].
const CAMPFIRES: Dictionary = {
	CAMP_CAMPFIRE: [CAMP, &"camp_fire", "Camp Campfire"],
	FIELD_CAMPFIRE: [TEST_FIELD, &"field_fire", "Field Campfire"],
	LAB_CAMPFIRE: [LAB, &"lab_fire", "Lab Campfire"],
}


## Carriage stops (Slice 3 section 4.9, section 3 rule 7): stop id -> [scene
## id, spawn marker id, display name]. A stop's region is its scene id; the
## travel menu groups stops by it, in this order. Camp's stop is unlocked
## from New Game ([constant SaveData.CAMP_STOP]). The Citadel's seven come
## with its greybox (chunk 16).
const CAMP_STOP: StringName = &"camp"
const LAB_WEST_STOP: StringName = &"lab_west"
const LAB_EAST_STOP: StringName = &"lab_east"
const CARRIAGE_STOPS: Dictionary = {
	CAMP_STOP: [CAMP, &"camp_stop", "Camp"],
	LAB_WEST_STOP: [LAB, &"lab_west_stop", "Lab West"],
	LAB_EAST_STOP: [LAB, &"lab_east_stop", "Lab East"],
}

## Districts (Slice 3 section 3 rule 6, section 4.10): district id -> scene
## id. Each is a [District] node placed in that scene (a test checks both
## ways); the map shows a visited one by name. Ids are unique across the
## game, since the save keeps one list ([member SaveData.districts_visited]).
## F1's Visit all districts visits these. The Citadel's seven come with its
## greybox (chunk 16).
const DISTRICTS: Dictionary = {
	&"lab_yard": LAB,
	&"lab_street": LAB,
	&"lab_heights": LAB,
}

## The saved flag of every in-scene shortcut (Slice 3 section 4.9, 4.14):
## the Citadel's funicular and two lifts (placed in chunk 16) and the Lab's
## test lift. F1's Unlock all shortcuts sets these.
const SHORTCUT_FLAGS: Array[StringName] = [
	&"shortcut_funicular", &"shortcut_lift_a", &"shortcut_lift_b", &"shortcut_lab_lift",
]


## The carriage network on [param unlocked] (a save's own array, shared).
static func carriage_net(unlocked: Array[StringName]) -> CarriageNet:
	return CarriageNet.new(CARRIAGE_STOPS, unlocked, SCENE_NAMES)


static func has_carriage_stop(stop_id: StringName) -> bool:
	return CARRIAGE_STOPS.has(stop_id)


static func has_scene(scene_id: StringName) -> bool:
	return SCENES.has(scene_id)


static func scene_path(scene_id: StringName) -> String:
	return String(SCENES.get(scene_id, ""))


static func scene_name(scene_id: StringName) -> String:
	return String(SCENE_NAMES.get(scene_id, String(scene_id)))


static func has_campfire(campfire_id: StringName) -> bool:
	return CAMPFIRES.has(campfire_id)


static func campfire_scene(campfire_id: StringName) -> StringName:
	return (CAMPFIRES[campfire_id] as Array)[0] as StringName


static func campfire_spawn(campfire_id: StringName) -> StringName:
	return (CAMPFIRES[campfire_id] as Array)[1] as StringName


static func campfire_name(campfire_id: StringName) -> String:
	return String((CAMPFIRES[campfire_id] as Array)[2])
