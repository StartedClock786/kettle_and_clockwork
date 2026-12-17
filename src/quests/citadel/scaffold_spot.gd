class_name ScaffoldSpot
extends Area2D
## One of the scaffold's four spots in *Off With His Head*'s show (Slice 4
## plan section 4.8 quest 3): the trapdoor, Fennick, the basket (the
## cabbage) and the block (the jam). One Interact each, in that order,
## while Crackwell reads her clipboard ([ScaffoldShow.act]). Reachable only
## while the show runs; its prompt names the action.

const RADIUS: float = 20.0
const PROMPTS: Dictionary = {
	&"trapdoor": "Open trapdoor",
	&"fennick": "Drop Fennick",
	&"cabbage": "Swap in cabbage",
	&"jam": "Splash jam",
}

## The action done here (a [ClipboardWatch] action).
@export var action: StringName = &"trapdoor"

var _prompt: Label


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"scaffold_spots")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.text = prompt_text()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(90, 0)
	_prompt.position = Vector2(-45, 18)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.hide()
	add_child(_prompt)
	refresh()


func prompt_text() -> String:
	return String(PROMPTS.get(action, "?"))


func is_prompt_showing() -> bool:
	return _prompt.visible


## True while the show runs (Interact reaches it).
func is_open() -> bool:
	var show: ScaffoldShow = _show()
	return show != null and show.is_running()


func refresh() -> void:
	var on: bool = is_open()
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	_update_prompt(on)


## Called by a player's interact sensor. Returns the result.
func interact(player: Player) -> ClipboardWatch.Result:
	var show: ScaffoldShow = _show()
	if show == null:
		return ClipboardWatch.Result.UNKNOWN
	var result: ClipboardWatch.Result = show.act(player, action)
	refresh()
	return result


func _process(_delta: float) -> void:
	refresh()


func _update_prompt(open: bool) -> void:
	var near: bool = false
	if open and is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"players"):
			var p: Player = node as Player
			if p != null and not p.has_modal() \
					and p.global_position.distance_to(global_position) <= RADIUS * 2.5:
				near = true
				break
	_prompt.visible = near


func _show() -> ScaffoldShow:
	return get_parent() as ScaffoldShow
