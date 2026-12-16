class_name HallWindow
extends Area2D
## One of the six windows of the Hall of Windows (Slice 4 plan section 4.8
## quest 2; Side Quests doc, Side Quest 1, stage 2). While the stamp chain
## runs (stage 1), Interact hands the Stamp Card in ([method
## PendingDeceased.hand_in], saved): a window whose needs are on the card
## stamps its box (a green stamp with its name); one too early slams a red
## [constant REJECTED] across the card and feeds it into its shredder (the
## card goes blank, the next ticket), and Pendleworth stays cheerful.
## Window 1 is dusty and empty, its nameplate "E. PENDLEWORTH, Final
## Processing": reaching it with 2 and 5 on the card puts the sixth box on
## and the stage completes ([constant NOBODY]).
##
## Before the quest starts a window only says [constant TAKE_A_TICKET]. Once
## Pendleworth heads for Window 1 (stage 2) the windows are out of the
## interactables (so Interact there finds him), and after the quest they are
## closed for good. Time is injected through [method tick].

const TAKE_A_TICKET: String = "TAKE A TICKET"
const REJECTED: String = "REJECTED"
const ALREADY: String = "ALREADY STAMPED"
const NOBODY: String = "NOBODY THERE"
const PROMPT: String = "Hand in card"
const RADIUS: float = 24.0
## How long the shredder chews the card, in seconds.
const SHRED_TIME: float = 1.2
const STAMP_TIME: float = 1.4

## The window's number, 1 to 6.
@export_range(1, 6) var window: int = 1

## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
## Seconds left of the shredder's chewing.
var shredding: float = 0.0
var auto_step: bool = true
var _prompt: Label


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"hall_windows")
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
	_prompt.custom_minimum_size = Vector2(80, 0)
	_prompt.position = Vector2(-40, 30)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.hide()
	add_child(_prompt)
	refresh()


## The stamp this window gives ("Proof of Existence").
func stamp_name() -> String:
	return String(StampChain.STAMP_NAMES.get(window, ""))


## True while Interact reaches it: before the quest and while the card runs.
func is_open() -> bool:
	var data: SaveData = _data()
	if data == null:
		return true
	return PendingDeceased.stage(data) < 0 or PendingDeceased.card_runs(data)


## True when its box is on the saved card.
func is_stamped() -> bool:
	return PendingDeceased.chain(_data()).has(window)


func refresh() -> void:
	var on: bool = is_open()
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")
	queue_redraw()


## Called by a player's interact sensor. Returns the result (UNKNOWN when
## the card is not running).
func interact(player: Player) -> StampChain.Result:
	var gs: Node = _game_state()
	var rules: QuestRules = gs.get(&"quests") as QuestRules if gs != null else null
	var result: StampChain.Result = PendingDeceased.hand_in(rules, window)
	match result:
		StampChain.Result.STAMPED:
			_stamp(NOBODY if window == 1 else stamp_name().to_upper(), WorldStamp.COLOR_GREEN, player)
		StampChain.Result.REJECTED:
			shredding = SHRED_TIME
			_stamp(REJECTED, WorldStamp.COLOR_RED, player)
			for node: Node in get_tree().get_nodes_in_group(&"pending_people"):
				if node is Pendleworth:
					(node as Pendleworth).say_rejected()
		StampChain.Result.ALREADY:
			_stamp(ALREADY, WorldStamp.COLOR_GREEN, player)
		_:
			if is_open():
				_stamp(TAKE_A_TICKET, WorldStamp.COLOR_RED, player)
	if gs != null and (result == StampChain.Result.STAMPED or result == StampChain.Result.REJECTED):
		gs.call(&"save")
	refresh()
	return result


func tick(delta: float) -> void:
	if shredding > 0.0:
		shredding = maxf(shredding - delta, 0.0)
	_update_prompt()
	refresh()


func _process(delta: float) -> void:
	if auto_step:
		tick(delta)


func _update_prompt() -> void:
	var near: bool = false
	if is_open() and is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"players"):
			var p: Player = node as Player
			if p != null and not p.has_modal() \
					and p.global_position.distance_to(global_position) <= RADIUS * 2.0:
				near = true
				break
	_prompt.visible = near


func _stamp(text: String, color: Color, player: Player) -> void:
	var region: Region = Region.of(self)
	if region == null:
		return
	var at: Vector2 = (player.global_position if player != null else global_position) \
			+ Vector2(0, -48)
	last_stamp = WorldStamp.create(text, at, STAMP_TIME, color)
	region.add_child(last_stamp)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _game_state() -> Node:
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		return region.game_state
	return null


func _draw() -> void:
	# Placeholder: a barred window with its number over it; a ghost clerk
	# behind it (Window 1 is dusty, empty and has a nameplate); the shredder
	# beside it, chewing after a rejection.
	var frame := Color(0.3, 0.28, 0.25)
	draw_rect(Rect2(-22, -20, 44, 30), Color(0.12, 0.12, 0.14))
	draw_rect(Rect2(-22, -20, 44, 30), frame, false, 3.0)
	for i: int in 3:
		draw_line(Vector2(-11 + i * 11, -20), Vector2(-11 + i * 11, 10), Color(0.4, 0.38, 0.35), 1.5)
	draw_string(ThemeDB.fallback_font, Vector2(-22, -24), str(window),
		HORIZONTAL_ALIGNMENT_CENTER, 44, 14, Color(0.95, 0.9, 0.7))
	draw_rect(Rect2(-26, 10, 52, 8), Color(0.42, 0.3, 0.18))
	if window == 1:
		draw_rect(Rect2(-18, 12, 36, 5), Color(0.7, 0.6, 0.3))
		for i: int in 5:
			draw_circle(Vector2(-16 + i * 8, -14 + (i % 2) * 6), 1.5, Color(0.5, 0.5, 0.5, 0.6))
	else:
		draw_circle(Vector2(0, -6), 7.0, Color(0.82, 0.88, 0.95, 0.5))
	draw_rect(Rect2(18, 18, 10, 10), Color(0.25, 0.25, 0.28))
	if shredding > 0.0:
		for i: int in 4:
			draw_line(Vector2(19 + i * 3, 28), Vector2(19 + i * 3, 32 + (i % 2) * 3),
				Color(0.95, 0.95, 0.9), 1.5)
	if is_stamped():
		draw_rect(Rect2(-8, -4, 16, 8), Color(0.75, 0.15, 0.12, 0.8), false, 2.0)
