extends GdUnitTestSuite
## Slice 3 chunk 7, the input half of dialogue_test.gd (see docs/TESTING.md):
## the player is held still while the dialogue box is open.

const RIG: String = "res://scenes/player_rig.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)


func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	return p


func _open(p: Player) -> DialogueBox:
	var res: DialogueResource = DialogueBox.manager().create_resource_from_text(
		"~ start\nKettle: Hold still.\n=> END") as DialogueResource
	var box := DialogueBox.open_for(p, res, "start", DialogueContext.for_player(p, null))
	box.auto_step = false
	for i: int in 30:
		if not box.is_loading():
			break
		await get_tree().process_frame
	return box


func test_the_player_is_held_still_while_the_box_is_open() -> void:
	var p: Player = _rig()
	await _open(p)
	var before: Vector2 = p.global_position
	p.set_physics_process(true)
	Input.action_press(InputSetup.action("p1", "move_right"))
	for i: int in 5:
		await get_tree().physics_frame
	Input.action_release(InputSetup.action("p1", "move_right"))
	assert_vector(p.global_position).is_equal(before)


