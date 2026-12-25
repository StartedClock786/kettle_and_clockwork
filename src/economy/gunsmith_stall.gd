class_name GunsmithStall
extends Area2D
## The Gunsmith's stall in the Camp Hub. Slice 2 plan sections 4.1 and 4.6.
## Interact opens that player's [GunsmithShop]. The Gunsmith is there while
## the save flag [constant SaveData.FLAG_GUNSMITH_RECRUITED] is set (true by
## default in Slice 2; Slice 3's rescue quest will start it false). Without
## him the stall is empty and Interact shows a short line instead.
##
## It looks a little grander per stall level (Slice 4.5): level 2 adds a
## striped awning and a lamp, level 3 brass trim and a rack of pistols.

const EMPTY_LINE: String = "An empty stall. Whoever worked here left in a hurry."

## Null = the GameState of the region (or the autoload); tests inject.
var game_state: Node = null

var _label: Label
var _drawn_level: int = 0


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"interactables")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(72, 40)
		shape.shape = rect
		add_child(shape)
	_label = Label.new()
	_label.name = "Sign"
	_label.text = "GUNSMITH"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(120, 0)
	_label.position = Vector2(-60, -64)
	_label.add_theme_font_size_override(&"font_size", 12)
	add_child(_label)
	# Slice 4 (Light Tax): Gus with a word for the party, beside the counter,
	# only while he has one (GusWord). The stall stays the shop.
	if get_node_or_null(^"GusWord") == null:
		var word := GusWord.new()
		word.name = "GusWord"
		add_child(word)


## True while the Gunsmith is at his stall (save flag).
func is_open() -> bool:
	var gs: Node = _game_state()
	return gs != null and gs.data.flag(SaveData.FLAG_GUNSMITH_RECRUITED)


## The stall's level, 1 to 3; 1 while nobody works here.
func level() -> int:
	return _game_state().data.stall_level(GunsmithShop.MERCHANT) if is_open() \
			else StallRules.FIRST


func _process(_delta: float) -> void:
	if level() != _drawn_level:
		queue_redraw()


## Called by a player's interact sensor. Returns the shop, or null when the
## stall is empty.
func interact(player: Player) -> GunsmithShop:
	if not is_open():
		player.say(EMPTY_LINE, 2.5)
		return null
	return GunsmithShop.open_for(player, self, _game_state())


func _game_state() -> Node:
	if game_state != null:
		return game_state
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return get_node_or_null(^"/root/GameState") if is_inside_tree() else null


func _draw() -> void:
	_drawn_level = level()
	# Placeholder: a wooden counter under an awning, a pistol on the counter.
	draw_rect(Rect2(-36, -40, 72, 10), Color(0.55, 0.2, 0.15))
	draw_line(Vector2(-34, -30), Vector2(-34, 0), Color(0.35, 0.25, 0.15), 3.0)
	draw_line(Vector2(34, -30), Vector2(34, 0), Color(0.35, 0.25, 0.15), 3.0)
	draw_rect(Rect2(-36, -2, 72, 18), Color(0.5, 0.35, 0.2))
	draw_rect(Rect2(-36, -2, 72, 18), Color(0.3, 0.2, 0.1), false, 2.0)
	draw_rect(Rect2(-8, -8, 16, 5), Color(0.25, 0.25, 0.28))
	draw_rect(Rect2(-8, -5, 4, 8), Color(0.4, 0.3, 0.2))
	if _drawn_level >= 2:
		for i: int in 4:
			draw_rect(Rect2(-36 + i * 20, -40, 10, 14), Color(0.92, 0.88, 0.78))
		draw_circle(Vector2(26, -18), 4.0, Color(1.0, 0.8, 0.35))
	if _drawn_level >= 3:
		var brass := Color(0.85, 0.68, 0.3)
		draw_rect(Rect2(-38, -43, 76, 3), brass)
		draw_rect(Rect2(-36, -2, 72, 18), brass, false, 2.0)
		for i: int in 3:
			draw_rect(Rect2(-28 + i * 14, -20, 10, 3), Color(0.25, 0.25, 0.28))
			draw_rect(Rect2(-28 + i * 14, -18, 3, 5), Color(0.4, 0.3, 0.2))
