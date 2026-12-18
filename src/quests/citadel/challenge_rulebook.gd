class_name ChallengeRulebook
extends Area2D
## The Arena Statutes on their lectern (Slice 4 plan sections 4.5 and 4.8
## quest 8): the Duel route of *En Garde, En Gaol*, built as a **stand-in**
## (tagged [code]hero_standin[/code] in the scene) until the Duelist's
## slice. Before bout 1, while the bouts stage runs, the Duelist (the rig's
## active hero, or F1 Pretend active) invokes the Right of Challenge here
## with one Interact: the [EnGardeArena] calls a lone bout against Sir
## Brassbottom, who salutes before every attack. Anyone else gets a red
## "DUELISTS ONLY" stamp. The honour rules (no swapping, no skeletons or
## turrets) come with the Duelist's kit.

const RADIUS: float = 20.0
const PROMPT: String = "Invoke the Right of Challenge"
const REFUSED_TEXT: String = "DUELISTS ONLY"

@export var arena_path: NodePath = ^"../EnGardeArena"

## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
var _prompt: Label


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"challenge_rulebooks")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)
	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.text = PROMPT
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.custom_minimum_size = Vector2(180, 0)
	_prompt.position = Vector2(-90, 18)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.hide()
	add_child(_prompt)
	refresh()


func arena() -> EnGardeArena:
	return get_node_or_null(arena_path) as EnGardeArena


## True while the Right of Challenge can be invoked (before bout 1, no bout
## running): Interact reaches it.
func is_open() -> bool:
	var a: EnGardeArena = arena()
	return a != null and a.can_challenge()


## True when [param player]'s active hero reads as the Duelist (F1 Pretend
## active counts).
func is_duelist(player: Player) -> bool:
	var gs: Node = _game_state()
	var hero: StringName = gs.call(&"active_hero_for", player) as StringName \
		if gs != null and gs.has_method(&"active_hero_for") else player.active_hero_id()
	return hero == EnGarde.DUELIST


func is_prompt_showing() -> bool:
	return _prompt.visible


func refresh() -> void:
	var on: bool = is_open()
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	var near: bool = false
	if on and is_inside_tree():
		for p: Player in _players():
			if not p.has_modal() and p.global_position.distance_to(global_position) <= 56.0 \
					and is_duelist(p):
				near = true
				break
	_prompt.visible = near
	queue_redraw()


## Called by a player's interact sensor. Returns true when the challenge
## started.
func interact(player: Player) -> bool:
	if not is_open():
		return false
	if not is_duelist(player):
		_stamp(REFUSED_TEXT, WorldStamp.COLOR_RED)
		return false
	var started: bool = arena().invoke_challenge()
	refresh()
	return started


func _process(_delta: float) -> void:
	refresh()


func _stamp(text: String, color: Color) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -40), 1.4, color)
	parent.add_child(last_stamp)


func _players() -> Array[Player]:
	var region: Region = Region.of(self)
	return region.players() if region != null else []


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: a lectern with a fat book of statutes.
	draw_rect(Rect2(-3, -16, 6, 16), Color(0.35, 0.25, 0.15))
	draw_rect(Rect2(-14, -26, 28, 10), Color(0.5, 0.2, 0.2))
	draw_rect(Rect2(-12, -25, 24, 7), Color(0.92, 0.88, 0.78))
	if is_open():
		draw_string(ThemeDB.fallback_font, Vector2(-40, -32), "STATUTES",
			HORIZONTAL_ALIGNMENT_CENTER, 80, 9, Color(0.95, 0.85, 0.5))
