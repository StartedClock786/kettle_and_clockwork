class_name SoupPot
extends Area2D
## The soup pot in front of the Mess Hall (Slice 4.5 plan section 4.6). Until
## the Mess Cook has been paid to set it up, only an empty hook and a sign
## stand here and there is nothing to use. Then the pot hangs for good, and
## Interact opens its [BrassShop]: Regulation Soup, one bowl per rest.
## Whether it is set up is read from the save every frame, so it is there as
## soon as the party steps outside.

const PENDING_SIGN: String = "SOUP POT PENDING.\nFUNDS REQUIRED."
const PROMPT: String = "Soup"
const PROMPT_RADIUS: float = 56.0

var _sign: Label
var _prompt: Label
var _drawn: bool = false


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = 18.0
		shape.shape = circle
		add_child(shape)
	_sign = _label("Sign", PENDING_SIGN, Vector2(-60, 8), 10)
	_prompt = _label("Prompt", PROMPT, Vector2(-60, -58), 11)
	_prompt.z_index = 20  # over the hero standing in front of it
	refresh()


## The region whose pot this is.
func region_id() -> StringName:
	var region: Region = Region.of(self)
	return region.region_id if region != null else &""


## True once the pot is paid for.
func is_set_up() -> bool:
	var gs: Node = _game_state()
	return gs != null and (gs.data as SaveData).soup_pots.has(region_id())


## Called by a player's interact sensor. Null while there is no pot.
func interact(player: Player) -> BrassShop:
	if not is_set_up():
		return null
	return BrassShop.open_for(player, BrassGoods.display_name(BrassGoods.POT),
		BrassGoods.POT_GOODS, region_id(), _game_state())


## Shows the pot or the sign, and the prompt to a free player nearby.
func refresh() -> void:
	var up: bool = is_set_up()
	_sign.visible = not up
	if up and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not up and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	_prompt.visible = up and _player_near()
	if up != _drawn:
		_drawn = up
		queue_redraw()


func _process(_delta: float) -> void:
	refresh()


func _player_near() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and not p.has_modal() \
				and p.global_position.distance_to(global_position) <= PROMPT_RADIUS:
			return true
	return false


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _label(p_name: String, text: String, at: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.name = p_name
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(120, 0)
	l.position = at
	l.add_theme_font_size_override(&"font_size", font_size)
	add_child(l)
	return l


func _draw() -> void:
	# Placeholder: a post with a hook; the pot and its steam once paid for.
	var wood := Color(0.4, 0.28, 0.16)
	var iron := Color(0.25, 0.25, 0.28)
	draw_line(Vector2(-16, 4), Vector2(-16, -40), wood, 4.0)
	draw_line(Vector2(-16, -38), Vector2(6, -38), wood, 3.0)
	draw_arc(Vector2(4, -32), 4.0, -PI * 0.5, PI * 0.7, 8, iron, 2.0)
	if _drawn:
		draw_circle(Vector2(4, -14), 12.0, iron)
		draw_rect(Rect2(-9, -26, 26, 4), iron.lightened(0.2))
		draw_line(Vector2(4, -28), Vector2(4, -26), iron, 2.0)
		draw_arc(Vector2(0, -32), 3.0, 0.0, PI, 6, Color(1, 1, 1, 0.5), 1.0)
