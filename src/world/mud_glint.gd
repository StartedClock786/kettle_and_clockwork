class_name MudGlint
extends Area2D
## The spot in the mud that shines after every rest (Mud Kid Plan, section 5):
## Interact digs up a bit of brass for the mud kid ([MudKid]), who gets it in a
## talk ([CitizenTalk]). It is worth nothing to the player. Which of [member spots]
## shines is in the save, so quitting never moves it. Drawn by code.

const PROMPT: String = "Dig"
const PROMPT_RADIUS: float = 56.0
const RADIUS: float = 24.0
## Seconds from one sparkle to the next, and how long one lasts.
const EVERY: float = 1.7
const SPARKLE: float = 0.75
## The mud flies this long after it was dug up.
const DIG_TIME: float = 0.55
const LINE_TIME: float = 3.0
## What the hero who digs it up says. Drafts, open to veto.
const LINES: Dictionary[StringName, String] = {
	&"brute": "Shiny. The mud kid looks for these.",
	&"gunslinger": "Brass. That's the boy's, by rights.",
	&"vampire": "Brass, in mud. The child may have it.",
}
const BRASS := Color(0.95, 0.74, 0.28)
const SHINE := Color(1.0, 0.96, 0.76)
const EDGE := Color(0.13, 0.10, 0.08)
const MUD := Color(0.20, 0.155, 0.115)

## Where it can shine, in turn (world px).
@export var spots: PackedVector2Array = PackedVector2Array()

var _prompt: Label
## The sparkles: a layer of their own, as bright by night as by day.
var _light: Node2D
var _time: float = 0.0
## Seconds since it was dug up; below 0: not in this visit.
var _dug: float = -1.0


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.text = PROMPT
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(60, 0)
	_prompt.position = Vector2(-30, -44)
	_prompt.z_index = 20
	_prompt.add_theme_font_size_override(&"font_size", 11)
	add_child(_prompt)
	_light = Node2D.new()
	_light.name = "Light"
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_light.material = bright
	_light.draw.connect(_draw_sparkles)
	add_child(_light)
	refresh()


func is_shining() -> bool:
	var him: MudKid = _him()
	return him != null and not spots.is_empty() and him.glint == MudKid.Glint.SHINES


## Called by a player's interact sensor. True when it was dug up.
func interact(player: Player) -> bool:
	if not is_shining() or not bool(_game_state().call(&"dig_glint")):
		return false
	_dug = 0.0
	if player != null:
		player.say(LINES.get(player.active_hero_id(), LINES[&"brute"]), LINE_TIME)
	refresh()
	return true


func _process(delta: float) -> void:
	_time += delta
	if _dug >= 0.0:
		_dug += delta
		if _dug > DIG_TIME:
			_dug = -1.0
	refresh()


func refresh() -> void:
	var on: bool = is_shining()
	if on:
		global_position = spots[_him().glint_spot % spots.size()]
		_dug = -1.0
	if on != is_in_group(&"interactables"):
		if on:
			add_to_group(&"interactables")
		else:
			remove_from_group(&"interactables")
	visible = on or _dug >= 0.0
	_prompt.visible = on and _player_near()
	queue_redraw()
	_light.queue_redraw()


func _player_near() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and not p.has_modal() \
				and p.global_position.distance_to(global_position) <= PROMPT_RADIUS:
			return true
	return false


func _him() -> MudKid:
	var gs: Node = _game_state()
	return (gs.get(&"data") as SaveData).mud_kid if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	if _dug >= 0.0:
		_draw_clods(_dug / DIG_TIME)
		return
	# A small heap of mud with an edge of brass in it.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 11.0, Color(MUD, 0.55), true, -1.0, true)
	draw_circle(Vector2(0, -2), 7.5, MUD, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(1, -4), 4.0, EDGE, true, -1.0, true)
	draw_circle(Vector2(1, -4), 3.0, BRASS, true, -1.0, true)
	draw_circle(Vector2(0, -1), 3.4, MUD, true, -1.0, true)


func _draw_sparkles() -> void:
	if _dug >= 0.0:
		return
	var at: float = fposmod(_time, EVERY) / SPARKLE
	if at < 1.0:
		_draw_star(Vector2(2, -6), sin(at * PI))
	at = fposmod(_time + EVERY * 0.45, EVERY) / SPARKLE
	if at < 1.0:
		_draw_star(Vector2(-3, -4), 0.45 * sin(at * PI))


func _draw_star(at: Vector2, share: float) -> void:
	_light.draw_circle(at, 11.0 * share, Color(BRASS, 0.22), true, -1.0, true)
	for way: Vector2 in [Vector2(0, 13), Vector2(9, 0)]:
		var side: Vector2 = way.orthogonal().normalized() * 1.5
		if share > 0.05:
			_light.draw_colored_polygon(PackedVector2Array([at - way * share, at + side, at + way * share, at - side]), SHINE)


func _draw_clods(gone: float) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 9.0, Color(EDGE, 0.7 * (1.0 - gone)), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	for i: int in 9:
		var out: float = (i - 4) * 5.0 * gone
		var up: float = (16.0 + 7.0 * (i % 3)) * 4.0 * gone * (1.0 - gone)
		draw_circle(Vector2(out, -up), 2.6 - 0.4 * (i % 3), Color(MUD.lightened(0.08), 1.0 - gone * gone), true, -1.0, true)
