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

const CAMP_CAMPFIRE: StringName = &"camp"
const FIELD_CAMPFIRE: StringName = &"field"
const LAB_CAMPFIRE: StringName = &"lab"

## Scene id -> scene file.
const SCENES: Dictionary = {
	CAMP: "res://scenes/regions/camp_hub.tscn",
	TEST_FIELD: "res://scenes/regions/test_field.tscn",
	LAB: "res://scenes/lab.tscn",
}

## Scene id -> name shown to the player (Travel list, ledger).
const SCENE_NAMES: Dictionary = {
	CAMP: "Camp",
	TEST_FIELD: "Test Field",
	LAB: "Lab",
}

## Campfire id -> [scene id, spawn marker id, display name].
const CAMPFIRES: Dictionary = {
	CAMP_CAMPFIRE: [CAMP, &"camp_fire", "Camp Campfire"],
	FIELD_CAMPFIRE: [TEST_FIELD, &"field_fire", "Field Campfire"],
	LAB_CAMPFIRE: [LAB, &"lab_fire", "Lab Campfire"],
}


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
